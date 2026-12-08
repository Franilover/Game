extends RefCounted
class_name BuildingImportService
## Registra una importación exterior y añade la mercancía al almacén receptor
## como una única operación idempotente.

const ECONOMY_LEDGER = preload("res://scripts/core/torres_economy_ledger.gd")
const MAXIMO := 1000000


static func importar(
	flags: Dictionary,
	edificio_id: String,
	item_id: String,
	cantidad: int,
	region: String,
	dia: String,
	evento_id: String
) -> Dictionary:
	var edificio := edificio_id.strip_edges().to_lower()
	var item := item_id.strip_edges()
	var zona := region.strip_edges()
	var fecha := dia.strip_edges()
	var referencia := evento_id.strip_edges()
	if edificio.is_empty() or item.is_empty() or zona.is_empty() or fecha.is_empty() or referencia.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if cantidad <= 0 or cantidad > MAXIMO:
		return {"ok": false, "error": "cantidad_invalida"}

	var propuesta := flags.duplicate(true)
	var registro: Dictionary = ECONOMY_LEDGER.registrar_evento(
		propuesta, zona, fecha, item, "importaciones", cantidad, referencia
	)
	if not bool(registro.get("ok", false)):
		return {"ok": false, "error": "registro_importacion_fallido", "detalle": registro}
	if bool(registro.get("duplicado", false)):
		return {"ok": true, "duplicado": true, "importacion": registro}

	var todas_variant: Variant = propuesta.get("existencias_edificios", {})
	var todas: Dictionary = todas_variant.duplicate(true) if todas_variant is Dictionary else {}
	var stock_variant: Variant = todas.get(edificio, {})
	var stock: Dictionary = stock_variant.duplicate(true) if stock_variant is Dictionary else {}
	var actual_variant: Variant = stock.get(item, 0)
	if not (actual_variant is int or actual_variant is float):
		return {"ok": false, "error": "stock_receptor_invalido"}
	var nuevo_stock := int(actual_variant) + cantidad
	if nuevo_stock > MAXIMO:
		return {"ok": false, "error": "limite_stock_receptor"}
	stock[item] = nuevo_stock
	todas[edificio] = stock
	propuesta["existencias_edificios"] = todas
	flags.clear()
	flags.merge(propuesta, true)
	return {
		"ok": true,
		"duplicado": false,
		"importacion": {
			"id": referencia,
			"edificio": edificio,
			"item_id": item,
			"cantidad": cantidad,
			"stock_resultante": nuevo_stock
		}
	}
