extends Node

const CreatureScene = preload("res://scenes/creatures/creature.tscn")
const NPCScheduleScript = preload("res://scripts/world/npc/npc_schedule_system.gd")
const NPCNavigationScript = preload("res://scripts/world/npc/npc_navigation_system.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var npc_a := CreatureScene.instantiate() as Creature
	var npc_b := CreatureScene.instantiate() as Creature
	if npc_a == null or npc_b == null:
		_fail(["No se pudieron crear los NPC de prueba."])
		return

	npc_a.position = Vector2.ZERO
	npc_b.position = Vector2(18.0, 0.0)
	get_tree().root.add_child(npc_a)
	get_tree().root.add_child(npc_b)
	npc_a.add_to_group("torres_game_npc")
	npc_b.add_to_group("torres_game_npc")
	await get_tree().process_frame

	var movimiento := npc_a.get_node_or_null("CreatureMovement") as CreatureMovement
	var movimiento_b := npc_b.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null or movimiento_b == null:
		_fail(["Los NPC no contienen CreatureMovement."])
		return

	var agenda := NPCScheduleScript.new() as NPCScheduleSystem
	get_tree().root.add_child(agenda)
	var malla_prueba := AStarGrid2D.new()
	malla_prueba.region = Rect2i(Vector2i.ZERO, Vector2i(5, 5))
	malla_prueba.cell_size = Vector2.ONE
	malla_prueba.update()
	malla_prueba.set_point_solid(Vector2i(2, 2), true)
	var celda_cercana := NPCNavigationScript.buscar_celda_transitable_cercana(malla_prueba, Vector2i(2, 2))
	if Vector2(celda_cercana - Vector2i(2, 2)).length_squared() != 1.0:
		errores.append("La búsqueda de celda libre no eligió la alternativa más cercana.")

	var direccion := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	if absf(direccion.y) < 0.2:
		errores.append("Un NPC que encuentra a otro delante no cede lateralmente.")

	# Los NPC fuera del radio de separación no deben alterar el rumbo.
	npc_b.global_position = npc_a.global_position + Vector2(1000.0, 0.0)
	var direccion_lejos := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	if direccion_lejos.distance_to(Vector2.RIGHT) > 0.01:
		errores.append("Un NPC lejano está alterando el rumbo de separación.")

	# Las rutas deben suavizar los giros: un cambio de rumbo no puede invertir
	# la velocidad en un único frame como un movimiento instantáneo.
	npc_b.global_position = npc_a.global_position + Vector2(1000.0, 0.0)
	movimiento.establecer_ruta(PackedVector2Array([npc_a.global_position + Vector2(100.0, 0.0)]))
	npc_a.velocity = Vector2(0.0, movimiento.move_speed)
	movimiento._procesar_ruta_rutina(0.1)
	if npc_a.velocity.x <= 0.0 or npc_a.velocity.y <= 0.0:
		errores.append("El giro de una ruta no conserva inercia ni acelera progresivamente.")
	movimiento.detener_por_rutina()
	# Sólo se invalida una ruta cuando una celda modificada está en sus
	# waypoints pendientes; los cambios alejados no deben interrumpirla.
	var centro_ruta := npc_a.global_position + Vector2(64.0, 0.0)
	movimiento.establecer_ruta(PackedVector2Array([centro_ruta, centro_ruta + Vector2(64.0, 0.0)]))
	if not movimiento.rutina_ruta_afectada_por_celdas([centro_ruta]):
		errores.append("Una ruta no detectó una celda modificada que atraviesa.")
	if movimiento.rutina_ruta_afectada_por_celdas([centro_ruta + Vector2(0.0, 256.0)]):
		errores.append("Una ruta se invalidó por una celda modificada que no atraviesa.")
	movimiento.detener_por_rutina()
	npc_a.global_position = Vector2.ZERO
	npc_b.global_position = Vector2(1000.0, 0.0)

	# El límite es exclusivo: a 34 px exactos no se aplica repulsión.
	npc_b.global_position = npc_a.global_position + Vector2(34.0, 0.0)
	var direccion_limite := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	if direccion_limite.distance_to(Vector2.RIGHT) > 0.01:
		errores.append("La separación se activa fuera del radio definido.")

	npc_b.global_position = npc_a.global_position + Vector2(18.0, 0.0)

	# El planificador no debe separar NPC escribiendo sus posiciones:
	# incluso una corrección corta se percibe como un salto. La cesión de paso
	# se prueba arriba en CreatureMovement, durante el desplazamiento real.
	npc_a.set_physics_process(false)
	npc_b.set_physics_process(false)
	npc_a.velocity = Vector2.ZERO
	npc_b.velocity = Vector2.ZERO
	npc_a.global_position = Vector2(200.0, 200.0)
	npc_b.global_position = Vector2(210.0, 200.0)
	var posicion_a_antes := npc_a.global_position
	var posicion_b_antes := npc_b.global_position
	agenda._separar_npcs_superpuestos()
	if npc_a.global_position != posicion_a_antes or npc_b.global_position != posicion_b_antes:
		errores.append("El planificador teletransportó NPC para corregir una superposición.")
	npc_a.global_position = Vector2.ZERO
	npc_b.global_position = Vector2(18.0, 0.0)

	npc_a.set_meta("rutina_en_transito", true)
	npc_b.set_meta("rutina_en_transito", true)
	npc_a.set_meta("rutina_destino_es_edificio", true)
	npc_b.set_meta("rutina_destino_es_edificio", true)
	npc_a.set_meta("rutina_edificio_objetivo", "panaderia")
	npc_b.set_meta("rutina_edificio_objetivo", "panaderia")
	npc_a.set_meta("rutina_destino_global", Vector2(200.0, 0.0))
	npc_b.set_meta("rutina_destino_global", Vector2(200.0, 0.0))
	var direccion_mismo_edificio := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	var movimiento_mismo_edificio_b := movimiento_b._direccion_evitar_superposicion_npcs(Vector2.LEFT)
	if direccion_mismo_edificio.length_squared() > 0.001:
		errores.append("El NPC que está más lejos de la puerta no esperó su turno.")
	if not bool(npc_a.get_meta("rutina_cediendo_paso", false)):
		errores.append("La espera en la puerta no quedó identificada como cesión temporal.")
	if movimiento_mismo_edificio_b.distance_to(Vector2.LEFT) > 0.01:
		errores.append("El NPC más próximo a la puerta no conservó el paso.")


	# Si el líder deja de avanzar, sólo el siguiente habitante recibe
	# prioridad temporal; el resto de la fila conserva su espera.
	var npc_c := CreatureScene.instantiate() as Creature
	if npc_c == null:
		errores.append("No se pudo crear el tercer NPC para probar la fila.")
	else:
		get_tree().root.add_child(npc_c)
		npc_c.add_to_group("torres_game_npc")
		await get_tree().process_frame
		var movimiento_c := npc_c.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_c == null:
			errores.append("El tercer NPC no contiene CreatureMovement.")
		else:
			npc_a.global_position = Vector2(18.0, 0.0)
			npc_b.global_position = Vector2(-18.0, 0.0)
			npc_c.global_position = Vector2.ZERO
			for npc_fila in [npc_a, npc_b, npc_c]:
				npc_fila.set_meta("rutina_en_transito", true)
				npc_fila.set_meta("rutina_destino_es_edificio", true)
				npc_fila.set_meta("rutina_edificio_objetivo", "panaderia")
				npc_fila.set_meta("rutina_destino_global", Vector2(200.0, 0.0))
				npc_fila.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
			var posicion_b_original := npc_b.global_position
			npc_b.global_position = Vector2(500.0, 0.0)
			if movimiento._obtener_siguiente_en_fila(npc_a) != npc_c:
				errores.append("Un NPC lejano fue considerado parte de la fila de la puerta.")
			npc_b.global_position = posicion_b_original
			npc_a.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec() - 5000)
			var rumbo_segundo := movimiento_b._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
			var rumbo_tercero := movimiento_c._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
			var rumbo_lider := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
			if rumbo_segundo.length_squared() > 0.001:
				errores.append("Un seguidor más alejado recibió prioridad antes que el más próximo.")
			if rumbo_tercero.length_squared() <= 0.001:
				errores.append("El seguidor más próximo no recibió prioridad tras bloquearse el líder.")
			if rumbo_lider.length_squared() > 0.001:
				errores.append("El líder bloqueado no cedió ante la prioridad temporal.")
			# Si el beneficiario tampoco avanza durante su turno, se le aplica
			# un cooldown para que el siguiente habitante pueda intentar pasar.
			var ahora_prueba_ms := Time.get_ticks_msec()
			npc_a.set_meta("rutina_puerta_solicitante_id", npc_c.get_instance_id())
			npc_a.set_meta("rutina_puerta_solicitante_hasta_ms", ahora_prueba_ms - 1)
			npc_c.set_meta("rutina_puerta_prioridad_hasta_ms", ahora_prueba_ms - 1)
			npc_a.set_meta("rutina_puerta_solicitante_posicion", npc_c.global_position)
			npc_a.set_meta("rutina_puerta_solicitante_progreso_ms", int(npc_c.get_meta("rutina_ultimo_progreso_ms", 0)))
			npc_a.set_meta("rutina_puerta_solicitante_destino", "panaderia")
			if not movimiento_c._solicitar_prioridad_puerta(npc_b, npc_a):
				errores.append("La fila no avanzó al siguiente NPC tras fallar el primer beneficiario.")
			if int(npc_c.get_meta("rutina_puerta_fallo_hasta_ms", 0)) <= ahora_prueba_ms:
				errores.append("El seguidor bloqueado no recibió cooldown para esa entrada.")
			movimiento._limpiar_prioridad_puerta()
			movimiento_b._limpiar_prioridad_puerta()
			movimiento._limpiar_cesion_paso()
			movimiento_b._limpiar_cesion_paso()
			npc_c.remove_from_group("torres_game_npc")
			npc_c.queue_free()
			await get_tree().process_frame

	# Un NPC atascado conserva un desvío estable; no cambia de lado
	# repetidamente, lo que antes hacía vibrar el sprite sin avanzar.
	movimiento._seguro_inicializado = true
	movimiento._ultima_posicion_seguro = npc_a.global_position
	movimiento._tiempo_sin_progreso = 1.0
	movimiento._direccion_base_atasco = Vector2.RIGHT
	var desvio_atasco := movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.1)
	var desvio_repetido := movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.1)
	if desvio_atasco.length_squared() <= 0.01 or desvio_repetido.distance_to(desvio_atasco) > 0.01:
		errores.append("El seguro de atasco no mantiene un desvío estable.")

	# El planificador debe detener paseos interiores desde una única transición.
	# Un cambio de edificio invalida también el siguiente horario del paseo.
	movimiento.establecer_ruta(PackedVector2Array([npc_a.global_position + Vector2(100.0, 0.0)]))
	npc_a.set_meta("rutina_paseo_interior_activo", true)
	npc_a.set_meta("rutina_paseo_interior_siguiente", 75)
	npc_a.set_meta("rutina_en_transito", true)
	agenda._detener_paseo_interior(npc_a, true)
	if movimiento.rutina_en_ejecucion() or npc_a.velocity.length_squared() > 0.001:
		errores.append("La limpieza del paseo interior no detuvo el movimiento.")
	if npc_a.has_meta("rutina_paseo_interior_activo") or npc_a.has_meta("rutina_paseo_interior_siguiente") or bool(npc_a.get_meta("rutina_en_transito", true)):
		errores.append("El cambio de edificio dejó metadatos del paseo interior activos.")

	# Una pausa del interior no debe perder el próximo horario ya calculado.
	movimiento.establecer_ruta(PackedVector2Array([npc_a.global_position + Vector2(100.0, 0.0)]))
	npc_a.set_meta("rutina_paseo_interior_activo", true)
	npc_a.set_meta("rutina_paseo_interior_siguiente", 90)
	npc_a.set_meta("rutina_en_transito", true)
	agenda._detener_paseo_interior(npc_a)
	if int(npc_a.get_meta("rutina_paseo_interior_siguiente", -1)) != 90:
		errores.append("La pausa temporal eliminó el siguiente horario del paseo interior.")

	npc_b.set_meta("rutina_edificio_objetivo", "posada")
	npc_a.global_position = Vector2.ZERO
	npc_b.global_position = Vector2(18.0, 0.0)
	# Cuando dos NPC se aproximan, sólo uno debe ceder. El de menor ID
	# conserva su rumbo; el otro frena hasta que el cruce quede despejado.
	npc_a.velocity = Vector2.RIGHT * 20.0
	npc_b.velocity = Vector2.LEFT * 20.0
	var rumbo_prioritario := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	var rumbo_que_cede := movimiento_b._direccion_evitar_superposicion_npcs(Vector2.LEFT)
	if rumbo_prioritario.distance_to(Vector2.RIGHT) > 0.01:
		errores.append("El NPC con prioridad cambió su rumbo durante un cruce.")
	if rumbo_que_cede.length_squared() > 0.001:
		errores.append("Los dos NPC siguen esquivándose a la vez en un cruce.")
	npc_a.velocity = Vector2.ZERO
	npc_b.velocity = Vector2.ZERO

	var direccion_edificios_distintos := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	if absf(direccion_edificios_distintos.y) < 0.2:
		errores.append("NPC con destinos distintos dejaron de ceder el paso.")

	movimiento._ultima_posicion_seguro = npc_a.global_position
	movimiento._tiempo_sin_progreso = 0.0
	var direccion_recuperacion := Vector2.RIGHT
	for _i in range(10):
		direccion_recuperacion = movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.1)
	if absf(direccion_recuperacion.y) <= absf(direccion_recuperacion.x):
		errores.append("El seguro de atasco no activa un rodeo lateral tras perder progreso.")

	# Un NPC que avanza despacio al frenar no debe confundirse con uno atascado.
	movimiento._seguro_inicializado = true
	movimiento._ultima_posicion_seguro = npc_a.global_position
	movimiento._tiempo_sin_progreso = 0.7
	npc_a.velocity = Vector2(4.0, 0.0)
	npc_a.global_position += Vector2(0.2, 0.0)
	movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.1)
	if movimiento._tiempo_sin_progreso > 0.0:
		errores.append("El seguro de atasco interrumpió un avance lento de frenado.")
	npc_a.velocity = Vector2.ZERO

	# La recuperación de atasco también debe servir a criaturas normales,
	# no sólo a los NPC de Torres. Se fuerza un obstáculo delante del cuerpo.
	npc_a.remove_from_group("torres_game_npc")
	var pared := StaticBody2D.new()
	pared.collision_layer = 1
	pared.position = npc_a.global_position + Vector2(24.0, -12.0)
	var forma_pared := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = Vector2(4.0, 80.0)
	forma_pared.shape = rectangulo
	pared.add_child(forma_pared)
	get_tree().root.add_child(pared)
	await get_tree().physics_frame
	movimiento._seguro_inicializado = true
	movimiento._ultima_posicion_seguro = npc_a.global_position
	movimiento._tiempo_sin_progreso = 0.7
	movimiento._direccion_base_atasco = Vector2.RIGHT
	movimiento._direccion_desvio_atasco = Vector2.ZERO
	var desvio_criatura := movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.2)
	if desvio_criatura.length_squared() <= 0.01 or absf(desvio_criatura.y) < 0.2:
		errores.append("Una criatura normal no encontró un desvío al quedar bloqueada por una pared.")
	var desvio_criatura_repetido := movimiento._aplicar_seguro_atasco(Vector2.RIGHT, 0.1)
	if desvio_criatura_repetido.distance_to(desvio_criatura) > 0.01:
		errores.append("La criatura cambió de desvío repetidamente frente al mismo obstáculo.")
	pared.queue_free()
	npc_a.add_to_group("torres_game_npc")
	await get_tree().process_frame

	# Un NPC oculto dentro de un edificio no puede participar en la
	# separación exterior ni desplazar a quienes esperan en la puerta.
	npc_b.set_meta("rutina_en_edificio", true)
	npc_b.visible = false
	if agenda._npc_puede_ajustar_separacion(npc_b):
		errores.append("Un NPC oculto dentro de un edificio sigue participando en la separación exterior.")
	npc_a.set_meta("rutina_edificio_objetivo", "panaderia")
	npc_b.set_meta("rutina_edificio_objetivo", "posada")
	var rumbo_sin_npc_oculto := movimiento._direccion_evitar_superposicion_npcs(Vector2.RIGHT)
	if rumbo_sin_npc_oculto.distance_to(Vector2.RIGHT) > 0.01:
		errores.append("Un NPC oculto en otro edificio sigue desviando a los habitantes del exterior.")

	npc_a.remove_from_group("torres_game_npc")
	npc_b.remove_from_group("torres_game_npc")
	npc_a.queue_free()
	npc_b.queue_free()
	agenda.queue_free()
	await get_tree().process_frame

	if not errores.is_empty():
		_fail(errores)
		return

	print("CreatureMovementNPCSafety: PASS")
	get_tree().quit(0)


func _fail(errores: Array[String]) -> void:
	for error in errores:
		push_error("CreatureMovementNPCSafety: FAIL: " + error)
	get_tree().quit(1)
