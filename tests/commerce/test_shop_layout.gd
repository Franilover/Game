extends Node

const SHOP_LAYOUT = preload("res://scripts/ui/commerce/shop_layout.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


func _ready() -> void:
	var errores: Array[String] = []
	# Admin configura la tienda antes de add_child(); no debe consultar get_tree().root.
	var tienda_admin_sin_arbol := GarliaShopUI.new()
	tienda_admin_sin_arbol.configurar_vista_admin("panaderia", null, null, null)
	_comprobar(
		str(tienda_admin_sin_arbol.get("_dia_clave")) == "sin_reloj",
		"La configuración Admin fuera del árbol debe usar una clave provisional segura.",
		errores
	)
	tienda_admin_sin_arbol.free()
	var raiz := VBoxContainer.new()
	add_child(raiz)
	var encabezado := SHOP_LAYOUT.crear_encabezado(
		raiz, "Panadería", "¤ 120", Callable(self, "queue_free")
	)
	var barra := raiz.get_child(0) as HBoxContainer
	var izquierda := barra.get_node_or_null("ShopHeaderLeft") as HBoxContainer
	var derecha := barra.get_node_or_null("ShopHeaderRight") as HBoxContainer
	_comprobar(is_instance_valid(izquierda) and is_instance_valid(derecha), "La barra debe separar el nombre a la izquierda y dinero/cierre a la derecha.", errores)
	if is_instance_valid(izquierda) and is_instance_valid(derecha):
		_comprobar(izquierda.get_child_count() == 2 and izquierda.get_child(0) is Label and izquierda.get_child(1).name == "ShopTalkButton", "El título debe quedar sin fondo y el botón de diálogo conservarse en el grupo izquierdo.", errores)
		_comprobar(derecha.get_child_count() == 2, "El grupo derecho debe contener saldo y X.", errores)
		if derecha.get_child_count() == 2:
			_comprobar(derecha.get_child(0).name == "ShopBalancePanel", "El dinero debe aparecer antes del botón X.", errores)
			_comprobar(derecha.get_child(1).name == "ShopCloseButton", "La X debe ser el último control de la barra.", errores)
	_comprobar((encabezado.get("balance") as Label).text == "¤ 120", "El saldo debe quedar expuesto para actualización en tiempo real.", errores)

	var selector := SHOP_LAYOUT.crear_cuerpo(raiz, "ShopTemplate")
	var rejilla := selector.get("list_content") as GridContainer
	var detalle := selector.get("detail_content") as VBoxContainer
	_comprobar(is_instance_valid(rejilla) and rejilla.columns == MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO, "Todas las tiendas deben compartir la cuadrícula y sus columnas.", errores)
	_comprobar(is_instance_valid(detalle), "Todas las tiendas deben tener el panel de información a la derecha.", errores)
	_comprobar(is_instance_valid(selector.get("list_panel")) and is_instance_valid(selector.get("detail_panel")), "La cuadrícula y el detalle deben usar paneles separados.", errores)
	_comprobar((selector.get("list_panel") as Control).size_flags_horizontal == Control.SIZE_EXPAND_FILL and (selector.get("detail_panel") as Control).size_flags_horizontal == Control.SIZE_EXPAND_FILL, "La lista y el detalle deben repartirse el espacio en dos mitades equivalentes.", errores)
	_comprobar(is_equal_approx((selector.get("list_panel") as Control).custom_minimum_size.x, (selector.get("detail_panel") as Control).custom_minimum_size.x), "Ambas mitades deben compartir el mismo ancho mínimo.", errores)

	if not errores.is_empty():
		for error in errores:
			push_error("ShopLayout: FAIL: " + error)
		get_tree().quit(1)
		return
	print("ShopLayout: PASS")
	get_tree().quit(0)


func _comprobar(condicion: bool, mensaje: String, errores: Array[String]) -> void:
	if not condicion:
		errores.append(mensaje)
