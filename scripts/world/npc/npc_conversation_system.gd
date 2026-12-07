extends Node
class_name NPCConversationSystem

const NPC_VOICE_PROFILE = preload("res://scripts/gameplay/dialogue/npc_voice_profile.gd")
const NPC_CONVERSATION_BUBBLE_PRESENTER = preload("res://scripts/world/npc/npc_conversation_bubble_presenter.gd")

signal cinematica_acontecimiento_solicitada(clave: String, npc_a: String, npc_b: String, posicion_global: Vector2)
signal cinematica_narrativa_solicitada(clave: String, npc_a: String, npc_b: String, posicion_global: Vector2, etapa: int, duracion: float)
signal cinematica_reunion_nocturna_solicitada(clave: String, npc_a: String, npc_b: String, posicion_global: Vector2)

const INTERVALO_BUSQUEDA := 0.5
const DISTANCIA_ENTRE_NPC := 180.0
const DISTANCIA_JUGADOR := 220.0
const DISTANCIA_ACTIVACION_HISTORIA := 520.0
const DISTANCIA_ENTRADA_OBSERVACION := DISTANCIA_JUGADOR + 80.0
const DISTANCIA_SALIDA_OBSERVACION := DISTANCIA_JUGADOR + 120.0
const DISTANCIA_INICIATIVA := 112.0
const DISTANCIA_BUSQUEDA_INICIATIVA := 280.0
const DISTANCIA_LLEGADA_INICIATIVA := 76.0
const TIEMPO_MAX_ACERCAMIENTO := 16.0
const MAX_CONVERSACIONES_REUNION_NOCHE := 3
const ENFRIAMIENTO_CONVERSACION_REUNION := 42.0
const DISTANCIA_SALUDO_ESPONTANEO := 54.0
const ENFRIAMIENTO_SALUDO_ESPONTANEO := 85.0
const AMISTAD_INICIATIVA_MINIMA := 8.0
const AFECTO_INICIATIVA_MINIMO := 5.0
const DURACION_LINEA_MINIMA := 2.4
const DURACION_LINEA_MAXIMA := 6.0
const SEGUNDOS_POR_CARACTER := 0.045
const FONT_PIXEL: Font = preload("res://assets/fonts/Pixelgrafia.ttf")

## Las cadenas con efectos y etapas forman parte del hilo narrativo; los
## encuentros sin progresión son contenido ambiental opcional.
static func es_conversacion_historia(conversacion: Dictionary) -> bool:
	var tipo := str(conversacion.get("tipo_contenido", "")).strip_edges().to_lower()
	if not tipo.is_empty():
		return tipo == "historia"
	return conversacion.has("efectos_etapa") and not conversacion.get("_sin_progreso_etapa", false)


static func es_conversacion_opcional(conversacion: Dictionary) -> bool:
	return not es_conversacion_historia(conversacion)

## Selecciona una reacción discreta según el vínculo real con el jugador.
## La función es pura para poder probarla sin cargar una partida.
static func seleccionar_estilo_saludo_desde_relacion(identidad: String, relacion: Dictionary) -> String:
	var cercania := (
		float(relacion.get("amistad", 0.0))
		+ float(relacion.get("confianza", 0.0))
		+ float(relacion.get("afecto", 0.0))
	)
	return seleccionar_estilo_saludo(identidad, cercania, float(relacion.get("tension", 0.0)))


static func seleccionar_estilo_saludo(
	identidad: String,
	cercania: float,
	tension: float
) -> String:
	if tension >= 4.0 and cercania <= 0.0:
		return "ninguno"
	var id := identidad.strip_edges().to_lower()
	match id:
		"bruna":
			return "breve"
		"elian":
			return "doble" if cercania >= 5.0 and tension < 2.0 else "breve"
		"darven":
			return "breve" if cercania < 6.0 else "doble"
		"saira":
			return "breve" if cercania < 7.0 else "doble"
		"narel", "mara":
			return "breve" if cercania >= 3.0 and tension < 2.0 else "discreto"
		"ivo", "nima":
			return "doble" if cercania >= 6.0 and tension < 2.0 else "breve"
	return "doble" if cercania >= 5.0 and tension < 2.0 else "breve"


static func obtener_dias_desde_ultimo_dialogo(recuerdos: Array, ahora_unix: float) -> float:
	for indice in range(recuerdos.size() - 1, -1, -1):
		var recuerdo_variant: Variant = recuerdos[indice]
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := recuerdo_variant as Dictionary
		if str(recuerdo.get("tipo", "")).strip_edges().to_lower() != "dialogo":
			continue
		var momento := str(recuerdo.get("momento", "")).strip_edges()
		if momento.is_empty():
			continue
		var marca_unix := float(Time.get_unix_time_from_datetime_string(momento))
		if marca_unix <= 0.0:
			continue
		return maxf(0.0, ahora_unix - marca_unix) / 86400.0
	return -1.0


## Persiste un acontecimiento diario sólo cuando la conversación terminó.
## Una interrupción no debe consumir contenido que el jugador aún no vio.
static func actualizar_historial_acontecimiento_diario(
	diario: Dictionary,
	clave_dia: String,
	clave: String
) -> Dictionary:
	var resultado := diario.duplicate(true)
	if clave_dia.is_empty() or clave.is_empty() or str(resultado.get("ultimo_dia", "")) == clave_dia:
		return resultado
	var historial_variant: Variant = resultado.get("historial", [])
	var historial: Array = historial_variant.duplicate(true) if historial_variant is Array else []
	historial.append({"dia": clave_dia, "clave": clave})
	while historial.size() > 12:
		historial.pop_front()
	resultado["ultimo_dia"] = clave_dia
	resultado["ultimo_evento"] = clave
	resultado["historial"] = historial
	return resultado


## Las conversaciones que se interrumpen no cuentan como vistas del día.
static func actualizar_vistas_diarias(
	vistas: Dictionary,
	clave_dia: String,
	clave: String
) -> Dictionary:
	var resultado := vistas.duplicate(true)
	if clave_dia.is_empty() or clave.is_empty():
		return resultado
	if str(resultado.get("dia", "")) != clave_dia:
		resultado = {"dia": clave_dia}
	resultado[clave] = true
	return resultado


## El bloqueo diario sólo se activa si el inicio dejó una conversación válida.
## Evita consumir el intento cuando una apertura falla antes de mostrar el encuentro.
static func actualizar_vista_acontecimiento_diario(
	vistas: Dictionary,
	conversacion: Dictionary,
	clave_dia: String
) -> Dictionary:
	var resultado := vistas.duplicate(true)
	if not conversacion.get("_acontecimiento_diario", false):
		return resultado
	if clave_dia.is_empty() or str(conversacion.get("_dia_acontecimiento", "")) != clave_dia:
		return resultado
	if str(conversacion.get("_clave_acontecimiento", "")).strip_edges().is_empty():
		return resultado
	return actualizar_vistas_diarias(resultado, clave_dia, "acontecimiento_diario")



## Sólo guarda temas que tengan contenido conversacional legible.
## Las claves internas sirven para identificar eventos, nunca como tema recordable.
static func obtener_tema_memoria_conversacional(conversacion: Dictionary) -> String:
	for campo in ["tema_memoria", "_tema_social", "tema"]:
		var valor := str(conversacion.get(campo, "")).strip_edges()
		if not valor.is_empty():
			return valor
	var motivo_variant: Variant = conversacion.get("motivo", {})
	if motivo_variant is Dictionary:
		var motivo := motivo_variant as Dictionary
		for campo in ["titulo", "descripcion"]:
			var valor := str(motivo.get(campo, "")).strip_edges()
			if not valor.is_empty():
				return valor
	return ""


## La clave de la rutina vive en el registro de progreso, no necesariamente
## dentro de cada objeto de rutina recibido desde datos guardados.
static func obtener_clave_rutina_compartida(conversacion: Dictionary) -> String:
	var clave_explicita := str(conversacion.get("_rutina_compartida_clave", "")).strip_edges()
	if not clave_explicita.is_empty():
		return clave_explicita
	var rutina_variant: Variant = conversacion.get("rutina_compartida", {})
	if rutina_variant is Dictionary:
		return str((rutina_variant as Dictionary).get("clave", "")).strip_edges()
	return ""


static func calcular_progreso_rutina_compartida(
	rutina: Dictionary,
	anterior: Dictionary,
	numero_dia: int
) -> Dictionary:
	var resultado := rutina.duplicate(true)
	var intervalo := maxi(1, int(resultado.get("intervalo_dias", 7)))
	resultado["proximo_dia"] = numero_dia + (1 if anterior.is_empty() else intervalo)
	resultado["veces_realizada"] = maxi(0, int(anterior.get("veces_realizada", 0))) + 1
	return resultado


static func actualizar_registro_reunion_castillo(
	diario: Dictionary,
	clave_dia: String,
	clave: String,
	parejas_nuevas: Array
) -> Dictionary:
	var resultado := diario.duplicate(true)
	if clave_dia.is_empty() or clave.is_empty():
		return resultado
	var eventos_variant: Variant = resultado.get("eventos_dia", {})
	var eventos: Dictionary = eventos_variant.duplicate(true) if eventos_variant is Dictionary else {}
	var claves: Array = []
	var parejas: Array = []
	if str(eventos.get("dia", "")) == clave_dia:
		var claves_variant: Variant = eventos.get("claves", [])
		if claves_variant is Array:
			claves = (claves_variant as Array).duplicate()
		var parejas_variant: Variant = eventos.get("parejas", [])
		if parejas_variant is Array:
			parejas = (parejas_variant as Array).duplicate()
	if clave not in claves:
		claves.append(clave)
	for pareja_variant in parejas_nuevas:
		var pareja := str(pareja_variant).strip_edges()
		if not pareja.is_empty() and pareja not in parejas:
			parejas.append(pareja)
	var historial_variant: Variant = resultado.get("historial", [])
	var historial: Array = historial_variant.duplicate(true) if historial_variant is Array else []
	var ya_registrada := false
	for registro_variant in historial:
		if registro_variant is Dictionary:
			var registro := registro_variant as Dictionary
			if str(registro.get("dia", "")) == clave_dia and str(registro.get("clave", "")) == clave:
				ya_registrada = true
				break
	if not ya_registrada:
		historial.append({"dia": clave_dia, "clave": clave})
	while historial.size() > 16:
		historial.pop_front()
	resultado["eventos_dia"] = {"dia": clave_dia, "claves": claves, "parejas": parejas}
	resultado["ultimo_dia"] = clave_dia
	resultado["ultimo_evento"] = clave
	resultado["historial"] = historial
	return resultado


static func seleccionar_reaccion_proximidad(
	amistad: float,
	afecto: float,
	tension: float,
	identidad: String,
	esta_dasheando: bool = false,
	dias_desde_ultimo_dialogo: float = -1.0
) -> String:
	if esta_dasheando:
		return "sobresalto"
	if tension >= 4.0 and amistad < 3.0 and afecto < 2.0:
		return "evitar_mirada"
	if amistad + afecto >= 8.0 and tension < 2.0:
		# Un vínculo consolidado sigue existiendo, pero tras mucho tiempo sin
		# hablar el reconocimiento vuelve a ser más prudente.
		if dias_desde_ultimo_dialogo > 7.0:
			return "mirada_rapida"
		return "asentir"
	match identidad.strip_edges().to_lower():
		"elian", "darven", "mara":
			return "asentir" if amistad >= 2.0 or afecto >= 2.0 else "mirada_rapida"
		"bruna", "saira", "narel":
			return "mirada_rapida"
		"ivo", "nima":
			return "asentir" if afecto >= 3.0 else "mirada_rapida"
	return "mirada_rapida"

## Ventanas opcionales de activación para una etapa de historia.
## Si no se declara una ventana, la historia conserva su activación por proximidad.
static func cumple_activacion_historia(conversacion: Dictionary, tiempo: Dictionary) -> bool:
	var activacion_variant: Variant = conversacion.get("activacion_historia", {})
	if not activacion_variant is Dictionary:
		return true
	var activacion := activacion_variant as Dictionary
	if activacion.is_empty():
		return true
	if activacion.has("anio") and int(tiempo.get("anio", -1)) != int(activacion.get("anio")):
		return false
	if activacion.has("dia") and int(tiempo.get("dia", -1)) != int(activacion.get("dia")):
		return false
	var hora := float(tiempo.get("hora_del_dia", 0.0))
	if activacion.has("hora_desde") and hora < float(activacion.get("hora_desde")):
		return false
	if activacion.has("hora_hasta") and hora >= float(activacion.get("hora_hasta")):
		return false
	return true


# Sucesos cotidianos breves. Se elige uno por día de forma determinista,
# respetando quién está presente y evitando repetir los últimos acontecimientos.
const ACONTECIMIENTOS_DIARIOS: Array[Dictionary] = [
	{"clave":"elian_saira_paquete","objeto_visual":"Paquete","tipo_visual":"paquete","npc_a":"elian","npc_b":"saira","lineas":[{"npc":"saira","texto":"Dejé un pequeño paquete junto al horno. No era urgente, así que no quise interrumpirte."},{"npc":"elian","texto":"Lo vi al llegar. Gracias por traerlo hasta aquí; hoy tenía las manos ocupadas desde temprano."},{"npc":"saira","texto":"No todo lo que transporto tiene que convertirse en un encargo."},{"npc":"elian","texto":"Entonces la próxima vez te guardaré algo para el camino."}]},
	{"clave":"bruna_darven_cartel","objeto_visual":"Aviso","tipo_visual":"cartel","npc_a":"bruna","npc_b":"darven","lineas":[{"npc":"darven","texto":"El cartel de la plaza volvió a torcerse. Esta vez lo encontré antes de que cayera."},{"npc":"bruna","texto":"Puedo reforzar el soporte, pero alguien tendrá que dejar de colgar avisos en el borde."},{"npc":"darven","texto":"Hablaré con quienes lo usan. No quiero que termines reparándolo cada dos días."},{"npc":"bruna","texto":"Con que no lo conviertan en un tablón de anuncios improvisado, me basta."}]},
	{"clave":"narel_saira_noticia","objeto_visual":"Notas","tipo_visual":"notas","npc_a":"narel","npc_b":"saira","conocimientos":[{"clave":"reflejo_arboles","tema":"reflejo_en_el_camino","titulo":"el reflejo entre los árboles","detalle":"Dos viajeros reportaron un reflejo entre los árboles; ninguno se acercó.","verificacion":"testimonio_no_verificado","fuente":"viajeros","destinatario":"saira"}],"transmisiones":[{"clave":"reflejo_arboles","origen":"saira","destino":"narel"}],"lineas":[{"npc":"narel","texto":"Mencionaste una luz extraña cerca del camino. ¿Alguien más la vio?"},{"npc":"saira","texto":"Dos viajeros hablaron de un reflejo entre los árboles, pero ninguno se acercó."},{"npc":"narel","texto":"Entonces lo anotaré como un testimonio sin verificar, no como un fenómeno confirmado."},{"npc":"saira","texto":"Por eso te lo cuento a ti. Sabía que no ibas a convertirlo en una historia enorme."}]},
	{"clave":"elian_bruna_pan","objeto_visual":"Pan","tipo_visual":"pan","npc_a":"elian","npc_b":"bruna","lineas":[{"npc":"elian","texto":"Aparté una pieza de pan de la última hornada. Quedó más dura de lo que esperaba."},{"npc":"bruna","texto":"No está tan mal. Servirá para probar si el filo de mi herramienta nueva aguanta."},{"npc":"elian","texto":"Preferiría que no usaras mi pan como material de prueba."},{"npc":"bruna","texto":"Entonces la próxima vez hazlo un poco más blando. Problema resuelto."}]},
	{"clave":"darven_narel_turno","objeto_visual":"Registro","tipo_visual":"notas","npc_a":"darven","npc_b":"narel","lineas":[{"npc":"darven","texto":"Hoy la plaza estuvo más tranquila durante el cambio de turno."},{"npc":"narel","texto":"¿Lo atribuyes a la hora o a que hubo menos viajeros?"},{"npc":"darven","texto":"A ambas cosas, probablemente. No tengo suficientes días comparables."},{"npc":"narel","texto":"Puedo llevar un registro sencillo. Así no dependeremos sólo de la impresión."}]},
	{"clave":"bruna_saira_cierre","objeto_visual":"Hebillas","tipo_visual":"metal","npc_a":"bruna","npc_b":"saira","lineas":[{"npc":"saira","texto":"Un comerciante me ofreció unas hebillas viejas a cambio de una entrega."},{"npc":"bruna","texto":"Si no están partidas, puedo aprovechar el metal. Tráelas cuando vuelvas."},{"npc":"saira","texto":"No prometo que sean bonitas."},{"npc":"bruna","texto":"No te pedí que lo fueran. Sólo que no se desarmen al tocarlas."}]},
	{"clave":"elian_darven_merienda","objeto_visual":"Merienda","tipo_visual":"paquete","npc_a":"elian","npc_b":"darven","lineas":[{"npc":"elian","texto":"Te dejé una merienda en el mostrador. Ayer terminaste el turno bastante tarde."},{"npc":"darven","texto":"La encontré. No hacía falta que te tomaras esa molestia."},{"npc":"elian","texto":"No es molestia preparar una porción más."},{"npc":"darven","texto":"Entonces procuraré pasar antes de que se enfríe la próxima vez."}]},
	{"clave":"narel_bruna_medidas","objeto_visual":"Medidas","tipo_visual":"notas","npc_a":"narel","npc_b":"bruna","lineas":[{"npc":"narel","texto":"He ordenado las notas de las últimas reparaciones. Hay una medida que se repite."},{"npc":"bruna","texto":"Si es la del soporte pequeño, ya la conozco. Hice tres iguales esta semana."},{"npc":"narel","texto":"Precisamente. Parece que esa pieza está resolviendo más de un problema."},{"npc":"bruna","texto":"Entonces dejaré un par preparados. No cuesta nada adelantarse."}]}
]

# Conversaciones ambientales vinculadas al incidente de la carreta.
# Cada pareja conserva su propia conversación; sólo se muestran después
# de completar la misión que establece el acontecimiento.
# Conversaciones propias de la reunión nocturna. Se selecciona como máximo
# una por noche, se evita repetir las tres últimas y algunas reciben una
# breve puesta en escena de cámara.
const CONVERSACIONES_REUNION_CASTILLO: Array[Dictionary] = [
	{
		"tipo_contenido":"opcional",
		"clave":"noche_darven_saira_rumores",
		"npc_a":"darven","npc_b":"saira","cinematica":true,
		"conocimientos":[{"clave":"luces_cantera","tema":"luces_cerca_de_la_cantera","titulo":"las luces cerca de la cantera","detalle":"Viajeros reportaron luces cerca de la vieja cantera; los relatos no coinciden en la hora.","verificacion":"rumor_no_verificado","fuente":"viajeros","destinatario":"saira"}],
		"transmisiones":[{"clave":"luces_cantera","origen":"saira","destino":"darven"}],
		"lineas":[
			{"npc":"saira","texto":"En el camino escuché que alguien vio luces cerca de la vieja cantera. Cada viajero lo cuenta de una forma distinta."},
			{"npc":"darven","texto":"¿Alguno dio una hora o un lugar preciso? No quiero enviar a nadie a buscar un relato que cambia cada vez."},
			{"npc":"saira","texto":"Dos coincidieron en el tramo, pero no en la hora. Puedo preguntarles de nuevo cuando regresen."},
			{"npc":"darven","texto":"Hazlo. Prefiero esperar una noche más antes que convertir un rumor en una alarma."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_bruna_narel_bomba",
		"npc_a":"bruna","npc_b":"narel","cinematica":false,
		"rutina_compartida":{"clave":"bruna_narel_revision","intervalo_dias":7,"lineas":[{"npc":"bruna","texto":"¿Trajiste las medidas que tomaste? Podemos revisar la unión antes de que empiece el trabajo."},{"npc":"narel","texto":"Sí. Las dejé ordenadas por pieza para que podamos comparar sin mezclar observaciones."},{"npc":"bruna","texto":"Bien. Revisamos primero la unión y después vemos si el resto necesita atención."}],"lineas_repetidas":[{"npc":"narel","texto":"He actualizado las medidas desde la última revisión."},{"npc":"bruna","texto":"Entonces comparemos los cambios. Así sabremos si hace falta intervenir otra vez."}]},
		"lineas":[
			{"npc":"narel","texto":"He estado pensando en la bomba del pozo. El desgaste parece concentrarse en una sola unión."},
			{"npc":"bruna","texto":"Eso no significa que el resto esté bien. Si sólo cambias esa pieza, quizá vuelva a fallar por otra parte."},
			{"npc":"narel","texto":"Por eso quería comparar las medidas antes de proponer una reparación."},
			{"npc":"bruna","texto":"Mañana la desmontamos juntos. Tú tomas las medidas y yo reviso las piezas. Así tendremos algo concreto."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_mara_darven_puerta",
		"npc_a":"mara","npc_b":"darven","cinematica":true,
		"lineas":[
			{"npc":"darven","texto":"Hoy preguntaron por una persona que llegó hace poco a Torres. No di ningún nombre."},
			{"npc":"mara","texto":"¿Querían saber quién era?"},
			{"npc":"darven","texto":"Sí. Les dije que no iba a dar nombres. Si tienen un motivo, pueden hablar con esa persona directamente."},
			{"npc":"mara","texto":"Gracias. Prefiero que no compartas información personal sin permiso."},
			{"npc":"darven","texto":"Lo entiendo. Si vuelven a preguntar, les diré que hablen contigo directamente."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_nima_narel_oris",
		"npc_a":"nima","npc_b":"narel","cinematica":false,
		"lineas":[
			{"npc":"nima","texto":"Hoy vi una variación en el fenómeno que estoy estudiando. No se repitió cuando intenté observarlo de nuevo."},
			{"npc":"narel","texto":"¿Anotaste las condiciones? Hora, distancia y cualquier cambio del entorno."},
			{"npc":"nima","texto":"Sí. También anoté que estaba cansada y que había gente hablando cerca. No quiero descartar esas variables."},
			{"npc":"narel","texto":"Buena decisión. Y recuerda que puedes dejar las notas para mañana. No tienes que resolverlo todo esta noche."},
			{"npc":"nima","texto":"Lo sé. De hecho, mañana había quedado con unos amigos. No pienso cancelar otra vez."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_ivo_elian_mesa",
		"npc_a":"ivo","npc_b":"elian","cinematica":true,
		"lineas":[
			{"npc":"elian","texto":"Te guardé un sitio. Hoy casi no coincidimos durante la tarde."},
			{"npc":"ivo","texto":"Me cansé antes de llegar al mercado y preferí volver a casa."},
			{"npc":"elian","texto":"Hiciste bien. Hay comida de sobra; puedes sentarte un rato si te apetece."},
			{"npc":"ivo","texto":"Gracias. A veces me cuesta decidir si salir cuando no sé cómo voy a estar."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_mara_nima_confianza",
		"npc_a":"mara","npc_b":"nima","cinematica":false,
		"rutina_compartida":{"clave":"mara_nima_paseo","intervalo_dias":7,"lineas":[{"npc":"nima","texto":"Me alegra que hayas podido venir. Podemos dar una vuelta por la plaza sin apurarnos."},{"npc":"mara","texto":"Sí. Me gusta que podamos pasar un rato juntas sin que todo gire alrededor de preguntas."},{"npc":"nima","texto":"Entonces podemos repetirlo cuando ambas tengamos tiempo."}],"lineas_repetidas":[{"npc":"mara","texto":"Hoy también tenía ganas de salir un rato."},{"npc":"nima","texto":"Me alegra que hayamos coincidido. No hace falta tener un plan complicado."}]},
		"lineas":[
			{"npc":"nima","texto":"Esta tarde iba a preguntarte algo, pero parecías ocupada. ¿Prefieres que no insista?"},
			{"npc":"mara","texto":"Puedes preguntar. Yo decidiré qué quiero responder."},
			{"npc":"nima","texto":"Me parece justo. En realidad sólo quería saber si te gustaría venir con nosotros a la plaza mañana."},
			{"npc":"mara","texto":"Eso sí puedo responderlo. Me gustaría. Gracias por invitarme sin pedir explicaciones."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_saira_ivo_viajes",
		"npc_a":"saira","npc_b":"ivo","cinematica":false,
		"rutina_compartida":{"clave":"saira_ivo_paseo","intervalo_dias":7,"lineas":[{"npc":"saira","texto":"Hoy podemos hacer ese paseo corto del que hablamos. Elegimos el camino y volvemos cuando quieras."},{"npc":"ivo","texto":"Me parece bien. Si necesito descansar, paramos un momento; no quiero que tengas que cambiar tus planes."},{"npc":"saira","texto":"No hay prisa. Podemos disfrutar el paseo a nuestro ritmo."}],"lineas_repetidas":[{"npc":"ivo","texto":"Me vino bien salir un rato. ¿Te apetece repetir el paseo?"},{"npc":"saira","texto":"Claro. No necesitamos ir lejos para aprovechar la tarde."}]},
		"lineas":[
			{"npc":"ivo","texto":"Siempre vuelves con alguna historia de tus viajes. ¿Nunca te cansas de estar en movimiento?"},
			{"npc":"saira","texto":"Claro que sí. Por eso aprendí a detenerme en lugares donde la gente me hace sentir bienvenida."},
			{"npc":"ivo","texto":"Yo suelo detenerme porque el cuerpo me obliga. A veces me gustaría elegirlo yo."},
			{"npc":"saira","texto":"Entonces mañana podemos elegir un paseo corto. El destino puede esperar; lo importante es que lo disfrutemos."}
		]
	},
	{
		"tipo_contenido":"opcional",
		"clave":"noche_abel_darven_guardia",
		"npc_a":"abel","npc_b":"darven","cinematica":false,
		"lineas":[
			{"npc":"abel","texto":"¿Crees que deberíamos ampliar las rondas nocturnas? Últimamente hay más movimiento en los caminos."},
			{"npc":"darven","texto":"Más rondas también significan menos descanso. Primero revisaría qué tramos necesitan atención de verdad."},
			{"npc":"abel","texto":"No quiero esperar a que ocurra algo para reaccionar."},
			{"npc":"darven","texto":"Y yo no quiero agotar a la guardia por una impresión. Mañana revisamos los registros y decidimos con datos."}
		]
	}
]

const CONVERSACIONES: Array[Dictionary] = [
	{
		"tipo_contenido":"historia",
		"clave": "elian_saira_hornada",
		"tono_relacion": "cercana",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira y Elian acuerdan coordinar los avisos de entrega."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"La entrega llega a tiempo y ambos comparten el resultado."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Su coordinación continúa incluso cuando no hay problemas con la ruta."}],
		"npc_a": "elian",
		"npc_b": "saira",
		"lineas": [
			{"npc":"saira","texto":"Me escribió el conductor. Dice que la rueda aguantó bien el resto del trayecto."},
			{"npc":"elian","texto":"Me alegra. La próxima vez espero tener los ingredientes antes de encender el horno."},
			{"npc":"saira","texto":"Puedo avisarte cuando el cargamento salga. Así no tendrás que calcularlo a ciegas."},
			{"npc":"elian","texto":"Eso me ayudaría bastante. Y si pasas temprano, te guardaré pan recién hecho."}
		],
		"lineas_alternativas": [
			{"npc":"elian","texto":"La gente pregunta si la harina volverá a llegar con retraso."},
			{"npc":"saira","texto":"Les dije que el aviso de ruta ya está circulando. No puedo prometer que no haya demoras, pero sí avisar a tiempo."},
			{"npc":"elian","texto":"Eso es suficiente para organizar los pedidos. Prefiero ajustar el trabajo antes que hacer esperar a todos."},
			{"npc":"saira","texto":"Entonces la próxima entrega te encontrará preparado."}
		],
		"lineas_siguientes": [{"npc":"saira","texto":"El conductor volvió a pasar por Torres. Esta vez llegó con tiempo de sobra."},{"npc":"elian","texto":"Y yo pude preparar la hornada sin cambiar la receta a mitad del trabajo."},{"npc":"saira","texto":"Parece que los avisos y la revisión del camino sirvieron para algo."},{"npc":"elian","texto":"Sí. Cuando vuelva a llegar harina, apartaré una parte para quienes ayudaron."}],
		"lineas_tercera_etapa": [{"npc":"saira","texto":"Ahora puedo avisarte de las entregas con más precisión. Ya sé cuánto margen necesitas."},{"npc":"elian","texto":"Y yo puedo organizar los pedidos sin cambiar todo a última hora. Nos entendimos bien."},{"npc":"saira","texto":"La próxima vez que pase por Torres, no vendré sólo por trabajo."},{"npc":"elian","texto":"Entonces dejaré algo preparado para compartir. No hace falta que traigas noticias cada vez."}],

	},
	{
		"tipo_contenido":"historia",
		"clave": "bruna_darven_camino",
		"tono_relacion": "tensa",
		"efectos_etapa": [{"confianza":0.0,"tension":1.0,"colaboracion":0.5,"resumen":"Bruna insiste en reparar el tramo y Darven registra el problema."},{"confianza":0.5,"tension":-1.5,"colaboracion":1.0,"resumen":"La revisión conjunta reduce sus diferencias."},{"confianza":0.5,"tension":-1.0,"colaboracion":0.5,"resumen":"Ambos reconocen el valor del trabajo del otro."}],
		"npc_a": "bruna",
		"npc_b": "darven",
		"lineas": [
			{"npc":"darven","texto":"He revisado el tramo que señalaste. La parte más irregular sigue necesitando mantenimiento."},
			{"npc":"bruna","texto":"Entonces no basta con llevar una rueda de repuesto. Hay que corregir el paso."},
			{"npc":"darven","texto":"Ya lo incluí en la revisión de la ruta. No quiero que otra carreta tenga que detenerse allí."},
			{"npc":"bruna","texto":"Bien. Cuando sepas cuándo van a repararlo, avísame. Puedo preparar las piezas necesarias."}
		],
		"lineas_alternativas": [
			{"npc":"darven","texto":"El equipo de mantenimiento podrá revisar el tramo mañana por la mañana."},
			{"npc":"bruna","texto":"Dejaré las piezas preparadas hoy. No quiero que pierdan tiempo esperando material."},
			{"npc":"darven","texto":"Me encargaré de que el acceso quede libre mientras trabajan."},
			{"npc":"bruna","texto":"Bien. Así cada cual hace su parte y terminamos antes."}
		],
		"lineas_siguientes": [{"npc":"bruna","texto":"El tramo ya está más firme. Revisé las piedras después del mantenimiento."},{"npc":"darven","texto":"El equipo terminó ayer. También dejaron libre el paso para las carretas."},{"npc":"bruna","texto":"Bien. Haré una última comprobación del eje de prueba antes de darlo por resuelto."},{"npc":"darven","texto":"Avísame si encuentras algo. Esta vez podremos corregirlo antes de que cause otro retraso."}],
		"lineas_tercera_etapa": [{"npc":"darven","texto":"El registro del camino queda actualizado. Si vuelve a deteriorarse, sabremos dónde empezar."},{"npc":"bruna","texto":"Y yo conservaré las medidas de las piezas. No tendremos que improvisar otra vez."},{"npc":"darven","texto":"Admito que tu insistencia ayudó a que revisáramos el tramo completo."},{"npc":"bruna","texto":"Y yo admito que mantener el paso vigilado mientras trabajaban fue útil. No estuvo mal coordinado."}],
"lineas_tercera_tension": [{"npc":"darven","texto":"El registro sigue incompleto. No puedo dar por resuelto el tramo sólo porque ahora parezca firme."},{"npc":"bruna","texto":"Y yo no voy a repetir una inspección cada vez que alguien dude de las piezas."},{"npc":"darven","texto":"No cuestiono tu trabajo. Necesito que el informe y la reparación coincidan."},{"npc":"bruna","texto":"Entonces revisemos ambos juntos. Pero esta vez no decidas antes de mirar."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "bruna_narel_evidencia",
		"tono_relacion": "cercana",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Bruna y Narel acuerdan contrastar mediciones y observaciones."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Separan las causas del daño con mejores evidencias."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Conservan un registro compartido para futuras revisiones."}],
		"npc_a": "bruna",
		"npc_b": "narel",
		"lineas": [
			{"npc":"narel","texto":"Tus observaciones sobre el eje coinciden con las marcas que registré en el camino."},
			{"npc":"bruna","texto":"No necesitabas una teoría complicada. La carga estaba mal distribuida y el terreno terminó de hacer el resto."},
			{"npc":"narel","texto":"Lo sé. Por eso separé las marcas observadas de la explicación que propuse."},
			{"npc":"bruna","texto":"Eso está bien. Si cambian las condiciones, revisamos la conclusión. No antes."}
		],
		"lineas_alternativas": [
			{"npc":"bruna","texto":"¿Terminaste de ordenar las notas de la carreta?"},
			{"npc":"narel","texto":"Sí. Añadí una sección para separar las observaciones nuevas de las anteriores."},
			{"npc":"bruna","texto":"Eso evitará que alguien confunda una medición vieja con el estado actual."},
			{"npc":"narel","texto":"Exactamente. Una anotación útil también debe indicar cuándo dejó de ser válida."}
		],
		"lineas_siguientes": [{"npc":"narel","texto":"Comparé las marcas nuevas con las primeras. La diferencia respalda la explicación del terreno."},{"npc":"bruna","texto":"¿Y la carga? ¿También la revisaste?"},{"npc":"narel","texto":"Sí. La distribución contribuyó, aunque por sí sola no explica todo el daño."},{"npc":"bruna","texto":"Entonces deja ambas causas en el informe. Así nadie simplifica el problema."}],
		"lineas_tercera_etapa": [{"npc":"bruna","texto":"Guardé una copia de las medidas que tomaste. Pueden servir para la próxima revisión."},{"npc":"narel","texto":"Las ordené por fecha y condición del terreno. Así podremos compararlas sin mezclar resultados."},{"npc":"bruna","texto":"Bien. La próxima vez que algo se rompa, tendremos un punto de partida."},{"npc":"narel","texto":"Y una razón para comprobar primero las piezas antes de formular una explicación."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "darven_saira_avisos",
		"tono_relacion": "prudente",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira y Darven establecen un canal para transmitir avisos fiables."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Los comerciantes reciben información más clara."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"La cooperación permite distribuir mejor las tareas de vigilancia."}],
		"npc_a": "darven",
		"npc_b": "saira",
		"lineas": [
			{"npc":"saira","texto":"Ya avisé a los comerciantes que suelen usar ese tramo. Algunos cambiarán la hora de salida."},
			{"npc":"darven","texto":"Agradezco que transmitieras el aviso sin exagerarlo. No hacía falta provocar alarma."},
			{"npc":"saira","texto":"Una ruta complicada ya es suficiente problema. No necesito inventar otro para que me escuchen."},
			{"npc":"darven","texto":"Si recibes noticias nuevas, tráelas al registro. Las contrastaremos antes de actuar."}
		],
		"lineas_alternativas": [
			{"npc":"saira","texto":"Un comerciante me preguntó si ya puede volver a usar el camino habitual."},
			{"npc":"darven","texto":"Puede pasar con precaución. La reparación completa todavía no está terminada."},
			{"npc":"saira","texto":"Le transmitiré eso. Es mejor una respuesta clara que un sí apresurado."},
			{"npc":"darven","texto":"Gracias. Así evitamos que alguien confunda una revisión con una reparación terminada."}
		],
		"lineas_siguientes": [{"npc":"saira","texto":"Los comerciantes ya están usando el aviso actualizado. Dos cambiaron sus horarios."},{"npc":"darven","texto":"La revisión terminó, pero mantendremos el registro por si vuelve a deteriorarse."},{"npc":"saira","texto":"Les diré que pueden retomar la ruta con cuidado y que avisen si notan algo."},{"npc":"darven","texto":"Eso basta. La información útil llega antes que los rumores."}],
		"lineas_tercera_etapa": [{"npc":"saira","texto":"Ya no tengo que repetir el mismo aviso a cada comerciante. La información está llegando por la ruta."},{"npc":"darven","texto":"Eso libera tiempo para vigilar otros tramos. Mantendré el registro abierto."},{"npc":"saira","texto":"Cuando encuentre una noticia útil, sabré dónde llevarla y qué detalles necesitas."},{"npc":"darven","texto":"Y yo sabré distinguir cuándo hace falta actuar y cuándo basta con informar. Es un buen acuerdo."}]
	},
	{
		"tipo_contenido":"historia",
		"clave": "elian_narel_hornada",
		"tono_relacion": "cordial",
		"efectos_etapa": [{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Elian y Narel comparten observaciones sobre la hornada."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Narel aporta notas y Elian explica el proceso práctico."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Acuerdan preparar juntos una nueva hornada."}],
		"npc_a": "elian",
		"npc_b": "narel",
		"lineas": [
			{"npc":"narel","texto":"La hornada que compartiste tenía una textura distinta. ¿Cambiaste la proporción de harina?" },
			{"npc":"elian","texto":"Un poco. Tuve que ajustar la receta con la cantidad que llegó."},
			{"npc":"narel","texto":"Anoté la proporción que mencionaste. Podría servir para comparar futuras tandas."},
			{"npc":"elian","texto":"Puedes anotarla, claro. Pero tendrás que probar el pan para saber si la comparación merece la pena."}
		],
		"lineas_alternativas": [
			{"npc":"elian","texto":"¿Sigues comparando las proporciones de aquella hornada?"},
			{"npc":"narel","texto":"Sólo las anoté para recordar cómo cambió la textura. No pretendo convertir el pan en un experimento."},
			{"npc":"elian","texto":"Menos mal. La próxima vez puedes ayudarme a amasar y sacar tus propias conclusiones."},
			{"npc":"narel","texto":"Acepto. Será una observación más directa que leer una descripción."}
		],
		"lineas_siguientes": [{"npc":"elian","texto":"Narel, guardé una hogaza de la receta ajustada. Quería que la probaras con calma."},{"npc":"narel","texto":"La textura es más uniforme. Esta vez no traje una libreta para anotarlo."},{"npc":"elian","texto":"Mejor. Puedes venir a comer sin convertir cada visita en una investigación."},{"npc":"narel","texto":"Lo intentaré. Aunque admito que la comparación sería interesante."}],
		"lineas_tercera_etapa": [{"npc":"elian","texto":"La receta quedó anotada junto a las observaciones de aquella hornada."},{"npc":"narel","texto":"Y añadí una nota: la textura también depende del tiempo de reposo. No todo estaba en la harina."},{"npc":"elian","texto":"Eso explica por qué la segunda tanda salió distinta. La próxima vez lo tendremos en cuenta."},{"npc":"narel","texto":"Me gustaría ayudar a prepararla. Así podremos comprobarlo sin depender sólo de las notas."}]
	}

]

const CONVERSACIONES_HABITANTES: Array[Dictionary] = [
	{
		"tipo_contenido":"historia",
		"clave":"mara_ivo_apoyo",
		"npc_a":"mara","npc_b":"ivo","tono_relacion":"prudente",
		"solo_ambiental_local":true,
		"efectos_etapa":[{"confianza":0.0,"tension":0.0,"colaboracion":0.5,"resumen":"Mara acompaña a Ivo sin tratarlo como alguien incapaz."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Ivo acepta que sus amigos lo acompañen cuando lo necesita."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Mara e Ivo encuentran una forma cómoda de compartir sus paseos."}],
		"lineas":[{"npc":"mara","texto":"Ivo, ¿te cansaste otra vez? Si quieres, nos quedamos un rato."},{"npc":"ivo","texto":"Un poco. Pensé que llegaba hasta la plaza, pero me confié."},{"npc":"mara","texto":"No pasa nada. Yo también quería sentarme un rato."},{"npc":"ivo","texto":"Entonces no te estoy arruinando el paseo. Igual me gusta que me invites."}],
		"lineas_siguientes":[{"npc":"ivo","texto":"Hoy sí quiero ir a la panadería, pero no sé si me alcance para volver caminando."},{"npc":"mara","texto":"Vamos juntos. Si te cansas, paramos y vemos qué hacemos."},{"npc":"ivo","texto":"Ya, trato. Pero esta vez el pan lo elijo yo."},{"npc":"mara","texto":"Mientras no elijas el más duro, acepto. Y no tienes que devolverme cada favor."}],
		"lineas_tercera_etapa":[{"npc":"mara","texto":"Te veo con más ánimo hoy."},{"npc":"ivo","texto":"Dormí bien. No es que ya pueda correr hasta el castillo, pero la plaza no me queda tan lejos."},{"npc":"mara","texto":"Entonces vamos hasta allá. Y si después quieres volver, volvemos."},{"npc":"ivo","texto":"Hecho. Me gusta que podamos hacer planes sin convertirlos en un gran asunto."}]
	},
	{
		"tipo_contenido":"historia",
		"clave":"nima_ivo_investigacion",
		"npc_a":"nima","npc_b":"ivo","tono_relacion":"cercana",
		"solo_ambiental_local":true,
		"requiere_progreso":{"clave":"mara_ivo_apoyo","etapa":3},
		"efectos_etapa":[{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima comienza a registrar cuándo aparece el cansancio de Ivo."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima contrasta sus notas con observaciones de Ivo y sus amigos."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Nima decide consultar a otros conocedores antes de sacar conclusiones."}],
		"lineas":[{"npc":"nima","texto":"Ivo, ¿te puedo preguntar algo? Quiero anotar cuándo te cansas, si no te molesta."},{"npc":"ivo","texto":"Sí, claro. A veces ni yo sé explicar por qué me canso, pero te cuento lo que recuerde."},{"npc":"nima","texto":"Gracias. Anotaré lo que me cuentes; si alguna pregunta te incomoda, la dejamos."},{"npc":"ivo","texto":"Me parece bien. Así puedo ayudarte sin darle tantas vueltas."}],
		"lineas_siguientes":[{"npc":"nima","texto":"Estuve revisando las notas. No encontré una sola cosa que explique todos los días."},{"npc":"ivo","texto":"Tiene sentido. Hay días en que estoy mejor y otros en que cruzar la plaza ya me cuesta."},{"npc":"nima","texto":"Eso quería entender. Voy a consultar a alguien con más experiencia antes de sacar conclusiones."},{"npc":"ivo","texto":"Vale. Por hoy dejemos el cuaderno. ¿Te apetece que nos sentemos un rato?"}],
		"lineas_tercera_etapa":[{"npc":"nima","texto":"Hablé con alguien que conoce mejor el tema. Me dio algunas ideas, aunque todavía no hay una respuesta clara."},{"npc":"ivo","texto":"No esperaba que lo resolvieras tan rápido. Gracias por tomarte el tiempo."},{"npc":"nima","texto":"Me interesa entender qué te pasa, pero también quiero que podamos hablar de cualquier otra cosa."},{"npc":"ivo","texto":"Entonces cuéntame qué has hecho estos días. Hoy no hace falta tomar notas."}]
	},
	{
		"tipo_contenido":"historia",
		"clave":"saira_ivo_contacto",
		"npc_a":"saira","npc_b":"ivo","tono_relacion":"cordial",
		"solo_ambiental_local":true,
		"requiere_progreso":{"clave":"nima_ivo_investigacion","etapa":3},
		"efectos_etapa":[{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira ofrece consultar a un vendedor itinerante sobre un tratamiento para Ivo."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira consigue información sobre el vendedor y su próxima visita."},{"confianza":0.5,"tension":0.0,"colaboracion":0.5,"resumen":"Saira comparte el contacto y acuerda ayudar a conseguir el remedio adecuado."}],
		"lineas":[{"npc":"saira","texto":"Me contaron que sigues cansándote más de la cuenta. Conozco a alguien que quizá pueda orientarnos."},{"npc":"ivo","texto":"¿Quién te lo comentó?"},{"npc":"saira","texto":"Un viajero con el que hablé en el camino. Me preguntó si conocía a alguien que pudiera orientarte; no le conté nada más."},{"npc":"ivo","texto":"Ah, vale. Si conoce a alguien que pueda ayudarme, me gustaría saberlo."}],
		"lineas_siguientes":[{"npc":"saira","texto":"Hablé con el vendedor. Va a revisar qué trae la próxima vez que pase por Torres."},{"npc":"ivo","texto":"¿Crees que tendrá algo que pueda servirme?"},{"npc":"saira","texto":"No te voy a prometer que tenga una solución. Primero veamos qué trae y después averiguamos si te sirve."},{"npc":"ivo","texto":"Me parece bien. Gracias por preguntar, Saira."}],
		"lineas_tercera_etapa":[{"npc":"saira","texto":"Ya sé cómo encontrar al vendedor. Cuando vuelva, te aviso para que hables con él directamente."},{"npc":"ivo","texto":"Gracias por haberte movido para averiguar todo esto."},{"npc":"saira","texto":"Me lo agradeces cuando sepamos si sirvió de algo. Vamos paso a paso."},{"npc":"ivo","texto":"Ya. Y cuando pueda, te devuelvo la mano con el comercio."}]
	}
]

var _world_atmosphere: WorldAtmosphere = null
var _zone_manager: Node = null
var _game_state: Node = null
var _relationship_system: RelationshipSystemService = null
var _mission_manager: MissionManagerService = null
var _progreso_parejas: Dictionary = {}
var _npc_por_id: Dictionary = {}
var _acercamiento_activo: Dictionary = {}
var _intentos_acercamiento_hasta: Dictionary = {}
var _tiempo_sistema := 0.0
var _ultima_conversacion_reunion := -1000.0
var _temporizador_busqueda := 0.0
var _temporizador_linea := 0.0
var _conversacion_activa: Dictionary = {}
var _indice_linea := 0
var _jugador_observando_conversacion := false
var _npc_por_nombre: Dictionary = {}
var _bubble_presenter: NPCConversationBubblePresenter = NPC_CONVERSATION_BUBBLE_PRESENTER.new()
var _vistas_por_dia: Dictionary = {}
var _objeto_evento_diario: Node2D = null
var _zona_objeto_evento: Node2D = null
var _temporizador_saludos := 0.0
var _saludos_espontaneos: Dictionary = {}
var _reacciones_evento_vistas: Dictionary = {}
var _reacciones_jugador: Dictionary = {}
var _recuerdo_ambiental_activo: Dictionary = {}
var _temporizador_reaccion_jugador := 0.0
var _posicion_jugador_reaccion_anterior := Vector2.ZERO
var _tiene_posicion_jugador_reaccion := false


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	game_state: Node = null,
	relationship_system: RelationshipSystemService = null,
	mission_manager: MissionManagerService = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_game_state = game_state
	_relationship_system = relationship_system
	_mission_manager = mission_manager
	add_to_group("npc_conversation_system")
	if is_instance_valid(_game_state) and _game_state.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = _game_state.call("obtener_conversaciones_npc")
		_progreso_parejas = progreso_variant.duplicate(true) if progreso_variant is Dictionary else {}
	if is_instance_valid(_mission_manager) and not _mission_manager.mision_aceptada.is_connected(_al_mision_aceptada):
		_mission_manager.mision_aceptada.connect(_al_mision_aceptada)
	if not Events.notification_pushed.is_connected(_al_aviso_mundo_para_npcs):
		Events.notification_pushed.connect(_al_aviso_mundo_para_npcs)


func actualizar(
	delta: float,
	jugador: Node2D,
	dialogo: Variant,
	gestor_misiones: Node
) -> void:
	_tiempo_sistema += maxf(delta, 0.0)
	if not is_instance_valid(_zone_manager):
		# Si el gestor de zona desaparece durante una conversación (cambio de
		# escena, reconstrucción o retirada del reino), liberar también a sus
		# participantes. Ocultar las burbujas no elimina sus marcas de bloqueo.
		_cancelar_acercamiento()
		_finalizar_conversacion()
		_cancelar_recuerdo_ambiental()
		_ocultar_burbujas()
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		_cancelar_acercamiento()
		_cancelar_recuerdo_ambiental()
		_finalizar_conversacion()
		return
	if not is_instance_valid(_world_atmosphere):
		# Sin reloj de mundo no pueden avanzar las iniciativas ni los encuentros.
		# Liberamos sus participantes antes de salir para evitar bloqueos al
		# reconstruir o retirar el contexto de la zona.
		_cancelar_acercamiento()
		_finalizar_conversacion()
		_cancelar_recuerdo_ambiental()
		_ocultar_burbujas()
		return
	if (
		not _conversacion_activa.is_empty()
		or not _acercamiento_activo.is_empty()
		or (is_instance_valid(dialogo) and dialogo.esta_abierto())
	):
		_cancelar_recuerdo_ambiental()
	else:
		_actualizar_recuerdo_ambiental(delta)
	var tiempo_actual := _world_atmosphere.obtener_tiempo()
	if tiempo_actual.get("calendario_cargado", false):
		_restaurar_objeto_evento_diario(tiempo_actual)

	if not _conversacion_activa.is_empty():
		_actualizar_conversacion(delta, jugador, dialogo)
		return
	if not _acercamiento_activo.is_empty():
		_actualizar_acercamiento(delta, jugador, dialogo)
		return

	_actualizar_saludos_espontaneos(delta)
	_actualizar_reacciones_al_jugador(delta, jugador, dialogo)

	_temporizador_busqueda += delta
	if _temporizador_busqueda < INTERVALO_BUSQUEDA:
		return
	_temporizador_busqueda = 0.0

	if not is_instance_valid(jugador) or not jugador.is_inside_tree():
		return
	if is_instance_valid(dialogo) and dialogo.esta_abierto():
		return

	if _buscar_conversacion_reunion_nocturna(jugador, tiempo_actual):
		return
	if _actualizar_iniciativas(jugador, dialogo, gestor_misiones):
		return
	_buscar_conversacion(jugador)


## Permite que el jugador presencie la conversación activa al interactuar
## con cualquiera de sus participantes. No abre un diálogo individual ni
## reinicia la intervención que ya está en curso.
func intentar_observar_conversacion(npc_interactuado: Creature, jugador: Node2D, gestor_misiones: Node) -> bool:
	if not is_instance_valid(npc_interactuado) or not is_instance_valid(jugador):
		return false
	if not npc_interactuado.is_in_group("torres_game_npc"):
		return false
	if not is_instance_valid(_zone_manager) or str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		return false
	if not is_instance_valid(_world_atmosphere) or not _mision_carreta_completada(gestor_misiones):
		return false

	var nombre := npc_interactuado.get_nombre_visual().strip_edges().to_lower()
	if not _conversacion_activa.is_empty():
		var participa := (
			nombre == str(_conversacion_activa.get("npc_a", ""))
			or nombre == str(_conversacion_activa.get("npc_b", ""))
			or nombre == str(_conversacion_activa.get("npc_c", ""))
		)
		if participa:
			# La burbuja de la intervención actual puede haberse ocultado si el
			# jugador estaba lejos. Se vuelve a mostrar sin reiniciar su tiempo.
			_jugador_observando_conversacion = true
			_mostrar_linea_actual(false)
			return true
		return false

	if not _world_atmosphere.obtener_tiempo().get("calendario_cargado", false):
		return false
	_obtener_npcs_torres()
	for conversacion in CONVERSACIONES:
		if nombre != str(conversacion.get("npc_a", "")) and nombre != str(conversacion.get("npc_b", "")):
			continue
		var progreso_variant: Variant = _progreso_parejas.get(str(conversacion.get("clave", "")), {})
		var progreso: Dictionary = progreso_variant if progreso_variant is Dictionary else {}
		if int(progreso.get("etapa", 0)) >= 3:
			continue
		var npc_a := _npc_por_nombre.get(str(conversacion.get("npc_a", ""))) as Creature
		var npc_b := _npc_por_nombre.get(str(conversacion.get("npc_b", ""))) as Creature
		if not _npc_puede_participar_historia(npc_a, npc_b):
			continue
		if not _distancia_historia_valida(npc_a, npc_b):
			continue
		if jugador.global_position.distance_to(npc_a.global_position) > DISTANCIA_JUGADOR and jugador.global_position.distance_to(npc_b.global_position) > DISTANCIA_JUGADOR:
			continue
		var tiempo := _world_atmosphere.obtener_tiempo()
		var evento := conversacion.duplicate(true)
		evento["_vista_diaria_clave"] = str(conversacion.get("clave", ""))
		evento["_vista_diaria_dia"] = "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]
		_iniciar_conversacion(evento)
		return true
	return false



## Permite que el jugador intervenga en una conversación ambiental sin sustituir
## la cadena entre NPC. El diálogo modal pausa el avance de las burbujas y,
## al cerrarse, la conversación continúa desde la intervención siguiente.
func intentar_intervenir_conversacion(npc_interactuado: Creature, jugador: Node2D, dialogo: Variant) -> bool:
	if _conversacion_activa.is_empty():
		return false
	if not is_instance_valid(npc_interactuado) or not is_instance_valid(jugador) or not is_instance_valid(dialogo):
		return false
	if dialogo.esta_abierto() or not npc_interactuado.is_inside_tree():
		return false

	var nombre := npc_interactuado.get_nombre_visual().strip_edges().to_lower()
	var npc_a_nombre := str(_conversacion_activa.get("npc_a", ""))
	var npc_b_nombre := str(_conversacion_activa.get("npc_b", ""))
	var npc_c_nombre := str(_conversacion_activa.get("npc_c", ""))
	if nombre != npc_a_nombre and nombre != npc_b_nombre and nombre != npc_c_nombre:
		return false

	var npc_a := _npc_por_nombre.get(npc_a_nombre) as Creature
	var npc_b := _npc_por_nombre.get(npc_b_nombre) as Creature
	var npc_c: Creature = null
	if not npc_c_nombre.is_empty():
		npc_c = _npc_por_nombre.get(npc_c_nombre) as Creature
	if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
		return false
	if not npc_c_nombre.is_empty() and not _npc_puede_conversar(npc_c):
		return false
	var cerca_de_participantes := (
		jugador.global_position.distance_to(npc_a.global_position) <= DISTANCIA_JUGADOR + 48.0
		or jugador.global_position.distance_to(npc_b.global_position) <= DISTANCIA_JUGADOR + 48.0
	)
	if is_instance_valid(npc_c):
		cerca_de_participantes = cerca_de_participantes or jugador.global_position.distance_to(npc_c.global_position) <= DISTANCIA_JUGADOR + 48.0
	if not cerca_de_participantes:
		return false

	var otros_nombres := PackedStringArray()
	for participante_nombre in [npc_a_nombre, npc_b_nombre, npc_c_nombre]:
		if not participante_nombre.is_empty() and participante_nombre != nombre:
			otros_nombres.append(participante_nombre)
	var otro_nombre := " y ".join(otros_nombres)
	var nombre_visible := npc_interactuado.get_nombre_visual()
	var respuestas: Array[Dictionary] = _crear_respuestas_intervencion(nombre)
	var datos_dialogo := {
		"clave": "intervencion_social_%s_%s_%d" % [nombre, otro_nombre, int(Time.get_unix_time_from_system())],
		"lineas": [
			{"hablante": nombre_visible, "texto": "Llegaste justo mientras hablábamos. ¿Qué te parece lo que alcanzaste a escuchar?"},
		],
		"respuestas": respuestas,
		"_iniciativa_npc": true
	}
	if not dialogo.abrir_iniciativa_npc(datos_dialogo, npc_interactuado):
		return false

	_ocultar_burbujas()
	return true


func _crear_respuestas_intervencion(nombre_npc: String, otro_nombre: String = "") -> Array[Dictionary]:
	var respuestas: Array[Dictionary] = []
	var nombre := nombre_npc.strip_edges().to_lower()
	var respuesta_interes := "Sí, es un tema que nos importa. Me alegra que te interese."
	var respuesta_pregunta := "Lo estábamos comentando porque surgió mientras hablábamos. Podemos contarte más."
	var respuesta_opinion := "Puede ser. Cada uno lo ve desde su experiencia, y está bien escucharlo."
	var despedida := "Claro, no te preocupes. Ya seguiremos hablando. ¡Nos vemos!"

	match nombre:
		"elian":
			respuesta_interes = "¡Sí! A veces uno empieza hablando de una cosa y termina descubriendo otra. Me alegra que te unas."
			respuesta_pregunta = "Lo comentábamos porque nos pareció importante. Si quieres, te cuento cómo llegamos a ese tema."
			respuesta_opinion = "No lo había pensado de esa manera. Está bien escuchar otra perspectiva; así la conversación se pone más interesante."
			despedida = "¡Claro! No te preocupes, ya tendremos tiempo de conversar. ¡Nos vemos!"
		"bruna":
			respuesta_interes = "Es un asunto que merece atención. Si te interesa, puedes quedarte a escuchar."
			respuesta_pregunta = "Surgió mientras hablábamos. Prefiero explicar los detalles antes de sacar conclusiones."
			respuesta_opinion = "Puede que tengas razón. Habría que comprobarlo antes de decidir."
			despedida = "De acuerdo. Nos vemos luego."
		"darven":
			respuesta_interes = "Es bueno que prestes atención. Estas cosas conviene hablarlas con calma."
			respuesta_pregunta = "Lo comentábamos por una situación reciente. Puedo explicarte lo que sabemos cuando terminemos aquí."
			respuesta_opinion = "Es una posibilidad. La tendré en cuenta, aunque primero habrá que revisar los hechos."
			despedida = "Está bien. Que tengas buen día."
		"saira":
			respuesta_interes = "¡Claro! Siempre viene bien escuchar a alguien más. Las conversaciones no tienen por qué ser de dos."
			respuesta_pregunta = "La historia tiene un poco más de contexto. Si quieres, después te cuento cómo empezó."
			respuesta_opinion = "¡Mira, eso no lo había considerado! Tendré que acordarme la próxima vez que salga de viaje."
			despedida = "¡Nos vemos! Ya nos pondremos al día."
		"narel":
			respuesta_interes = "Me parece bien que preguntes. Escuchar distintas observaciones ayuda a entender mejor el asunto."
			respuesta_pregunta = "Estábamos comparando lo que sabemos con lo que todavía no hemos podido comprobar."
			respuesta_opinion = "Es una observación válida. La anotaré como otra posibilidad, no como una conclusión."
			despedida = "De acuerdo. Espero que podamos continuar esta conversación en otro momento."
		"mara":
			respuesta_interes = "Sí, claro. Si quieres, puedes quedarte un rato con nosotros."
			respuesta_pregunta = "Estábamos hablando de algo que nos dejó pensando. Te podemos contar con calma."
			respuesta_opinion = "Puede ser. No lo había mirado desde ese lado."
			despedida = "Está bien. Gracias por acercarte. Nos vemos luego."
		"ivo":
			respuesta_interes = "Sí, quédate si quieres. Nos viene bien un rato de compañía."
			respuesta_pregunta = "Salió el tema mientras hablábamos. No es nada urgente; te contamos."
			respuesta_opinion = "No lo había pensado así. A veces ayuda escuchar otra forma de verlo."
			despedida = "Ya, nos vemos después. Voy a tomarme un descanso."
		"nima":
			respuesta_interes = "Claro. Siempre sirve escuchar otra observación."
			respuesta_pregunta = "Estábamos comparando lo que sabemos con lo que todavía no hemos podido comprobar."
			respuesta_opinion = "Es una posibilidad. Habría que ver si los hechos la respaldan."
			despedida = "De acuerdo. Seguiremos hablando en otro momento."

	respuestas.append({
		"clave": "intervencion_comentar",
		"texto": "Comentar que te parece interesante",
		"jugador": "Me parece interesante lo que están hablando.",
		"respuesta": respuesta_interes,
		"importancia": 0.5
	})
	respuestas.append({
		"clave": "intervencion_preguntar",
		"texto": "Preguntar de qué se trata",
		"jugador": "¿Cómo empezó esta conversación? ¿De qué estaban hablando?",
		"respuesta": respuesta_pregunta,
		"importancia": 0.5
	})
	respuestas.append({
		"clave": "intervencion_opinar",
		"texto": "Dar tu propia opinión",
		"jugador": "Desde mi punto de vista, también podría haber otra explicación.",
		"respuesta": respuesta_opinion,
		"importancia": 0.75
	})
	respuestas.append({
		"clave": "intervencion_despedida",
		"texto": "Dejarlos continuar",
		"jugador": "Bueno, los dejo seguir conversando. ¡Nos vemos!",
		"respuesta": despedida,
		"despedida": true
	})
	return respuestas


## Guarda el origen de cada encargo aceptado para que el mismo NPC pueda
## interesarse por el progreso en el momento adecuado.
func _al_mision_aceptada(mision: Dictionary) -> void:
	var personaje_id := str(mision.get("npc_origen_personaje_game_id", "")).strip_edges()
	var mision_id := str(mision.get("id", "")).strip_edges()
	if personaje_id.is_empty() or mision_id.is_empty() or not is_instance_valid(_world_atmosphere):
		return
	var tiempo := _world_atmosphere.obtener_tiempo()
	if not tiempo.get("calendario_cargado", false):
		return
	var hora := float(tiempo.get("hora_del_dia", 12.0))
	var dias_espera := maxi(0, int(mision.get("seguimiento_dias", mision.get("duracion_dias", 0))))
	if dias_espera <= 0:
		var plazo := str(mision.get("plazo", mision.get("duracion", mision.get("tipo_plazo", mision.get("tipo", ""))))).to_lower()
		var objetivos_variant: Variant = mision.get("objetivos", [])
		var cantidad_objetivos := 0
		if objetivos_variant is Array:
			cantidad_objetivos = (objetivos_variant as Array).size()
		if plazo.contains("largo") or plazo.contains("seman") or plazo.contains("principal") or cantidad_objetivos >= 3:
			dias_espera = 3
	var iniciativas := _obtener_iniciativas()
	var misiones_variant: Variant = iniciativas.get("misiones", {})
	var misiones: Dictionary = misiones_variant.duplicate(true) if misiones_variant is Dictionary else {}
	misiones[mision_id] = {
		"personaje_id": personaje_id,
		"mision_id": mision_id,
		"nombre": str(mision.get("nombre", "el encargo")),
		"dia_aceptacion": int(tiempo.get("dia", 1)),
		"anio_aceptacion": int(tiempo.get("anio", 0)),
		"hora_aceptacion": hora,
		"dias_espera": dias_espera,
		"seguimiento_realizado": false
	}
	iniciativas["misiones"] = misiones
	_guardar_iniciativas(iniciativas)


func _obtener_iniciativas() -> Dictionary:
	var iniciativas_variant: Variant = _progreso_parejas.get("_iniciativas", {})
	return iniciativas_variant.duplicate(true) if iniciativas_variant is Dictionary else {}


func _guardar_iniciativas(iniciativas: Dictionary) -> void:
	_progreso_parejas["_iniciativas"] = iniciativas.duplicate(true)
	if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
		_game_state.call("guardar_conversaciones_npc", _progreso_parejas)


func _actualizar_iniciativas(
	jugador: Node2D,
	dialogo: Variant,
	gestor_misiones: Node
) -> bool:
	if not is_instance_valid(jugador) or not jugador.is_inside_tree() or not is_instance_valid(dialogo):
		return false
	if jugador is CharacterBody2D and (jugador as CharacterBody2D).velocity.length() > 8.0:
		return false
	if dialogo.esta_abierto():
		return false
	var tiempo := _world_atmosphere.obtener_tiempo()
	if not tiempo.get("calendario_cargado", false):
		return false
	_obtener_npcs_torres()
	var iniciativas := _obtener_iniciativas()
	if not _puede_iniciar_iniciativa_global(iniciativas, tiempo):
		return false

	var misiones_variant: Variant = iniciativas.get("misiones", {})
	var misiones: Dictionary = misiones_variant if misiones_variant is Dictionary else {}
	for mision_id_variant in misiones.keys():
		var mision_id := str(mision_id_variant)
		var registro_variant: Variant = misiones.get(mision_id, {})
		if not registro_variant is Dictionary:
			continue
		var registro := registro_variant as Dictionary
		if registro.get("seguimiento_realizado", false):
			continue
		if not _seguimiento_mision_vencido(registro, tiempo):
			continue
		if not is_instance_valid(gestor_misiones) or not gestor_misiones.has_method("obtener_estado_mision"):
			continue
		var estado_mision: Dictionary = gestor_misiones.call("obtener_estado_mision", mision_id)
		if estado_mision.is_empty():
			continue
		var estado := str(estado_mision.get("estado", ""))
		if estado != "activa" and estado != "completada" and estado != "reclamada":
			continue
		var npc := _npc_por_id.get(str(registro.get("personaje_id", ""))) as Creature
		if not _npc_puede_acercarse(npc):
			continue
		var distancia := jugador.global_position.distance_to(npc.global_position)
		if distancia > DISTANCIA_BUSQUEDA_INICIATIVA or _esta_en_enfriamiento_acercamiento(npc.get_personaje_game_id()):
			continue
		var datos_dialogo := _crear_dialogo_seguimiento_mision(npc, mision_id, registro, estado == "completada" or estado == "reclamada")
		if _intentar_iniciativa_o_acercamiento(npc, jugador, dialogo, datos_dialogo, "mision", mision_id, registro, tiempo):
			return true

	var ultima_variant: Variant = iniciativas.get("ultima_iniciativa_dia", {})
	var ultima: Dictionary = ultima_variant if ultima_variant is Dictionary else {}
	var dia_actual := _clave_dia(tiempo)
	for npc_variant in _npc_por_id.values():
		if not npc_variant is Creature:
			continue
		var personaje := npc_variant as Creature
		if not _npc_puede_acercarse(personaje):
			continue
		var personaje_id := personaje.get_personaje_game_id().strip_edges()
		if personaje_id.is_empty() or str(ultima.get(personaje_id, "")) == dia_actual:
			continue
		if _esta_en_enfriamiento_acercamiento(personaje_id):
			continue
		if not is_instance_valid(_relationship_system):
			continue
		var relacion := _relationship_system.obtener_relacion(personaje_id)
		if float(relacion.get("amistad", 0.0)) < AMISTAD_INICIATIVA_MINIMA and float(relacion.get("afecto", 0.0)) < AFECTO_INICIATIVA_MINIMO:
			continue
		var dia_ultima := str(ultima.get(personaje_id, ""))
		if not dia_ultima.is_empty() and _dias_entre_claves(dia_ultima, tiempo) < 2:
			continue
		if jugador.global_position.distance_to(personaje.global_position) > DISTANCIA_BUSQUEDA_INICIATIVA:
			continue
		var datos_amigo := _crear_dialogo_iniciativa_amigo(personaje, tiempo)
		if _intentar_iniciativa_o_acercamiento(personaje, jugador, dialogo, datos_amigo, "amistad", "", {}, tiempo):
			return true
	return false


func _npc_puede_acercarse(npc: Creature) -> bool:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	if npc.get_meta("rutina_en_edificio", false) or npc.get_meta("rutina_en_transito", false):
		return false
	if npc.get_meta("acercamiento_social_activo", false) or npc.velocity.length() > 5.0:
		return false
	return true


func _intentar_iniciativa_o_acercamiento(
	npc: Creature,
	jugador: Node2D,
	dialogo: Variant,
	datos_dialogo: Dictionary,
	tipo: String,
	mision_id: String,
	registro_mision: Dictionary,
	tiempo: Dictionary
) -> bool:
	var distancia := jugador.global_position.distance_to(npc.global_position)
	if distancia <= DISTANCIA_INICIATIVA:
		if not dialogo.abrir_iniciativa_npc(datos_dialogo, npc):
			return false
		_registrar_iniciativa_realizada(npc, tipo, mision_id, registro_mision, tiempo)
		return true

	var sistema_rutinas := get_tree().get_first_node_in_group("npc_schedule_system") as NPCScheduleSystem
	if not is_instance_valid(sistema_rutinas):
		return false
	if not sistema_rutinas.iniciar_acercamiento_social(npc, jugador):
		_intentos_acercamiento_hasta[npc.get_personaje_game_id()] = _tiempo_sistema + 20.0
		return false
	_acercamiento_activo = {
		"npc": npc,
		"jugador_inicio": jugador.global_position,
		"tiempo_restante": TIEMPO_MAX_ACERCAMIENTO,
		"datos_dialogo": datos_dialogo.duplicate(true),
		"tipo": tipo,
		"mision_id": mision_id,
		"registro_mision": registro_mision.duplicate(true),
		"personaje_id": npc.get_personaje_game_id(),
		"dialogo_iniciado": false
	}
	return true


func _actualizar_acercamiento(delta: float, jugador: Node2D, dialogo: Variant) -> void:
	var npc := _acercamiento_activo.get("npc") as Creature
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_alive:
		# La muerte o retirada del participante invalida el acercamiento incluso
		# si el diálogo todavía permanece abierto.
		_cancelar_acercamiento()
		return
	if _acercamiento_activo.get("dialogo_iniciado", false):
		if is_instance_valid(dialogo) and dialogo.esta_abierto():
			return
		_finalizar_acercamiento()
		return
	if not is_instance_valid(jugador) or not jugador.is_inside_tree() or not is_instance_valid(dialogo):
		_cancelar_acercamiento()
		return
	if dialogo.esta_abierto():
		_cancelar_acercamiento()
		return
	if not npc.is_alive or not npc.is_visible_in_tree():
		_cancelar_acercamiento()
		return
	if npc.get_meta("rutina_en_edificio", false) or npc.get_meta("rutina_en_transito", false):
		_cancelar_acercamiento()
		return
	if jugador is CharacterBody2D and (jugador as CharacterBody2D).velocity.length() > 8.0:
		_cancelar_acercamiento()
		return
	var posicion_inicial: Vector2 = _acercamiento_activo.get("jugador_inicio", jugador.global_position)
	if jugador.global_position.distance_to(posicion_inicial) > 72.0:
		_cancelar_acercamiento()
		return
	_acercamiento_activo["tiempo_restante"] = float(_acercamiento_activo.get("tiempo_restante", TIEMPO_MAX_ACERCAMIENTO)) - maxf(delta, 0.0)
	if jugador.global_position.distance_to(npc.global_position) <= DISTANCIA_LLEGADA_INICIATIVA:
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento != null:
			movimiento.detener_por_rutina()
		var datos_dialogo_variant: Variant = _acercamiento_activo.get("datos_dialogo", {})
		var datos_dialogo: Dictionary = datos_dialogo_variant if datos_dialogo_variant is Dictionary else {}
		if dialogo.abrir_iniciativa_npc(datos_dialogo, npc):
			_acercamiento_activo["dialogo_iniciado"] = true
			var tiempo := _world_atmosphere.obtener_tiempo()
			_registrar_iniciativa_realizada(
				npc,
				str(_acercamiento_activo.get("tipo", "")),
				str(_acercamiento_activo.get("mision_id", "")),
				_acercamiento_activo.get("registro_mision", {}) as Dictionary,
				tiempo
			)
			return
		_cancelar_acercamiento()
		return
	var movimiento_actual := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if float(_acercamiento_activo.get("tiempo_restante", 0.0)) <= 0.0 or (movimiento_actual != null and movimiento_actual.rutina_terminada()):
		_cancelar_acercamiento()


func _registrar_iniciativa_realizada(
	npc: Creature,
	tipo: String,
	mision_id: String,
	registro_mision: Dictionary,
	tiempo: Dictionary
) -> void:
	var iniciativas := _obtener_iniciativas()
	if tipo == "mision":
		var misiones_variant: Variant = iniciativas.get("misiones", {})
		var misiones: Dictionary = misiones_variant if misiones_variant is Dictionary else {}
		var registro := registro_mision.duplicate(true)
		registro["seguimiento_realizado"] = true
		misiones[mision_id] = registro
		iniciativas["misiones"] = misiones
	elif tipo == "amistad":
		var ultima_variant: Variant = iniciativas.get("ultima_iniciativa_dia", {})
		var ultima: Dictionary = ultima_variant if ultima_variant is Dictionary else {}
		ultima[npc.get_personaje_game_id()] = _clave_dia(tiempo)
		iniciativas["ultima_iniciativa_dia"] = ultima
	_registrar_iniciativa_global(iniciativas, tiempo)
	_guardar_iniciativas(iniciativas)


func _esta_en_enfriamiento_acercamiento(personaje_id: String) -> bool:
	return _tiempo_sistema < float(_intentos_acercamiento_hasta.get(personaje_id, 0.0))


func _cancelar_acercamiento() -> void:
	if _acercamiento_activo.is_empty():
		return
	var npc := _acercamiento_activo.get("npc") as Creature
	var personaje_id := str(_acercamiento_activo.get("personaje_id", ""))
	if not _acercamiento_activo.get("dialogo_iniciado", false) and not personaje_id.is_empty():
		_intentos_acercamiento_hasta[personaje_id] = _tiempo_sistema + 20.0
	if is_instance_valid(npc):
		var sistema_rutinas := get_tree().get_first_node_in_group("npc_schedule_system") as NPCScheduleSystem
		if is_instance_valid(sistema_rutinas):
			sistema_rutinas.finalizar_acercamiento_social(npc)
	_acercamiento_activo.clear()


func _finalizar_acercamiento() -> void:
	var npc := _acercamiento_activo.get("npc") as Creature
	if is_instance_valid(npc):
		var sistema_rutinas := get_tree().get_first_node_in_group("npc_schedule_system") as NPCScheduleSystem
		if is_instance_valid(sistema_rutinas):
			sistema_rutinas.finalizar_acercamiento_social(npc)
	_acercamiento_activo.clear()


func _puede_iniciar_iniciativa_global(iniciativas: Dictionary, tiempo: Dictionary) -> bool:
	var ultima_variant: Variant = iniciativas.get("ultima_global", {})
	if not ultima_variant is Dictionary:
		return true
	var ultima := ultima_variant as Dictionary
	if str(ultima.get("dia", "")) != _clave_dia(tiempo):
		return true
	return float(tiempo.get("hora_del_dia", 0.0)) - float(ultima.get("hora", 0.0)) >= 4.0


func _registrar_iniciativa_global(iniciativas: Dictionary, tiempo: Dictionary) -> void:
	iniciativas["ultima_global"] = {
		"dia": _clave_dia(tiempo),
		"hora": float(tiempo.get("hora_del_dia", 0.0))
	}


func _seguimiento_mision_vencido(registro: Dictionary, tiempo: Dictionary) -> bool:
	var dias_espera := maxi(0, int(registro.get("dias_espera", 0)))
	var dias_transcurridos := _dias_transcurridos(
		int(registro.get("anio_aceptacion", 0)),
		int(registro.get("dia_aceptacion", 1)),
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1))
	)
	var hora_actual := float(tiempo.get("hora_del_dia", 0.0))
	if dias_espera > 0:
		return dias_transcurridos >= dias_espera and hora_actual >= 8.0
	var hora_aceptacion := float(registro.get("hora_aceptacion", 12.0))
	var dias_hasta_consulta := 1 if hora_aceptacion >= 18.0 else 0
	return dias_transcurridos >= dias_hasta_consulta and hora_actual >= 18.0


func _dias_transcurridos(anio_inicio: int, dia_inicio: int, anio_actual: int, dia_actual: int) -> int:
	if anio_actual < anio_inicio:
		return 0
	if anio_actual == anio_inicio:
		return maxi(0, dia_actual - dia_inicio)
	return maxi(0, (anio_actual - anio_inicio) * 365 + dia_actual - dia_inicio)


func _clave_dia(tiempo: Dictionary) -> String:
	return "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]


func _dias_entre_claves(clave: String, tiempo: Dictionary) -> int:
	var partes := clave.split(":")
	if partes.size() != 2:
		return 999
	return _dias_transcurridos(int(partes[0]), int(partes[1]), int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1)))


func _crear_dialogo_seguimiento_mision(
	npc: Creature,
	mision_id: String,
	registro: Dictionary,
	completada: bool
) -> Dictionary:
	var nombre := npc.get_nombre_visual()
	var mision := str(registro.get("nombre", "el encargo"))
	var pregunta := "¿Cómo te ha ido con " + mision + "? No quería estar preguntándote a cada rato, pero me acordé del encargo."
	if completada:
		pregunta = "Me enteré de que terminaste " + mision + ". ¿Cómo te fue al final?"
	match nombre.to_lower():
		"elian":
			pregunta = "Hola, me acordé del encargo de " + mision + ". ¿Cómo te está yendo? Espero que no te haya dado demasiados problemas."
		"bruna":
			pregunta = "Una cosa: ¿cómo va " + mision + "? Prefiero preguntar antes de dar por hecho que todo salió bien."
		"darven":
			pregunta = "Quería hacer seguimiento de " + mision + ". ¿Todo marcha según lo previsto o surgió algún inconveniente?"
		"saira":
			pregunta = "¡Justo quería preguntarte por " + mision + "! ¿Cómo va todo? No me gusta dejar un encargo sin saber cómo sigue."
		"narel":
			pregunta = "He estado pensando en " + mision + ". ¿Qué resultados has obtenido hasta ahora? Me interesa saber si apareció algo inesperado."
	if completada:
		pregunta = "¡Supe que terminaste " + mision + "! ¿Cómo te fue? ¿Resultó como esperabas?"
	var respuestas := _crear_respuestas_iniciativa(npc, "mision", completada)
	return {
		"clave": "iniciativa_mision_" + str(registro.get("personaje_id", "")) + "_" + str(registro.get("dia_aceptacion", 0)),
		"lineas": [{"hablante": nombre, "texto": pregunta}],
		"respuestas": respuestas,
		"_iniciativa_npc": true,
		"_mision_id": mision_id
	}


func _crear_dialogo_iniciativa_amigo(npc: Creature, tiempo: Dictionary) -> Dictionary:
	var nombre := npc.get_nombre_visual()
	var pregunta := "¡Me alegra verte! ¿Cómo has estado? ¿Tienes algún plan para hoy?"
	if float(tiempo.get("hora_del_dia", 12.0)) >= 18.0:
		pregunta = "¡Qué bueno verte! ¿Cómo estuvo tu día? ¿Harás algo mañana?"
	match nombre.to_lower():
		"elian":
			pregunta = "¡Qué bueno verte! ¿Cómo has estado? Si tienes un rato libre, podríamos compartir algo de pan."
		"bruna":
			pregunta = "Hola. ¿Cómo va todo? ¿Tienes algún plan o vas a dejar que el día te sorprenda?"
		"darven":
			pregunta = "¿Todo bien? Te he visto por aquí y quería saber si tienes algún asunto entre manos hoy."
		"saira":
			pregunta = "¡Ah, justo a quien quería encontrar! ¿Cómo estás? ¿Tienes planes para hoy o vas a improvisar?"
		"narel":
			pregunta = "Me preguntaba cómo te ha ido estos días. ¿Tienes algún plan para hoy o algo que te interese investigar?"
		"mara":
			pregunta = "Hola. Me alegra verte. ¿Cómo ha estado tu día? Si tienes tiempo, podemos conversar un momento."
		"nima":
			pregunta = "¡Qué bueno verte! Hoy terminé unas notas y pensaba salir un rato. ¿Cómo te ha ido?"
		"ivo":
			pregunta = "¡Justo quería saludarte! Hoy voy a mi ritmo, pero tengo ganas de conversar. ¿Cómo estás?"
	var respuestas := _crear_respuestas_iniciativa(npc, "amistad", false)
	_agregar_respuesta_invitacion(respuestas, npc, tiempo)
	return {
		"clave": "iniciativa_amigo_" + npc.get_personaje_game_id(),
		"lineas": [{"hablante": nombre, "texto": pregunta}],
		"respuestas": respuestas,
		"_iniciativa_npc": true,
		"_continuar_menu_social": true
	}


## Una amistad consolidada puede proponer un encuentro concreto para el día
## siguiente. La aceptación se guarda y la rutina del NPC respeta su horario.
func _agregar_respuesta_invitacion(respuestas: Array[Dictionary], npc: Creature, tiempo: Dictionary) -> void:
	if not is_instance_valid(npc):
		return
	var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
	if invitaciones_variant is Dictionary:
		var pendiente_variant: Variant = (invitaciones_variant as Dictionary).get(npc.get_personaje_game_id(), {})
		if pendiente_variant is Dictionary and str((pendiente_variant as Dictionary).get("estado", "")) == "aceptada":
			var anio_pendiente := int((pendiente_variant as Dictionary).get("anio", -1))
			var dia_pendiente := int((pendiente_variant as Dictionary).get("dia", -1))
			var anio_actual := int(tiempo.get("anio", 0))
			var dia_actual_guardado := int(tiempo.get("dia", 1))
			if anio_pendiente > anio_actual or (anio_pendiente == anio_actual and dia_pendiente >= dia_actual_guardado):
				return
	var dia_actual := int(tiempo.get("dia", 1))
	var anio_actual := int(tiempo.get("anio", 0))
	var dias_por_anio := maxi(1, _world_atmosphere.dias_por_anio if is_instance_valid(_world_atmosphere) else 365)
	var dia_objetivo := dia_actual + 1
	var anio_objetivo := anio_actual
	if dia_objetivo > dias_por_anio:
		dia_objetivo = 1
		anio_objetivo += 1
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var propuesta := "Si tienes tiempo mañana, podríamos encontrarnos en la plaza a última hora de la tarde."
	var respuesta := "Me gustaría. A veces es bueno reservar un rato para conversar sin ninguna obligación."
	match nombre:
		"elian":
			propuesta = "Mañana, después de terminar la hornada, estaré un rato en la plaza. ¿Te gustaría venir a compartir algo?"
		"bruna":
			propuesta = "Mañana tendré un rato libre por la tarde. Si te apetece, podemos encontrarnos en la plaza y conversar."
		"darven":
			propuesta = "Mañana, cuando termine mi turno, pasaré por la plaza. Si estás por allí, podemos conversar un rato."
		"saira":
			propuesta = "Mañana estaré en la plaza al final de la tarde. ¿Te apetece que nos pongamos al día?"
		"narel":
			propuesta = "Mañana quiero despejarme un rato después de revisar mis notas. ¿Te gustaría acompañarme a la plaza?"
		"mara":
			propuesta = "Mañana pensaba salir un rato a la plaza. Si te apetece acompañarme, podríamos conversar; no hace falta que sea mucho tiempo."
		"nima":
			propuesta = "Mañana quiero tomarme un descanso de mis notas y pasar por la plaza. ¿Te gustaría venir conmigo?"
		"ivo":
			propuesta = "Mañana estaré un rato en la plaza. Podríamos sentarnos y conversar, así no tengo que recorrer medio reino para verte."
	respuestas.append({
		"texto": "Aceptar la invitación",
		"jugador": "¡Claro! Mañana nos vemos en la plaza.",
		"respuesta": respuesta,
		"evento": "apoyar",
		"clave": "invitacion_aceptada_" + npc.get_personaje_game_id(),
		"importancia": 2.0,
		"despedida": true,
		"invitacion": {
			"personaje_id": npc.get_personaje_game_id(),
			"nombre": npc.get_nombre_visual(),
			"anio": anio_objetivo,
			"dia": dia_objetivo,
			"hora_inicio": 17.0,
			"hora_fin": 19.0,
			"ubicacion_clave": "plaza",
			"estado": "aceptada"
		}
	})
	respuestas.append({
		"texto": "Dejarlo para otro momento",
		"jugador": "Me gustaría, pero prefiero que lo dejemos para otra ocasión.",
		"respuesta": "No pasa nada. Ya encontraremos otro momento.",
		"clave": "invitacion_rechazada_" + npc.get_personaje_game_id(),
		"importancia": 0.5,
		"despedida": true
	})


func _crear_respuestas_iniciativa(npc: Creature, tipo: String, completada: bool) -> Array[Dictionary]:
	var nombre := npc.get_nombre_visual().to_lower()
	var respuesta_positiva := "Me alegra escucharlo. Espero que siga yendo bien."
	var respuesta_dificil := "Vaya, lo siento. Si puedo ayudarte con algo, dímelo."
	var respuesta_neutra := "Ya veo. A veces está bien tomarse el tiempo para decidir."
	match nombre:
		"elian":
			respuesta_positiva = "Me alegra. Si necesitas descansar un poco, sabes dónde encontrarme."
			respuesta_dificil = "Lo siento. Si te sirve, puedo guardarte algo de pan para cuando vuelvas."
			respuesta_neutra = "Está bien. No hace falta tener todo resuelto desde temprano."
		"bruna":
			respuesta_positiva = "Bien. Entonces sigue a tu ritmo y no descuides los detalles."
			respuesta_dificil = "Si hay una parte que se pueda reparar o resolver, podemos pensar cómo hacerlo."
			respuesta_neutra = "No es mala idea. A veces conviene mirar antes de decidir."
		"darven":
			respuesta_positiva = "Me alegra. Mantén ese ritmo, pero no olvides revisar los riesgos."
			respuesta_dificil = "Entiendo. Si aparece un problema concreto, puedo ayudarte a buscar una solución."
			respuesta_neutra = "De acuerdo. Lo importante es tener claro qué puedes hacer y qué no."
		"saira":
			respuesta_positiva = "¡Eso suena bien! Luego me cuentas cómo salió; siempre me gustan las buenas noticias."
			respuesta_dificil = "Vaya, espero que mejore. Si escucho algo que pueda servirte, te lo haré saber."
			respuesta_neutra = "¡También vale! A veces los mejores días son los que no tienen demasiados planes."
		"narel":
			respuesta_positiva = "Interesante. Espero que puedas llevarlo a cabo; luego me gustaría saber qué descubriste."
			respuesta_dificil = "Comprendo. Quizá convenga separar lo que sabes de lo que todavía falta averiguar."
			respuesta_neutra = "Es razonable. No siempre hace falta formular una conclusión de inmediato."
	var pregunta_mision := tipo == "mision"
	if pregunta_mision and completada:
		respuesta_positiva = "Me alegra que lo hayas conseguido. Gracias por volver a contarme cómo salió."
		respuesta_dificil = "Bueno, al menos ya sabes qué salió mal. Eso también sirve para la próxima."
		respuesta_neutra = "Entiendo. Lo importante es que pudiste cerrar el asunto."
	return [
		{
			"texto": "Contarle que va bien",
			"jugador": "Va bastante bien. Estoy avanzando y creo que podré resolverlo.",
			"respuesta": respuesta_positiva,
			"evento": "interesarse",
			"clave": "iniciativa_" + tipo + "_va_bien",
			"importancia": 1.0,
			"despedida": tipo != "amistad"
		},
		{
			"texto": "Decir que ha sido difícil",
			"jugador": "La verdad, me está costando más de lo que esperaba.",
			"respuesta": respuesta_dificil,
			"evento": "apoyar",
			"clave": "iniciativa_" + tipo + "_dificil",
			"importancia": 1.0,
			"despedida": tipo != "amistad"
		},
		{
			"texto": "Responder con calma",
			"jugador": "Todavía estoy viendo cómo organizarme. Te contaré cuando tenga algo más claro.",
			"respuesta": respuesta_neutra,
			"evento": "interesarse",
			"clave": "iniciativa_" + tipo + "_calma",
			"importancia": 1.0,
			"despedida": tipo != "amistad"
		}
	]


func _mision_carreta_completada(gestor_misiones: Node) -> bool:
	if not is_instance_valid(gestor_misiones):
		return false
	if not gestor_misiones.has_method("buscar_mision_por_clave"):
		return false
	if not gestor_misiones.has_method("esta_completada"):
		return false
	var mision := gestor_misiones.call("buscar_mision_por_clave", "ayuda_horno_elian") as Dictionary
	if mision.is_empty():
		return false
	var mision_id := str(mision.get("id", "")).strip_edges()
	return not mision_id.is_empty() and gestor_misiones.call("esta_completada", mision_id)


func _esta_en_reunion_castillo() -> bool:
	if not is_instance_valid(_zone_manager):
		return false
	var zona: Node = _zone_manager.obtener_zona_actual()
	return (
		is_instance_valid(zona)
		and zona.get("_interior_activo")
		and str(zona.get("_entrada_interior_id")) == "castillo"
	)


func _npc_puede_participar_reunion(npc: Creature) -> bool:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	if (
		not npc.get_meta("rutina_en_edificio", false)
		or str(npc.get_meta("rutina_edificio_id", "")) != "castillo"
		or str(npc.get_meta("rutina_actual", "")) != "reunion_nocturna_castillo"
	):
		return false
	for meta_clave in ["dialogo_rutina_pausada", "conversacion_npc_bloqueada", "cinematica_npc_activa", "acercamiento_social_activo", "actividad_social_activa"]:
		if npc.get_meta(meta_clave, false):
			return false
	return npc.velocity.length() <= 5.0


func _buscar_conversacion_reunion_nocturna(jugador: Node2D, tiempo: Dictionary) -> bool:
	var hora := float(tiempo.get("hora_del_dia", 0.0))
	if hora < 21.0 or hora >= 23.5 or not _esta_en_reunion_castillo():
		return false
	if not is_instance_valid(jugador) or not jugador.is_inside_tree():
		return false
	if is_instance_valid(_world_atmosphere) and not tiempo.get("calendario_cargado", false):
		return false
	if _tiempo_sistema - _ultima_conversacion_reunion < ENFRIAMIENTO_CONVERSACION_REUNION:
		return false
	var clave_dia := "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]
	var npcs := _obtener_npcs_torres()
	var diario_variant: Variant = _progreso_parejas.get("_reuniones_nocturnas", {})
	var diario: Dictionary = diario_variant.duplicate(true) if diario_variant is Dictionary else {}
	var eventos_dia_variant: Variant = diario.get("eventos_dia", {})
	var eventos_dia: Dictionary = eventos_dia_variant if eventos_dia_variant is Dictionary else {}
	var conversaciones_hoy: Array = []
	var parejas_hoy: Array = []
	if str(eventos_dia.get("dia", "")) == clave_dia:
		var lista_hoy: Variant = eventos_dia.get("claves", [])
		if lista_hoy is Array:
			conversaciones_hoy = (lista_hoy as Array).duplicate()
		var parejas_variant: Variant = eventos_dia.get("parejas", [])
		if parejas_variant is Array:
			parejas_hoy = (parejas_variant as Array).duplicate()
	elif str(diario.get("ultimo_dia", "")) == clave_dia:
		# Compatibilidad con partidas guardadas antes del contador de varias
		# conversaciones por noche: conserva la charla que ya ocurrió.
		var ultima := str(diario.get("ultimo_evento", ""))
		if not ultima.is_empty():
			conversaciones_hoy.append(ultima)
	if conversaciones_hoy.size() >= MAX_CONVERSACIONES_REUNION_NOCHE:
		return false
	var historial_variant: Variant = diario.get("historial", [])
	var historial: Array = historial_variant.duplicate(true) if historial_variant is Array else []
	var recientes: Array[String] = []
	for registro_variant in historial.slice(maxi(0, historial.size() - 3)):
		if registro_variant is Dictionary:
			recientes.append(str((registro_variant as Dictionary).get("clave", "")))
	for clave_hoy_variant in conversaciones_hoy:
		recientes.append(str(clave_hoy_variant))

	# Primero se conservan las conversaciones escritas a mano, pero sólo
	# cuando sus participantes pertenecen al mismo grupo de esa noche.
	var base := posmod(int(tiempo.get("anio", 0)) * 367 + int(tiempo.get("dia", 1)), CONVERSACIONES_REUNION_CASTILLO.size())
	for desplazamiento in range(CONVERSACIONES_REUNION_CASTILLO.size()):
		var indice := posmod(base + desplazamiento, CONVERSACIONES_REUNION_CASTILLO.size())
		var conversacion: Dictionary = CONVERSACIONES_REUNION_CASTILLO[indice]
		var clave := str(conversacion.get("clave", ""))
		if clave.is_empty() or clave in recientes:
			continue
		var npc_a := _npc_por_nombre.get(str(conversacion.get("npc_a", ""))) as Creature
		var npc_b := _npc_por_nombre.get(str(conversacion.get("npc_b", ""))) as Creature
		if not _npc_puede_participar_reunion(npc_a) or not _npc_puede_participar_reunion(npc_b):
			continue
		if int(npc_a.get_meta("grupo_social_castillo_id", -1)) != int(npc_b.get_meta("grupo_social_castillo_id", -2)):
			continue
		if _clave_pareja_reunion(npc_a, npc_b) in parejas_hoy:
			continue
		if jugador.global_position.distance_to((npc_a.global_position + npc_b.global_position) * 0.5) > DISTANCIA_JUGADOR + 240.0:
			continue
		var evento := conversacion.duplicate(true)
		if _registrar_conversacion_reunion_castillo(evento, npc_a, npc_b, clave, clave_dia, diario, historial):
			return true

	# Si no coincide una escena prefabricada, cualquier grupo de amigos puede
	# tener una charla breve sobre cómo les fue durante el día.
	var grupos: Dictionary = {}
	for npc in npcs:
		if not _npc_puede_participar_reunion(npc):
			continue
		var grupo_id := int(npc.get_meta("grupo_social_castillo_id", -1))
		if grupo_id < 0:
			continue
		if not grupos.has(grupo_id):
			grupos[grupo_id] = []
		(grupos[grupo_id] as Array).append(npc)
	var grupos_ordenados := grupos.keys()
	grupos_ordenados.sort()
	for grupo_id in grupos_ordenados:
		var integrantes: Array = grupos[grupo_id]
		if integrantes.size() < 2:
			continue
		integrantes.sort_custom(func(a: Creature, b: Creature) -> bool:
			return a.get_nombre_visual() < b.get_nombre_visual()
		)
		var mejor_a: Creature = null
		var mejor_b: Creature = null
		var mejor_puntuacion := -INF
		for i in range(integrantes.size()):
			for j in range(i + 1, integrantes.size()):
				var candidato_a := integrantes[i] as Creature
				var candidato_b := integrantes[j] as Creature
				var id_a := candidato_a.get_personaje_game_id().strip_edges()
				var id_b := candidato_b.get_personaje_game_id().strip_edges()
				var clave_par := _clave_pareja_reunion(candidato_a, candidato_b)
				if clave_par in parejas_hoy:
					continue
				if ("charla_diaria_%s_%s" % [id_a, id_b]) in recientes:
					continue
				var puntuacion := _puntuacion_pareja_reunion(candidato_a, candidato_b)
				if puntuacion > mejor_puntuacion:
					mejor_puntuacion = puntuacion
					mejor_a = candidato_a
					mejor_b = candidato_b
		if not is_instance_valid(mejor_a) or not is_instance_valid(mejor_b):
			continue

		var mejor_c: Creature = null
		var mejor_puntuacion_tercero := -INF
		for candidato_variant in integrantes:
			if not candidato_variant is Creature:
				continue
			var candidato_c := candidato_variant as Creature
			if candidato_c == mejor_a or candidato_c == mejor_b:
				continue
			if (
				_clave_pareja_reunion(mejor_a, candidato_c) in parejas_hoy
				or _clave_pareja_reunion(mejor_b, candidato_c) in parejas_hoy
			):
				continue
			var puntuacion_tercero := (
				_puntuacion_pareja_reunion(mejor_a, candidato_c)
				+ _puntuacion_pareja_reunion(mejor_b, candidato_c)
			) * 0.5
			if puntuacion_tercero > mejor_puntuacion_tercero:
				mejor_puntuacion_tercero = puntuacion_tercero
				mejor_c = candidato_c

		var centro_grupo := (mejor_a.global_position + mejor_b.global_position) * 0.5
		if is_instance_valid(mejor_c):
			centro_grupo = (mejor_a.global_position + mejor_b.global_position + mejor_c.global_position) / 3.0
		if jugador.global_position.distance_to(centro_grupo) > DISTANCIA_JUGADOR + 240.0:
			continue
		var id_mejor_a := mejor_a.get_personaje_game_id().strip_edges()
		var id_mejor_b := mejor_b.get_personaje_game_id().strip_edges()
		if id_mejor_a.is_empty():
			id_mejor_a = mejor_a.get_nombre_visual().strip_edges().to_lower()
		if id_mejor_b.is_empty():
			id_mejor_b = mejor_b.get_nombre_visual().strip_edges().to_lower()
		var clave_diaria := "charla_diaria_%s_%s" % [id_mejor_a, id_mejor_b]
		var evento_diario := _crear_conversacion_diaria_castillo(mejor_a, mejor_b, clave_diaria, mejor_c)
		if _registrar_conversacion_reunion_castillo(evento_diario, mejor_a, mejor_b, clave_diaria, clave_dia, diario, historial):
			return true
	return false


func _registrar_conversacion_reunion_castillo(
	evento: Dictionary,
	npc_a: Creature,
	npc_b: Creature,
	clave: String,
	clave_dia: String,
	diario: Dictionary,
	historial: Array
) -> bool:
	if evento.is_empty() or not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return false
	if not _npc_puede_participar_reunion(npc_a) or not _npc_puede_participar_reunion(npc_b):
		return false
	var npc_c: Creature = null
	var nombre_c := str(evento.get("npc_c", "")).strip_edges().to_lower()
	if not nombre_c.is_empty():
		npc_c = _npc_por_nombre.get(nombre_c) as Creature
		if (
			not _npc_puede_participar_reunion(npc_c)
			or int(npc_c.get_meta("grupo_social_castillo_id", -1)) != int(npc_a.get_meta("grupo_social_castillo_id", -2))
		):
			return false
	evento["_reunion_castillo"] = true
	evento["clave"] = "reunion_%s_%s" % [clave, clave_dia.replace(":", "_")]
	var participantes_reunion: Array[Creature] = [npc_a, npc_b]
	if is_instance_valid(npc_c):
		participantes_reunion.append(npc_c)
	var parejas_nuevas: Array[String] = []
	for i in range(participantes_reunion.size()):
		for j in range(i + 1, participantes_reunion.size()):
			var clave_pareja := _clave_pareja_reunion(participantes_reunion[i], participantes_reunion[j])
			if not clave_pareja.is_empty() and clave_pareja not in parejas_nuevas:
				parejas_nuevas.append(clave_pareja)
	evento["_reunion_castillo_clave_base"] = clave
	evento["_reunion_castillo_dia"] = clave_dia
	evento["_reunion_castillo_parejas"] = parejas_nuevas
	_iniciar_conversacion(evento)
	if _conversacion_activa.is_empty() or not _conversacion_activa.get("_reunion_castillo", false):
		return false
	_ultima_conversacion_reunion = _tiempo_sistema
	return true


func _clave_pareja_reunion(npc_a: Creature, npc_b: Creature) -> String:
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return ""
	var id_a := npc_a.get_personaje_game_id().strip_edges()
	var id_b := npc_b.get_personaje_game_id().strip_edges()
	if id_a.is_empty():
		id_a = npc_a.get_nombre_visual().strip_edges().to_lower()
	if id_b.is_empty():
		id_b = npc_b.get_nombre_visual().strip_edges().to_lower()
	if id_a == id_b:
		return ""
	return id_a + "|" + id_b if id_a < id_b else id_b + "|" + id_a


func _crear_conversacion_diaria_castillo(
	npc_a: Creature,
	npc_b: Creature,
	clave: String,
	npc_c: Creature = null
) -> Dictionary:
	var nombre_a := npc_a.get_nombre_visual()
	var nombre_b := npc_b.get_nombre_visual()
	var resumen_a := _describir_dia_npc(npc_a)
	var resumen_b := _describir_dia_npc(npc_b)
	var lineas: Array[Dictionary] = [
		{"npc": nombre_a, "texto": "¿Qué tal te fue hoy? Parecía que no ibas a tener un momento libre."},
		{"npc": nombre_b, "texto": resumen_b + " Ahora me viene bien sentarme un rato."}
	]
	var evento := {
		"clave": clave,
		"npc_a": nombre_a.to_lower(),
		"npc_b": nombre_b.to_lower(),
		"cinematica": false
	}
	if is_instance_valid(npc_c):
		var nombre_c := npc_c.get_nombre_visual()
		lineas.append({"npc": nombre_c, "texto": _describir_dia_npc(npc_c) + " ¿Ustedes pudieron terminar todo lo que tenían pendiente?"})
		evento["npc_c"] = nombre_c.to_lower()
	lineas.append({"npc": nombre_a, "texto": resumen_a + " Me alegra que podamos sentarnos juntos un rato."})
	lineas.append({"npc": nombre_b, "texto": "Mañana seguimos con lo que falte. Por ahora, disfrutemos la noche."})
	evento["lineas"] = lineas
	return evento


func _puntuacion_pareja_reunion(npc_a: Creature, npc_b: Creature) -> float:
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b) or not is_instance_valid(_relationship_system):
		return 0.0
	var id_a := npc_a.get_personaje_game_id().strip_edges()
	var id_b := npc_b.get_personaje_game_id().strip_edges()
	var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(id_a, id_b)
	return (
		float(relacion.get("amistad", 0.0))
		+ float(relacion.get("confianza", 0.0))
		+ float(relacion.get("afecto", 0.0))
		- float(relacion.get("tension", 0.0)) * 2.0
	)


func _describir_dia_npc(npc: Creature) -> String:
	var actividad := str(npc.get_meta("resumen_dia_reunion_actividad", "")).strip_edges().to_lower()
	var rutina := str(npc.get_meta("resumen_dia_reunion_rutina", "")).strip_edges().to_lower()
	var texto := actividad + " " + rutina
	if texto.contains("panader") or texto.contains("hornear") or texto.contains("amasar"):
		return "Pasé buena parte del día en la panadería."
	if texto.contains("guard") or texto.contains("ronda") or texto.contains("patrull") or texto.contains("vigilar"):
		return "Me tocó estar pendiente de los caminos y de la seguridad del pueblo."
	if texto.contains("investig") or texto.contains("estudi") or texto.contains("oris") or texto.contains("apunt"):
		return "Pasé buena parte del día investigando y ordenando mis observaciones."
	if texto.contains("forja") or texto.contains("repar") or texto.contains("herramient"):
		return "Estuve trabajando con herramientas y reparaciones."
	if texto.contains("comerci") or texto.contains("venta") or texto.contains("tienda"):
		return "Tuve bastante movimiento atendiendo asuntos del comercio."
	if texto.contains("pase") or texto.contains("recorr"):
		return "Salí a recorrer Torres y a ver qué estaba pasando."
	if texto.contains("descans") or texto.contains("dorm"):
		return "Hoy tuve un día más tranquilo y pude descansar."
	if texto.is_empty():
		return "Hoy tuve varias cosas que atender, aunque ya terminé por ahora."
	return "Estuve ocupado con " + texto.replace("_", " ") + "."



## Los acontecimientos comunitarios también provocan pequeñas respuestas
## visibles entre quienes ya están presentes en la plaza.
func _al_aviso_mundo_para_npcs(mensaje: String) -> void:
	var texto := mensaje.strip_edges().to_lower()
	var tipo_evento := ""
	if texto.contains("celebración de temporada") or texto.contains("comienzo de una nueva estación"):
		tipo_evento = "celebracion"
	elif texto.contains("mercado vecinal"):
		tipo_evento = "mercado"
	elif texto.contains("compartir comida") or texto.contains("comida comunitaria"):
		tipo_evento = "comida"
	if tipo_evento.is_empty() or not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		return

	var tiempo: Dictionary = _world_atmosphere.obtener_tiempo() if is_instance_valid(_world_atmosphere) else {}
	var firma := "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		tipo_evento
	]
	if _reacciones_evento_vistas.has(firma):
		return
	_reacciones_evento_vistas[firma] = true
	if _reacciones_evento_vistas.size() > 24:
		_reacciones_evento_vistas.clear()
		_reacciones_evento_vistas[firma] = true
	# La señal se emite mientras el sistema de horarios todavía está
	# actualizando a los habitantes; diferir permite que todos reciban
	# primero su rutina y ubicación del acontecimiento.
	call_deferred("_procesar_reacciones_evento_comunitario", tipo_evento)


func _procesar_reacciones_evento_comunitario(tipo_evento: String) -> void:
	if not is_instance_valid(_zone_manager) or str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		return
	var npcs := _obtener_npcs_torres()
	var reaccionados := 0
	for npc_variant in npcs:
		if reaccionados >= 8:
			break
		var npc := npc_variant as Creature
		if not _npc_puede_reaccionar_evento(npc):
			continue
		if str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower() != "plaza":
			continue
		var gesto := "asentir"
		if tipo_evento == "celebracion":
			gesto = "aplaudir" if posmod(hash(npc.get_nombre_visual()), 3) == 0 else "reir"
		elif tipo_evento == "mercado":
			gesto = "acomodarse" if posmod(hash(npc.get_nombre_visual()), 2) == 0 else "asentir"
		elif tipo_evento == "comida":
			gesto = "reir" if posmod(hash(npc.get_nombre_visual()), 2) == 0 else "asentir"
		if _iniciar_reaccion_visual(npc, gesto):
			reaccionados += 1

## Los habitantes reaccionan si el jugador pasa rápidamente muy cerca.
## La reacción es breve, individual y tiene enfriamiento propio por NPC.
## El habitante más cercano tiene prioridad. Evita que el orden interno
## del grupo haga reaccionar siempre al mismo NPC cuando varios coinciden.
func _actualizar_reacciones_al_jugador(delta: float, jugador: Node2D, dialogo: Variant) -> void:
	if not is_instance_valid(jugador) or not jugador.is_inside_tree():
		_tiene_posicion_jugador_reaccion = false
		return
	if is_instance_valid(dialogo) and dialogo.esta_abierto():
		_posicion_jugador_reaccion_anterior = jugador.global_position
		_tiene_posicion_jugador_reaccion = true
		return
	_temporizador_reaccion_jugador += maxf(delta, 0.0)
	if _temporizador_reaccion_jugador < 0.12:
		return
	_temporizador_reaccion_jugador = 0.0

	var posicion_actual := jugador.global_position
	var posicion_anterior := posicion_actual
	if _tiene_posicion_jugador_reaccion:
		posicion_anterior = _posicion_jugador_reaccion_anterior
	_posicion_jugador_reaccion_anterior = posicion_actual
	_tiene_posicion_jugador_reaccion = true

	var velocidad_jugador := 0.0
	if jugador is CharacterBody2D:
		velocidad_jugador = (jugador as CharacterBody2D).velocity.length()
	var estado_jugador := -1
	if jugador is Player:
		estado_jugador = int((jugador as Player).state)
	var esta_dasheando := estado_jugador == Player.State.DASH
	var esta_corriendo := velocidad_jugador >= 112.0
	var acercamiento_lento := velocidad_jugador >= 18.0 and not esta_corriendo and not esta_dasheando
	if not esta_dasheando and not esta_corriendo and not acercamiento_lento:
		return

	var reaccion_rapida := esta_dasheando or esta_corriendo
	var distancia_limite := 112.0 if esta_dasheando else (88.0 if esta_corriendo else 68.0)
	var distancia_minima := INF
	var candidato: Creature = null
	var id_candidato := ""
	for npc in _obtener_npcs_torres():
		if not _npc_puede_reaccionar_evento(npc):
			continue
		var distancia_actual := npc.global_position.distance_to(posicion_actual)
		if distancia_actual > distancia_limite or distancia_actual >= distancia_minima:
			continue
		var distancia_anterior := npc.global_position.distance_to(posicion_anterior)
		var se_acerca := acercamiento_lento and distancia_anterior - distancia_actual >= 1.5
		if not reaccion_rapida and not se_acerca:
			continue
		var id := npc.get_personaje_game_id().strip_edges()
		if id.is_empty():
			id = npc.get_nombre_visual().strip_edges().to_lower()
		if id.is_empty():
			continue
		var ultimo := float(_reacciones_jugador.get(id, -1000.0))
		var enfriamiento := 14.0 if reaccion_rapida else 28.0
		if _tiempo_sistema - ultimo < enfriamiento:
			continue
		candidato = npc
		id_candidato = id
		distancia_minima = distancia_actual

	if not is_instance_valid(candidato):
		return

	var amistad := 0.0
	var afecto := 0.0
	var tension := 0.0
	var dias_sin_hablar := -1.0
	if is_instance_valid(_relationship_system):
		var relacion := _relationship_system.obtener_relacion(id_candidato)
		amistad = float(relacion.get("amistad", 0.0))
		afecto = float(relacion.get("afecto", 0.0))
		tension = float(relacion.get("tension", 0.0))
		if _relationship_system.has_method("obtener_recuerdos"):
			var recuerdos: Array = _relationship_system.obtener_recuerdos(id_candidato)
			dias_sin_hablar = obtener_dias_desde_ultimo_dialogo(
				recuerdos, float(Time.get_unix_time_from_system())
			)
	var gesto := seleccionar_reaccion_proximidad(
		amistad, afecto, tension, candidato.get_nombre_visual(), esta_dasheando, dias_sin_hablar
	)
	if candidato.has_method("mirar_hacia"):
		if not candidato.has_meta("reaccion_evento_direccion_anterior") and candidato.has_method("obtener_direccion_visual"):
			candidato.set_meta("reaccion_evento_direccion_anterior", candidato.call("obtener_direccion_visual"))
		if gesto == "evitar_mirada":
			candidato.call("mirar_hacia", candidato.global_position + (candidato.global_position - posicion_actual))
		else:
			candidato.call("mirar_hacia", posicion_actual)
	if _iniciar_reaccion_visual(candidato, gesto):
		_reacciones_jugador[id_candidato] = _tiempo_sistema
		if _reacciones_jugador.size() > 64:
			_reacciones_jugador.clear()
			_reacciones_jugador[id_candidato] = _tiempo_sistema
		if acercamiento_lento and not reaccion_rapida:
			_iniciar_recuerdo_mision_ambiental(candidato)


func _iniciar_recuerdo_mision_ambiental(npc: Creature) -> void:
	if (
		not is_instance_valid(npc)
		or not is_instance_valid(_relationship_system)
		or not _relationship_system.has_method("obtener_recuerdo_pendiente_mision")
		or not _relationship_system.has_method("marcar_recuerdo_mencionado")
		or not _recuerdo_ambiental_activo.is_empty()
	):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var recuerdo: Dictionary = _relationship_system.call(
		"obtener_recuerdo_pendiente_mision", personaje_id, ""
	)
	var texto := crear_texto_recuerdo_mision_ambiental(recuerdo)
	if recuerdo.is_empty() or texto.is_empty():
		recuerdo = _obtener_recuerdo_conversacion_compartida(personaje_id)
		texto = crear_texto_recuerdo_conversacion_ambiental(recuerdo)
	if recuerdo.is_empty() or texto.is_empty():
		return
	texto = NPC_VOICE_PROFILE.adaptar(texto, npc.get_nombre_visual())
	var burbuja := _obtener_burbuja(npc)
	if not is_instance_valid(burbuja):
		return
	var etiqueta := burbuja.get_node_or_null("Text") as Label
	if etiqueta == null:
		return
	etiqueta.text = npc.get_nombre_visual() + ": " + texto
	burbuja.visible = true
	call_deferred("_ajustar_burbuja_a_pantalla", npc, burbuja)
	_recuerdo_ambiental_activo = {
		"npc": npc,
		"burbuja": burbuja,
		"personaje_id": personaje_id,
		"recuerdo": recuerdo.duplicate(true),
		"tiempo_restante": clampf(1.8 + float(texto.length()) * 0.025, 2.8, 3.8)
	}


func _obtener_recuerdo_conversacion_compartida(personaje_id: String) -> Dictionary:
	if not _relationship_system.has_method("obtener_ultimo_tema_conversacion_npc"):
		return {}
	var mejor: Dictionary = {}
	var mejor_momento := -INF
	for nombre_otro_variant in _npc_por_nombre.keys():
		var nombre_otro := str(nombre_otro_variant).strip_edges().to_lower()
		var otro := _npc_por_nombre.get(nombre_otro) as Creature
		if not is_instance_valid(otro):
			continue
		var otro_id := otro.get_personaje_game_id().strip_edges()
		if otro_id.is_empty() or otro_id == personaje_id:
			continue
		var recuerdo_variant: Variant = _relationship_system.call(
				"obtener_ultimo_tema_conversacion_npc", personaje_id, otro_id
			)
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := (recuerdo_variant as Dictionary).duplicate(true)
		if bool(recuerdo.get("mencionado_en_dialogo", false)):
			continue
		var tema := str(recuerdo.get("tema", "")).strip_edges()
		if tema.is_empty():
			continue
		var momento := str(recuerdo.get("momento", "")).strip_edges()
		var marca := float(Time.get_unix_time_from_datetime_string(momento)) if not momento.is_empty() else -INF
		if marca <= mejor_momento:
			continue
		mejor_momento = marca
		recuerdo["evento"] = "tema_conversacion_npc"
		recuerdo["nombre_otro"] = otro.get_nombre_visual()
		mejor = recuerdo
	return mejor


static func crear_texto_recuerdo_conversacion_ambiental(recuerdo: Dictionary) -> String:
	if str(recuerdo.get("evento", "")) != "tema_conversacion_npc":
		return ""
	var nombre_otro := str(recuerdo.get("nombre_otro", "")).strip_edges()
	var tema := str(recuerdo.get("tema", "")).strip_edges()
	if nombre_otro.is_empty() or tema.is_empty():
		return ""
	return "Hace poco hablé con %s sobre %s." % [nombre_otro, tema]


static func crear_texto_recuerdo_mision_ambiental(recuerdo: Dictionary) -> String:
	var evento := str(recuerdo.get("evento", "")).strip_edges()
	var contexto_variant: Variant = recuerdo.get("contexto", {})
	var contexto: Dictionary = contexto_variant if contexto_variant is Dictionary else {}
	var mision := str(recuerdo.get("mision_nombre", contexto.get("mision_nombre", "el encargo"))).strip_edges()
	var objetivo := str(contexto.get("objetivo_nombre", "")).strip_edges()
	if evento == "mision_objetivo_completado" and not objetivo.is_empty():
		return "Me alegra saber que ya resolviste «%s»." % objetivo
	if evento == "mision_avance_importante" and not mision.is_empty():
		return "Veo que has avanzado con «%s». ¿Todo marcha bien?" % mision
	return ""


func _actualizar_recuerdo_ambiental(delta: float) -> void:
	if _recuerdo_ambiental_activo.is_empty():
		return
	var npc := _recuerdo_ambiental_activo.get("npc") as Creature
	var burbuja := _recuerdo_ambiental_activo.get("burbuja") as PanelContainer
	if not is_instance_valid(npc) or not is_instance_valid(burbuja) or not burbuja.visible:
		_cancelar_recuerdo_ambiental()
		return
	var restante := float(_recuerdo_ambiental_activo.get("tiempo_restante", 0.0)) - maxf(delta, 0.0)
	_recuerdo_ambiental_activo["tiempo_restante"] = restante
	if restante > 0.0:
		return
	var recuerdo_variant: Variant = _recuerdo_ambiental_activo.get("recuerdo", {})
	var recuerdo: Dictionary = recuerdo_variant if recuerdo_variant is Dictionary else {}
	var personaje_id := str(_recuerdo_ambiental_activo.get("personaje_id", ""))
	var indice := int(recuerdo.get("_indice_recuerdo", -1))
	var uid := str(recuerdo.get("recuerdo_uid", ""))
	if (
		indice >= 0
		and not personaje_id.is_empty()
		and is_instance_valid(_relationship_system)
		and _relationship_system.has_method("marcar_recuerdo_mencionado")
	):
		_relationship_system.call("marcar_recuerdo_mencionado", personaje_id, indice, uid)
	burbuja.visible = false
	_recuerdo_ambiental_activo.clear()


func _cancelar_recuerdo_ambiental() -> void:
	if _recuerdo_ambiental_activo.is_empty():
		return
	var burbuja := _recuerdo_ambiental_activo.get("burbuja") as PanelContainer
	if is_instance_valid(burbuja):
		burbuja.visible = false
	_recuerdo_ambiental_activo.clear()


func _npc_puede_reaccionar_evento(npc: Creature) -> bool:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	if npc.velocity.length() > 5.0 or not is_instance_valid(npc.get_node_or_null("Sprite2D")):
		return false
	for meta_clave in [
		"rutina_en_edificio",
		"rutina_en_transito",
		"acercamiento_social_activo",
		"conversacion_npc_bloqueada",
		"cinematica_npc_activa",
		"_conversacion_ambiental_activa",
		"saludo_espontaneo_activo",
		"reaccion_evento_activa"
	]:
		if npc.get_meta(meta_clave, false):
			return false
	return true


func _iniciar_reaccion_visual(npc: Creature, gesto: String) -> bool:
	if not _npc_puede_reaccionar_evento(npc):
		return false
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return false
	var escala_base := sprite.scale
	npc.set_meta("reaccion_evento_activa", true)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	match gesto:
		"sobresalto":
			tween.tween_property(sprite, "scale", escala_base * Vector2(0.90, 1.08), 0.10)
			tween.tween_property(sprite, "scale", escala_base, 0.24)
		"mirada_rapida":
			tween.tween_property(sprite, "scale", escala_base * Vector2(1.035, 0.965), 0.12)
			tween.tween_property(sprite, "scale", escala_base, 0.22)
		"asentir":
			tween.tween_property(sprite, "scale:y", escala_base.y * 0.965, 0.13)
			tween.tween_property(sprite, "scale:y", escala_base.y, 0.16)
		"evitar_mirada":
			tween.tween_property(sprite, "scale", escala_base * Vector2(0.985, 1.015), 0.16)
			tween.tween_property(sprite, "scale", escala_base, 0.20)
		"aplaudir":
			tween.tween_property(sprite, "scale", escala_base * Vector2(1.04, 0.96), 0.14)
			tween.tween_property(sprite, "scale", escala_base, 0.14)
			tween.tween_property(sprite, "scale", escala_base * Vector2(1.03, 0.97), 0.14)
			tween.tween_property(sprite, "scale", escala_base, 0.18)
		"reir":
			tween.tween_property(sprite, "scale:y", escala_base.y * 0.96, 0.15)
			tween.tween_property(sprite, "scale:y", escala_base.y, 0.16)
			tween.tween_property(sprite, "scale:y", escala_base.y * 0.975, 0.14)
			tween.tween_property(sprite, "scale:y", escala_base.y, 0.18)
		_:
			tween.tween_property(sprite, "scale:y", escala_base.y * 0.97, 0.16)
			tween.tween_property(sprite, "scale:y", escala_base.y, 0.2)
	tween.tween_callback(_finalizar_reaccion_visual.bind(npc, sprite, escala_base))
	npc.set_meta("reaccion_evento_tween", tween)
	return true


func _finalizar_reaccion_visual(npc: Creature, sprite: Sprite2D, escala_base: Vector2) -> void:
	if is_instance_valid(sprite):
		sprite.scale = escala_base
	if is_instance_valid(npc):
		var direccion_anterior: Variant = npc.get_meta("reaccion_evento_direccion_anterior", Vector2.ZERO)
		if (
			direccion_anterior is Vector2
			and (direccion_anterior as Vector2).length_squared() > 0.01
			and npc.has_method("mirar_hacia")
			and npc.velocity.length() <= 5.0
			and not npc.get_meta("rutina_en_transito", false)
		):
			npc.call("mirar_hacia", npc.global_position + (direccion_anterior as Vector2))
		npc.remove_meta("reaccion_evento_direccion_anterior")
		npc.remove_meta("reaccion_evento_activa")
		npc.remove_meta("reaccion_evento_tween")


## Reconocimientos breves cuando dos habitantes coinciden de forma natural.
## No inicia diálogo, no altera rutas ni modifica la relación entre ellos.
func _actualizar_saludos_espontaneos(delta: float) -> void:
	_temporizador_saludos += maxf(delta, 0.0)
	if _temporizador_saludos < 0.65:
		return
	_temporizador_saludos = 0.0

	var npcs := _obtener_npcs_torres()
	if npcs.size() < 2:
		return

	for i in range(npcs.size()):
		var npc_a := npcs[i]
		if not _npc_puede_saludar_espontaneamente(npc_a):
			continue
		for j in range(i + 1, npcs.size()):
			var npc_b := npcs[j]
			if not _npc_puede_saludar_espontaneamente(npc_b):
				continue
			if npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_SALUDO_ESPONTANEO:
				continue

			var id_a := npc_a.get_personaje_game_id().strip_edges()
			var id_b := npc_b.get_personaje_game_id().strip_edges()
			if id_a.is_empty() or id_b.is_empty():
				continue
			var clave := id_a + "|" + id_b if id_a < id_b else id_b + "|" + id_a
			var ultimo_saludo := float(_saludos_espontaneos.get(clave, -1000.0))
			if _tiempo_sistema - ultimo_saludo < ENFRIAMIENTO_SALUDO_ESPONTANEO:
				continue

			# Los vínculos son direccionales: A puede confiar en B más de lo
			# que B confía en A. Cada habitante decide desde su propia relación.
			var relacion_a: Dictionary = {}
			var relacion_b: Dictionary = {}
			if is_instance_valid(_relationship_system):
				relacion_a = _relationship_system.obtener_relacion_entre_npc(id_a, id_b)
				relacion_b = _relationship_system.obtener_relacion_entre_npc(id_b, id_a)
			var estilo_a := seleccionar_estilo_saludo_desde_relacion(npc_a.get_nombre_visual(), relacion_a)
			var estilo_b := seleccionar_estilo_saludo_desde_relacion(npc_b.get_nombre_visual(), relacion_b)
			if estilo_a == "ninguno" and estilo_b == "ninguno":
				_saludos_espontaneos[clave] = _tiempo_sistema
				continue

			# Cada persona responde a su manera: una puede reconocer al otro
			# mientras la otra apenas levanta la mirada o sigue con lo suyo.
			if estilo_a != "ninguno" and npc_a.has_method("mirar_hacia"):
				npc_a.call("mirar_hacia", npc_b.global_position)
			if estilo_b != "ninguno" and npc_b.has_method("mirar_hacia"):
				npc_b.call("mirar_hacia", npc_a.global_position)
			var gesto_a := _iniciar_gesto_saludo(npc_a, estilo_a)
			var gesto_b := _iniciar_gesto_saludo(npc_b, estilo_b)
			if gesto_a or gesto_b:
				_saludos_espontaneos[clave] = _tiempo_sistema
				if _saludos_espontaneos.size() > 96:
					var claves_antiguas := _saludos_espontaneos.keys()
					for indice in range(mini(24, claves_antiguas.size())):
						_saludos_espontaneos.erase(claves_antiguas[indice])
				return


func _npc_puede_saludar_espontaneamente(npc: Creature) -> bool:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	if npc.velocity.length() > 5.0:
		return false
	for meta_clave in [
		"rutina_en_edificio",
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"dialogo_rutina_pausada",
		"conversacion_npc_bloqueada",
		"cinematica_npc_activa",
		"_conversacion_ambiental_activa",
		"saludo_espontaneo_activo"
	]:
		if npc.get_meta(meta_clave, false):
			return false
	return is_instance_valid(npc.get_node_or_null("Sprite2D"))


func _iniciar_gesto_saludo(npc: Creature, estilo_saludo: String) -> bool:
	if not _npc_puede_saludar_espontaneamente(npc):
		return false
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return false
	var escala_base := sprite.scale
	npc.set_meta("saludo_espontaneo_activo", true)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sprite, "scale:y", escala_base.y * 0.96, 0.13)
	tween.tween_property(sprite, "scale:y", escala_base.y, 0.17)
	if estilo_saludo == "doble":
		tween.tween_interval(0.12)
		tween.tween_property(sprite, "scale:y", escala_base.y * 0.975, 0.12)
		tween.tween_property(sprite, "scale:y", escala_base.y, 0.17)
	elif estilo_saludo == "discreto":
		tween.tween_property(sprite, "scale", escala_base * Vector2(1.012, 0.99), 0.10)
		tween.tween_property(sprite, "scale", escala_base, 0.16)
	tween.tween_callback(_finalizar_gesto_saludo.bind(npc, sprite, escala_base))
	npc.set_meta("saludo_espontaneo_tween", tween)
	return true


func _finalizar_gesto_saludo(npc: Creature, sprite: Sprite2D, escala_base: Vector2) -> void:
	if is_instance_valid(sprite):
		sprite.scale = escala_base
	if is_instance_valid(npc):
		npc.remove_meta("saludo_espontaneo_activo")
		npc.remove_meta("saludo_espontaneo_tween")


func _buscar_conversacion(jugador: Node2D) -> void:
	var tiempo := _world_atmosphere.obtener_tiempo()
	if not tiempo.get("calendario_cargado", false):
		return
	var clave_dia := "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]
	if _vistas_por_dia.get("dia", "") != clave_dia:
		_vistas_por_dia = {"dia": clave_dia}

	var npcs := _obtener_npcs_torres()
	if npcs.size() < 2:
		return
	if _buscar_encuentro_trio_mara_ivo_nima(jugador, clave_dia):
		return
	if _buscar_rutina_compartida(jugador, tiempo, clave_dia):
		return

	# Las historias cotidianas de los habitantes locales no dependen de la misión
	# de la carreta ni de relaciones canónicas almacenadas en Supabase.
	for conversacion_local in CONVERSACIONES_HABITANTES:
		if not cumple_activacion_historia(conversacion_local, tiempo):
			continue
		var clave_local := str(conversacion_local.get("clave", ""))
		var progreso_local_variant: Variant = _progreso_parejas.get(clave_local, {})
		var progreso_local: Dictionary = progreso_local_variant if progreso_local_variant is Dictionary else {}
		if int(progreso_local.get("etapa", 0)) >= 3 or _vistas_por_dia.get(clave_local, false):
			continue
		var requisito_variant: Variant = conversacion_local.get("requiere_progreso", "")
		if requisito_variant is Dictionary:
			var requisito_datos := requisito_variant as Dictionary
			var requisito_clave := str(requisito_datos.get("clave", "")).strip_edges()
			var etapa_requerida := maxi(1, int(requisito_datos.get("etapa", 1)))
			if not requisito_clave.is_empty():
				var progreso_requisito_variant: Variant = _progreso_parejas.get(requisito_clave, {})
				var progreso_requisito: Dictionary = progreso_requisito_variant if progreso_requisito_variant is Dictionary else {}
				if int(progreso_requisito.get("etapa", 0)) < etapa_requerida:
					continue
		else:
			var requisito_local := str(requisito_variant).strip_edges()
			if not requisito_local.is_empty():
				var progreso_requisito_variant: Variant = _progreso_parejas.get(requisito_local, {})
				var progreso_requisito: Dictionary = progreso_requisito_variant if progreso_requisito_variant is Dictionary else {}
				if int(progreso_requisito.get("etapa", 0)) < 1:
					continue
		var local_a := _npc_por_nombre.get(str(conversacion_local.get("npc_a", ""))) as Creature
		var local_b := _npc_por_nombre.get(str(conversacion_local.get("npc_b", ""))) as Creature
		if not _npc_puede_participar_historia(local_a, local_b):
			continue
		if not _distancia_historia_valida(local_a, local_b):
			continue
		if jugador.global_position.distance_to(local_a.global_position) > DISTANCIA_ACTIVACION_HISTORIA and jugador.global_position.distance_to(local_b.global_position) > DISTANCIA_ACTIVACION_HISTORIA:
			continue
		var evento_local := conversacion_local.duplicate(true)
		evento_local["_vista_diaria_clave"] = clave_local
		evento_local["_vista_diaria_dia"] = clave_dia
		_iniciar_conversacion(evento_local)
		return

	# Las cadenas narrativas principales conservan su condición de desbloqueo.
	if _mision_carreta_completada(_mission_manager):
		for conversacion in CONVERSACIONES:
			if not cumple_activacion_historia(conversacion, tiempo):
				continue
			var requisito_principal_variant: Variant = conversacion.get("requiere_progreso", "")
			if requisito_principal_variant is Dictionary:
				var requisito_principal_datos := requisito_principal_variant as Dictionary
				var clave_requisito_principal_dic := str(requisito_principal_datos.get("clave", "")).strip_edges()
				var etapa_requerida_principal := maxi(1, int(requisito_principal_datos.get("etapa", 1)))
				if not clave_requisito_principal_dic.is_empty():
					var progreso_requisito_principal_dic_variant: Variant = _progreso_parejas.get(clave_requisito_principal_dic, {})
					var progreso_requisito_principal_dic: Dictionary = progreso_requisito_principal_dic_variant if progreso_requisito_principal_dic_variant is Dictionary else {}
					if int(progreso_requisito_principal_dic.get("etapa", 0)) < etapa_requerida_principal:
						continue
			elif not str(requisito_principal_variant).strip_edges().is_empty():
				var clave_requisito_principal_texto := str(requisito_principal_variant).strip_edges()
				var progreso_requisito_principal_texto_variant: Variant = _progreso_parejas.get(clave_requisito_principal_texto, {})
				var progreso_requisito_principal_texto: Dictionary = progreso_requisito_principal_texto_variant if progreso_requisito_principal_texto_variant is Dictionary else {}
				if int(progreso_requisito_principal_texto.get("etapa", 0)) < 1:
					continue
			var clave := str(conversacion.get("clave", ""))
			var progreso_variant: Variant = _progreso_parejas.get(clave, {})
			var progreso: Dictionary = progreso_variant if progreso_variant is Dictionary else {}
			if int(progreso.get("etapa", 0)) >= 3:
				continue
			if _vistas_por_dia.get(clave, false):
				continue
			var npc_a := _npc_por_nombre.get(str(conversacion.get("npc_a", ""))) as Creature
			var npc_b := _npc_por_nombre.get(str(conversacion.get("npc_b", ""))) as Creature
			if not _npc_puede_participar_historia(npc_a, npc_b):
				continue
			if not _distancia_historia_valida(npc_a, npc_b):
				continue
			if jugador.global_position.distance_to(npc_a.global_position) > DISTANCIA_ACTIVACION_HISTORIA and jugador.global_position.distance_to(npc_b.global_position) > DISTANCIA_ACTIVACION_HISTORIA:
				continue
			var evento_principal := conversacion.duplicate(true)
			evento_principal["_vista_diaria_clave"] = clave
			evento_principal["_vista_diaria_dia"] = clave_dia
			_iniciar_conversacion(evento_principal)
			return

	_buscar_acontecimiento_diario(jugador, tiempo, clave_dia)


func _buscar_acontecimiento_diario(
	jugador: Node2D,
	tiempo: Dictionary,
	clave_dia: String
) -> void:
	var diario_variant: Variant = _progreso_parejas.get("_acontecimientos_diarios", {})
	var diario: Dictionary = diario_variant.duplicate(true) if diario_variant is Dictionary else {}
	if str(diario.get("ultimo_dia", "")) == clave_dia:
		return
	if _vistas_por_dia.get("acontecimiento_diario", false):
		return

	var historial_variant: Variant = diario.get("historial", [])
	var historial: Array = historial_variant.duplicate(true) if historial_variant is Array else []
	var claves_recientes: Array[String] = []
	for registro_variant in historial.slice(maxi(0, historial.size() - 3)):
		if registro_variant is Dictionary:
			claves_recientes.append(str((registro_variant as Dictionary).get("clave", "")))

	# La fecha determina el orden inicial, de modo que la partida no repite
	# resultados distintos al recargar el mismo día.
	var base := posmod(int(tiempo.get("anio", 0)) * 367 + int(tiempo.get("dia", 1)), ACONTECIMIENTOS_DIARIOS.size())
	for desplazamiento in range(ACONTECIMIENTOS_DIARIOS.size()):
		var indice := posmod(base + desplazamiento, ACONTECIMIENTOS_DIARIOS.size())
		var acontecimiento: Dictionary = ACONTECIMIENTOS_DIARIOS[indice]
		var clave := str(acontecimiento.get("clave", ""))
		if clave.is_empty() or clave in claves_recientes:
			continue
		var npc_a := _npc_por_nombre.get(str(acontecimiento.get("npc_a", ""))) as Creature
		var npc_b := _npc_por_nombre.get(str(acontecimiento.get("npc_b", ""))) as Creature
		if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
			continue
		if npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_ENTRE_NPC:
			continue
		if jugador.global_position.distance_to(npc_a.global_position) > DISTANCIA_JUGADOR and jugador.global_position.distance_to(npc_b.global_position) > DISTANCIA_JUGADOR:
			continue

		var evento := acontecimiento.duplicate(true)
		evento["_clave_acontecimiento"] = clave
		evento["_dia_acontecimiento"] = clave_dia
		evento["clave"] = "diario_%s_%s" % [clave, clave_dia.replace(":", "_")]
		evento["_acontecimiento_diario"] = true
		_iniciar_conversacion(evento)
		_vistas_por_dia = actualizar_vista_acontecimiento_diario(
			_vistas_por_dia,
			_conversacion_activa,
			clave_dia
		)
		return


func _guardar_objeto_del_acontecimiento() -> void:
	var etiqueta := str(_conversacion_activa.get("objeto_visual", "")).strip_edges()
	if etiqueta.is_empty():
		return
	var npc_nombre := str(_conversacion_activa.get("npc_b", "")).strip_edges().to_lower()
	var npc := _npc_por_nombre.get(npc_nombre) as Creature
	if not is_instance_valid(npc):
		return
	var tiempo := _world_atmosphere.obtener_tiempo() if is_instance_valid(_world_atmosphere) else {}
	var clave_dia := "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]
	var diario_variant: Variant = _progreso_parejas.get("_acontecimientos_diarios", {})
	var diario: Dictionary = diario_variant.duplicate(true) if diario_variant is Dictionary else {}
	diario["objeto_dia"] = clave_dia
	diario["objeto_etiqueta"] = etiqueta
	diario["objeto_tipo"] = str(_conversacion_activa.get("tipo_visual", "paquete"))
	var posicion_objeto := npc.global_position + Vector2(20.0, 12.0)
	diario["objeto_posicion"] = [posicion_objeto.x, posicion_objeto.y]
	_progreso_parejas["_acontecimientos_diarios"] = diario
	if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
		_game_state.call("guardar_conversaciones_npc", _progreso_parejas)
	_restaurar_objeto_evento_diario(tiempo)


func _restaurar_objeto_evento_diario(tiempo: Dictionary) -> void:
	var zona: Node2D = _zone_manager.obtener_zona_actual() as Node2D if is_instance_valid(_zone_manager) else null
	if not is_instance_valid(zona):
		return
	var diario_variant: Variant = _progreso_parejas.get("_acontecimientos_diarios", {})
	if not diario_variant is Dictionary:
		return
	var diario := diario_variant as Dictionary
	var clave_dia := "%d:%d" % [int(tiempo.get("anio", 0)), int(tiempo.get("dia", 1))]
	if str(diario.get("objeto_dia", "")) != clave_dia:
		if is_instance_valid(_objeto_evento_diario):
			_objeto_evento_diario.queue_free()
		_objeto_evento_diario = null
		_zona_objeto_evento = null
		return
	if is_instance_valid(_objeto_evento_diario) and _zona_objeto_evento != zona:
		_objeto_evento_diario.queue_free()
		_objeto_evento_diario = null
		_zona_objeto_evento = null
	if is_instance_valid(_objeto_evento_diario):
		return
	var posicion_variant: Variant = diario.get("objeto_posicion", [])
	if not posicion_variant is Array or (posicion_variant as Array).size() < 2:
		return
	var posicion_datos := posicion_variant as Array
	var posicion := Vector2(float(posicion_datos[0]), float(posicion_datos[1]))
	var etiqueta := str(diario.get("objeto_etiqueta", "")).strip_edges()
	if etiqueta.is_empty():
		return
	_crear_objeto_visual_evento(zona, posicion, etiqueta, str(diario.get("objeto_tipo", "paquete")))


func _crear_objeto_visual_evento(zona: Node2D, posicion: Vector2, etiqueta: String, tipo: String) -> void:
	var objeto := Node2D.new()
	objeto.name = "DailyEventProp"
	objeto.z_index = 12
	var base := Polygon2D.new()
	base.polygon = PackedVector2Array([
		Vector2(-10.0, -5.0), Vector2(10.0, -5.0),
		Vector2(10.0, 5.0), Vector2(-10.0, 5.0)
	])
	var acento := Polygon2D.new()
	acento.polygon = PackedVector2Array([
		Vector2(-10.0, -5.0), Vector2(10.0, -5.0),
		Vector2(10.0, -2.0), Vector2(-10.0, -2.0)
	])
	match tipo:
		"notas":
			base.color = Color("#D6C49A")
			acento.color = Color("#806B4D")
			base.polygon = PackedVector2Array([Vector2(-9,-6),Vector2(9,-6),Vector2(9,6),Vector2(-9,6)])
			acento.polygon = PackedVector2Array([Vector2(-5,-6),Vector2(-3,-6),Vector2(-3,6),Vector2(-5,6)])
		"metal":
			base.color = Color("#85877F")
			acento.color = Color("#C3BDA7")
			base.polygon = PackedVector2Array([Vector2(-9,-3),Vector2(-5,-7),Vector2(7,-7),Vector2(10,-2),Vector2(7,5),Vector2(-7,5)])
		"cartel":
			base.color = Color("#765035")
			acento.color = Color("#C8AD7A")
			base.polygon = PackedVector2Array([Vector2(-2,-11),Vector2(2,-11),Vector2(2,9),Vector2(-2,9)])
		"pan":
			base.color = Color("#B9854E")
			acento.color = Color("#E0BB7B")
			base.polygon = PackedVector2Array([Vector2(-9,2),Vector2(-8,-3),Vector2(-4,-7),Vector2(5,-7),Vector2(9,-2),Vector2(8,4),Vector2(3,7),Vector2(-6,6)])
		_:
			base.color = Color("#8B6847")
			acento.color = Color("#D4B17A")
	objeto.add_child(base)
	objeto.add_child(acento)
	var sombra := Polygon2D.new()
	sombra.polygon = PackedVector2Array([Vector2(-12,7),Vector2(12,7),Vector2(9,10),Vector2(-9,10)])
	sombra.color = Color(0.05, 0.035, 0.02, 0.42)
	objeto.add_child(sombra)
	objeto.move_child(sombra, 0)
	var nombre := Label.new()
	nombre.text = etiqueta
	nombre.position = Vector2(-34.0, -25.0)
	nombre.custom_minimum_size = Vector2(68.0, 0.0)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.add_theme_font_override("font", FONT_PIXEL)
	nombre.add_theme_font_size_override("font_size", 7)
	nombre.add_theme_color_override("font_color", Color("#F2E8D8"))
	nombre.add_theme_color_override("font_outline_color", Color("#17110D"))
	nombre.add_theme_constant_override("outline_size", 2)
	objeto.add_child(nombre)
	zona.add_child(objeto)
	objeto.global_position = posicion
	_objeto_evento_diario = objeto
	_zona_objeto_evento = zona
	# La aparición del objeto puede llamar la atención de quienes estén cerca.
	call_deferred("_reaccionar_a_objeto_cotidiano", objeto)


## Reacción discreta de habitantes cercanos cuando aparece un objeto de una escena.
## No los desplaza ni inicia conversaciones nuevas.
func _reaccionar_a_objeto_cotidiano(objeto: Node2D) -> void:
	if not is_instance_valid(objeto) or not objeto.is_inside_tree():
		return
	if not is_instance_valid(_zone_manager) or str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		return
	var candidatos: Array[Dictionary] = []
	for npc in _obtener_npcs_torres():
		if not _npc_puede_reaccionar_evento(npc):
			continue
		var distancia := npc.global_position.distance_to(objeto.global_position)
		if distancia > 128.0:
			continue
		candidatos.append({"npc": npc, "distancia": distancia})

	# La reacción pertenece a quienes realmente están mirando desde cerca,
	# no a los primeros NPC que casualmente devuelve el grupo.
	candidatos.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.get("distancia", INF)) < float(b.get("distancia", INF))
	)
	var reaccionados := 0
	for candidato in candidatos:
		if reaccionados >= 3:
			break
		var npc := candidato.get("npc") as Creature
		if not is_instance_valid(npc):
			continue
		if _iniciar_reaccion_visual(npc, "mirada_rapida"):
			reaccionados += 1




## Catálogo de lectura para el inspector de administración. Devuelve copias, nunca referencias mutables.
func obtener_narrativa_personaje(personaje_id: String) -> Dictionary:
	var resultado := {"dialogos": [], "escenas": [], "eventos": []}
	if personaje_id.strip_edges().is_empty():
		return resultado
	resultado["dialogos"] = WorldData.obtener_dialogos_game_de_personaje(personaje_id)
	var personaje := WorldData.obtener_personaje_game_por_id(personaje_id)
	var nombre := str(personaje.get("nombre", "")).strip_edges().to_lower()
	for conversacion in CONVERSACIONES:
		var npc_a := str(conversacion.get("npc_a", "")).to_lower()
		var npc_b := str(conversacion.get("npc_b", "")).to_lower()
		if nombre != npc_a and nombre != npc_b:
			continue
		var clave := str(conversacion.get("clave", ""))
		var gestos := _obtener_gestos_escena_admin(clave)
		resultado["escenas"].append({
			"clave": clave, "titulo": _titulo_narrativo(clave),
			"npc_a": npc_a, "npc_b": npc_b, "etapas": "1, 2 y 3",
			"lineas": conversacion.get("lineas", []).duplicate(true),
			"lineas_siguientes": conversacion.get("lineas_siguientes", []).duplicate(true),
			"lineas_tercera_etapa": conversacion.get("lineas_tercera_etapa", []).duplicate(true),
			"lineas_tercera_tension": conversacion.get("lineas_tercera_tension", []).duplicate(true),
			"lineas_alternativas": conversacion.get("lineas_alternativas", []).duplicate(true),
			"requisitos_texto": "Misión ayuda_horno_elian completada y etapa narrativa habilitada.",
			"mision_clave": "ayuda_horno_elian", "mision_estado": "completada", "etapa_minima": 0,
			"gesto_a": str(gestos.get("gesto_a", "asentir")),
			"gesto_b": str(gestos.get("gesto_b", "asentir"))
		})
	for acontecimiento in ACONTECIMIENTOS_DIARIOS:
		var npc_a := str(acontecimiento.get("npc_a", "")).to_lower()
		var npc_b := str(acontecimiento.get("npc_b", "")).to_lower()
		if nombre != npc_a and nombre != npc_b:
			continue
		var copia := acontecimiento.duplicate(true)
		copia["titulo"] = _titulo_narrativo(str(copia.get("clave", "")))
		copia["tipo"] = "cotidiano"
		copia["requisitos_texto"] = "Misión ayuda_horno_elian completada; selección diaria y ambos NPC presentes, disponibles y próximos al jugador."
		copia["mision_clave"] = "ayuda_horno_elian"
		copia["mision_estado"] = "completada"
		resultado["eventos"].append(copia)
	return resultado


func _obtener_gestos_escena_admin(clave: String) -> Dictionary:
	var gestos: Dictionary = {
		"elian_saira_hornada":{"gesto_a":"asentir","gesto_b":"saludar"},
		"bruna_darven_camino":{"gesto_a":"negar","gesto_b":"asentir"},
		"bruna_narel_evidencia":{"gesto_a":"trabajar","gesto_b":"asentir"},
		"darven_saira_avisos":{"gesto_a":"asentir","gesto_b":"saludar"},
		"elian_narel_hornada":{"gesto_a":"saludar","gesto_b":"asentir"}
	}
	var resultado: Variant = gestos.get(clave, {})
	return resultado.duplicate(true) if resultado is Dictionary else {}


func _titulo_narrativo(clave: String) -> String:
	return clave.replace("_", " ").capitalize()


func _obtener_npcs_torres() -> Array[Creature]:
	var resultado: Array[Creature] = []
	_npc_por_nombre.clear()
	_npc_por_id.clear()
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if not nodo is Creature or not is_instance_valid(nodo):
			continue
		var npc := nodo as Creature
		var clave := npc.get_nombre_visual().strip_edges().to_lower()
		if clave.is_empty():
			continue
		_npc_por_nombre[clave] = npc
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if not personaje_id.is_empty():
			_npc_por_id[personaje_id] = npc
		resultado.append(npc)
	return resultado


func _distancia_historia_valida(npc_a: Creature, npc_b: Creature) -> bool:
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return false
	if npc_a.global_position.distance_to(npc_b.global_position) <= DISTANCIA_ENTRE_NPC:
		return true
	var zona: Node = _zone_manager.obtener_zona_actual() as Node if is_instance_valid(_zone_manager) else null
	if not is_instance_valid(zona) or not zona.get("_interior_activo"):
		return false
	var edificio_actual := str(zona.get("_entrada_interior_id")).strip_edges()
	if edificio_actual.is_empty():
		return false
	for npc in [npc_a, npc_b]:
		if not npc.get_meta("rutina_en_edificio", false) or str(npc.get_meta("rutina_edificio_id", "")) != edificio_actual:
			return false
	return npc_a.global_position.distance_to(npc_b.global_position) <= 360.0


func _npc_puede_participar_historia(npc_a: Creature, npc_b: Creature) -> bool:
	if _npc_puede_conversar(npc_a) and _npc_puede_conversar(npc_b):
		return true
	var zona: Node = _zone_manager.obtener_zona_actual() as Node if is_instance_valid(_zone_manager) else null
	if not is_instance_valid(zona) or not zona.get("_interior_activo"):
		return false
	var edificio_actual := str(zona.get("_entrada_interior_id")).strip_edges()
	if edificio_actual.is_empty():
		return false
	for npc in [npc_a, npc_b]:
		if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
			return false
		if not npc.get_meta("rutina_en_edificio", false) or str(npc.get_meta("rutina_edificio_id", "")) != edificio_actual:
			return false
		for meta_clave in ["rutina_en_transito", "actividad_social_activa", "acercamiento_social_activo", "dialogo_rutina_pausada", "conversacion_npc_bloqueada", "cinematica_npc_activa"]:
			if npc.get_meta(meta_clave, false):
				return false
		if npc.velocity.length() > 5.0:
			return false
	return true


func _npc_presente_y_vivo(npc: Creature) -> bool:
	return (
		is_instance_valid(npc)
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
		and npc.is_visible_in_tree()
		and npc.is_alive
	)


func _npc_puede_conversar(npc: Creature) -> bool:
	if _conversacion_activa.get("_reunion_castillo", false):
		return _esta_en_reunion_castillo() and _npc_puede_participar_reunion(npc)
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	# Un NPC ocupado en otra interacción, acercamiento o actividad no puede
	# ser tomado por una conversación ambiental distinta.
	for meta_clave in [
		"rutina_en_edificio",
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"dialogo_rutina_pausada",
		"conversacion_npc_bloqueada",
		"cinematica_npc_activa"
	]:
		if npc.get_meta(meta_clave, false):
			return false
	if npc.velocity.length() > 5.0:
		return false
	return true


func _iniciar_conversacion(conversacion: Dictionary) -> void:
	_conversacion_activa = conversacion.duplicate(true)
	var participantes: Array[Creature] = []
	for clave_participante in ["npc_a", "npc_b", "npc_c"]:
		var nombre_participante := str(_conversacion_activa.get(clave_participante, "")).strip_edges().to_lower()
		var participante := _npc_por_nombre.get(nombre_participante) as Creature
		if is_instance_valid(participante):
			participante.set_meta("_conversacion_ambiental_activa", true)
			participantes.append(participante)
	# Al comenzar, cada participante reconoce a la persona más cercana.
	# No se fuerza movimiento: sólo se actualiza la orientación visual.
	for participante in participantes:
		if not participante.has_method("mirar_hacia") or participantes.size() < 2:
			continue
		var interlocutor: Creature = null
		var distancia_menor := INF
		for candidato in participantes:
			if candidato == participante:
				continue
			var distancia := participante.global_position.distance_squared_to(candidato.global_position)
			if distancia < distancia_menor:
				distancia_menor = distancia
				interlocutor = candidato
		if is_instance_valid(interlocutor):
			participante.call("mirar_hacia", interlocutor.global_position)
	_jugador_observando_conversacion = false
	var tiempo := _world_atmosphere.obtener_tiempo()
	var clave_progreso := str(_conversacion_activa.get("clave", ""))
	var progreso_variant: Variant = _progreso_parejas.get(clave_progreso, {})
	var progreso: Dictionary = progreso_variant if progreso_variant is Dictionary else {}
	var etapa := int(progreso.get("etapa", 0))
	_conversacion_activa["_etapa_progreso"] = etapa
	if etapa == 1:
		var siguientes_variant: Variant = _conversacion_activa.get("lineas_siguientes", [])
		if siguientes_variant is Array and not (siguientes_variant as Array).is_empty():
			_conversacion_activa["lineas"] = (siguientes_variant as Array).duplicate(true)
	elif etapa == 2:
		var tercera_variant: Variant = _conversacion_activa.get("lineas_tercera_etapa", [])
		if tercera_variant is Array and not (tercera_variant as Array).is_empty():
			_conversacion_activa["lineas"] = (tercera_variant as Array).duplicate(true)
		var tension := float(progreso.get("tension", 0.0))
		var lineas_tensas_variant: Variant = _conversacion_activa.get("lineas_tercera_tension", [])
		if tension > 0.0 and lineas_tensas_variant is Array and not (lineas_tensas_variant as Array).is_empty():
			_conversacion_activa["lineas"] = (lineas_tensas_variant as Array).duplicate(true)
	var anio := int(tiempo.get("anio", 0))
	var dia := int(tiempo.get("dia", 1))
	var hora := float(tiempo.get("hora_del_dia", 12.0))
	var franja := 0
	if hora >= 6.0 and hora < 12.0:
		franja = 1
	elif hora >= 12.0 and hora < 18.0:
		franja = 2
	elif hora >= 18.0:
		franja = 3

	# lineas_alternativas admite tanto el formato antiguo (una lista plana
	# de intervenciones) como una lista de listas para futuras variantes.
	var alternativas_variant: Variant = _conversacion_activa.get("lineas_alternativas", [])
	var variantes: Array = []
	if alternativas_variant is Array and not (alternativas_variant as Array).is_empty():
		var alternativas := alternativas_variant as Array
		if alternativas[0] is Dictionary:
			variantes.append(alternativas)
		else:
			for alternativa_variant in alternativas:
				if alternativa_variant is Array and not (alternativa_variant as Array).is_empty():
					variantes.append(alternativa_variant)

	if etapa == 0 and not variantes.is_empty():
		var tono := str(_conversacion_activa.get("tono_relacion", "cordial"))
		if is_instance_valid(_relationship_system):
			var npc_a_relacion := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", "")).to_lower()) as Creature
			var npc_b_relacion := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", "")).to_lower()) as Creature
			if is_instance_valid(npc_a_relacion) and is_instance_valid(npc_b_relacion):
				var relacion_par: Dictionary = _relationship_system.obtener_relacion_entre_npc(
					npc_a_relacion.get_personaje_game_id(),
					npc_b_relacion.get_personaje_game_id()
				)
				if float(relacion_par.get("tension", 0.0)) >= 1.0:
					tono = "tensa"
				elif float(relacion_par.get("confianza", 0.0)) >= 1.0 and float(relacion_par.get("colaboracion", 0.0)) > 0.0:
					tono = "cercana"
				elif float(relacion_par.get("confianza", 0.0)) <= -1.0:
					tono = "prudente"
		var desplazamiento := 0
		match tono:
			"cercana":
				desplazamiento = 1
			"tensa":
				desplazamiento = 2
			"prudente":
				desplazamiento = 3
		var indice := posmod(anio + dia + franja + desplazamiento, variantes.size() + 1)
		if indice > 0:
			_conversacion_activa["lineas"] = (variantes[indice - 1] as Array).duplicate(true)

	_indice_linea = 0
	_temporizador_linea = 0.0
	if es_conversacion_historia(_conversacion_activa):
		_ocultar_burbujas()
	else:
		_mostrar_linea_actual()
	if es_conversacion_historia(_conversacion_activa):
		var npc_a_historia := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
		var npc_b_historia := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
		if is_instance_valid(npc_a_historia) and is_instance_valid(npc_b_historia):
			var centro_historia := (npc_a_historia.global_position + npc_b_historia.global_position) * 0.5
			var duracion_historia := 1.0
			var lineas_historia: Array = _conversacion_activa.get("lineas", [])
			for linea_variant in lineas_historia:
				if not linea_variant is Dictionary:
					continue
				var linea_historia := linea_variant as Dictionary
				var texto_historia := str(linea_historia.get("texto", ""))
				var npc_linea_historia := _npc_por_nombre.get(str(linea_historia.get("npc", "")).to_lower()) as Creature
				if is_instance_valid(npc_linea_historia):
					texto_historia = NPC_VOICE_PROFILE.adaptar(texto_historia, npc_linea_historia.get_nombre_visual())
				duracion_historia += clampf(
					1.2 + float(texto_historia.length()) * SEGUNDOS_POR_CARACTER,
					DURACION_LINEA_MINIMA,
					DURACION_LINEA_MAXIMA
				)
			cinematica_narrativa_solicitada.emit(
				str(_conversacion_activa.get("clave", "")),
				npc_a_historia.get_nombre_visual(),
				npc_b_historia.get_nombre_visual(),
				centro_historia,
				etapa + 1,
				duracion_historia
			)
	print("NPCConversationSystem: conversación ambiental iniciada: ", conversacion.get("clave", ""))


## Inicia una conversación breve generada por un encuentro social ya resuelto
## por NPCScheduleSystem. Sus efectos sociales no se vuelven a aplicar aquí.
func iniciar_conversacion_social_autonoma(npc_a: Creature, npc_b: Creature, motivo: Dictionary) -> bool:
	if not _conversacion_activa.is_empty():
		return false
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b) or npc_a == npc_b:
		return false
	if not npc_a.is_alive or not npc_b.is_alive:
		return false
	_obtener_npcs_torres()
	if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
		return false
	if npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_ENTRE_NPC:
		return false

	var nombre_a := npc_a.get_nombre_visual().strip_edges().to_lower()
	var nombre_b := npc_b.get_nombre_visual().strip_edges().to_lower()
	var id_a := npc_a.get_personaje_game_id().strip_edges()
	var id_b := npc_b.get_personaje_game_id().strip_edges()
	if nombre_a.is_empty() or nombre_b.is_empty() or id_a.is_empty() or id_b.is_empty():
		return false

	var tipo := str(motivo.get("tipo", "buscar_compania"))
	var relacion: Dictionary = {}
	if is_instance_valid(_relationship_system):
		relacion = _relationship_system.obtener_relacion_entre_npc(id_a, id_b)
	var tono := "cordial"
	var tension := float(relacion.get("tension", 0.0))
	var confianza := float(relacion.get("confianza", 0.0))
	var amistad := float(relacion.get("amistad", 0.0))
	if tension >= 1.0:
		tono = "tensa"
	elif confianza >= 1.0 or amistad >= 2.0:
		tono = "cercana"

	var historial_variant: Variant = relacion.get("historial", [])
	var historial: Array = historial_variant if historial_variant is Array else []
	var indice_variante := int(relacion.get("interacciones", 0)) + historial.size()
	var antecedente := _obtener_referencia_historial_social(historial, tipo)
	var detalle := str(motivo.get("titulo", motivo.get("descripcion", "")))
	if antecedente.is_empty() and is_instance_valid(_relationship_system):
		var tema_previo: Dictionary = _relationship_system.obtener_ultimo_tema_conversacion_npc(id_a, id_b)
		if not tema_previo.is_empty():
			var tema_recordado := str(tema_previo.get("tema", "")).strip_edges()
			if not tema_recordado.is_empty():
				antecedente = "La última vez que hablamos nos quedamos con el tema de %s." % tema_recordado
	var lineas := NPC_VOICE_PROFILE.construir_dialogo_social(
		nombre_a,
		nombre_b,
		tipo,
		indice_variante,
		tono,
		detalle,
		antecedente
	)
	if lineas.is_empty():
		return false

	_iniciar_conversacion({
		"clave": "social_autonoma_%s_%s_%s_%d" % [nombre_a, nombre_b, tipo, indice_variante],
		"npc_a": nombre_a,
		"npc_b": nombre_b,
		"lineas": lineas,
		"solo_ambiental_local": true,
		"_sin_progreso_etapa": true,
		"_sin_dinamica_social": true,
		"_social_autonoma": true,
		"_tono_social": tono,
		"_variante_social": indice_variante,
		" _tema_social": detalle
	})
	return not _conversacion_activa.is_empty()


func _obtener_referencia_historial_social(historial: Array, tipo_actual: String) -> String:
	for indice in range(historial.size() - 1, -1, -1):
		if not historial[indice] is Dictionary:
			continue
		var recuerdo := historial[indice] as Dictionary
		var evento := str(recuerdo.get("evento", recuerdo.get("tipo", ""))).strip_edges()
		match evento:
			"promesa_cumplida":
				if tipo_actual not in ["cumplir_promesa"]:
					return "Después de lo que resolvimos la otra vez, quería saber cómo estabas."
			"ayudar", "resolver_asunto":
				if tipo_actual != "resolver_asunto":
					return "Me acordé de cuando te eché una mano. ¿Cómo siguió todo?"
			"compartir_conocimiento", "compartir_noticia":
				if tipo_actual != "compartir_noticia":
					return "Me quedé pensando en lo que me contaste la última vez."
			"apoyar", "resolver_desacuerdo":
				if tipo_actual != "resolver_desacuerdo":
					return "La otra vez me hizo bien que pudiéramos hablar con calma."
	return ""


func obtener_dialogo_historia(clave: String) -> Dictionary:
	if _conversacion_activa.is_empty():
		return {}
	if str(_conversacion_activa.get("clave", "")).strip_edges() != clave.strip_edges():
		return {}
	if not es_conversacion_historia(_conversacion_activa):
		return {}
	var lineas_origen: Variant = _conversacion_activa.get("lineas", [])
	if not lineas_origen is Array or (lineas_origen as Array).is_empty():
		return {}
	var lineas_dialogo: Array[Dictionary] = []
	for linea_variant in lineas_origen as Array:
		if not linea_variant is Dictionary:
			continue
		var linea := linea_variant as Dictionary
		var nombre := str(linea.get("npc", linea.get("hablante", ""))).strip_edges()
		var npc := _npc_por_nombre.get(nombre.to_lower()) as Creature
		if is_instance_valid(npc):
			nombre = npc.get_nombre_visual()
		var texto := str(linea.get("texto", linea.get("text", ""))).strip_edges()
		if nombre.is_empty() or texto.is_empty():
			continue
		var linea_dialogo: Dictionary = {"hablante": nombre, "texto": texto}
		for clave_variante in ["variantes_personalidad", "variantes_relacion"]:
			if linea.has(clave_variante) and linea[clave_variante] is Dictionary:
				linea_dialogo[clave_variante] = (linea[clave_variante] as Dictionary).duplicate(true)
		lineas_dialogo.append(linea_dialogo)
	if lineas_dialogo.is_empty():
		return {}
	var datos: Dictionary = {
		"clave": clave,
		"tipo_contenido": "historia",
		"lineas": lineas_dialogo
	}
	for clave_fondo in ["fondo", "imagen_fondo"]:
		if _conversacion_activa.has(clave_fondo):
			datos[clave_fondo] = _conversacion_activa[clave_fondo]
	return datos


func finalizar_cinematica_historia(clave: String, completada: bool = true) -> void:
	if _conversacion_activa.is_empty():
		return
	if str(_conversacion_activa.get("clave", "")).strip_edges() != clave.strip_edges():
		return
	if not es_conversacion_historia(_conversacion_activa):
		return
	_finalizar_conversacion(completada)


func _actualizar_conversacion(delta: float, jugador: Node2D, dialogo: Variant) -> void:
	if _conversacion_activa.get("_social_autonoma", false):
		_actualizar_conversacion_social_autonoma(delta, jugador, dialogo)
		return

	# La validez de los participantes se comprueba antes de pausar el avance
	# por un diálogo del jugador. Así una muerte o retirada no deja una
	# conversación ambiental bloqueada hasta que se cierre la ventana.
	var npc_a := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
	var npc_b := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
	var nombre_c := str(_conversacion_activa.get("npc_c", ""))
	var npc_c: Creature = null
	if not nombre_c.is_empty():
		npc_c = _npc_por_nombre.get(nombre_c) as Creature
	if not _npc_presente_y_vivo(npc_a) or not _npc_presente_y_vivo(npc_b):
		_finalizar_conversacion()
		return
	if not nombre_c.is_empty() and not _npc_presente_y_vivo(npc_c):
		_finalizar_conversacion()
		return

	if is_instance_valid(dialogo) and dialogo.esta_abierto():
		_ocultar_burbujas()
		_jugador_observando_conversacion = false
		return
	if not is_instance_valid(jugador) or not jugador.is_inside_tree():
		_finalizar_conversacion()
		return

	var es_historia_activa := es_conversacion_historia(_conversacion_activa)
	if es_historia_activa:
		if not _npc_puede_participar_historia(npc_a, npc_b):
			_finalizar_conversacion()
			return
	elif not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
		_finalizar_conversacion()
		return
	if not nombre_c.is_empty() and not (es_historia_activa and _npc_puede_participar_historia(npc_a, npc_c)) and not _npc_puede_conversar(npc_c):
		_finalizar_conversacion()
		return
	if es_historia_activa:
		if not _distancia_historia_valida(npc_a, npc_b):
			_finalizar_conversacion()
			return
		# Las historias ya no usan burbujas ni temporizadores ambientales:
		# Main las reproduce con CutsceneDirector + DialogueSystem.
		_ocultar_burbujas()
		return
	elif npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_ENTRE_NPC * 1.5:
		_finalizar_conversacion()
		return
	var distancia_a := jugador.global_position.distance_to(npc_a.global_position)
	var distancia_b := jugador.global_position.distance_to(npc_b.global_position)
	var distancia_jugador := minf(distancia_a, distancia_b)
	if is_instance_valid(npc_c):
		if npc_a.global_position.distance_to(npc_c.global_position) > DISTANCIA_ENTRE_NPC * 1.5 or npc_b.global_position.distance_to(npc_c.global_position) > DISTANCIA_ENTRE_NPC * 1.5:
			_finalizar_conversacion()
			return
		distancia_jugador = minf(distancia_jugador, jugador.global_position.distance_to(npc_c.global_position))
	var distancia_entrada := DISTANCIA_ENTRADA_OBSERVACION
	var distancia_salida := DISTANCIA_SALIDA_OBSERVACION
	if es_historia_activa:
		distancia_entrada = DISTANCIA_ACTIVACION_HISTORIA
		distancia_salida = DISTANCIA_ACTIVACION_HISTORIA + 60.0
	if _jugador_observando_conversacion:
		if distancia_jugador > distancia_salida:
			_ocultar_burbujas()
			_jugador_observando_conversacion = false
			return
	elif distancia_jugador > distancia_entrada:
		_ocultar_burbujas()
		return
	else:
		# Al volver a acercarse se recupera la intervención actual. No se reinicia
		# el tiempo de lectura: alejarse no permite congelar una frase indefinidamente.
		_jugador_observando_conversacion = true
		_mostrar_linea_actual(false)

	_temporizador_linea -= delta
	if _temporizador_linea <= 0.0:
		_indice_linea += 1
		var lineas: Array = _conversacion_activa.get("lineas", [])
		if _indice_linea >= lineas.size():
			_finalizar_conversacion(true)
			return
		_mostrar_linea_actual()


func _actualizar_conversacion_social_autonoma(delta: float, jugador: Node2D, dialogo: Variant) -> void:
	if _conversacion_activa.is_empty():
		return
	var npc_a := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
	var npc_b := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
	if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
		_finalizar_conversacion()
		return
	if npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_ENTRE_NPC * 2.0:
		_finalizar_conversacion()
		return

	var observando := false
	if is_instance_valid(jugador) and jugador.is_inside_tree():
		var distancia := minf(
			jugador.global_position.distance_to(npc_a.global_position),
			jugador.global_position.distance_to(npc_b.global_position)
		)
		observando = distancia <= DISTANCIA_ENTRADA_OBSERVACION
	if is_instance_valid(dialogo) and dialogo.esta_abierto():
		observando = false
	if observando:
		_jugador_observando_conversacion = true
		_mostrar_linea_actual(false)
	else:
		_jugador_observando_conversacion = false
		_ocultar_burbujas()

	# El reloj social avanza aunque el jugador esté lejos o tenga otro diálogo abierto.
	_temporizador_linea -= maxf(delta, 0.0)
	if _temporizador_linea <= 0.0:
		_indice_linea += 1
		var lineas: Array = _conversacion_activa.get("lineas", [])
		if _indice_linea >= lineas.size():
			_finalizar_conversacion(true)
			return
		if observando:
			_mostrar_linea_actual()


func _mostrar_linea_actual(reiniciar_temporizador: bool = true) -> void:
	var lineas: Array = _conversacion_activa.get("lineas", [])
	if _indice_linea < 0 or _indice_linea >= lineas.size():
		_finalizar_conversacion()
		return
	var linea_variant: Variant = lineas[_indice_linea]
	if not linea_variant is Dictionary:
		_finalizar_conversacion()
		return
	var linea := linea_variant as Dictionary
	var hablante := str(linea.get("npc", "")).strip_edges().to_lower()
	var npc := _npc_por_nombre.get(hablante) as Creature
	if not is_instance_valid(npc):
		_finalizar_conversacion()
		return
	var texto := str(linea.get("texto", "")).strip_edges()
	texto = NPC_VOICE_PROFILE.adaptar(texto, npc.get_nombre_visual())
	if texto.is_empty():
		_finalizar_conversacion()
		return

	_ocultar_burbujas()
	var burbuja := _obtener_burbuja(npc)
	if burbuja != null:
		var etiqueta := burbuja.get_node_or_null("Text") as Label
		if etiqueta != null:
			etiqueta.text = npc.get_nombre_visual() + ": " + texto
		burbuja.visible = true
		call_deferred("_ajustar_burbuja_a_pantalla", npc, burbuja)
	if reiniciar_temporizador:
		# Las intervenciones breves no se quedan suspendidas y las largas
		# reciben tiempo suficiente para leerse sin acelerar toda la escena.
		var duracion := clampf(
			1.2 + float(texto.length()) * SEGUNDOS_POR_CARACTER,
			DURACION_LINEA_MINIMA,
			DURACION_LINEA_MAXIMA
		)
		_temporizador_linea = duracion


func _obtener_burbuja(npc: Creature) -> PanelContainer:
	return _bubble_presenter.obtener_burbuja(npc)


func _ajustar_burbuja_a_pantalla(npc: Creature, panel: PanelContainer) -> void:
	_bubble_presenter.ajustar_burbuja_a_pantalla(npc, panel, get_viewport())


func _ocultar_burbujas() -> void:
	_bubble_presenter.ocultar_burbujas()


func _iniciar_actividad_del_acontecimiento() -> void:
	var clave := str(_conversacion_activa.get("_clave_acontecimiento", _conversacion_activa.get("clave", "")))
	var actividades: Dictionary = {
		"elian_saira_paquete": {"destino": Vector2(-205.0, -78.0), "duracion": 4.0},
		"bruna_darven_cartel": {"destino": Vector2(0.0, 0.0), "duracion": 6.0},
		"narel_saira_noticia": {"destino": Vector2(-370.0, -482.0), "duracion": 7.0},
		"elian_bruna_pan": {"destino": Vector2(0.0, 0.0), "duracion": 9.0},
		"darven_narel_turno": {"destino": Vector2(690.0, -170.0), "duracion": 6.0},
		"bruna_saira_cierre": {"destino": Vector2(-320.0, -122.0), "duracion": 7.0},
		"elian_darven_merienda": {"destino": Vector2(-205.0, -78.0), "duracion": 10.0},
		"narel_bruna_medidas": {"destino": Vector2(-320.0, -122.0), "duracion": 8.0}
	}
	var actividad_variant: Variant = actividades.get(clave, {})
	if not actividad_variant is Dictionary or actividad_variant.is_empty():
		return
	var actividad: Dictionary = actividad_variant
	var sistema := get_tree().get_first_node_in_group("npc_schedule_system")
	if not is_instance_valid(sistema) or not sistema.has_method("iniciar_actividad_social"):
		return
	var npc_a := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
	var npc_b := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
	if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
		return

	var destino: Vector2 = actividad.get("destino", Vector2.ZERO)
	var duracion := float(actividad.get("duracion", 5.0))
	var desplazamiento := Vector2(24.0, 0.0)
	var inicio_a: bool = sistema.call("iniciar_actividad_social", npc_a, destino + desplazamiento, duracion)
	if not inicio_a:
		return
	var inicio_b: bool = sistema.call("iniciar_actividad_social", npc_b, destino - desplazamiento, duracion)
	if not inicio_b:
		if sistema.has_method("_finalizar_actividad_social"):
			sistema.call("_finalizar_actividad_social", npc_a)
		return

	# La cámara espera hasta que ambos hayan llegado. Así no presenta el
	# encuentro mientras los NPC todavía caminan hacia el lugar.
	var movimiento_a := npc_a.get_node_or_null("CreatureMovement") as CreatureMovement
	var movimiento_b := npc_b.get_node_or_null("CreatureMovement") as CreatureMovement
	var espera := 0.0
	while espera < 24.0:
		if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
			return
		if not npc_a.get_meta("actividad_social_activa", false) or not npc_b.get_meta("actividad_social_activa", false):
			return
		var llego_a := is_instance_valid(movimiento_a) and movimiento_a.rutina_terminada()
		var llego_b := is_instance_valid(movimiento_b) and movimiento_b.rutina_terminada()
		if llego_a and llego_b:
			break
		await get_tree().create_timer(0.15).timeout
		espera += 0.15
	if espera >= 24.0 or not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return
	if npc_a.global_position.distance_to(npc_b.global_position) > 110.0:
		return
	var zona := _zone_manager.obtener_zona_actual() as Node2D if is_instance_valid(_zone_manager) else null
	if not is_instance_valid(zona):
		return
	cinematica_acontecimiento_solicitada.emit(
		clave,
		npc_a.get_nombre_visual(),
		npc_b.get_nombre_visual(),
		zona.to_global(destino)
	)


func _registrar_rutina_compartida() -> void:
	var rutina_variant: Variant = _conversacion_activa.get("rutina_compartida", {})
	if not rutina_variant is Dictionary or (rutina_variant as Dictionary).is_empty():
		return
	var rutina := (rutina_variant as Dictionary).duplicate(true)
	var clave := obtener_clave_rutina_compartida(_conversacion_activa)
	if clave.is_empty():
		clave = str(rutina.get("clave", "")).strip_edges()
	if clave.is_empty():
		return
	rutina["clave"] = clave
	var npc_a := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", "")).to_lower()) as Creature
	var npc_b := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", "")).to_lower()) as Creature
	if clave.is_empty() or not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return
	var tiempo: Dictionary = _world_atmosphere.obtener_tiempo() if is_instance_valid(_world_atmosphere) else {}
	var dias_por_anio := maxi(1, _world_atmosphere.dias_por_anio if is_instance_valid(_world_atmosphere) else 365)
	var numero_dia := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var rutinas_variant: Variant = _progreso_parejas.get("_rutinas_compartidas", {})
	var rutinas: Dictionary = rutinas_variant.duplicate(true) if rutinas_variant is Dictionary else {}
	var anterior_variant: Variant = rutinas.get(clave, {})
	var anterior: Dictionary = anterior_variant if anterior_variant is Dictionary else {}
	rutina["npc_a_id"] = npc_a.get_personaje_game_id()
	rutina["npc_b_id"] = npc_b.get_personaje_game_id()
	rutina["npc_a"] = str(_conversacion_activa.get("npc_a", "")).to_lower()
	rutina["npc_b"] = str(_conversacion_activa.get("npc_b", "")).to_lower()
	rutina = calcular_progreso_rutina_compartida(rutina, anterior, numero_dia)
	rutinas[clave] = rutina
	_progreso_parejas["_rutinas_compartidas"] = rutinas
	if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
		_game_state.call("guardar_conversaciones_npc", _progreso_parejas)


## Conversación de tres participantes: sólo se activa cuando el encuentro
## programado está completo y las tres personas están realmente presentes.
func _buscar_encuentro_trio_mara_ivo_nima(jugador: Node2D, clave_dia: String) -> bool:
	if not is_instance_valid(jugador) or not is_instance_valid(_relationship_system):
		return false
	if str(_vistas_por_dia.get("encuentro_trio_mara_ivo_nima", "")) == clave_dia:
		return false
	var nombres: Array[String] = ["mara", "ivo", "nima"]
	var participantes: Dictionary = {}
	for nombre in nombres:
		var npc := _npc_por_nombre.get(nombre) as Creature
		if not _npc_puede_conversar(npc):
			return false
		if str(npc.get_meta("rutina_actual", "")) != "encuentro_trio_mara_ivo_nima":
			return false
		if str(npc.get_meta("rutina_ubicacion", "")) != "plaza":
			return false
		participantes[nombre] = npc
	var mara := participantes["mara"] as Creature
	var ivo := participantes["ivo"] as Creature
	var nima := participantes["nima"] as Creature
	if mara.global_position.distance_to(ivo.global_position) > 150.0:
		return false
	if mara.global_position.distance_to(nima.global_position) > 150.0 or ivo.global_position.distance_to(nima.global_position) > 150.0:
		return false
	var centro := (mara.global_position + ivo.global_position + nima.global_position) / 3.0
	if jugador.global_position.distance_to(centro) > DISTANCIA_JUGADOR + 45.0:
		return false
	var relacion_mara_ivo := _relationship_system.obtener_relacion_entre_npc(mara.get_personaje_game_id(), ivo.get_personaje_game_id())
	var relacion_mara_nima := _relationship_system.obtener_relacion_entre_npc(mara.get_personaje_game_id(), nima.get_personaje_game_id())
	var relacion_ivo_nima := _relationship_system.obtener_relacion_entre_npc(ivo.get_personaje_game_id(), nima.get_personaje_game_id())
	var cercania_total := 0.0
	var tension_total := 0.0
	for relacion in [relacion_mara_ivo, relacion_mara_nima, relacion_ivo_nima]:
		if int(relacion.get("interacciones", 0)) < 1:
			return false
		cercania_total += float(relacion.get("amistad", 0.0)) + float(relacion.get("confianza", 0.0)) + float(relacion.get("afecto", 0.0)) + float(relacion.get("colaboracion", 0.0))
		tension_total += float(relacion.get("tension", 0.0))
	var lineas: Array[Dictionary]
	if tension_total >= 4.0 or cercania_total < 5.0:
		lineas = [
			{"npc":"nima","texto":"He dejado las notas a un lado por un rato. No hace falta que convirtamos cada encuentro en una investigación."},
			{"npc":"ivo","texto":"Eso me tranquiliza. Hoy prefiero que no todo gire alrededor de cómo me encuentro."},
			{"npc":"mara","texto":"Podemos hablar de cualquier otra cosa. Y si alguno quiere marcharse, no tiene que dar explicaciones."},
			{"npc":"nima","texto":"De acuerdo. Quería pasar tiempo con ustedes, no hacerles preguntas."},
			{"npc":"ivo","texto":"Entonces quedémonos un rato. Sin planes demasiado largos."}
		]
	else:
		var apoyo_variant: Variant = _progreso_parejas.get("mara_ivo_apoyo", {})
		var investigacion_variant: Variant = _progreso_parejas.get("nima_ivo_investigacion", {})
		var apoyo_progreso: Dictionary = apoyo_variant if apoyo_variant is Dictionary else {}
		var investigacion_progreso: Dictionary = investigacion_variant if investigacion_variant is Dictionary else {}
		var etapa_apoyo := int(apoyo_progreso.get("etapa", 0))
		var etapa_investigacion := int(investigacion_progreso.get("etapa", 0))
		if etapa_apoyo >= 2 and etapa_investigacion >= 2:
			lineas = [
				{"npc":"nima","texto":"Ya ordené las observaciones y sé qué preguntas siguen abiertas. Hoy prefiero dejar el cuaderno en casa."},
				{"npc":"ivo","texto":"Y yo he aprendido que puedo pedir compañía sin sentir que les estoy cambiando los planes."},
				{"npc":"mara","texto":"Eso hace más fácil estar juntos. No tenemos que convertir cada paseo en una obligación."},
				{"npc":"nima","texto":"Me alegra que podamos hablar de otras cosas y seguir siendo honestos cuando algo nos preocupa."},
				{"npc":"ivo","texto":"Entonces hoy no hay notas ni recorridos largos. Sólo nosotros tres."},
				{"npc":"mara","texto":"Me parece un buen plan. Nos quedamos mientras estemos a gusto."}
			]
		else:
			lineas = [
				{"npc":"nima","texto":"He dejado las notas en casa. Hoy quería encontrarme con ustedes sin estar pendiente del cuaderno."},
				{"npc":"ivo","texto":"Eso sí que es una novedad. ¿Podemos hablar de algo que no sea mi cansancio?"},
				{"npc":"mara","texto":"Podemos intentarlo. Aunque no prometo que Nima no encuentre algo interesante que observar."},
				{"npc":"nima","texto":"Sólo si ustedes me dan motivos. Por ahora me basta con que hayamos coincidido."},
				{"npc":"ivo","texto":"Me gusta esto. Estamos los tres y nadie tiene que seguir el ritmo de los demás."},
				{"npc":"mara","texto":"Entonces aprovechemos el rato. Podemos quedarnos aquí todo el tiempo que nos apetezca."}
			]
	_iniciar_conversacion({
		"clave": "encuentro_trio_mara_ivo_nima_" + clave_dia.replace(":", "_"),
		"npc_a": "mara",
		"npc_b": "ivo",
		"npc_c": "nima",
		"lineas": lineas,
		"solo_ambiental_local": true,
		"_sin_progreso_etapa": true,
		"_cinematica_trio": true,
		"_vista_diaria_clave": "encuentro_trio_mara_ivo_nima",
		"_vista_diaria_dia": clave_dia
	})
	return true


## Las rutinas se repiten con cadencia moderada y sólo se muestran si los
## participantes coinciden de forma natural y el jugador está cerca.
func _buscar_rutina_compartida(jugador: Node2D, tiempo: Dictionary, clave_dia: String) -> bool:
	var rutinas_variant: Variant = _progreso_parejas.get("_rutinas_compartidas", {})
	if not rutinas_variant is Dictionary:
		return false
	var dias_por_anio := maxi(1, _world_atmosphere.dias_por_anio if is_instance_valid(_world_atmosphere) else 365)
	var numero_dia := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var rutinas := (rutinas_variant as Dictionary).duplicate(true)
	for clave_variant in rutinas.keys():
		var clave := str(clave_variant)
		var rutina_variant: Variant = rutinas.get(clave, {})
		if not rutina_variant is Dictionary:
			continue
		var rutina := rutina_variant as Dictionary
		if numero_dia < int(rutina.get("proximo_dia", 0)):
			continue
		var npc_a := _npc_por_id.get(str(rutina.get("npc_a_id", ""))) as Creature
		var npc_b := _npc_por_id.get(str(rutina.get("npc_b_id", ""))) as Creature
		if not _npc_puede_conversar(npc_a) or not _npc_puede_conversar(npc_b):
			continue
		if npc_a.global_position.distance_to(npc_b.global_position) > DISTANCIA_ENTRE_NPC:
			continue
		if jugador.global_position.distance_to(npc_a.global_position) > DISTANCIA_JUGADOR and jugador.global_position.distance_to(npc_b.global_position) > DISTANCIA_JUGADOR:
			continue
		var lineas_variant: Variant = rutina.get("lineas", [])
		var realizadas := int(rutina.get("veces_realizada", 0))
		if realizadas > 0:
			var repetidas_variant: Variant = rutina.get("lineas_repetidas", [])
			if repetidas_variant is Array and not (repetidas_variant as Array).is_empty():
				lineas_variant = repetidas_variant
		if not lineas_variant is Array or (lineas_variant as Array).is_empty():
			continue
		_iniciar_conversacion({
			"clave": "rutina_compartida_%s_%s" % [clave, clave_dia.replace(":", "_")],
			"npc_a": str(rutina.get("npc_a", "")),
			"npc_b": str(rutina.get("npc_b", "")),
			"lineas": (lineas_variant as Array).duplicate(true),
			"solo_ambiental_local": true,
			"rutina_compartida": rutina.duplicate(true),
			"_rutina_compartida_clave": clave,
			"_vista_diaria_clave": "rutina_compartida_" + clave,
			"_vista_diaria_dia": clave_dia
		})
		return true
	return false


## Actualiza la relación entre participantes y distribuye sólo los conocimientos
## declarados por la escena. El diálogo por sí solo no confirma los rumores.
func _registrar_dinamica_social_conversacion() -> void:
	if not is_instance_valid(_relationship_system):
		return
	var nombre_a := str(_conversacion_activa.get("npc_a", "")).strip_edges().to_lower()
	var nombre_b := str(_conversacion_activa.get("npc_b", "")).strip_edges().to_lower()
	var npc_a := _npc_por_nombre.get(nombre_a) as Creature
	var npc_b := _npc_por_nombre.get(nombre_b) as Creature
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return
	var id_a := npc_a.get_personaje_game_id().strip_edges()
	var id_b := npc_b.get_personaje_game_id().strip_edges()
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return

	var etapa := int(_conversacion_activa.get("_etapa_progreso", 0))
	var cambios: Dictionary = {}
	var efectos_variant: Variant = _conversacion_activa.get("efectos_etapa", [])
	if efectos_variant is Array and etapa >= 0 and etapa < (efectos_variant as Array).size():
		var efecto_variant: Variant = (efectos_variant as Array)[etapa]
		if efecto_variant is Dictionary:
			var efecto := efecto_variant as Dictionary
			for eje in ["amistad", "confianza", "respeto", "afecto", "tension", "colaboracion"]:
				if efecto.has(eje):
					cambios[eje] = float(efecto.get(eje, 0.0))
	_relationship_system.registrar_interaccion_entre_npc(
		id_a,
		id_b,
		cambios,
		{
			"tipo": "conversacion_npc",
			"clave": str(_conversacion_activa.get("clave", "")),
			"etapa": etapa + 1,
			"momento": Time.get_datetime_string_from_system(true)
		}
	)

	# En una escena de tres, se conserva el historial de cada vínculo sin
	# conceder aumentos automáticos de amistad o confianza.
	var nombre_c := str(_conversacion_activa.get("npc_c", "")).strip_edges().to_lower()
	if not nombre_c.is_empty():
		var npc_c := _npc_por_nombre.get(nombre_c) as Creature
		if is_instance_valid(npc_c):
			var id_c := npc_c.get_personaje_game_id().strip_edges()
			if not id_c.is_empty() and id_c != id_a and id_c != id_b:
				var recuerdo_trio := {
					"tipo": "encuentro_grupal",
					"clave": str(_conversacion_activa.get("clave", "")),
					"participantes": [nombre_a, nombre_b, nombre_c],
					"momento": Time.get_datetime_string_from_system(true)
				}
				_relationship_system.registrar_interaccion_entre_npc(id_a, id_c, {}, recuerdo_trio)
				_relationship_system.registrar_interaccion_entre_npc(id_b, id_c, {}, recuerdo_trio)

	var conocimientos_variant: Variant = _conversacion_activa.get("conocimientos", [])
	if conocimientos_variant is Array:
		for conocimiento_variant in conocimientos_variant as Array:
			if not conocimiento_variant is Dictionary:
				continue
			var conocimiento := (conocimiento_variant as Dictionary).duplicate(true)
			var destinatario := str(conocimiento.get("destinatario", "")).strip_edges().to_lower()
			conocimiento.erase("destinatario")
			if destinatario.is_empty():
				_relationship_system.registrar_conocimiento_npc(id_a, conocimiento)
				_relationship_system.registrar_conocimiento_npc(id_b, conocimiento)
			else:
				var npc_destinatario := _npc_por_nombre.get(destinatario) as Creature
				if is_instance_valid(npc_destinatario):
					_relationship_system.registrar_conocimiento_npc(
						npc_destinatario.get_personaje_game_id(),
						conocimiento
					)

	var transmisiones_variant: Variant = _conversacion_activa.get("transmisiones", [])
	if transmisiones_variant is Array:
		for transmision_variant in transmisiones_variant as Array:
			if not transmision_variant is Dictionary:
				continue
			var transmision := transmision_variant as Dictionary
			var origen_nombre := str(transmision.get("origen", "")).strip_edges().to_lower()
			var destino_nombre := str(transmision.get("destino", "")).strip_edges().to_lower()
			var npc_origen := _npc_por_nombre.get(origen_nombre) as Creature
			var npc_destino := _npc_por_nombre.get(destino_nombre) as Creature
			if not is_instance_valid(npc_origen) or not is_instance_valid(npc_destino):
				continue
			_relationship_system.transmitir_conocimiento_npc(
				npc_origen.get_personaje_game_id(),
				npc_destino.get_personaje_game_id(),
				str(transmision.get("clave", "")),
				{"conversacion": str(_conversacion_activa.get("clave", ""))}
			)

	# Una conversación cotidiana puede transmitir un único dato público
	# si el tema tratado coincide exactamente. Las transmisiones declaradas
	# por el contenido mantienen prioridad y evitan una segunda propagación.
	if transmisiones_variant is not Array or (transmisiones_variant as Array).is_empty():
		_registrar_transmision_contextual_conversacion(id_a, id_b)

	# RelationshipSystem escribe directamente en GameState. Sincronizamos
	# estas dos ramas antes de que el progreso de la escena vuelva a guardarse,
	# para no sobrescribir los conocimientos y vínculos recién registrados.
	if is_instance_valid(_game_state) and _game_state.has_method("obtener_conversaciones_npc"):
		var guardado_variant: Variant = _game_state.call("obtener_conversaciones_npc")
		if guardado_variant is Dictionary:
			var guardado := guardado_variant as Dictionary
			for clave_social in ["_relaciones_npc", "_conocimientos_npc"]:
				if guardado.has(clave_social):
					_progreso_parejas[clave_social] = guardado[clave_social].duplicate(true)


func _registrar_transmision_contextual_conversacion(id_a: String, id_b: String) -> void:
	if (
		not is_instance_valid(_relationship_system)
		or not _relationship_system.has_method("transmitir_conocimiento_contextual_npc")
	):
		return
	var tema := obtener_tema_memoria_conversacional(_conversacion_activa).strip_edges()
	if tema.is_empty():
		return
	var origen := id_a
	var destino := id_b
	# Alterna la dirección según la etapa para que una pareja no tenga siempre
	# al mismo NPC como fuente. Sólo se transmite un dato por conversación.
	if posmod(int(_conversacion_activa.get("_etapa_progreso", 0)), 2) == 1:
		origen = id_b
		destino = id_a
	var nombre_origen := str(_conversacion_activa.get("npc_a", "")).strip_edges()
	if origen == id_b:
		nombre_origen = str(_conversacion_activa.get("npc_b", "")).strip_edges()
	var contexto := {
		"origen": "conversacion_npc",
		"origen_nombre": nombre_origen.capitalize(),
		"tema": tema,
		"conversacion": str(_conversacion_activa.get("clave", "")),
		"etapa": int(_conversacion_activa.get("_etapa_progreso", 0)) + 1
	}
	_relationship_system.call(
		"transmitir_conocimiento_contextual_npc",
		origen,
		destino,
		tema,
		contexto
	)


func _registrar_reunion_castillo_completada() -> void:
	if not _conversacion_activa.get("_reunion_castillo", false):
		return
	var clave := str(_conversacion_activa.get("_reunion_castillo_clave_base", "")).strip_edges()
	var clave_dia := str(_conversacion_activa.get("_reunion_castillo_dia", "")).strip_edges()
	var parejas_variant: Variant = _conversacion_activa.get("_reunion_castillo_parejas", [])
	var parejas: Array = parejas_variant if parejas_variant is Array else []
	if clave.is_empty() or clave_dia.is_empty():
		return
	var diario_variant: Variant = _progreso_parejas.get("_reuniones_nocturnas", {})
	var diario: Dictionary = diario_variant.duplicate(true) if diario_variant is Dictionary else {}
	_progreso_parejas["_reuniones_nocturnas"] = actualizar_registro_reunion_castillo(
		diario, clave_dia, clave, parejas
	)
	_vistas_por_dia["reunion_castillo"] = clave_dia
	# El intervalo entre reuniones empieza al terminar la escena, no mientras
	# los habitantes todavía están conversando.
	_ultima_conversacion_reunion = _tiempo_sistema
	if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
		_game_state.call("guardar_conversaciones_npc", _progreso_parejas)
	if _conversacion_activa.get("cinematica", false):
		var npc_a := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
		var npc_b := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
		if is_instance_valid(npc_a) and is_instance_valid(npc_b):
			var centro := (npc_a.global_position + npc_b.global_position) * 0.5
			cinematica_reunion_nocturna_solicitada.emit(
				clave,
				npc_a.get_nombre_visual(),
				npc_b.get_nombre_visual(),
				centro
			)


func _registrar_vista_diaria_pendiente() -> void:
	var clave := str(_conversacion_activa.get("_vista_diaria_clave", "")).strip_edges()
	var clave_dia := str(_conversacion_activa.get("_vista_diaria_dia", "")).strip_edges()
	if clave.is_empty() or clave_dia.is_empty():
		return
	_vistas_por_dia = actualizar_vistas_diarias(_vistas_por_dia, clave_dia, clave)


func _registrar_acontecimiento_diario() -> void:
	if not _conversacion_activa.get("_acontecimiento_diario", false):
		return
	var clave := str(_conversacion_activa.get("_clave_acontecimiento", "")).strip_edges()
	var clave_dia := str(_conversacion_activa.get("_dia_acontecimiento", "")).strip_edges()
	if clave.is_empty() or clave_dia.is_empty():
		return
	var diario_variant: Variant = _progreso_parejas.get("_acontecimientos_diarios", {})
	var diario: Dictionary = diario_variant if diario_variant is Dictionary else {}
	_progreso_parejas["_acontecimientos_diarios"] = actualizar_historial_acontecimiento_diario(
		diario, clave_dia, clave
	)
	if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
		_game_state.call("guardar_conversaciones_npc", _progreso_parejas)


func _registrar_memoria_conversacional_npc() -> void:
	if not is_instance_valid(_relationship_system):
		return
	if _conversacion_activa.get("_sin_memoria_conversacional", false):
		return

	# Todas las conversaciones entre habitantes usan el mismo registro:
	# encuentros autónomos, conversaciones guionizadas y grupos de tres.
	var nombres: Array[String] = []
	for clave_participante in ["npc_a", "npc_b", "npc_c"]:
		var nombre := str(_conversacion_activa.get(clave_participante, "")).strip_edges().to_lower()
		if nombre.is_empty() or nombres.has(nombre):
			continue
		var participante := _npc_por_nombre.get(nombre) as Creature
		if is_instance_valid(participante) and not participante.get_personaje_game_id().strip_edges().is_empty():
			nombres.append(nombre)
	if nombres.size() < 2:
		return

	var tema := obtener_tema_memoria_conversacional(_conversacion_activa)
	if tema.is_empty():
		return

	var momento := Time.get_datetime_string_from_system(true)
	for indice_a in range(nombres.size()):
		var npc_a := _npc_por_nombre.get(nombres[indice_a]) as Creature
		if not is_instance_valid(npc_a):
			continue
		var id_a := npc_a.get_personaje_game_id().strip_edges()
		for indice_b in range(indice_a + 1, nombres.size()):
			var npc_b := _npc_por_nombre.get(nombres[indice_b]) as Creature
			if not is_instance_valid(npc_b):
				continue
			var id_b := npc_b.get_personaje_game_id().strip_edges()
			_relationship_system.registrar_tema_conversacion_npc(id_a, id_b, tema, momento)
			_relationship_system.registrar_tema_conversacion_npc(id_b, id_a, tema, momento)


func _finalizar_conversacion(completada: bool = false) -> void:
	if completada:
		_registrar_vista_diaria_pendiente()
		_registrar_memoria_conversacional_npc()
		_registrar_acontecimiento_diario()
	elif _conversacion_activa.get("_acontecimiento_diario", false):
		# Una conversación diaria interrumpida puede intentarse de nuevo.
		_vistas_por_dia.erase("acontecimiento_diario")
	if completada and not _conversacion_activa.is_empty() and not _conversacion_activa.get("_sin_dinamica_social", false):
		_registrar_dinamica_social_conversacion()
		_registrar_rutina_compartida()
	if completada and _conversacion_activa.get("_reunion_castillo", false):
		_registrar_reunion_castillo_completada()
	if completada and _conversacion_activa.get("_acontecimiento_diario", false):
		_guardar_objeto_del_acontecimiento()
		_iniciar_actividad_del_acontecimiento()
	if completada and _conversacion_activa.get("_cinematica_trio", false):
		var npc_a_trio := _npc_por_nombre.get(str(_conversacion_activa.get("npc_a", ""))) as Creature
		var npc_b_trio := _npc_por_nombre.get(str(_conversacion_activa.get("npc_b", ""))) as Creature
		if is_instance_valid(npc_a_trio) and is_instance_valid(npc_b_trio):
			var centro_trio := (npc_a_trio.global_position + npc_b_trio.global_position) * 0.5
			cinematica_narrativa_solicitada.emit(
				"encuentro_trio_mara_ivo_nima",
				npc_a_trio.get_nombre_visual(),
				npc_b_trio.get_nombre_visual(),
				centro_trio,
				1
			)
	if completada and not _conversacion_activa.get("_reunion_castillo", false) and not _conversacion_activa.get("_sin_progreso_etapa", false) and not _conversacion_activa.is_empty():
		var clave := str(_conversacion_activa.get("clave", ""))
		var etapa := int(_conversacion_activa.get("_etapa_progreso", 0))
		if not clave.is_empty():
			var progreso_variant: Variant = _progreso_parejas.get(clave, {})
			var progreso: Dictionary = progreso_variant.duplicate(true) if progreso_variant is Dictionary else {}
			var efecto_variant: Variant = _conversacion_activa.get("efectos_etapa", [])
			var efectos: Array = efecto_variant if efecto_variant is Array else []
			var efecto: Dictionary = {}
			if etapa < efectos.size() and efectos[etapa] is Dictionary:
				efecto = efectos[etapa]
			for atributo in ["confianza", "tension", "colaboracion"]:
				progreso[atributo] = clampf(float(progreso.get(atributo, 0.0)) + float(efecto.get(atributo, 0.0)), -5.0, 5.0)
			var historial: Array = progreso.get("historial", []).duplicate(true)
			var tiempo_actual := _world_atmosphere.obtener_tiempo() if is_instance_valid(_world_atmosphere) else {}
			historial.append({
				"etapa": etapa + 1,
				"dia": int(tiempo_actual.get("dia", 0)),
				"anio": int(tiempo_actual.get("anio", 0)),
				"resumen": str(efecto.get("resumen", ""))
			})
			while historial.size() > 12:
				historial.pop_front()
			progreso["historial"] = historial
			progreso["etapa"] = mini(etapa + 1, 3)
			progreso["completada"] = etapa >= 2
			progreso["ultimo_resumen"] = str(efecto.get("resumen", ""))
			_progreso_parejas[clave] = progreso
			if is_instance_valid(_game_state) and _game_state.has_method("guardar_conversaciones_npc"):
				_game_state.call("guardar_conversaciones_npc", _progreso_parejas)
	var proximo_paseo_exterior := -1
	if is_instance_valid(_world_atmosphere):
		var tiempo_fin_conversacion := _world_atmosphere.obtener_tiempo()
		proximo_paseo_exterior = posmod(
			int(tiempo_fin_conversacion.get("hora_del_dia", 0.0) * 60.0) + 3,
			1440
		)
	for clave_participante in ["npc_a", "npc_b", "npc_c"]:
		var nombre_participante := str(_conversacion_activa.get(clave_participante, "")).strip_edges().to_lower()
		var participante := _npc_por_nombre.get(nombre_participante) as Creature
		if is_instance_valid(participante):
			participante.remove_meta("_conversacion_ambiental_activa")
			if proximo_paseo_exterior >= 0:
				participante.set_meta("rutina_paseo_exterior_siguiente", proximo_paseo_exterior)
			else:
				participante.remove_meta("rutina_paseo_exterior_siguiente")
	_ocultar_burbujas()
	_conversacion_activa.clear()
	_indice_linea = 0
	_temporizador_linea = 0.0
	_jugador_observando_conversacion = false
