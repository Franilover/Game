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
