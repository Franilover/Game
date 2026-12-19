extends Node
## Contratos de cuentas domésticas, compras verificadas y persistencia.

const Households = preload("res://scripts/core/household_economy_service.gd")
const Ledger = preload("res://scripts/core/torres_economy_ledger.gd")
const StockTransfers = preload("res://scripts/core/building_stock_transfer_service.gd")
const Payroll = preload("res://scripts/core/household_payroll_service.gd")
const NPCSchedule = preload("res://scripts/world/npc/npc_schedule_economy_service.gd")
const BuildingImports = preload("res://scripts/core/building_import_service.gd")
const CommerceTax = preload("res://scripts/core/commerce_tax_service.gd")


func _ready() -> void:
	var flags := {"existencias_edificios": {"panaderia": {"pan": 5}}}
	var errores: Array[String] = []
	if not Households.obtener_cuenta(flags, "ivo").is_empty():
		errores.append("Un hogar sin configuración no debe recibir saldo automático")

	var creada := Households.configurar_cuenta(flags, "ivo", 30)
	if not bool(creada.get("ok", false)) or int(creada.get("cuenta", {}).get("saldo", -1)) != 30:
		errores.append("Debe crear una cuenta con el saldo inicial explícito")
	var repetida := Households.configurar_cuenta(flags, "ivo", 999)
	if not bool(repetida.get("existente", false)) or int(repetida.get("cuenta", {}).get("saldo", -1)) != 30:
		errores.append("Reconfigurar no debe sobrescribir el saldo de un hogar existente")

	var sin_fondos := Households.ejecutar_compra(
		flags, "ivo", "panaderia", "pan", 4, 10, "Torres", "1:primavera:1", "ivo:pan:1"
	)
	if bool(sin_fondos.get("ok", false)) or str(sin_fondos.get("error", "")) != "fondos_insuficientes":
		errores.append("Debe rechazar compras superiores al saldo")
	if int((flags.get("existencias_edificios", {}) as Dictionary).get("panaderia", {}).get("pan", -1)) != 5:
		errores.append("Una compra sin fondos no debe modificar existencias")

	var sin_stock := Households.ejecutar_compra(
		flags, "ivo", "panaderia", "pan", 6, 1, "Torres", "1:primavera:1", "ivo:pan:2"
	)
	if bool(sin_stock.get("ok", false)) or str(sin_stock.get("error", "")) != "stock_insuficiente":
		errores.append("Debe rechazar compras superiores al stock")

	var compra := Households.ejecutar_compra(
		flags, "ivo", "panaderia", "pan", 2, 10, "Torres", "1:primavera:1", "ivo:pan:3"
	)
	if not bool(compra.get("ok", false)) or bool(compra.get("duplicado", true)):
		errores.append("La compra válida debe completarse una sola vez")
	var cuenta := Households.obtener_cuenta(flags, "ivo")
	if int(cuenta.get("saldo", -1)) != 10:
		errores.append("El hogar debe pagar 20 monedas")
	if int(cuenta.get("inventario", {}).get("pan", -1)) != 2:
		errores.append("Los dos panes deben entrar al inventario doméstico")
	var existencias: Dictionary = flags.get("existencias_edificios", {})
	if int(existencias.get("panaderia", {}).get("pan", -1)) != 3:
		errores.append("La panadería debe descontar dos panes")
	var economia_venta: Dictionary = flags.get("economia_pagadores_v1", {})
	var pagadores_venta: Dictionary = economia_venta.get("pagadores", {})
	var caja_panaderia: Dictionary = pagadores_venta.get("negocio:panaderia", {})
	if int(caja_panaderia.get("saldo", -1)) != 20 or int(caja_panaderia.get("ingresos_ventas", -1)) != 20:
		errores.append("El pago del hogar debe acreditarse en la caja del negocio vendedor")
	var balance := Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(balance.get("consumo", -1)) != 0:
		errores.append("Comprar pan no debe contabilizarlo como consumido")

	var duplicada := Households.ejecutar_compra(
		flags, "ivo", "panaderia", "pan", 2, 10, "Torres", "1:primavera:1", "ivo:pan:3"
	)
	if not bool(duplicada.get("ok", false)) or not bool(duplicada.get("duplicado", false)):
		errores.append("Reintentar una compra confirmada debe devolver el mismo resultado")
	cuenta = Households.obtener_cuenta(flags, "ivo")
	balance = Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(cuenta.get("saldo", -1)) != 10 or int(balance.get("consumo", -1)) != 0:
		errores.append("Un reintento no debe cobrar ni consumir dos veces")

	var consumo := Households.consumir(
		flags, "ivo", "pan", 1, "Torres", "1:primavera:1", "ivo:desayuno:1"
	)
	if not bool(consumo.get("ok", false)) or bool(consumo.get("duplicado", true)):
		errores.append("El hogar debe poder consumir bienes de su inventario")
	cuenta = Households.obtener_cuenta(flags, "ivo")
	balance = Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(cuenta.get("inventario", {}).get("pan", -1)) != 1 or int(balance.get("consumo", -1)) != 1:
		errores.append("Consumir una unidad debe reducir inventario y sumar una unidad regional")
	var desayuno_siguiente := Households.consumir(
		flags, "ivo", "pan", 1, "Torres", "1:primavera:2", "ivo:desayuno:2"
	)
	cuenta = Households.obtener_cuenta(flags, "ivo")
	var balance_dos_dias := Ledger.obtener_balance(flags, "Torres", "1:primavera:2", "pan")
	if not bool(desayuno_siguiente.get("ok", false)) or int(cuenta.get("inventario", {}).get("pan", 0)) != 0:
		errores.append("El pan reservado debe consumirse en el desayuno del día siguiente")
	if int(balance_dos_dias.get("consumo", 0)) != 1:
		errores.append("El desayuno siguiente debe contabilizar su consumo en el día correcto")
	var consumo_duplicado := Households.consumir(
		flags, "ivo", "pan", 1, "Torres", "1:primavera:1", "ivo:desayuno:1"
	)
	if not bool(consumo_duplicado.get("duplicado", false)):
		errores.append("El consumo repetido debe ser idempotente")
	cuenta = Households.obtener_cuenta(flags, "ivo")
	balance = Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(cuenta.get("inventario", {}).get("pan", 0)) != 0 or int(balance.get("consumo", -1)) != 1:
		errores.append("Reintentar el consumo no debe volver a descontar inventario ni alterar el día anterior")


	# La compra de pan a Saira acredita su cuenta comercial, no la panadería.
	var flags_compra_saira: Dictionary = {"existencias_edificios": {"casa_comercio": {"pan": 2}}}
	Households.configurar_cuenta(flags_compra_saira, "aldeano", 8)
	var compra_saira := Households.ejecutar_compra(
		flags_compra_saira, "aldeano", "casa_comercio", "pan", 2, 4,
		"Torres", "1:primavera:1", "aldeano:pan:saira", "saira", "panaderia", 2
	)
	var economia_saira: Dictionary = flags_compra_saira.get("economia_pagadores_v1", {})
	var pagadores_saira: Dictionary = economia_saira.get("pagadores", {})
	var caja_saira: Dictionary = pagadores_saira.get("negocio:saira", {})
	var caja_panaderia_saira: Dictionary = pagadores_saira.get("negocio:panaderia", {})
	if not bool(compra_saira.get("ok", false)) or int(caja_saira.get("saldo", -1)) != 4:
		errores.append("Saira debe conservar sólo el margen minorista de la compra")
	if int(caja_panaderia_saira.get("saldo", -1)) != 4:
		errores.append("Panadería debe recibir el pago mayorista dentro de la misma compra")
	var transaccion_saira: Dictionary = compra_saira.get("transaccion", {})
	if int(transaccion_saira.get("importe_proveedor", -1)) != 4 or int(transaccion_saira.get("margen_comercio", -1)) != 4:
		errores.append("La transacción doméstica debe conservar coste mayorista y margen comercial")
	var compra_saira_repetida := Households.ejecutar_compra(
		flags_compra_saira, "aldeano", "casa_comercio", "pan", 2, 4,
		"Torres", "1:primavera:1", "aldeano:pan:saira", "saira", "panaderia", 2
	)
	economia_saira = flags_compra_saira.get("economia_pagadores_v1", {})
	pagadores_saira = economia_saira.get("pagadores", {})
	caja_saira = pagadores_saira.get("negocio:saira", {})
	caja_panaderia_saira = pagadores_saira.get("negocio:panaderia", {})
	if not bool(compra_saira_repetida.get("duplicado", false)) or int(caja_saira.get("saldo", -1)) != 4 or int(caja_panaderia_saira.get("saldo", -1)) != 4:
		errores.append("Reintentar la compra no debe duplicar ni el margen ni el pago mayorista")

	# Las compras de jugador sin caja suficiente generan una deuda separada.
	var flags_deuda_comercial: Dictionary = {}
	var gasto_comercial := Households.registrar_gasto_negocio(
		flags_deuda_comercial, "forja", 10, "1:primavera:1", "compra_jugador:forja:prueba"
	)
	var economia_deuda: Dictionary = flags_deuda_comercial.get("economia_pagadores_v1", {})
	var pagadores_deuda: Dictionary = economia_deuda.get("pagadores", {})
	var caja_deuda_forja: Dictionary = pagadores_deuda.get("negocio:forja", {})
	if not bool(gasto_comercial.get("ok", false)) or int(caja_deuda_forja.get("saldo", -1)) != 0 or int(caja_deuda_forja.get("deuda_compras_jugador", -1)) != 10:
		errores.append("Una compra sin efectivo debe registrar deuda sin negativizar la caja")
	var ingreso_deuda := Households.registrar_ingreso_negocio(
		flags_deuda_comercial, "forja", 14, "1:primavera:2", "venta_forja:amortizar"
	)
	economia_deuda = flags_deuda_comercial.get("economia_pagadores_v1", {})
	pagadores_deuda = economia_deuda.get("pagadores", {})
	caja_deuda_forja = pagadores_deuda.get("negocio:forja", {})
	if not bool(ingreso_deuda.get("ok", false)) or int(caja_deuda_forja.get("deuda_compras_jugador", -1)) != 0 or int(caja_deuda_forja.get("saldo", -1)) != 4:
		errores.append("Los ingresos posteriores deben pagar primero la deuda comercial y acreditar sólo el excedente")

	# Saldos negativos guardados por versiones anteriores se migran a deuda comercial.
	var flags_deuda_legacy: Dictionary = {"economia_pagadores_v1": {"pagadores": {
		"negocio:forja": {"saldo": -6}
	}}}
	var ingreso_legacy_comercial := Households.registrar_ingreso_negocio(
		flags_deuda_legacy, "forja", 10, "1:primavera:2", "venta_forja:legacy"
	)
	var economia_legacy_comercial: Dictionary = flags_deuda_legacy.get("economia_pagadores_v1", {})
	var pagadores_legacy_comercial: Dictionary = economia_legacy_comercial.get("pagadores", {})
	var caja_legacy_comercial: Dictionary = pagadores_legacy_comercial.get("negocio:forja", {})
	if not bool(ingreso_legacy_comercial.get("ok", false)) or int(caja_legacy_comercial.get("deuda_compras_jugador", -1)) != 0 or int(caja_legacy_comercial.get("saldo", -1)) != 4:
		errores.append("Un saldo comercial negativo heredado debe convertirse en deuda y liquidarse con ingresos")

	# Simulación de la demanda diaria de las seis rutinas de compra activas en Supabase.
	var flags_ciclo_diario: Dictionary = {"existencias_edificios": {"casa_comercio": {"pan": 12}}}
	for indice_hogar in range(6):
		var hogar_id := "hogar_rutina_%d" % indice_hogar
		Households.configurar_cuenta(flags_ciclo_diario, hogar_id, 8)
		var compra_diaria := Households.ejecutar_compra(
			flags_ciclo_diario, hogar_id, "casa_comercio", "pan", 2, 4,
			"Torres", "1:primavera:1", "rutina_pan:%s" % hogar_id,
			"saira", "panaderia", 2
		)
		if not bool(compra_diaria.get("ok", false)):
			errores.append("Cada hogar de la rutina diaria debe comprar dos panes si tiene saldo y stock")
			break
	var stock_ciclo: Dictionary = flags_ciclo_diario.get("existencias_edificios", {}).get("casa_comercio", {})
	var economia_ciclo: Dictionary = flags_ciclo_diario.get("economia_pagadores_v1", {})
	var pagadores_ciclo: Dictionary = economia_ciclo.get("pagadores", {})
	var caja_saira_ciclo: Dictionary = pagadores_ciclo.get("negocio:saira", {})
	var caja_panaderia_ciclo: Dictionary = pagadores_ciclo.get("negocio:panaderia", {})
	if int(stock_ciclo.get("pan", 0)) != 0 or int(caja_saira_ciclo.get("saldo", -1)) != 24 or int(caja_panaderia_ciclo.get("saldo", -1)) != 24:
		errores.append("Seis compras deben liquidar 24 monedas a Saira y 24 a Panadería sin perder stock")
	for indice_hogar in range(6):
		var hogar_id := "hogar_rutina_%d" % indice_hogar
		var cena := Households.consumir(
			flags_ciclo_diario, hogar_id, "pan", 1, "Torres",
			"1:primavera:1", "cena:%s" % hogar_id
		)
		var desayuno := Households.consumir(
			flags_ciclo_diario, hogar_id, "pan", 1, "Torres",
			"1:primavera:2", "desayuno:%s" % hogar_id
		)
		if not bool(cena.get("ok", false)) or not bool(desayuno.get("ok", false)):
			errores.append("Cada hogar debe consumir la reserva en cena y desayuno sin compras extra")
			break
	var consumo_cena := Ledger.obtener_balance(flags_ciclo_diario, "Torres", "1:primavera:1", "pan")
	var consumo_desayuno := Ledger.obtener_balance(flags_ciclo_diario, "Torres", "1:primavera:2", "pan")
	if int(consumo_cena.get("consumo", -1)) != 6 or int(consumo_desayuno.get("consumo", -1)) != 6:
		errores.append("El consumo de los seis hogares debe quedar registrado en el día correspondiente")

	# Liquidación mayorista: la compra minorista de Saira paga al proveedor
	# Panadería sin crear dinero y de forma idempotente.
	var flags_mayorista: Dictionary = {}
	var caja_inicial_saira := Households.registrar_ingreso_negocio(
		flags_mayorista, "saira", 8, "1:primavera:1", "venta_minorista:prueba"
	)
	var pago_mayorista := Households.transferir_fondos_negocios(
		flags_mayorista, "saira", "panaderia", 4, "1:primavera:1", "saira:proveedor:pan:prueba"
	)
	var pago_mayorista_duplicado := Households.transferir_fondos_negocios(
		flags_mayorista, "saira", "panaderia", 4, "1:primavera:1", "saira:proveedor:pan:prueba"
	)
	var economia_mayorista: Dictionary = flags_mayorista.get("economia_pagadores_v1", {})
	var pagadores_mayorista: Dictionary = economia_mayorista.get("pagadores", {})
	var caja_mayorista_saira: Dictionary = pagadores_mayorista.get("negocio:saira", {})
	var caja_mayorista_panaderia: Dictionary = pagadores_mayorista.get("negocio:panaderia", {})
	if not bool(caja_inicial_saira.get("ok", false)) or not bool(pago_mayorista.get("ok", false)) or not bool(pago_mayorista_duplicado.get("duplicado", false)):
		errores.append("La compra mayorista entre Saira y Panadería debe quedar registrada una sola vez.")
	if int(caja_mayorista_saira.get("saldo", -1)) != 4 or int(caja_mayorista_panaderia.get("saldo", -1)) != 4:
		errores.append("El pago mayorista debe descontar la caja de Saira y acreditar la de Panadería.")

	# Ventas directas del jugador también llegan a caja y no se duplican.
	var ingreso_saira := Households.registrar_ingreso_negocio(
		flags_compra_saira, "saira", 5, "1:primavera:1", "venta_jugador:prueba"
	)
	var ingreso_saira_duplicado := Households.registrar_ingreso_negocio(
		flags_compra_saira, "saira", 5, "1:primavera:1", "venta_jugador:prueba"
	)
	economia_saira = flags_compra_saira.get("economia_pagadores_v1", {})
	pagadores_saira = economia_saira.get("pagadores", {})
	caja_saira = pagadores_saira.get("negocio:saira", {})
	if not bool(ingreso_saira.get("ok", false)) or not bool(ingreso_saira_duplicado.get("duplicado", false)) or int(caja_saira.get("saldo", -1)) != 9:
		errores.append("Los ingresos de venta del jugador deben acreditarse una sola vez")

	var ingreso_sin_cuenta := Households.acreditar_ingreso(
		flags, "sin_cuenta", 15, "salario", "Torres", "1:primavera:1", "turno:sin_cuenta:1"
	)
	if bool(ingreso_sin_cuenta.get("ok", false)) or str(ingreso_sin_cuenta.get("error", "")) != "cuenta_no_configurada":
		errores.append("Un ingreso no debe crear una cuenta doméstica")

	var ingreso_invalido := Households.acreditar_ingreso(
		flags, "ivo", 0, "salario", "Torres", "1:primavera:1", "turno:ivo:0"
	)
	if bool(ingreso_invalido.get("ok", false)) or str(ingreso_invalido.get("error", "")) != "importe_invalido":
		errores.append("Un ingreso sin importe positivo debe rechazarse")

	var ingreso := Households.acreditar_ingreso(
		flags, "ivo", 25, "salario", "Torres", "1:primavera:1", "turno:ivo:1"
	)
	if not bool(ingreso.get("ok", false)) or bool(ingreso.get("duplicado", true)):
		errores.append("Debe acreditar un ingreso explícito a una cuenta existente")
	cuenta = Households.obtener_cuenta(flags, "ivo")
	if int(cuenta.get("saldo", -1)) != 35:
		errores.append("El ingreso debe aumentar el saldo exactamente en 25")

	var ingreso_duplicado := Households.acreditar_ingreso(
		flags, "ivo", 25, "salario", "Torres", "1:primavera:1", "turno:ivo:1"
	)
	if not bool(ingreso_duplicado.get("ok", false)) or not bool(ingreso_duplicado.get("duplicado", false)):
		errores.append("Reintentar una nómina no debe duplicar el pago")
	cuenta = Households.obtener_cuenta(flags, "ivo")
	if int(cuenta.get("saldo", -1)) != 35:
		errores.append("Una nómina repetida no debe volver a acreditar dinero")

	var otro_hogar := Households.configurar_cuenta(flags, "mara", 7)
	if not bool(otro_hogar.get("ok", false)) or int(Households.obtener_cuenta(flags, "mara").get("saldo", -1)) != 7:
		errores.append("Cada hogar debe mantener su propio saldo")

	# Elian conserva dos panes para venta directa y entrega sólo el excedente.
	if StockTransfers.calcular_cantidad_mayorista(1, 2) != 0:
		errores.append("Con menos de dos panes, no debe retirarse stock de la Panadería")
	if StockTransfers.calcular_cantidad_mayorista(2, 2) != 0:
		errores.append("Las dos primeras unidades deben quedar disponibles en Panadería")
	if StockTransfers.calcular_cantidad_mayorista(3, 2) != 1:
		errores.append("El excedente de la tercera unidad debe abastecer a Saira")
	if StockTransfers.calcular_cantidad_mayorista(8, 2) != 6:
		errores.append("Deben reservarse dos unidades para la venta directa de Elian")

	# La importación añade stock y balance regional una sola vez.
	var flags_importacion: Dictionary = {"existencias_edificios": {"casa_comercio": {}}}
	var importacion := BuildingImports.importar(
		flags_importacion, "casa_comercio", "harina", 40,
		"Torres", "1:primavera:1", "saira:importacion:harina:1:primavera:1"
	)
	var stock_importado: Dictionary = (flags_importacion.get("existencias_edificios", {}) as Dictionary).get("casa_comercio", {})
	var balance_importado := Ledger.obtener_balance(flags_importacion, "Torres", "1:primavera:1", "harina")
	if not bool(importacion.get("ok", false)) or int(stock_importado.get("harina", 0)) != 40 or int(balance_importado.get("importaciones", 0)) != 40:
		errores.append("La importación de harina debe añadir existencias y registrarse en el balance regional")
	var importacion_duplicada := BuildingImports.importar(
		flags_importacion, "casa_comercio", "harina", 40,
		"Torres", "1:primavera:1", "saira:importacion:harina:1:primavera:1"
	)
	stock_importado = (flags_importacion.get("existencias_edificios", {}) as Dictionary).get("casa_comercio", {})
	if not bool(importacion_duplicada.get("duplicado", false)) or int(stock_importado.get("harina", 0)) != 40:
		errores.append("Reintentar la importación diaria no debe duplicar harina")
	var importacion_invalida := BuildingImports.importar(
		flags_importacion, "casa_comercio", "harina", 0,
		"Torres", "1:primavera:1", "saira:importacion:invalida"
	)
	if bool(importacion_invalida.get("ok", false)):
		errores.append("La importación debe rechazar cantidades no positivas")

	# Entrega mayorista de Elian a Saira: conserva unidades y es idempotente.
	var flags_traslado := {"existencias_edificios": {
		"panaderia": {"pan": 8},
		"casa_comercio": {"pan": 1}
	}}
	var entrega := StockTransfers.transferir(
		flags_traslado, "panaderia", "casa_comercio", "pan", 6, "elian:saira:dia1:hornear"
	)
	var stock_traslado: Dictionary = flags_traslado.get("existencias_edificios", {})
	if not bool(entrega.get("ok", false)) or int(stock_traslado.get("panaderia", {}).get("pan", -1)) != 2:
		errores.append("La entrega debe descontar exactamente seis panes de Elian")
	if int(stock_traslado.get("casa_comercio", {}).get("pan", -1)) != 7:
		errores.append("La entrega debe sumar seis panes al stock de Saira")
	var reintento_entrega := StockTransfers.transferir(
		flags_traslado, "panaderia", "casa_comercio", "pan", 6, "elian:saira:dia1:hornear"
	)
	stock_traslado = flags_traslado.get("existencias_edificios", {})
	if not bool(reintento_entrega.get("duplicado", false)) or int(stock_traslado.get("casa_comercio", {}).get("pan", -1)) != 7:
		errores.append("Reintentar una entrega no debe duplicar el stock de Saira")
	var sin_stock_para_entrega := StockTransfers.transferir(
		flags_traslado, "panaderia", "casa_comercio", "pan", 3, "elian:saira:dia1:extra"
	)
	stock_traslado = flags_traslado.get("existencias_edificios", {})
	if bool(sin_stock_para_entrega.get("ok", false)) or int(stock_traslado.get("casa_comercio", {}).get("pan", -1)) != 7:
		errores.append("Una entrega sin stock suficiente debe fallar sin modificar destino")
	if int(stock_traslado.get("panaderia", {}).get("pan", -1)) + int(stock_traslado.get("casa_comercio", {}).get("pan", -1)) != 9:
		errores.append("El traslado debe conservar el total de unidades")

	# Nómina diaria: el hogar recibe el salario y el empleador registra la deuda.
	var flags_nomina: Dictionary = {}
	var nomina := Payroll.pagar_salario_diario(
		flags_nomina, "npc-bruna", "negocio", "forja", 24,
		"Torres", "1:primavera:1", "nomina:npc-bruna:1:primavera:1"
	)
	var cuenta_nomina := Households.obtener_cuenta(flags_nomina, "npc-bruna")
	var economia_pagadores: Dictionary = flags_nomina.get("economia_pagadores_v1", {})
	var pagadores: Dictionary = economia_pagadores.get("pagadores", {})
	var caja_forja: Dictionary = pagadores.get("negocio:forja", {})
	if not bool(nomina.get("ok", false)) or int(cuenta_nomina.get("saldo", -1)) != 24:
		errores.append("La nómina debe crear la cuenta del trabajador y acreditar el salario")
	if int(caja_forja.get("saldo", 0)) != 0 or int(caja_forja.get("deuda_nomina", 0)) != 24:
		errores.append("La nómina no debe dejar caja negativa; la deuda debe ser positiva y separada")
	var nomina_repetida := Payroll.pagar_salario_diario(
		flags_nomina, "npc-bruna", "negocio", "forja", 24,
		"Torres", "1:primavera:1", "nomina:npc-bruna:1:primavera:1"
	)
	cuenta_nomina = Households.obtener_cuenta(flags_nomina, "npc-bruna")
	economia_pagadores = flags_nomina.get("economia_pagadores_v1", {})
	pagadores = economia_pagadores.get("pagadores", {})
	caja_forja = pagadores.get("negocio:forja", {})
	if not bool(nomina_repetida.get("duplicado", false)) or int(cuenta_nomina.get("saldo", -1)) != 24 or int(caja_forja.get("saldo", 0)) != 0 or int(caja_forja.get("deuda_nomina", 0)) != 24:
		errores.append("Una nómina repetida no debe duplicar salario ni deuda")

	# Los ingresos posteriores amortizan deuda antigua y cubren la nómina nueva.
	var venta_forja := Households.registrar_ingreso_negocio(
		flags_nomina, "forja", 30, "1:primavera:2", "venta_tienda_forja:dia2"
	)
	var nomina_con_caja := Payroll.pagar_salario_diario(
		flags_nomina, "npc-bruna", "negocio", "forja", 24,
		"Torres", "1:primavera:2", "nomina:npc-bruna:1:primavera:2"
	)
	economia_pagadores = flags_nomina.get("economia_pagadores_v1", {})
	pagadores = economia_pagadores.get("pagadores", {})
	caja_forja = pagadores.get("negocio:forja", {})
	var detalle_nomina: Dictionary = nomina_con_caja.get("nomina", {})
	if not bool(venta_forja.get("ok", false)) or not bool(nomina_con_caja.get("ok", false)):
		errores.append("La caja del negocio debe aceptar ingresos y usarlos para pagar nóminas.")
	if int(caja_forja.get("saldo", -1)) != 0 or int(caja_forja.get("deuda_nomina", -1)) != 18:
		errores.append("El efectivo de Forja debe reducir la deuda salarial acumulada.")
	if int(detalle_nomina.get("deuda_anterior_pagada", 0)) != 24 or int(detalle_nomina.get("importe_cubierto_por_caja", 0)) != 6:
		errores.append("La nómina debe mostrar cuánto pagó de deuda anterior y del salario actual.")
	# Bono diario de Ivo: se acredita aparte del salario y no se duplica por tick.
	var flags_bono: Dictionary = {}
	var bono := Payroll.pagar_salario_diario(
		flags_bono, "npc-ivo", "reino", "torres", 25,
		"Torres", "1:primavera:1", "bono:npc-ivo:1:primavera:1"
	)
	var cuenta_bono := Households.obtener_cuenta(flags_bono, "npc-ivo")
	if not bool(bono.get("ok", false)) or int(cuenta_bono.get("saldo", -1)) != 25:
		errores.append("El bono diario de Ivo debe acreditar 25 monedas")
	var bono_repetido := Payroll.pagar_salario_diario(
		flags_bono, "npc-ivo", "reino", "torres", 25,
		"Torres", "1:primavera:1", "bono:npc-ivo:1:primavera:1"
	)
	cuenta_bono = Households.obtener_cuenta(flags_bono, "npc-ivo")
	if not bool(bono_repetido.get("duplicado", false)) or int(cuenta_bono.get("saldo", -1)) != 25:
		errores.append("El bono repetido dentro del mismo día no debe duplicarse")
	var bono_dia_siguiente := Payroll.pagar_salario_diario(
		flags_bono, "npc-ivo", "reino", "torres", 25,
		"Torres", "1:primavera:2", "bono:npc-ivo:1:primavera:2"
	)
	cuenta_bono = Households.obtener_cuenta(flags_bono, "npc-ivo")
	if not bool(bono_dia_siguiente.get("ok", false)) or int(cuenta_bono.get("saldo", -1)) != 50:
		errores.append("El bono debe volver a acreditarse al comenzar un nuevo día")

	# Partidas antiguas: convertir el saldo negativo heredado en deuda positiva.
	var flags_legacy: Dictionary = {"economia_pagadores_v1": {"pagadores": {
		"negocio:panaderia": {"saldo": -44, "nomina_acumulada": 44}
	}}}
	var nomina_legacy := Payroll.pagar_salario_diario(
		flags_legacy, "npc-elian", "negocio", "panaderia", 22,
		"Torres", "1:primavera:2", "nomina:npc-elian:1:primavera:2"
	)
	var economia_legacy: Dictionary = flags_legacy.get("economia_pagadores_v1", {})
	var pagadores_legacy: Dictionary = economia_legacy.get("pagadores", {})
	var caja_legacy: Dictionary = pagadores_legacy.get("negocio:panaderia", {})
	if not bool(nomina_legacy.get("ok", false)) or int(caja_legacy.get("saldo", -1)) != 0 or int(caja_legacy.get("deuda_nomina", 0)) != 66:
		errores.append("Un saldo negativo antiguo debe migrar a deuda positiva sin volver a negativizar caja")

	# La panadería se abastece con producto terminado sin depender de una
	# estación de horno. Debe cubrir la reserva de tienda y la demanda diaria.
	if NPCSchedule.calcular_faltante_pan_diario(0, 0, 6) != 38:
		errores.append("La reposición debe cubrir tres panes por habitante y una reserva de veinte.")
	if NPCSchedule.calcular_faltante_pan_diario(20, 18, 6) != 0:
		errores.append("No debe importar pan cuando ya existe un excedente para la demanda diaria.")
	if NPCSchedule.calcular_faltante_pan_diario(0, 20, 6) != 20:
		errores.append("Debe reponer veinte panes de reserva y mantener excedente para Saira.")

	var nomina_invalida := Payroll.pagar_salario_diario(
		flags_nomina, "npc-bruna", "negocio", "forja", 0,
		"Torres", "1:primavera:1", "nomina:invalida"
	)
	if bool(nomina_invalida.get("ok", false)):
		errores.append("La nómina debe rechazar importes no positivos")

	# Impuesto comercial: ventas finales acumuladas, liquidación semanal e idempotencia.
	var flags_impuestos: Dictionary = {"economia_pagadores_v1": {"pagadores": {
		"negocio:saira": {"saldo": 50},
		"negocio:forja": {"saldo": 2},
		"negocio:panaderia": {"saldo": 1},
		"reino:torres": {"saldo": 0}
	}}}
	var venta_impuesto_1 := CommerceTax.registrar_venta_gravable(
		flags_impuestos, "saira", 25, "1:primavera:1", "venta:saira:1"
	)
	var venta_impuesto_2 := CommerceTax.registrar_venta_gravable(
		flags_impuestos, "saira", 25, "1:primavera:2", "venta:saira:2"
	)
	var venta_impuesto_duplicada := CommerceTax.registrar_venta_gravable(
		flags_impuestos, "saira", 25, "1:primavera:2", "venta:saira:2"
	)
	var venta_forja_impuesto := CommerceTax.registrar_venta_gravable(
		flags_impuestos, "forja", 20, "1:primavera:3", "venta:forja:1"
	)
	var venta_panaderia_impuesto := CommerceTax.registrar_venta_gravable(
		flags_impuestos, "panaderia", 100, "1:primavera:4", "venta:panaderia:1"
	)
	if not bool(venta_impuesto_1.get("ok", false)) or not bool(venta_impuesto_2.get("ok", false)) or not bool(venta_forja_impuesto.get("ok", false)) or not bool(venta_panaderia_impuesto.get("ok", false)):
		errores.append("Las ventas finales deben acumular su base imponible.")
	if not bool(venta_impuesto_duplicada.get("duplicado", false)):
		errores.append("Una venta repetida no debe aumentar la base imponible.")
	var liquidacion_impuestos := CommerceTax.liquidar_periodo(
		flags_impuestos, "1:primavera:5", 1000, "reino:torres"
	)
	var economia_impuestos: Dictionary = flags_impuestos.get("economia_pagadores_v1", {})
	var pagadores_impuestos: Dictionary = economia_impuestos.get("pagadores", {})
	var caja_saira_impuesto: Dictionary = pagadores_impuestos.get("negocio:saira", {})
	var caja_forja_impuesto: Dictionary = pagadores_impuestos.get("negocio:forja", {})
	var caja_panaderia_impuesto: Dictionary = pagadores_impuestos.get("negocio:panaderia", {})
	var tesoro_impuesto: Dictionary = pagadores_impuestos.get("reino:torres", {})
	var detalle_liquidacion: Dictionary = liquidacion_impuestos.get("liquidacion", {})
	if not bool(liquidacion_impuestos.get("ok", false)) or int(detalle_liquidacion.get("base_imponible", -1)) != 170 or int(detalle_liquidacion.get("impuesto_calculado", -1)) != 17:
		errores.append("La liquidación semanal debe calcular el 10 % sobre las ventas finales acumuladas.")
	if int(caja_saira_impuesto.get("saldo", -1)) != 45 or int(caja_forja_impuesto.get("saldo", -1)) != 0:
		errores.append("El impuesto debe descontarse de la caja de cada comercio sin dejar saldos negativos.")
	if int(caja_panaderia_impuesto.get("deuda_impuestos", -1)) != 9 or int(tesoro_impuesto.get("saldo", -1)) != 8:
		errores.append("La falta de efectivo debe quedar como deuda tributaria y sólo el dinero cobrado entra al tesoro.")
	var liquidacion_repetida := CommerceTax.liquidar_periodo(
		flags_impuestos, "1:primavera:5", 1000, "reino:torres"
	)
	if not bool(liquidacion_repetida.get("duplicado", false)) or int(tesoro_impuesto.get("saldo", -1)) != 8:
		errores.append("La liquidación del mismo quinto día no debe volver a cobrar ni duplicar ingresos del tesoro.")

	var serializado := JSON.stringify(flags)
	var restaurado: Variant = JSON.parse_string(serializado)
	if not restaurado is Dictionary:
		errores.append("Las cuentas domésticas deben persistir en JSON")
	else:
		var cuenta_restaurada := Households.obtener_cuenta(restaurado as Dictionary, "ivo")
		if int(cuenta_restaurada.get("saldo", -1)) != 35 or int(cuenta_restaurada.get("inventario", {}).get("pan", 0)) != 0:
			errores.append("Saldo e inventario deben conservarse tras cargar después de cena y desayuno")

	if errores.is_empty():
		print("HOUSEHOLD_ECONOMY_SERVICE_TEST: PASS")
	else:
		for error in errores:
			push_error(error)
		push_error("HOUSEHOLD_ECONOMY_SERVICE_TEST: FAIL (%d)" % errores.size())
	get_tree().quit()
