extends Node

const Ledger = preload("res://scripts/core/torres_economy_ledger.gd")


func _ready() -> void:
	var flags := {}
	var errores: Array[String] = []
	_registrar(flags, "Torres", "1:primavera:1", "pan", "produccion", 30, "panaderia:turno:1", errores)
	_registrar(flags, "Torres", "1:primavera:1", "pan", "consumo", 18, "hogares:grupo_a:1", errores)
	_registrar(flags, "Torres", "1:primavera:1", "pan", "importaciones", 5, "ruta:caravana:1", errores)
	_registrar(flags, "Torres", "1:primavera:1", "pan", "exportaciones", 4, "ruta:mercader:1", errores)
	_registrar(flags, "Torres", "1:primavera:1", "pan", "perdidas", 2, "panaderia:merma:1", errores)
	var balance := Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(balance.get("saldo", -999)) != 11:
		errores.append("Balance pan esperado 11; recibido %s" % str(balance.get("saldo")))

	var duplicado := Ledger.registrar_evento(flags, "Torres", "1:primavera:1", "pan", "produccion", 30, "panaderia:turno:1")
	if not bool(duplicado.get("duplicado", false)):
		errores.append("Un evento repetido debe ser idempotente")
	balance = Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	if int(balance.get("produccion", -1)) != 30:
		errores.append("El evento duplicado contó producción dos veces")

	_registrar(flags, "Froslia", "1:primavera:1", "pan", "consumo", 9, "hogares:froslia:1", errores)
	var torres := Ledger.obtener_balance(flags, "Torres", "1:primavera:1", "pan")
	var froslia := Ledger.obtener_balance(flags, "Froslia", "1:primavera:1", "pan")
	if int(torres.get("consumo", -1)) != 18 or int(froslia.get("consumo", -1)) != 9:
		errores.append("Los balances de regiones deben permanecer aislados")

	var receta := {
		"ingredientes": [
			{"item_id": "harina", "cantidad": 2},
			{"item_id": "leña", "cantidad": 1}
		],
		"resultado": {"item_id": "pan", "cantidad": 4}
	}
	var produccion := Ledger.registrar_produccion_receta(
		flags, "Torres", "1:primavera:2", "panaderia:elian:turno:2", receta
	)
	if not bool(produccion.get("ok", false)):
		errores.append("La receta ejecutada debe registrar insumos y resultado")
	var harina := Ledger.obtener_balance(flags, "Torres", "1:primavera:2", "harina")
	var lena := Ledger.obtener_balance(flags, "Torres", "1:primavera:2", "leña")
	var pan_producido := Ledger.obtener_balance(flags, "Torres", "1:primavera:2", "pan")
	if int(harina.get("consumo", -1)) != 2 or int(lena.get("consumo", -1)) != 1:
		errores.append("La producción debe descontar los insumos del balance regional")
	if int(pan_producido.get("produccion", -1)) != 4:
		errores.append("La producción debe sumar el resultado de la receta")
	var receta_duplicada := Ledger.registrar_produccion_receta(
		flags, "Torres", "1:primavera:2", "panaderia:elian:turno:2", receta
	)
	if not bool(receta_duplicada.get("ok", false)):
		errores.append("Repetir el evento de receta debe ser idempotente")
	pan_producido = Ledger.obtener_balance(flags, "Torres", "1:primavera:2", "pan")
	if int(pan_producido.get("produccion", -1)) != 4:
		errores.append("La receta duplicada no debe volver a sumar producción")

	# El consumo de hogares se agrega en un solo evento diario, sin simular
	# una compra visible por cada familia ni multiplicar eventos al reintentar.
	var consumo_hogares := Ledger.registrar_consumo_hogares_agrupado(
		flags, "Torres", "1:primavera:3", "pan", 12, 2, "hogares:torres:pan:dia3"
	)
	if not bool(consumo_hogares.get("ok", false)) or bool(consumo_hogares.get("duplicado", true)):
		errores.append("El consumo agrupado de hogares debe registrarse una vez")
	var balance_hogares := Ledger.obtener_balance(flags, "Torres", "1:primavera:3", "pan")
	if int(balance_hogares.get("consumo", -1)) != 24:
		errores.append("12 hogares x 2 panes debe registrar 24 unidades consumidas")
	var consumo_hogares_duplicado := Ledger.registrar_consumo_hogares_agrupado(
		flags, "Torres", "1:primavera:3", "pan", 12, 2, "hogares:torres:pan:dia3"
	)
	if not bool(consumo_hogares_duplicado.get("duplicado", false)):
		errores.append("El consumo agrupado repetido debe ser idempotente")
	balance_hogares = Ledger.obtener_balance(flags, "Torres", "1:primavera:3", "pan")
	if int(balance_hogares.get("consumo", -1)) != 24:
		errores.append("El reintento no debe duplicar el consumo de hogares")
	var grupo_invalido := Ledger.registrar_consumo_hogares_agrupado(
		flags, "Torres", "1:primavera:3", "pan", 0, 2, "hogares:invalido"
	)
	if bool(grupo_invalido.get("ok", false)):
		errores.append("No se deben aceptar grupos sin hogares")

	var receta_insumo_repetido := {
		"ingredientes": [
			{"item_id": "harina", "cantidad": 2},
			{"item_id": "harina", "cantidad": 3}
		],
		"resultado": {"item_id": "pan", "cantidad": 1}
	}
	var receta_agregada := Ledger.registrar_produccion_receta(
		flags, "Torres", "1:primavera:4", "panaderia:insumo-repetido:1", receta_insumo_repetido
	)
	var harina_agregada := Ledger.obtener_balance(flags, "Torres", "1:primavera:4", "harina")
	if not bool(receta_agregada.get("ok", false)) or int(harina_agregada.get("consumo", -1)) != 5:
		errores.append("Las líneas repetidas de un insumo deben sumar su cantidad")

	var serializado := JSON.stringify(flags)
	var restaurado_variant: Variant = JSON.parse_string(serializado)
	if not restaurado_variant is Dictionary:
		errores.append("El ledger debe poder serializarse en el guardado JSON")
	else:
		var balance_restaurado := Ledger.obtener_balance(restaurado_variant as Dictionary, "Torres", "1:primavera:1", "pan")
		if int(balance_restaurado.get("saldo", -999)) != 11:
			errores.append("El balance debe conservarse tras serializar y restaurar")

	var total := Ledger.obtener_balance(flags, "Torres", "1:primavera:1")
	var productos: Dictionary = total.get("productos", {})
	if int(total.get("saldo", -999)) != 11 or not productos.has("pan"):
		errores.append("El resumen regional no agrega productos correctamente")

	var invalido := Ledger.registrar_evento(flags, "Torres", "1:primavera:1", "pan", "compras", 1, "evento-invalido")
	if bool(invalido.get("ok", false)) or str(invalido.get("error", "")) != "flujo_invalido":
		errores.append("Debe rechazar tipos de flujo desconocidos")
	var cantidad_invalida := Ledger.registrar_evento(flags, "Torres", "1:primavera:1", "pan", "consumo", 0, "cero")
	if bool(cantidad_invalida.get("ok", false)):
		errores.append("Debe rechazar cantidades no positivas")

	if errores.is_empty():
		print("TORRES_ECONOMY_LEDGER_TEST: PASS")
	else:
		for error in errores:
			push_error(error)
		push_error("TORRES_ECONOMY_LEDGER_TEST: FAIL (%d)" % errores.size())
	get_tree().quit()


func _registrar(flags: Dictionary, region: String, dia: String, item_id: String, flujo: String, cantidad: int, evento_id: String, errores: Array[String]) -> void:
	var resultado := Ledger.registrar_evento(flags, region, dia, item_id, flujo, cantidad, evento_id)
	if not bool(resultado.get("ok", false)):
		errores.append("No se pudo registrar %s: %s" % [evento_id, str(resultado.get("error", "desconocido"))])
