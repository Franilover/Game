extends RefCounted
class_name HouseholdEconomyService

const COMMERCE_TAX := preload("res://scripts/core/commerce_tax_service.gd")
## Cuentas monetarias e inventario de hogares. No asigna riqueza inicial:
## una cuenta sólo existe después de una configuración explícita.

const FLAG_KEY := "economia_hogares_v1"
const TORRES_ECONOMY_LEDGER = preload("res://scripts/core/torres_economy_ledger.gd")
const MAXIMO := 1000000


static func configurar_cuenta(flags: Dictionary, hogar_id: String, saldo_inicial: int) -> Dictionary:
	var id := hogar_id.strip_edges()
	if id.is_empty():
		return {"ok": false, "error": "hogar_invalido"}
	if saldo_inicial < 0 or saldo_inicial > MAXIMO:
		return {"ok": false, "error": "saldo_invalido"}
	var economia := _obtener_economia(flags)
	var hogares := _obtener_diccionario(economia.get("hogares", {}))
	if hogares.has(id):
		return {"ok": true, "existente": true, "cuenta": (hogares[id] as Dictionary).duplicate(true)}
	hogares[id] = {"saldo": saldo_inicial, "inventario": {}, "transacciones": {}}
	economia["hogares"] = hogares
	flags[FLAG_KEY] = economia
	return {"ok": true, "existente": false, "cuenta": (hogares[id] as Dictionary).duplicate(true)}


static func obtener_cuenta(flags: Dictionary, hogar_id: String) -> Dictionary:
	var economia := _obtener_economia(flags)
	var hogares := _obtener_diccionario(economia.get("hogares", {}))
	var cuenta_variant: Variant = hogares.get(hogar_id.strip_edges(), {})
	return (cuenta_variant as Dictionary).duplicate(true) if cuenta_variant is Dictionary else {}


static func ejecutar_compra(
	flags: Dictionary,
	hogar_id: String,
	edificio_id: String,
	item_id: String,
	cantidad: int,
	precio_unitario: int,
	region: String,
	dia: String,
	transaccion_id: String,
	pagador_clave: String = "",
	proveedor_clave: String = "",
	importe_proveedor_unitario: int = 0,
	tasa_impuesto_puntos_base: int = 0
) -> Dictionary:
	var hogar := hogar_id.strip_edges()
	var edificio := edificio_id.strip_edges().to_lower()
	var item := item_id.strip_edges()
	var id := transaccion_id.strip_edges()
	if hogar.is_empty() or edificio.is_empty() or item.is_empty() or region.strip_edges().is_empty() or dia.strip_edges().is_empty() or id.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if cantidad <= 0 or cantidad > MAXIMO or precio_unitario <= 0 or precio_unitario > MAXIMO:
		return {"ok": false, "error": "cantidad_o_precio_invalido"}
	var total := cantidad * precio_unitario
	if total > MAXIMO:
		return {"ok": false, "error": "total_invalido"}

	var propuesta := flags.duplicate(true)
	var economia := _obtener_economia(propuesta)
	var hogares := _obtener_diccionario(economia.get("hogares", {}))
	if not hogares.has(hogar):
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta_variant: Variant = hogares.get(hogar, {})
	if not cuenta_variant is Dictionary:
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta: Dictionary = (cuenta_variant as Dictionary).duplicate(true)
	var transacciones := _obtener_diccionario(cuenta.get("transacciones", {}))
	var clave_transaccion := dia.strip_edges() + "|" + id
	if transacciones.has(clave_transaccion):
		return {"ok": true, "duplicado": true, "transaccion": (transacciones[clave_transaccion] as Dictionary).duplicate(true)}
	var saldo_variant: Variant = cuenta.get("saldo", -1)
	if not (saldo_variant is int or saldo_variant is float):
		return {"ok": false, "error": "saldo_invalido"}
	var saldo := int(saldo_variant)
	if saldo < total:
		return {"ok": false, "error": "fondos_insuficientes", "saldo": saldo, "total": total}

	var todas_existencias := _obtener_diccionario(propuesta.get("existencias_edificios", {}))
	var stock := _obtener_diccionario(todas_existencias.get(edificio, {}))
	var stock_variant: Variant = stock.get(item, 0)
	if not (stock_variant is int or stock_variant is float) or int(stock_variant) < cantidad:
		return {"ok": false, "error": "stock_insuficiente", "stock": int(stock_variant) if stock_variant is int or stock_variant is float else 0}
	var inventario := _obtener_diccionario(cuenta.get("inventario", {}))
	var actual_variant: Variant = inventario.get(item, 0)
	if not (actual_variant is int or actual_variant is float) or int(actual_variant) < 0:
		return {"ok": false, "error": "inventario_invalido"}
	var nueva_cantidad := int(actual_variant) + cantidad
	if nueva_cantidad > MAXIMO:
		return {"ok": false, "error": "inventario_lleno"}

	var stock_restante := int(stock_variant) - cantidad
	if stock_restante == 0:
		stock.erase(item)
	else:
		stock[item] = stock_restante
	todas_existencias[edificio] = stock
	propuesta["existencias_edificios"] = todas_existencias
	cuenta["saldo"] = saldo - total
	# El pago llega a la caja del comerciante en la misma operación que
	# descuenta el stock y cobra al hogar. Nunca se pierde en un contador aparte.
	var pagador_id := pagador_clave.strip_edges().to_lower()
	if pagador_id.is_empty():
		pagador_id = edificio
	var economia_pagadores_variant: Variant = propuesta.get("economia_pagadores_v1", {})
	var economia_pagadores: Dictionary = economia_pagadores_variant.duplicate(true) if economia_pagadores_variant is Dictionary else {}
	var pagadores_variant: Variant = economia_pagadores.get("pagadores", {})
	var pagadores: Dictionary = pagadores_variant.duplicate(true) if pagadores_variant is Dictionary else {}
	var clave_pagador := "negocio:" + pagador_id
	var cuenta_pagador_variant: Variant = pagadores.get(clave_pagador, {})
	var cuenta_pagador: Dictionary = cuenta_pagador_variant.duplicate(true) if cuenta_pagador_variant is Dictionary else {}
	var saldo_comercial_legacy := int(cuenta_pagador.get("saldo", 0))
	var caja_actual := maxi(0, saldo_comercial_legacy)
	var deuda_compras := maxi(0, int(cuenta_pagador.get("deuda_compras_jugador", 0)))
	if saldo_comercial_legacy < 0:
		deuda_compras = mini(MAXIMO, deuda_compras + absi(saldo_comercial_legacy))
	var proveedor_id := proveedor_clave.strip_edges().to_lower()
	var importe_proveedor := cantidad * importe_proveedor_unitario
	if proveedor_id.is_empty():
		if importe_proveedor_unitario != 0:
			return {"ok": false, "error": "proveedor_no_configurado"}
	elif proveedor_id == pagador_id or importe_proveedor_unitario <= 0 or importe_proveedor_unitario > precio_unitario or importe_proveedor > total:
		return {"ok": false, "error": "liquidacion_proveedor_invalida"}
	else:
		var clave_proveedor := "negocio:" + proveedor_id
		var proveedor_variant: Variant = pagadores.get(clave_proveedor, {})
		var cuenta_proveedor: Dictionary = proveedor_variant.duplicate(true) if proveedor_variant is Dictionary else {}
		var saldo_proveedor := maxi(0, int(cuenta_proveedor.get("saldo", 0)))
		if saldo_proveedor + importe_proveedor > MAXIMO:
			return {"ok": false, "error": "caja_proveedor_llena"}
		cuenta_proveedor["saldo"] = saldo_proveedor + importe_proveedor
		cuenta_proveedor["tipo"] = "negocio"
		cuenta_proveedor["clave"] = proveedor_id
		cuenta_proveedor["ingresos_ventas"] = int(cuenta_proveedor.get("ingresos_ventas", 0)) + importe_proveedor
		pagadores[clave_proveedor] = cuenta_proveedor
		cuenta_pagador["gastos_proveedores"] = int(cuenta_pagador.get("gastos_proveedores", 0)) + importe_proveedor
		var transferencias_variant: Variant = economia_pagadores.get("transferencias_negocio", {})
		var transferencias: Dictionary = transferencias_variant.duplicate(true) if transferencias_variant is Dictionary else {}
		var referencia_proveedor := dia.strip_edges() + "|compra_hogar:" + id
		transferencias[referencia_proveedor] = {
			"id": "compra_hogar:" + id,
			"dia": dia.strip_edges(),
			"comprador": pagador_id,
			"vendedor": proveedor_id,
			"importe": importe_proveedor,
			"origen": "compra_hogar"
		}
		economia_pagadores["transferencias_negocio"] = transferencias
	var margen_comercio := total - importe_proveedor
	var pago_deuda_comercio := mini(margen_comercio, deuda_compras)
	var ingreso_caja_comercio := margen_comercio - pago_deuda_comercio
	if caja_actual + ingreso_caja_comercio > MAXIMO:
		return {"ok": false, "error": "caja_comercio_llena"}
	cuenta_pagador["saldo"] = caja_actual + ingreso_caja_comercio
	cuenta_pagador["deuda_compras_jugador"] = deuda_compras - pago_deuda_comercio
	cuenta_pagador["tipo"] = "negocio"
	cuenta_pagador["clave"] = pagador_id
	cuenta_pagador["ingresos_ventas"] = int(cuenta_pagador.get("ingresos_ventas", 0)) + total
	pagadores[clave_pagador] = cuenta_pagador
	economia_pagadores["pagadores"] = pagadores
	propuesta["economia_pagadores_v1"] = economia_pagadores
	if tasa_impuesto_puntos_base > 0:
		var impuesto_registrado := COMMERCE_TAX.registrar_venta_gravable(
			propuesta, pagador_id, total, dia, "compra_hogar:" + id
		)
		if not bool(impuesto_registrado.get("ok", false)):
			return {"ok": false, "error": "registro_impuesto_fallido", "detalle": impuesto_registrado}
	inventario[item] = nueva_cantidad
	cuenta["inventario"] = inventario
	var registro := {
		"id": id,
		"tipo": "compra",
		"dia": dia.strip_edges(),
		"region": region.strip_edges(),
		"edificio": edificio,
		"item_id": item,
		"cantidad": cantidad,
		"precio_unitario": precio_unitario,
		"total": total,
		"vendedor": pagador_id,
		"proveedor": proveedor_id,
		"importe_proveedor": importe_proveedor,
		"margen_comercio": margen_comercio,
		"deuda_compras_jugador_pagada": pago_deuda_comercio,
		"saldo_restante": saldo - total
	}
	transacciones[clave_transaccion] = registro
	cuenta["transacciones"] = transacciones
	hogares[hogar] = cuenta
	economia["hogares"] = hogares
	propuesta[FLAG_KEY] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "transaccion": registro.duplicate(true)}



## El consumo regional ocurre cuando el hogar usa el bien, no cuando lo compra.
## La compra es una transferencia de stock al inventario doméstico.
static func consumir(
	flags: Dictionary,
	hogar_id: String,
	item_id: String,
	cantidad: int,
	region: String,
	dia: String,
	evento_id: String
) -> Dictionary:
	var hogar := hogar_id.strip_edges()
	var item := item_id.strip_edges()
	var id := evento_id.strip_edges()
	if hogar.is_empty() or item.is_empty() or region.strip_edges().is_empty() or dia.strip_edges().is_empty() or id.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if cantidad <= 0 or cantidad > MAXIMO:
		return {"ok": false, "error": "cantidad_invalida"}
	var propuesta := flags.duplicate(true)
	var economia := _obtener_economia(propuesta)
	var hogares := _obtener_diccionario(economia.get("hogares", {}))
	if not hogares.has(hogar):
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta_variant: Variant = hogares.get(hogar, {})
	if not cuenta_variant is Dictionary:
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta: Dictionary = (cuenta_variant as Dictionary).duplicate(true)
	var transacciones := _obtener_diccionario(cuenta.get("transacciones", {}))
	var clave := dia.strip_edges() + "|consumo|" + id
	if transacciones.has(clave):
		return {"ok": true, "duplicado": true, "transaccion": (transacciones[clave] as Dictionary).duplicate(true)}
	var inventario := _obtener_diccionario(cuenta.get("inventario", {}))
	var disponible_variant: Variant = inventario.get(item, 0)
	if not (disponible_variant is int or disponible_variant is float) or int(disponible_variant) < cantidad:
		return {"ok": false, "error": "inventario_insuficiente"}
	var evento := TORRES_ECONOMY_LEDGER.registrar_evento(
		propuesta, region, dia, item, "consumo", cantidad,
		"hogar:%s:consumo:%s" % [hogar, id]
	)
	if not bool(evento.get("ok", false)):
		return {"ok": false, "error": "registro_economico_fallido", "detalle": evento}
	if bool(evento.get("duplicado", false)):
		return {"ok": false, "error": "evento_economico_ya_registrado"}
	var restante := int(disponible_variant) - cantidad
	if restante == 0:
		inventario.erase(item)
	else:
		inventario[item] = restante
	cuenta["inventario"] = inventario
	var registro := {
		"id": id, "tipo": "consumo", "dia": dia.strip_edges(),
		"region": region.strip_edges(), "item_id": item, "cantidad": cantidad
	}
	transacciones[clave] = registro
	cuenta["transacciones"] = transacciones
	hogares[hogar] = cuenta
	economia["hogares"] = hogares
	propuesta[FLAG_KEY] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "transaccion": registro.duplicate(true)}



## Acredita ingresos únicamente cuando la fuente externa aporta un importe
## validado (por ejemplo, una nómina calculada desde un contrato real).
## La operación es idempotente por día + referencia y nunca crea cuentas.
static func acreditar_ingreso(
	flags: Dictionary,
	hogar_id: String,
	importe: int,
	fuente: String,
	region: String,
	dia: String,
	referencia: String
) -> Dictionary:
	var hogar := hogar_id.strip_edges()
	var origen := fuente.strip_edges().to_lower()
	var zona := region.strip_edges()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if hogar.is_empty() or origen.is_empty() or zona.is_empty() or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe <= 0 or importe > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}

	var propuesta := flags.duplicate(true)
	var economia := _obtener_economia(propuesta)
	var hogares := _obtener_diccionario(economia.get("hogares", {}))
	if not hogares.has(hogar):
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta_variant: Variant = hogares.get(hogar, {})
	if not cuenta_variant is Dictionary:
		return {"ok": false, "error": "cuenta_no_configurada"}
	var cuenta: Dictionary = (cuenta_variant as Dictionary).duplicate(true)
	var transacciones := _obtener_diccionario(cuenta.get("transacciones", {}))
	var clave := fecha + "|ingreso|" + ref
	if transacciones.has(clave):
		return {"ok": true, "duplicado": true, "transaccion": (transacciones[clave] as Dictionary).duplicate(true)}

	var saldo_variant: Variant = cuenta.get("saldo", -1)
	if not (saldo_variant is int or saldo_variant is float) or int(saldo_variant) < 0:
		return {"ok": false, "error": "saldo_invalido"}
	var saldo := int(saldo_variant)
	if saldo + importe > MAXIMO:
		return {"ok": false, "error": "saldo_maximo_excedido"}

	var registro := {
		"id": ref,
		"tipo": "ingreso",
		"fuente": origen,
		"dia": fecha,
		"region": zona,
		"importe": importe,
		"saldo_restante": saldo + importe
	}
	cuenta["saldo"] = saldo + importe
	transacciones[clave] = registro
	cuenta["transacciones"] = transacciones
	hogares[hogar] = cuenta
	economia["hogares"] = hogares
	propuesta[FLAG_KEY] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "transaccion": registro.duplicate(true)}


## Acredita ingresos de ventas de jugador a la caja del negocio.
## La referencia evita duplicar el mismo cobro si la interfaz reintenta.
static func registrar_ingreso_negocio(
	flags: Dictionary,
	negocio_id: String,
	importe: int,
	dia: String,
	referencia: String,
	tasa_impuesto_puntos_base: int = 0
) -> Dictionary:
	var negocio := negocio_id.strip_edges().to_lower()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if negocio.is_empty() or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe <= 0 or importe > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}
	var propuesta := flags.duplicate(true)
	var economia_variant: Variant = propuesta.get("economia_pagadores_v1", {})
	var economia: Dictionary = economia_variant.duplicate(true) if economia_variant is Dictionary else {}
	var pagadores_variant: Variant = economia.get("pagadores", {})
	var pagadores: Dictionary = pagadores_variant.duplicate(true) if pagadores_variant is Dictionary else {}
	var ingresos_variant: Variant = economia.get("ingresos_ventas", {})
	var ingresos: Dictionary = ingresos_variant.duplicate(true) if ingresos_variant is Dictionary else {}
	var clave_ref := fecha + "|" + ref
	if ingresos.has(clave_ref):
		return {"ok": true, "duplicado": true, "ingreso": ingresos[clave_ref].duplicate(true) if ingresos[clave_ref] is Dictionary else {}}
	var cuenta_id := "negocio:" + negocio
	var cuenta_variant: Variant = pagadores.get(cuenta_id, {})
	var cuenta: Dictionary = cuenta_variant.duplicate(true) if cuenta_variant is Dictionary else {}
	var saldo_legacy := int(cuenta.get("saldo", 0))
	var saldo := maxi(0, saldo_legacy)
	var deuda_compras := maxi(0, int(cuenta.get("deuda_compras_jugador", 0)))
	if saldo_legacy < 0:
		deuda_compras = mini(MAXIMO, deuda_compras + absi(saldo_legacy))
	var pago_deuda := mini(importe, deuda_compras)
	var ingreso_disponible := importe - pago_deuda
	if saldo + ingreso_disponible > MAXIMO:
		return {"ok": false, "error": "caja_comercio_llena"}
	cuenta["saldo"] = saldo + ingreso_disponible
	cuenta["deuda_compras_jugador"] = deuda_compras - pago_deuda
	cuenta["tipo"] = "negocio"
	cuenta["clave"] = negocio
	cuenta["ingresos_ventas"] = int(cuenta.get("ingresos_ventas", 0)) + importe
	pagadores[cuenta_id] = cuenta
	var registro := {
		"id": ref, "negocio": negocio, "dia": fecha, "importe": importe,
		"deuda_compras_pagada": pago_deuda, "saldo_acreditado": ingreso_disponible
	}
	ingresos[clave_ref] = registro
	economia["pagadores"] = pagadores
	economia["ingresos_ventas"] = ingresos
	propuesta["economia_pagadores_v1"] = economia
	if tasa_impuesto_puntos_base > 0:
		var impuesto_registrado := COMMERCE_TAX.registrar_venta_gravable(
			propuesta, negocio, importe, fecha, ref
		)
		if not bool(impuesto_registrado.get("ok", false)):
			return {"ok": false, "error": "registro_impuesto_fallido", "detalle": impuesto_registrado}
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "ingreso": registro}



## Registra el coste de los objetos que un negocio compra al jugador.
## La caja nunca queda negativa: el coste no cubierto se registra como deuda comercial.
## Los ingresos posteriores amortizan esa deuda antes de aumentar el efectivo.
static func registrar_gasto_negocio(
	flags: Dictionary,
	negocio_id: String,
	importe: int,
	dia: String,
	referencia: String
) -> Dictionary:
	var negocio := negocio_id.strip_edges().to_lower()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if negocio.is_empty() or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe <= 0 or importe > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}
	var propuesta := flags.duplicate(true)
	var economia_variant: Variant = propuesta.get("economia_pagadores_v1", {})
	var economia: Dictionary = economia_variant.duplicate(true) if economia_variant is Dictionary else {}
	var pagadores_variant: Variant = economia.get("pagadores", {})
	var pagadores: Dictionary = pagadores_variant.duplicate(true) if pagadores_variant is Dictionary else {}
	var gastos_variant: Variant = economia.get("gastos_compras_jugador", {})
	var gastos: Dictionary = gastos_variant.duplicate(true) if gastos_variant is Dictionary else {}
	var clave_ref := fecha + "|" + ref
	if gastos.has(clave_ref):
		var previa: Variant = gastos[clave_ref]
		return {"ok": true, "duplicado": true, "gasto": previa.duplicate(true) if previa is Dictionary else {}}
	var cuenta_id := "negocio:" + negocio
	var cuenta_variant: Variant = pagadores.get(cuenta_id, {})
	var cuenta: Dictionary = cuenta_variant.duplicate(true) if cuenta_variant is Dictionary else {}
	var saldo_legacy := int(cuenta.get("saldo", 0))
	var saldo := maxi(0, saldo_legacy)
	var deuda_previa := maxi(0, int(cuenta.get("deuda_compras_jugador", 0)))
	if saldo_legacy < 0:
		deuda_previa = mini(MAXIMO, deuda_previa + absi(saldo_legacy))
	var pago_desde_caja := mini(saldo, importe)
	var deuda_nueva := deuda_previa + importe - pago_desde_caja
	if deuda_nueva > MAXIMO:
		return {"ok": false, "error": "deuda_maxima_excedida"}
	cuenta["saldo"] = saldo - pago_desde_caja
	cuenta["deuda_compras_jugador"] = deuda_nueva
	cuenta["tipo"] = "negocio"
	cuenta["clave"] = negocio
	cuenta["gastos_compras_jugador"] = int(cuenta.get("gastos_compras_jugador", 0)) + importe
	pagadores[cuenta_id] = cuenta
	var registro := {
		"id": ref, "negocio": negocio, "dia": fecha, "importe": importe,
		"pago_desde_caja": pago_desde_caja, "deuda_restante": deuda_nueva,
		"saldo_restante": saldo - pago_desde_caja
	}
	gastos[clave_ref] = registro
	economia["pagadores"] = pagadores
	economia["gastos_compras_jugador"] = gastos
	propuesta["economia_pagadores_v1"] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "gasto": registro}


## Liquida una compra mayorista entre dos negocios. El dinero no se crea:
## sale de la caja compradora y entra en la caja proveedora en la misma operación.
static func transferir_fondos_negocios(
	flags: Dictionary,
	comprador_id: String,
	vendedor_id: String,
	importe: int,
	dia: String,
	referencia: String
) -> Dictionary:
	var comprador := comprador_id.strip_edges().to_lower()
	var vendedor := vendedor_id.strip_edges().to_lower()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if comprador.is_empty() or vendedor.is_empty() or comprador == vendedor or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe <= 0 or importe > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}

	var propuesta := flags.duplicate(true)
	var economia_variant: Variant = propuesta.get("economia_pagadores_v1", {})
	var economia: Dictionary = economia_variant.duplicate(true) if economia_variant is Dictionary else {}
	var transferencias_variant: Variant = economia.get("transferencias_negocio", {})
	var transferencias: Dictionary = transferencias_variant.duplicate(true) if transferencias_variant is Dictionary else {}
	var clave_ref := fecha + "|" + ref
	if transferencias.has(clave_ref):
		var previa: Variant = transferencias[clave_ref]
		return {"ok": true, "duplicado": true, "transferencia": previa.duplicate(true) if previa is Dictionary else {}}

	var pagadores_variant: Variant = economia.get("pagadores", {})
	var pagadores: Dictionary = pagadores_variant.duplicate(true) if pagadores_variant is Dictionary else {}
	var comprador_key := "negocio:" + comprador
	var vendedor_key := "negocio:" + vendedor
	var comprador_variant: Variant = pagadores.get(comprador_key, {})
	var vendedor_variant: Variant = pagadores.get(vendedor_key, {})
	var cuenta_comprador: Dictionary = comprador_variant.duplicate(true) if comprador_variant is Dictionary else {}
	var cuenta_vendedor: Dictionary = vendedor_variant.duplicate(true) if vendedor_variant is Dictionary else {}
	var saldo_comprador_variant: Variant = cuenta_comprador.get("saldo", 0)
	var saldo_vendedor_variant: Variant = cuenta_vendedor.get("saldo", 0)
	if not (saldo_comprador_variant is int or saldo_comprador_variant is float) or not (saldo_vendedor_variant is int or saldo_vendedor_variant is float):
		return {"ok": false, "error": "saldo_negocio_invalido"}
	var saldo_comprador := int(saldo_comprador_variant)
	var saldo_vendedor := int(saldo_vendedor_variant)
	if saldo_comprador < importe:
		return {"ok": false, "error": "fondos_insuficientes"}
	if saldo_vendedor + importe > MAXIMO:
		return {"ok": false, "error": "caja_comercio_llena"}

	cuenta_comprador["saldo"] = saldo_comprador - importe
	cuenta_comprador["tipo"] = "negocio"
	cuenta_comprador["clave"] = comprador
	cuenta_comprador["gastos_proveedores"] = int(cuenta_comprador.get("gastos_proveedores", 0)) + importe
	cuenta_vendedor["saldo"] = saldo_vendedor + importe
	cuenta_vendedor["tipo"] = "negocio"
	cuenta_vendedor["clave"] = vendedor
	cuenta_vendedor["ingresos_ventas"] = int(cuenta_vendedor.get("ingresos_ventas", 0)) + importe
	pagadores[comprador_key] = cuenta_comprador
	pagadores[vendedor_key] = cuenta_vendedor
	var registro := {
		"id": ref,
		"dia": fecha,
		"comprador": comprador,
		"vendedor": vendedor,
		"importe": importe,
		"saldo_comprador": saldo_comprador - importe,
		"saldo_vendedor": saldo_vendedor + importe
	}
	transferencias[clave_ref] = registro
	economia["pagadores"] = pagadores
	economia["transferencias_negocio"] = transferencias
	propuesta["economia_pagadores_v1"] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "transferencia": registro.duplicate(true)}


static func _obtener_economia(flags: Dictionary) -> Dictionary:
	return _obtener_diccionario(flags.get(FLAG_KEY, {}))


static func _obtener_diccionario(valor: Variant) -> Dictionary:
	return (valor as Dictionary).duplicate(true) if valor is Dictionary else {}
