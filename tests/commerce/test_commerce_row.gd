extends Node

const CommerceRow = preload("res://scripts/ui/commerce/commerce_row.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var item := {
		"item_id": "test_pan",
		"nombre": "Pan",
		"descripcion": "Pan recién horneado",
		"cantidad": 3
	}
	var compra = CommerceRow.new()
	compra.configurar(item, "comprar", 12, 4, -1, true)
	add_child(compra)
	await get_tree().process_frame
	if str(compra.get_meta("ui_background_role", "")) != "button":
		errores.append("La fila de compra debe usar la superficie button compartida.")
	var margen_compra := compra.get_child(0) as MarginContainer
	if not is_instance_valid(margen_compra):
		errores.append("La fila debe usar el contenedor de márgenes compartido.")
	else:
		for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
			if int(margen_compra.get_theme_constant(lado)) != MENU_LAYOUT.MARGEN_PANEL_INTERNO:
				errores.append("La fila de comercio debe usar ocho puntos de margen interior.")
	var boton_compra := compra.find_child("CommerceActionButton", true, false) as Button
	if not is_instance_valid(boton_compra):
		errores.append("La fila de compra debe crear su botón de acción.")
	elif (boton_compra.find_child("ActionLabel", true, false) as Label).text != "Comprar" or (boton_compra.find_child("PriceLabel", true, false) as Label).text != "¤ 12":
		errores.append("La fila de compra debe mostrar la acción a la izquierda y el precio a la derecha.")
	var compra_emitida: Array[bool] = [false]
	compra.accion_solicitada.connect(func(_item: Dictionary, _indice: int, _precio: int) -> void:
		compra_emitida[0] = true
	)
	if is_instance_valid(boton_compra):
		boton_compra.pressed.emit()
	if not compra_emitida[0]:
		errores.append("La fila de compra debe emitir la solicitud de transacción.")

	var venta = CommerceRow.new()
	venta.configurar(item, "vender", 6, 3, 2)
	add_child(venta)
	await get_tree().process_frame
	var boton_venta := venta.find_child("CommerceActionButton", true, false) as Button
	if not is_instance_valid(boton_venta):
		errores.append("La fila de venta debe crear su botón de acción.")
	elif (boton_venta.find_child("ActionLabel", true, false) as Label).text != "Vender" or (boton_venta.find_child("PriceLabel", true, false) as Label).text != "¤ 6":
		errores.append("La fila de venta debe reutilizar el mismo diseño y mostrar el precio a la derecha.")
	if is_instance_valid(boton_venta) and boton_venta.custom_minimum_size.x != 126.0:
		errores.append("Las acciones de compra y venta deben compartir el mismo tamaño.")

	if not errores.is_empty():
		for error in errores:
			push_error("CommerceRow: FAIL: " + error)
		get_tree().quit(1)
		return
	print("CommerceRow: PASS")
	get_tree().quit(0)
