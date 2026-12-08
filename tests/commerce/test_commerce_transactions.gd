extends Node

const CommerceService = preload("res://scripts/ui/commerce/commerce_service.gd")


class FakeInventory:
	extends RefCounted
	var items: Array[Dictionary] = []
	var rechazar_agregado := false
	var rechazar_retiro := false

	func agregar_objeto_desde_ui(item: Dictionary) -> bool:
		if rechazar_agregado:
			return false
		items.append(item.duplicate(true))
		return true

	func obtener_item(indice: int) -> Dictionary:
		if indice < 0 or indice >= items.size():
			return {}
		return items[indice].duplicate(true)

	func quitar_cantidad_desde_ui(indice: int, cantidad: int) -> bool:
		if rechazar_retiro or indice < 0 or indice >= items.size() or cantidad <= 0:
			return false
		if int(items[indice].get("cantidad", 1)) < cantidad:
			return false
		items[indice]["cantidad"] = int(items[indice].get("cantidad", 1)) - cantidad
		if int(items[indice]["cantidad"]) <= 0:
			items.remove_at(indice)
		return true


class FakeGameState:
	extends RefCounted
	var dinero := 100
	var rechazar_modificacion := false

	func obtener_dinero() -> int:
		return dinero

	func modificar_dinero(cambio: int) -> bool:
		if rechazar_modificacion or dinero + cambio < 0:
			return false
		dinero += cambio
		return true


func _ready() -> void:
	var errores: Array[String] = []
	var producto := {"item_id": "pan_test", "nombre": "Pan", "cantidad": 1, "max_stack": 10}

	# Compra correcta: cobra exactamente una vez y entrega una unidad.
	var inventario_compra = FakeInventory.new()
	var estado_compra = FakeGameState.new()
	var compra := CommerceService.ejecutar_compra(inventario_compra, estado_compra, producto, 12)
	if not bool(compra.get("ok", false)) or estado_compra.dinero != 88 or inventario_compra.items.size() != 1:
		errores.append("La compra correcta debe entregar el objeto y cobrar el precio exacto.")

	# Fondos insuficientes: no modifica inventario ni saldo.
	var inventario_sin_fondos = FakeInventory.new()
	var estado_sin_fondos = FakeGameState.new()
	estado_sin_fondos.dinero = 5
	var sin_fondos := CommerceService.ejecutar_compra(inventario_sin_fondos, estado_sin_fondos, producto, 12)
	if bool(sin_fondos.get("ok", false)) or not inventario_sin_fondos.items.is_empty() or estado_sin_fondos.dinero != 5:
		errores.append("Una compra sin fondos debe dejar intactos inventario y monedas.")

	# Pago rechazado después de insertar: revierte el objeto entregado.
	var inventario_pago_rechazado = FakeInventory.new()
	var estado_pago_rechazado = FakeGameState.new()
	estado_pago_rechazado.rechazar_modificacion = true
	var pago_rechazado := CommerceService.ejecutar_compra(inventario_pago_rechazado, estado_pago_rechazado, producto, 12)
	if bool(pago_rechazado.get("ok", false)) or not inventario_pago_rechazado.items.is_empty():
		errores.append("Una compra con pago rechazado debe retirar el objeto añadido.")

	# Inventario lleno: no cobra monedas.
	var inventario_lleno = FakeInventory.new()
	inventario_lleno.rechazar_agregado = true
	var estado_inventario_lleno = FakeGameState.new()
	var lleno := CommerceService.ejecutar_compra(inventario_lleno, estado_inventario_lleno, producto, 12)
	if bool(lleno.get("ok", false)) or estado_inventario_lleno.dinero != 100:
		errores.append("Un inventario lleno no debe cobrar la compra.")

	# Venta correcta: retira una unidad y acredita el precio.
	var inventario_venta = FakeInventory.new()
	inventario_venta.items.append(producto.duplicate(true))
	var estado_venta = FakeGameState.new()
	var venta := CommerceService.ejecutar_venta(inventario_venta, estado_venta, 0, "pan_test", 6)
	if not bool(venta.get("ok", false)) or estado_venta.dinero != 106 or not inventario_venta.items.is_empty():
		errores.append("La venta correcta debe retirar una unidad y acreditar el precio exacto.")

	# Venta con pago rechazado: restaura el objeto retirado.
	var inventario_rollback = FakeInventory.new()
	inventario_rollback.items.append(producto.duplicate(true))
	var estado_rollback = FakeGameState.new()
	estado_rollback.rechazar_modificacion = true
	var venta_rechazada := CommerceService.ejecutar_venta(inventario_rollback, estado_rollback, 0, "pan_test", 6)
	if bool(venta_rechazada.get("ok", false)) or inventario_rollback.items.size() != 1 or int(inventario_rollback.items[0].get("cantidad", 0)) != 1:
		errores.append("Una venta con pago rechazado debe restaurar el objeto.")

	# Retiro rechazado: no acredita monedas.
	var inventario_retiro_rechazado = FakeInventory.new()
	inventario_retiro_rechazado.items.append(producto.duplicate(true))
	inventario_retiro_rechazado.rechazar_retiro = true
	var estado_retiro_rechazado = FakeGameState.new()
	var retiro_rechazado := CommerceService.ejecutar_venta(inventario_retiro_rechazado, estado_retiro_rechazado, 0, "pan_test", 6)
	if bool(retiro_rechazado.get("ok", false)) or estado_retiro_rechazado.dinero != 100 or inventario_retiro_rechazado.items.size() != 1:
		errores.append("Un retiro rechazado no debe acreditar monedas ni perder el objeto.")

	# Producto o precio inválido: no toca los datos.
	var inventario_invalido = FakeInventory.new()
	var estado_invalido = FakeGameState.new()
	var compra_invalida := CommerceService.ejecutar_compra(inventario_invalido, estado_invalido, producto, 0)
	if bool(compra_invalida.get("ok", false)) or estado_invalido.dinero != 100 or not inventario_invalido.items.is_empty():
		errores.append("Una compra con precio inválido no debe modificar el estado.")

	# Índice obsoleto: no cambia el saldo.
	var inventario_obsoleto = FakeInventory.new()
	inventario_obsoleto.items.append(producto.duplicate(true))
	var estado_obsoleto = FakeGameState.new()
	var obsoleto := CommerceService.ejecutar_venta(inventario_obsoleto, estado_obsoleto, 0, "otro_id", 6)
	if bool(obsoleto.get("ok", false)) or estado_obsoleto.dinero != 100 or inventario_obsoleto.items.size() != 1:
		errores.append("Una venta con identidad obsoleta no debe alterar inventario ni saldo.")

	if not errores.is_empty():
		for error in errores:
			push_error("CommerceTransactions: FAIL: " + error)
		get_tree().quit(1)
		return
	print("CommerceTransactions: PASS")
	get_tree().quit(0)
