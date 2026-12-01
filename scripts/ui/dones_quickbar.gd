extends CanvasLayer
class_name DonesQuickbarView

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _system: DonesSystemService
var _contenedor: HBoxContainer
var _botones: Array[Button] = []
var _iconos: Array[TextureRect] = []
var _acumulado: float = 0.0
var _inventario_abierto: bool = false
var _mensaje_label: Label
var _mensaje_restante: float = 0.0


func _ready() -> void:
	layer = 35
	add_to_group("dones_quickbar")
	visible = false
	_crear_interfaz()
	# Si configurar() llegó antes de _ready(), restaurar aquí el estado visible.
	_actualizar()


func configurar(system: DonesSystemService) -> void:
	_system = system
	if not is_instance_valid(_system):
		return
	if not _system.catalogo_actualizado.is_connected(_actualizar):
		_system.catalogo_actualizado.connect(_actualizar)
	if not _system.estado_actualizado.is_connected(_actualizar):
		_system.estado_actualizado.connect(_actualizar)
	if not _system.tipo_cambiado.is_connected(_al_cambiar_categoria):
		_system.tipo_cambiado.connect(_al_cambiar_categoria)
	if not _system.categoria_cambiada.is_connected(_al_cambiar_categoria):
		_system.categoria_cambiada.connect(_al_cambiar_categoria)
	if not _system.don_activado.is_connected(_al_don_activado):
		_system.don_activado.connect(_al_don_activado)
	if not _system.feedback.is_connected(_mostrar_feedback):
		_system.feedback.connect(_mostrar_feedback)
	_actualizar()


func _crear_interfaz() -> void:
	# configurar() puede ejecutarse antes de _ready(); evitar crear la barra dos veces.
	if is_instance_valid(_contenedor) and _botones.size() == 3:
		return
	_botones.clear()
	_iconos.clear()
	if is_instance_valid(_contenedor):
		_contenedor.queue_free()
	_contenedor = HBoxContainer.new()
	_contenedor.name = "DonesQuickbar"
	_contenedor.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_contenedor.position = Vector2(16.0, 16.0)
	_contenedor.add_theme_constant_override("separation", 5)
	_contenedor.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_contenedor)

	for espacio in range(1, 4):
		var boton := Button.new()
		boton.name = "DonSlot%d" % espacio
		boton.custom_minimum_size = Vector2(46.0, 46.0)
		boton.size = Vector2(46.0, 46.0)
		boton.tooltip_text = ""
		boton.focus_mode = Control.FOCUS_NONE
		boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		boton.add_theme_font_size_override("font_size", 20)
		boton.pressed.connect(_presionar_espacio.bind(espacio))
		PIXEL_UI_THEME.apply(boton, false)

		var numero := Label.new()
		numero.name = "Hotkey"
		numero.text = str(espacio)
		numero.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		numero.offset_left = -12.0
		numero.offset_top = -13.0
		numero.offset_right = -3.0
		numero.offset_bottom = -2.0
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		numero.add_theme_font_size_override("font_size", 8)
		numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(numero)

		var icono := TextureRect.new()
		icono.name = "DonIcon"
		icono.custom_minimum_size = Vector2(28.0, 28.0)
		icono.set_anchors_preset(Control.PRESET_CENTER)
		icono.position = Vector2(-14.0, -14.0)
		icono.size = Vector2(28.0, 28.0)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icono.visible = false
		boton.add_child(icono)

		_contenedor.add_child(boton)
		_botones.append(boton)
		_iconos.append(icono)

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
	# La configuración del sistema puede emitir una actualización antes de _ready().
	# Garantizar los tres botones antes de indexar el arreglo.
	if _botones.size() != 3:
		_crear_interfaz()
	if _botones.size() != 3:
		return
	visible = _system.puede_recibir_entrada() and not _inventario_abierto
	if not visible:
		return

	for indice in range(3):
		var espacio := indice + 1
		var boton := _botones[indice]
		var don: Dictionary = _system.obtener_don_en_espacio(espacio)
		var icono: TextureRect = _iconos[indice]
		icono.texture = null
		icono.visible = false
		boton.text = ""
		boton.add_theme_font_size_override("font_size", 20)
		if don.is_empty():
			boton.disabled = false
			continue

		var ruta_icono := str(don.get("icono", "")).strip_edges()
		if not ruta_icono.is_empty() and ResourceLoader.exists(ruta_icono):
			var textura := load(ruta_icono) as Texture2D
			if textura != null:
				icono.texture = textura
				icono.visible = true
				boton.text = ""
		var restante := _system.obtener_cooldown_restante(str(don.get("id", "")))
		boton.disabled = restante > 0.0


func _presionar_espacio(espacio: int) -> void:
	if not is_instance_valid(_system):
		return
	if _system.obtener_don_en_espacio(espacio).is_empty():
		_system.abrir_selector_espacio(espacio)
	else:
		_system.ejecutar_espacio(espacio)



func _mostrar_feedback(mensaje: String) -> void:
	if not is_instance_valid(_mensaje_label):
		return
	_mensaje_label.text = mensaje
	_mensaje_label.visible = not mensaje.strip_edges().is_empty()
	_mensaje_restante = 2.8


func _al_cambiar_categoria(_id: String) -> void:
	_actualizar()


func _al_don_activado(_don_id: String) -> void:
	_actualizar()



func establecer_inventario_abierto(abierto: bool) -> void:
	_inventario_abierto = abierto
	_actualizar()
