extends PanelContainer
class_name GarliaCommerceRow

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")

signal accion_solicitada(item: Dictionary, indice: int, precio: int)

var _item: Dictionary = {}
var _indice := -1
var _precio := 1
var _boton_accion: Button


func configurar(
	item: Dictionary,
	modo: String,
	precio: int,
	cantidad_contexto: int = 0,
	indice: int = -1,
	accion_habilitada: bool = true,
	descripcion_contexto: String = ""
) -> void:
	_item = item.duplicate(true)
	_indice = indice
	_precio = maxi(1, precio)
	_construir(modo, cantidad_contexto, accion_habilitada, descripcion_contexto)


func _construir(modo: String, cantidad_contexto: int, accion_habilitada: bool, descripcion_contexto: String) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 60.0
	MENU_LAYOUT.aplicar_superficie(self, "button")

	var viewport := get_viewport()
	var compacto := viewport != null and viewport.get_visible_rect().size.x < 600.0
	var margen: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		self,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"CommerceRowMargin"
	)

	var raiz: Control = VBoxContainer.new() if compacto else HBoxContainer.new()
	raiz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raiz.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	margen.add_child(raiz)

	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(44, 44)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(_item)
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(icono)

	var datos := VBoxContainer.new()
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos.alignment = BoxContainer.ALIGNMENT_CENTER
	datos.add_theme_constant_override("separation", 1)
	raiz.add_child(datos)

	var nombre := Label.new()
	nombre.text = str(_item.get("nombre", "Objeto"))
	nombre.add_theme_color_override("font_color", Color("#F0DFC0"))
	nombre.add_theme_font_size_override("font_size", 12)
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	datos.add_child(nombre)

	var cantidad := Label.new()
	if modo == "comprar":
		cantidad.text = "×%d" % cantidad_contexto if cantidad_contexto >= 0 else ""
	else:
		cantidad.text = "×%d" % maxi(1, int(_item.get("cantidad", 1)))
	cantidad.add_theme_color_override("font_color", Color("#BBA98A"))
	cantidad.add_theme_font_size_override("font_size", 9)
	datos.add_child(cantidad)

	var descripcion := str(_item.get("descripcion", "")).strip_edges() if descripcion_contexto.is_empty() else descripcion_contexto
	if not descripcion.is_empty():
		var detalle := Label.new()
		detalle.text = descripcion
		detalle.add_theme_color_override("font_color", Color("#BBA98A"))
		detalle.add_theme_font_size_override("font_size", 9)
		detalle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		datos.add_child(detalle)

	_boton_accion = Button.new()
	_boton_accion.name = "CommerceActionButton"
	MENU_LAYOUT.configurar_boton_accion_precio(_boton_accion, "Comprar" if modo == "comprar" else "Vender", "¤ %d" % _precio)
	_boton_accion.custom_minimum_size = Vector2(126 if not compacto else 0, 38)
	_boton_accion.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compacto else Control.SIZE_SHRINK_END
	_boton_accion.disabled = not accion_habilitada
	_boton_accion.pressed.connect(func() -> void:
		accion_solicitada.emit(_item.duplicate(true), _indice, _precio)
	)
	raiz.add_child(_boton_accion)
	PIXEL_UI_THEME.apply(_boton_accion, false)


func establecer_accion_habilitada(habilitada: bool) -> void:
	if is_instance_valid(_boton_accion):
		_boton_accion.disabled = not habilitada
