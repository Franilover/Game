extends Node

const NPCScheduleScript = preload("res://scripts/world/npc/npc_schedule_system.gd")
const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")
const CreatureScript = preload("res://scripts/creatures/creature.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var posiciones_castillo: Array[Vector2] = ReinoTorresScript.POSICIONES_NPC_CASTILLO_INTERIOR
	var posiciones_normales: Array[Vector2] = ReinoTorresScript.POSICIONES_NPC_INTERIOR
	if posiciones_castillo.size() != 22:
		errores.append("El catálogo del castillo debe conservar sus 22 posiciones base.")
	if posiciones_normales != [
		Vector2(-90.0, 20.0), Vector2(85.0, 20.0),
		Vector2(-10.0, -5.0), Vector2(135.0, 70.0)
	]:
		errores.append("Las posiciones normales de interiores cambiaron.")
	var zona := ReinoTorresScript.new() as Node2D
	var sistema := NPCScheduleScript.new() as NPCScheduleSystem
	sistema._zona = zona
	var npc := CreatureScript.new() as Creature
	npc.collision_layer = 4
	npc.collision_mask = 6
	add_child(npc)
	await get_tree().process_frame

	npc.set_meta("rutina_destino_global", Vector2(100.0, 100.0))
	npc.set_meta("rutina_ultima_posicion_vigilada", Vector2(90.0, 90.0))
	npc.set_meta("rutina_ultimo_progreso_ms", 123)
	npc.set_meta("rutina_ruta_fallida", true)
	npc.set_meta("rutina_ruta_reintento_ms", 456)
	npc.set_meta("rutina_ruta_intentos", 3)
	npc.set_meta("rutina_ruta_reintentos_agotados", true)
	npc.set_meta("rutina_actual", "trabajar")
	npc.set_meta("actividad_actual", "trabajando")
	sistema._marcar_npc_dentro_edificio(npc, "panaderia")
	for clave_obsoleta in [
		"rutina_destino_global", "rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms", "rutina_ruta_fallida",
		"rutina_ruta_reintento_ms", "rutina_ruta_intentos",
		"rutina_ruta_reintentos_agotados"
	]:
		if npc.has_meta(clave_obsoleta):
			errores.append("La entrada al edificio conservó estado exterior obsoleto: " + clave_obsoleta)
	if str(npc.get_meta("rutina_actual", "")) != "trabajar" or str(npc.get_meta("actividad_actual", "")) != "trabajando":
		errores.append("La transición al interior borró la actividad programada.")
	if npc.collision_layer != 0 or npc.collision_mask != 0:
		errores.append("Un NPC oculto dentro del edificio conserva colisión en el exterior.")
	if npc.visible or not bool(npc.get_meta("rutina_en_edificio", false)):
		errores.append("El NPC no quedó marcado como dentro del edificio.")

	# La restauración debe respetar si cada NPC era interactuable antes
	# de ocultar el exterior; visibilidad no implica interacción.
	var npc_no_interactivo := CreatureScript.new() as Creature
	var npc_interactivo := CreatureScript.new() as Creature
	npc_no_interactivo.add_to_group("torres_game_npc")
	npc_interactivo.add_to_group("torres_game_npc")
	npc_interactivo.add_to_group("interactable")
	add_child(npc_no_interactivo)
	add_child(npc_interactivo)
	await get_tree().process_frame
	npc_no_interactivo.remove_from_group("interactable")
	zona.call("_ocultar_npcs_exteriores", [npc_no_interactivo, npc_interactivo])
	if npc_no_interactivo.visible or npc_interactivo.visible:
		errores.append("La entrada al interior no ocultó todos los NPC exteriores.")
	zona.call("_restaurar_npcs_exteriores", [npc_no_interactivo, npc_interactivo])
	if not npc_no_interactivo.visible or npc_no_interactivo.is_in_group("interactable"):
		errores.append("La restauración añadió interacción a un NPC que no la tenía.")
	if not npc_interactivo.visible or not npc_interactivo.is_in_group("interactable"):
		errores.append("La restauración no conservó la interacción original del NPC.")

	# Un NPC creado durante la estancia también debe registrar su estado
	# previo antes de ser ocultado y retirado del grupo interactuable.
	var npc_nuevo := CreatureScript.new() as Creature
	npc_nuevo.add_to_group("torres_game_npc")
	npc_nuevo.add_to_group("interactable")
	add_child(npc_nuevo)
	await get_tree().process_frame
	zona.set("_interior_activo", true)
	zona.call("registrar_npc_materializado", npc_nuevo)
	if npc_nuevo.visible or npc_nuevo.is_in_group("interactable"):
		errores.append("El NPC materializado durante el interior no quedó oculto.")
	# Una segunda notificación no debe sustituir el estado original por
	# el estado temporal (oculto y no interactuable).
	zona.call("registrar_npc_materializado", npc_nuevo)
	zona.call("_restaurar_npcs_exteriores", [npc_nuevo])
	if not npc_nuevo.visible or not npc_nuevo.is_in_group("interactable"):
		errores.append("El registro repetido perdió la interacción original del NPC.")

	# La captura original debe sobrevivir a llamadas repetidas y restaurarse
	# al abandonar el edificio.
	npc.collision_layer = 16
	zona.call("desactivar_colision_npc_exterior", npc)
	zona.call("restaurar_colision_npc", npc)
	if npc.collision_layer != 4 or npc.collision_mask != 6:
		errores.append("La restauración no recuperó las capas/máscaras originales.")

	var forma := CollisionShape2D.new()
	forma.shape = CircleShape2D.new()
	npc.add_child(forma)
	zona.set("_estados_colision_exterior", {forma.get_instance_id(): false})
	forma.disabled = true
	zona.call("_restaurar_formas_colision_npc", npc)
	await get_tree().process_frame
	if forma.disabled:
		errores.append("El NPC no recuperó su forma de colisión al entrar al interior.")

	# Simula el traslado del NPC desde una habitación al contenedor exterior
	# cuando su horario cambia de edificio.
	var contenedor_exterior := Node2D.new()
	var capa_interior := Node2D.new()
	var habitacion := Node2D.new()
	add_child(contenedor_exterior)
	add_child(capa_interior)
	capa_interior.add_child(habitacion)
	zona.set("_contenedor_npcs_exterior", contenedor_exterior)
	zona.set("_capa_interior", capa_interior)
	npc.set_meta("rutina_edificio_id", "panaderia")
	# Simula metadatos incompletos: el flag principal desapareció, pero una
	# reserva interior y el watchdog de la ruta anterior siguen presentes.
	npc.set_meta("rutina_puesto_interior_reservado", Vector2(120.0, 80.0))
	npc.set_meta("rutina_puesto_interior_en_uso", true)
	npc.set_meta("rutina_puesto_interior_inicio_minuto", 510)
	npc.set_meta("rutina_puesto_interior_duracion_minutos", 42)
	npc.set_meta("rutina_puesto_interior_mueble_posicion", Vector2(120.0, 60.0))
	npc.set_meta("rutina_destino_global", Vector2(300.0, 200.0))
	npc.set_meta("rutina_ruta_fallida", true)
	npc.set_meta("rutina_ruta_intentos", 4)
	npc.set_meta("rutina_ruta_reintento_ms", 999999)
	npc.reparent(habitacion, true)
	npc.add_to_group("interactable")
	sistema._salir_de_edificio_para_cambiar_rutina(npc, "panaderia")
	if npc.get_parent() != contenedor_exterior:
		errores.append("El NPC no regresó al contenedor exterior al cambiar de edificio.")
	var entrada_panaderia: Dictionary = zona.call("_obtener_entrada_por_id", "panaderia")
	var posicion_puerta_esperada: Vector2 = zona.to_global(
		entrada_panaderia.get("pos", Vector2.ZERO)
	) + Vector2(0.0, 28.0)
	if npc.global_position.distance_to(posicion_puerta_esperada) > 0.1:
		errores.append("El NPC no reapareció en el umbral exterior de su edificio anterior.")
	if bool(npc.get_meta("rutina_en_edificio", true)) or str(npc.get_meta("rutina_edificio_id", "x")) != "":
		errores.append("La transición no limpió el estado del edificio anterior.")
	for clave_limpieza in [
		"rutina_puesto_interior_reservado", "rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_inicio_minuto", "rutina_puesto_interior_duracion_minutos",
		"rutina_puesto_interior_mueble_posicion", "rutina_paseo_interior_activo",
		"rutina_paseo_interior_actividad", "rutina_destino_global",
		"rutina_ruta_intentos", "rutina_ruta_reintento_ms"
	]:
		if npc.has_meta(clave_limpieza):
			errores.append("La salida del edificio conservó estado obsoleto: %s." % clave_limpieza)
	if bool(npc.get_meta("rutina_en_transito", true)):
		errores.append("La salida del edificio conservó el indicador de tránsito anterior.")
	if npc.visible or npc.is_in_group("interactable"):
		errores.append("El NPC quedó visible o interactuable antes de reanudar su ruta.")
	if npc.collision_layer != 0 or npc.collision_mask != 0:
		errores.append("El NPC recuperó colisiones exteriores antes de salir del interior.")

	# Un NPC puede abandonar su edificio mientras el jugador sigue dentro
	# de otro. Debe permanecer oculto hasta la salida del jugador y entonces
	# recuperar el estado visual, grupo y colisiones que tenía al entrar.
	var npc_cambio_edificio := CreatureScript.new() as Creature
	npc_cambio_edificio.collision_layer = 4
	npc_cambio_edificio.collision_mask = 6
	npc_cambio_edificio.add_to_group("torres_game_npc")
	npc_cambio_edificio.add_to_group("interactable")
	add_child(npc_cambio_edificio)
	await get_tree().process_frame
	zona.call("_guardar_estado_visibilidad_npc", npc_cambio_edificio)
	zona.call("desactivar_colision_npc_exterior", npc_cambio_edificio)
	npc_cambio_edificio.visible = false
	npc_cambio_edificio.remove_from_group("interactable")
	npc_cambio_edificio.set_meta("rutina_en_edificio", true)
	npc_cambio_edificio.set_meta("rutina_edificio_id", "panaderia")
	npc_cambio_edificio.reparent(habitacion, true)
	# Ejecuta la transición real del planificador mientras el jugador sigue
	# dentro: el NPC debe salir de la habitación, pero permanecer oculto.
	sistema._salir_de_edificio_para_cambiar_rutina(npc_cambio_edificio, "panaderia")
	if npc_cambio_edificio.get_parent() != contenedor_exterior:
		errores.append("El cambio de edificio no devolvió el NPC al contenedor exterior.")
	if bool(npc_cambio_edificio.get_meta("rutina_en_edificio", true)) or str(npc_cambio_edificio.get_meta("rutina_edificio_id", "x")) != "":
		errores.append("El cambio de edificio no limpió el estado de su edificio anterior.")
	if npc_cambio_edificio.visible or npc_cambio_edificio.is_in_group("interactable") or npc_cambio_edificio.collision_layer != 0:
		errores.append("El cambio de edificio reactivó al NPC antes de salir del interior.")
	zona.call("_restaurar_npcs_exteriores", [npc_cambio_edificio])
	if not npc_cambio_edificio.visible or not npc_cambio_edificio.is_in_group("interactable"):
		errores.append("El cambio de edificio no restauró visibilidad e interacción al salir.")
	if npc_cambio_edificio.collision_layer != 4 or npc_cambio_edificio.collision_mask != 6:
		errores.append("El cambio de edificio no restauró las colisiones originales al salir.")

	# La salida completa debe devolver varios habitantes de la misma
	# habitación en posiciones separadas, sin activar aún sus colisiones.
	var npcs_colectivos: Array[Creature] = []
	for indice in range(3):
		var npc_colectivo := CreatureScript.new() as Creature
		npc_colectivo.collision_layer = 8
		npc_colectivo.collision_mask = 10
		npc_colectivo.set_meta("rutina_edificio_id", "panaderia")
		npc_colectivo.set_meta("rutina_en_edificio", true)
		npc_colectivo.visible = true
		npc_colectivo.add_to_group("torres_game_npc")
		npc_colectivo.add_to_group("interactable")
		habitacion.add_child(npc_colectivo)
		npcs_colectivos.append(npc_colectivo)
	await get_tree().process_frame
	zona.call("_devolver_npcs_del_interior_al_exterior", npcs_colectivos)
	for indice in range(npcs_colectivos.size()):
		var npc_salida := npcs_colectivos[indice]
		if npc_salida.get_parent() != contenedor_exterior:
			errores.append("La salida completa no devolvió todos los NPCs al contenedor exterior.")
		if npc_salida.visible or npc_salida.is_in_group("interactable"):
			errores.append("La salida completa dejó visible o interactuable a un NPC.")
		if npc_salida.collision_layer != 0 or npc_salida.collision_mask != 0:
			errores.append("La salida completa reactivó prematuramente las colisiones exteriores.")
		if absf(npc_salida.global_position.y - posicion_puerta_esperada.y) > 0.1:
			errores.append("La salida colectiva alteró la distancia de salida respecto al umbral.")
		for otro_indice in range(indice + 1, npcs_colectivos.size()):
			if npc_salida.global_position.distance_to(npcs_colectivos[otro_indice].global_position) < 39.0:
				errores.append("Dos NPCs salieron de la misma puerta ocupando posiciones superpuestas.")
				break

	npc.queue_free()
	for npc_colectivo in npcs_colectivos:
		npc_colectivo.queue_free()

	# Tener un edificio como destino no equivale a haber alcanzado su umbral.
	# Esta misma condición decide qué NPCs puede materializar el interior.
	var npc_en_camino := CreatureScript.new() as Creature
	npc_en_camino.set_meta("rutina_ubicacion", "panaderia")
	npc_en_camino.set_meta("rutina_en_transito", true)
	if ReinoTorresScript.npc_ha_llegado_a_entrada(npc_en_camino, "panaderia"):
		errores.append("Un NPC que sigue en ruta fue confundido con uno que ya llegó.")
	if bool(npc_en_camino.get_meta("rutina_en_edificio", false)):
		errores.append("Un destino programado se registró como llegada física.")

	var npc_llegado := CreatureScript.new() as Creature
	npc_llegado.set_meta("rutina_en_edificio", true)
	npc_llegado.set_meta("rutina_edificio_id", "panaderia")
	if not ReinoTorresScript.npc_ha_llegado_a_entrada(npc_llegado, "panaderia"):
		errores.append("Un NPC que alcanzó el umbral no fue reconocido como llegado.")
	if ReinoTorresScript.npc_ha_llegado_a_entrada(npc_llegado, "forja"):
		errores.append("La llegada a un edificio se aplicó a una puerta distinta.")

	npc_en_camino.free()
	npc_llegado.free()
	npc_no_interactivo.queue_free()
	npc_interactivo.queue_free()
	npc_nuevo.queue_free()
	npc_cambio_edificio.queue_free()
	contenedor_exterior.queue_free()
	capa_interior.queue_free()
	zona.free()
	sistema.free()
	await get_tree().process_frame
	if not errores.is_empty():
		for error in errores:
			push_error("NPCBuildingEntryCollision: FAIL: " + error)
		get_tree().quit(1)
		return
	print("NPCBuildingEntryCollision: PASS")
	get_tree().quit(0)
