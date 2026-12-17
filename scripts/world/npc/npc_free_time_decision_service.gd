extends RefCounted
class_name NPCFreeTimeDecisionService

## Decide actividades autónomas durante intervalos libres sin mezclar la
## elección mental con el orquestador de movimiento y horarios.

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")

var _relationship_system: RelationshipSystemService
var _posiciones: Dictionary = {}
var _resolver_contexto_ocio: Callable
var _filtrar_opciones_alcanzables: Callable
var _filtrar_opciones_por_tiempo: Callable
var _minutos_entre_instantes: Callable
var _obtener_rasgos: Callable
var _es_ubicacion_hogar: Callable
var _obtener_duracion_actividad: Callable
var _obtener_desplazamiento: Callable
var _obtener_npc_mind: Callable



func configurar(
	relationship_system: RelationshipSystemService,
	posiciones: Dictionary,
	callbacks: Dictionary
) -> void:
	_relationship_system = relationship_system
	_posiciones = posiciones
	_resolver_contexto_ocio = callbacks.get("resolver_contexto_ocio", Callable())
	_filtrar_opciones_alcanzables = callbacks.get("filtrar_opciones_alcanzables", Callable())
	_filtrar_opciones_por_tiempo = callbacks.get("filtrar_opciones_por_tiempo", Callable())
	_minutos_entre_instantes = callbacks.get("minutos_entre_instantes", Callable())
	_obtener_rasgos = callbacks.get("obtener_rasgos", Callable())
	_es_ubicacion_hogar = callbacks.get("es_ubicacion_hogar", Callable())
	_obtener_duracion_actividad = callbacks.get("obtener_duracion_actividad", Callable())
	_obtener_desplazamiento = callbacks.get("obtener_desplazamiento", Callable())
	_obtener_npc_mind = callbacks.get("obtener_npc_mind", Callable())


func aplicar(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var contexto_ocio: Dictionary = _resolver_contexto_ocio.call(
		npc, rutina_base, dia_semana, minutos
	)
	if contexto_ocio.is_empty():
		return rutina_base
	var es_intervalo_libre := bool(contexto_ocio.get("es_intervalo_libre", false))
	var minutos_hasta_compromiso := int(contexto_ocio.get("minutos_hasta_compromiso", 0))
	var nombre := str(contexto_ocio.get("nombre", ""))
	var actividades_por_personaje: Dictionary = contexto_ocio.get("actividades_por_personaje", {})
	var tramo := int(contexto_ocio.get("tramo", 0))
	var clave_dia := str(contexto_ocio.get("clave_dia", ""))
	var dia_habito_absoluto := int(contexto_ocio.get("dia_habito_absoluto", 0))
	var clave_decision := str(contexto_ocio.get("clave_decision", ""))
	# La metadata del nodo NPC se reconstruye al cargar una partida. Recuperar
	# la decisión persistida evita una segunda elección y conserva su progreso.
	if str(npc.get_meta("npc_mind_decision_key", "")) != clave_decision:
		var mind_decision_persistida: Node = _obtener_npc_mind.call()
		if is_instance_valid(mind_decision_persistida) and mind_decision_persistida.has_method("obtener_decision_rutina"):
			var id_decision_persistida := npc.get_personaje_game_id().strip_edges()
			if id_decision_persistida.is_empty():
				id_decision_persistida = nombre
			var estado_decision: Dictionary = mind_decision_persistida.call(
				"obtener_decision_rutina", id_decision_persistida, clave_decision
			)
			if not estado_decision.is_empty():
				npc.set_meta("npc_mind_decision_key", clave_decision)
				for clave_meta in [
					"npc_mind_rutina_decidida", "npc_mind_decision_minuto_inicio",
					"npc_mind_actividad_duracion_minutos", "npc_mind_necesidades_actividad",
					"npc_mind_actividad", "npc_mind_contexto_habito", "npc_mind_ubicacion",
					"npc_mind_necesidades_inicio_actividad", "npc_mind_necesidad_clave",
					"npc_mind_necesidad_inicio"
				]:
					if estado_decision.has(clave_meta):
						npc.set_meta(clave_meta, estado_decision[clave_meta])
				npc.set_meta("npc_mind_reconsideracion_pendiente", false)
	var decision_guardada: Variant = npc.get_meta("npc_mind_rutina_decidida", {})
	if NPC_SCHEDULE_RULES.debe_reutilizar_decision_ocio(
		str(npc.get_meta("npc_mind_decision_key", "")) == clave_decision,
		decision_guardada is Dictionary and not (decision_guardada as Dictionary).is_empty(),
		bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false))
	):
		var mind_guardada: Node = _obtener_npc_mind.call()
		var movimiento_decision := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		var ruta_decision_activa := (
			is_instance_valid(movimiento_decision)
			and movimiento_decision.rutina_en_ejecucion()
		)
		var interaccion_social_activa := (
			npc.has_meta("npc_objetivo_social")
			or bool(npc.get_meta("actividad_social_activa", false))
			or bool(npc.get_meta("acercamiento_social_activo", false))
		)
		var puede_reconsiderar := not NPC_SCHEDULE_RULES.bloquea_reconsideracion_ocio(
			bool(npc.get_meta("rutina_en_transito", false)),
			ruta_decision_activa,
			bool(npc.get_meta("rutina_en_edificio", false)),
			bool(npc.get_meta("rutina_puesto_interior_en_uso", false)),
			bool(npc.get_meta("dialogo_rutina_pausada", false))
			or bool(npc.get_meta("conversacion_npc_bloqueada", false)),
			interaccion_social_activa
		)
		var minuto_inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minutos))
		var tiempo_actividad: int = int(_minutos_entre_instantes.call(minuto_inicio_decision, minutos))
		var duracion_actividad_guardada := int(npc.get_meta("npc_mind_actividad_duracion_minutos", 0))
		var actividad_ocio_terminada := NPC_SCHEDULE_RULES.actividad_ocio_terminada(
			tiempo_actividad, duracion_actividad_guardada
		)
		var minuto_reintento_ocio := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		var reintento_ocio_en_espera := (
			minuto_reintento_ocio >= 0
			and int(_minutos_entre_instantes.call(minuto_reintento_ocio, minutos)) < 15
		)
		if (
			puede_reconsiderar
			and tiempo_actividad >= 30
			and not reintento_ocio_en_espera
			and is_instance_valid(mind_guardada)
			and mind_guardada.has_method("obtener_necesidades")
		):
			var id_personaje_guardado := npc.get_personaje_game_id().strip_edges()
			if id_personaje_guardado.is_empty():
				id_personaje_guardado = nombre
			var necesidades_actuales: Dictionary = mind_guardada.call("obtener_necesidades", id_personaje_guardado)
			var necesidades_elegidas: Dictionary = npc.get_meta("npc_mind_necesidades_actividad", {})
			if (
				actividad_ocio_terminada
				or NPC_SCHEDULE_RULES.necesita_reconsiderar_ocio(necesidades_actuales, necesidades_elegidas)
			):
				# La tarea terminó su bloque o dejó de cubrir una necesidad urgente.
				# La siguiente elección ocurre sólo cuando el NPC está libre.
				npc.set_meta("npc_mind_reconsideracion_pendiente", true)
			else:
				return (decision_guardada as Dictionary).duplicate(true)
		else:
			return (decision_guardada as Dictionary).duplicate(true)

	var mind: Node = _obtener_npc_mind.call()
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = nombre

	var opciones: Array = _filtrar_opciones_alcanzables.call(
		npc,
		(actividades_por_personaje.get("opciones", []) as Array)
	)
	var ubicacion_fallida := str(npc.get_meta("npc_mind_ocio_destino_fallido", ""))
	var clave_fallida := str(npc.get_meta("npc_mind_ocio_destino_fallido_key", ""))
	if not ubicacion_fallida.is_empty():
		opciones = opciones.filter(func(opcion: Dictionary) -> bool:
			return NPC_SCHEDULE_RULES.destino_ocio_es_alternativa(
				str(opcion.get("ubicacion_clave", "")),
				ubicacion_fallida,
				clave_decision,
				clave_fallida
			)
		)
	if es_intervalo_libre:
		opciones = _filtrar_opciones_por_tiempo.call(
			npc, opciones, minutos_hasta_compromiso
		)
	if opciones.is_empty():
		if (
			bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false))
			and decision_guardada is Dictionary
			and not (decision_guardada as Dictionary).is_empty()
		):
			# Si no existe alternativa alcanzable, conserva la actividad vigente
			# y espera antes de volver a evaluar para no repetir trabajo cada frame.
			npc.set_meta("npc_mind_reconsideracion_pendiente", false)
			npc.set_meta("npc_mind_reconsideracion_reintento_minuto", minutos)
			return (decision_guardada as Dictionary).duplicate(true)
		return rutina_base
	var contexto_habito := "ocio_intervalo_laboral" if es_intervalo_libre else "ocio_tramo_%s" % tramo
	for opcion_variant in opciones:
		if opcion_variant is Dictionary:
			(opcion_variant as Dictionary)["contexto_habito"] = contexto_habito
	var elegida: Dictionary = {}
	if is_instance_valid(mind) and mind.has_method("elegir_actividad"):
		var perfil: Dictionary = {}
		# No aplicar valores neutrales mientras Supabase carga ni para NPC
		# que carecen de una fila propia en el catálogo social.
		if (
			is_instance_valid(_relationship_system)
			and _relationship_system.has_method("esta_cargado")
			and _relationship_system.esta_cargado()
			and _relationship_system.has_method("obtener_reglas_sociales")
		):
			var reglas_sociales: Dictionary = _relationship_system.obtener_reglas_sociales()
			if reglas_sociales.has(personaje_id):
				var personalidad: Dictionary = _relationship_system.obtener_personalidad(personaje_id)
				perfil["rasgos"] = _obtener_rasgos.call(personalidad)
		mind.call("registrar_personaje", personaje_id, perfil)

		# La experiencia del tramo anterior modifica las próximas elecciones.
		var clave_anterior := str(npc.get_meta("npc_mind_decision_key", ""))
		if not clave_anterior.is_empty():
			var actividad_anterior := str(npc.get_meta("npc_mind_actividad", ""))
			var necesidad_anterior := str(npc.get_meta("npc_mind_necesidad_clave", ""))
			var presion_inicial := float(npc.get_meta("npc_mind_necesidad_inicio", 0.0))
			var ubicacion_anterior := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges().to_lower()
			var ubicacion_esperada := str(npc.get_meta("npc_mind_ubicacion", "")).strip_edges().to_lower()
			var estancia_real := float(npc.get_meta("ubicacion_real_duracion_segundos", 0.0))
			var experiencia_actividad_valida := NPC_SCHEDULE_RULES.puede_aprender_experiencia_actividad(
				ubicacion_esperada, ubicacion_anterior, estancia_real
			)
			var resultado := 0.0
			# No aprender de una ruta fallida ni de una parada demasiado breve.
			if experiencia_actividad_valida and not actividad_anterior.is_empty():
				var necesidades_actuales: Dictionary = mind.call("obtener_necesidades", personaje_id)
				var necesidades_inicio: Dictionary = npc.get_meta("npc_mind_necesidades_inicio_actividad", {})
				var necesidades_pesos: Dictionary = npc.get_meta("npc_mind_necesidades_actividad", {})
				if not necesidades_inicio.is_empty() and not necesidades_pesos.is_empty():
					resultado = NPC_SCHEDULE_RULES.calcular_resultado_experiencia_actividad(
						necesidades_inicio, necesidades_actuales, necesidades_pesos
					)
				elif not necesidad_anterior.is_empty():
					var presion_final := float(necesidades_actuales.get(necesidad_anterior, presion_inicial))
					resultado = clampf((presion_inicial - presion_final) / 25.0, -1.0, 1.0)
				mind.call("registrar_resultado_actividad", personaje_id, actividad_anterior, resultado, str(npc.get_meta("npc_mind_contexto_habito", "general")), str(dia_habito_absoluto))
			if (
				not ubicacion_anterior.is_empty()
				and experiencia_actividad_valida
				and estancia_real >= 20.0
				and str(npc.get_meta("ubicacion_real_experiencia_registrada", "")) != ubicacion_anterior
				and mind.has_method("registrar_resultado_lugar")
			):
				mind.call("registrar_resultado_lugar", personaje_id, ubicacion_anterior, resultado)
				npc.set_meta("ubicacion_real_experiencia_registrada", ubicacion_anterior)

		var resultado_eleccion: Dictionary = mind.call("elegir_actividad", personaje_id, opciones)
		var actividad_elegida := str(resultado_eleccion.get("actividad", ""))
		for opcion_variant in opciones:
			if opcion_variant is Dictionary and str(opcion_variant.get("id", "")) == actividad_elegida:
				elegida = (opcion_variant as Dictionary).duplicate(true)
				break

	if elegida.is_empty():
		# Respaldo determinista si el servicio mental no está disponible.
		var indice := absi(hash(nombre + "|" + clave_dia + "|" + str(tramo))) % opciones.size()
		elegida = (opciones[indice] as Dictionary).duplicate(true)

	var resultado := rutina_base.duplicate(true)
	if es_intervalo_libre:
		resultado = {
			"clave": "ocio_intervalo_libre",
			"activo": true,
			"limite_intervalo_minutos": minutos_hasta_compromiso
		}
	var actividad := str(elegida.get("id", ""))
	var ubicacion_elegida := str(elegida.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	if not _posiciones.has(ubicacion_elegida):
		if bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false)):
			npc.set_meta("npc_mind_reconsideracion_pendiente", false)
			if decision_guardada is Dictionary and not (decision_guardada as Dictionary).is_empty():
				return (decision_guardada as Dictionary).duplicate(true)
		return rutina_base
	resultado["actividad_clave"] = actividad
	resultado["ubicacion_clave"] = ubicacion_elegida
	resultado["variacion_posicion"] = (
		_obtener_desplazamiento.call(nombre, clave_dia, tramo)
		if ubicacion_elegida == "plaza"
		else Vector2.ZERO
	)
	resultado["variacion_diaria"] = clave_dia
	npc.set_meta("npc_mind_decision_key", clave_decision)
	npc.set_meta("npc_mind_reconsideracion_pendiente", false)
	npc.remove_meta("npc_mind_ocio_destino_fallido")
	npc.remove_meta("npc_mind_ocio_destino_fallido_key")
	npc.set_meta("npc_mind_decision_minuto_inicio", minutos)
	npc.set_meta(
		"npc_mind_actividad_duracion_minutos",
		maxi(int(elegida.get(
			"duracion_minutos",
			_obtener_duracion_actividad.call(
				actividad, _es_ubicacion_hogar.call(ubicacion_elegida)
			)
		)), 1)
	)
	npc.remove_meta("npc_mind_reconsideracion_reintento_minuto")
	npc.set_meta("npc_mind_actividad", actividad)
	npc.set_meta("npc_mind_contexto_habito", contexto_habito)
	npc.set_meta("npc_mind_ubicacion", ubicacion_elegida)
	var necesidades_actividad: Dictionary = elegida.get("necesidades", {})
	npc.set_meta("npc_mind_necesidades_actividad", necesidades_actividad.duplicate(true))
	var necesidad_principal := ""
	var mayor_peso := -1.0
	for necesidad_variant in necesidades_actividad:
		var peso := float(necesidades_actividad[necesidad_variant])
		if peso > mayor_peso:
			mayor_peso = peso
			necesidad_principal = str(necesidad_variant)
	npc.set_meta("npc_mind_necesidad_clave", necesidad_principal)
	var mind_actual: Node = _obtener_npc_mind.call()
	if is_instance_valid(mind_actual) and mind_actual.has_method("obtener_necesidades"):
		var necesidades_inicio: Dictionary = mind_actual.call("obtener_necesidades", personaje_id)
		npc.set_meta("npc_mind_necesidad_inicio", float(necesidades_inicio.get(necesidad_principal, 0.0)))
		npc.set_meta("npc_mind_necesidades_inicio_actividad", necesidades_inicio.duplicate(true))
	npc.set_meta("npc_mind_rutina_decidida", resultado.duplicate(true))
	if is_instance_valid(mind_actual) and mind_actual.has_method("guardar_decision_rutina"):
		var estado_decision_persistible := {
			"npc_mind_rutina_decidida": resultado.duplicate(true),
			"npc_mind_decision_minuto_inicio": minutos,
			"npc_mind_actividad_duracion_minutos": int(npc.get_meta("npc_mind_actividad_duracion_minutos", 1)),
			"npc_mind_necesidades_actividad": necesidades_actividad.duplicate(true),
			"npc_mind_actividad": actividad,
			"npc_mind_contexto_habito": contexto_habito,
			"npc_mind_ubicacion": ubicacion_elegida,
			"npc_mind_necesidades_inicio_actividad": npc.get_meta("npc_mind_necesidades_inicio_actividad", {}).duplicate(true),
			"npc_mind_necesidad_clave": necesidad_principal,
			"npc_mind_necesidad_inicio": float(npc.get_meta("npc_mind_necesidad_inicio", 0.0))
		}
		mind_actual.call("guardar_decision_rutina", personaje_id, clave_decision, estado_decision_persistible)
	return resultado


## Devuelve el tiempo real hasta el próximo inicio de rutina del calendario.
## Recorre el ciclo de cinco días y no confunde un hueco con un horario inexistente.