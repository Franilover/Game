extends Node

const QUICKBAR_SCRIPT: Script = preload("res://scripts/ui/dones_quickbar.gd")
const SELECTOR_SCRIPT: Script = preload("res://scripts/ui/dones_selector.gd")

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
		_expect(slots.get_child_count() == 3, "La barra debe mostrar exactamente tres espacios.")
		for slot in slots.get_children():
			_expect(slot is Button, "Cada espacio debe ser un botón cuadrado.")
			if slot is Button:
				var boton := slot as Button
				_expect(boton.custom_minimum_size.x == boton.custom_minimum_size.y, "Los tres espacios deben ser cuadrados.")
				_expect(boton.custom_minimum_size == Vector2(46.0, 46.0), "Los espacios deben conservar un tamaño compacto.")

	var selector := SELECTOR_SCRIPT.new() as CanvasLayer
	add_child(selector)
	await get_tree().process_frame
	await get_tree().process_frame
	var centrado := selector.get_node_or_null("Sombra/Centrado") as CenterContainer
	var panel := selector.get_node_or_null("Sombra/Centrado/SelectorDones") as PanelContainer
	_expect(centrado != null, "El selector debe usar un contenedor centrado en pantalla.")
	_expect(panel != null, "El panel del selector debe estar dentro del contenedor centrado.")
	if panel != null:
		_expect(panel.size.x > 0.0 and panel.size.y > 0.0, "El panel centrado debe calcular su tamaño.")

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
