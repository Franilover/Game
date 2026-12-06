extends Button
class_name InventorySlot


signal seleccionado(slot: Button)
signal arrastre_iniciado(slot: Button, datos: Dictionary)
signal arrastre_recibido(slot: Button, datos: Dictionary)


var datos: Dictionary = {}
var _seleccionado_actual: bool = false
const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")


@onready var icon_texture: TextureRect = $Icon
@onready var icon_placeholder: Control = get_node_or_null("IconPlaceholder") as Control
@onready var quantity_label: Label = $Quantity


func _ready() -> void:
	icon_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	pressed.connect(
		_al_pulsar
	)

	gui_input.connect(
		_al_input_gui
	)

	establecer_seleccionado(false)
	actualizar()


func configurar(
	nuevos_datos: Dictionary
) -> void:
	datos = nuevos_datos.duplicate(true)
	var nombre := str(datos.get("nombre", "Objeto"))
	var descripcion := str(datos.get("descripcion", "")).strip_edges()
	var categoria_variant: Variant = datos.get("categoria", {})
	var categoria_texto := ""
	if categoria_variant is Dictionary:
		categoria_texto = str((categoria_variant as Dictionary).get("nombre", "")).strip_edges()
	var lineas: PackedStringArray = [nombre]
	if not categoria_texto.is_empty():
		lineas.append("Categoría: " + categoria_texto)
	if not descripcion.is_empty():
		lineas.append(descripcion)
	tooltip_text = ""

	actualizar()


func limpiar() -> void:
	datos.clear()

	actualizar()


func esta_ocupado() -> bool:
	return not datos.is_empty()


func establecer_seleccionado(activo: bool) -> void:
	_seleccionado_actual = activo
	var normal := PIXEL_UI_THEME.button_pressed_style() if activo else PIXEL_UI_THEME.button_surface_style()
	var hover := PIXEL_UI_THEME.button_hover_style()
	var pressed := PIXEL_UI_THEME.button_pressed_style()
	if normal != null:
		add_theme_stylebox_override("normal", normal)
	if hover != null:
		add_theme_stylebox_override("hover", hover)
	if pressed != null:
		add_theme_stylebox_override("pressed", pressed)


func refresh_ui_theme() -> void:
	establecer_seleccionado(_seleccionado_actual)


func obtener_datos() -> Dictionary:
	return datos.duplicate(true)


func actualizar() -> void:
	if not is_inside_tree():
		return

	if datos.is_empty():
		icon_texture.texture = null
		icon_texture.visible = false
		if icon_placeholder != null:
			icon_placeholder.visible = false
		quantity_label.text = ""
		return

	var textura: Texture2D = ItemIconResolver.obtener_icono(datos)
	if textura != null:
		icon_texture.texture = textura
		icon_texture.visible = true
	else:
		icon_texture.texture = null
		icon_texture.visible = false

	if icon_placeholder != null:
		icon_placeholder.visible = false

	var cantidad: int = int(
		datos.get(
			"cantidad",
			1
		)
	)

	if cantidad > 1:
		quantity_label.text = str(
			cantidad
		)
	else:
		quantity_label.text = ""


func _al_pulsar() -> void:
	seleccionado.emit(
		self
	)


func _al_input_gui(
	event: InputEvent
) -> void:
	if datos.is_empty():
		return


func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false

	var datos_arrastre: Dictionary = data as Dictionary
	return str(datos_arrastre.get("tipo", "")) == "inventario_objeto"


func _drop_data(_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(_position, data):
		return

	var datos_arrastre: Dictionary = data as Dictionary
	arrastre_recibido.emit(self, datos_arrastre)


func _get_drag_data(_position: Vector2) -> Variant:
	if datos.is_empty():
		return null

	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(48, 48)
	preview.size = Vector2(48, 48)
	preview.texture = ItemIconResolver.obtener_icono(datos)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_drag_preview(preview)
	arrastre_iniciado.emit(self, datos)

	var indice_datos := int(get_meta("inventory_index", get_index()))
	return {
		"tipo": "inventario_objeto",
		"contenedor": str(get_meta("inventory_container", "jugador")),
		"indice": indice_datos,
		"datos": datos
	}
