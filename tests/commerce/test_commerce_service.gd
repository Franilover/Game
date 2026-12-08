extends Node

const CommerceService = preload("res://scripts/ui/commerce/commerce_service.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var precio_base := CommerceService.calcular_precio_compra(100, 5, 5, 0)
	var precio_escaso := CommerceService.calcular_precio_compra(100, 1, 5, 0)
	var precio_demandado := CommerceService.calcular_precio_compra(100, 5, 5, 5)
	var precio_compra_tras_venta := CommerceService.calcular_precio_compra(100, 0, 5, 10)
	var precio_saturado := CommerceService.calcular_precio_venta(100, 10, 5, 0)
	var precio_venta_normal := CommerceService.calcular_precio_venta(100, 2, 5, 0)
	if [precio_base, precio_escaso, precio_demandado, precio_compra_tras_venta] != [100, 100, 100, 100]:
		errores.append("Una transacción, el stock local o la demanda sin agregación no deben alterar el precio de mostrador.")
	if precio_saturado != 50 or precio_venta_normal != 50:
		errores.append("La recompra debe conservar un margen fijo independiente del stock de la tienda.")
	var pan_precios := [
		CommerceService.calcular_precio_compra(4, 3, 3, 0),
		CommerceService.calcular_precio_compra(4, 2, 3, 0),
		CommerceService.calcular_precio_compra(4, 1, 3, 0),
		CommerceService.calcular_precio_compra(4, 0, 3, 0)
	]
	if pan_precios != [4, 4, 4, 4]:
		errores.append("Comprar la última unidad no debe subir automáticamente el precio del pan.")
	if precio_escaso > 180 or precio_escaso < 65:
		errores.append("El precio de compra debe respetar los límites económicos.")
	if CommerceService.ajustar_demanda(10, 1) != 10:
		errores.append("La demanda debe respetar su límite superior.")
	if CommerceService.ajustar_demanda(-6, -1) != -6:
		errores.append("La demanda debe respetar su límite inferior.")
	if CommerceService.precio_base({"nombre": "Objeto"}, 17) != 17:
		errores.append("El precio base debe aceptar el fallback de catálogo.")
	var pan_catalogo := {"nombre": "Pan", "tipo": "recurso"}
	var pan_precio_tienda_normal := CommerceService.precio_base_catalogo(pan_catalogo, 10)
	var pan_precio_mercado_npc := CommerceService.precio_base_catalogo(pan_catalogo, 10)
	if pan_precio_tienda_normal != 4 or pan_precio_mercado_npc != 4:
		errores.append("Pan debe conservar el mismo precio base en tienda normal y mercado NPC.")
	var pan_precio_canonico := CommerceService.precio_base_catalogo({
		"nombre": "Pan",
		"tipo": "recurso",
		"propiedades_game": {"precio": 7}
	}, 10)
	if pan_precio_canonico != 7:
		errores.append("Un precio explícito del catálogo debe prevalecer sobre la tabla de compatibilidad.")
	var objeto_sin_precio := CommerceService.precio_base_catalogo({"nombre": "Objeto nuevo"}, 13)
	if objeto_sin_precio != 13:
		errores.append("Los objetos sin precio deben conservar el fallback seguro.")
	var stock_semilla := CommerceService.stock_inicial("pan", 3, 2, 5)
	if stock_semilla < 2 or stock_semilla > 5:
		errores.append("El stock inicial debe respetar los límites diarios.")
	if stock_semilla != CommerceService.stock_inicial("pan", 3, 2, 5):
		errores.append("El stock inicial debe ser determinista para comercio y día.")
	if CommerceService.stock_inicial("", 3, 2, 5) != 2:
		errores.append("Un producto sin ID debe recibir el mínimo seguro.")
	var fecha_a := CommerceService.clave_dia_mundo({"anio": 2, "estacion_id": "primavera", "dia": 12})
	var fecha_b := CommerceService.clave_dia_mundo({"anio": 2, "estacion_id": "primavera", "dia": 13})
	var fecha_anio_nuevo := CommerceService.clave_dia_mundo({"anio": 3, "estacion_id": "primavera", "dia": 12})
	if fecha_a == fecha_b or fecha_a == fecha_anio_nuevo:
		errores.append("Las existencias deben reiniciarse con la fecha completa del calendario.")
	if CommerceService.clave_economia("Torres") != "economia:torres":
		errores.append("Las tiendas de Torres deben compartir la misma demanda regional.")
	if CommerceService.clave_economia("torres") == CommerceService.clave_economia("froslia"):
		errores.append("La demanda comercial debe mantenerse separada entre reinos.")
	if CommerceService.clave_dia_mundo({}) != "sin_reloj":
		errores.append("Los reinos sin reloj deben usar una clave estable y segura.")
	for demanda in range(-6, 11):
		for stock in range(-10, 16):
			var compra_extrema := CommerceService.calcular_precio_compra(100, stock, 5, demanda)
			var venta_extrema := CommerceService.calcular_precio_venta(100, stock, 5, demanda)
			if compra_extrema != 100:
				errores.append("El precio publicado de compra debe ser estable ante stock y demanda no agregada.")
				break
			if venta_extrema != 50:
				errores.append("El precio publicado de venta debe mantener el margen fijo.")
				break
	if not errores.is_empty():
		for error in errores:
			push_error("CommerceService: FAIL: " + error)
		get_tree().quit(1)
		return
	print("CommerceService: PASS")
	get_tree().quit(0)
