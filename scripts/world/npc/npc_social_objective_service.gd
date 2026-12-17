extends RefCounted
class_name NPCSocialObjectiveService

## Ciclo de vida de objetivos sociales autónomos: selección bilateral de
## compañeros, reservas, rutas de encuentro, memoria social y cierre del vínculo.

var _relationship_system: RelationshipSystemService
var _obtener_mind: Callable
var _obtener_npcs: Callable
var _fecha_actual: Callable
var _crear_ruta: Callable
var _programar_reintento: Callable
var _limpiar_reintento: Callable
var _npc_en_arbol: Callable
var _actividad_social_bloqueada: Callable
var _rutina_permite: Callable
var _ruta_sin_progreso: Callable
var _obtener_sistema_conversaciones: Callable


func configurar(
	relationship_system: RelationshipSystemService,
	callbacks: Dictionary
) -> void:
	_relationship_system = relationship_system
	_obtener_mind = callbacks.get("obtener_mind", Callable())
	_obtener_npcs = callbacks.get("obtener_npcs", Callable())
	_fecha_actual = callbacks.get("fecha_actual", Callable())
	_crear_ruta = callbacks.get("crear_ruta", Callable())
	_programar_reintento = callbacks.get("programar_reintento", Callable())
	_limpiar_reintento = callbacks.get("limpiar_reintento", Callable())
	_npc_en_arbol = callbacks.get("npc_en_arbol", Callable())
	_actividad_social_bloqueada = callbacks.get("actividad_social_bloqueada", Callable())
	_rutina_permite = callbacks.get("rutina_permite", Callable())
	_ruta_sin_progreso = callbacks.get("ruta_sin_progreso", Callable())
	_obtener_sistema_conversaciones = callbacks.get("obtener_sistema_conversaciones", Callable())


func actualizar_objetivo(npc: Creature, delta: float, minutos: int) -> bool:
	var mind: Node = _obtener_mind.call()
	if not is_instance_valid(mind) or not is_instance_valid(_relationship_system):
		return false
	if not mind.has_method("obtener_necesidades") or not mind.has_method("establecer_objetivo"):
		return false
	if _actividad_social_bloqueada.call(npc):
		# Un diálogo o una cinemática pausa el objetivo sin consumir su tiempo.
		return true

	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return false
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if (npc.get_meta("rutina_en_edificio", false) == true):
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if minutos < 540 or minutos >= 1200:
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var rutina_actual := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	if not _rutina_permite.call(rutina_actual):
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if objetivo.is_empty():
		if str(npc.get_meta("npc_social_siguiente_intento", "")) == str(_fecha_actual.call()):
			return false
		var necesidades: Dictionary = mind.call("obtener_necesidades", personaje_id)
		var presion_social := float(necesidades.get("socializacion", 0.0))
		# La sociabilidad del perfil Supabase regula la frecuencia de iniciativa.
		# Una necesidad alta no convierte por sí sola a un NPC reservado en sociable.
		if presion_social < _obtener_umbral_social(personaje_id):
			return false
		var pareja := _seleccionar_companero_social(npc, presion_social)
		if pareja == null:
			return false
		var pareja_id := pareja.get_personaje_game_id().strip_edges()
		var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(personaje_id, pareja_id)
		var motivo := _seleccionar_motivo_encuentro_social(personaje_id, pareja_id, relacion)
		var tipo := str(motivo.get("tipo", "visitar_amigo" if (
			float(relacion.get("amistad", 0.0)) >= 18.0
			or float(relacion.get("afecto", 0.0)) >= 12.0
		) else "buscar_compania"))
		var objetivo_id := "%s:%s:%s" % [tipo, pareja_id.to_lower(), str(_fecha_actual.call())]
		objetivo = {
			"id": objetivo_id,
			"tipo": tipo,
			"motivo": motivo.duplicate(true),
			"objetivo_personaje": pareja_id,
			"nombre_objetivo": pareja.get_nombre_visual(),
			"prioridad": clampf(presion_social / 100.0, 0.55, 0.95),
			"creado_dia": str(_fecha_actual.call()),
			"estado": "activo"
		}
		if not (mind.call("establecer_objetivo", personaje_id, objetivo) == true):
			return false
		# Reservar a la pareja en el mismo ciclo en que se crea el objetivo.
		# Evita que dos NPC elijan simultáneamente al mismo habitante libre.
		pareja.set_meta("npc_objetivo_social_reservado_por", personaje_id.to_lower())
		npc.set_meta("npc_objetivo_social", objetivo.duplicate(true))
		npc.set_meta("npc_objetivo_social_tiempo", 0.0)
		npc.set_meta("npc_objetivo_social_espera", 0.0)
		npc.set_meta("npc_objetivo_social_en_curso", false)

	var pareja_actual := _buscar_npc_por_id_social(str(objetivo.get("objetivo_personaje", "")))
	if not is_instance_valid(pareja_actual) or not pareja_actual.is_alive:
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var reserva_pareja := str(pareja_actual.get_meta("npc_objetivo_social_reservado_por", "")).to_lower()
	if reserva_pareja.is_empty():
		pareja_actual.set_meta("npc_objetivo_social_reservado_por", personaje_id.to_lower())
	elif reserva_pareja != personaje_id.to_lower():
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_edificio", false) == true) or (pareja_actual.get_meta("_conversacion_ambiental_activa", false) == true):
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_transito", false) == true):
		var espera := float(npc.get_meta("npc_objetivo_social_espera", 0.0)) + maxf(delta, 0.0)
		npc.set_meta("npc_objetivo_social_espera", espera)
		if espera >= 45.0:
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
			return false
		return true
	npc.set_meta("npc_objetivo_social_espera", 0.0)

	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		# No dejar el objetivo ni la reserva del compañero colgados si el NPC
		# perdió su componente de movimiento durante una reconstrucción.
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var distancia := npc.global_position.distance_to(pareja_actual.global_position)
	var ahora_ms := Time.get_ticks_msec()
	var reintento_social_ms := int(npc.get_meta("npc_objetivo_social_reintento_ms", 0))
	if npc.get_meta("npc_objetivo_social_ruta_fallida", false) == true and ahora_ms < reintento_social_ms:
		return true
	if movimiento.rutina_terminada():
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("npc_objetivo_social_en_curso", false)
	if distancia > 78.0:
		npc.set_meta("npc_objetivo_social_tiempo", 0.0)
		npc.set_meta("npc_objetivo_social_en_curso", false)
		if (npc.get_meta("rutina_en_transito", false) == true):
			var posicion_guardada_variant: Variant = npc.get_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
			var posicion_guardada: Vector2 = posicion_guardada_variant if posicion_guardada_variant is Vector2 else npc.global_position
			var ultimo_progreso_ms := int(npc.get_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms))
			if npc.global_position.distance_to(posicion_guardada) >= 8.0:
				_limpiar_reintento.call(npc)
				npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
				npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
			elif _ruta_sin_progreso.call(npc.global_position, posicion_guardada, ahora_ms, ultimo_progreso_ms):
				# La vigilancia de rutinas normales no se ejecuta mientras el
				# objetivo social tiene prioridad. Recalcular aquí evita que un
				# encuentro quede reservado indefinidamente ante un obstáculo.
				var punto_recalculado := _obtener_punto_encuentro_social(npc, pareja_actual)
				var ruta_recalculada: PackedVector2Array = _crear_ruta.call(npc.global_position, punto_recalculado) if punto_recalculado.is_finite() else PackedVector2Array()
				if ruta_recalculada.is_empty():
					if not _programar_reintento.call(npc, ahora_ms):
						_cancelar_objetivo_social_npc(npc, mind, personaje_id)
						return false
					npc.set_meta("rutina_en_transito", false)
					npc.set_meta("npc_objetivo_social_en_curso", false)
					return true
				_limpiar_reintento.call(npc)
				movimiento.establecer_ruta(ruta_recalculada)
				npc.set_meta("rutina_en_transito", true)
				npc.set_meta("npc_objetivo_social_en_curso", true)
				npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
				npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
			return true
		var punto_encuentro := _obtener_punto_encuentro_social(npc, pareja_actual)
		var ruta: PackedVector2Array = _crear_ruta.call(npc.global_position, punto_encuentro) if punto_encuentro.is_finite() else PackedVector2Array()
		if ruta.is_empty():
			if not _programar_reintento.call(npc, ahora_ms):
				_cancelar_objetivo_social_npc(npc, mind, personaje_id)
				return false
			npc.set_meta("rutina_en_transito", false)
			return true
		_limpiar_reintento.call(npc)
		npc.set_meta("rutina_en_transito", true)
		npc.set_meta("npc_objetivo_social_en_curso", true)
		npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
		npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
		movimiento.establecer_ruta(ruta)
		return true

	if movimiento.rutina_terminada():
		npc.set_meta("npc_objetivo_social_en_curso", false)
		var tiempo_social := float(npc.get_meta("npc_objetivo_social_tiempo", 0.0)) + maxf(delta, 0.0)
		npc.set_meta("npc_objetivo_social_tiempo", tiempo_social)
		if tiempo_social >= 12.0:
			_finalizar_objetivo_social_npc(npc, pareja_actual, mind, personaje_id, objetivo)
	return true


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	if not is_instance_valid(_relationship_system):
		return {"tipo": "visitar_amigo"}
	for conocimiento_promesa_variant in _relationship_system.obtener_conocimientos_npc(personaje_id):
		if not conocimiento_promesa_variant is Dictionary:
			continue
		var conocimiento_promesa := conocimiento_promesa_variant as Dictionary
		if str(conocimiento_promesa.get("promesa_para", "")) != pareja_id:
			continue
		var clave_promesa := str(conocimiento_promesa.get("clave_promesa", conocimiento_promesa.get("clave", ""))).strip_edges()
		if not clave_promesa.is_empty():
			_relationship_system.registrar_promesa_entre_npc(personaje_id, pareja_id, {
				"id": "promesa_memoria:%s:%s" % [personaje_id, clave_promesa],
				"clave": clave_promesa,
				"descripcion": str(conocimiento_promesa.get("promesa", conocimiento_promesa.get("titulo", clave_promesa))),
				"clave_conocimiento": str(conocimiento_promesa.get("clave_conocimiento", ""))
			})
	var promesas: Array = _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id)
	if not promesas.is_empty():
		var promesa: Dictionary = promesas[0]
		return {
			"tipo": "cumplir_promesa",
			"promesa_id": str(promesa.get("id", "")),
			"clave_conocimiento": str(promesa.get("clave_conocimiento", "")),
			"descripcion": str(promesa.get("descripcion", promesa.get("titulo", "")))
		}
	for conocimiento_variant in _relationship_system.obtener_conocimientos_npc(personaje_id):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento_asunto := conocimiento_variant as Dictionary
		if not (conocimiento_asunto.get("requiere_ayuda", false) == true):
			continue
		if str(conocimiento_asunto.get("personaje_relacionado", "")) != pareja_id:
			continue
		var clave_asunto := str(conocimiento_asunto.get("clave", "")).strip_edges()
		if not clave_asunto.is_empty():
			_relationship_system.registrar_asunto_pendiente_npc(personaje_id, {
				"id": "asunto_memoria:%s:%s" % [personaje_id, clave_asunto],
				"clave": clave_asunto,
				"personaje_relacionado": pareja_id,
				"descripcion": str(conocimiento_asunto.get("asunto", conocimiento_asunto.get("titulo", clave_asunto))),
				"origen": "conocimiento_npc"
			})
	var asuntos: Array = _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id)
	if not asuntos.is_empty():
		var asunto: Dictionary = asuntos[0]
		return {
			"tipo": "resolver_asunto",
			"asunto_id": str(asunto.get("id", "")),
			"clave": str(asunto.get("clave", "")),
			"descripcion": str(asunto.get("descripcion", asunto.get("asunto", "")))
		}
	for conocimiento_variant in _relationship_system.obtener_conocimientos_compartibles_npc(personaje_id, pareja_id):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		var clave := str(conocimiento.get("clave", "")).strip_edges()
		if clave.is_empty() or _relationship_system.conoce_conocimiento_npc(pareja_id, clave):
			continue
		return {
			"tipo": "compartir_noticia",
			"clave_conocimiento": clave,
			"titulo": str(conocimiento.get("titulo", conocimiento.get("descripcion", "")))
		}
	if float(relacion.get("tension", 0.0)) >= 18.0:
		return {"tipo": "resolver_desacuerdo"}
	return {
		"tipo": "visitar_amigo" if (
			float(relacion.get("amistad", 0.0)) >= 18.0
			or float(relacion.get("afecto", 0.0)) >= 12.0
		) else "buscar_compania"
	}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var mejor: Creature = null
	var mejor_puntuacion := -INF
	var id_npc := npc.get_personaje_game_id().strip_edges()
	for candidato_variant in _obtener_npcs.call():
		if not candidato_variant is Creature or not _npc_en_arbol.call(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato == npc or not candidato.is_alive:
			continue
		if (candidato.get_meta("rutina_en_edificio", false) == true):
			continue
		if (candidato.get_meta("rutina_en_transito", false) == true):
			continue
		var objetivo_candidato: Variant = candidato.get_meta("npc_objetivo_social", {})
		if objetivo_candidato is Dictionary and not (objetivo_candidato as Dictionary).is_empty():
			continue
		if (candidato.get_meta("_conversacion_ambiental_activa", false) == true):
			continue
		if (candidato.get_meta("actividad_social_activa", false) == true):
			continue
		# Un habitante reservado ya está comprometido con otro encuentro,
		# aunque todavía no haya comenzado a caminar hacia él.
		if _tiene_reserva_social_activa(candidato):
			continue
		var movimiento_candidato := candidato.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_candidato == null:
			continue
		var id_candidato := candidato.get_personaje_game_id().strip_edges()
		if id_candidato.is_empty() or id_candidato == id_npc:
			continue
		if npc.global_position.distance_to(candidato.global_position) > 520.0:
			continue
		var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(id_npc, id_candidato)
		var amistad := float(relacion.get("amistad", 0.0))
		var afecto := float(relacion.get("afecto", 0.0))
		var confianza := float(relacion.get("confianza", 0.0))
		var tension := float(relacion.get("tension", 0.0))
		var colaboracion := float(relacion.get("colaboracion", 0.0))
		var motivos_npc := _obtener_motivos_sociales_concretos(id_npc, id_candidato)
		var motivo_concreto: bool = (
			(motivos_npc.get("promesa", false) == true)
			or (motivos_npc.get("asunto", false) == true)
			or (motivos_npc.get("noticia", false) == true)
			or _hay_motivo_social_concreto(id_candidato, id_npc)
		)
		# Ambos perfiles cuentan: una persona muy sociable tampoco debe imponer
		# encuentros casuales a alguien reservado con quien apenas tiene vínculo.
		# Cada dirección consulta sus recuerdos una sola vez. El resultado se
		# reutiliza tanto para validar el encuentro como para puntuar al candidato.
		var memoria_npc := 0.0
		var memoria_candidato := 0.0
		if not motivo_concreto:
			memoria_npc = _calcular_influencia_recuerdos_sociales(id_npc, id_candidato)
		if not _puede_iniciar_encuentro_social(id_npc, relacion, motivo_concreto, memoria_npc):
			continue
		if not motivo_concreto:
			memoria_candidato = _calcular_influencia_recuerdos_sociales(id_candidato, id_npc)
		if not _puede_iniciar_encuentro_social(id_candidato, relacion, motivo_concreto, memoria_candidato):
			continue
		if motivo_concreto:
			memoria_npc = _calcular_influencia_recuerdos_sociales(id_npc, id_candidato)
			memoria_candidato = _calcular_influencia_recuerdos_sociales(id_candidato, id_npc)
		motivos_npc = _completar_motivos_sociales_concretos(
			id_npc, id_candidato, motivos_npc
		)
		var distancia := npc.global_position.distance_to(candidato.global_position)
		var puntuacion := (
			amistad * 0.22 + afecto * 0.18 + confianza * 0.08
			+ colaboracion * 0.06 - tension * 0.2
			+ clampf(520.0 - distancia, 0.0, 520.0) * 0.025
			+ presion_social * 0.08
		)
		# Las experiencias recientes pueden reforzar o enfriar un vínculo,
		# incluso antes de que sus valores sociales cambien mucho.
		# La evaluación es bilateral: importa tanto cómo ve el iniciador al
		# candidato como la experiencia que el candidato conserva del iniciador.
		puntuacion += memoria_npc * 0.7
		puntuacion += memoria_candidato * 0.45
		if (candidato.get_meta("npc_objetivo_social_en_curso", false) == true):
			puntuacion -= 8.0
		if (motivos_npc.get("promesa", false) == true):
			puntuacion += 16.0
		if (motivos_npc.get("asunto", false) == true):
			puntuacion += 12.0
		if (motivos_npc.get("noticia", false) == true):
			puntuacion += 8.0
		if puntuacion > mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor = candidato
	return mejor


## La sociabilidad se consulta desde personaje_social_v1 en Supabase.
## NPC reservados requieren un vínculo o un motivo concreto para buscar/aceptar compañía.


func _obtener_sociabilidad_social(personaje_id: String) -> float:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("obtener_personalidad"):
		return 50.0
	var personalidad: Dictionary = _relationship_system.obtener_personalidad(personaje_id)
	return clampf(float(personalidad.get("sociabilidad", 50.0)), 0.0, 100.0)


func _obtener_umbral_social(personaje_id: String) -> float:
	# 0 sociabilidad -> 84 de presión; 100 -> 58.
	return lerpf(84.0, 58.0, _obtener_sociabilidad_social(personaje_id) / 100.0)


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	if motivo_concreto:
		return true
	var sociabilidad := _obtener_sociabilidad_social(personaje_id)
	var vinculo := maxf(
		float(relacion.get("amistad", 0.0)),
		maxf(float(relacion.get("afecto", 0.0)), float(relacion.get("confianza", 0.0)))
	)
	# Un rechazo reiterado o una experiencia muy negativa puede frenar un
	# encuentro casual incluso en alguien sociable. Los motivos concretos
	# (promesas, ayuda o noticias) siguen permitiendo resolver la situación.
	if memoria_personal <= -8.0:
		return false
	# Una experiencia positiva repetida puede crear familiaridad antes de que
	# los valores generales de amistad/confianza hayan subido mucho.
	var vinculo_efectivo := maxf(vinculo, maxf(0.0, memoria_personal * 0.8))
	if sociabilidad < 40.0:
		return vinculo_efectivo >= 12.0
	if sociabilidad < 60.0:
		return vinculo_efectivo >= 5.0
	return true


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado := {
		"promesa": false,
		"asunto": false,
		"noticia": false,
		"promesa_consultada": false,
		"asunto_consultado": false,
		"noticia_consultada": false
	}
	if not is_instance_valid(_relationship_system):
		return resultado
	resultado["promesa_consultada"] = true
	resultado["promesa"] = not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty()
	if (resultado["promesa"] == true):
		return resultado
	resultado["asunto_consultado"] = true
	resultado["asunto"] = not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty()
	if (resultado["asunto"] == true):
		return resultado
	resultado["noticia_consultada"] = true
	resultado["noticia"] = _hay_noticia_compartible(personaje_id, pareja_id)
	return resultado


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	if not is_instance_valid(_relationship_system):
		return resultado
	if not (resultado.get("promesa_consultada", false) == true):
		resultado["promesa"] = not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty()
	if not (resultado.get("asunto_consultado", false) == true):
		resultado["asunto"] = not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty()
	if not (resultado.get("noticia_consultada", false) == true):
		resultado["noticia"] = _hay_noticia_compartible(personaje_id, pareja_id)
	return resultado


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	if not is_instance_valid(_relationship_system):
		return false
	if not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty():
		return true
	if not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty():
		return true
	return _hay_noticia_compartible(personaje_id, pareja_id)


## Resume las últimas experiencias compartidas con una persona.
## Los recuerdos recientes pesan más; la influencia queda acotada para que
## una mala experiencia no borre por sí sola una relación consolidada.


func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("obtener_recuerdos"):
		return 0.0
	var recuerdos: Array = _relationship_system.obtener_recuerdos(personaje_id)
	var fecha_referencia := fecha_actual if not fecha_actual.strip_edges().is_empty() else str(_fecha_actual.call())
	var influencia := 0.0
	var consideradas := 0
	for indice in range(recuerdos.size() - 1, -1, -1):
		var recuerdo_variant: Variant = recuerdos[indice]
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := recuerdo_variant as Dictionary
		if str(recuerdo.get("tipo", "")) != "experiencia_npc":
			continue
		if str(recuerdo.get("con_personaje", "")).strip_edges().to_lower() != pareja_id.strip_edges().to_lower():
			continue
		var resultado := clampf(float(recuerdo.get("resultado", 0.0)), -1.0, 1.0)
		var importancia := clampf(float(recuerdo.get("importancia", 1.0)) / 3.0, 0.25, 1.0)
		var antiguedad := _calcular_antiguedad_recuerdo_dias(
			str(recuerdo.get("momento", "")),
			fecha_referencia
		)
		# Sin fecha válida conservamos el peso por orden de memoria; con fecha
		# válida la influencia disminuye gradualmente, con semivida aproximada de 14 días.
		var vigencia := 1.0 / (1.0 + antiguedad / 14.0)
		influencia += (
			resultado * importancia * vigencia
			* pow(0.65, float(consideradas)) * 5.0
		)
		consideradas += 1
		if consideradas >= 6:
			break
	return clampf(influencia, -15.0, 15.0)


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	var fecha_recuerdo := _convertir_fecha_mundo_a_unix(momento)
	var fecha_referencia := _convertir_fecha_mundo_a_unix(fecha_actual)
	if fecha_recuerdo < 0.0 or fecha_referencia < 0.0:
		return 0.0
	return maxf(0.0, (fecha_referencia - fecha_recuerdo) / 86400.0)


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	var partes := fecha.strip_edges().split(":")
	if partes.size() != 3:
		return -1.0
	var anio := int(partes[0])
	var mes := int(partes[1])
	var dia := int(partes[2])
	if anio < 1 or mes < 1 or mes > 12 or dia < 1 or dia > 31:
		return -1.0
	var fecha_dict := {
		"year": anio,
		"month": mes,
		"day": dia,
		"hour": 12,
		"minute": 0,
		"second": 0
	}
	return float(Time.get_unix_time_from_datetime_dict(fecha_dict))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("registrar_recuerdo"):
		return
	for participante in [personaje_id, pareja_id]:
		var otro := pareja_id if participante == personaje_id else personaje_id
		_relationship_system.registrar_recuerdo(participante, {
			"tipo": "experiencia_npc",
			"evento": tipo_experiencia,
			"actividad": tipo_experiencia,
			"evento_id": objetivo_id,
			"con_personaje": otro,
			"resultado": clampf(resultado, -1.0, 1.0),
			"importancia": 2.5,
			"momento": str(_fecha_actual.call())
		})


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	if not is_instance_valid(_relationship_system):
		return false
	return _relationship_system.tiene_conocimiento_compartible_nuevo_npc(personaje_id, pareja_id)


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var direccion := pareja.global_position.direction_to(npc.global_position)
	if direccion.length_squared() < 0.001:
		direccion = Vector2.RIGHT
	var candidatos: Array[Vector2] = [
		pareja.global_position + direccion * 58.0,
		pareja.global_position + Vector2.RIGHT * 58.0,
		pareja.global_position + Vector2.DOWN * 58.0,
		pareja.global_position + Vector2.LEFT * 58.0,
		pareja.global_position + Vector2.UP * 58.0
	]
	for punto in candidatos:
		var ruta := _crear_ruta.call(npc.global_position, punto)
		if not ruta.is_empty():
			return punto
	return Vector2(INF, INF)


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var buscado := personaje_id.strip_edges().to_lower()
	if buscado.is_empty():
		return null
	for candidato_variant in _obtener_npcs.call():
		if candidato_variant is Creature and _npc_en_arbol.call(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.get_personaje_game_id().strip_edges().to_lower() == buscado:
				return candidato
	return null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	var pareja_id := pareja.get_personaje_game_id().strip_edges()
	var objetivo_id := str(objetivo.get("id", ""))
	var motivo: Dictionary = objetivo.get("motivo", {})
	mind.call("aplicar_satisfaccion", personaje_id, {"socializacion": 22.0, "diversion": 8.0})
	mind.call("registrar_resultado_actividad", personaje_id, str(objetivo.get("tipo", "buscar_compania")), 0.65)
	mind.call("completar_objetivo", personaje_id, objetivo_id, true)
	if is_instance_valid(_relationship_system) and not pareja_id.is_empty():
		var tipo_motivo := str(motivo.get("tipo", objetivo.get("tipo", "buscar_compania")))
		var cambios := {"amistad": 0.6, "confianza": 0.25, "afecto": 0.35}
		var recuerdo := {
			"tipo": tipo_motivo,
			"objetivo": objetivo_id,
			"momento": str(_fecha_actual.call())
		}
		var interaccion_registrada := false
		var evento_memoria := ""
		match tipo_motivo:
			"cumplir_promesa":
				var promesa_id := str(motivo.get("promesa_id", ""))
				if not promesa_id.is_empty():
					interaccion_registrada = _relationship_system.resolver_promesa_entre_npc(promesa_id, true)
				var clave_promesa := str(motivo.get("clave_conocimiento", ""))
				if not clave_promesa.is_empty():
					_relationship_system.transmitir_conocimiento_npc(personaje_id, pareja_id, clave_promesa, {"motivo": "promesa_cumplida"})
			"resolver_asunto":
				var asunto_id := str(motivo.get("asunto_id", ""))
				if not asunto_id.is_empty():
					_relationship_system.resolver_asunto_pendiente_npc(asunto_id, true)
				cambios["amistad"] = 1.0
				cambios["confianza"] = 0.8
				evento_memoria = "ayudar"
			"compartir_noticia":
				var clave_noticia := str(motivo.get("clave_conocimiento", ""))
				if not clave_noticia.is_empty() and _relationship_system.transmitir_conocimiento_npc(personaje_id, pareja_id, clave_noticia, {"motivo": "charla_entre_habitantes"}):
					cambios["amistad"] = 1.1
					cambios["respeto"] = 0.7
					recuerdo["evento"] = "compartir_conocimiento"
					evento_memoria = "compartir_conocimiento"
				else:
					cambios["amistad"] = 0.2
			"resolver_desacuerdo":
				cambios["amistad"] = 0.8
				cambios["confianza"] = 0.6
				cambios["tension"] = -4.0
				evento_memoria = "apoyar"
			_:
				pass
		recuerdo["tipo"] = tipo_motivo
		if not interaccion_registrada:
			_relationship_system.registrar_interaccion_entre_npc(personaje_id, pareja_id, cambios, recuerdo)
		if not evento_memoria.is_empty():
			for participante_id in [personaje_id, pareja_id]:
				_relationship_system.registrar_recuerdo(participante_id, {
					"tipo": "evento_social",
					"evento": evento_memoria,
					"evento_id": objetivo_id,
					"con_personaje": pareja_id if participante_id == personaje_id else personaje_id,
					"importancia": 3.0,
					"momento": str(_fecha_actual.call())
				})
		var resultado_experiencia := 0.35
		match tipo_motivo:
			"cumplir_promesa":
				resultado_experiencia = 0.65
			"resolver_asunto":
				resultado_experiencia = 0.8
			"compartir_noticia":
				resultado_experiencia = 0.45
			"resolver_desacuerdo":
				resultado_experiencia = 0.15
		_registrar_experiencia_social_npc(
			personaje_id, pareja_id, tipo_motivo, objetivo_id, resultado_experiencia
		)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	_liberar_reserva_objetivo_social(npc, pareja_id)
	npc.remove_meta("npc_objetivo_social")
	npc.remove_meta("npc_objetivo_social_tiempo")
	npc.remove_meta("npc_objetivo_social_espera")
	npc.remove_meta("npc_objetivo_social_en_curso")
	npc.remove_meta("npc_objetivo_social_ultima_posicion")
	npc.remove_meta("npc_objetivo_social_ultimo_progreso_ms")
	_limpiar_reintento.call(npc)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("npc_social_siguiente_intento", str(_fecha_actual.call()))
	if is_instance_valid(pareja):
		var sistema_conversaciones: Node = _obtener_sistema_conversaciones.call()
		if is_instance_valid(sistema_conversaciones) and sistema_conversaciones.has_method("iniciar_conversacion_social_autonoma"):
			sistema_conversaciones.call("iniciar_conversacion_social_autonoma", npc, pareja, motivo)


func cancelar_objetivo(npc: Creature, mind: Node, personaje_id: String) -> void:
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	var pareja_id := str(objetivo.get("objetivo_personaje", ""))
	_liberar_reserva_objetivo_social(npc, pareja_id)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if not objetivo.is_empty():
		mind.call("completar_objetivo", personaje_id, str(objetivo.get("id", "")), false)
	npc.remove_meta("npc_objetivo_social")
	npc.remove_meta("npc_objetivo_social_tiempo")
	npc.remove_meta("npc_objetivo_social_espera")
	npc.remove_meta("npc_objetivo_social_en_curso")
	npc.remove_meta("npc_objetivo_social_ultima_posicion")
	npc.remove_meta("npc_objetivo_social_ultimo_progreso_ms")
	# Una nueva iniciativa debe comenzar con su propio presupuesto de reintentos;
	# no heredar fallos ni temporizadores del objetivo que acaba de cancelarse.
	_limpiar_reintento.call(npc)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	var propietario_id := str(candidato.get_meta("npc_objetivo_social_reservado_por", "")).strip_edges().to_lower()
	if propietario_id.is_empty():
		return false
	var propietario := _buscar_npc_por_id_social(propietario_id)
	if not is_instance_valid(propietario) or not propietario.is_alive:
		candidato.remove_meta("npc_objetivo_social_reservado_por")
		return false
	var objetivo: Dictionary = propietario.get_meta("npc_objetivo_social", {})
	var objetivo_pareja := str(objetivo.get("objetivo_personaje", "")).strip_edges().to_lower()
	if objetivo.is_empty() or objetivo_pareja != candidato.get_personaje_game_id().strip_edges().to_lower():
		candidato.remove_meta("npc_objetivo_social_reservado_por")
		return false
	return true


func liberar_reserva(npc: Creature, pareja_id: String) -> void:
	var pareja := _buscar_npc_por_id_social(pareja_id)
	if not is_instance_valid(pareja):
		return
	var propietario := str(pareja.get_meta("npc_objetivo_social_reservado_por", "")).to_lower()
	if propietario == npc.get_personaje_game_id().strip_edges().to_lower():
		pareja.remove_meta("npc_objetivo_social_reservado_por")