extends RefCounted
class_name SelectorLayout

## Plantilla de distribución para selectores de objetos y estaciones de procesamiento.
## Fila superior: inventario y objeto seleccionado.
## Fila inferior: opciones disponibles y detalle de la opción seleccionada.

const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


static func crear(padre: Control, prefijo: String = "Selector") -> Dictionary:
	if not is_instance_valid(padre):
		return {}

	var nombre := prefijo.strip_edges()
	if nombre.is_empty():
		nombre = "Selector"

	var raiz := VBoxContainer.new()
	raiz.name = nombre + "Layout"
	raiz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raiz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	padre.add_child(raiz)

	# Primera fila: inventario ancho y una ficha compacta del objeto elegido.
	var fila_inventario := HBoxContainer.new()
	fila_inventario.name = nombre + "InventoryRow"
	fila_inventario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_inventario.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fila_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	raiz.add_child(fila_inventario)

	var panel_inventario := _crear_panel(
		fila_inventario,
		nombre + "InventoryPanel",
		Vector2(0.0, 116.0),
		true
	)
	var margen_inventario := MENU_LAYOUT.crear_margen_interior(
		panel_inventario,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		nombre + "InventoryMargin",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var scroll_inventario := ScrollContainer.new()
	scroll_inventario.name = nombre + "InventoryScroll"
	MENU_LAYOUT.aplicar_scroll(scroll_inventario)
	margen_inventario.add_child(scroll_inventario)

	var contenido_inventario := GridContainer.new()
	contenido_inventario.name = nombre + "InventoryGrid"
	contenido_inventario.columns = MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO
	contenido_inventario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_inventario.add_theme_constant_override("h_separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	contenido_inventario.add_theme_constant_override("v_separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	scroll_inventario.add_child(contenido_inventario)

	var panel_objeto := _crear_panel(
		fila_inventario,
		nombre + "SelectedItemPanel",
		Vector2(116.0, 116.0),
		false
	)
	var margen_objeto := MENU_LAYOUT.crear_margen_interior(
		panel_objeto,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		nombre + "SelectedItemMargin",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var contenido_objeto := VBoxContainer.new()
	contenido_objeto.name = nombre + "SelectedItemContent"
	contenido_objeto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_objeto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido_objeto.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido_objeto.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
	margen_objeto.add_child(contenido_objeto)

	# Segunda fila: el catálogo de opciones y su ficha ocupan todo el alto restante.
	var panel_inferior := _crear_panel(
		raiz,
		nombre + "WorkPanel",
		Vector2.ZERO,
		true
	)
	panel_inferior.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margen_inferior := MENU_LAYOUT.crear_margen_interior(
		panel_inferior,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		nombre + "WorkMargin",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var fila_trabajo := HBoxContainer.new()
	fila_trabajo.name = nombre + "WorkRow"
	fila_trabajo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_trabajo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fila_trabajo.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	margen_inferior.add_child(fila_trabajo)

	var panel_opciones := _crear_panel(
		fila_trabajo,
		nombre + "OptionsPanel",
		Vector2(0.0, 0.0),
		true
	)
	var margen_opciones := MENU_LAYOUT.crear_margen_interior(
		panel_opciones,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		nombre + "OptionsMargin",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var scroll_opciones := ScrollContainer.new()
	scroll_opciones.name = nombre + "OptionsScroll"
	MENU_LAYOUT.aplicar_scroll(scroll_opciones)
	margen_opciones.add_child(scroll_opciones)

	var contenido_opciones := GridContainer.new()
	contenido_opciones.name = nombre + "OptionsGrid"
	contenido_opciones.columns = MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO
	contenido_opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_opciones.add_theme_constant_override("h_separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	contenido_opciones.add_theme_constant_override("v_separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	scroll_opciones.add_child(contenido_opciones)

	var panel_detalle := _crear_panel(
		fila_trabajo,
		nombre + "DetailPanel",
		Vector2(0.0, 0.0),
		true
	)
	var margen_detalle := MENU_LAYOUT.crear_margen_interior(
		panel_detalle,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		nombre + "DetailMargin",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO,
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var scroll_detalle := ScrollContainer.new()
	scroll_detalle.name = nombre + "DetailScroll"
	MENU_LAYOUT.aplicar_scroll(scroll_detalle)
	margen_detalle.add_child(scroll_detalle)

	var contenido_detalle := VBoxContainer.new()
	contenido_detalle.name = nombre + "DetailContent"
	contenido_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido_detalle.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	scroll_detalle.add_child(contenido_detalle)

	return {
		"container": raiz,
		"inventory_row": fila_inventario,
		"inventory_panel": panel_inventario,
		"inventory_content": contenido_inventario,
		"selected_item_panel": panel_objeto,
		"selected_item_content": contenido_objeto,
		"work_panel": panel_inferior,
		"options_panel": panel_opciones,
		"options_content": contenido_opciones,
		"detail_panel": panel_detalle,
		"detail_content": contenido_detalle
	}


static func aplicar_a_fabricacion(raiz: Control) -> void:
	if not is_instance_valid(raiz):
		return
	var columna := raiz.get_node_or_null("Margin/Column") as VBoxContainer
	var fila_inventario := raiz.get_node_or_null("Margin/Column/AnvilTopRow") as HBoxContainer
	var panel_inventario := raiz.get_node_or_null("Margin/Column/AnvilTopRow/AnvilInventoryPanel") as PanelContainer
	var panel_objeto := raiz.get_node_or_null("Margin/Column/AnvilTopRow/AnvilSelectorPanel") as Control
	var panel_trabajo := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel") as Control
	var contenido_trabajo := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent") as HBoxContainer
	var panel_detalle := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel") as PanelContainer
	var lista_opciones := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/AnvilRecipesScroll/AnvilRecipesList") as VBoxContainer

	if is_instance_valid(columna):
		columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	if is_instance_valid(fila_inventario):
		fila_inventario.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		fila_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	if is_instance_valid(panel_inventario):
		panel_inventario.custom_minimum_size = Vector2(0.0, 116.0)
		panel_inventario.size_flags_vertical = Control.SIZE_FILL
	if is_instance_valid(panel_objeto):
		panel_objeto.size_flags_vertical = Control.SIZE_FILL
	if is_instance_valid(panel_trabajo):
		panel_trabajo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if is_instance_valid(contenido_trabajo):
		contenido_trabajo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contenido_trabajo.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	if is_instance_valid(panel_detalle):
		panel_detalle.custom_minimum_size = Vector2(MENU_LAYOUT.ANCHO_DETALLE_SERVICIO, 0.0)
		panel_detalle.size_flags_vertical = Control.SIZE_FILL
	if is_instance_valid(lista_opciones):
		lista_opciones.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		lista_opciones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)

	var scroll_opciones := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/AnvilRecipesScroll") as ScrollContainer
	if is_instance_valid(scroll_opciones):
		scroll_opciones.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var columna_inventario := raiz.get_node_or_null("Margin/Column/AnvilTopRow/AnvilInventoryPanel/AnvilInventoryMargin/AnvilInventoryColumn") as VBoxContainer
	if is_instance_valid(columna_inventario):
		columna_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
	var secciones_inventario := raiz.get_node_or_null("Margin/Column/AnvilTopRow/AnvilInventoryPanel/AnvilInventoryMargin/AnvilInventoryColumn/AnvilInventoryScroll/AnvilInventorySections") as BoxContainer
	if is_instance_valid(secciones_inventario):
		secciones_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
	var detalle_visual := raiz.get_node_or_null("Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals") as VBoxContainer
	if is_instance_valid(detalle_visual):
		detalle_visual.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)


static func _crear_panel(
	padre: Control,
	nombre: String,
	tamano_minimo: Vector2,
	expandir_horizontal: bool
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = nombre
	panel.custom_minimum_size = tamano_minimo
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expandir_horizontal else Control.SIZE_SHRINK_END
	panel.size_flags_vertical = Control.SIZE_FILL
	MENU_LAYOUT.aplicar_superficie(panel, "button")
	padre.add_child(panel)
	return panel
