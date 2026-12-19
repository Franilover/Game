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
	_comprobar(tienda_taberna.get("ubicacion", "") == "taberna", "La Taberna debe resolver como una tienda.", errores)
	_comprobar((tienda_taberna.get("productos", []) as Array).has("pan"), "La Taberna debe ofrecer comida registrada.", errores)
	_comprobar((tienda_taberna.get("productos", []) as Array).has("manzana"), "La Taberna debe ofrecer alimentos registrados.", errores)
	npc.set_meta("rutina_ubicacion", "clinica")
	var tienda_clinica := NPC_SHOP_CATALOG.tienda_para_npc(npc)
	_comprobar(tienda_clinica.get("ubicacion", "") == "clinica", "La Clínica debe resolver como una tienda.", errores)
	_comprobar((tienda_clinica.get("productos", []) as Array).has("extracto vegetal"), "La Clínica debe ofrecer Extracto vegetal del catálogo canónico.", errores)
	_comprobar((tienda_clinica.get("productos", []) as Array).has("pétalos secos"), "La Clínica debe ofrecer Pétalos secos del catálogo canónico.", errores)
	_comprobar(ITEM_ICON_RESOLVER.obtener_icono({"nombre": "Extracto vegetal"}) != null, "Extracto vegetal debe tener un sprite disponible para la tienda.", errores)
	_comprobar(ITEM_ICON_RESOLVER.obtener_icono({"nombre": "Pétalos secos"}) != null, "Pétalos secos debe reutilizar el sprite canónico de pétalo.", errores)
	npc.set_meta("rutina_ubicacion", "panaderia")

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
