extends CanvasLayer
class_name DonesQuickbarView

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _system: DonesSystemService
var _titulo: Label
var _botones: Array[Button] = []
var _acumulado: float = 0.0


func _ready() -> void:
	layer = 35
	visible = false
	_crear_interfaz()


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
	if not _system.don_activado.is_connected(_actualizar):
		_system.don_activado.connect(_al_don_activado)
	_actualizar()


func _crear_interfaz() -> void:
	var panel := PanelContainer.new()
	panel.name = "BarraDones"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -205.0
	panel.offset_right = 205.0
	panel.offset_top = -54.0
	panel.offset_bottom = -8.0
	panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	add_child(panel)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 6)
	margen.add_theme_constant_override("margin_top", 4)
	margen.add_theme_constant_override("margin_right", 6)
	margen.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 2)
	margen.add_child(columna)
	_titulo = Label.new()
	_titulo.add_theme_font_size_override("font_size", 8)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(_titulo)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	columna.add_child(fila)
	for espacio in range(1, 4):
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(128, 26)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.add_theme_font_size_override("font_size", 9)
		boton.pressed.connect(_ejecutar.bind(espacio))
		PIXEL_UI_THEME.apply(boton, false)
		fila.add_child(boton)
		_botones.append(boton)


func _process(delta: float) -> void:
	if not visible:
		return
	_acumulado += delta
	if _acumulado >= 0.35:
		_acumulado = 0.0
		_actualizar()


func _actualizar() -> void:
	if not is_instance_valid(_system):
		return
	visible = _system.puede_recibir_entrada()
	if not visible:
		return
	var tipo_nombre := _nombre_tipo(_system.obtener_tipo_activo())
	var categoria_nombre := _nombre_categoria(_system.obtener_categoria_activa())
	_titulo.text = tipo_nombre + " · " + categoria_nombre
	for indice in range(3):
		var espacio := indice + 1
		var don: Dictionary = _system.obtener_don_en_espacio(espacio)
		if don.is_empty():
			_botones[indice].text = str(espacio) + " · —"
			_botones[indice].disabled = true
			continue
		var nombre := str(don.get("nombre", "Don"))
		var restante := _system.obtener_cooldown_restante(str(don.get("id", "")))
		_botones[indice].text = str(espacio) + " · " + nombre
		if restante > 0.0:
			_botones[indice].text += " · %.0fs" % restante
		_botones[indice].disabled = restante > 0.0


func _nombre_tipo(tipo_id: String) -> String:
	for tipo in _system.obtener_tipos():
		if str(tipo.get("id", "")) == tipo_id:
			return str(tipo.get("nombre", tipo_id))
	return tipo_id


func _nombre_categoria(categoria_id: String) -> String:
	for categoria in _system.obtener_categorias(_system.obtener_tipo_activo()):
		if str(categoria.get("id", "")) == categoria_id:
			return str(categoria.get("nombre", categoria_id))
	return "Sin categoría"


func _al_cambiar_categoria(_id: String) -> void:
	_actualizar()


func _al_don_activado(_don_id: String) -> void:
	_actualizar()


func _ejecutar(espacio: int) -> void:
	if is_instance_valid(_system):
		_system.ejecutar_espacio(espacio)
