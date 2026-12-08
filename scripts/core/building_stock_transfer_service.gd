extends RefCounted
class_name BuildingStockTransferService
## Traslados internos atómicos entre edificios. No representan compra ni venta.

const FLAG_KEY := "traslados_existencias_v1"
const MAXIMO := 1000000


## Conserva una reserva minorista en el edificio de origen y entrega sólo el excedente.
static func calcular_cantidad_mayorista(stock_total: int, reserva_minorista: int) -> int:
	return maxi(0, maxi(0, stock_total) - maxi(0, reserva_minorista))


static func transferir(
	flags: Dictionary,
	origen_id: String,
	destino_id: String,
	item_id: String,
	cantidad: int,
	traslado_id: String
) -> Dictionary:
	var origen := origen_id.strip_edges().to_lower()
	var destino := destino_id.strip_edges().to_lower()
	var item := item_id.strip_edges()
	var referencia := traslado_id.strip_edges()
	if origen.is_empty() or destino.is_empty() or origen == destino or item.is_empty() or referencia.is_empty():
		return {"ok": false, "error": "datos_invalidos"}
	if cantidad <= 0 or cantidad > MAXIMO:
		return {"ok": false, "error": "cantidad_invalida"}
	var registros_variant: Variant = flags.get(FLAG_KEY, {})
	var registros: Dictionary = registros_variant as Dictionary if registros_variant is Dictionary else {}
	if registros.has(referencia):
		var previo_variant: Variant = registros[referencia]
		var previo: Dictionary = previo_variant as Dictionary if previo_variant is Dictionary else {}
		return {"ok": true, "duplicado": true, "traslado": previo.duplicate(true)}
	var existencias_variant: Variant = flags.get("existencias_edificios", {})
	if not existencias_variant is Dictionary:
		return {"ok": false, "error": "existencias_invalidas"}
	var todas: Dictionary = (existencias_variant as Dictionary).duplicate(true)
	var stock_origen_variant: Variant = todas.get(origen, {})
	var stock_destino_variant: Variant = todas.get(destino, {})
	if not stock_origen_variant is Dictionary or not stock_destino_variant is Dictionary:
		return {"ok": false, "error": "existencias_invalidas"}
	var stock_origen: Dictionary = (stock_origen_variant as Dictionary).duplicate(true)
	var stock_destino: Dictionary = (stock_destino_variant as Dictionary).duplicate(true)
	var disponible_variant: Variant = stock_origen.get(item, 0)
	var destino_actual_variant: Variant = stock_destino.get(item, 0)
	if not (disponible_variant is int or disponible_variant is float) or not (destino_actual_variant is int or destino_actual_variant is float):
		return {"ok": false, "error": "cantidad_existencias_invalida"}
	var disponible := int(disponible_variant)
	var destino_actual := int(destino_actual_variant)
	if disponible < cantidad:
		return {"ok": false, "error": "stock_insuficiente"}
	if destino_actual + cantidad > MAXIMO:
		return {"ok": false, "error": "limite_destino"}
	var restante := disponible - cantidad
	if restante == 0:
		stock_origen.erase(item)
	else:
		stock_origen[item] = restante
	stock_destino[item] = destino_actual + cantidad
	todas[origen] = stock_origen
	todas[destino] = stock_destino
	var traslado := {
		"id": referencia, "origen": origen, "destino": destino,
		"item_id": item, "cantidad": cantidad
	}
	registros[referencia] = traslado
	flags["existencias_edificios"] = todas
	flags[FLAG_KEY] = registros
	return {"ok": true, "duplicado": false, "traslado": traslado.duplicate(true)}
