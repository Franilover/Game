extends Node

const QUICKBAR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_quickbar.gd")
const SELECTOR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_selector.gd")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var quickbar := QUICKBAR_SCRIPT.new() as CanvasLayer
	add_child(quickbar)
	await get_tree().process_frame

	var slots := quickbar.get_node_or_null("DonesQuickbar") as HBoxContainer
	_expect(slots != null, "La barra de Dones debe existir en el HUD.")
	if slots != null:
		_expect(slots.position == Vector2(16.0, 16.0), "La barra debe ocupar la esquina superior izquierda del HUD Garumis.")
		_expect(slots.get_child_count() == 1, "La barra debe mostrar un único Don equipado.")
		for slot in slots.get_children():
			_expect(slot is Button, "Cada espacio debe ser un botón cuadrado.")
			if slot is Button:
				var boton := slot as Button
				_expect(boton.custom_minimum_size.x == boton.custom_minimum_size.y, "El espacio equipado debe ser cuadrado.")
				_expect(boton.custom_minimum_size == Vector2(50.0, 50.0), "El Don equipado debe conservar un tamaño compacto.")

	var selector := SELECTOR_SCRIPT.new() as CanvasLayer
	add_child(selector)
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := selector.get_node_or_null("SelectorDonesCompacto") as PanelContainer
	_expect(panel != null, "El selector unificado debe crear un único panel compacto.")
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
