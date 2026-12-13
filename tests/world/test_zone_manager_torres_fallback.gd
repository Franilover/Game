extends Node

const ZONE_MANAGER_SCRIPT = preload("res://scripts/world/zone_manager.gd")
const TORRES_SCENE_PATH := "res://scenes/world/kingdoms/reino_torres.tscn"


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ZONE_MANAGER_SCRIPT.calcular_puede_volver_aventura_admin(true, true, false, "reino_torres", "reino_torres", true):
		_fail("Una sesión 3D superpuesta no permitió regresar al origen admin.")
		return
	if ZONE_MANAGER_SCRIPT.calcular_puede_volver_aventura_admin(true, true, false, "reino_torres", "reino_torres", false):
		_fail("Un viaje que no cambió de zona ni abrió sesión 3D habilitó un retorno falso.")
		return
	if ZONE_MANAGER_SCRIPT.calcular_puede_volver_aventura_admin(false, true, false, "reino:froslia", "reino_torres", false):
		_fail("Una cuenta sin rol Admin pudo regresar mediante el flujo administrativo.")
		return
	if ZONE_MANAGER_SCRIPT.calcular_puede_volver_aventura_admin(true, true, true, "reino:froslia", "reino_torres", false):
		_fail("El retorno administrativo se habilitó durante otra transición.")
		return

	var manager := ZONE_MANAGER_SCRIPT.new() as Node2D
	add_child(manager)

	# Una ruta inválida no debe retirar la zona que ya está funcionando.
	var zona_previa := Node2D.new()
	manager.add_child(zona_previa)
	manager.set("zona_actual", zona_previa)
	manager.set("tipo_actual", "zona_prueba")
	await manager.call("_cambiar_zona", "res://scenes/world/escena_inexistente.tscn", "zona_rota")
	if not is_instance_valid(zona_previa) or manager.get("zona_actual") != zona_previa:
		_fail("Una transición inválida retiró la zona activa.")
		return
	if bool(manager.get("_transicionando")):
		_fail("Una transición inválida dejó bloqueado el ZoneManager.")
		return
	await manager.call("_cambiar_zona", "", "zona_vacia")
	if not is_instance_valid(zona_previa) or manager.get("zona_actual") != zona_previa:
		_fail("Una ruta vacía retiró la zona activa.")
		return
	if bool(manager.get("_transicionando")):
		_fail("Una ruta vacía dejó bloqueado el ZoneManager.")
		return
	await manager.call("_cambiar_zona", "   ", "zona_espacios")
	if not is_instance_valid(zona_previa) or manager.get("zona_actual") != zona_previa:
		_fail("Una ruta con solo espacios retiró la zona activa.")
		return
	if bool(manager.get("_transicionando")):
		_fail("Una ruta con solo espacios dejó bloqueado el ZoneManager.")
		return
	zona_previa.queue_free()
	manager.set("zona_actual", null)
	manager.set("tipo_actual", "")
	await get_tree().process_frame

	# Simulate a fresh local save with no remote client or catalog. The first
	# boot must enter the bundled Torres scene using only local resources.
	var flags_anteriores := GameState.world_state.flags.duplicate(true)
	GameState.world_state.flags["zona_actual_tipo"] = ""
	GameState.world_state.flags["reino_inicial"] = "torres"
	if is_instance_valid(manager.get("_supabase_client")):
		_fail("El contrato offline debe ejecutarse sin SupabaseClient.")
		return
	await manager.iniciar()
	for _frame in range(5):
		await get_tree().process_frame

	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("Entrar en Torres no cambió el tipo de zona.")
		return
	var zona: Node = manager.obtener_zona_actual()
	if not is_instance_valid(zona):
		_fail("ZoneManager no creó una zona activa.")
		return
	if zona.scene_file_path != TORRES_SCENE_PATH:
		_fail("La zona activa no es la escena fija local de Torres.")
		return
	if zona.get_node_or_null("Casas") == null or zona.get_node_or_null("Edificios") == null:
		_fail("Torres entró, pero faltan sus contenedores principales de construcción.")
		return
	GameState.world_state.flags = flags_anteriores

	print("PASS: a fresh local game starts in Torres without SupabaseClient.")
	get_tree().quit()


func _fail(message: String) -> void:
	push_error("ZoneManager Torres fallback regression: " + message)
	get_tree().quit(1)
