extends Control

class_name CraftingUI

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const ANVIL_MINIGAME_SCENE: PackedScene = preload("res://scenes/ui/crafting/anvil_forging_minigame.tscn")
const INVENTORY_SLOT_SCENE: PackedScene = preload("res://scenes/ui/inventory/inventory_slot.tscn")
const ESPADAS_EXCLUIDAS_ESTACIONES := [
	"2eac0eb8-c33a-47ed-a7b6-dd0342d55ee8", # Espada de Madera
	"2655370c-2cf7-410e-8a3f-945feb3214d2" # Espada de Piedra
]
var _recetas: Array[Dictionary] = []
@onready var _lista: VBoxContainer = $Margin/Column/Content/RecipeScroll/RecipeList
@onready var _lista_scroll: ScrollContainer = $Margin/Column/Content/RecipeScroll
@onready var _contenido: HBoxContainer = $Margin/Column/Content
var _layout_refresh_queued: bool = false
@onready var _estado: Label = $Margin/Column/Status
@onready var _anvil_top_row: HBoxContainer = $Margin/Column/AnvilTopRow
@onready var _anvil_inventory_panel: PanelContainer = $Margin/Column/AnvilTopRow/AnvilInventoryPanel
@onready var _anvil_inventory_sections: HBoxContainer = $Margin/Column/AnvilTopRow/AnvilInventoryPanel/AnvilInventoryMargin/AnvilInventoryColumn/AnvilInventoryScroll/AnvilInventorySections
@onready var _anvil_recipes_content: HBoxContainer = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent
@onready var _recipe_scroll_panel: ScrollContainer = $Margin/Column/Content/RecipeScroll
@onready var _detalle_nombre: Label = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeName
@onready var _detalle_icono: TextureRect = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals/OutputButton/RecipeIcon
@onready var _boton_resultado: Button = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals/OutputButton
@onready var _detalle_ingredientes: GridContainer = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals/Ingredients
@onready var _boton_craftear: Button = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/CraftButton
@onready var _panel_detalle: PanelContainer = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel
@onready var _detalle_visuales: HBoxContainer = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals
@onready var _anvil_drop_slot: Button = $Margin/Column/AnvilTopRow/AnvilSelectorPanel/AnvilSelectorMargin/AnvilSelectorColumn/AnvilDropSlot
@onready var _anvil_recipes_list: VBoxContainer = $Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/AnvilRecipesScroll/AnvilRecipesList
var _mineral_yunque: Dictionary = {}
var _receta_seleccionada: Dictionary = {}
var _tarjeta_receta_seleccionada: Button = null
var _inventory: Node = null
var _world_items: GarliaWorldItems = null
var _estacion_filtro: String = ""


func configurar(inventario: Node, world_items: GarliaWorldItems = null, estacion_filtro: String = "") -> void:
	_estacion_filtro = estacion_filtro.strip_edges().to_lower()
	var modo_yunque := _estacion_filtro == "forja"
	# El panel de detalle es compartido, pero debe vivir dentro del contenedor visible
	# de cada modo: Content para el inventario y AnvilRecipesContent para la forja.
	var destino_detalle: Node = _anvil_recipes_content if modo_yunque else _contenido
	if _panel_detalle.get_parent() != destino_detalle:
		_panel_detalle.reparent(destino_detalle)
	_anvil_top_row.visible = modo_yunque
	# En la forja el estado de ayuda no aporta información: ocultarlo libera
	# esa franja para que inventario y recetas aprovechen el alto disponible.
	_estado.visible = not modo_yunque
	$Margin/Column/AnvilRecipesPanel.visible = modo_yunque
	_anvil_inventory_panel.visible = modo_yunque
	_recipe_scroll_panel.visible = not modo_yunque
	$Margin/Column/Content.visible = not modo_yunque
	_panel_detalle.custom_minimum_size.x = 210.0
	_panel_detalle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_anvil_drop_slot.visible = modo_yunque
	_detalle_visuales.visible = not modo_yunque
	_boton_craftear.visible = not modo_yunque
	if modo_yunque:
		_mineral_yunque.clear()
		_anvil_drop_slot.call("establecer_mineral", {})
	if is_instance_valid(_inventory) and _inventory != inventario:
		var conexion_anterior := Callable(self, "_al_inventario_cambiado")
		for senal_anterior in ["inventory_changed", "inventario_cambio"]:
			if _inventory.has_signal(senal_anterior) and _inventory.is_connected(senal_anterior, conexion_anterior):
				_inventory.disconnect(senal_anterior, conexion_anterior)
	_inventory = inventario
	if is_instance_valid(_inventory):
		var conexion_inventario := Callable(self, "_al_inventario_cambiado")
		for senal_inventario in ["inventory_changed", "inventario_cambio"]:
			if _inventory.has_signal(senal_inventario) and not _inventory.is_connected(senal_inventario, conexion_inventario):
				_inventory.connect(senal_inventario, conexion_inventario)
	_world_items = world_items
	_panel_detalle.visible = true
	_boton_craftear.text = "Procesar" if _estacion_filtro == "horno" else "Fabricar"
	_detalle_nombre.visible = false
	if _world_items != null and is_instance_valid(_world_items):
		if not _world_items.catalogo_cargado.is_connected(_al_catalogo_cargado):
			_world_items.catalogo_cargado.connect(_al_catalogo_cargado)
		if not _world_items.recetas_cargadas.is_connected(_al_recetas_cargadas):
			_world_items.recetas_cargadas.connect(_al_recetas_cargadas)
		_recetas = _world_items.obtener_recetas()
		if _world_items.recetas_disponibles:
			call_deferred("_renderizar_recetas")
	elif is_instance_valid(_estado):
		_estado.text = "No se ha conectado el catálogo compartido."
	if modo_yunque:
		call_deferred("_inicializar_vista_yunque")


func _ready() -> void:
	set_process_mode(Node.PROCESS_MODE_ALWAYS)
	if not GameState.habilidades_actualizadas.is_connected(_al_habilidades_actualizadas):
		GameState.habilidades_actualizadas.connect(_al_habilidades_actualizadas)
	PIXEL_UI_THEME.apply(self, false)
	PIXEL_UI_THEME.apply(_boton_resultado, false)
	PIXEL_UI_THEME.apply(_anvil_drop_slot, false)
	_aplicar_estilos_superficie_tema()
	_boton_craftear.text = "Fabricar"
	_boton_craftear.pressed.connect(_craftear_seleccionado)
	if _anvil_drop_slot.has_signal("objeto_recibido"):
		_anvil_drop_slot.connect("objeto_recibido", Callable(self, "_al_soltar_mineral_yunque"))
	_panel_detalle.visible = true
	clip_contents = true
	_contenido.clip_contents = true
	_lista_scroll.clip_contents = true
	_anvil_inventory_panel.clip_contents = true
	$Margin/Column/AnvilTopRow/AnvilInventoryPanel/AnvilInventoryMargin/AnvilInventoryColumn/AnvilInventoryScroll.clip_contents = true
	_contenido.resized.connect(_programar_ajuste_columnas_recetas)
	_lista.resized.connect(_programar_ajuste_columnas_recetas)
	_lista_scroll.resized.connect(_programar_ajuste_columnas_recetas)
	_programar_ajuste_columnas_recetas()
	# Las recetas se cargan y cachean desde GarliaWorldItems.


func refresh_ui_theme() -> void:
	PIXEL_UI_THEME.apply(self, false, true)
	PIXEL_UI_THEME.apply(_anvil_drop_slot, false, true)
	_aplicar_estilos_superficie_tema()


func _aplicar_estilos_superficie_tema() -> void:
	var estilo_boton := PIXEL_UI_THEME.button_surface_style()
	if estilo_boton == null:
		return
	if is_instance_valid(_panel_detalle):
		var estilo_detalle := PIXEL_UI_THEME.floating_surface_style() if _estacion_filtro == "horno" else estilo_boton
		if estilo_detalle != null:
			_panel_detalle.add_theme_stylebox_override("panel", estilo_detalle)
	for node in find_children("Categoria_*", "PanelContainer", true, false):
		(node as PanelContainer).add_theme_stylebox_override("panel", estilo_boton)


func _receta_habilitada_por_habilidad(receta: Dictionary) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	if not bool(propiedades.get("requiere_habilidad", false)):
		return true
	var receta_id := str(receta.get("id", receta.get("receta_id", ""))).strip_edges()
	return GameState.esta_receta_desbloqueada_por_habilidad(receta_id)


func _al_recetas_cargadas(nuevas_recetas: Array) -> void:
	_recetas.clear()
	for receta_variant in nuevas_recetas:
		if receta_variant is Dictionary:
			_recetas.append((receta_variant as Dictionary).duplicate(true))
	_renderizar_recetas()


func _al_catalogo_cargado(_items: Array) -> void:
	_renderizar_recetas()


func _inicializar_vista_yunque() -> void:
	if not is_inside_tree() or _estacion_filtro != "forja":
		return
	_renderizar_inventario_yunque()
	_renderizar_recetas_yunque()


func _al_inventario_cambiado() -> void:
	if _estacion_filtro == "forja":
		_renderizar_inventario_yunque()
		_renderizar_recetas_yunque()
		if not _receta_seleccionada.is_empty():
			_actualizar_panel_detalle()
		return
	if not _receta_seleccionada.is_empty():
		_actualizar_panel_detalle()
	for resumen_variant in _lista.find_children("RecipeMaterials", "Label", true, false):
		var resumen := resumen_variant as Label
		var receta_variant: Variant = resumen.get_meta("receta", {})
		if receta_variant is Dictionary:
			resumen.text = _resumen_materiales_receta(receta_variant as Dictionary)


func _al_habilidades_actualizadas() -> void:
	# El catálogo es compartido; re-renderizar sólo al cambiar el progreso.
	_renderizar_recetas()


func _renderizar_recetas() -> void:
	if _lista == null:
		push_error("Crafting[%s]: RecipeList no existe; no se puede renderizar." % str(get_instance_id()))
		return

	print("Crafting[%s]: renderizando %d recetas." % [str(get_instance_id()), _recetas.size()])
	for child in _lista.get_children():
		child.queue_free()

	_receta_seleccionada.clear()
	_tarjeta_receta_seleccionada = null
	_actualizar_panel_detalle()
	if _estacion_filtro == "forja":
		_renderizar_inventario_yunque()
		_renderizar_recetas_yunque()
		call_deferred("_ajustar_columnas_recetas")
		return
	if _recetas.is_empty():
		_estado.text = "Sin recetas"
		return

	_estado.text = ""
	var grupos: Dictionary = {}
	var recetas_bloqueadas_por_habilidad := 0
	for receta in _recetas:
		if _es_espada_excluida_de_estacion(receta):
			continue
		# Las recetas ligadas a un edificio/actividad se muestran sólo en su estación.
		if _es_receta_exclusiva_estacion(receta):
			continue
		if not _receta_habilitada_por_habilidad(receta):
			recetas_bloqueadas_por_habilidad += 1
			continue
		var resultado_variant: Variant = receta.get("resultado", {})
		var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
		var item_resultado := _buscar_item_catalogo(str(resultado.get("item_id", "")))
		var categoria_variant: Variant = item_resultado.get("categoria", {})
		var categoria: Dictionary = categoria_variant as Dictionary if categoria_variant is Dictionary else {}
		var clave := str(categoria.get("clave", "")).strip_edges().to_lower()
		var nombre_categoria := str(categoria.get("nombre", ""))
		if clave.is_empty():
			clave = str(receta.get("categoria", "sin_categoria")).strip_edges().to_lower()
		if nombre_categoria.is_empty():
			nombre_categoria = str(receta.get("categoria", "Otras recetas")).replace("_", " ").capitalize()
		if clave.is_empty():
			clave = "sin_categoria"
		if not grupos.has(clave):
			grupos[clave] = {
				"nombre": nombre_categoria,
				"orden": int(categoria.get("orden", 999)),
				"recetas": []
			}
		(grupos[clave]["recetas"] as Array).append(receta)

	if grupos.is_empty():
		_estado.text = (
			"Hay recetas reservadas que requieren aprender una técnica."
			if recetas_bloqueadas_por_habilidad > 0
			else "Sin recetas generales. Consulta la estación correspondiente."
		)
		return

	var claves: Array = grupos.keys()
	claves.sort_custom(func(a: Variant, b: Variant) -> bool:
		var grupo_a: Dictionary = grupos[a]
		var grupo_b: Dictionary = grupos[b]
		var orden_a := int(grupo_a.get("orden", 999))
		var orden_b := int(grupo_b.get("orden", 999))
		if orden_a == orden_b:
			return str(grupo_a.get("nombre", a)) < str(grupo_b.get("nombre", b))
		return orden_a < orden_b
	)

	for clave_variant in claves:
		var grupo: Dictionary = grupos[clave_variant]
		# Cada categoría tiene una única superficie de botón que agrupa
		# visualmente su título y todas sus recetas.
		var seccion := PanelContainer.new()
		seccion.name = "Categoria_" + str(clave_variant)
		seccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fondo_categoria := PIXEL_UI_THEME.floating_surface_style() if _estacion_filtro == "horno" else PIXEL_UI_THEME.button_surface_style()
		if fondo_categoria != null:
			seccion.add_theme_stylebox_override("panel", fondo_categoria)
		_lista.add_child(seccion)

		var margen_categoria := MarginContainer.new()
		margen_categoria.add_theme_constant_override("margin_left", 7)
		margen_categoria.add_theme_constant_override("margin_top", 6)
		margen_categoria.add_theme_constant_override("margin_right", 7)
		margen_categoria.add_theme_constant_override("margin_bottom", 6)
		seccion.add_child(margen_categoria)

		var contenido_categoria := VBoxContainer.new()
		contenido_categoria.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		contenido_categoria.add_theme_constant_override("separation", 5)
		margen_categoria.add_child(contenido_categoria)

		var encabezado := Label.new()
		encabezado.name = "CategoryHeading"
		encabezado.text = str(grupo.get("nombre", "Sin categoría")).to_upper()
		encabezado.custom_minimum_size = Vector2(0, 20)
		encabezado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		encabezado.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		encabezado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		encabezado.add_theme_color_override("font_color", Color("#E6D0A6"))
		encabezado.add_theme_font_size_override("font_size", 12)
		contenido_categoria.add_child(encabezado)

		var rejilla := GridContainer.new()
		rejilla.name = "RecipeGrid"
		rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rejilla.columns = 3
		rejilla.add_theme_constant_override("h_separation", 6)
		rejilla.add_theme_constant_override("v_separation", 6)
		contenido_categoria.add_child(rejilla)
		for receta_variant in grupo.get("recetas", []) as Array:
			if receta_variant is Dictionary:
				_crear_tarjeta_receta(receta_variant as Dictionary, rejilla)

	call_deferred("_ajustar_columnas_recetas")


func _renderizar_inventario_yunque() -> void:
	for hijo in _anvil_inventory_sections.get_children():
		_anvil_inventory_sections.remove_child(hijo)
		hijo.queue_free()
	if _inventory == null or not _inventory.has_method("obtener_objetos"):
		return

	var objetos: Array[Dictionary] = _inventory.obtener_objetos()
	var nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]
	var capacidad_visible: int = objetos.size()
	var capacidad_variant: Variant = _inventory.get("slot_count")
	if capacidad_variant is int or capacidad_variant is float:
		capacidad_visible = maxi(int(capacidad_variant), capacidad_visible)
	var cantidad_grupos := ceili(float(capacidad_visible) / 6.0)
	for grupo in range(cantidad_grupos):
		var marco := Button.new()
		marco.name = "Marco_" + str(grupo)
		marco.text = ""
		marco.focus_mode = Control.FOCUS_NONE
		marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco.custom_minimum_size = Vector2(136, 120)
		marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		marco.add_theme_stylebox_override("normal", PIXEL_UI_THEME.button_surface_style())
		marco.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
		marco.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())
		marco.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_anvil_inventory_sections.add_child(marco)
		var columna := VBoxContainer.new()
		columna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		columna.offset_left = 5
		columna.offset_top = 5
		columna.offset_right = -5
		columna.offset_bottom = -5
		columna.add_theme_constant_override("separation", 3)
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
		rejilla.add_theme_constant_override("v_separation", 5)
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
				slot.call("configurar", objetos[indice])


func _al_soltar_mineral_yunque(datos: Dictionary) -> void:
	var objeto := datos.duplicate(true)
	var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
	var canonico := _buscar_item_catalogo(item_id)
	for clave in ["categoria_clave", "tipo", "tipo_objeto", "propiedades_game", "propiedades", "propiedades_fisicas", "nombre"]:
		if not canonico.has(clave):
			continue
		var valor_actual: Variant = objeto.get(clave, null)
		if clave in ["propiedades_game", "propiedades", "propiedades_fisicas"] and valor_actual is Dictionary and canonico[clave] is Dictionary:
			var combinadas: Dictionary = (canonico[clave] as Dictionary).duplicate(true)
			for propiedad in (valor_actual as Dictionary).keys():
				if not combinadas.has(propiedad):
					combinadas[propiedad] = (valor_actual as Dictionary)[propiedad]
			objeto[clave] = combinadas
			continue
		var vacio := valor_actual == null
		if valor_actual is String:
			vacio = str(valor_actual).strip_edges().is_empty()
		if vacio:
			objeto[clave] = canonico[clave].duplicate(true) if canonico[clave] is Dictionary else canonico[clave]
	if not _es_mineral_yunque(objeto):
		_mineral_yunque.clear()
		_receta_seleccionada.clear()
		_tarjeta_receta_seleccionada = null
		_anvil_drop_slot.call("establecer_mineral", {})
		_estado.text = "Coloca un mineral para consultar las piezas."
		_renderizar_recetas_yunque()
		_actualizar_panel_detalle()
		return
	_mineral_yunque = objeto
	_receta_seleccionada.clear()
	_tarjeta_receta_seleccionada = null
	_anvil_drop_slot.call("establecer_mineral", _mineral_yunque)
	_renderizar_recetas_yunque()
	_actualizar_panel_detalle()


func _es_mineral_yunque(datos: Dictionary) -> bool:
	if datos.is_empty():
		return false
	var categoria := str(datos.get("categoria_clave", "")).to_lower()
	var tipo := str(datos.get("tipo", datos.get("tipo_objeto", ""))).to_lower()
	var propiedades := _propiedades_item_yunque(datos)
	var estado := str(propiedades.get("estado", "")).to_lower()
	var familia := str(propiedades.get("familia", "")).to_lower()
	return (
		categoria.contains("mineral")
		or tipo.contains("mineral")
		or estado == "mineral"
		or familia == "mineral"
	)


func _propiedades_item_yunque(datos: Dictionary) -> Dictionary:
	var propiedades_game: Variant = datos.get("propiedades_game", {})
	if propiedades_game is Dictionary and not (propiedades_game as Dictionary).is_empty():
		return propiedades_game as Dictionary
	var propiedades: Variant = datos.get("propiedades", {})
	if propiedades is Dictionary and not (propiedades as Dictionary).is_empty():
		return propiedades as Dictionary
	var fisicas_variant: Variant = datos.get("propiedades_fisicas", {})
	if fisicas_variant is Dictionary:
		return fisicas_variant as Dictionary
	return {}


func _material_de_item_yunque(item_id: String) -> String:
	var item := _buscar_item_catalogo(item_id)
	if item.is_empty():
		return ""
	var propiedades := _propiedades_item_yunque(item)
	var material := str(propiedades.get("material", "")).strip_edges().to_lower()
	if not material.is_empty():
		return material
	var fisicas_variant: Variant = item.get("propiedades_fisicas", {})
	if fisicas_variant is Dictionary:
		return str((fisicas_variant as Dictionary).get("material", "")).strip_edges().to_lower()
	return ""


func _receta_corresponde_al_mineral_yunque(receta: Dictionary) -> bool:
	if _mineral_yunque.is_empty():
		return false
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	var estacion := str(propiedades.get("estacion", "")).strip_edges().to_lower()
	var tipo_proceso := str(propiedades.get("tipo_proceso", "")).strip_edges().to_lower()
	if estacion != "forja" or tipo_proceso != "forjado":
		return false
	var material := str(_propiedades_item_yunque(_mineral_yunque).get("material", "")).strip_edges().to_lower()
	if material.is_empty():
		return false
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array:
		return false
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			continue
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		if item_id == str(_mineral_yunque.get("item_id", _mineral_yunque.get("id", ""))).strip_edges():
			return true
		if _material_de_item_yunque(item_id) == material:
			return true
	var resultado_variant: Variant = receta.get("resultado", {})
	if resultado_variant is Dictionary:
		var resultado := resultado_variant as Dictionary
		if _material_de_item_yunque(str(resultado.get("item_id", ""))) == material:
			return true
	return false


func _renderizar_recetas_yunque() -> void:
	for hijo in _anvil_recipes_list.get_children():
		_anvil_recipes_list.remove_child(hijo)
		hijo.queue_free()
	if _mineral_yunque.is_empty():
		_estado.text = "Arrastra un mineral del inventario al hueco."
		return
	var rejilla := GridContainer.new()
	rejilla.name = "AnvilRecipeGrid"
	rejilla.columns = 6
	rejilla.add_theme_constant_override("h_separation", 5)
	rejilla.add_theme_constant_override("v_separation", 5)
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anvil_recipes_list.add_child(rejilla)
	var encontradas := 0
	for receta in _recetas:
		if _es_espada_excluida_de_estacion(receta):
			continue
		if not _receta_habilitada_por_habilidad(receta):
			continue
		if not _receta_corresponde_al_mineral_yunque(receta):
			continue
		_crear_tarjeta_receta(receta, rejilla)
		encontradas += 1
	if encontradas == 0:
		_estado.text = "No hay piezas disponibles para este mineral."
	else:
		_estado.text = ""


func _crear_tarjeta_receta(receta: Dictionary, rejilla: GridContainer) -> void:
	var panel := Button.new()
	var modo_tarjeta_forja := _estacion_filtro in ["forja", "horno"]
	var modo_tarjeta_yunque := _estacion_filtro == "forja"
	var modo_tarjeta_horno := _estacion_filtro == "horno"
	var lado_tarjeta := 76.0 if DisplayServer.is_touchscreen_available() or get_viewport().get_visible_rect().size.x < 760.0 else 64.0
	panel.custom_minimum_size = Vector2(100.0, 84.0) if modo_tarjeta_horno else Vector2.ONE * lado_tarjeta
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if modo_tarjeta_horno else Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.name = "CraftingRecipeButton"
	panel.tooltip_text = ""
	panel.text = ""
	panel.toggle_mode = true
	panel.pressed.connect(func() -> void:
		_seleccionar_receta(receta, panel)
	)
	rejilla.add_child(panel)
	PIXEL_UI_THEME.apply(panel, false)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var nombre_resultado := str(resultado.get("nombre", receta.get("nombre", "Objeto"))).strip_edges()
	var item_resultado := _buscar_item_catalogo(str(resultado.get("item_id", "")))
	if item_resultado.is_empty():
		item_resultado = _buscar_item_catalogo_por_nombre(nombre_resultado)
	if not item_resultado.is_empty():
		nombre_resultado = str(item_resultado.get("nombre", nombre_resultado))
	var datos_icono := item_resultado.duplicate(true)
	if datos_icono.is_empty():
		datos_icono = {"nombre": nombre_resultado}
	var textura_resultado := ITEM_ICON_RESOLVER.obtener_icono(datos_icono)

	if modo_tarjeta_yunque:
		# En el yunque la cuadrícula representa cada fabricación sólo con su icono.
		var icono_yunque := TextureRect.new()
		icono_yunque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icono_yunque.offset_left = 7.0
		icono_yunque.offset_top = 7.0
		icono_yunque.offset_right = -7.0
		icono_yunque.offset_bottom = -7.0
		icono_yunque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono_yunque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono_yunque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icono_yunque.texture = textura_resultado
		icono_yunque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icono_yunque)
		return

	if modo_tarjeta_forja:
		var contenido_tarjeta := VBoxContainer.new()
		contenido_tarjeta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		contenido_tarjeta.add_theme_constant_override("separation", 4)
		contenido_tarjeta.alignment = BoxContainer.ALIGNMENT_CENTER
		contenido_tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(contenido_tarjeta)
		if textura_resultado != null:
			var icono := TextureRect.new()
			icono.custom_minimum_size = Vector2(0, 38 if modo_tarjeta_horno else 42)
			icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icono.texture = textura_resultado
			icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contenido_tarjeta.add_child(icono)
		if modo_tarjeta_horno:
			var ingredientes_visual := HBoxContainer.new()
			ingredientes_visual.alignment = BoxContainer.ALIGNMENT_CENTER
			ingredientes_visual.add_theme_constant_override("separation", 5)
			ingredientes_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contenido_tarjeta.add_child(ingredientes_visual)
			var requisitos_visual := _obtener_requisitos_agregados(receta)
			if bool(requisitos_visual.get("valida", false)):
				for requisito_variant in requisitos_visual.get("requisitos", []) as Array:
					var requisito := requisito_variant as Dictionary
					var item_material := _buscar_item_catalogo(str(requisito.get("item_id", "")))
					var textura_material := ITEM_ICON_RESOLVER.obtener_icono(item_material)
					if textura_material == null:
						continue
					var icono_material := TextureRect.new()
					icono_material.custom_minimum_size = Vector2(22, 22)
					icono_material.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					icono_material.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					icono_material.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					icono_material.texture = textura_material
					icono_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
					ingredientes_visual.add_child(icono_material)
		else:
			var titulo := Label.new()
			titulo.text = nombre_resultado
			titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			titulo.add_theme_font_size_override("font_size", 11)
			titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contenido_tarjeta.add_child(titulo)
		return

	if textura_resultado != null:
		var icono := TextureRect.new()
		icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var margen_icono := 6.0 if lado_tarjeta > 64.0 else 5.0
		icono.offset_left = margen_icono
		icono.offset_top = margen_icono
		icono.offset_right = -margen_icono
		icono.offset_bottom = -margen_icono
		icono.custom_minimum_size = Vector2.ONE * (lado_tarjeta - margen_icono * 2.0)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icono.texture = textura_resultado
		panel.add_child(icono)


func _resumen_materiales_receta(receta: Dictionary) -> String:
	var requisitos := _obtener_requisitos_agregados(receta)
	if not bool(requisitos.get("valida", false)):
		return "Materiales no disponibles"
	var items: Array[Dictionary] = []
	if _inventory != null:
		items = _inventory.obtener_objetos()
	var partes: Array[String] = []
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		var item_id := str(requisito.get("item_id", ""))
		var cantidad := int(requisito.get("cantidad", 0))
		var disponible := _obtener_cantidad_item(items, item_id)
		partes.append("%d × %s  (%d disponibles)" % [cantidad, _nombre_item(item_id), disponible])
	return "\n".join(partes)


func _programar_ajuste_columnas_recetas() -> void:
	if _layout_refresh_queued or not is_inside_tree():
		return
	_layout_refresh_queued = true
	call_deferred("_ajustar_columnas_despues_de_layout")


func _ajustar_columnas_despues_de_layout() -> void:
	# Esperar a que el HBox redistribuya el ancho al ocultar/mostrar el detalle.
	await get_tree().process_frame
	_layout_refresh_queued = false
	if is_inside_tree():
		_ajustar_columnas_recetas()


func _ajustar_columnas_recetas() -> void:
	if not is_instance_valid(_lista):
		return
	var ancho := _lista.size.x
	if ancho <= 0.0:
		return
	if _estacion_filtro == "forja":
		var columnas_inventario := clampi(floori((ancho + 5.0) / 53.0), 2, 6)
		for rejilla_variant in _lista.find_children("AnvilInventoryGrid", "GridContainer", true, false):
			(rejilla_variant as GridContainer).columns = columnas_inventario
		return
	var tactil := DisplayServer.is_touchscreen_available() or get_viewport().get_visible_rect().size.x < 760.0
	var lado_tarjeta := 76.0 if tactil else 64.0
	var separacion := 6.0 if tactil else 4.0
	var columnas := clampi(floori((ancho + separacion) / (110.0 + separacion)), 2, 6) if _estacion_filtro == "horno" else clampi(floori((ancho + separacion) / (lado_tarjeta + separacion)), 2 if tactil and ancho >= 170.0 else 1, 6)
	for rejilla_variant in _lista.find_children("RecipeGrid", "GridContainer", true, false):
		var rejilla := rejilla_variant as GridContainer
		rejilla.columns = columnas
		for tarjeta_variant in rejilla.get_children():
			if tarjeta_variant is Button:
				var tarjeta := tarjeta_variant as Button
				tarjeta.custom_minimum_size = Vector2(100.0, 84.0) if _estacion_filtro == "horno" else Vector2.ONE * lado_tarjeta


func _seleccionar_receta(receta: Dictionary, tarjeta: Button) -> void:
	if is_instance_valid(_tarjeta_receta_seleccionada) and _tarjeta_receta_seleccionada != tarjeta:
		_tarjeta_receta_seleccionada.set_pressed_no_signal(false)
	_tarjeta_receta_seleccionada = tarjeta
	if is_instance_valid(_tarjeta_receta_seleccionada):
		_tarjeta_receta_seleccionada.set_pressed_no_signal(true)
	_receta_seleccionada = receta.duplicate(true)
	_actualizar_panel_detalle()


func _actualizar_panel_detalle() -> void:
	if _detalle_nombre == null:
		return
	if _receta_seleccionada.is_empty():
		# La columna derecha permanece reservada desde que se abre la pestaña.
		# Seleccionar una receta sólo rellena este panel; nunca altera el layout.
		_panel_detalle.visible = true
		_detalle_visuales.visible = _estacion_filtro != "forja"
		_boton_craftear.visible = _estacion_filtro != "forja"
		_detalle_nombre.text = ""
		_detalle_icono.texture = null
		_limpiar_detalle_materiales()
		_rellenar_huecos_materiales()
		_boton_craftear.disabled = true
		return
	_panel_detalle.visible = true
	_detalle_visuales.visible = true
	_boton_craftear.visible = true

	_detalle_nombre.text = ""
	var resultado_variant: Variant = _receta_seleccionada.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var nombre_resultado := str(resultado.get("nombre", _receta_seleccionada.get("nombre", "")))
	var item_resultado := _buscar_item_catalogo(str(resultado.get("item_id", "")))
	if item_resultado.is_empty():
		item_resultado = _buscar_item_catalogo_por_nombre(nombre_resultado)
	var datos_icono := item_resultado.duplicate(true)
	if datos_icono.is_empty():
		datos_icono = {"nombre": nombre_resultado}
	_detalle_icono.texture = ITEM_ICON_RESOLVER.obtener_icono(datos_icono)

	var requisitos := _obtener_requisitos_agregados(_receta_seleccionada)
	var inventario_disponible: Array[Dictionary] = []
	if _inventory != null:
		inventario_disponible = _inventory.obtener_objetos()
	_limpiar_detalle_materiales()
	if bool(requisitos.get("valida", false)):
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			var requisito := requisito_variant as Dictionary
			_agregar_fila_material(requisito, inventario_disponible)
	_rellenar_huecos_materiales()
	var ingredientes_ilustrados := _receta_ingredientes_tienen_sprites(_receta_seleccionada)
	_boton_craftear.disabled = _inventory == null or not bool(requisitos.get("valida", false)) or not ingredientes_ilustrados or not _puede_craftear(_receta_seleccionada, inventario_disponible)


func _limpiar_detalle_materiales() -> void:
	for hijo in _detalle_ingredientes.get_children():
		_detalle_ingredientes.remove_child(hijo)
		hijo.queue_free()


func _rellenar_huecos_materiales() -> void:
	while _detalle_ingredientes.get_child_count() < 4:
		var hueco := Button.new()
		hueco.custom_minimum_size = Vector2(48, 48)
		hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hueco.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hueco.disabled = true
		hueco.text = ""
		_detalle_ingredientes.add_child(hueco)
		PIXEL_UI_THEME.apply(hueco, false)


func _agregar_fila_material(requisito: Dictionary, inventario: Array[Dictionary]) -> void:
	var item_id := str(requisito.get("item_id", ""))
	var cantidad := int(requisito.get("cantidad", 0))
	var disponible := _obtener_cantidad_item(inventario, item_id)
	var item := _buscar_item_catalogo(item_id)
	var material := Button.new()
	material.custom_minimum_size = Vector2(48, 48)
	material.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	material.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	material.text = ""
	material.tooltip_text = ""
	material.mouse_filter = Control.MOUSE_FILTER_STOP
	_detalle_ingredientes.add_child(material)
	PIXEL_UI_THEME.apply(material, false)

	var contenido_material := VBoxContainer.new()
	contenido_material.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido_material.add_theme_constant_override("separation", 1)
	contenido_material.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material.add_child(contenido_material)

	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(0, 26)
	icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)
	contenido_material.add_child(icono)

	if _estacion_filtro != "horno":
		var estado := Label.new()
		estado.text = "%d/%d" % [disponible, cantidad]
		estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		estado.add_theme_font_size_override("font_size", 10)
		estado.add_theme_color_override("font_color", Color("#91B58A") if disponible >= cantidad else Color("#D58B72"))
		estado.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenido_material.add_child(estado)


func _craftear_seleccionado() -> void:
	if _receta_seleccionada.is_empty():
		return
	if _requiere_minijuego_yunque(_receta_seleccionada):
		_iniciar_minijuego_yunque(_receta_seleccionada)
		return
	_craftear(_receta_seleccionada)


func _requiere_minijuego_yunque(receta: Dictionary) -> bool:
	if _estacion_filtro != "forja":
		return false
	var nombre := str(receta.get("nombre", "")).strip_edges().to_lower()
	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var nombre_resultado := str(resultado.get("nombre", "")).strip_edges().to_lower()
	# Prototipo inicial: sólo la punta de hacha de hierro.
	return nombre.contains("forjar punta de hacha") or nombre_resultado == "punta de hacha de hierro"


func _iniciar_minijuego_yunque(receta: Dictionary) -> void:
	if _inventory == null or not _puede_craftear(receta, _inventory.obtener_objetos()):
		_estado.text = "Faltan materiales para forjar esta pieza."
		return
	# La escena contiene su propio script. Mantener la instancia como Control
	# evita depender del registro global de class_name durante la carga de zona.
	var minijuego := ANVIL_MINIGAME_SCENE.instantiate() as Control
	if not is_instance_valid(minijuego):
		_estado.text = "No se pudo iniciar la forja."
		return
	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	if not minijuego.has_method("configurar") or not minijuego.has_signal("resuelto") or not minijuego.has_signal("cancelado"):
		minijuego.free()
		_estado.text = "La escena de forja no está configurada correctamente."
		push_error("Crafting: la escena del minijuego no expone configurar(), resuelto y cancelado.")
		return
	minijuego.call("configurar", str(resultado.get("nombre", "Punta de hacha de hierro")))
	var receta_copia := receta.duplicate(true)
	minijuego.connect("resuelto", Callable(self, "_al_resolver_minijuego_yunque").bind(receta_copia))
	minijuego.connect("cancelado", Callable(self, "_al_cancelar_minijuego_yunque"))
	add_child(minijuego)


func _al_cancelar_minijuego_yunque() -> void:
	_estado.text = "Forja cancelada. Conservaste los materiales."


func _al_resolver_minijuego_yunque(
	calidad: String,
	precision: int,
	temperatura: float,
	receta: Dictionary
) -> void:
	if calidad == "fallida":
		var ingredientes: Array = receta.get("ingredientes", []) as Array
		if _inventory == null or not _inventory.consumir_ingredientes_desde_ui(ingredientes):
			_estado.text = "La pieza se arruinó, pero no se pudieron consumir los materiales."
			return
		_estado.text = "La pieza se deformó. No obtuviste la punta y perdiste los materiales."
		Events.notification_pushed.emit("La forja falló: la pieza se deformó.")
		_actualizar_panel_detalle()
		return
	_craftear(receta, calidad, precision, temperatura)




func _tooltip_receta(receta: Dictionary) -> String:
	var partes: Array[String] = [str(receta.get("nombre", "Receta"))]
	var requisitos := _obtener_requisitos_agregados(receta)
	if not bool(requisitos.get("valida", false)):
		partes.append("Receta sin materiales válidos.")
		return "\n".join(partes)
	partes.append("Necesita:")
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		partes.append(_nombre_item(str(requisito.get("item_id", ""))) + " x" + str(int(requisito.get("cantidad", 0))))
	return "\n".join(partes)


func _texto_ingredientes(receta: Dictionary) -> String:
	var requisitos := _obtener_requisitos_agregados(receta)
	if not bool(requisitos.get("valida", false)):
		return "Materiales: —"
	var partes: Array[String] = []
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		var item_id := str(requisito.get("item_id", ""))
		partes.append(_nombre_item(item_id) + " x" + str(int(requisito.get("cantidad", 0))))
	return "Materiales: " + ", ".join(partes)


func _receta_tiene_sprites(receta: Dictionary) -> bool:
	# La tarjeta representa el objeto que se fabrica. Los ingredientes sin
	# ilustración se muestran como pendientes, pero no se habilita su uso.
	var resultado_variant: Variant = receta.get("resultado", {})
	if not resultado_variant is Dictionary:
		return false
	var resultado := resultado_variant as Dictionary
	var item_resultado := _buscar_item_catalogo(str(resultado.get("item_id", "")))
	return not item_resultado.is_empty() and ITEM_ICON_RESOLVER.tiene_icono(item_resultado)


func _receta_ingredientes_tienen_sprites(receta: Dictionary) -> bool:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return false
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		var item_ingrediente := _buscar_item_catalogo(str(ingrediente.get("item_id", "")))
		if item_ingrediente.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_ingrediente):
			return false
	return true


func _buscar_item_catalogo(item_id: String) -> Dictionary:
	if _world_items == null or not is_instance_valid(_world_items):
		return {}
	return _world_items.buscar_item_por_id(item_id)


func _buscar_item_catalogo_por_nombre(nombre: String) -> Dictionary:
	if _world_items == null or not is_instance_valid(_world_items):
		return {}
	if nombre.strip_edges().is_empty():
		return {}
	return _world_items.buscar_item_por_nombre(nombre)


func _nombre_item(item_id: String) -> String:
	if _world_items == null:
		return item_id
	var item := _buscar_item_catalogo(item_id)
	if item.is_empty():
		return item_id
	return str(item.get("nombre", item_id))


func _obtener_cantidad_item(items: Array[Dictionary], item_id: String) -> int:
	var total := 0

	for objeto in items:
		# Los ejemplares son objetos únicos, no materiales consumibles de recetas.
		if bool(objeto.get("es_ejemplar", false)):
			continue
		if not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty():
			continue
		var actual := str(objeto.get("item_id", "")).strip_edges()
		if actual.is_empty():
			actual = str(objeto.get("id", "")).strip_edges()
		if actual == item_id.strip_edges():
			total += maxi(1, int(objeto.get("cantidad", 1)))

	return total


func _obtener_requisitos_agregados(receta: Dictionary) -> Dictionary:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return {"valida": false, "requisitos": []}

	var cantidades: Dictionary = {}
	var orden_ids: Array[String] = []
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return {"valida": false, "requisitos": []}
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return {"valida": false, "requisitos": []}
		if not cantidades.has(item_id):
			cantidades[item_id] = 0
			orden_ids.append(item_id)
		cantidades[item_id] = int(cantidades[item_id]) + cantidad

	var requisitos: Array[Dictionary] = []
	for item_id in orden_ids:
		requisitos.append({"item_id": item_id, "cantidad": int(cantidades[item_id])})
	return {"valida": true, "requisitos": requisitos}


func _puede_craftear(receta: Dictionary, items: Array[Dictionary]) -> bool:
	var requisitos := _obtener_requisitos_agregados(receta)
	if not bool(requisitos.get("valida", false)):
		return false
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		var item_id := str(requisito.get("item_id", ""))
		var cantidad := int(requisito.get("cantidad", 0))
		if _obtener_cantidad_item(items, item_id) < cantidad:
			return false
	return true


func _craftear(receta: Dictionary, calidad_forja: String = "", precision_forja: int = 0, temperatura_forja: float = 0.0) -> void:
	var inventario := _inventory

	if inventario == null:
		_estado.text = "No se encontró el inventario."
		return

	if not _receta_habilitada_por_habilidad(receta):
		_estado.text = "Necesitas aprender la técnica correspondiente antes de fabricar esto."
		return

	var items: Array[Dictionary] = inventario.obtener_objetos()

	if not _receta_ingredientes_tienen_sprites(receta):
		_estado.text = "Esta receta todavía no está disponible: falta ilustrar uno o más ingredientes."
		return
	if not _puede_craftear(receta, items):
		_estado.text = "Faltan materiales para " + str(receta.get("nombre", "esta receta")) + "."
		return

	var resultado_variant: Variant = receta.get("resultado", {})
	if not resultado_variant is Dictionary:
		return

	var resultado := resultado_variant as Dictionary
	var output_id := str(resultado.get("item_id", ""))
	var output_cantidad := maxi(1, int(resultado.get("cantidad", 1)))

	if _world_items == null:
		_estado.text = "No está disponible el catálogo de objetos."
		return

	var objeto_resultado := _world_items.buscar_item_por_id(output_id)

	if objeto_resultado.is_empty():
		_estado.text = "El objeto resultado no está en el catálogo del juego."
		return
	if not ITEM_ICON_RESOLVER.tiene_icono(objeto_resultado):
		_estado.text = "Este objeto todavía no está implementado: falta su ilustración."
		return

	objeto_resultado["cantidad"] = output_cantidad
	objeto_resultado["max_stack"] = maxi(1, int(objeto_resultado.get("max_stack", 1)))
	if not calidad_forja.is_empty():
		objeto_resultado["calidad_fabricacion"] = calidad_forja
		objeto_resultado["precision_forja"] = precision_forja
		objeto_resultado["temperatura_final_forja"] = snappedf(temperatura_forja, 0.1)
	var ingredientes: Array = receta.get("ingredientes", []) as Array

	# La fabricación se confirma en una única transacción del runtime.
	# Si faltan ingredientes o no cabe el resultado, no se modifica ningún slot.
	# La forja se ejecuta desde una estación abierta; usar la operación de UI
	# evita que el input gate del personaje rechace la transacción.
	if not inventario.has_method("fabricar_desde_ui") or not inventario.fabricar_desde_ui(ingredientes, objeto_resultado):
		_estado.text = "No se pudo completar la fabricación: revisa los materiales y el espacio."
		return

	# Registrar sólo después de que InventoryRuntime confirmó la transacción.
	if is_instance_valid(GameState) and GameState.has_method("registrar_fabricacion_progresion"):
		GameState.registrar_fabricacion_progresion(receta, objeto_resultado)
	var aviso := "Creaste " + str(objeto_resultado.get("nombre", "Objeto"))
	if not calidad_forja.is_empty():
		var etiquetas_calidad := {"excelente": "calidad excelente", "buena": "buena calidad", "defectuosa": "calidad defectuosa"}
		aviso += " · " + str(etiquetas_calidad.get(calidad_forja, calidad_forja))
	Events.notification_pushed.emit(aviso)
	_estado.text = aviso + "."
	# Mantener la receta seleccionada permite fabricar varias unidades seguidas.
	# El inventario ya emitió inventory_changed; sólo refrescar sus requisitos.
	_actualizar_panel_detalle()


func _es_espada_excluida_de_estacion(receta: Dictionary) -> bool:
	if _estacion_filtro not in ["forja", "horno"]:
		return false
	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var item_id := str(resultado.get("item_id", "")).strip_edges().to_lower()
	if item_id in ESPADAS_EXCLUIDAS_ESTACIONES:
		return true
	var nombre := str(resultado.get("nombre", receta.get("nombre", ""))).strip_edges().to_lower()
	if nombre.is_empty():
		return false
	return nombre in ["espada de madera", "espada de piedra"]


func _es_receta_exclusiva_estacion(receta: Dictionary) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	var estacion := str(propiedades.get("estacion", "")).strip_edges().to_lower()
	var edificio_id := str(propiedades.get("edificio_id", "")).strip_edges().to_lower()
	var actividad_clave := str(propiedades.get("actividad_clave", "")).strip_edges().to_lower()
	var categoria := str(receta.get("categoria", "")).strip_edges().to_lower()
	# Una estación explícita muestra sólo sus propias recetas. El menú
	# general sigue ocultando recetas exclusivas de edificios.
	if not _estacion_filtro.is_empty():
		# Si una receta declara varios anclajes, todos deben apuntar a esta
		# estación. Un metadato contradictorio no debe filtrarse a otra UI.
		for anclaje in [estacion, edificio_id, actividad_clave]:
			if not anclaje.is_empty() and anclaje != _estacion_filtro:
				return true
		return false
	return (
		(not estacion.is_empty() and estacion != "mano")
		or not edificio_id.is_empty()
		or not actividad_clave.is_empty()
		or categoria.contains("herbolario")
		or categoria.contains("botan")
	)
