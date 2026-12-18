extends Node

const DONES_PANEL_SCRIPT: Script = preload("res://scripts/ui/dones/dones_admin_panel.gd")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var panel := DONES_PANEL_SCRIPT.new() as Control
	panel.size = Vector2(900, 500)
	add_child(panel)
	await get_tree().process_frame
	await get_tree().process_frame

	var columns := panel.find_child("DonesColumns", true, false) as BoxContainer
	var list_scroll := panel.find_child("DonesCatalogScroll", true, false) as ScrollContainer
	var list_surface := panel.find_child("DonesListSurface", true, false) as PanelContainer
	var detail_surface := panel.find_child("DonesDetailSurface", true, false) as PanelContainer
	_expect(list_surface != null, "El catálogo debe tener una superficie button_normal propia.")
	_expect(detail_surface != null, "El detalle debe tener una superficie button_normal propia.")
	if list_surface != null:
		_expect(str(list_surface.get_meta("ui_background_role", "")) == "button", "El catálogo debe usar la superficie button.")
	if detail_surface != null:
		_expect(str(detail_surface.get_meta("ui_background_role", "")) == "button", "El detalle debe usar la superficie button.")
	var detail_scroll := panel.find_child("DonesDetailScroll", true, false) as ScrollContainer
	_expect(columns != null, "El catálogo y el detalle deben compartir un contenedor adaptable.")
	_expect(list_scroll != null, "El catálogo debe tener desplazamiento vertical.")
	_expect(detail_scroll != null, "El detalle/formulario debe tener desplazamiento vertical.")

	if list_scroll != null:
		_expect(list_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "El catálogo debe desplazarse cuando supera su espacio.")
		_expect(list_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "El catálogo no debe generar scroll horizontal.")
	if detail_scroll != null:
		_expect(detail_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "El formulario debe desplazarse cuando supera su espacio.")
		_expect(detail_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "El formulario no debe generar scroll horizontal.")

	panel.size = Vector2(360, 280)
	await get_tree().process_frame
	if columns != null:
		_expect(columns.vertical, "En paneles estrechos, catálogo y detalle deben apilarse verticalmente.")
	panel.size = Vector2(900, 500)
	await get_tree().process_frame
	if columns != null:
		_expect(not columns.vertical, "En paneles amplios, catálogo y detalle deben volver a dos columnas.")

	panel.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("DonesPanelResponsiveContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("DonesPanelResponsiveContract: FAIL: " + message)
