extends Node
class_name CreatureMovement

var creature: CharacterBody2D = null

var move_speed: float = 20.0
var min_move_time: float = 1.0
var max_move_time: float = 3.0

var limites_chunk: Rect2 = Rect2()

var _move_direction: Vector2 = Vector2.ZERO
var _move_timer: float = 0.0

var _usar_direccion_externa: bool = false
var _direccion_externa: Vector2 = Vector2.ZERO
var _control_rutina: bool = false
var _pausado_temporalmente: bool = false
var _ruta_rutina: PackedVector2Array = PackedVector2Array()
var _indice_ruta_rutina: int = 0
var _rutina_completada: bool = false

# Seguro local contra bloqueos: registra el progreso y busca un desvío estable cuando
# otro habitante, una esquina o una entrada impiden avanzar.
var _ultima_posicion_seguro: Vector2 = Vector2.ZERO
var _seguro_inicializado: bool = false
var _direccion_base_atasco: Vector2 = Vector2.ZERO
var _direccion_desvio_atasco: Vector2 = Vector2.ZERO
var _tiempo_sin_progreso: float = 0.0
var _lado_desvio: float = 1.0

var _rng := RandomNumberGenerator.new()

const DISTANCIA_SEPARACION_NPC := 34.0
const DISTANCIA_CEDER_PASO_NPC := 27.0
const FACTOR_PROGRESO_NPC := 0.25
const TIEMPO_REACCION_ATASCO_NPC := 0.8
const TIEMPO_BLOQUEO_LIDER_PUERTA_MS := 2500
const DURACION_PRIORIDAD_PUERTA_MS := 4000
const COOLDOWN_SEGUIDOR_PUERTA_MS := 7000
const DISTANCIA_MAXIMA_FILA_PUERTA := 96.0
const DISTANCIA_PRUEBA_DESVIO_NPC := 8.0
# Las rutinas aceleran y giran progresivamente; el desplazamiento por waypoints
# no debe cambiar de rumbo como si el personaje se teletransportara entre ejes.
const ACELERACION_RUTINA := 110.0
const DISTANCIA_FRENADO_RUTINA := 36.0
const VELOCIDAD_MINIMA_APROXIMACION := 0.22


func configurar(
	nueva_criatura: CharacterBody2D,
	nueva_velocidad: float,
	nuevo_min_move_time: float,
	nuevo_max_move_time: float,
	semilla: int
) -> void:
	creature = nueva_criatura

	move_speed = maxf(nueva_velocidad, 0.0)
	min_move_time = maxf(nuevo_min_move_time, 0.0)
	max_move_time = maxf(nuevo_max_move_time, min_move_time)

	_rng.seed = semilla

	_move_timer = 0.0
	_move_direction = Vector2.ZERO
	_control_rutina = false
	_pausado_temporalmente = false
	_ruta_rutina.clear()
	_indice_ruta_rutina = 0
	_rutina_completada = false
	_ultima_posicion_seguro = nueva_criatura.global_position if is_instance_valid(nueva_criatura) else Vector2.ZERO
	_seguro_inicializado = is_instance_valid(nueva_criatura)
	_direccion_base_atasco = Vector2.ZERO
	_direccion_desvio_atasco = Vector2.ZERO
	_tiempo_sin_progreso = 0.0
	_lado_desvio = -1.0 if posmod(semilla, 2) == 0 else 1.0


func configurar_chunk(nuevos_limites: Rect2) -> void:
	limites_chunk = nuevos_limites


func procesar(delta: float) -> void:
	if creature == null:
		return

	if not is_instance_valid(creature):
		return

	# Una conversación pausa el desplazamiento sin borrar la ruta ni cambiar
	# el modo de control que tenía el NPC antes de hablar.
	if _pausado_temporalmente:
		creature.velocity = Vector2.ZERO
		_reiniciar_seguro_atasco()
		return

	# Las rutinas de NPC usan rutas calculadas sobre la geometría estática.
	# Este control tiene prioridad sobre la movilidad autónoma de criaturas.
	if _control_rutina:
		_procesar_ruta_rutina(delta)
		return

	# Supabase es la fuente canónica: una criatura configurada como inmóvil
	# no puede desplazarse por la patrulla autónoma ni por órdenes de la IA.
	# Se comprueban ambas formas de expresar la restricción para tolerar
	# snapshots antiguos que solo contengan una de las claves.
	if creature is Creature and not (creature as Creature).tiene_movimiento_autonomo_permitido():
		detener()
		_move_timer = maxf(_move_timer, 0.1)
		return

	_move_timer -= delta

	if not _usar_direccion_externa and _move_timer <= 0.0:
		_elegir_movimiento()

	var direccion_objetivo: Vector2 = (
		_direccion_externa
		if _usar_direccion_externa
		else _move_direction
	)

	# El movimiento autónomo no cambia de dirección bruscamente cada vez
	# que termina un ciclo de pensamiento. Se aproxima gradualmente al
	# rumbo elegido para que la criatura se desplace de forma orgánica.
	var direccion_actual := Vector2.ZERO
	if move_speed > 0.0:
		direccion_actual = creature.velocity / move_speed

	if direccion_objetivo.length_squared() <= 0.001:
		direccion_actual = direccion_actual.move_toward(
			Vector2.ZERO,
			maxf(delta * 3.5, 0.0)
		)
	else:
		direccion_actual = direccion_actual.move_toward(
			direccion_objetivo,
			maxf(delta * 2.8, 0.0)
		)

	if direccion_actual.length_squared() > 0.001:
		direccion_actual = _direccion_evitar_superposicion_npcs(direccion_actual)
		direccion_actual = _aplicar_seguro_atasco(direccion_actual, delta)
	else:
		_reiniciar_seguro_atasco()
	creature.velocity = direccion_actual * move_speed
	creature.move_and_slide()

	_mantener_en_chunk()


func pausar_temporalmente() -> void:
	_pausado_temporalmente = true
	if creature != null and is_instance_valid(creature):
		creature.velocity = Vector2.ZERO


func reanudar_temporalmente() -> void:
	_pausado_temporalmente = false


func rutina_terminada() -> bool:
	return _control_rutina and _rutina_completada


func rutina_en_ejecucion() -> bool:
	return _control_rutina and not _rutina_completada and _indice_ruta_rutina < _ruta_rutina.size()


## Indica si la parte pendiente de una ruta pasa por celdas cuya transitabilidad cambió.
## Los waypoints de AStar coinciden con los centros de celda de la malla.
func rutina_ruta_afectada_por_celdas(celdas_modificadas: Array[Vector2]) -> bool:
	if not rutina_en_ejecucion() or celdas_modificadas.is_empty():
		return false
	var inicio_segmento := creature.global_position
	const RADIO_CELDA_RUTA := 23.0
	for indice in range(_indice_ruta_rutina, _ruta_rutina.size()):
		var fin_segmento := _ruta_rutina[indice]
		for centro_celda in celdas_modificadas:
			var punto_cercano := Geometry2D.get_closest_point_to_segment(
				centro_celda,
				inicio_segmento,
				fin_segmento
			)
			if punto_cercano.distance_squared_to(centro_celda) <= RADIO_CELDA_RUTA * RADIO_CELDA_RUTA:
				return true
		inicio_segmento = fin_segmento
	return false


func establecer_ruta(ruta: PackedVector2Array) -> void:
	_control_rutina = true
	_ruta_rutina = ruta
	_indice_ruta_rutina = 0
	_rutina_completada = false
	if creature == null or not is_instance_valid(creature):
		return
	_limpiar_cesion_paso()
	_limpiar_prioridad_puerta()

	# Una orden de rutina debe reactivar el cuerpo que ejecuta
	# Creature._physics_process(); desactivar sólo el nodo hijo de movimiento
	# no basta si el NPC fue pausado por otro sistema.
	creature.set_process(true)
	creature.set_physics_process(true)
	while _indice_ruta_rutina < _ruta_rutina.size() and creature.global_position.distance_to(_ruta_rutina[_indice_ruta_rutina]) <= 7.0:
		_indice_ruta_rutina += 1
	if _indice_ruta_rutina >= _ruta_rutina.size():
		_rutina_completada = true
		creature.velocity = Vector2.ZERO


func detener_por_rutina() -> void:
	_control_rutina = true
	_reiniciar_seguro_atasco()
	_ruta_rutina.clear()
	_indice_ruta_rutina = 0
	_rutina_completada = false
	_move_direction = Vector2.ZERO
	_direccion_externa = Vector2.ZERO
	if creature != null and is_instance_valid(creature):
		_limpiar_cesion_paso()
		_limpiar_prioridad_puerta()
		creature.velocity = Vector2.ZERO


func _procesar_ruta_rutina(delta: float) -> void:
	if creature == null or not is_instance_valid(creature):
		return
	if _indice_ruta_rutina >= _ruta_rutina.size() or move_speed <= 0.0:
		_rutina_completada = _indice_ruta_rutina >= _ruta_rutina.size()
		creature.velocity = Vector2.ZERO
		return

	var destino := _ruta_rutina[_indice_ruta_rutina]
	if creature.global_position.distance_to(destino) <= 7.0:
		_indice_ruta_rutina += 1
		if _indice_ruta_rutina >= _ruta_rutina.size():
			_rutina_completada = true
			creature.velocity = Vector2.ZERO
			return
		destino = _ruta_rutina[_indice_ruta_rutina]

	var distancia_destino := creature.global_position.distance_to(destino)
	var direccion := creature.global_position.direction_to(destino)
	direccion = _direccion_evitar_superposicion_npcs(direccion)
	if direccion.length_squared() > 0.001:
		creature.remove_meta("rutina_cediendo_paso")
		creature.remove_meta("rutina_cediendo_paso_desde_ms")
	direccion = _aplicar_seguro_atasco(direccion, delta)
	var velocidad_objetivo := direccion * move_speed
	var es_ultimo_punto := _indice_ruta_rutina >= _ruta_rutina.size() - 1
	if es_ultimo_punto:
		# Reducir la marcha sólo al final del recorrido, no en cada celda de
		# AStar, para evitar que el NPC parezca caminar a tirones.
		var factor_frenado := clampf(
			distancia_destino / DISTANCIA_FRENADO_RUTINA,
			VELOCIDAD_MINIMA_APROXIMACION,
			1.0
		)
		velocidad_objetivo *= factor_frenado
	creature.velocity = creature.velocity.move_toward(
		velocidad_objetivo,
		ACELERACION_RUTINA * maxf(delta, 0.0)
	)
	creature.move_and_slide()


## Evita que dos habitantes sigan exactamente el mismo punto o se atraviesen.
## Si alguien está delante, el NPC cede lateralmente en vez de empujarlo.
## Sólo afecta a NPC de Torres; criaturas y jugadores conservan su movimiento.
func _direccion_evitar_superposicion_npcs(direccion: Vector2) -> Vector2:
	if (
		direccion.length_squared() <= 0.001
		or not creature is Creature
		or not (creature as Creature).is_in_group("torres_game_npc")
	):
		return direccion

	var npc_actual := creature as Creature
	var direccion_normalizada := direccion.normalized()
	var npc_actual_id := npc_actual.get_instance_id()
	var distancia_separacion_cuadrada := DISTANCIA_SEPARACION_NPC * DISTANCIA_SEPARACION_NPC
	var distancia_ceder_paso_cuadrada := DISTANCIA_CEDER_PASO_NPC * DISTANCIA_CEDER_PASO_NPC
	var desvio_lateral := Vector2.ZERO
	var repulsion := Vector2.ZERO
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if (
			not nodo is Creature
			or nodo == npc_actual
			or not is_instance_valid(nodo)
			or nodo.is_queued_for_deletion()
			or not (nodo as Creature).visible
			or bool((nodo as Creature).get_meta("rutina_en_edificio", false))
		):
			continue
		var otro := nodo as Creature
		if not otro.is_alive or otro.get_parent() != npc_actual.get_parent():
			continue
		# Quienes van al mismo edificio comparten el acceso, pero no deben
		# llegar simultáneamente al mismo punto y solaparse en el umbral.
		# El NPC más próximo a la puerta conserva el paso; el otro espera.
		if _comparten_entrada_destino(npc_actual, otro):
			if not otro.visible or bool(otro.get_meta("rutina_en_edificio", false)):
				continue
			# Una prioridad de recuperación activa permite que sólo un seguidor
			# adelante al habitante bloqueado. Los demás mantienen su turno.
			if _npc_debe_ceder_puerta(npc_actual, otro):
				_marcar_cesion_paso(npc_actual)
				return Vector2.ZERO
			if _npc_tiene_prioridad_puerta(npc_actual, otro):
				continue
			var destino_actual_variant: Variant = npc_actual.get_meta("rutina_destino_global", null)
			var destino_otro_variant: Variant = otro.get_meta("rutina_destino_global", null)
			if destino_actual_variant is Vector2 and destino_otro_variant is Vector2:
				var distancia_actual_puerta := npc_actual.global_position.distance_squared_to(destino_actual_variant)
				var distancia_otro_puerta := otro.global_position.distance_squared_to(destino_otro_variant)
				if distancia_otro_puerta + 144.0 < distancia_actual_puerta:
					if _solicitar_prioridad_puerta(npc_actual, otro):
						continue
					_marcar_cesion_paso(npc_actual)
					return Vector2.ZERO
				if distancia_actual_puerta + 144.0 < distancia_otro_puerta:
					continue
			# Si están prácticamente a la misma distancia, desempatar por ID.
			if npc_actual_id > otro.get_instance_id():
				_marcar_cesion_paso(npc_actual)
				return Vector2.ZERO
			continue

		var diferencia := npc_actual.global_position - otro.global_position
		var distancia_cuadrada := diferencia.length_squared()
		# La mayoría de habitantes están fuera del radio de interacción.
		# Comparar distancias al cuadrado evita calcular una raíz por cada NPC.
		if distancia_cuadrada >= distancia_separacion_cuadrada:
			continue

		var distancia := sqrt(distancia_cuadrada)
		var alejamiento := Vector2.RIGHT
		if distancia > 0.01:
			alejamiento = diferencia / distancia
		else:
			# Posiciones idénticas: cada NPC obtiene un lado estable y opuesto.
			alejamiento = Vector2.RIGHT if npc_actual_id < otro.get_instance_id() else Vector2.LEFT

		var hacia_otro := -alejamiento
		var esta_delante := direccion_normalizada.dot(hacia_otro) > 0.25
		var otro_se_acerca := (
			otro.velocity.length_squared() > 4.0
			and otro.velocity.normalized().dot(alejamiento) > 0.25
		)
		if esta_delante and otro_se_acerca:
			# Dos NPC que se aproximan no deben corregir su rumbo a la vez:
			# el de menor ID conserva la trayectoria y el otro espera. Cuando
			# se separan, la prioridad desaparece y ambos continúan normalmente.
			if npc_actual_id > otro.get_instance_id():
				return Vector2.ZERO
			continue

		var peso := clampf((DISTANCIA_SEPARACION_NPC - distancia) / DISTANCIA_SEPARACION_NPC, 0.0, 1.0)
		repulsion += alejamiento * peso

		# Un NPC quieto o que viene de frente no debe convertirse en una pared.
		# Se cede por un costado, con lados opuestos según el ID para evitar
		# que ambos intenten rodearse por el mismo sitio.
		if esta_delante and distancia_cuadrada < distancia_ceder_paso_cuadrada:
			var prioridad_lateral := -1.0 if npc_actual_id < otro.get_instance_id() else 1.0
			var lado := direccion_normalizada.orthogonal() * prioridad_lateral
			var intensidad := clampf((DISTANCIA_CEDER_PASO_NPC - distancia) / 12.0, 0.0, 1.0)
			desvio_lateral += lado * intensidad

	if desvio_lateral.length_squared() > 0.001:
		var lateral := desvio_lateral.normalized()
		var cercania := clampf(desvio_lateral.length(), 0.0, 1.0)
		return (direccion_normalizada * (1.0 - cercania) + lateral * cercania).normalized()

	if repulsion.length_squared() <= 0.001:
		return direccion
	return (direccion + repulsion.normalized() * 1.2).normalized()


func _npc_lider_puerta_bloqueado(npc: Creature) -> bool:
	if not is_instance_valid(npc) or not bool(npc.get_meta("rutina_en_transito", false)):
		return false
	if (
		bool(npc.get_meta("conversacion_npc_bloqueada", false))
		or bool(npc.get_meta("dialogo_rutina_pausada", false))
		or bool(npc.get_meta("_conversacion_ambiental_activa", false))
		or bool(npc.get_meta("cinematica_npc_activa", false))
	):
		return false
	var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", 0))
	return npc.has_meta("rutina_ultimo_progreso_ms") and Time.get_ticks_msec() - ultimo_progreso_ms >= TIEMPO_BLOQUEO_LIDER_PUERTA_MS


func _solicitar_prioridad_puerta(seguidor: Creature, lider: Creature) -> bool:
	if not _npc_lider_puerta_bloqueado(lider):
		return false
	var ahora_ms := Time.get_ticks_msec()
	var bloqueo_hasta_ms := int(lider.get_meta("rutina_puerta_solicitante_hasta_ms", 0))
	var solicitante_id := int(lider.get_meta("rutina_puerta_solicitante_id", -1))
	if bloqueo_hasta_ms > ahora_ms:
		return solicitante_id == seguidor.get_instance_id()
	_procesar_prioridad_puerta_vencida(lider, ahora_ms)
	var siguiente := _obtener_siguiente_en_fila(lider)
	if siguiente == null:
		return false
	var siguiente_id := siguiente.get_instance_id()
	var prioridad_hasta_ms := ahora_ms + DURACION_PRIORIDAD_PUERTA_MS
	lider.set_meta("rutina_puerta_solicitante_id", siguiente_id)
	lider.set_meta("rutina_puerta_solicitante_hasta_ms", prioridad_hasta_ms)
	lider.set_meta("rutina_puerta_solicitante_posicion", siguiente.global_position)
	lider.set_meta("rutina_puerta_solicitante_progreso_ms", int(siguiente.get_meta("rutina_ultimo_progreso_ms", 0)))
	lider.set_meta("rutina_puerta_solicitante_destino", str(lider.get_meta("rutina_edificio_objetivo", "")))
	lider.set_meta("rutina_puerta_ceder_a_id", siguiente_id)
	lider.set_meta("rutina_puerta_ceder_hasta_ms", prioridad_hasta_ms)
	siguiente.set_meta("rutina_puerta_prioridad_hasta_ms", prioridad_hasta_ms)
	return siguiente == seguidor


func _procesar_prioridad_puerta_vencida(lider: Creature, ahora_ms: int) -> void:
	if not is_instance_valid(lider):
		return
	var vencimiento_ms := int(lider.get_meta("rutina_puerta_solicitante_hasta_ms", 0))
	if vencimiento_ms <= 0 or vencimiento_ms > ahora_ms:
		return
	var solicitante_id := int(lider.get_meta("rutina_puerta_solicitante_id", -1))
	var destino_puerta := str(lider.get_meta("rutina_puerta_solicitante_destino", ""))
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if not nodo is Creature or nodo.get_instance_id() != solicitante_id:
			continue
		var solicitante := nodo as Creature
		var posicion_inicial_variant: Variant = lider.get_meta("rutina_puerta_solicitante_posicion", null)
		var progreso_inicial := int(lider.get_meta("rutina_puerta_solicitante_progreso_ms", -1))
		var progreso_actual := int(solicitante.get_meta("rutina_ultimo_progreso_ms", -1))
		var sigue_en_esa_puerta := (
			solicitante.visible
			and solicitante.is_alive
			and bool(solicitante.get_meta("rutina_en_transito", false))
			and str(solicitante.get_meta("rutina_edificio_objetivo", "")) == destino_puerta
		)
		var no_progreso := (
			posicion_inicial_variant is Vector2
			and solicitante.global_position.distance_to(posicion_inicial_variant) < 8.0
			and progreso_actual <= progreso_inicial
		)
		if sigue_en_esa_puerta and no_progreso:
			solicitante.set_meta("rutina_puerta_fallo_destino", destino_puerta)
			solicitante.set_meta("rutina_puerta_fallo_hasta_ms", ahora_ms + COOLDOWN_SEGUIDOR_PUERTA_MS)
		break
	for clave in [
		"rutina_puerta_solicitante_id",
		"rutina_puerta_solicitante_hasta_ms",
		"rutina_puerta_solicitante_posicion",
		"rutina_puerta_solicitante_progreso_ms",
		"rutina_puerta_solicitante_destino",
		"rutina_puerta_ceder_a_id",
		"rutina_puerta_ceder_hasta_ms"
	]:
		lider.remove_meta(clave)


func _obtener_siguiente_en_fila(lider: Creature) -> Creature:
	if not is_instance_valid(lider):
		return null
	var mejor: Creature = null
	var mejor_distancia := INF
	var mejor_id := 0
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if (
			not nodo is Creature
			or nodo == lider
			or not is_instance_valid(nodo)
			or nodo.is_queued_for_deletion()
		):
			continue
		var candidato := nodo as Creature
		var ahora_ms := Time.get_ticks_msec()
		var destino_puerta := str(lider.get_meta("rutina_edificio_objetivo", ""))
		var en_cooldown_puerta := (
			str(candidato.get_meta("rutina_puerta_fallo_destino", "")) == destino_puerta
			and int(candidato.get_meta("rutina_puerta_fallo_hasta_ms", 0)) > ahora_ms
		)
		var esta_cerca_de_la_fila := (
			candidato.global_position.distance_squared_to(lider.global_position)
			<= DISTANCIA_MAXIMA_FILA_PUERTA * DISTANCIA_MAXIMA_FILA_PUERTA
		)
		if (
			not esta_cerca_de_la_fila
			or not candidato.visible
			or not candidato.is_alive
			or candidato.get_parent() != lider.get_parent()
			or not _comparten_entrada_destino(candidato, lider)
			or int(candidato.get_meta("rutina_puerta_prioridad_hasta_ms", 0)) > ahora_ms
			or en_cooldown_puerta
		):
			continue
		var destino_variant: Variant = candidato.get_meta("rutina_destino_global", null)
		if not destino_variant is Vector2:
			continue
		var distancia := candidato.global_position.distance_squared_to(destino_variant)
		var candidato_id := candidato.get_instance_id()
		if distancia < mejor_distancia or (is_equal_approx(distancia, mejor_distancia) and (mejor == null or candidato_id < mejor_id)):
			mejor = candidato
			mejor_distancia = distancia
			mejor_id = candidato_id
	return mejor


func _npc_tiene_prioridad_puerta(npc: Creature, otro: Creature) -> bool:
	var ahora_ms := Time.get_ticks_msec()
	return (
		int(npc.get_meta("rutina_puerta_prioridad_hasta_ms", 0)) > ahora_ms
		and int(otro.get_meta("rutina_puerta_ceder_a_id", -1)) == npc.get_instance_id()
		and int(otro.get_meta("rutina_puerta_ceder_hasta_ms", 0)) > ahora_ms
	)


func _npc_debe_ceder_puerta(npc: Creature, otro: Creature) -> bool:
	var ahora_ms := Time.get_ticks_msec()
	return (
		int(npc.get_meta("rutina_puerta_ceder_a_id", -1)) == otro.get_instance_id()
		and int(npc.get_meta("rutina_puerta_ceder_hasta_ms", 0)) > ahora_ms
	)


func _limpiar_prioridad_puerta() -> void:
	if not is_instance_valid(creature):
		return
	for clave in [
		"rutina_puerta_prioridad_hasta_ms",
		"rutina_puerta_solicitante_id",
		"rutina_puerta_solicitante_hasta_ms",
		"rutina_puerta_solicitante_posicion",
		"rutina_puerta_solicitante_progreso_ms",
		"rutina_puerta_solicitante_destino",
		"rutina_puerta_ceder_a_id",
		"rutina_puerta_ceder_hasta_ms"
	]:
		creature.remove_meta(clave)


func _limpiar_cesion_paso() -> void:
	if not is_instance_valid(creature):
		return
	creature.remove_meta("rutina_cediendo_paso")
	creature.remove_meta("rutina_cediendo_paso_desde_ms")


func _marcar_cesion_paso(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if not bool(npc.get_meta("rutina_cediendo_paso", false)):
		npc.set_meta("rutina_cediendo_paso_desde_ms", Time.get_ticks_msec())
	npc.set_meta("rutina_cediendo_paso", true)


## Dos NPC que se dirigen al mismo edificio no deben apartarse mutuamente
## durante la aproximación: sus cuerpos no bloquean el paso y ambos pueden
## alcanzar el umbral sin quedar atrapados en un rodeo lateral.
func _comparten_entrada_destino(a: Creature, b: Creature) -> bool:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return false
	if not bool(a.get_meta("rutina_en_transito", false)) or not bool(b.get_meta("rutina_en_transito", false)):
		return false
	if not bool(a.get_meta("rutina_destino_es_edificio", false)) or not bool(b.get_meta("rutina_destino_es_edificio", false)):
		return false
	var destino_a := str(a.get_meta("rutina_edificio_objetivo", "")).strip_edges()
	var destino_b := str(b.get_meta("rutina_edificio_objetivo", "")).strip_edges()
	return not destino_a.is_empty() and destino_a == destino_b


## Si una criatura deja de avanzar, busca un desvío libre y lo mantiene estable.
## Se activa sólo después de detectar falta de progreso, no realiza consultas
## de colisión adicionales en cada frame de movimiento normal.
func _aplicar_seguro_atasco(direccion: Vector2, delta: float) -> Vector2:
	if (
		direccion.length_squared() <= 0.001
		or not creature is Creature
	):
		_reiniciar_seguro_atasco()
		return direccion

	var posicion_actual := creature.global_position
	if not _seguro_inicializado:
		_ultima_posicion_seguro = posicion_actual
		_seguro_inicializado = true
		return direccion

	var avance := posicion_actual.distance_to(_ultima_posicion_seguro)
	_ultima_posicion_seguro = posicion_actual
	# El umbral sigue la velocidad real, no la velocidad máxima configurada.
	# Así el frenado de llegada no se confunde con un atasco.
	var velocidad_observada := maxf(creature.velocity.length(), move_speed * 0.1)
	var umbral_progreso := maxf(
		velocidad_observada * maxf(delta, 0.0) * FACTOR_PROGRESO_NPC,
		0.01
	)
	if avance >= umbral_progreso:
		_tiempo_sin_progreso = 0.0
		_direccion_base_atasco = Vector2.ZERO
		_direccion_desvio_atasco = Vector2.ZERO
		return direccion

	_tiempo_sin_progreso += maxf(delta, 0.0)
	if _tiempo_sin_progreso < TIEMPO_REACCION_ATASCO_NPC:
		_direccion_base_atasco = direccion.normalized()
		return direccion
	if _direccion_base_atasco.length_squared() <= 0.001:
		_direccion_base_atasco = direccion.normalized()

	# Mantener el mismo desvío mientras siga libre evita que dos NPC
	# alternen el rodeo y vibren en el sitio.
	if _direccion_desvio_atasco.length_squared() > 0.001:
		var desplazamiento_desvio := _direccion_desvio_atasco * maxf(DISTANCIA_PRUEBA_DESVIO_NPC, move_speed * 0.25)
		if not _hay_obstaculo_en_desplazamiento(desplazamiento_desvio):
			return _direccion_desvio_atasco
		_direccion_desvio_atasco = Vector2.ZERO

	var rumbo := _direccion_base_atasco.normalized()
	var lateral_preferido := rumbo.orthogonal() * _lado_desvio
	var candidatos: Array[Vector2] = [
		(lateral_preferido + rumbo * 0.25).normalized(),
		(-lateral_preferido + rumbo * 0.25).normalized(),
		rumbo
	]
	for candidato in candidatos:
		var desplazamiento := candidato * maxf(DISTANCIA_PRUEBA_DESVIO_NPC, move_speed * 0.25)
		if not _hay_obstaculo_en_desplazamiento(desplazamiento):
			_direccion_desvio_atasco = candidato
			return candidato

	# Si no hay espacio, detenerse hasta que el personaje que bloquea se aparte.
	return Vector2.ZERO


## Consulta la geometría estática del mundo independientemente de collision_mask
## del cuerpo: Creature y Garumi usan máscara física 0 por diseño.
func _hay_obstaculo_en_desplazamiento(desplazamiento: Vector2) -> bool:
	if not is_instance_valid(creature):
		return true
	var forma := creature.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if forma == null or forma.shape == null or forma.disabled:
		return false
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma.shape
	var transformacion := forma.global_transform
	transformacion.origin += desplazamiento
	consulta.transform = transformacion
	consulta.collision_mask = 1
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false
	consulta.exclude = [creature.get_rid()]
	var espacio := creature.get_world_2d().direct_space_state
	return not espacio.intersect_shape(consulta, 1).is_empty()


func _reiniciar_seguro_atasco() -> void:
	_tiempo_sin_progreso = 0.0
	_direccion_base_atasco = Vector2.ZERO
	_direccion_desvio_atasco = Vector2.ZERO
	if creature != null and is_instance_valid(creature):
		_ultima_posicion_seguro = creature.global_position
		_seguro_inicializado = true

func establecer_direccion(direccion: Vector2) -> void:
	if direccion.length_squared() <= 0.001:
		_direccion_externa = Vector2.ZERO
		return

	_direccion_externa = direccion.normalized()


func tomar_control() -> void:
	_usar_direccion_externa = true


func liberar_control() -> void:
	_usar_direccion_externa = false
	_direccion_externa = Vector2.ZERO


func detener() -> void:
	_control_rutina = false
	_reiniciar_seguro_atasco()
	_ruta_rutina.clear()
	_indice_ruta_rutina = 0
	_rutina_completada = false
	_move_direction = Vector2.ZERO
	_direccion_externa = Vector2.ZERO

	if creature != null and is_instance_valid(creature):
		_limpiar_cesion_paso()
		_limpiar_prioridad_puerta()
		creature.velocity = Vector2.ZERO


func _elegir_movimiento() -> void:
	_move_timer = _rng.randf_range(
		min_move_time,
		max_move_time
	)

	if _rng.randf() < 0.30:
		_move_direction = Vector2.ZERO
		return

	var direccion := Vector2(
		_rng.randf_range(-1.0, 1.0),
		_rng.randf_range(-1.0, 1.0)
	)

	if direccion.length_squared() <= 0.001:
		_move_direction = Vector2.ZERO
		return

	_move_direction = direccion.normalized()


func _mantener_en_chunk() -> void:
	if creature == null:
		return

	if limites_chunk.size.is_zero_approx():
		return

	var limites: Rect2 = limites_chunk.grow(-10.0)

	if limites.has_point(creature.global_position):
		return

	var centro: Vector2 = limites.get_center()

	var direccion: Vector2 = (
		creature.global_position.direction_to(centro)
	)

	if direccion.length_squared() <= 0.001:
		detener()
		return

	_move_direction = direccion
	_move_timer = 1.0
