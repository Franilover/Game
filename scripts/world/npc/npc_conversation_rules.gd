extends RefCounted
class_name NPCConversationRules

## Reglas puras de conversación, memoria social, reacciones y progresión diaria.
## No conserva estado de NPC ni realiza operaciones de escena.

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

## Frases breves derivadas de recuerdos sociales/misiones ya registrados.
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

