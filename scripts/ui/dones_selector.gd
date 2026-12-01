extends CanvasLayer
class_name DonesSelectorView

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _system: DonesSystemService = null
var _overlay: ColorRect
var _panel: PanelContainer
var _centrado: CenterContainer
var _contenido: VBoxContainer
var _modo: String = ""
var _espacio_objetivo: int = 0


func _ready() -> void:
	layer = 45
	visible = false
	_crear_estructura()
	get_viewport().size_changed.connect(_ajustar_panel)
	call_deferred("_ajustar_panel")


func configurar(system: DonesSystemService) -> void:
	_system = system
	if not is_instance_valid(_system):
		return
	if not _system.selector_tipos_solicitado.is_connected(_abrir_tipos):
		_system.selector_tipos_solicitado.connect(_abrir_tipos)
	if not _system.selector_general_solicitado.is_connected(_abrir_general):
		_system.selector_general_solicitado.connect(_abrir_general)
	if not _system.selector_espacio_solicitado.is_connected(_abrir_espacio):
		_system.selector_espacio_solicitado.connect(_abrir_espacio)
	if not _system.estado_actualizado.is_connected(_al_estado_actualizado):
		_system.estado_actualizado.connect(_al_estado_actualizado)


func _crear_estructura() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "Sombra"
	_overlay.color = Color(0.02, 0.02, 0.02, 0.62)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	_centrado = CenterContainer.new()
	_centrado.name = "Centrado"
	_centrado.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centrado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_centrado)

	_panel = PanelContainer.new()
	_panel.name = "SelectorDones"
	_panel.custom_minimum_size = Vector2(380.0, 300.0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	_centrado.add_child(_panel)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 10)
	margen.add_theme_constant_override("margin_top", 8)
	margen.add_theme_constant_override("margin_right", 10)
	margen.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(margen)

	_contenido = VBoxContainer.new()
	_contenido.add_theme_constant_override("separation", 6)
	margen.add_child(_contenido)


func _ajustar_panel() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(
		maxf(220.0, minf(380.0, viewport_size.x - 24.0)),
		maxf(180.0, minf(340.0, viewport_size.y - 24.0))
	)


func _abrir_tipos() -> void:
	_modo = "tipos"
	_espacio_objetivo = 0
	_mostrar()


func _abrir_general() -> void:
	_modo = "general"
	_espacio_objetivo = 0
	_mostrar()


func _abrir_espacio(espacio: int) -> void:
	_modo = "espacio"
	_espacio_objetivo = espacio
	_mostrar()


func _mostrar() -> void:
	if not is_instance_valid(_system):
		return
	visible = true
	add_to_group("modal_ui")
	_refrescar()


func _cerrar() -> void:
	visible = false
	remove_from_group("modal_ui")
	_modo = ""
	_espacio_objetivo = 0


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	var tecla := event as InputEventKey
	if tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE:
		_cerrar()
		get_viewport().set_input_as_handled()


func _al_estado_actualizado() -> void:
	if visible:
		_refrescar()


func _refrescar() -> void:
	for hijo in _contenido.get_children():
		hijo.queue_free()
	var encabezado := HBoxContainer.new()
	_contenido.add_child(encabezado)
	var titulo := Label.new()
	titulo.text = "DONES"
	titulo.add_theme_font_size_override("font_size", 13)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encabezado.add_child(titulo)
	var cerrar := _crear_boton("Cerrar", _cerrar)
	cerrar.custom_minimum_size = Vector2(62, 24)
	encabezado.add_child(cerrar)

	if _modo == "tipos":
		_crear_lista_tipos()
		return
	_crear_lista_tipos_compacta()
	_crear_lista_categorias()
	if _modo == "general":
		_crear_espacios()
		return
	_crear_lista_dones()


func _crear_lista_tipos() -> void:
	var etiqueta := _crear_etiqueta("Selecciona el tipo de magia")
	_contenido.add_child(etiqueta)
	for tipo in _system.obtener_tipos():
		var id := str(tipo.get("id", ""))
		var boton := _crear_boton(str(tipo.get("nombre", id)), func() -> void:
			_system.cambiar_tipo(id)
			_modo = "general"
			_refrescar()
		)
		_contenido.add_child(boton)


func _crear_lista_tipos_compacta() -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	_contenido.add_child(fila)
	for tipo in _system.obtener_tipos():
		var id := str(tipo.get("id", ""))
		var boton := _crear_boton(str(tipo.get("nombre", id)), func() -> void:
			_system.cambiar_tipo(id)
			_refrescar()
		)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(boton)


func _crear_lista_categorias() -> void:
	var lista := GridContainer.new()
	lista.columns = 3
	lista.add_theme_constant_override("h_separation", 4)
	lista.add_theme_constant_override("v_separation", 4)
	_contenido.add_child(lista)
	for categoria in _system.obtener_categorias(_system.obtener_tipo_activo()):
		var id := str(categoria.get("id", ""))
		var boton := _crear_boton(str(categoria.get("nombre", id)), func() -> void:
			_system.cambiar_categoria(id)
			_refrescar()
		)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(boton)


func _crear_espacios() -> void:
	_contenido.add_child(_crear_etiqueta("Espacios de la categoría"))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	_contenido.add_child(fila)
	for espacio in range(1, 4):
		var don: Dictionary = _system.obtener_don_en_espacio(espacio)
		var nombre := str(don.get("nombre", "Vacío"))
		var boton := _crear_boton(str(espacio) + " · " + nombre, func() -> void:
			_espacio_objetivo = espacio
			_modo = "espacio"
			_refrescar()
		)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(boton)
	_contenido.add_child(_crear_etiqueta("Selecciona un espacio para cambiar su Don."))


func _crear_lista_dones() -> void:
	var titulo := "Selecciona el Don para el espacio %d" % _espacio_objetivo
	_contenido.add_child(_crear_etiqueta(titulo))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_contenido.add_child(scroll)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lista)
	var cantidad := 0
	for don in _system.obtener_dones(_system.obtener_categoria_activa()):
		var don_id := str(don.get("id", ""))
		if not _system.esta_aprendido(don_id):
			continue
		cantidad += 1
		var boton := _crear_boton(str(don.get("nombre", don_id)), func() -> void:
			_system.asignar_espacio(_espacio_objetivo, don_id)
			_cerrar()
		)
		lista.add_child(boton)
	if cantidad == 0:
		lista.add_child(_crear_etiqueta("No hay Dones aprendidos en esta categoría."))
	var vaciar := _crear_boton("Vaciar espacio", func() -> void:
		_system.asignar_espacio(_espacio_objetivo, "")
		_cerrar()
	)
	_contenido.add_child(vaciar)


func _crear_etiqueta(texto: String) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", 10)
	return etiqueta


func _crear_boton(texto: String, callback: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 26)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.add_theme_font_size_override("font_size", 10)
	boton.pressed.connect(callback)
	PIXEL_UI_THEME.apply(boton, false)
	return boton
