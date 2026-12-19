extends RefCounted
## Recaudación comercial de Torres.
## Sólo registra ventas finales; la liquidación es semanal, idempotente y atómica.

const MAXIMO: int = 2147483647
const FLAG_ECONOMIA := "economia_pagadores_v1"
const FLAG_IMPUESTOS := "impuestos_comerciales_v1"


static func registrar_venta_gravable(
	flags: Dictionary,
	negocio_id: String,
	importe_bruto: int,
	dia: String,
	referencia: String
) -> Dictionary:
	var negocio := negocio_id.strip_edges().to_lower()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if negocio.is_empty() or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe_bruto <= 0 or importe_bruto > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}
	var propuesta := flags.duplicate(true)
	var economia: Dictionary = _diccionario(propuesta.get(FLAG_ECONOMIA, {}))
	var impuestos: Dictionary = _diccionario(economia.get(FLAG_IMPUESTOS, {}))
	var ventas: Dictionary = _diccionario(impuestos.get("ventas_periodo", {}))
	var transacciones: Dictionary = _diccionario(impuestos.get("ventas_registradas", {}))
	var clave := fecha + "|" + ref
	if transacciones.has(clave):
		return {"ok": true, "duplicado": true, "registro": _diccionario(transacciones[clave])}
	var acumulado := int(ventas.get(negocio, 0))
	if acumulado < 0 or acumulado + importe_bruto > MAXIMO:
		return {"ok": false, "error": "base_imponible_invalida"}
	ventas[negocio] = acumulado + importe_bruto
	var registro := {
		"id": ref,
		"dia": fecha,
		"negocio": negocio,
		"base_imponible": importe_bruto
	}
	transacciones[clave] = registro
	impuestos["ventas_periodo"] = ventas
	impuestos["ventas_registradas"] = transacciones
	economia[FLAG_IMPUESTOS] = impuestos
	propuesta[FLAG_ECONOMIA] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "registro": registro}


static func liquidar_periodo(
	flags: Dictionary,
	dia: String,
	tasa_puntos_base: int,
	cuenta_tesoro: String = "reino:torres"
) -> Dictionary:
	var fecha := dia.strip_edges()
	var tesoro_id := cuenta_tesoro.strip_edges().to_lower()
	if fecha.is_empty() or tesoro_id.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if tasa_puntos_base < 0 or tasa_puntos_base > 10000:
		return {"ok": false, "error": "tasa_invalida"}
	var propuesta := flags.duplicate(true)
	var economia: Dictionary = _diccionario(propuesta.get(FLAG_ECONOMIA, {}))
	var impuestos: Dictionary = _diccionario(economia.get(FLAG_IMPUESTOS, {}))
	var liquidaciones: Dictionary = _diccionario(impuestos.get("liquidaciones", {}))
	if liquidaciones.has(fecha):
		return {"ok": true, "duplicado": true, "liquidacion": _diccionario(liquidaciones[fecha])}
	var ventas: Dictionary = _diccionario(impuestos.get("ventas_periodo", {}))
	var pagadores: Dictionary = _diccionario(economia.get("pagadores", {}))
	var tesoro: Dictionary = _diccionario(pagadores.get(tesoro_id, {}))
	var saldo_tesoro := maxi(0, int(tesoro.get("saldo", 0)))
	var total_base := 0
	var total_impuesto := 0
	var total_pagado := 0
	var total_deuda := 0
	var detalle: Dictionary = {}
	var negocios_a_liquidar: Dictionary = {}
	for negocio_variant in ventas.keys():
		negocios_a_liquidar[str(negocio_variant).strip_edges().to_lower()] = true
	for cuenta_id_variant in pagadores.keys():
		var cuenta_id_texto := str(cuenta_id_variant)
		if not cuenta_id_texto.begins_with("negocio:"):
			continue
		var cuenta_existente: Dictionary = _diccionario(pagadores[cuenta_id_variant])
		if int(cuenta_existente.get("deuda_impuestos", 0)) > 0:
			negocios_a_liquidar[cuenta_id_texto.trim_prefix("negocio:")] = true
	for negocio_variant in negocios_a_liquidar.keys():
		var negocio := str(negocio_variant).strip_edges().to_lower()
		var base := maxi(0, int(ventas.get(negocio, 0)))
		if negocio.is_empty():
			continue
		var clave_negocio := "negocio:" + negocio
		var cuenta: Dictionary = _diccionario(pagadores.get(clave_negocio, {}))
		var deuda_previa := maxi(0, int(cuenta.get("deuda_impuestos", 0)))
		var impuesto_periodo := int(floor(float(base) * float(tasa_puntos_base) / 10000.0))
		var deuda_total := deuda_previa + impuesto_periodo
		var caja := maxi(0, int(cuenta.get("saldo", 0)))
		var pago := mini(caja, deuda_total)
		var deuda_restante := deuda_total - pago
		if saldo_tesoro + total_pagado + pago > MAXIMO:
			return {"ok": false, "error": "tesoro_lleno"}
		cuenta["saldo"] = caja - pago
		cuenta["deuda_impuestos"] = deuda_restante
		cuenta["impuestos_liquidados"] = int(cuenta.get("impuestos_liquidados", 0)) + pago
		cuenta["tipo"] = "negocio"
		cuenta["clave"] = negocio
		pagadores[clave_negocio] = cuenta
		detalle[negocio] = {
			"base_imponible": base,
			"tasa_puntos_base": tasa_puntos_base,
			"impuesto_periodo": impuesto_periodo,
			"deuda_anterior": deuda_previa,
			"pagado": pago,
			"deuda_restante": deuda_restante
		}
		total_base += base
		total_impuesto += impuesto_periodo
		total_pagado += pago
		total_deuda += deuda_restante
	ventas.clear()
	tesoro["saldo"] = saldo_tesoro + total_pagado
	tesoro["tipo"] = "reino"
	tesoro["clave"] = tesoro_id.trim_prefix("reino:")
	tesoro["ingresos_impuestos"] = int(tesoro.get("ingresos_impuestos", 0)) + total_pagado
	pagadores[tesoro_id] = tesoro
	economia["pagadores"] = pagadores
	impuestos["ventas_periodo"] = ventas
	var liquidacion := {
		"dia": fecha,
		"tasa_puntos_base": tasa_puntos_base,
		"base_imponible": total_base,
		"impuesto_calculado": total_impuesto,
		"total_pagado": total_pagado,
		"deuda_pendiente": total_deuda,
		"detalle": detalle
	}
	liquidaciones[fecha] = liquidacion
	impuestos["liquidaciones"] = liquidaciones
	economia[FLAG_IMPUESTOS] = impuestos
	propuesta[FLAG_ECONOMIA] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "liquidacion": liquidacion}


static func _diccionario(valor: Variant) -> Dictionary:
	return (valor as Dictionary).duplicate(true) if valor is Dictionary else {}
