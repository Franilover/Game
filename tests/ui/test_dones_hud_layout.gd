extends Node

const QUICKBAR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_quickbar.gd")
const SELECTOR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_selector.gd")
const DONES_SYSTEM_PATH := "res://scripts/gameplay/dones/dones_system.gd"
const INPUT_ROUTER_PATH := "res://scripts/core/gameplay_input_router.gd"

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var quickbar := QUICKBAR_SCRIPT.new() as CanvasLayer
	add_child(quickbar)
	await get_tree().process_frame

	_expect(not quickbar.visible, "La barra de Dones debe permanecer oculta temporalmente.")
	var system_code := FileAccess.get_file_as_string(DONES_SYSTEM_PATH)
	_expect(system_code.contains("const DONES_UI_TEMPORALMENTE_DESACTIVADOS := true"), "El sistema debe mantener desactivada la interfaz de Dones.")
	_expect(system_code.contains("if DONES_UI_TEMPORALMENTE_DESACTIVADOS:\n\t\treturn"), "El autoload no debe montar la barra ni el selector.")
	var router_code := FileAccess.get_file_as_string(INPUT_ROUTER_PATH)
	_expect(router_code.contains("codigo_dones in [KEY_1, KEY_2, KEY_3, KEY_R]"), "El router central debe bloquear 1, 2, 3 y R.")

	var selector := SELECTOR_SCRIPT.new() as CanvasLayer
	add_child(selector)
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := selector.get_node_or_null("SelectorDonesCompacto") as PanelContainer
	_expect(panel != null, "La escena del selector debe seguir disponible para reactivarla después.")
	_expect(not selector.visible, "El selector de Dones debe permanecer cerrado mientras esté desactivado.")
	_expect(selector.get_node_or_null("Sombra") == null, "El selector no debe cubrir la pantalla con una capa oscura.")
	if panel != null:
		_expect(panel.custom_minimum_size.x <= 420.0, "El selector debe conservar un ancho reducido.")
		_expect(panel.custom_minimum_size.y == 0.0, "La altura debe ajustarse al contenido y no ocupar la pantalla.")

	quickbar.queue_free()
	selector.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("DonesHUDLayoutContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("DonesHUDLayoutContract: FAIL: " + message)
