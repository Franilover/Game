extends RefCounted
class_name FurnitureMenuLayout

## Plantilla visual compartida para tienda, inventario y colocación de muebles.
## Mantiene superficies flotantes, paneles interiores, márgenes y tarjetas en
## las mismas proporciones sin mezclar la presentación con las transacciones.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

const MARGEN_PANEL := 8
const SEPARACION_PANEL := 8
const SEPARACION_TARJETAS := 6
const COLUMNAS_MUEBLES := 3
const TAMANO_TARJETA := Vector2(68.0, 76.0)
const ALTO_ICONO := 44.0


static func aplicar_superficie(panel: PanelContainer, rol: String = "floating") -> void:
	if not is_instance_valid(panel):
		return
	var rol_normalizado := rol.strip_edges().to_lower()
	if rol_normalizado not in ["floating", "button"]:
		rol_normalizado = "floating"
	panel.set_meta("ui_background_role", rol_normalizado)
	PIXEL_UI_THEME.apply(panel, false)


static func crear_selector_dos_paneles(
	padre: Control,
	ancho_lista: float = 196.0,
	alto_minimo: float = 270.0,
	columnas: int = COLUMNAS_MUEBLES
) -> Dictionary:
	if not is_instance_valid(padre):
		return {}

	var distribucion := HBoxContainer.new()
	distribucion.name = "FurnitureSelectorLayout"
	distribucion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	distribucion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	distribucion.add_theme_constant_override("separation", SEPARACION_PANEL)
	padre.add_child(distribucion)

	var panel_lista := _crear_panel_interior("FurnitureListPanel", Vector2(ancho_lista, alto_minimo))
	panel_lista.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	distribucion.add_child(panel_lista)

	var margen_lista := _crear_margen(panel_lista)
	var scroll_lista := ScrollContainer.new()
	scroll_lista.name = "FurnitureListScroll"
	scroll_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_lista.add_child(scroll_lista)

	var rejilla := GridContainer.new()
	rejilla.name = "FurnitureGrid"
	rejilla.columns = maxi(1, columnas)
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", SEPARACION_TARJETAS)
	rejilla.add_theme_constant_override("v_separation", SEPARACION_TARJETAS)
	scroll_lista.add_child(rejilla)

	var panel_detalle := _crear_panel_interior("FurnitureDetailPanel", Vector2(210.0, alto_minimo))
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	distribucion.add_child(panel_detalle)

	var margen_detalle := _crear_margen(panel_detalle)
	var scroll_detalle := ScrollContainer.new()
	scroll_detalle.name = "FurnitureDetailScroll"
	scroll_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_detalle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_detalle.add_child(scroll_detalle)

	var contenido_detalle := VBoxContainer.new()
	contenido_detalle.name = "FurnitureDetailContent"
	contenido_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido_detalle.add_theme_constant_override("separation", SEPARACION_PANEL)
	scroll_detalle.add_child(contenido_detalle)

	return {
		"container": distribucion,
		"list_panel": panel_lista,
		"list_margin": margen_lista,
		"list_scroll": scroll_lista,
		"list_content": rejilla,
		"detail_panel": panel_detalle,
		"detail_margin": margen_detalle,
		"detail_scroll": scroll_detalle,
		"detail_content": contenido_detalle
	}


static func crear_boton_mueble(
	textura: Texture2D,
	nombre: String,
	cantidad: int = 0,
	seleccionado: bool = false,
	grupo: ButtonGroup = null,
	tamano: Vector2 = TAMANO_TARJETA
) -> Button:
	var boton := Button.new()
	boton.custom_minimum_size = tamano
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.toggle_mode = grupo != null
	boton.button_group = grupo
	boton.button_pressed = seleccionado
	boton.text = ""

	var contenido := VBoxContainer.new()
	contenido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido.offset_left = 3.0
	contenido.offset_top = 3.0
	contenido.offset_right = -3.0
	contenido.offset_bottom = -3.0
	contenido.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido.add_theme_constant_override("separation", 2)
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(contenido)

	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(0.0, ALTO_ICONO)
	icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = textura
	contenido.add_child(icono)

	var etiqueta := Label.new()
	var sufijo_cantidad := " ×%d" % cantidad if cantidad > 0 else ""
	etiqueta.text = nombre.strip_edges() + sufijo_cantidad
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
	etiqueta.clip_text = true
	etiqueta.add_theme_font_size_override("font_size", 10)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido.add_child(etiqueta)

	PIXEL_UI_THEME.apply(boton, false)
	return boton


static func crear_superficie_detalle(padre: Control, tamano_icono: Vector2 = Vector2(108.0, 108.0)) -> TextureRect:
	var marco := PanelContainer.new()
	marco.name = "FurniturePreviewSurface"
	marco.custom_minimum_size = tamano_icono
	marco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	aplicar_superficie(marco, "button")
	padre.add_child(marco)

	var margen := _crear_margen(marco, 6)
	var imagen := TextureRect.new()
	imagen.name = "FurniturePreview"
	imagen.custom_minimum_size = tamano_icono - Vector2(12.0, 12.0)
	imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_child(imagen)
	return imagen


static func _crear_panel_interior(nombre: String, tamano_minimo: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = nombre
	panel.custom_minimum_size = tamano_minimo
	aplicar_superficie(panel, "floating")
	return panel


static func _crear_margen(padre: Control, cantidad: int = MARGEN_PANEL) -> MarginContainer:
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", cantidad)
	margen.add_theme_constant_override("margin_top", cantidad)
	margen.add_theme_constant_override("margin_right", cantidad)
	margen.add_theme_constant_override("margin_bottom", cantidad)
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	padre.add_child(margen)
	return margen
