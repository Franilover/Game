extends CanvasLayer
class_name DonesQuickbarView

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _system: DonesSystemService
var _contenedor: HBoxContainer
var _boton: Button
var _icono: TextureRect
var _acumulado: float = 0.0
var _inventario_abierto: bool = false
var _mensaje_label: Label
var _mensaje_restante: float = 0.0


func _ready() -> void:
	layer = 35
	add_to_group("dones_quickbar")
	visible = false
	_crear_interfaz()
	_actualizar()


func configurar(system: DonesSystemService) -> void:
	_system = system
	if not is_instance_valid(_system):
		return
	if not _system.catalogo_actualizado.is_connected(_actualizar):
		_system.catalogo_actualizado.connect(_actualizar)
	if not _system.estado_actualizado.is_connected(_actualizar):
		_system.estado_actualizado.connect(_actualizar)
	if not _system.don_activado.is_connected(_al_don_activado):
		_system.don_activado.connect(_al_don_activado)
	if not _system.feedback.is_connected(_mostrar_feedback):
		_system.feedback.connect(_mostrar_feedback)
	_actualizar()


func _crear_interfaz() -> void:
	if is_instance_valid(_contenedor):
		return
	_contenedor = HBoxContainer.new()
	_contenedor.name = "DonesQuickbar"
	_contenedor.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_contenedor.position = Vector2(16.0, 16.0)
	_contenedor.add_theme_constant_override("separation", 0)
	_contenedor.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_contenedor)

	_boton = Button.new()
	_boton.name = "DonEquipado"
	_boton.custom_minimum_size = Vector2(50.0, 50.0)
	_boton.size = Vector2(50.0, 50.0)
	_boton.tooltip_text = ""
	_boton.focus_mode = Control.FOCUS_NONE
	_boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boton.add_theme_font_size_override("font_size", 20)
	_boton.pressed.connect(_presionar_don)
	PIXEL_UI_THEME.apply(_boton, false)
	_contenedor.add_child(_boton)

	var numero := Label.new()
	numero.name = "Hotkey"
	numero.text = "1"
	numero.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	numero.offset_left = -12.0
	numero.offset_top = -13.0
	numero.offset_right = -3.0
	numero.offset_bottom = -2.0
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numero.add_theme_font_size_override("font_size", 8)
	numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boton.add_child(numero)

	_icono = TextureRect.new()
	_icono.name = "DonIcon"
	_icono.custom_minimum_size = Vector2(30.0, 30.0)
	_icono.set_anchors_preset(Control.PRESET_CENTER)
	_icono.position = Vector2(-15.0, -15.0)
	_icono.size = Vector2(30.0, 30.0)
	_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icono.visible = false
	_boton.add_child(_icono)

	_mensaje_label = Label.new()
	_mensaje_label.name = "DonFeedback"
	_mensaje_label.position = Vector2(16.0, 66.0)
	_mensaje_label.custom_minimum_size = Vector2(240.0, 0.0)
	_mensaje_label.size = Vector2(280.0, 34.0)
	_mensaje_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensaje_label.add_theme_font_size_override("font_size", 9)
	_mensaje_label.add_theme_color_override("font_color", Color("#E7D8B8"))
	_mensaje_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mensaje_label.visible = false
	add_child(_mensaje_label)


func _process(delta: float) -> void:
	if _mensaje_restante > 0.0:
		_mensaje_restante = maxf(_mensaje_restante - delta, 0.0)
		if _mensaje_restante == 0.0 and is_instance_valid(_mensaje_label):
			_mensaje_label.visible = false
	if not visible:
		return
	_acumulado += delta
	if _acumulado >= 0.35:
		_acumulado = 0.0
		_actualizar()


func _actualizar() -> void:
	if not is_instance_valid(_system):
		return
	if not is_instance_valid(_boton):
		_crear_interfaz()
	visible = _system.puede_recibir_entrada() and not _inventario_abierto
	if not visible:
		return
	var don: Dictionary = _system.obtener_don_equipado()
	_icono.texture = null
	_icono.visible = false
	_boton.text = ""
	_boton.add_theme_font_size_override("font_size", 20)
	if don.is_empty():
		_boton.disabled = false
		return
	var ruta_icono := str(don.get("icono", "")).strip_edges()
	if not ruta_icono.is_empty() and ResourceLoader.exists(ruta_icono):
		var textura := load(ruta_icono) as Texture2D
		if textura != null:
			_icono.texture = textura
			_icono.visible = true
	_boton.disabled = _system.obtener_cooldown_restante(str(don.get("id", ""))) > 0.0 or not _system.don_equipado_pertenece_al_tipo_activo()


func _presionar_don() -> void:
	if not is_instance_valid(_system):
		return
	if _system.obtener_don_equipado().is_empty():
		_system.abrir_selector_general()
	else:
		_system.ejecutar_don_equipado()


func _mostrar_feedback(mensaje: String) -> void:
	if not is_instance_valid(_mensaje_label):
		return
	_mensaje_label.text = mensaje
	_mensaje_label.visible = not mensaje.strip_edges().is_empty()
	_mensaje_restante = 2.8


func _al_don_activado(_don_id: String) -> void:
	_actualizar()


func establecer_inventario_abierto(abierto: bool) -> void:
	_inventario_abierto = abierto
	_actualizar()
