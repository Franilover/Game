extends MarginContainer
class_name SelectorLayout

## Plantilla completa basada en Fabricación de Forja.
## Conserva sus tres secciones de inventario, slots arrastrables,
## filtro visual de compatibilidad y reparto vertical entre filas.

const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const INVENTORY_SLOT_SCENE: PackedScene = preload("res://scenes/ui/inventory/inventory_slot.tscn")

signal objeto_recibido(datos: Dictionary)

@onready var _columna: VBoxContainer = $Column
@onready var _fila_inventario: HBoxContainer = $Column/AnvilTopRow
@onready var _panel_inventario: PanelContainer = $Column/AnvilTopRow/AnvilInventoryPanel
@onready var _secciones_inventario: HBoxContainer = $Column/AnvilTopRow/AnvilInventoryPanel/AnvilInventoryMargin/AnvilInventoryColumn/AnvilInventoryScroll/AnvilInventorySections
@onready var _panel_selector: PanelContainer = $Column/AnvilTopRow/AnvilSelectorPanel
@onready var _titulo_selector: Label = $Column/AnvilTopRow/AnvilSelectorPanel/AnvilSelectorMargin/AnvilSelectorColumn/AnvilSelectorTitle
@onready var _slot_selector: Button = $Column/AnvilTopRow/AnvilSelectorPanel/AnvilSelectorMargin/AnvilSelectorColumn/AnvilDropSlot
@onready var _panel_opciones: PanelContainer = $Column/AnvilRecipesPanel
@onready var _contenido_opciones: HBoxContainer = $Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent
@onready var _scroll_opciones: ScrollContainer = $Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/AnvilRecipesScroll
@onready var _lista_opciones: VBoxContainer = $Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/AnvilRecipesScroll/AnvilRecipesList
@onready var _panel_detalle: PanelContainer = $Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel
@onready var _detalle: VBoxContainer = $Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn

var _inventario: Node = null
var _es_compatible: Callable = Callable()
var _buscar_catalogo: Callable = Callable()


func _ready() -> void:
	_aplicar_distribucion_base()
	_slot_selector.call("establecer_objeto", {}, "Muestra")
	if _slot_selector.has_signal("objeto_recibido"):
		_slot_selector.connect("objeto_recibido", _al_soltar_objeto)


func obtener_referencias() -> Dictionary:
	return {
		"selector": self,
		"inventory_sections": _secciones_inventario,
		"drop_slot": _slot_selector,
		"options_list": _lista_opciones,
		"detail_content": _detalle
	}


func configurar_inventario(
	inventario: Node,
	es_compatible: Callable,
	buscar_catalogo: Callable,
	titulo: String = "MUESTRA",
	placeholder: String = "Muestra"
) -> void:
	_inventario = inventario
	_es_compatible = es_compatible
	_buscar_catalogo = buscar_catalogo
	_titulo_selector.text = titulo
	if _slot_selector.has_method("establecer_objeto"):
		_slot_selector.call("establecer_objeto", {}, placeholder)
	_renderizar_inventario()


func establecer_objeto_seleccionado(datos: Dictionary, placeholder: String = "Muestra") -> void:
	if _slot_selector.has_method("establecer_objeto"):
		_slot_selector.call("establecer_objeto", datos, placeholder)


func obtener_lista_opciones() -> VBoxContainer:
	return _lista_opciones


func obtener_detalle() -> VBoxContainer:
	return _detalle


func limpiar_opciones() -> void:
	_limpiar_contenedor(_lista_opciones)
	_limpiar_contenedor(_detalle)


func mostrar_mensaje_opciones(texto: String) -> void:
	_limpiar_contenedor(_lista_opciones)
	var mensaje := Label.new()
	mensaje.text = texto
	mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista_opciones.add_child(mensaje)


func mostrar_mensaje_detalle(texto: String) -> void:
	_limpiar_contenedor(_detalle)
	var mensaje := Label.new()
	mensaje.text = texto
	mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(mensaje)


func crear_rejilla_opciones(columnas: int = 6) -> GridContainer:
	_limpiar_contenedor(_lista_opciones)
	var rejilla := GridContainer.new()
	rejilla.name = "SelectorOptionsGrid"
	rejilla.columns = maxi(1, columnas)
	rejilla.add_theme_constant_override("h_separation", 5)
	rejilla.add_theme_constant_override("v_separation", 5)
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_opciones.add_child(rejilla)
	return rejilla


func _renderizar_inventario() -> void:
	_limpiar_contenedor(_secciones_inventario)
	if not is_instance_valid(_inventario) or not _inventario.has_method("obtener_objetos"):
		return

	var objetos: Array[Dictionary] = _inventario.obtener_objetos()
	var nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]
	var capacidad_visible: int = objetos.size()
	var capacidad_variant: Variant = _inventario.get("slot_count")
	if capacidad_variant is int or capacidad_variant is float:
		capacidad_visible = maxi(int(capacidad_variant), capacidad_visible)
	var cantidad_grupos := ceili(float(capacidad_visible) / 6.0)
	for grupo in range(cantidad_grupos):
		var marco := Button.new()
		marco.name = "Marco_" + str(grupo)
		marco.text = ""
		marco.focus_mode = Control.FOCUS_NONE
		marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco.custom_minimum_size = Vector2(136, 104)
		marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		marco.add_theme_stylebox_override("normal", PIXEL_UI_THEME.button_surface_style())
		marco.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
		marco.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())
		marco.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_secciones_inventario.add_child(marco)

		var columna := VBoxContainer.new()
		columna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		columna.offset_left = MENU_LAYOUT.MARGEN_INTERIOR_GRUPO
		columna.offset_top = MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO
		columna.offset_right = -MENU_LAYOUT.MARGEN_INTERIOR_GRUPO
		columna.offset_bottom = -MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO
		columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
		columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco.add_child(columna)

		var titulo := Label.new()
		titulo.text = nombres_grupo[grupo] if grupo < nombres_grupo.size() else "RESERVA " + str(grupo - 2)
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.add_theme_font_size_override("font_size", 10)
		titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
		columna.add_child(titulo)

		var rejilla := GridContainer.new()
		rejilla.columns = 3
		rejilla.add_theme_constant_override("h_separation", 3)
		rejilla.add_theme_constant_override("v_separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
		columna.add_child(rejilla)

		for posicion in range(6):
			var indice := grupo * 6 + posicion
			var slot := INVENTORY_SLOT_SCENE.instantiate() as Button
			if not is_instance_valid(slot):
				continue
			slot.set_meta("inventory_index", indice)
			slot.set_meta("inventory_container", "jugador")
			rejilla.add_child(slot)
			if indice < objetos.size() and slot.has_method("configurar"):
				var objeto := objetos[indice]
				slot.call("configurar", objeto)
				var compatible := _objeto_es_compatible(objeto)
				# La opacidad y el arrastre siguen el mismo criterio de Fabricación.
				slot.modulate = Color(1, 1, 1, 1) if compatible else Color(1, 1, 1, 0.18)
			else:
				slot.modulate = Color(1, 1, 1, 0.10)


func _objeto_es_compatible(objeto: Dictionary) -> bool:
	if objeto.is_empty() or not _es_compatible.is_valid():
		return false
	if bool(_es_compatible.call(objeto)):
		return true
	if not _buscar_catalogo.is_valid():
		return false
	var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
	if item_id.is_empty():
		return false
	var canonico_variant: Variant = _buscar_catalogo.call(item_id)
	if canonico_variant is Dictionary:
		return bool(_es_compatible.call(canonico_variant as Dictionary))
	return false


func _al_soltar_objeto(datos: Dictionary) -> void:
	objeto_recibido.emit(datos.duplicate(true))


func _aplicar_distribucion_base() -> void:
	# Misma jerarquía y proporciones que Crafting/Fabricación, sin ajustar su escena.
	_columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	_fila_inventario.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_fila_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	_panel_inventario.custom_minimum_size = Vector2(0.0, 116.0)
	_panel_inventario.size_flags_vertical = Control.SIZE_FILL
	_panel_selector.size_flags_vertical = Control.SIZE_FILL
	_panel_opciones.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contenido_opciones.size_flags_vertical = Control.SIZE_FILL
	_panel_detalle.custom_minimum_size = Vector2(MENU_LAYOUT.ANCHO_DETALLE_SERVICIO, 0.0)
	_panel_detalle.size_flags_vertical = Control.SIZE_FILL
	_scroll_opciones.size_flags_vertical = Control.SIZE_FILL
	_lista_opciones.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_lista_opciones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)

	for nombre in ["AnvilInventoryMargin", "AnvilSelectorMargin", "AnvilRecipesMargin", "DetailMargin"]:
		var margen := find_child(nombre, true, false) as MarginContainer
		if not is_instance_valid(margen):
			continue
		for lado in ["margin_left", "margin_right"]:
			margen.add_theme_constant_override(lado, MENU_LAYOUT.MARGEN_PANEL_INTERNO)
		for lado in ["margin_top", "margin_bottom"]:
			margen.add_theme_constant_override(lado, MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO)

	var columna_inventario := find_child("AnvilInventoryColumn", true, false) as VBoxContainer
	if is_instance_valid(columna_inventario):
		columna_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
	_secciones_inventario.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO)
	_contenido_opciones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	_detalle.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)

	for nombre in ["AnvilInventoryPanel", "AnvilSelectorPanel", "AnvilRecipesPanel", "DetailPanel"]:
		var panel := find_child(nombre, true, false) as PanelContainer
		if is_instance_valid(panel):
			MENU_LAYOUT.aplicar_superficie(panel, "button")


func _limpiar_contenedor(contenedor: Control) -> void:
	for hijo in contenedor.get_children():
		contenedor.remove_child(hijo)
		hijo.queue_free()
