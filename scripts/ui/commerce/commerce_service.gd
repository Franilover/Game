extends RefCounted
class_name GarliaCommerceService
## Reglas compartidas de precios y transacciones para NPCMarketShop y GarliaShopUI.
## La economía vive en el estado de partida; este servicio sólo calcula y valida.

const MULTIPLICADOR_MINIMO := 0.65
const MULTIPLICADOR_MAXIMO := 1.8

const PRECIOS_BASE: Dictionary = {
	"pan": 4,
	"manzana": 3,
	"cerveza": 7,
	"vino": 12,
	"espada de madera": 20,
	"espada de piedra": 35,
	"flecha de madera": 2,
	"escudo": 28,
	"botas de hierro": 45,
	"pala de madera": 12,
	"pico de madera": 14,
	"pala de piedra": 20,
	"pico de piedra": 24,
	"hacha de hierro": 42,
	"azada de hierro": 40,
	"pala de hierro": 42,
	"pico de hierro": 48,
	"pluma aoris": 4,
	"carta aoris": 18,
	"arco aoris": 30,
	"espada aoris": 90,
	"casco aoris": 80,
	"pechera aoris": 100,
	"botas aoris": 60,
	"sombrero aoris": 70
}


static func precio_base(item: Dictionary, fallback: int = 10) -> int:
	var propiedades_variant: Variant = item.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	for clave in ["precio", "precio_compra", "valor_compra", "valor"]:
		var valor: Variant = propiedades.get(clave, item.get(clave, null))
		if valor is int or valor is float:
			return maxi(1, int(round(float(valor))))
	return maxi(1, fallback)


## Resuelve el precio de referencia en un único lugar para todas las tiendas.
## Los metadatos explícitos del catálogo prevalecen sobre la tabla de compatibilidad.
static func precio_base_catalogo(item: Dictionary, fallback: int = 10) -> int:
	var nombre := str(item.get("nombre", "")).strip_edges().to_lower()
	return precio_base(item, int(PRECIOS_BASE.get(nombre, fallback)))


static func calcular_precio_compra(base: int) -> int:
	# Precio publicado estable: no depende de transacciones ni del stock puntual.
	return maxi(1, base)


static func calcular_precio_venta(base: int) -> int:
	# Recompra estable con margen comercial fijo del 50%.
	return maxi(1, int(round(float(maxi(1, base)) * 0.5)))


static func clave_economia(region: String = "torres") -> String:
	var clave := region.strip_edges().to_lower()
	return "economia:%s" % clave if not clave.is_empty() else "economia:general"


static func clave_dia_mundo(tiempo: Dictionary) -> String:
	if tiempo.is_empty():
		return "sin_reloj"
	var anio := int(tiempo.get("anio", 1))
	var dia := int(tiempo.get("dia", 1))
	var estacion := str(tiempo.get("estacion_id", ""))
	return "%d:%s:%d" % [anio, estacion, dia]


static func stock_inicial(item_id: String, dia: int, minimo: int = 2, maximo: int = 5) -> int:
	var limite_minimo := maxi(0, minimo)
	var limite_maximo := maxi(limite_minimo, maximo)
	if item_id.strip_edges().is_empty():
		return limite_minimo
	return limite_minimo + posmod(item_id.hash() + dia, limite_maximo - limite_minimo + 1)


static func ejecutar_compra(
	inventario: Object,
	game_state: Object,
	producto: Dictionary,
	precio: int,
	negocio_id: String = "",
	dia: String = "",
	referencia: String = ""
) -> Dictionary:
	if not is_instance_valid(inventario) or not is_instance_valid(game_state):
		return {"ok": false, "error": "servicio_no_disponible"}
	var item_id := str(producto.get("item_id", producto.get("id", ""))).strip_edges()
	if item_id.is_empty() or precio <= 0:
		return {"ok": false, "error": "producto_invalido"}
	if int(game_state.call("obtener_dinero")) < precio:
		return {"ok": false, "error": "fondos_insuficientes"}
	var objeto := producto.duplicate(true)
	objeto["cantidad"] = 1
	objeto["max_stack"] = maxi(1, int(objeto.get("max_stack", 1)))
	if not bool(inventario.call("agregar_objeto_desde_ui", objeto)):
		return {"ok": false, "error": "inventario_lleno"}
	if not bool(game_state.call("modificar_dinero", -precio)):
		var indice := _buscar_ultimo_item(inventario, item_id)
		if indice >= 0:
			_quitar_cantidad(inventario, indice, 1)
		return {"ok": false, "error": "pago_rechazado"}
	if not negocio_id.strip_edges().is_empty():
		if dia.strip_edges().is_empty() or referencia.strip_edges().is_empty() or not game_state.has_method("registrar_ingreso_negocio"):
			game_state.call("modificar_dinero", precio)
			var item_agregado := _buscar_ultimo_item(inventario, item_id)
			if item_agregado >= 0:
				_quitar_cantidad(inventario, item_agregado, 1)
			return {"ok": false, "error": "contabilidad_no_disponible"}
		var ingreso: Dictionary = game_state.call("registrar_ingreso_negocio", negocio_id, precio, dia, referencia)
		if not bool(ingreso.get("ok", false)):
			game_state.call("modificar_dinero", precio)
			var item_agregado := _buscar_ultimo_item(inventario, item_id)
			if item_agregado >= 0:
				_quitar_cantidad(inventario, item_agregado, 1)
			return {"ok": false, "error": "registro_comercial_fallido", "detalle": ingreso}
	return {"ok": true, "item_id": item_id, "precio": precio}


static func ejecutar_venta(
	inventario: Object,
	game_state: Object,
	indice: int,
	item_id: String,
	precio: int,
	negocio_id: String = "",
	dia: String = "",
	referencia: String = ""
) -> Dictionary:
	if not is_instance_valid(inventario) or not is_instance_valid(game_state):
		return {"ok": false, "error": "servicio_no_disponible"}
	if indice < 0 or precio <= 0:
		return {"ok": false, "error": "producto_invalido"}
	var actual: Dictionary = _obtener_item(inventario, indice)
	var identidad := str(actual.get("item_id", actual.get("id", "")))
	if actual.is_empty() or identidad != item_id:
		return {"ok": false, "error": "inventario_cambio"}
	if not _quitar_cantidad(inventario, indice, 1):
		return {"ok": false, "error": "retiro_rechazado"}
	if not bool(game_state.call("modificar_dinero", precio)):
		var rollback := actual.duplicate(true)
		rollback["cantidad"] = 1
		inventario.call("agregar_objeto_desde_ui", rollback)
		return {"ok": false, "error": "pago_rechazado"}
	if not negocio_id.strip_edges().is_empty():
		if dia.strip_edges().is_empty() or referencia.strip_edges().is_empty() or not game_state.has_method("registrar_gasto_negocio"):
			game_state.call("modificar_dinero", -precio)
			var rollback_contable := actual.duplicate(true)
			rollback_contable["cantidad"] = 1
			inventario.call("agregar_objeto_desde_ui", rollback_contable)
			return {"ok": false, "error": "contabilidad_no_disponible"}
		var gasto: Dictionary = game_state.call("registrar_gasto_negocio", negocio_id, precio, dia, referencia)
		if not bool(gasto.get("ok", false)):
			game_state.call("modificar_dinero", -precio)
			var rollback_contable := actual.duplicate(true)
			rollback_contable["cantidad"] = 1
			inventario.call("agregar_objeto_desde_ui", rollback_contable)
			return {"ok": false, "error": "registro_gasto_comercial_fallido", "detalle": gasto}
	return {"ok": true, "item_id": item_id, "precio": precio}


static func _obtener_item(inventario: Object, indice: int) -> Dictionary:
	if inventario.has_method("obtener_item"):
		return inventario.call("obtener_item", indice)
	if inventario.has_method("obtener_objeto"):
		return inventario.call("obtener_objeto", indice)
	return {}


static func _quitar_cantidad(inventario: Object, indice: int, cantidad: int) -> bool:
	if inventario.has_method("quitar_cantidad_desde_ui"):
		return bool(inventario.call("quitar_cantidad_desde_ui", indice, cantidad))
	if inventario.has_method("quitar_cantidad"):
		return bool(inventario.call("quitar_cantidad", indice, cantidad))
	return false


static func _buscar_ultimo_item(inventario: Object, item_id: String) -> int:
	var items: Variant = inventario.get("items")
	if items is Array:
		for indice in range((items as Array).size() - 1, -1, -1):
			var item: Dictionary = _obtener_item(inventario, indice)
			if str(item.get("item_id", item.get("id", ""))) == item_id:
				return indice
	var runtime: Variant = inventario.get("runtime")
	if runtime is Object:
		var state: Variant = (runtime as Object).get("state")
		if state is Object:
			var runtime_items: Variant = (state as Object).get("items")
			if runtime_items is Array:
				for indice in range((runtime_items as Array).size() - 1, -1, -1):
					var item: Dictionary = inventario.call("obtener_item", indice)
					if str(item.get("item_id", item.get("id", ""))) == item_id:
						return indice
	return -1
