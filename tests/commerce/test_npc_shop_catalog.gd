extends Node

const NPC_SHOP_CATALOG = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const SHOP_UI_SCRIPT = preload("res://scripts/ui/commerce/shop_ui.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const NPC_MARKET_SHOP_SCRIPT = preload("res://scripts/ui/commerce/npc_market_shop.gd")


class MockNPC extends Node:
	var datos: Dictionary = {}

	func get_nombre_visual() -> String:
		return "Bruna"


func _ready() -> void:
	var errores: Array[String] = []
	var npc := MockNPC.new()
	npc.datos = {"actividad_actual": "atender"}
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_ubicacion", "panaderia")
	add_child(npc)

	var catalogo := NPC_SHOP_CATALOG.tienda_para_npc(npc)
	_comprobar(catalogo.get("ubicacion", "") == "panaderia", "La rutina de panadería debe resolver la tienda correspondiente.", errores)
	_comprobar(catalogo.get("vendedor", "") == "Bruna", "El catálogo debe conservar el nombre visual del NPC.", errores)
	_comprobar((catalogo.get("productos", []) as Array).has("pan"), "La panadería debe publicar el producto Pan.", errores)

	npc.set_meta("rutina_ubicacion", "taberna")
	var tienda_taberna := NPC_SHOP_CATALOG.tienda_para_npc(npc)
	var productos_taberna: Array = tienda_taberna.get("productos", [])
	_comprobar(tienda_taberna.get("ubicacion", "") == "taberna", "La Taberna debe resolver como una tienda.", errores)
	for nombre_producto in ["guiso de hongos", "pastel de manzana", "infusión de pétalos", "cerveza", "vino"]:
		_comprobar(productos_taberna.has(nombre_producto), "La Taberna debe ofrecer " + nombre_producto + ".", errores)
	_comprobar(
		ITEM_ICON_RESOLVER.ruta_sprite_canonica("Guiso de hongos") == "res://assets/art/items/Guiso de Hongos.png",
		"El guiso debe resolver su sprite propio.",
		errores
	)
	npc.set_meta("rutina_ubicacion", "clinica")
	var tienda_clinica := NPC_SHOP_CATALOG.tienda_para_npc(npc)
	var productos_clinica: Array = tienda_clinica.get("productos", [])
	_comprobar(tienda_clinica.get("ubicacion", "") == "clinica", "La Clínica debe resolver como una tienda.", errores)
	for nombre_producto in ["ungüento cicatrizante", "tónico vigorizante", "ampolla de eterium"]:
		_comprobar(productos_clinica.has(nombre_producto), "La Clínica debe ofrecer " + nombre_producto + ".", errores)
	_comprobar(
		ITEM_ICON_RESOLVER.ruta_sprite_canonica("Ampolla de Eterium") == "res://assets/art/items/Ampolla de Eterium.png",
		"La ampolla debe resolver su sprite propio.",
		errores
	)
	npc.set_meta("rutina_ubicacion", "panaderia")

	var clave_stock_sin_reloj := NPC_MARKET_SHOP_SCRIPT.clave_stock_diario("casa_comercio", "saira", "sin_reloj")
	var clave_stock_dia_1 := NPC_MARKET_SHOP_SCRIPT.clave_stock_diario("casa_comercio", "saira", "1:primavera:1")
	var clave_stock_dia_2 := NPC_MARKET_SHOP_SCRIPT.clave_stock_diario("casa_comercio", "saira", "1:primavera:2")
	_comprobar(clave_stock_sin_reloj != clave_stock_dia_1, "El stock provisional sin reloj no debe reutilizarse como stock del día real.", errores)
	_comprobar(clave_stock_dia_1 != clave_stock_dia_2, "Cada día debe tener una clave comercial distinta para renovar el stock.", errores)
	_comprobar(clave_stock_dia_1.begins_with("tienda_v2:"), "La Casa de Comercio debe dejar de reutilizar el stock histórico defectuoso.", errores)
	var clave_tienda_general := SHOP_UI_SCRIPT.clave_stock_diario("taberna", "1:primavera:1")
	_comprobar(clave_tienda_general.begins_with("tienda_normal_v2:"), "Las tiendas normales deben iniciar un stock limpio tras corregir el sistema.", errores)

	_comprobar(
		NPC_MARKET_SHOP_SCRIPT.usa_existencias_edificio("casa_comercio"),
		"La Casa de Comercio debe leer y modificar existencias físicas del edificio, no reservas locales antiguas.",
		errores
	)
	_comprobar(
		not NPC_MARKET_SHOP_SCRIPT.usa_existencias_edificio("taberna"),
		"Las tiendas normales deben conservar su stock diario propio.",
		errores
	)
	_comprobar(
		SHOP_UI_SCRIPT.ubicacion_usa_existencias_edificio("casa_comercio"),
		"La vista de tiendas también debe mostrar el inventario físico de la Casa de Comercio.",
		errores
	)

	var productos_comercio: Array = NPC_SHOP_CATALOG.TIENDAS["casa_comercio"]["productos"]
	_comprobar(productos_comercio.has("cartas aoris"), "La Casa de Comercio debe usar el nombre canónico Cartas Aoris.", errores)
	_comprobar(productos_comercio.has("plumas aoris"), "La Casa de Comercio debe usar el nombre canónico Plumas Aoris.", errores)
	_comprobar(ITEM_ICON_RESOLVER.obtener_icono({"nombre": "Cartas Aoris"}) != null, "Cartas Aoris debe resolver el sprite de Carta Aoris.", errores)
	_comprobar(ITEM_ICON_RESOLVER.obtener_icono({"nombre": "Plumas Aoris"}) != null, "Plumas Aoris debe resolver el sprite de Pluma Aoris.", errores)
	_comprobar(
		NPC_MARKET_SHOP_SCRIPT.producto_comerciable({"item_id": "item-sin-sprite", "nombre": "Objeto nuevo", "propiedades_game": {}}),
		"Un objeto canónico sin sprite debe seguir siendo comerciable.",
		errores
	)
	_comprobar(
		not NPC_MARKET_SHOP_SCRIPT.producto_comerciable({"item_id": "item-mision", "propiedades_game": {"objeto_de_mision": true}}),
		"Los objetos de misión deben seguir fuera del catálogo comercial.",
		errores
	)

	# Todas las interfaces deben resolver un mismo identificador de caja por negocio.
	_comprobar(
		NPC_SHOP_CATALOG.clave_negocio_para_ubicacion("casa_comercio", "Saira") == "saira",
		"La Casa de Comercio debe acreditar siempre la caja de Saira.",
		errores
	)
	_comprobar(
		SHOP_UI_SCRIPT.clave_negocio_para_ubicacion("casa_comercio") == "saira",
		"La interfaz de tienda debe usar la misma caja canónica de Saira.",
		errores
	)
	_comprobar(
		NPC_SHOP_CATALOG.clave_negocio_para_ubicacion("panaderia") == "panaderia"
		and NPC_SHOP_CATALOG.clave_negocio_para_ubicacion("forja") == "forja",
		"Panadería y Forja deben conservar sus identificadores de negocio.",
		errores
	)

	# La interfaz conserva su función pública, pero delega en el resolver separado.
	var compatibilidad := SHOP_UI_SCRIPT.tienda_para_npc(npc)
	_comprobar(compatibilidad == catalogo, "La API pública de GarliaShopUI debe devolver el mismo catálogo.", errores)

	npc.datos["actividad_actual"] = "descansar"
	_comprobar(NPC_SHOP_CATALOG.tienda_para_npc(npc).is_empty(), "Un NPC fuera de su actividad comercial no debe anunciar una tienda.", errores)

	npc.datos["actividad_actual"] = "atender"
	npc.set_meta("rutina_en_edificio", false)
	_comprobar(NPC_SHOP_CATALOG.tienda_para_npc(npc).is_empty(), "Un NPC que no está dentro del edificio no debe anunciar una tienda.", errores)

	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_ubicacion", "ubicacion_desconocida")
	_comprobar(NPC_SHOP_CATALOG.tienda_para_npc(npc).is_empty(), "Una ubicación sin tienda registrada debe resolverse como vacía.", errores)

	if not errores.is_empty():
		for error in errores:
			push_error("NpcShopCatalog: FAIL: " + error)
		get_tree().quit(1)
		return

	print("NpcShopCatalog: PASS")
	get_tree().quit(0)


func _comprobar(condicion: bool, mensaje: String, errores: Array[String]) -> void:
	if not condicion:
		errores.append(mensaje)
