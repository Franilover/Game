extends Node

const ADMIN_INVENTORY_SCRIPT: Script = preload("res://scripts/ui/admin/admin_inventory.gd")
const NPC_SHOP_CATALOG_SCRIPT: Script = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const INVENTORY_CONTROLLER_SCRIPT: Script = preload("res://scripts/gameplay/inventory/inventory_controller.gd")
const COMMERCE_SERVICE_SCRIPT: Script = preload("res://scripts/ui/commerce/commerce_service.gd")
const ITEM_ICON_RESOLVER_SCRIPT: Script = preload("res://scripts/ui/item_icon_resolver.gd")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var resumen_stock: Dictionary = ADMIN_INVENTORY_SCRIPT.resumir_existencias_tienda(
		{"pan": 12, "harina": 8, "agotado": 0, "negativo": -3},
		{"pan": "Pan", "harina": "Harina"}
	)
	var productos_stock: Array = resumen_stock.get("productos", [])
	var taberna_productos: Array = NPC_SHOP_CATALOG_SCRIPT.TIENDAS["taberna"]["productos"]
	var clinica_productos: Array = NPC_SHOP_CATALOG_SCRIPT.TIENDAS["clinica"]["productos"]
	_expect(
		taberna_productos == ["guiso de hongos", "pastel de manzana", "infusión de pétalos", "cerveza", "vino"],
		"Taberna debe ofrecer comida y bebida preparada, no ingredientes básicos."
	)
	_expect(
		clinica_productos == ["ungüento cicatrizante", "tónico vigorizante", "ampolla de eterium"],
		"Clínica debe ofrecer preparados medicinales con usos propios."
	)
	var sprites_tienda: Array[Dictionary] = [
		{"nombre": "Guiso de hongos", "ruta": "res://assets/art/items/Guiso de Hongos.png"},
		{"nombre": "Pastel de manzana", "ruta": "res://assets/art/items/Pastel de Manzana.png"},
		{"nombre": "Infusión de pétalos", "ruta": "res://assets/art/items/Infusion de Petalos.png"},
		{"nombre": "Ungüento cicatrizante", "ruta": "res://assets/art/items/Ungüento cicatrizante.png"},
		{"nombre": "Tónico vigorizante", "ruta": "res://assets/art/items/Tónico vigorizante.png"},
		{"nombre": "Ampolla de Eterium", "ruta": "res://assets/art/items/Ampolla de Eterium.png"},
		{"nombre": "Cerveza", "ruta": "res://assets/art/items/Cerveza.png"},
		{"nombre": "Vino", "ruta": "res://assets/art/items/Vino.png"}
	]
	for sprite in sprites_tienda:
		_expect(
			ITEM_ICON_RESOLVER_SCRIPT.ruta_sprite_canonica(str(sprite["nombre"])) == str(sprite["ruta"]),
			"El catálogo debe usar el sprite específico de " + str(sprite["nombre"])
		)

	var inventory_controller := INVENTORY_CONTROLLER_SCRIPT.new() as InventoryController
	var offline_file := FileAccess.open("res://data/offline_gameplay_catalogs.json", FileAccess.READ)
	_expect(offline_file != null, "El catálogo offline incluido debe estar disponible.")
	var offline_items: Array = []
	if offline_file != null:
		var offline_data_variant: Variant = JSON.parse_string(offline_file.get_as_text())
		if offline_data_variant is Dictionary:
			offline_items = (offline_data_variant as Dictionary).get("items_game", [])
		offline_file.close()
	var nuevos_consumibles: Array[Dictionary] = [
		{"id": "11b67c47-503a-45c3-a5d4-8bfbbc759924", "nombre": "Guiso de hongos", "categoria": "alimentos_bebidas", "recurso": "vida", "magnitud": 12, "precio": 12},
		{"id": "f1366359-bb7d-4378-bcc0-f8e86c6a5d2e", "nombre": "Pastel de manzana", "categoria": "alimentos_bebidas", "recurso": "vida", "magnitud": 10, "precio": 10},
		{"id": "452c762d-ff5b-4efa-a163-ccfc062a5ba0", "nombre": "Infusión de pétalos", "categoria": "alimentos_bebidas", "recurso": "stamina", "magnitud": 22, "precio": 8},
		{"id": "fbdb62c3-b0d2-416e-be02-f1cd5bc6652f", "nombre": "Ungüento cicatrizante", "categoria": "medicina_preparados", "recurso": "vida", "magnitud": 24, "precio": 20},
		{"id": "b4e4dc56-ad0f-4bd9-9096-c395a2f342f3", "nombre": "Tónico vigorizante", "categoria": "medicina_preparados", "recurso": "stamina", "magnitud": 28, "precio": 18},
		{"id": "96cb2f63-82fc-4dec-8eef-9921325815d2", "nombre": "Ampolla de Eterium", "categoria": "medicina_preparados", "recurso": "eterium", "magnitud": 20, "precio": 26},
		{"id": "cc3d3571-57dd-43df-b9cf-06b52f30d61a", "nombre": "Cerveza", "categoria": "alimentos_bebidas", "recurso": "stamina", "magnitud": 8, "precio": 7},
		{"id": "1829c6ee-d89f-4f37-a6cc-c6cca2872e65", "nombre": "Vino", "categoria": "alimentos_bebidas", "recurso": "stamina", "magnitud": 10, "precio": 12}
	]
	for producto in nuevos_consumibles:
		var fila_offline: Dictionary = {}
		for fila_variant in offline_items:
			if not fila_variant is Dictionary:
				continue
			var fila := fila_variant as Dictionary
			if str(fila.get("item_id", "")) == str(producto["id"]):
				fila_offline = fila
				break
		_expect(
			not fila_offline.is_empty(),
			"El artículo debe existir en el catálogo offline: " + str(producto["nombre"])
		)
		if fila_offline.is_empty():
			continue
		var item_offline: Dictionary = fila_offline.get("item", {})
		var propiedades_game: Dictionary = fila_offline.get("propiedades", {})
		item_offline["propiedades_game"] = propiedades_game
		item_offline["categoria_clave"] = str((fila_offline.get("categoria", {}) as Dictionary).get("clave", ""))
		_expect(
			str(item_offline.get("nombre", "")) == str(producto["nombre"])
			and str(item_offline.get("categoria_clave", "")) == str(producto["categoria"]),
			"El catálogo offline debe conservar nombre y categoría del artículo: " + str(producto["nombre"])
		)
		_expect(
			inventory_controller.tiene_uso_valido(item_offline),
			"El artículo offline debe usar el sistema de consumibles: " + str(producto["nombre"])
		)
		_expect(
			COMMERCE_SERVICE_SCRIPT.precio_base_catalogo(item_offline, 10) == int(producto["precio"]),
			"El catálogo offline debe conservar el precio propio: " + str(producto["nombre"])
		)
	inventory_controller.free()

	var stock_taberna: Dictionary = ADMIN_INVENTORY_SCRIPT.completar_stock_diario_tienda(
		{"guiso_hongos": 1, "cerveza": 0, "pan_viejo": 4}, ["guiso_hongos", "pastel_manzana", "infusion_petalos", "cerveza", "vino"], "1:primavera:2"
	)
	var stock_clinica: Dictionary = ADMIN_INVENTORY_SCRIPT.completar_stock_diario_tienda(
		{"ampolla_eterium": 0, "extracto_vegetal_viejo": 4}, ["unguento_cicatrizante", "tonico_vigorizante", "ampolla_eterium"], "1:primavera:2"
	)
	_expect(int(resumen_stock.get("total_unidades", 0)) == 20, "El resumen debe sumar únicamente las unidades disponibles.")
	_expect(
		int(stock_taberna.get("guiso_hongos", 0)) == 1
		and int(stock_taberna.get("pastel_manzana", 0)) >= 2
		and int(stock_taberna.get("pastel_manzana", 0)) <= 5
		and int(stock_taberna.get("infusion_petalos", 0)) >= 2
		and int(stock_taberna.get("infusion_petalos", 0)) <= 5
		and int(stock_taberna.get("cerveza", -1)) == 0
		and int(stock_taberna.get("vino", 0)) >= 2
		and int(stock_taberna.get("vino", 0)) <= 5
		and not stock_taberna.has("pan_viejo"),
		"Las tiendas de stock diario deben respetar las existencias guardadas y generar faltantes del día."
	)
	_expect(
		int(stock_clinica.get("unguento_cicatrizante", 0)) >= 2
		and int(stock_clinica.get("unguento_cicatrizante", 0)) <= 5
		and int(stock_clinica.get("tonico_vigorizante", 0)) >= 2
		and int(stock_clinica.get("tonico_vigorizante", 0)) <= 5
		and int(stock_clinica.get("ampolla_eterium", -1)) == 0
		and not stock_clinica.has("extracto_vegetal_viejo"),
		"Las existencias de Clínica deben generar nuevos productos y conservar agotados y limpiar IDs retirados."
	)
	_expect(productos_stock.size() == 2, "El resumen debe omitir productos agotados o con cantidades negativas.")
	_expect(
		productos_stock.size() == 2
		and str(productos_stock[0].get("nombre", "")) == "Harina"
		and str(productos_stock[1].get("nombre", "")) == "Pan",
		"Los productos de cada tienda deben ordenarse por nombre y resolverse desde el catálogo."
	)

	var admin := ADMIN_INVENTORY_SCRIPT.new() as Control
	add_child(admin)
	await get_tree().process_frame

	var list_scroll := admin.find_child("CreatureObjectListScroll", true, false) as ScrollContainer
	var close_button := admin.find_child("AdminCloseButton", true, false) as TextureButton
	_expect(close_button != null, "Admin debe conservar un cierre gráfico propio.")
	if close_button != null:
		_expect(
			close_button.custom_minimum_size == Vector2(32.0, 32.0)
			and close_button.size == Vector2(32.0, 32.0)
			and close_button.texture_normal != null,
			"La X de Admin debe usar el recurso gráfico compartido y el tamaño común de 32 px."
		)
	var dones_panel := admin.find_child("DonesAdminPanel", true, false) as Control
	var dones_list_surface := admin.find_child("DonesListSurface", true, false) as PanelContainer
	var dones_detail_surface := admin.find_child("DonesDetailSurface", true, false) as PanelContainer
	var dones_list_margin := admin.find_child("DonesListMargin", true, false) as MarginContainer
	var dones_detail_margin := admin.find_child("DonesDetailMargin", true, false) as MarginContainer
	_expect(dones_panel != null, "Admin debe conservar el panel de Dones.")
	_expect(dones_list_surface != null and dones_detail_surface != null, "El catálogo y detalle de Dones deben usar superficies separadas.")
	_expect(
		is_instance_valid(dones_list_surface)
		and is_instance_valid(dones_detail_surface)
		and is_instance_valid(dones_list_margin)
		and is_instance_valid(dones_detail_margin)
		and dones_list_margin.get_parent() == dones_list_surface
		and dones_detail_margin.get_parent() == dones_detail_surface,
		"Los márgenes de Dones deben quedar anidados una sola vez dentro de sus superficies."
	)
	var detail_scroll := admin.find_child("CreatureObjectDetailScroll", true, false) as ScrollContainer
	_expect(list_scroll != null, "La lista de criaturas/objetos debe estar dentro de un ScrollContainer.")
	_expect(detail_scroll != null, "El panel de detalles debe tener desplazamiento vertical.")
	if list_scroll != null:
		_expect(list_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "La lista debe mostrar scroll vertical cuando el contenido lo necesite.")
		_expect(list_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "La lista no debe introducir scroll horizontal.")
		_expect(list_scroll.size_flags_vertical == Control.SIZE_EXPAND_FILL, "La lista debe ocupar el alto disponible para que el contenido pueda desbordar.")
		_expect(list_scroll.follow_focus == false, "Seleccionar una fila no debe desplazar automáticamente ni alterar el scroll de la lista.")
		var list_parent := list_scroll.get_parent() as Control
		_expect(list_parent != null and list_parent.size_flags_vertical == Control.SIZE_EXPAND_FILL, "El contenedor padre de la lista debe expandirse verticalmente.")
	if detail_scroll != null:
		_expect(detail_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "Los detalles deben permitir desplazamiento vertical.")
		_expect(detail_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Los detalles no deben introducir scroll horizontal.")
		_expect(detail_scroll.size_flags_vertical == Control.SIZE_EXPAND_FILL, "Los detalles deben ocupar el alto disponible.")
		_expect(detail_scroll.follow_focus == false, "El panel de detalles no debe cambiar el scroll al recibir foco.")

	var admin_list_column := admin.get("_columna_lista_admin") as Control
	_expect(admin_list_column != null and admin_list_column.size_flags_horizontal == Control.SIZE_EXPAND_FILL, "La columna izquierda de Admin debe expandirse correctamente.")
	_expect(detail_scroll != null and detail_scroll.size_flags_horizontal == Control.SIZE_EXPAND_FILL, "La columna derecha debe expandirse junto a la lista.")
	admin.call("_cambiar_modo", "edificios")
	await get_tree().process_frame
	var buildings_grid := admin.find_child("AdminBuildingsGrid", true, false) as GridContainer
	_expect(buildings_grid != null and buildings_grid.columns == 4, "La cuadrícula de edificios debe usar cuatro columnas para no invadir el panel de detalle.")
	admin.call("_cargar_lista")
	admin.call("_cargar_lista")
	await get_tree().process_frame
	var grids_after_refresh := 0
	for child in (admin.get("_lista") as Control).get_children():
		if child is GridContainer and (child as GridContainer).name == "AdminBuildingsGrid":
			grids_after_refresh += 1
	_expect(grids_after_refresh == 1, "Actualizar los filtros rápidamente no debe duplicar la cuadrícula de edificios.")
	admin.set("_filtro_menu_edificios", "con_menu")
	admin.call("_cargar_lista")
	await get_tree().process_frame
	var admin_list := admin.get("_lista") as VBoxContainer
	var section_title := admin.find_child("AdminBuildingSectionTitle", true, false) as Label
	_expect(section_title != null and section_title.get_parent() == admin_list, "Los títulos de plantilla deben ocupar una fila propia fuera de la cuadrícula.")
	_expect(section_title != null and section_title.size_flags_horizontal == Control.SIZE_EXPAND_FILL, "Los títulos de plantilla deben expandirse a todo el ancho de la lista.")
	for child in admin_list.get_children():
		if child is GridContainer:
			_expect((child as GridContainer).columns == 4, "Cada sección debe conservar su cuadrícula de cuatro columnas.")
			for grid_child in child.get_children():
				_expect(grid_child.name != "AdminBuildingSectionTitle", "Un título de sección no debe consumir una celda de edificio.")
	admin.set("_filtro_menu_edificios", "todos")
	admin.call("_cargar_lista")
	admin.call("_seleccionar_edificio_admin", "taberna", "Torres")
	await get_tree().process_frame
	var detail_content := admin.get("_detalle") as VBoxContainer
	var detail_sprite: TextureRect = null
	for child in detail_content.get_children():
		if child is TextureRect:
			detail_sprite = child as TextureRect
	_expect(detail_sprite != null and detail_sprite.custom_minimum_size.y <= 100.0, "El sprite del detalle de edificios debe ser compacto.")
	var actions_grid := admin.find_child("AdminBuildingActionsGrid", true, false) as GridContainer
	_expect(actions_grid != null and actions_grid.columns == 2, "Los accesos del detalle deben distribuirse en dos columnas.")
	var teleport_button := admin.find_child("TeletransportarEdificioAdmin", true, false) as Button
	_expect(teleport_button != null and teleport_button.text == "Teletransporte", "El acceso de teletransporte debe formar parte de la cuadrícula compacta.")
	var shop_button_count := 0
	var duplicate_shop_action := false
	if actions_grid != null:
		for child in actions_grid.get_children():
			if child is Button:
				if (child as Button).name == "VerTiendaAdmin":
					shop_button_count += 1
				elif (child as Button).text == "Tienda":
					duplicate_shop_action = true
	_expect(shop_button_count == 1 and not duplicate_shop_action, "Una tienda debe mostrar un solo acceso comercial, sin duplicar la acción Tienda.")

	if list_scroll != null:
		var list_parent_before: Node = list_scroll.get_parent()
		admin.call("_seleccionar", {"nombre": "Prueba", "descripcion": "Seleccionar no debe desmontar la lista."})
		await get_tree().process_frame
		_expect(is_instance_valid(list_scroll), "El ScrollContainer de la lista debe seguir existiendo después de seleccionar una fila.")
		_expect(list_scroll.get_parent() == list_parent_before, "Seleccionar una fila no debe reemplazar ni mover el contenedor de scroll.")

	admin.call("_cambiar_modo", "economia")
	await get_tree().process_frame
	_expect(
		admin.find_child("AdminStoreStockSectionTitle", true, false) is Label,
		"La pestaña Economía debe incluir una sección de existencias por tienda."
	)
	for tienda_id in ["panaderia", "forja", "taberna", "clinica", "casa_comercio"]:
		_expect(
			admin.find_child("AdminStoreStock_" + tienda_id, true, false) is PanelContainer,
			"La pestaña Economía debe mostrar existencias para la tienda " + tienda_id + "."
		)

	admin.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("AdminInventoryScrollContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("AdminInventoryScrollContract: FAIL: " + message)
