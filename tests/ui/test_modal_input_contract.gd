extends Node

const ROUTER_SCRIPT: Script = preload("res://scripts/core/gameplay_input_router.gd")
const GATE_SCRIPT: Script = preload("res://scripts/core/gameplay_input_gate.gd")


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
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
	var player_code := FileAccess.get_file_as_string("res://scripts/characters/player.gd")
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

	print("ModalInputContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String) -> void:
	push_error("ModalInputContract: FAIL: " + mensaje)
	get_tree().quit(1)
