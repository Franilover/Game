extends Node

func _ready() -> void:
	call_deferred("_run")


const PlayerScene: PackedScene = preload("res://scenes/characters/player.tscn")


func _run() -> void:
	var errores: Array[String] = []
	_probar_identidad_personaje(errores)
	_probar_costes_inmediatos(errores)
	_probar_distribucion_coste_canalizado(errores)
	_probar_condiciones_y_allowlist(errores)
	_probar_cooldown_persistente(errores)
	await _probar_efectos_temporales(errores)
	await get_tree().process_frame
	_probar_componentes_ui(errores)

	if not errores.is_empty():
		for error in errores:
			push_error("DonesRuntimeContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DonesRuntimeContract: PASS")
	get_tree().quit(0)


func _probar_identidad_personaje(errores: Array[String]) -> void:
	var identidad := str(GameState.call("_generar_uuid_personaje"))
	if not bool(GameState.call("_es_uuid_personaje_valido", identidad)):
		errores.append("GameState no generó un UUID v4 válido para el personaje.")
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	GameState.world_state.flags["personaje"] = {"nombre": "Personaje de prueba"}
	var primera := GameState.obtener_personaje_instancia_id()
	var segunda := GameState.obtener_personaje_instancia_id()
	if primera.is_empty() or primera != segunda:
		errores.append("La identidad del personaje no se mantuvo estable entre lecturas.")
	GameState.world_state.flags = flags_originales


func _probar_costes_inmediatos(errores: Array[String]) -> void:
	if DonesSystem._coste_accion_inmediata({"modelo": "total", "total": 12}) != 12:
		errores.append("El coste total no se interpretó correctamente.")
	if DonesSystem._coste_accion_inmediata({"modelo": "por_pulso", "por_pulso": 4}) != 4:
		errores.append("El coste por pulso no se interpretó correctamente.")
	if DonesSystem._coste_accion_inmediata({"modelo": "hibrido", "inicial": 2, "por_pulso": 3}) != 5:
		errores.append("El coste híbrido no sumó la reserva inicial y el pulso.")


func _probar_distribucion_coste_canalizado(errores: Array[String]) -> void:
	var distribucion: Array[int] = []
	for indice in range(3):
		distribucion.append(DonesSystem._calcular_coste_pulso_total(10, 3, indice))
	var suma := 0
	for coste in distribucion:
		suma += coste
	if distribucion != [4, 3, 3] or suma != 10:
		errores.append("El coste total no se distribuyó de forma exacta entre pulsos.")
	var distribucion_corta: Array[int] = []
	for indice in range(4):
		distribucion_corta.append(DonesSystem._calcular_coste_pulso_total(2, 4, indice))
	if distribucion_corta != [1, 1, 0, 0]:
		errores.append("La distribución no manejó costes menores al número de pulsos.")


func _probar_condiciones_y_allowlist(errores: Array[String]) -> void:
	if DonesSystem._evaluar_condiciones({}, null) != "":
		errores.append("Un conjunto vacío de condiciones debería permitir la ejecución.")
	var efecto_valido: Array[Dictionary] = [{"efecto_clave": "restaurar_eterium", "parametros": {"cantidad": 1}}]
	var don: Dictionary = {"id": "prueba", "comportamiento_especial": ""}
	if not DonesSystem._validar_efectos(efecto_valido, don, null):
		errores.append("El registro base de efectos no reconoció restaurar_eterium.")
	var efecto_desconocido: Array[Dictionary] = [{"efecto_clave": "ejecutar_codigo_remoto"}]
	if DonesSystem._validar_efectos(efecto_desconocido, don, null):
		errores.append("El runtime aceptó un efecto fuera de la allowlist.")


func _probar_cooldown_persistente(errores: Array[String]) -> void:
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	var cooldowns_originales: Dictionary = DonesSystem._cooldowns_fin.duplicate(true)
	var fin := Time.get_unix_time_from_system() + 90.0
	GameState.world_state.flags["dones_runtime"] = {"cooldowns": {"don_prueba": fin}}
	DonesSystem._cooldowns_fin.clear()
	DonesSystem.call("_cargar_cooldowns_locales")
	if DonesSystem.obtener_cooldown_restante("don_prueba") < 85.0:
		errores.append("El cooldown persistido no se restauró desde el guardado.")
	DonesSystem._cooldowns_fin = cooldowns_originales
	GameState.world_state.flags = flags_originales


func _probar_efectos_temporales(errores: Array[String]) -> void:
	var jugador := PlayerScene.instantiate() as Player
	get_tree().root.add_child(jugador)
	await get_tree().process_frame
	DonesSystem.limpiar_efectos_temporales()
	var don := {"id": "don_escudo_prueba"}
	var reemplazar := {"politica": "reemplazar", "max_instancias": 1, "alcance": "objetivo"}
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.5, 60.0, reemplazar):
		errores.append("No se pudo registrar un escudo temporal.")
	if DonesSystem.modificar_danio_recibido(jugador, 10) != 5:
		errores.append("El escudo temporal no redujo el daño recibido.")
	var salud_antes := jugador.health
	var danio_real := jugador.take_damage(10, "prueba_escudo_temporal")
	if danio_real != 5 or salud_antes - jugador.health != 5:
		errores.append("El escudo temporal no se aplicó al daño real del personaje.")
	var apilar := {"politica": "apilar", "max_instancias": 3, "alcance": "objetivo"}
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.2, 60.0, apilar):
		errores.append("No se pudo apilar una segunda instancia.")
	if DonesSystem.modificar_danio_recibido(jugador, 10) != 3:
		errores.append("Las instancias apiladas no combinaron su reducción.")
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.4, 60.0, reemplazar):
		errores.append("No se pudo reemplazar el escudo anterior.")
	if DonesSystem.modificar_danio_recibido(jugador, 10) != 6:
		errores.append("La política reemplazar no sustituyó instancias anteriores.")
	var refrescar := {"politica": "refrescar_duracion", "max_instancias": 1, "alcance": "objetivo"}
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.3, 90.0, refrescar):
		errores.append("No se pudo refrescar la duración del escudo.")
	if DonesSystem.modificar_danio_recibido(jugador, 10) != 7:
		errores.append("La política refrescar_duracion no actualizó el valor.")
	DonesSystem.limpiar_efectos_temporales()
	if DonesSystem.modificar_danio_recibido(jugador, 10) != 10:
		errores.append("Los efectos temporales no se limpiaron correctamente.")

	var otro_jugador := PlayerScene.instantiate() as Player
	get_tree().root.add_child(otro_jugador)
	await get_tree().process_frame
	var configuracion_global := {"politica": "reemplazar", "max_instancias": 1, "alcance": "global"}
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.25, 60.0, configuracion_global):
		errores.append("No se pudo registrar un escudo de alcance global.")
	if DonesSystem.modificar_danio_recibido(otro_jugador, 8) != 6:
		errores.append("El escudo global no afectó a otra entidad.")
	var otra_salud_antes := otro_jugador.health
	var otro_danio_real := otro_jugador.take_damage(8, "prueba_escudo_global")
	if otro_danio_real != 6 or otra_salud_antes - otro_jugador.health != 6:
		errores.append("El escudo global no redujo el daño real de otra entidad.")
	if not DonesSystem._registrar_efecto_temporal(jugador, don, 0.25, 60.0, configuracion_global):
		errores.append("No se pudo preparar el efecto temporal para la prueba de suspensión.")
	DonesSystem._notification(NOTIFICATION_APPLICATION_PAUSED)
	if DonesSystem.modificar_danio_recibido(otro_jugador, 8) != 8:
		errores.append("Los efectos temporales no se limpiaron al suspender la aplicación.")
	DonesSystem.limpiar_efectos_temporales()
	otro_jugador.queue_free()
	jugador.queue_free()
	await get_tree().process_frame


func _probar_componentes_ui(errores: Array[String]) -> void:
	if get_node_or_null("/root/DonesSystem") == null:
		errores.append("El autoload DonesSystem no está registrado.")
	var repository := get_node_or_null("/root/DonesRepository") as DonesRepositoryService
	if repository == null:
		errores.append("El autoload DonesRepository no está registrado.")
	else:
		var auth := get_node_or_null("/root/GarliaAuth") as GarliaAuth
		if auth == null or not auth.session_restore_finished.is_connected(repository._al_session_restore_finished):
			errores.append("DonesRepository no escucha el fin de la restauración de sesión.")
		var system := get_node_or_null("/root/DonesSystem") as DonesSystemService
		if system != null and not repository.catalogo_cargado.is_connected(system._al_catalogo_cargado):
			errores.append("DonesSystem no recibe el catálogo cargado por el repositorio.")
	if get_tree().root.find_child("SelectorDones", true, false) == null:
		errores.append("No se montó el selector de Dones.")
	if get_tree().root.find_child("BarraDones", true, false) == null:
		errores.append("No se montó la barra rápida de tres espacios.")
