extends Node

const CommerceService = preload("res://scripts/ui/commerce/commerce_service.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var precio_base := CommerceService.calcular_precio_compra(100, 5, 5, 0)
	var precio_escaso := CommerceService.calcular_precio_compra(100, 1, 5, 0)
	var precio_demandado := CommerceService.calcular_precio_compra(100, 5, 5, 5)
	var precio_saturado := CommerceService.calcular_precio_venta(100, 10, 5, 0)
	var precio_venta_normal := CommerceService.calcular_precio_venta(100, 2, 5, 0)
	if precio_base != 100:
		errores.append("El precio base no debe cambiar con stock objetivo y demanda neutros.")
	if precio_escaso <= precio_base:
		errores.append("La escasez debe elevar el precio de compra.")
	if precio_demandado <= precio_base:
		errores.append("La demanda positiva debe elevar el precio de compra.")
	if precio_saturado >= precio_venta_normal:
		errores.append("El exceso de existencias debe reducir el precio de venta.")
	# Escasez gradual en bienes baratos: cada unidad que falta debe notarse.
	var pan_normal := CommerceService.calcular_precio_compra(4, 3, 3, 0)
	var pan_stock_bajo := CommerceService.calcular_precio_compra(4, 2, 3, 0)
	var pan_stock_critico := CommerceService.calcular_precio_compra(4, 1, 3, 0)
	var pan_agotado := CommerceService.calcular_precio_compra(4, 0, 3, 0)
	if [pan_normal, pan_stock_bajo, pan_stock_critico, pan_agotado] != [4, 5, 6, 7]:
		errores.append("El pan debe reflejar cada nivel de escasez: 4, 5, 6 y 7 monedas.")
	var pan_demanda_alta := CommerceService.calcular_precio_compra(4, 3, 3, 5)
	if pan_demanda_alta <= pan_normal:
		errores.append("La demanda positiva debe afectar también a productos de bajo precio.")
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
			if compra_extrema < 65 or compra_extrema > 180:
				errores.append("El precio de compra salió del rango incluso con valores extremos.")
				break
			if venta_extrema < 25 or venta_extrema > 75:
				errores.append("El precio de venta salió del rango incluso con valores extremos.")
				break
			if venta_extrema >= compra_extrema:
				errores.append("El diferencial comercial debe impedir arbitraje inmediato.")
				break
	if not errores.is_empty():
		for error in errores:
			push_error("CommerceService: FAIL: " + error)
		get_tree().quit(1)
		return
	print("CommerceService: PASS")
	get_tree().quit(0)
