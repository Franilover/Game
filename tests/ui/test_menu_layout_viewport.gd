extends Node

const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 640)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -310.0
	panel.offset_top = -170.0
	panel.offset_right = 310.0
	panel.offset_bottom = 170.0
	panel.scale = Vector2(1.5, 1.5)
	viewport.add_child(panel)
	await get_tree().process_frame

	# PixelUITheme detecta el panel centrado y registra el margen general.
	PIXEL_UI_THEME.apply(panel)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "360x640")
	_expect(
		panel.has_meta("menu_layout_callback") and is_equal_approx(float(panel.get_meta("menu_layout_margin", -1.0)), 14.0),
		"PixelUITheme debe registrar inicialmente el margen general de MenuLayout."
	)

	# Una configuración explícita debe reemplazar el margen que registró el tema.
	MENU_LAYOUT.vigilar_panel_centrado(panel, 40.0)
	await get_tree().process_frame
	_expect(
		is_equal_approx(float(panel.get_meta("menu_layout_margin", -1.0)), 40.0),
		"MenuLayout debe conservar el margen explícito solicitado por el menú."
	)
	_expect(
		panel.size.x * panel.scale.x <= float(viewport.size.x) - 80.0 + 0.5,
		"El margen explícito de 40 px debe reemplazar el margen predeterminado."
	)
	MENU_LAYOUT.vigilar_panel_centrado(panel, 14.0)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "360x640 margen restaurado")

	viewport.size = Vector2i(960, 540)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "960x540")

	viewport.size = Vector2i(1366, 768)
	await get_tree().process_frame
	if not panel.scale.is_equal_approx(Vector2(1.5, 1.5)):
		_fallar("El panel no recuperó su escala de diseño en 1366x768.")

	var panel_transitorio := PanelContainer.new()
	panel_transitorio.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel_transitorio.offset_left = -120.0
	panel_transitorio.offset_top = -80.0
	panel_transitorio.offset_right = 120.0
	panel_transitorio.offset_bottom = 80.0
	viewport.add_child(panel_transitorio)
	await get_tree().process_frame
	MENU_LAYOUT.vigilar_panel_centrado(panel_transitorio, 20.0)
	var callback_transitorio: Callable = panel_transitorio.get_meta("menu_layout_callback")
	_expect(viewport.size_changed.is_connected(callback_transitorio), "El panel debe registrar el cambio de tamaño del viewport.")

	viewport.remove_child(panel_transitorio)
	await get_tree().process_frame
	_expect(not viewport.size_changed.is_connected(callback_transitorio), "Al salir del árbol, el panel debe desconectar su callback del viewport.")

	viewport.add_child(panel_transitorio)
	await get_tree().process_frame
	var callback_reentrada: Callable = panel_transitorio.get_meta("menu_layout_callback")
	_expect(viewport.size_changed.is_connected(callback_reentrada), "Un panel reinsertado debe volver a registrar su ajuste automáticamente.")

	panel_transitorio.queue_free()
	await get_tree().process_frame
	_expect(not viewport.size_changed.is_connected(callback_reentrada), "Al liberar el panel, no debe quedar un callback colgado en el viewport.")

	viewport.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("MenuLayoutViewportContract: PASS")
	get_tree().quit(0)


func _verificar_ajuste(panel: Control, viewport: SubViewport, resolucion: String) -> void:
	var ancho_renderizado := panel.size.x * panel.scale.x
	var alto_renderizado := panel.size.y * panel.scale.y
	_expect(ancho_renderizado <= float(viewport.size.x) - 27.0, "El panel desborda horizontalmente en " + resolucion + ".")
	_expect(alto_renderizado <= float(viewport.size.y) - 27.0, "El panel desborda verticalmente en " + resolucion + ".")


func _expect(condicion: bool, mensaje: String) -> void:
	if condicion:
		return
	_fallar(mensaje)


func _fallar(mensaje: String) -> void:
	_failed = true
	push_error("MenuLayoutViewportContract: FAIL: " + mensaje)
