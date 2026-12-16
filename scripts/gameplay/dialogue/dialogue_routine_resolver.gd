extends RefCounted
class_name DialogueRoutineResolver

## Genera saludos y respuestas a partir de la rutina real de cada habitante.
## Recibe explícitamente el NPC, las relaciones y los habitantes visibles.

var _fuente: Creature = null
var relationship_system: Variant = null
var _npcs_torres: Array = []
var _contexto_rutina_conversacion: Dictionary = {}


func configurar(
	fuente: Creature,
	relaciones: Variant,
	npcs_torres: Array,
	contexto_rutina: Dictionary
) -> void:
	_fuente = fuente
	relationship_system = relaciones
	_npcs_torres = npcs_torres.duplicate()
	_contexto_rutina_conversacion = contexto_rutina.duplicate(true)


func crear_dialogo_rutina_contextual() -> Dictionary:
	if not is_instance_valid(_fuente):
		return {}

	var rutina_clave := str(_fuente.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var actividad := str(_fuente.datos.get("actividad_actual", "")).strip_edges().to_lower()
	var en_transito := bool(_fuente.get_meta("rutina_en_transito", false))
	var dentro_edificio := bool(_fuente.get_meta("rutina_en_edificio", false))
	if rutina_clave.is_empty() and ubicacion.is_empty() and actividad.is_empty() and not en_transito:
		return {}

	var nombre := _fuente.get_nombre_visual().strip_edges().to_lower()
	var destino := _nombre_ubicacion_rutina(ubicacion)
	var amable := _relacion_amable_actual()
	var texto := _obtener_saludo_contextual_supabase(
		en_transito,
		dentro_edificio,
		actividad,
		amable
	)
	if texto.is_empty():
		texto = _obtener_texto_rutina_supabase(
			nombre,
			rutina_clave,
			actividad,
			ubicacion,
			destino,
			amable
		)
	if texto.is_empty():
		texto = _obtener_texto_rutina_personaje(
			nombre,
			rutina_clave,
			actividad,
			destino,
			en_transito,
			dentro_edificio,
			amable
		)
	if texto.is_empty():
		return {}

	var clave_dialogo := "rutina_en_transito" if en_transito else "rutina_contextual"
	return {
		"clave": clave_dialogo,
		"lineas": [{"hablante": _fuente.get_nombre_visual(), "texto": texto}]
	}


## Obtiene variantes contextuales desde Supabase; Godot decide el estado.


func _obtener_saludo_contextual_supabase(
	en_transito: bool,
	dentro_edificio: bool,
	actividad: String,
	amable: bool
) -> String:
	if not is_instance_valid(_fuente):
		return ""
	# Ivo tiene condiciones de tránsito que dependen de Elian y de la compra de pan.
	# Se conserva esa selección específica en el motor hasta migrarla aparte.
	if _fuente.get_nombre_visual().strip_edges().to_lower() == "ivo":
		return ""
	if dentro_edificio and not _actividad_es_desplazamiento(actividad):
		return ""
	if not en_transito and not (dentro_edificio and _actividad_es_desplazamiento(actividad)):
		return ""
	var datos_dialogo: Dictionary = _fuente.get_dialogue_data()
	var saludos_variant: Variant = datos_dialogo.get("saludos_contextuales", {})
	if not saludos_variant is Dictionary:
		return ""
	var saludos := saludos_variant as Dictionary
	var clave := "dentro_edificio" if dentro_edificio else "transito"
	var contexto_variant: Variant = saludos.get(clave, {})
	if not contexto_variant is Dictionary:
		return ""
	var contexto := contexto_variant as Dictionary
	var tono := "amable" if amable else "formal"
	var plantilla := str(contexto.get(tono, contexto.get("formal", ""))).strip_edges()
	return _reemplazar_variables_dialogo(plantilla) if not plantilla.is_empty() else ""


## Selecciona textos de rutina almacenados en Supabase.
## Las condiciones y el estado del NPC siguen siendo calculados por Godot.


func _obtener_texto_rutina_supabase(
	nombre: String,
	rutina_clave: String,
	actividad: String,
	ubicacion: String,
	destino: String,
	amable: bool
) -> String:
	if not is_instance_valid(_fuente):
		return ""
	var datos_dialogo: Dictionary = _fuente.get_dialogue_data()
	var rutina_variant: Variant = datos_dialogo.get("rutina_contextual", {})
	if not rutina_variant is Dictionary:
		return ""
	var rutina := rutina_variant as Dictionary
	if nombre == "ivo":
		var especiales_variant: Variant = rutina.get("casos_especiales", {})
		if especiales_variant is Dictionary:
			var especiales := especiales_variant as Dictionary
			var clave_especial := ""
			if rutina_clave == "ivo_paseo_sin_panadero":
				clave_especial = "paseo_sin_panadero"
			elif actividad == "comprar_pan" and ubicacion == "panaderia":
				if bool(_fuente.get_meta("rutina_en_edificio", false)):
					var elian_presente := false
					for candidato_variant in _npcs_torres:
						if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
							continue
						var candidato := candidato_variant as Creature
						if candidato.get_nombre_visual().strip_edges().to_lower() == "elian":
							elian_presente = bool(candidato.get_meta("rutina_en_edificio", false)) and str(candidato.get_meta("rutina_edificio_id", "")) == "panaderia"
							break
					clave_especial = "comprar_pan_presente" if elian_presente else "comprar_pan_ausente"
				else:
					clave_especial = "comprar_pan_transito"
			if not clave_especial.is_empty():
				var lineas_especiales: Variant = especiales.get(clave_especial, [])
				if lineas_especiales is Array and (lineas_especiales as Array).size() >= 2:
					return str((lineas_especiales as Array)[1 if amable else 0])
	var es_dia_libre := rutina_clave.begins_with("dia_libre")
	var ubicaciones_hogar: Array[String] = [
		"casa_elian", "casa_bruna", "casa_darven", "casa_saira", "casa_narel",
		"castillo", "vivienda_oeste_01", "vivienda_oeste_02", "vivienda_oeste_03"
	]
	var esta_en_hogar := ubicaciones_hogar.has(ubicacion)
	var clave := ""
	if es_dia_libre:
		clave = "dia_libre_casa" if esta_en_hogar else "dia_libre_fuera"
	elif esta_en_hogar:
		clave = "hogar"
	else:
		var actividades_variant: Variant = rutina.get("actividades", {})
		if actividades_variant is Dictionary:
			var actividades := actividades_variant as Dictionary
			var lineas_actividad: Variant = actividades.get(actividad, [])
			if lineas_actividad is Array and (lineas_actividad as Array).size() >= 2:
				return str((lineas_actividad as Array)[1 if amable else 0])
		if rutina.has("general"):
			clave = "general"
	if clave.is_empty():
		var plantillas_variant: Variant = rutina.get("plantillas_generales", {})
		if not plantillas_variant is Dictionary:
			return ""
		var plantillas := plantillas_variant as Dictionary
		var clave_plantilla := ""
		if _actividad_es_desplazamiento(actividad):
			clave_plantilla = "desplazamiento_local" if bool(_fuente.get_meta("rutina_en_edificio", false)) else "desplazamiento"
		elif bool(_fuente.get_meta("rutina_en_edificio", false)):
			clave_plantilla = "respaldo_edificio"
		else:
			clave_plantilla = "respaldo_exterior"
		var lineas_plantilla: Variant = plantillas.get(clave_plantilla, [])
		if not lineas_plantilla is Array or (lineas_plantilla as Array).size() < 2:
			return ""
		var texto_plantilla := str((lineas_plantilla as Array)[1 if amable else 0])
		var verbo := actividad.replace("_", " ").strip_edges()
		if verbo.is_empty():
			verbo = "atender mis asuntos"
		texto_plantilla = texto_plantilla.replace("{actividad}", verbo).replace("{destino}", destino)
		return texto_plantilla
	var lineas_variant: Variant = rutina.get(clave, [])
	if not lineas_variant is Array or (lineas_variant as Array).size() < 2:
		return ""
	return str((lineas_variant as Array)[1 if amable else 0]).strip_edges()


func _relacion_amable_actual() -> bool:
	if not is_instance_valid(_fuente) or relationship_system == null:
		return false
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return false
	var relacion_actual: Dictionary = relationship_system.obtener_relacion(personaje_id)
	# La confianza y el respeto no equivalen por sí solos a cercanía afectiva.
	# Un NPC puede confiar en el jugador o respetarlo y mantener un trato formal.
	return (
		float(relacion_actual.get("amistad", 0.0)) >= 20.0
		or float(relacion_actual.get("afecto", 0.0)) >= 15.0
	)


func _nombre_ubicacion_rutina(ubicacion: String) -> String:
	var destinos := {
		"plaza": "la plaza",
		"panaderia": "la panadería",
		"posada": "la posada",
		"forja": "la forja",
		"herbolario": "el herbolario",
		"vivero": "el vivero",
		"cuartel": "el cuartel de la guardia",
		"registro": "el registro",
		"casa_comercio": "la casa de comercio",
		"archivo_real": "el archivo real",
		"sala_consejo": "la sala del consejo",
		"casa_estudio": "la casa de estudio",
		"casa_elian": "su casa",
		"casa_bruna": "su casa",
		"casa_darven": "su casa",
		"casa_saira": "su casa",
		"casa_narel": "su casa",
		"castillo": "el castillo",
		"vivienda_oeste_01": "su casa",
		"vivienda_oeste_02": "su casa",
		"vivienda_oeste_03": "su casa",
		"vivienda_oeste_04": "una casa del barrio oeste",
		"vivienda_oeste_05": "una casa del barrio oeste",
		"vivienda_oeste_06": "una casa del barrio oeste",
		"vivienda_oeste_07": "una casa del barrio oeste",
		"vivienda_oeste_08": "una casa del barrio oeste",
		"vivienda_oeste_10": "una casa del barrio oeste",
		"vivienda_oeste_11": "una casa del barrio oeste",
		"casa_granjeros": "la casa de los granjeros",
		"biblioteca": "la biblioteca",
		"centro_expediciones": "el centro de expediciones",
		"taberna": "la taberna",
		"escuela": "la escuela",
		"clinica": "la clínica",
		"casa_comun": "una vivienda",
		"reparaciones": "el taller de reparaciones",
		"carpinteria": "la carpintería",
		"granero": "el granero",
		"molino": "el molino",
		"corrales": "los corrales"
	}
	return str(destinos.get(ubicacion.strip_edges().to_lower(), "un lugar de Torres"))


func _obtener_texto_rutina_personaje(
	nombre: String,
	rutina_clave: String,
	actividad: String,
	destino: String,
	en_transito: bool,
	dentro_edificio: bool,
	amable: bool
) -> String:
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	# El movimiento dentro de un edificio es desplazamiento local, no un viaje
	# hacia la ubicación siguiente de la rutina. Nunca anunciar un destino exterior.
	if dentro_edificio and _actividad_es_desplazamiento(actividad):
		match nombre:
			"elian":
				return "Estoy dando una vuelta por aquí. ¿Qué necesitabas?" if amable else "Daba una vuelta por aquí. ¿Qué pasa?"
			"bruna":
				return "Solo estoy dando una vuelta por aquí. ¿Qué se te ofrece?" if amable else "Daba una vuelta por aquí. ¿Necesitas algo?"
			"darven":
				return "Estoy revisando que todo esté en orden por aquí. ¿Ocurrió algo?"
			_:
				return "Estoy dando una vuelta por aquí. ¿Qué necesitabas?"

	# Los diálogos de tránsito aprobados conservan la voz individual de cada NPC.
	if en_transito and not dentro_edificio:
		match nombre:
			"elian":
				return ("¡Qué bueno verte! Voy hacia %s a dejar algo listo. ¿Qué necesitabas?" if amable else "Voy hacia %s. ¿Necesitas algo antes de que siga?") % destino
			"bruna":
				return ("¡Eh, me alegra encontrarte! Voy a %s a terminar un encargo. ¿Qué necesitas?" if amable else "Tengo que llegar a %s para terminar un encargo. Dime, ¿qué pasa?") % destino
			"darven":
				return ("Me alegra verte. Sigo mi ronda hacia %s. ¿Ocurrió algo?" if amable else "Sigo mi ronda hacia %s. Dime, ¿hay algún problema?") % destino
			"saira":
				return ("¡Qué casualidad verte! Voy hacia %s a revisar unas cuentas. ¿Qué se te ofrece?" if amable else "Tengo que atender un asunto en %s. ¿Necesitas algo antes de que siga?") % destino
			"narel":
				return ("¡Ah, hola! Voy hacia %s a consultar unas notas. ¿Qué querías contarme?" if amable else "Voy hacia %s a ordenar unas notas. Dime, ¿qué necesitas?") % destino
			"abel":
				return ("Me alegra que hayas venido. Voy hacia %s. ¿Hay algo que quieras comentarme?" if amable else "Tengo que continuar hacia %s, pero dime qué necesitas.") % destino
			"liam":
				return ("¡Hola! Voy camino a %s. ¿Qué pasa?" if amable else "Voy hacia %s. ¿Necesitas algo antes de que continúe?") % destino
			"ivo":
				if rutina_clave == "ivo_paseo_sin_panadero":
					return "Mejor doy una vuelta por la plaza; Elian no está atendiendo ahora." if amable else "No voy a la panadería si Elian no está. Seguiré por la plaza."
				if actividad == "comprar_pan" and ubicacion == "panaderia":
					return "Voy hacia la panadería. Si Elian sigue atendiendo cuando llegue, compraré algo de pan." if amable else "Voy a la panadería, pero primero comprobaré si Elian está atendiendo."
			_:
				return ("Me alegra verte, pero tengo que llegar a %s. Allí podremos conversar." if amable else "Ahora debo continuar hacia %s. Puedes encontrarme allí cuando termine.") % destino

	var es_dia_libre := rutina_clave.begins_with("dia_libre")
	var ubicaciones_hogar: Array[String] = ["casa_elian", "casa_bruna", "casa_darven", "casa_saira", "casa_narel", "castillo", "vivienda_oeste_01", "vivienda_oeste_02", "vivienda_oeste_03"]
	var esta_en_hogar := ubicaciones_hogar.has(ubicacion)

	# Los días libres tienen pequeñas actividades propias, incluso cuando el NPC se queda en casa.
	if es_dia_libre:
		if esta_en_hogar:
			match nombre:
				"elian":
					return "Hoy dejé el horno apagado. Estoy en casa disfrutando de una mañana sin pedidos." if not amable else "Hoy no hay hornadas pendientes. Quédate un rato; me alegra compartir contigo un día tranquilo."
				"bruna":
					return "Hoy no hay encargos ni herramientas que revisar. Me quedaré en casa un rato." if not amable else "Me tomé el día libre y estoy descansando en casa. Podemos conversar sin prisas."
				"darven":
					return "Hoy no estoy de guardia. Me quedaré cerca de casa y descansaré antes del siguiente turno." if not amable else "Incluso un guardia necesita un día tranquilo. Me alegra que hayas venido a conversar."
				"saira":
					return "Hoy mantengo el comercio cerrado. Estoy aprovechando para revisar mis asuntos personales." if not amable else "Hoy no hay cuentas del comercio que atender. Quédate un momento, podemos hablar con calma."
				"narel":
					return "Intento no convertir mi día libre en otra jornada de estudio. Por ahora me quedaré en casa." if not amable else "He dejado los documentos a un lado por hoy. Me vendrá bien conversar de algo distinto."
				"abel":
					return "Hoy tengo menos obligaciones y permaneceré en el castillo." if not amable else "He reservado parte del día para descansar aquí. Será agradable conversar sin reuniones pendientes."
				"liam":
					return "Hoy no tengo que salir del castillo. Aprovecharé para descansar." if not amable else "Estoy disfrutando de un día tranquilo en el castillo. Me alegra que hayas pasado."
				"mara":
					return "Hoy prefiero quedarme en casa. No todo el tiempo libre tiene que compartirse." if not amable else "Me tomé el día con calma y me quedaré aquí un rato. Gracias por pasar."
				"ivo":
					return "Hoy voy a descansar en casa. Si salgo, será sólo un rato y a mi ritmo." if not amable else "Hoy necesito una mañana tranquila en casa. Más tarde quizá salga un poco."
				"nima":
					return "Hoy me quedaré en casa un rato. Puedo revisar mis apuntes después; ahora quiero descansar." if not amable else "He dejado las notas a un lado por ahora. Me vendrá bien una mañana tranquila."
				_:
					return "Hoy estoy descansando en casa. No tengo prisa por volver a mis obligaciones."
		match nombre:
			"elian":
				return "Hoy no hay hornadas pendientes. Salí a tomar aire y ver qué se cuenta por la plaza." if not amable else "Hoy dejé descansar el horno. Me alegra encontrarte fuera de la rutina; ¿cómo te ha ido?"
			"bruna":
				return "Hoy no tengo encargos. Estoy aprovechando para despejarme y mirar el pueblo con calma." if not amable else "Me tomé el día para mí. Es bueno salir de la forja de vez en cuando; podemos caminar y conversar."
			"darven":
				return "Hoy no estoy de guardia. Aun así, me gusta mantenerme cerca de los accesos." if not amable else "Estoy libre por hoy. Cuesta dejar la costumbre de observarlo todo, pero puedo dedicarte un momento."
			"saira":
				return "Hoy no abrí el comercio. Estoy visitando algunos puestos y viendo qué novedades llegaron." if not amable else "Me concedí un día sin mostrador ni cuentas. Ven, cuéntame qué has descubierto últimamente."
			"narel":
				return "Intento que un día libre no termine convertido en otra jornada de investigación." if not amable else "Hoy quería despejar la cabeza, aunque ya encontré algo interesante que observar. ¿Me acompañas?"
			"abel":
				return "Hoy mis obligaciones son menores, pero sigo pendiente del castillo." if not amable else "Tengo algo más de tiempo libre hoy. Será agradable conversar sin atender una reunión."
			"liam":
				return "Aproveché el día libre para salir un rato del castillo." if not amable else "Hoy no tengo tantas obligaciones. ¿Te apetece dar una vuelta por la plaza?"
			_:
				return "Hoy llevo un ritmo más tranquilo. No tengo prisa por volver a mis obligaciones." if not amable else "Hoy estoy libre y puedo conversar un rato contigo."

	# En días laborables, la casa también tiene conversaciones propias.
	if esta_en_hogar:
		match nombre:
			"elian":
				return "Ya terminé con el horno por hoy. En casa puedo dejar de mirar el reloj y pensar en la próxima tanda." if not amable else "Pasa si quieres. Ya no tengo que vigilar el horno; me viene bien descansar y conversar un rato."
			"bruna":
				return "Por fin puedo dejar las herramientas. Mañana revisaré el trabajo con la cabeza más despejada." if not amable else "Estoy guardando mis cosas. Siéntate un momento; aquí no hace falta hablar por encima del ruido de la forja."
			"darven":
				return "La guardia también necesita descanso. Ya entregué el turno y no estoy de servicio ahora." if not amable else "El turno terminó. Me alegra tener un rato tranquilo; podemos hablar sin que esté pendiente de cada movimiento."
			"saira":
				return "Estoy haciendo cuentas y ordenando algunas notas. No todo el comercio ocurre detrás de un mostrador." if not amable else "Justo estaba cerrando mis cuentas. Quédate un momento; siempre es agradable conversar sin tener clientes esperando."
			"narel":
				return "Estoy intentando ordenar mis apuntes antes de olvidar por qué los escribí." if not amable else "He apartado los documentos por un rato. Si quieres, podemos conversar; quizá una pregunta tuya me ayude a ver algo de otra manera."
			"abel":
				return "Mis responsabilidades en el castillo no terminan cuando cae la noche. Ahora debo atender asuntos internos." if not amable else "He reservado este momento para los asuntos del castillo. Aun así, podemos conversar un poco."
			"liam":
				return "Estoy descansando en el castillo. Si necesitas algo, procura no interrumpir los asuntos de los demás." if not amable else "Aquí estoy tomando un respiro. Me alegra que hayas venido; podemos hablar un rato."
			"mara":
				return "Estoy en casa por ahora. Prefiero tener un rato tranquilo antes de volver a salir." if not amable else "Pasa si quieres. Aquí puedo descansar sin tener que estar pendiente de la plaza."
			"ivo":
				return "Estoy descansando en casa. No tengo prisa por salir ni por seguir el ritmo de nadie." if not amable else "Me quedé en casa para recuperar fuerzas. Podemos conversar un rato si quieres."
			"nima":
				return "Estoy ordenando algunas notas en casa, pero no pienso pasarme el día estudiando." if not amable else "He dejado un espacio para descansar entre mis apuntes. Me alegra que hayas venido."
			_:
				return "Estoy en casa por ahora. Cuando termine lo que tengo entre manos, podremos conversar." if not amable else "Estoy descansando un momento en casa. Quédate si quieres, podemos conversar."

	# La compra de pan sólo se anuncia si Elian está realmente en la panadería.
	if nombre == "ivo" and ubicacion == "panaderia" and actividad == "comprar_pan":
		var elian_presente := false
		for candidato_variant in _npcs_torres:
			if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
				continue
			var candidato := candidato_variant as Creature
			if candidato.get_nombre_visual().strip_edges().to_lower() == "elian":
				elian_presente = bool(candidato.get_meta("rutina_en_edificio", false)) and str(candidato.get_meta("rutina_edificio_id", "")) == "panaderia"
				break
		if dentro_edificio and elian_presente:
			return "Vine por pan y Elian está atendiendo. Siempre sabe qué tanda acaba de salir; voy a esperar un momento." if amable else "Estoy aquí para comprar pan. Elian está atendiendo, así que esperaré mi turno."
		if dentro_edificio:
			return "Vine a comprobar si Elian estaba atendiendo, pero aún no ha llegado. Esperaré un poco o volveré luego." if amable else "Elian no está atendiendo todavía. Esperaré un momento o regresaré más tarde."
		return "Voy hacia la panadería; si Elian está atendiendo cuando llegue, compraré algo." if amable else "Me dirijo a la panadería, pero primero comprobaré si Elian está atendiendo."

	# Diálogos de trabajo: cada actividad tiene una respuesta propia, no sólo un cambio de destino.
	match nombre:
		"elian":
			match actividad:
				"hornear":
					return "Estoy preparando la masa para la primera tanda. Si el horno mantiene bien el calor, tendremos pan listo a tiempo." if not amable else "Llegaste justo cuando empieza lo interesante. Mira cómo cambia la masa antes de entrar al horno."
				"atender":
					return "Estoy atendiendo los pedidos. Si buscas pan, dime qué necesitas y revisaré lo que queda." if not amable else "¡Qué bueno verte! Estoy atendiendo, pero puedo reservarte algo de la tanda que acaba de salir."
				"limpiar":
					return "Estoy limpiando la panadería antes de cerrar. No quiero dejar restos para la mañana." if not amable else "Ya casi termino de ordenar. Cuando acabe, te cuento cómo salió la última hornada."
		"bruna":
			match actividad:
				"forjar":
					return "Estoy trabajando el metal. ¿Necesitabas algo?" if not amable else "Observa el color del metal. No golpeo hasta que está en el punto correcto; es cuestión de paciencia."
				"revisar_herramientas":
					return "Estoy comprobando las herramientas. Una pieza desgastada puede arruinar un trabajo entero." if not amable else "Estoy revisando mis herramientas. Si quieres, puedo enseñarte qué señales busco antes de volver a usarlas."
		"darven":
			match actividad:
				"vigilar_acceso":
					return "Estoy controlando el acceso al registro. Si vienes por un trámite, espera a que termine la inspección." if not amable else "Estoy revisando quién entra y sale. Ya conozco tu rostro, pero debo mantener el procedimiento."
				"vigilar":
					return "Estoy vigilando este puesto. ¿Vienes por algo relacionado con la guardia?" if not amable else "Todo está tranquilo por ahora. Aun así, no debo descuidar el puesto; podemos hablar mientras mantengo la vigilancia."
				"patrullar":
					return "Estoy recorriendo el camino. Si detecto algo fuera de lugar, debo informar al cuartel." if not amable else "La ronda está tranquila. Puedes acompañarme un tramo, pero mantente atento a los alrededores."
				"recorrer_alrededores":
					return "Aunque hoy esté libre, prefiero conocer bien los alrededores." if not amable else "Estoy dando una vuelta por costumbre. Si quieres, caminamos juntos un trecho."
		"saira":
			match actividad:
				"comerciar":
					return "Estoy atendiendo el comercio. Si buscas algo, dime qué es y revisaré las existencias." if not amable else "¡Llegaste! Estoy atendiendo, pero puedo mostrarte primero algunas mercancías que acaban de llegar."
				"ordenar_mercancia":
					return "Estoy ordenando el inventario. Si no registro bien cada pieza, luego no sabré qué puedo ofrecer." if not amable else "Estoy poniendo en orden las mercancías. Siempre aparece algo interesante entre los cargamentos."
				"visitar_comerciantes":
					return "Estoy visitando a otros comerciantes para conocer sus precios y novedades." if not amable else "Acompáñame si quieres. Siempre se aprende algo escuchando cómo negocian los demás."
		"narel":
			match actividad:
				"investigar_oris":
					return "Estoy comparando observaciones sobre Oris. ¿Qué querías comentarme?" if not amable else "Encontré una diferencia interesante en estas observaciones de Oris. Quiero enseñártela cuando termine de comprobarla."
				"consultar_archivos":
					return "Estoy consultando registros antiguos. Prefiero verificar las fuentes antes de aceptar una conclusión." if not amable else "He encontrado una referencia que podría aclarar una de mis observaciones. ¿Quieres ayudarme a revisarla?"
				"registrar_observaciones":
					return "Estoy pasando mis observaciones al registro. Si no las anoto ahora, los detalles se perderán." if not amable else "Estoy dejando constancia de lo que observé hoy. Después podemos revisar juntos qué significan los resultados."
				"leer":
					return "Estoy leyendo un documento que puede servirme para la investigación." if not amable else "Este texto tiene una referencia curiosa. Cuando termine este apartado, me gustaría comentártela."
				"visitar_estudio":
					return "Estoy pasando por la casa de estudio para consultar unas notas." if not amable else "Voy a revisar unas notas en la casa de estudio. Si te interesa, puedes acompañarme."
		"abel":
			match actividad:
				"recorrer_torres":
					return "Estoy recorriendo Torres para conocer de primera mano cómo marcha el reino." if not amable else "Me gusta escuchar a quienes viven aquí. Si tienes algo que contarme, este recorrido es un buen momento."
				"dormir":
					return "El castillo está en calma. Debo recuperar fuerzas para las responsabilidades de mañana." if not amable else "Por hoy he terminado. Podemos conversar un momento antes de que descanse."
		"liam":
			match actividad:
				"recorrer_torres":
					return "Estoy dando una vuelta por Torres. No quiero pasar todo el día dentro del castillo." if not amable else "Salí a recorrer el pueblo. Si quieres, podemos ver qué está pasando en la plaza."
				"dormir":
					return "Ya es hora de descansar. Mañana habrá más que hacer." if not amable else "Voy a descansar. Me alegra haberte visto antes de terminar el día."

	# Mara, Ivo y Nima también tienen una respuesta propia cuando su
	# actividad concreta no necesita una línea especial.
	match nombre:
		"mara":
			return "Estaba tomando un rato para mí. ¿Qué pasó?" if not amable else "Me estaba dando un respiro. Qué bueno que pasaste, ¿cómo va tu día?"
		"ivo":
			return "Voy a mi ritmo, como siempre. ¿Qué necesitas?" if not amable else "Estoy aprovechando el día sin apurarme. ¿Tú cómo vas?"
		"nima":
			return "Estoy ordenando unas ideas antes de seguir. ¿Qué querías preguntarme?" if not amable else "Estaba pensando en algo que vi hoy. Si tienes un momento, te cuento."

	# Caminar o desplazarse no es estar ocupado: el NPC puede responder sin
	# describir una acción cotidiana como si fuera una obligación laboral.
	if _actividad_es_desplazamiento(actividad):
		if destino == "su próximo destino":
			return "Voy dando una vuelta por aquí. ¿Qué necesitabas?" if not amable else "Estoy dando una vuelta por aquí. ¿Qué pasa?"
		return ("Voy camino a %s. ¿Necesitabas algo?" if amable else "Voy hacia %s. Si no es urgente, hablamos cuando llegue.") % destino

	# Respaldo contextual para actividades nuevas que lleguen desde datos sin
	# necesidad de cambiar el motor de diálogo cada vez.
	var verbo := actividad.replace("_", " ").strip_edges()
	if verbo.is_empty():
		verbo = "atender mis asuntos"
	if dentro_edificio:
		return ("Estoy con %s aquí. ¿Qué necesitabas?" if not amable else "Estoy con %s, pero me alegra que hayas venido. Cuéntame, ¿qué pasa?") % verbo
	return ("Estoy en %s con %s. ¿Necesitabas algo?" if not amable else "Voy por %s mientras me ocupo de %s. ¿Qué pasa?") % [destino, verbo]


func _reemplazar_variables_dialogo(plantilla: String) -> String:
	var resultado := plantilla
	var contexto := _contexto_rutina_conversacion
	var variables := {
		"actividad": str(contexto.get("actividad", "")).replace("_", " "),
		"destino": str(contexto.get("destino", "el pueblo")),
		"ubicacion": str(contexto.get("ubicacion", ""))
	}
	for clave in variables:
		resultado = resultado.replace("{" + clave + "}", str(variables[clave]))
	return resultado


func _obtener_contexto_actividad_dialogo() -> Dictionary:
	if not is_instance_valid(_fuente):
		return {}
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var actividad := str(_fuente.get_meta("actividad_actual", _fuente.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	if bool(_fuente.get_meta("rutina_puesto_interior_en_uso", false)):
		actividad = str(_fuente.get_meta("rutina_paseo_interior_actividad", actividad)).strip_edges().to_lower()
	return {
		"rutina_clave": str(_fuente.get_meta("rutina_actual", "")).strip_edges().to_lower(),
		"ubicacion": ubicacion,
		"destino": _nombre_ubicacion_rutina(ubicacion),
		"actividad": actividad,
		"puesto": _obtener_nombre_puesto_interior_actual(),
		"en_transito": bool(_fuente.get_meta("rutina_en_transito", false)),
		"dentro_edificio": bool(_fuente.get_meta("rutina_en_edificio", false)),
		"amable": _relacion_amable_actual()
	}


func _obtener_nombre_puesto_interior_actual() -> String:
	if not is_instance_valid(_fuente):
		return ""
	if not _fuente.has_meta("rutina_puesto_interior_mueble_posicion"):
		return ""
	var posicion_variant: Variant = _fuente.get_meta("rutina_puesto_interior_mueble_posicion")
	if not posicion_variant is Vector2:
		return ""
	var contenedor := _fuente.get_parent()
	if not is_instance_valid(contenedor):
		return ""
	for hijo in contenedor.get_children():
		if hijo is Sprite2D:
			var mueble := hijo as Sprite2D
			if mueble.position.distance_to(posicion_variant as Vector2) <= 1.0:
				return str(mueble.name).strip_edges().to_lower()
	return ""


func _obtener_descripcion_actividad_dialogo(
	actividad: String,
	ubicacion: String = "",
	puesto: String = ""
) -> String:
	var clave := actividad.strip_edges().to_lower()
	var lugar := ubicacion.strip_edges().to_lower()
	var mueble := puesto.strip_edges().to_lower()
	var es_hogar := lugar.begins_with("casa_") or lugar.begins_with("vivienda_") or lugar == "castillo"
	if clave.contains("forj"):
		return "trabajando en el yunque" if mueble.contains("yunque") else "trabajando en la forja"
	if (clave.contains("herramient") or clave.contains("trabaj")) and (mueble.contains("yunque") or lugar == "forja"):
		return "trabajando en el yunque" if mueble.contains("yunque") else "trabajando en la forja"
	if clave.contains("hornear") or clave.contains("hornada"):
		return "preparando una hornada"
	if clave.contains("revisar_herramient") or clave.contains("herramient"):
		return "revisando mis herramientas en casa" if es_hogar else "revisando las herramientas"
	if clave.contains("revisar_su_equipo") or clave.contains("equipo"):
		return "revisando mi equipo y dejándolo preparado"
	if clave.contains("organizar_sus_registros"):
		return "organizando mis registros y cuentas"
	if clave.contains("organizar_asuntos_internos"):
		return "revisando los asuntos de la casa" if es_hogar else "organizando los asuntos del castillo"
	if clave.contains("ordenar") or clave.contains("limpiar"):
		if es_hogar:
			return "ordenando un poco la casa"
		if lugar in ["panaderia", "posada", "casa_comercio"]:
			return "ordenando la mercancía"
		return "poniendo todo en orden"
	if clave.contains("cocinar") or clave.contains("preparar_comida"):
		return "preparando algo para comer"
	if clave == "comer" or clave.contains("comiendo"):
		return "comiendo algo"
	if clave.contains("descans") or clave.contains("reposar"):
		return "tomándome un descanso en casa" if es_hogar else "tomándome un descanso"
	if clave.contains("dorm"):
		return "descansando en casa" if es_hogar else "descansando"
	if clave.contains("leer"):
		return "leyendo un rato"
	if clave.contains("estudi") or clave.contains("apuntes"):
		return "revisando mis apuntes"
	if clave.contains("investigar_oris"):
		return "investigando fenómenos Oris"
	if clave.contains("consultar_archivos"):
		return "consultando los archivos"
	if clave.contains("registrar_observaciones"):
		return "registrando mis observaciones"
	if clave.contains("vigilar_acceso"):
		return "controlando el acceso"
	if clave.contains("vigilar"):
		return "de guardia"
	if clave.contains("patrullar") or clave.contains("recorrer_alrededores"):
		return "haciendo una ronda"
	if clave.contains("comerciar") or clave.contains("atender_comercio"):
		return "atendiendo el comercio"
	if clave.contains("visitar_comerciantes"):
		return "visitando a otros comerciantes"
	if clave.contains("atender") and lugar == "panaderia":
		return "atendiendo la panadería"
	if clave.contains("pasear") or clave.contains("caminar") or clave.contains("volver") or clave.contains("regresar"):
		return ""
	if _actividad_impide_una_conversacion_larga(clave):
		return "ocupándome de una tarea"
	return ""


func _actividad_es_desplazamiento(actividad: String) -> bool:
	var clave := actividad.strip_edges().to_lower()
	for termino in ["camin", "pase", "recorr", "desplaz", "dirig", "ir_a", "volv", "regres", "viaj", "andar"]:
		if clave.contains(termino):
			return true
	return false


func _actividad_impide_una_conversacion_larga(actividad: String) -> bool:
	var clave := actividad.strip_edges().to_lower()
	for termino in ["trabaj", "estudi", "investig", "repar", "vigilar", "atend", "forj", "horne", "comerci", "ordenar", "consult", "leer", "registrar", "inspeccion"]:
		if clave.contains(termino):
			return true
	return false


