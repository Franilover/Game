extends RefCounted
class_name TorresEconomyLedger
## Registro agregado de flujos económicos regionales.
## No calcula precios ni modifica inventarios: registra hechos ya ejecutados.

const FLAG_KEY := "economia_regional_v1"
const FLUJOS_VALIDOS := ["produccion", "importaciones", "consumo", "exportaciones", "perdidas"]


static func registrar_evento(
	flags: Dictionary,
	region: String,
	dia: String,
	item_id: String,
	flujo: String,
	cantidad: int,
	evento_id: String
) -> Dictionary:
	var region_key := region.strip_edges().to_lower()
	var dia_key := dia.strip_edges()
	var item_key := item_id.strip_edges()
	var tipo := flujo.strip_edges().to_lower()
	var id := evento_id.strip_edges()
	if region_key.is_empty() or dia_key.is_empty() or item_key.is_empty() or id.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if not FLUJOS_VALIDOS.has(tipo):
		return {"ok": false, "error": "flujo_invalido"}
	if cantidad <= 0:
		return {"ok": false, "error": "cantidad_invalida"}

	var ledger_variant: Variant = flags.get(FLAG_KEY, {})
	var ledger: Dictionary = (ledger_variant as Dictionary).duplicate(true) if ledger_variant is Dictionary else {}
	var regiones_variant: Variant = ledger.get("regiones", {})
	var regiones: Dictionary = (regiones_variant as Dictionary).duplicate(true) if regiones_variant is Dictionary else {}
	var region_variant: Variant = regiones.get(region_key, {})
	var region_data: Dictionary = (region_variant as Dictionary).duplicate(true) if region_variant is Dictionary else {}
	var dias_variant: Variant = region_data.get("dias", {})
	var dias: Dictionary = (dias_variant as Dictionary).duplicate(true) if dias_variant is Dictionary else {}
	var dia_variant: Variant = dias.get(dia_key, {})
	var dia_data: Dictionary = (dia_variant as Dictionary).duplicate(true) if dia_variant is Dictionary else {}
	var eventos_variant: Variant = dia_data.get("eventos", {})
	var eventos: Dictionary = (eventos_variant as Dictionary).duplicate(true) if eventos_variant is Dictionary else {}
	if eventos.has(id):
		return {"ok": true, "duplicado": true, "region": region_key, "dia": dia_key, "item_id": item_key}

	var productos_variant: Variant = dia_data.get("productos", {})
	var productos: Dictionary = (productos_variant as Dictionary).duplicate(true) if productos_variant is Dictionary else {}
	var producto_variant: Variant = productos.get(item_key, {})
	var producto: Dictionary = (producto_variant as Dictionary).duplicate(true) if producto_variant is Dictionary else {}
	producto[tipo] = int(producto.get(tipo, 0)) + cantidad
	productos[item_key] = producto
	eventos[id] = true
	dia_data["productos"] = productos
	dia_data["eventos"] = eventos
	dias[dia_key] = dia_data
	region_data["dias"] = dias
	regiones[region_key] = region_data
	ledger["version"] = 1
	ledger["regiones"] = regiones
	flags[FLAG_KEY] = ledger
	return {"ok": true, "duplicado": false, "region": region_key, "dia": dia_key, "item_id": item_key}


## Agrupa el consumo diario de hogares sin crear transacciones ficticias por habitante.
## La cantidad total se calcula a partir de hogares y unidades por hogar; el evento
## agregado es idempotente y conserva el desglose para auditoría.
static func registrar_consumo_hogares_agrupado(
	flags: Dictionary,
	region: String,
	dia: String,
	item_id: String,
	hogares: int,
	cantidad_por_hogar: int,
	evento_id: String
) -> Dictionary:
	if hogares <= 0 or cantidad_por_hogar <= 0:
		return {"ok": false, "error": "grupo_invalido"}
	if hogares > 1000000 or cantidad_por_hogar > 1000000 or hogares > 1000000000 / cantidad_por_hogar:
		return {"ok": false, "error": "cantidad_invalida"}
	var cantidad_total := hogares * cantidad_por_hogar
	var resultado := registrar_evento(
		flags, region, dia, item_id, "consumo", cantidad_total, evento_id
	)
	if not bool(resultado.get("ok", false)) or bool(resultado.get("duplicado", false)):
		return resultado
	var ledger_variant: Variant = flags.get(FLAG_KEY, {})
	if not ledger_variant is Dictionary:
		return {"ok": false, "error": "ledger_no_disponible"}
	var ledger: Dictionary = (ledger_variant as Dictionary).duplicate(true)
	var regiones: Dictionary = (ledger.get("regiones", {}) as Dictionary).duplicate(true)
	var region_data: Dictionary = (regiones.get(region.strip_edges().to_lower(), {}) as Dictionary).duplicate(true)
	var dias: Dictionary = (region_data.get("dias", {}) as Dictionary).duplicate(true)
	var dia_data: Dictionary = (dias.get(dia.strip_edges(), {}) as Dictionary).duplicate(true)
	var grupos_variant: Variant = dia_data.get("consumo_hogares_agrupado", {})
	var grupos: Dictionary = grupos_variant.duplicate(true) if grupos_variant is Dictionary else {}
	grupos[evento_id.strip_edges()] = {
		"item_id": item_id.strip_edges(),
		"hogares": hogares,
		"cantidad_por_hogar": cantidad_por_hogar,
		"cantidad_total": cantidad_total
	}
	dia_data["consumo_hogares_agrupado"] = grupos
	dias[dia.strip_edges()] = dia_data
	region_data["dias"] = dias
	regiones[region.strip_edges().to_lower()] = region_data
	ledger["regiones"] = regiones
	flags[FLAG_KEY] = ledger
	return resultado


## Registra una receta ya ejecutada: sus insumos salen del flujo regional y su
## resultado entra como producción. La identidad del evento evita dobles conteos.
static func registrar_produccion_receta(
	flags: Dictionary,
	region: String,
	dia: String,
	evento_id: String,
	receta: Dictionary
) -> Dictionary:
	var id := evento_id.strip_edges()
	var ingredientes_variant: Variant = receta.get("ingredientes", null)
	var resultado_variant: Variant = receta.get("resultado", null)
	if id.is_empty() or not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return {"ok": false, "error": "receta_invalida"}
	if not resultado_variant is Dictionary:
		return {"ok": false, "error": "resultado_invalido"}
	var resultado: Dictionary = resultado_variant
	var producto_id := str(resultado.get("item_id", "")).strip_edges()
	var producto_cantidad := int(resultado.get("cantidad", 0))
	if producto_id.is_empty() or producto_cantidad <= 0:
		return {"ok": false, "error": "resultado_invalido"}

	# Consolidar insumos repetidos antes de crear IDs de subevento. Dos líneas
	# de la misma materia prima deben sumar cantidades, no deduplicarse entre sí.
	var cantidades_insumos: Dictionary = {}
	for ingrediente_variant in ingredientes_variant:
		if not ingrediente_variant is Dictionary:
			return {"ok": false, "error": "ingrediente_invalido"}
		var ingrediente: Dictionary = ingrediente_variant
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return {"ok": false, "error": "ingrediente_invalido"}
		var acumulado := int(cantidades_insumos.get(item_id, 0)) + cantidad
		if acumulado > 1000000000:
			return {"ok": false, "error": "ingrediente_invalido"}
		cantidades_insumos[item_id] = acumulado
	var insumos: Array[Dictionary] = []
	for item_id_variant in cantidades_insumos:
		var item_id := str(item_id_variant)
		insumos.append({"item_id": item_id, "cantidad": int(cantidades_insumos[item_id])})

	var registrados: Array[Dictionary] = []
	for insumo in insumos:
		var evento_insumo := registrar_evento(
			flags, region, dia, str(insumo["item_id"]), "consumo",
			int(insumo["cantidad"]), id + ":insumo:" + str(insumo["item_id"])
		)
		if not bool(evento_insumo.get("ok", false)):
			return {"ok": false, "error": "registro_insumo_fallido", "detalle": evento_insumo}
		registrados.append(evento_insumo)
	var evento_producto := registrar_evento(
		flags, region, dia, producto_id, "produccion",
		producto_cantidad, id + ":resultado:" + producto_id
	)
	if not bool(evento_producto.get("ok", false)):
		return {"ok": false, "error": "registro_resultado_fallido", "detalle": evento_producto}
	registrados.append(evento_producto)
	return {"ok": true, "eventos": registrados}


static func obtener_balance(flags: Dictionary, region: String, dia: String, item_id: String = "") -> Dictionary:
	var region_key := region.strip_edges().to_lower()
	var dia_key := dia.strip_edges()
	var ledger_variant: Variant = flags.get(FLAG_KEY, {})
	if not ledger_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)
	var regiones_variant: Variant = (ledger_variant as Dictionary).get("regiones", {})
	if not regiones_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)
	var region_variant: Variant = (regiones_variant as Dictionary).get(region_key, {})
	if not region_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)
	var dias_variant: Variant = (region_variant as Dictionary).get("dias", {})
	if not dias_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)
	var dia_variant: Variant = (dias_variant as Dictionary).get(dia_key, {})
	if not dia_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)

	var productos_variant: Variant = (dia_variant as Dictionary).get("productos", {})
	if not productos_variant is Dictionary:
		return _balance_vacio(region_key, dia_key, item_id)
	var productos: Dictionary = productos_variant
	if not item_id.strip_edges().is_empty():
		var producto_variant: Variant = productos.get(item_id.strip_edges(), {})
		var producto: Dictionary = producto_variant if producto_variant is Dictionary else {}
		return _calcular_balance_producto(producto, region_key, dia_key, item_id.strip_edges())

	var resultado := _balance_vacio(region_key, dia_key, "")
	for clave_variant in productos:
		var clave := str(clave_variant)
		var datos_variant: Variant = productos[clave_variant]
		var datos: Dictionary = datos_variant if datos_variant is Dictionary else {}
		var parcial := _calcular_balance_producto(datos, region_key, dia_key, clave)
		for flujo in FLUJOS_VALIDOS:
			resultado[flujo] += int(parcial[flujo])
		resultado["saldo"] += int(parcial["saldo"])
		resultado["productos"][clave] = parcial
	return resultado


static func _calcular_balance_producto(datos: Dictionary, region: String, dia: String, item_id: String) -> Dictionary:
	var produccion := int(datos.get("produccion", 0))
	var importaciones := int(datos.get("importaciones", 0))
	var consumo := int(datos.get("consumo", 0))
	var exportaciones := int(datos.get("exportaciones", 0))
	var perdidas := int(datos.get("perdidas", 0))
	return {
		"region": region,
		"dia": dia,
		"item_id": item_id,
		"produccion": produccion,
		"importaciones": importaciones,
		"consumo": consumo,
		"exportaciones": exportaciones,
		"perdidas": perdidas,
		"saldo": produccion + importaciones - consumo - exportaciones - perdidas
	}


static func _balance_vacio(region: String, dia: String, item_id: String) -> Dictionary:
	var resultado := _calcular_balance_producto({}, region, dia, item_id)
	resultado["productos"] = {}
	return resultado
