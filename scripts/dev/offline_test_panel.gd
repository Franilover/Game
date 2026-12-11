extends CanvasLayer
class_name GarliaOfflineTestPanel

const PANEL_TITULO := "GARLIA · PRUEBA OFFLINE DE SUPABASE"

var _panel: PanelContainer
var _estado: Label
var _toggle: CheckButton
var _visible_panel := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("editor"):
		queue_free()
		return
	layer = 250
	_crear_interfaz()
	visible = false
	call_deferred("_configurar_cliente")


func _configurar_cliente() -> void:
	if has_node("/root/SupabaseClient") and has_node("/root/GarliaAuth"):
		SupabaseClient.configurar_dependencias(GarliaAuth)
		_actualizar_estado()


func _input(event: InputEvent) -> void:
	if not OS.has_feature("editor") or not event is InputEventKey:
		return
	var tecla := event as InputEventKey
	if not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_F9:
		_visible_panel = not _visible_panel
		visible = _visible_panel
		_actualizar_estado()
		get_viewport().set_input_as_handled()
	elif _visible_panel and tecla.keycode == KEY_ESCAPE:
		_visible_panel = false
		visible = false
		get_viewport().set_input_as_handled()


func _crear_interfaz() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.position = Vector2(-390, 18)
	_panel.custom_minimum_size = Vector2(370, 0)
	add_child(_panel)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	_panel.add_child(columna)
	var titulo := Label.new()
	titulo.text = PANEL_TITULO
	titulo.add_theme_font_size_override("font_size", 16)
	columna.add_child(titulo)
	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_estado)
	_toggle = CheckButton.new()
	_toggle.text = "Simular desconexión de Supabase"
	_toggle.toggled.connect(_al_cambiar_offline)
	columna.add_child(_toggle)
	var acciones := HBoxContainer.new()
	columna.add_child(acciones)
	var actualizar := Button.new()
	actualizar.text = "Actualizar catálogos"
	actualizar.pressed.connect(_actualizar_catalogos)
	acciones.add_child(actualizar)
	var cerrar := Button.new()
	cerrar.text = "Cerrar (Esc)"
	cerrar.pressed.connect(func() -> void:
		_visible_panel = false
		visible = false
	)
	acciones.add_child(cerrar)
	var ayuda := Label.new()
	ayuda.text = "F9 abre/cierra este panel. Solo afecta solicitudes a Supabase; no desactiva tu Wi-Fi ni el servidor multijugador."
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(ayuda)


func _al_cambiar_offline(activar: bool) -> void:
	if not OS.has_feature("editor"):
		_toggle.button_pressed = false
		return
	GarliaAuth.establecer_modo_offline_prueba(activar)
	SupabaseClient.establecer_modo_offline_prueba(activar)
	if has_node("/root/GarliaSalas"):
		GarliaSalas.establecer_modo_offline_prueba(activar)
	if has_node("/root/GarliaWorldNetwork"):
		GarliaWorldNetwork.establecer_modo_offline_prueba(activar)
	_actualizar_estado()


func _actualizar_catalogos() -> void:
	if GarliaAuth.simular_offline or SupabaseClient.esta_en_modo_offline_prueba():
		_estado.text = "Sin conexión simulada. Desactiva el modo offline para actualizar."
		return
	SupabaseClient.forzar_actualizacion_catalogos_remotos()
	_actualizar_estado("Actualización solicitada. Revisa el registro de Supabase en F4.")


func _actualizar_estado(mensaje: String = "") -> void:
	if not is_instance_valid(_estado):
		return
	var offline: bool = GarliaAuth.simular_offline or SupabaseClient.esta_en_modo_offline_prueba()
	_toggle.set_block_signals(true)
	_toggle.button_pressed = offline
	_toggle.set_block_signals(false)
	var autenticado: bool = GarliaAuth.esta_autenticado()
	_estado.text = mensaje if not mensaje.is_empty() else (
		"MODO OFFLINE DE PRUEBA ACTIVO. No se envían solicitudes a Supabase. Los catálogos locales siguen disponibles."
		if offline else
		"Conexión habilitada. Sesión: %s. Al reconectar se solicitan catálogos nuevos." % ("autenticada" if autenticado else "pendiente de restauración")
	)
