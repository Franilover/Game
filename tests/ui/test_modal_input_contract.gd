extends Node

const ROUTER_SCRIPT: Script = preload("res://scripts/core/gameplay_input_router.gd")
const GATE_SCRIPT: Script = preload("res://scripts/core/gameplay_input_gate.gd")
const MENU_MOTION: Script = preload("res://scripts/ui/menu_motion.gd")
var _callback_cierre_ejecutado := false


func _ready() -> void:
	call_deferred("_ejecutar")


func _marcar_callback_cierre() -> void:
	_callback_cierre_ejecutado = true


func _ejecutar() -> void:
	var raiz_cierre := Control.new()
	add_child(raiz_cierre)
	MENU_MOTION.ocultar(null, null, raiz_cierre, Callable(self, "_marcar_callback_cierre"))
	if raiz_cierre.visible or not _callback_cierre_ejecutado:
		_fallar("MenuMotion debe ocultar la raíz y ejecutar el callback aunque el panel ya no exista.")
		return

	var router := ROUTER_SCRIPT.new() as Node
	add_child(router)
	var gate := GATE_SCRIPT.new() as Node
	add_child(gate)
	gate.call("configurar_router", router)
	await get_tree().process_frame

	if bool(gate.call("esta_bloqueado")):
		_fallar("El router no debe bloquear el gameplay sin interfaces modales.")
		return

	var modal := Node.new()
	modal.add_to_group("modal_ui")
	add_child(modal)
	await get_tree().process_frame
	if not bool(gate.call("esta_bloqueado")):
		_fallar("GameplayInputGate debe bloquear el movimiento cuando hay una UI modal.")
		return

	modal.remove_from_group("modal_ui")
	await get_tree().process_frame
	if bool(gate.call("esta_bloqueado")):
		_fallar("Al cerrar la UI modal, el bloqueo debe liberarse.")
		return

	var shop_code := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	var building_code := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var router_code := FileAccess.get_file_as_string("res://scripts/core/gameplay_input_router.gd")
	for referencia in ["_inventory_ui", "_admin_console", "_dialogue_system", "_hud", "_debug_console"]:
		var condicion: String = "is_instance_valid(" + str(referencia) + ")"
		if not router_code.contains(condicion):
			_fallar("GameplayInputRouter debe validar referencias liberadas: " + referencia)
			return
	for sistema in ["_interaction_system", "_combat_system"]:
		if not router_code.contains("is_instance_valid(" + str(sistema) + ")"):
			_fallar("GameplayInputRouter debe validar antes de llamar a " + sistema)
			return

	var consola_admin := Control.new()
	add_child(consola_admin)
	router.call("configurar_bloqueos", null, consola_admin, null, null, null)
	consola_admin.free()
	if bool(router.call("esta_bloqueado")):
		_fallar("Una consola Admin liberada no debe provocar errores ni mantener bloqueada la entrada.")
		return

	var consola_debug := Node.new()
	add_child(consola_debug)
	router.call("configurar_bloqueos", null, null, null, null, consola_debug)
	consola_debug.free()
	if bool(router.call("esta_bloqueado")):
		_fallar("Una consola de depuración liberada no debe mantener bloqueada la entrada.")
		return

	var interaction_code := FileAccess.get_file_as_string("res://scripts/gameplay/interaction/interaction_system.gd")
	for referencia_interaccion in ["player", "inventory", "world_items", "input_gate"]:
		if not interaction_code.contains("is_instance_valid(" + str(referencia_interaccion) + ")"):
			_fallar("InteractionSystem debe validar referencias activas: " + str(referencia_interaccion))
			return
	if not interaction_code.contains("entity_manager = nuevo_entity_manager if is_instance_valid(nuevo_entity_manager) else null"):
		_fallar("InteractionSystem debe sanear EntityManager antes de entregarlo a InteractionController.")
		return

	var interaction_script: Script = load("res://scripts/gameplay/interaction/interaction_system.gd")
	var interaction := interaction_script.new() as Node
	add_child(interaction)
	var interaction_gate := GATE_SCRIPT.new() as Node
	add_child(interaction_gate)
	interaction.call("configurar", null, null, null, interaction_gate, null)
	interaction_gate.free()
	if not bool(interaction.call("_entrada_bloqueada_por_router")):
		_fallar("InteractionSystem debe bloquear la interacción cuando su puerta de entrada ya fue liberada.")
		return
	interaction.call("_process", 0.016)
	router.call("configurar_sistemas", interaction, null)
	interaction.free()
	if bool(router.call("_intentar_iniciar_consumo", "izquierda", "primary_action")):
		_fallar("Una interacción liberada no debe tratarse como contexto activo.")
		return

	var hud_code := FileAccess.get_file_as_string("res://scripts/ui/hud/hud.gd")
	if not hud_code.contains("func _obtener_inventario_activo() -> Node:") or hud_code.contains('get_first_node_in_group("inventory")\n\t\t\tif'):
		_fallar("HUD debe centralizar la búsqueda de inventario y descartar nodos liberados.")
		return
	for referencia_hud in ["mission_manager", "discovery_notice", "location_panel", "location_label", "world_data", "supabase_client", "entity_manager"]:
		if hud_code.contains("if " + referencia_hud + " != null"):
			_fallar("HUD debe validar referencias activas antes de usarlas: " + referencia_hud)
			return

	for referencia_hud_segura in ["discovery_notice", "location_panel", "_inventory_ref"]:
		if hud_code.contains("if " + referencia_hud_segura + " == null:") or hud_code.contains("if " + referencia_hud_segura + " != null"):
			_fallar("HUD debe validar referencias que pueden haberse liberado: " + referencia_hud_segura)
			return
	if hud_code.contains("(_inventory_ref != null and _inventory_ref.esta_abierto())") or hud_code.contains("(_inventory_ref == null or not _inventory_ref.esta_abierto())"):
		_fallar("Los botones del HUD no deben consultar un inventario liberado.")
		return

	var player_code := FileAccess.get_file_as_string("res://scripts/characters/player.gd")
	var dones_code := FileAccess.get_file_as_string("res://scripts/ui/dones/dones_selector.gd")
	var realm_code := FileAccess.get_file_as_string("res://scripts/ui/menus/realm_menu.gd")
	var inventory_code := FileAccess.get_file_as_string("res://scripts/ui/inventory/inventory.gd")
	var pause_code := FileAccess.get_file_as_string("res://scripts/ui/menus/pause_menu.gd")
	for codigo in [shop_code, building_code]:
		if codigo.contains("set_physics_process(false)") or codigo.contains("set_process_input(false)") or codigo.contains("set_process_unhandled_input(false)") or codigo.contains("_jugador_fisica_previa"):
			_fallar("Las ventanas no deben desactivar/restaurar directamente los procesos del jugador.")
			return
		if not codigo.contains('add_to_group("modal_ui")') or not codigo.contains('remove_from_group("modal_ui")'):
			_fallar("Las ventanas deben registrar y retirar su estado modal.")
			return
	if not player_code.contains("func _esta_bloqueado_por_interfaz() -> bool:") or not player_code.contains("return input_gate.esta_bloqueado()") or not player_code.contains("if _esta_bloqueado_por_interfaz():"):
		_fallar("El jugador debe consultar GameplayInputGate como autoridad de bloqueo.")
		return

	var dones_close := dones_code.split("func _cerrar() -> void:", false)[1].split("\n\nfunc _finalizar_cierre()", false)[0]
	var dones_callback := dones_code.split("func _finalizar_cierre() -> void:", false)[1].split("\n\nfunc ", false)[0]
	if not dones_code.contains('MENU_MOTION.ocultar(_panel, null, null, Callable(self, "_finalizar_cierre"))') or dones_close.contains('remove_from_group("modal_ui")') or not dones_callback.contains('remove_from_group("modal_ui")'):
		_fallar("DonesSelector debe conservar modal_ui hasta el callback de salida.")
		return

	var realm_close := realm_code.split("func cerrar() -> void:", false)[1].split("\n\nfunc _finalizar_cierre()", false)[0]
	var realm_callback := realm_code.split("func _finalizar_cierre() -> void:", false)[1].split("\n\nfunc ", false)[0]
	if not realm_code.contains('MENU_MOTION.ocultar(_panel, $Velo, self, Callable(self, "_finalizar_cierre"))') or realm_close.contains('remove_from_group("modal_ui")') or not realm_callback.contains('remove_from_group("modal_ui")'):
		_fallar("RealmMenu debe conservar modal_ui hasta el callback de salida.")
		return

	var building_close := building_code.split("func cerrar_interfaz() -> void:", false)[1].split("\n\nfunc _finalizar_cierre_modal()", false)[0]
	var building_callback := building_code.split("func _finalizar_cierre_modal() -> void:", false)[1].split("\n\nfunc ", false)[0]
	if not building_close.contains('MENU_MOTION.ocultar(_panel, _fondo, null, Callable(self, "_finalizar_cierre_modal"))') or building_close.contains('remove_from_group("modal_ui")') or not building_callback.contains('remove_from_group("modal_ui")') or not building_callback.contains("queue_free()"):
		_fallar("BuildingServiceUI debe retirar modal_ui y liberarse después de la animación.")
		return

	var inventory_close := inventory_code.split("func cerrar() -> void:", false)[1].split("\n\nfunc _finalizar_cierre()", false)[0]
	if not inventory_close.contains("_cerrando = true") or not inventory_close.contains('MENU_MOTION.ocultar($Window, $Dim, self, Callable(self, "_finalizar_cierre"))') or not inventory_code.contains("return _abierto or _cerrando") or not inventory_code.contains("_cerrando = false"):
		_fallar("El inventario debe seguir bloqueando gameplay mientras desaparece y permitir reabrirlo.")
		return

	var pause_close := pause_code.split("func _cerrar() -> void:", false)[1].split("\n\nfunc _finalizar_cierre()", false)[0]
	var pause_callback := pause_code.split("func _finalizar_cierre() -> void:", false)[1].split("\n\nfunc _abrir_configuracion()", false)[0]
	if not pause_close.contains('Callable(self, "_finalizar_cierre")') or pause_close.contains("get_tree().paused = false") or not pause_callback.contains("get_tree().paused = false") or not pause_code.contains("_cerrando = false"):
		_fallar("PauseMenu debe mantener la pausa hasta finalizar el fade y permitir reabrir.")
		return

	print("ModalInputContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String) -> void:
	push_error("ModalInputContract: FAIL: " + mensaje)
	get_tree().quit(1)
