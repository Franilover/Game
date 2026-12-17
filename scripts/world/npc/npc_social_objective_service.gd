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

# Los candidatos, vínculos y memorias no cambian durante un tick de agenda.
# Indexarlos una vez evita búsquedas lineales anidadas y lecturas duplicadas.
var _tick_iniciado := false
var _npcs_tick: Array = []
var _npcs_por_id: Dictionary = {}
var _mind_tick: Node = null
var _mind_tick_resuelto := false
var _fecha_tick := ""
var _cache_relaciones: Dictionary = {}
var _cache_sociabilidad: Dictionary = {}
var _cache_promesas_por_personaje: Dictionary = {}
var _cache_asuntos_por_personaje: Dictionary = {}
var _cache_motivos_dirigidos: Dictionary = {}
var _cache_noticias_dirigidas: Dictionary = {}
var _cache_conocimientos_por_personaje: Dictionary = {}
var _cache_conocimientos_compartibles: Dictionary = {}
var _cache_conocimiento_conocido: Dictionary = {}
var _cache_recuerdos_por_personaje: Dictionary = {}
var _cache_influencias_por_personaje: Dictionary = {}
var _cache_influencia_pareja: Dictionary = {}
var _cache_fechas_unix: Dictionary = {}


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
	if is_instance_valid(_relationship_system):
		if _relationship_system.has_signal("recuerdo_registrado"):
			var recuerdo_signal: Signal = _relationship_system.recuerdo_registrado
			if not recuerdo_signal.is_connected(_al_recuerdo_registrado):
				recuerdo_signal.connect(_al_recuerdo_registrado)
		if _relationship_system.has_signal("contexto_social_actualizado"):
			var contexto_signal: Signal = _relationship_system.contexto_social_actualizado
			if not contexto_signal.is_connected(_al_contexto_social_actualizado):
				contexto_signal.connect(_al_contexto_social_actualizado)


## Debe llamarse una vez antes de recorrer los NPC del tick. La instantánea es
## estable hasta terminar el ciclo y sirve para resolver reservas por ID O(1).
func iniciar_tick(npcs: Array, fecha: String = "") -> void:
	_tick_iniciado = true
	_npcs_tick = npcs
	_npcs_por_id.clear()
	_mind_tick = null
	_mind_tick_resuelto = false
	_fecha_tick = fecha.strip_edges()
	if _fecha_tick.is_empty() and _fecha_actual.is_valid():
		_fecha_tick = str(_fecha_actual.call()).strip_edges()
	_cache_relaciones.clear()
	_cache_sociabilidad.clear()
	_cache_promesas_por_personaje.clear()
	_cache_asuntos_por_personaje.clear()
	_cache_motivos_dirigidos.clear()
	_cache_noticias_dirigidas.clear()
	_cache_conocimientos_por_personaje.clear()
	_cache_conocimientos_compartibles.clear()
	_cache_conocimiento_conocido.clear()
	_cache_recuerdos_por_personaje.clear()
	_cache_influencias_por_personaje.clear()
	_cache_influencia_pareja.clear()
	_cache_fechas_unix.clear()
	for candidato_variant in _npcs_tick:
		if not candidato_variant is Creature:
			continue
		var candidato := candidato_variant as Creature
		if not _npc_en_arbol.call(candidato):
			continue
		var id := candidato.get_personaje_game_id().strip_edges().to_lower()
		if not id.is_empty():
			_npcs_por_id[id] = candidato


func _obtener_mind_tick() -> Node:
	if not _mind_tick_resuelto:
		if _obtener_mind.is_valid():
			_mind_tick = _obtener_mind.call() as Node
		else:
			_mind_tick = null
		_mind_tick_resuelto = true
	return _mind_tick if is_instance_valid(_mind_tick) else null


func _obtener_fecha_tick() -> String:
	if _fecha_tick.is_empty() and _fecha_actual.is_valid():
		_fecha_tick = str(_fecha_actual.call()).strip_edges()
	return _fecha_tick


func _obtener_npcs_tick() -> Array:
	if _tick_iniciado:
		return _npcs_tick
	if _obtener_npcs.is_valid():
		return _obtener_npcs.call()
	return []


func _clave_personaje(personaje_id: String) -> String:
	return personaje_id.strip_edges().to_lower()


func _clave_pareja(personaje_a: String, personaje_b: String) -> String:
	var a := _clave_personaje(personaje_a)
	var b := _clave_personaje(personaje_b)
	return a + "|" + b if a <= b else b + "|" + a


func _clave_dirigida(personaje_a: String, personaje_b: String) -> String:
	return _clave_personaje(personaje_a) + "|" + _clave_personaje(personaje_b)


func _obtener_relacion_cache(personaje_a: String, personaje_b: String) -> Dictionary:
	var clave := _clave_pareja(personaje_a, personaje_b)
	if not _cache_relaciones.has(clave):
		_cache_relaciones[clave] = _relationship_system.obtener_relacion_entre_npc(personaje_a, personaje_b)
	return _cache_relaciones[clave]


func _obtener_promesas_por_personaje(personaje_id: String) -> Dictionary:
	var id := _clave_personaje(personaje_id)
	if _cache_promesas_por_personaje.has(id):
		return _cache_promesas_por_personaje[id]
	var indice: Dictionary = {}
	if is_instance_valid(_relationship_system):
		for promesa_variant in _relationship_system.obtener_promesas_pendientes_npc(id):
			if not promesa_variant is Dictionary:
				continue
			var destino := _clave_personaje(str((promesa_variant as Dictionary).get("destinatario", "")))
			if not destino.is_empty():
				indice[destino] = true
	_cache_promesas_por_personaje[id] = indice
	return indice


func _obtener_conocimientos_personaje(personaje_id: String) -> Array:
	var id := _clave_personaje(personaje_id)
	if _cache_conocimientos_por_personaje.has(id):
		return _cache_conocimientos_por_personaje[id]
	var conocimientos: Array = []
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_conocimientos_npc"):
		conocimientos = _relationship_system.obtener_conocimientos_npc(id)
	_cache_conocimientos_por_personaje[id] = conocimientos
	return conocimientos


func _conocimiento_es_compartible_con_cache(
	personaje_origen: String,
	personaje_destino: String,
	conocimiento: Dictionary
) -> bool:
	var privacidad := str(conocimiento.get("privacidad", "publica")).strip_edges().to_lower()
	var confianza := 0.0
	if (
		privacidad in ["personal", "reservada", "privada"]
		and bool(conocimiento.get("permiso_transmision", false))
	):
		var relacion := _obtener_relacion_cache(personaje_origen, personaje_destino)
		confianza = float(relacion.get("confianza", 0.0))
	return bool(_relationship_system.call("_conocimiento_compartible_con_confianza", conocimiento, confianza))


func _obtener_conocimientos_compartibles(personaje_origen: String, personaje_destino: String) -> Array:
	var clave := _clave_dirigida(personaje_origen, personaje_destino)
	if _cache_conocimientos_compartibles.has(clave):
		return _cache_conocimientos_compartibles[clave]
	var compartibles: Array = []
	for conocimiento_variant in _obtener_conocimientos_personaje(personaje_origen):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		if _conocimiento_es_compartible_con_cache(personaje_origen, personaje_destino, conocimiento):
			compartibles.append(conocimiento)
	_cache_conocimientos_compartibles[clave] = compartibles
	return compartibles


func _conoce_conocimiento_cache(personaje_id: String, clave_conocimiento: String) -> bool:
	var id := _clave_personaje(personaje_id)
	var clave := id + "|" + clave_conocimiento.strip_edges()
	if not _cache_conocimiento_conocido.has(clave):
		_cache_conocimiento_conocido[clave] = _relationship_system.conoce_conocimiento_npc(
			id, clave_conocimiento
		)
	return bool(_cache_conocimiento_conocido[clave])


func _obtener_asuntos_por_personaje(personaje_id: String) -> Dictionary:
	var id := _clave_personaje(personaje_id)
	if _cache_asuntos_por_personaje.has(id):
		return _cache_asuntos_por_personaje[id]
	var indice: Dictionary = {}
	if is_instance_valid(_relationship_system):
		for asunto_variant in _relationship_system.obtener_asuntos_pendientes_npc(id):
			if not asunto_variant is Dictionary:
				continue
			var relacionado := _clave_personaje(str((asunto_variant as Dictionary).get("personaje_relacionado", "")))
			if not relacionado.is_empty():
				indice[relacionado] = true
	_cache_asuntos_por_personaje[id] = indice
	return indice


func _al_contexto_social_actualizado(personaje_id: String) -> void:
	var id := _clave_personaje(personaje_id)
	if id.is_empty():
		return
	_cache_relaciones.clear()
	_cache_promesas_por_personaje.erase(id)
	_cache_asuntos_por_personaje.erase(id)
	_cache_conocimientos_por_personaje.erase(id)
	_cache_influencias_por_personaje.clear()
	_cache_conocimiento_conocido.clear()
	# La noticia o compromiso de cualquiera de los dos puede cambiar la
	# prioridad bilateral. Invalidar ambas direcciones sin borrar el resto.
	for cache in [
		_cache_motivos_dirigidos,
		_cache_noticias_dirigidas,
		_cache_conocimientos_compartibles
	]:
		for clave_variant in cache.keys():
			var clave := str(clave_variant)
			if clave.begins_with(id + "|") or clave.contains("|" + id + "|") or clave.ends_with("|" + id):
				cache.erase(clave_variant)
	for clave_variant in _cache_influencia_pareja.keys():
		var clave := str(clave_variant)
		if clave.begins_with(id + "|") or clave.contains("|" + id + "|"):
			_cache_influencia_pareja.erase(clave_variant)


func _al_recuerdo_registrado(personaje_id: String, _recuerdo: Dictionary) -> void:
	var id := _clave_personaje(personaje_id)
	_cache_recuerdos_por_personaje.erase(id)
	# Las pruebas y consumidores pueden solicitar fechas históricas explícitas;
	# invalidar todas las versiones del índice, no sólo la fecha activa del tick.
	for clave_variant in _cache_influencias_por_personaje.keys():
		if str(clave_variant).begins_with(id + "|"):
			_cache_influencias_por_personaje.erase(clave_variant)
	for clave_variant in _cache_influencia_pareja.keys():
		var clave := str(clave_variant)
		if clave.begins_with(id + "|"):
			_cache_influencia_pareja.erase(clave_variant)


func _invalidar_cache_pareja(personaje_a: String, personaje_b: String) -> void:
	var a := _clave_personaje(personaje_a)
	var b := _clave_personaje(personaje_b)
	_cache_relaciones.erase(_clave_pareja(a, b))
	_cache_motivos_dirigidos.erase(_clave_dirigida(a, b))
	_cache_motivos_dirigidos.erase(_clave_dirigida(b, a))
	_cache_noticias_dirigidas.erase(_clave_dirigida(a, b))
	_cache_noticias_dirigidas.erase(_clave_dirigida(b, a))
	_cache_influencia_pareja.erase(_clave_dirigida(a, b) + "|" + _fecha_tick)
	_cache_influencia_pareja.erase(_clave_dirigida(b, a) + "|" + _fecha_tick)
	_cache_recuerdos_por_personaje.erase(a)
	_cache_recuerdos_por_personaje.erase(b)
	_cache_influencias_por_personaje.erase(a)
	_cache_influencias_por_personaje.erase(b)
	_cache_promesas_por_personaje.erase(a)
	_cache_promesas_por_personaje.erase(b)
	_cache_asuntos_por_personaje.erase(a)
	_cache_asuntos_por_personaje.erase(b)
	_cache_conocimientos_por_personaje.erase(a)
	_cache_conocimientos_por_personaje.erase(b)
	_cache_conocimientos_compartibles.erase(_clave_dirigida(a, b))
	_cache_conocimientos_compartibles.erase(_clave_dirigida(b, a))
	_cache_conocimiento_conocido.clear()
	_cache_influencias_por_personaje.clear()


func actualizar_objetivo(npc: Creature, delta: float, minutos: int) -> bool:
	var mind: Node = _obtener_mind_tick()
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
			cancelar_objetivo(npc, mind, personaje_id)
		return false
	if minutos < 540 or minutos >= 1200:
		if not objetivo.is_empty():
			cancelar_objetivo(npc, mind, personaje_id)
		return false
	var rutina_actual := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	if not _rutina_permite.call(rutina_actual):
		if not objetivo.is_empty():
			cancelar_objetivo(npc, mind, personaje_id)
		return false
	if objetivo.is_empty():
		if str(npc.get_meta("npc_social_siguiente_intento", "")) == _obtener_fecha_tick():
			return false
		# Si no había ningún compañero compatible, no reconstruir toda la red
		# social 2 veces por segundo. Se vuelve a intentar tras una pausa breve.
		if Time.get_ticks_msec() < int(npc.get_meta("npc_social_reintento_busqueda_ms", 0)):
			return false
		var necesidades: Dictionary = mind.call("obtener_necesidades", personaje_id)
		var presion_social := float(necesidades.get("socializacion", 0.0))
		# La sociabilidad del perfil Supabase regula la frecuencia de iniciativa.
		# Una necesidad alta no convierte por sí sola a un NPC reservado en sociable.
		if presion_social < _obtener_umbral_social(personaje_id):
			return false
		var pareja := _seleccionar_companero_social(npc, presion_social)
		if pareja == null:
			npc.set_meta("npc_social_reintento_busqueda_ms", Time.get_ticks_msec() + 8000)
			return false
		npc.remove_meta("npc_social_reintento_busqueda_ms")
		var pareja_id := pareja.get_personaje_game_id().strip_edges()
		var relacion: Dictionary = _obtener_relacion_cache(personaje_id, pareja_id)
		var motivo := _seleccionar_motivo_encuentro_social(personaje_id, pareja_id, relacion)
		var tipo := str(motivo.get("tipo", "visitar_amigo" if (
			float(relacion.get("amistad", 0.0)) >= 18.0
			or float(relacion.get("afecto", 0.0)) >= 12.0
		) else "buscar_compania"))
		var objetivo_id := "%s:%s:%s" % [tipo, pareja_id.to_lower(), _obtener_fecha_tick()]
		objetivo = {
			"id": objetivo_id,
			"tipo": tipo,
			"motivo": motivo.duplicate(true),
			"objetivo_personaje": pareja_id,
			"nombre_objetivo": pareja.get_nombre_visual(),
			"prioridad": clampf(presion_social / 100.0, 0.55, 0.95),
			"creado_dia": _obtener_fecha_tick(),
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
		cancelar_objetivo(npc, mind, personaje_id)
		return false
	var reserva_pareja := str(pareja_actual.get_meta("npc_objetivo_social_reservado_por", "")).to_lower()
	if reserva_pareja.is_empty():
		pareja_actual.set_meta("npc_objetivo_social_reservado_por", personaje_id.to_lower())
	elif reserva_pareja != personaje_id.to_lower():
		cancelar_objetivo(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_edificio", false) == true) or (pareja_actual.get_meta("_conversacion_ambiental_activa", false) == true):
		cancelar_objetivo(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_transito", false) == true):
		var espera := float(npc.get_meta("npc_objetivo_social_espera", 0.0)) + maxf(delta, 0.0)
		npc.set_meta("npc_objetivo_social_espera", espera)
		if espera >= 45.0:
			cancelar_objetivo(npc, mind, personaje_id)
			return false
		return true
	npc.set_meta("npc_objetivo_social_espera", 0.0)

	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		# No dejar el objetivo ni la reserva del compañero colgados si el NPC
		# perdió su componente de movimiento durante una reconstrucción.
		cancelar_objetivo(npc, mind, personaje_id)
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
						cancelar_objetivo(npc, mind, personaje_id)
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
				cancelar_objetivo(npc, mind, personaje_id)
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
	for conocimiento_promesa_variant in _obtener_conocimientos_personaje(personaje_id):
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
	for conocimiento_variant in _obtener_conocimientos_personaje(personaje_id):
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
	for conocimiento_variant in _obtener_conocimientos_compartibles(personaje_id, pareja_id):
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
	for candidato_variant in _obtener_npcs_tick():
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
		var distancia_cuadrada := npc.global_position.distance_squared_to(candidato.global_position)
		if distancia_cuadrada > 520.0 * 520.0:
			continue
		var distancia := sqrt(distancia_cuadrada)
		var relacion: Dictionary = _obtener_relacion_cache(id_npc, id_candidato)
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
	var id := _clave_personaje(personaje_id)
	if _cache_sociabilidad.has(id):
		return float(_cache_sociabilidad[id])
	var personalidad: Dictionary = _relationship_system.obtener_personalidad(id)
	var sociabilidad := clampf(float(personalidad.get("sociabilidad", 50.0)), 0.0, 100.0)
	_cache_sociabilidad[id] = sociabilidad
	return sociabilidad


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
	var clave := _clave_dirigida(personaje_id, pareja_id)
	if _cache_motivos_dirigidos.has(clave):
		return (_cache_motivos_dirigidos[clave] as Dictionary).duplicate()
	var id := _clave_personaje(personaje_id)
	var pareja := _clave_personaje(pareja_id)
	var promesas := _obtener_promesas_por_personaje(id)
	var asuntos := _obtener_asuntos_por_personaje(id)
	var resultado := {
		"promesa": bool(promesas.get(pareja, false)),
		"asunto": bool(asuntos.get(pareja, false)),
		"noticia": _hay_noticia_compartible(id, pareja),
		"promesa_consultada": true,
		"asunto_consultado": true,
		"noticia_consultada": true
	}
	_cache_motivos_dirigidos[clave] = resultado
	return resultado.duplicate()


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, _resultado: Dictionary
) -> Dictionary:
	# Los índices por personaje ya consultan todas sus promesas y asuntos
	# pendientes una vez por tick; completar no debe volver a leer GameState.
	return _obtener_motivos_sociales_concretos(personaje_id, pareja_id)


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	var motivos := _obtener_motivos_sociales_concretos(personaje_id, pareja_id)
	return (
		bool(motivos.get("promesa", false))
		or bool(motivos.get("asunto", false))
		or bool(motivos.get("noticia", false))
	)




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
	var id := _clave_personaje(personaje_id)
	var pareja := _clave_personaje(pareja_id)
	var fecha_referencia := fecha_actual if not fecha_actual.strip_edges().is_empty() else _obtener_fecha_tick()
	var clave := _clave_dirigida(id, pareja) + "|" + fecha_referencia
	var clave_indice_personaje := id + "|" + fecha_referencia
	if _cache_influencia_pareja.has(clave):
		return float(_cache_influencia_pareja[clave])
	if not _cache_influencias_por_personaje.has(clave_indice_personaje):
		var recuerdos: Array = _cache_recuerdos_por_personaje.get(id, [])
		if not _cache_recuerdos_por_personaje.has(id):
			recuerdos = _relationship_system.obtener_recuerdos(id)
			_cache_recuerdos_por_personaje[id] = recuerdos
		var influencias: Dictionary = {}
		var conteos: Dictionary = {}
		for indice in range(recuerdos.size() - 1, -1, -1):
			var recuerdo_variant: Variant = recuerdos[indice]
			if not recuerdo_variant is Dictionary:
				continue
			var recuerdo := recuerdo_variant as Dictionary
			if str(recuerdo.get("tipo", "")) != "experiencia_npc":
				continue
			var destino := _clave_personaje(str(recuerdo.get("con_personaje", "")))
			if destino.is_empty():
				continue
			var consideradas := int(conteos.get(destino, 0))
			if consideradas >= 6:
				continue
			var resultado := clampf(float(recuerdo.get("resultado", 0.0)), -1.0, 1.0)
			var importancia := clampf(float(recuerdo.get("importancia", 1.0)) / 3.0, 0.25, 1.0)
			var antiguedad := _calcular_antiguedad_recuerdo_dias(
				str(recuerdo.get("momento", "")),
				fecha_referencia
			)
			var vigencia := 1.0 / (1.0 + antiguedad / 14.0)
			var acumulada := float(influencias.get(destino, 0.0))
			acumulada += resultado * importancia * vigencia * pow(0.65, float(consideradas)) * 5.0
			influencias[destino] = acumulada
			conteos[destino] = consideradas + 1
		_cache_influencias_por_personaje[clave_indice_personaje] = influencias
	var influencias_personaje: Dictionary = _cache_influencias_por_personaje.get(clave_indice_personaje, {})
	var influencia := clampf(float(influencias_personaje.get(pareja, 0.0)), -15.0, 15.0)
	_cache_influencia_pareja[clave] = influencia
	return influencia

func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	var fecha_recuerdo := _convertir_fecha_mundo_a_unix(momento)
	var fecha_referencia := _convertir_fecha_mundo_a_unix(fecha_actual)
	if fecha_recuerdo < 0.0 or fecha_referencia < 0.0:
		return 0.0
	return maxf(0.0, (fecha_referencia - fecha_recuerdo) / 86400.0)


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	var clave := fecha.strip_edges()
	if _cache_fechas_unix.has(clave):
		return float(_cache_fechas_unix[clave])
	var partes := clave.split(":")
	if partes.size() != 3:
		_cache_fechas_unix[clave] = -1.0
		return -1.0
	var anio := int(partes[0])
	var mes := int(partes[1])
	var dia := int(partes[2])
	if anio < 1 or mes < 1 or mes > 12 or dia < 1 or dia > 31:
		_cache_fechas_unix[clave] = -1.0
		return -1.0
	var fecha_dict := {
		"year": anio,
		"month": mes,
		"day": dia,
		"hour": 12,
		"minute": 0,
		"second": 0
	}
	var timestamp := float(Time.get_unix_time_from_datetime_dict(fecha_dict))
	_cache_fechas_unix[clave] = timestamp
	return timestamp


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
			"momento": _obtener_fecha_tick()
		})


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	if not is_instance_valid(_relationship_system):
		return false
	var origen := _clave_personaje(personaje_id)
	var destino := _clave_personaje(pareja_id)
	var clave := _clave_dirigida(origen, destino)
	if _cache_noticias_dirigidas.has(clave):
		return bool(_cache_noticias_dirigidas[clave])
	if origen.is_empty() or destino.is_empty() or origen == destino:
		_cache_noticias_dirigidas[clave] = false
		return false
	var conocidas_destino: Dictionary = {}
	for conocimiento_variant in _obtener_conocimientos_personaje(destino):
		if not conocimiento_variant is Dictionary:
			continue
		var clave_destino := str((conocimiento_variant as Dictionary).get("clave", "")).strip_edges()
		if not clave_destino.is_empty():
			conocidas_destino[clave_destino] = true
	var encontrada := false
	for conocimiento_variant in _obtener_conocimientos_personaje(origen):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		var clave_origen := str(conocimiento.get("clave", "")).strip_edges()
		if clave_origen.is_empty() or bool(conocidas_destino.get(clave_origen, false)):
			continue
		if _conocimiento_es_compartible_con_cache(origen, destino, conocimiento):
			encontrada = true
			break
	_cache_noticias_dirigidas[clave] = encontrada
	return encontrada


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
		var ruta_variant: Variant = _crear_ruta.call(npc.global_position, punto)
		var ruta: PackedVector2Array = ruta_variant if ruta_variant is PackedVector2Array else PackedVector2Array()
		if not ruta.is_empty():
			return punto
	return Vector2(INF, INF)


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var buscado := _clave_personaje(personaje_id)
	if buscado.is_empty():
		return null
	if _tick_iniciado:
		var indexado: Variant = _npcs_por_id.get(buscado, null)
		if indexado is Creature and _npc_en_arbol.call(indexado):
			return indexado as Creature
		return null
	for candidato_variant in _obtener_npcs_tick():
		if candidato_variant is Creature and _npc_en_arbol.call(candidato_variant):
			var candidato := candidato_variant as Creature
			if _clave_personaje(candidato.get_personaje_game_id()) == buscado:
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
		_invalidar_cache_pareja(personaje_id, pareja_id)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	liberar_reserva(npc, pareja_id)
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
	liberar_reserva(npc, pareja_id)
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