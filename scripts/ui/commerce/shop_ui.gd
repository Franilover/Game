extends CanvasLayer
class_name GarliaShopUI

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")
const SHOP_LAYOUT = preload("res://scripts/ui/commerce/shop_layout.gd")
const NPC_SHOP_CATALOG = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const STOCK_MINIMO := 2
const STOCK_MAXIMO := 5

var _vendedor: Node = null
var _inventario: InventoryController = null
var _world_items: GarliaWorldItems = null
var _tienda: Dictionary = {}
var _productos: Array[Dictionary] = []
var _stock: Dictionary = {}
var _panel: PanelContainer
var _lista: GridContainer
var _detalle: VBoxContainer
var _detalle_icono: TextureRect
var _detalle_nombre: Label
var _detalle_accion: Button
var _producto_seleccionado: Dictionary = {}
var _indice_venta_seleccionado := -1
var _balance: Label
var _estado: Label
var _modo := "comprar"
var _dia_clave := "1"
var _jugador: Node = null


static func tienda_para_npc(npc: Node) -> Dictionary:
	return NPC_SHOP_CATALOG.tienda_para_npc(npc)


static func clave_negocio_para_ubicacion(ubicacion: String) -> String:
	return NPC_SHOP_CATALOG.clave_negocio_para_ubicacion(ubicacion)


func configurar(vendedor: Node, inventario: InventoryController, world_items: GarliaWorldItems, jugador: Node) -> void:
	_vendedor = vendedor
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	_tienda = NPC_SHOP_CATALOG.tienda_para_npc(vendedor)
	_dia_clave = _obtener_dia_clave()

func configurar_vista_admin(ubicacion: String, inventario: InventoryController, world_items: GarliaWorldItems, jugador: Node) -> void:
	_vendedor = null
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	var clave := ubicacion.strip_edges().to_lower()
	var definicion: Variant = NPC_SHOP_CATALOG.TIENDAS.get(clave, {})
	_tienda = definicion.duplicate(true) if definicion is Dictionary else {}
	if _tienda.is_empty():
		push_warning("GarliaShopUI: no existe una tienda registrada para '%s'." % clave)
		return
	_tienda["ubicacion"] = clave
	_dia_clave = _obtener_dia_clave()


func _ready() -> void:
	# La configuración Admin puede ocurrir antes de add_child(); recalcular
	# el día cuando la tienda ya pertenece al árbol.
	_dia_clave = _obtener_dia_clave()
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")
	_construir_interfaz()
	if not get_viewport().size_changed.is_connected(_ajustar_menu_al_viewport):
		get_viewport().size_changed.connect(_ajustar_menu_al_viewport)
	call_deferred("_ajustar_menu_al_viewport")
	if is_instance_valid(_world_items) and not _world_items.catalogo_cargado.is_connected(_al_catalogo_cargado):
		_world_items.catalogo_cargado.connect(_al_catalogo_cargado)
	if not GameState.dinero_cambiado.is_connected(_al_cambiar_dinero):
		GameState.dinero_cambiado.connect(_al_cambiar_dinero)
	if _usa_existencias_edificio() and not GameState.existencias_edificio_cambiadas.is_connected(_al_existencias_edificio_cambiadas):
		GameState.existencias_edificio_cambiadas.connect(_al_existencias_edificio_cambiadas)
	call_deferred("_actualizar_catalogo")


func _ajustar_menu_al_viewport() -> void:
	if not is_instance_valid(_panel) or not _panel.is_inside_tree():
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var compacto := viewport_size.x < 600.0
	_panel.custom_minimum_size = Vector2(
		minf(MENU_LAYOUT.ANCHO_MODAL_TIENDA, maxf(MENU_LAYOUT.ANCHO_MODAL_TIENDA_MINIMO, viewport_size.x - 24.0)),
		minf(MENU_LAYOUT.ALTO_MODAL_TIENDA, maxf(MENU_LAYOUT.ALTO_MODAL_TIENDA_MINIMO, viewport_size.y - 24.0))
	)
	var margen := _panel.get_child(0) as MarginContainer if _panel.get_child_count() > 0 else null
	if is_instance_valid(margen):
		var horizontal := MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO if compacto else MENU_LAYOUT.MARGEN_PANEL_INTERNO
		var vertical := MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO if compacto else MENU_LAYOUT.MARGEN_PANEL_INTERNO
		margen.add_theme_constant_override("margin_left", horizontal)
		margen.add_theme_constant_override("margin_right", horizontal)
		margen.add_theme_constant_override("margin_top", vertical)
		margen.add_theme_constant_override("margin_bottom", vertical)
	for boton_nombre in ["ShopTalkButton", "ShopCloseButton"]:
		var boton := _panel.find_child(boton_nombre, true, false) as Button
		if not is_instance_valid(boton):
			continue
		if boton_nombre == "ShopCloseButton":
			boton.custom_minimum_size = Vector2(36.0, 36.0)
		else:
			boton.custom_minimum_size = Vector2(36.0, 36.0)
	MENU_LAYOUT.vigilar_panel_centrado(_panel, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)


func _construir_interfaz() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.025, 0.02, 0.015, 0.78)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(MENU_LAYOUT.ANCHO_MODAL_TIENDA, MENU_LAYOUT.ALTO_MODAL_TIENDA)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	centro.add_child(_panel)
	MENU_LAYOUT.aplicar_superficie(_panel, "floating")

	var margen: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		_panel,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"ShopContentMargin"
	)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	margen.add_child(columna)

	var encabezado := SHOP_LAYOUT.crear_encabezado(
		columna,
		str(_tienda.get("nombre", "Tienda")),
		"¤ %d" % GameState.obtener_dinero(),
		Callable(self, "cerrar_tienda"),
		Callable(self, "_hablar_con_vendedor") if is_instance_valid(_vendedor) else Callable()
	)
	_balance = encabezado.get("balance") as Label

	# La tienda ofrece compras; las ventas se gestionarán desde otra interfaz.


	var selector := SHOP_LAYOUT.crear_cuerpo(
		columna,
		"Shop",
		MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
		MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
		MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO,
		MENU_LAYOUT.ANCHO_DETALLE_SERVICIO
	)
	_lista = selector.get("list_content") as GridContainer
	_detalle = selector.get("detail_content") as VBoxContainer
	if is_instance_valid(_detalle):
		_crear_panel_detalle_tienda()

	_estado = MENU_LAYOUT.crear_mensaje_button(columna, "ShopStatus", 11)

	_actualizar_balance()


func _al_catalogo_cargado(_items: Array) -> void:
	_actualizar_catalogo()


func _actualizar_catalogo() -> void:
	if not is_instance_valid(_lista):
		return
	for hijo in _lista.get_children():
		hijo.queue_free()
	_producto_seleccionado.clear()
	_indice_venta_seleccionado = -1
	_limpiar_detalle_tienda()
	_productos.clear()

	if not is_instance_valid(_world_items):
		_mostrar_estado("No se pudo cargar el catálogo de la tienda.")
		return
	if _world_items.obtener_catalogo().is_empty():
		_mostrar_estado("Cargando productos…")
		return

	var palabras: Array = _tienda.get("productos", [])
	for item_variant in _world_items.obtener_catalogo():
		if not item_variant is Dictionary:
			continue
		var item := (item_variant as Dictionary).duplicate(true)
		var nombre := str(item.get("nombre", "")).strip_edges()
		var nombre_busqueda := nombre.to_lower()
		var coincide := nombre_busqueda in palabras
		if not coincide:
			continue
		# No ocultar un producto canónico sólo porque todavía no tenga sprite.
		item["precio_tienda"] = _obtener_precio(item)
		_productos.append(item)

	_productos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")) < str(b.get("nombre", ""))
	)
	_cargar_stock_persistente()

	MENU_LAYOUT.actualizar_mensaje_button(_estado, "")
	if _modo == "comprar":
		if _productos.is_empty():
			if str(_tienda.get("ubicacion", "")) == "panaderia":
				_mostrar_estado("Todavía no hay pan registrado en el catálogo del juego.")
			else:
				_mostrar_estado("Esta tienda todavía no tiene productos disponibles.")
			return
		for producto in _productos:
			producto["precio_tienda"] = _precio_dinamico(producto)
			_crear_boton_producto(producto)
		var producto_inicial: Dictionary = {}
		for producto in _productos:
			var item_id := str(producto.get("item_id", producto.get("id", "")))
			if int(_stock.get(item_id, 0)) > 0:
				producto_inicial = producto
				break
		if producto_inicial.is_empty() and not _productos.is_empty():
			producto_inicial = _productos[0]
		if not producto_inicial.is_empty():
			_seleccionar_producto(producto_inicial, -1, -1)
		if _todos_productos_agotados():
			_mostrar_estado("No quedan productos")
	else:
		_crear_lista_venta()
	_actualizar_balance()


func _todos_productos_agotados() -> bool:
	if _productos.is_empty():
		return false
	for producto in _productos:
		if int(_stock.get(str(producto.get("item_id", "")), 0)) > 0:
			return false
	return true


func _crear_panel_detalle_tienda() -> void:
	if not is_instance_valid(_detalle):
		return
	_detalle_nombre = Label.new()
	_detalle_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detalle_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(_detalle_nombre)
	_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa(
		_detalle,
		Vector2(112.0, 112.0),
		"ShopItemPreviewSurface",
		"ShopItemPreview",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	_detalle_icono.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detalle_accion = Button.new()
	_detalle_accion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle_accion.custom_minimum_size.y = 38.0
	_detalle_accion.pressed.connect(_ejecutar_accion_detalle)
	_detalle.add_child(_detalle_accion)
	PIXEL_UI_THEME.apply(_detalle_accion, false)
	_limpiar_detalle_tienda()


func _limpiar_detalle_tienda() -> void:
	if not is_instance_valid(_detalle_nombre):
		return
	_detalle_icono.texture = null
	_detalle_nombre.text = ""
	MENU_LAYOUT.configurar_boton_accion_precio(_detalle_accion, "—")
	_detalle_accion.disabled = true


func _crear_boton_producto(producto: Dictionary, indice: int = -1, precio_venta: int = -1) -> void:
	var boton: Button = MENU_LAYOUT.crear_boton_catalogo(
		ITEM_ICON_RESOLVER.obtener_icono(producto),
		str(producto.get("nombre", "Objeto")),
		int(producto.get("cantidad", 1)) if _modo == "vender" else int(_stock.get(str(producto.get("item_id", "")), 0)),
		false,
		null,
		MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
		false,
		false,
		"",
		Color("#BBA98A"),
		_modo == "comprar" and int(_stock.get(str(producto.get("item_id", "")), 0)) <= 0
	)
	boton.pressed.connect(_seleccionar_producto.bind(producto.duplicate(true), indice, precio_venta))
	_lista.add_child(boton)


func _seleccionar_producto(producto: Dictionary, indice: int, precio_venta: int) -> void:
	_producto_seleccionado = producto.duplicate(true)
	_indice_venta_seleccionado = indice
	if not is_instance_valid(_detalle_nombre):
		return
	_detalle_icono.texture = ITEM_ICON_RESOLVER.obtener_icono(producto)
	_detalle_nombre.text = str(producto.get("nombre", "Objeto"))
	var item_id := str(producto.get("item_id", producto.get("id", "")))
	var precio := precio_venta if _modo == "vender" else maxi(1, int(producto.get("precio_tienda", 1)))
	if _modo == "comprar":
		var stock_actual := int(_stock.get(item_id, 0))
		MENU_LAYOUT.configurar_boton_accion_precio(_detalle_accion, "Comprar", "¤ %d" % precio)
		_detalle_accion.disabled = stock_actual <= 0 or GameState.obtener_dinero() < precio
	else:
		MENU_LAYOUT.configurar_boton_accion_precio(_detalle_accion, "Vender", "¤ %d" % precio)
		_detalle_accion.disabled = indice < 0


func _ejecutar_accion_detalle() -> void:
	if _producto_seleccionado.is_empty():
		return
	if _modo == "comprar":
		_comprar_producto(_producto_seleccionado)
	else:
		_vender_producto(_indice_venta_seleccionado, str(_producto_seleccionado.get("item_id", _producto_seleccionado.get("id", ""))), maxi(1, int(_precio_venta(_producto_seleccionado))))



func _obtener_precio(item: Dictionary) -> int:
	return COMMERCE_SERVICE.precio_base_catalogo(item, 10)


func _comprar_producto(producto: Dictionary) -> void:
	if not is_instance_valid(_inventario):
		_mostrar_estado("No se encontró tu inventario.")
		return
	var precio := maxi(1, int(producto.get("precio_tienda", 1)))
	var item_id := str(producto.get("item_id", producto.get("id", ""))).strip_edges()
	if int(_stock.get(item_id, 0)) <= 0:
		_mostrar_estado("Ese producto ya no está disponible.")
		_actualizar_catalogo()
		return
	var existencias_reservadas := false
	if _usa_existencias_edificio():
		if not GameState.ajustar_existencias_edificio(str(_tienda.get("ubicacion", "")), item_id, -1):
			_mostrar_estado("Las existencias cambiaron. Actualizando la tienda.")
			_actualizar_catalogo()
			return
		existencias_reservadas = true
	var resultado: Dictionary = COMMERCE_SERVICE.ejecutar_compra(_inventario, GameState, producto, precio)
	if not bool(resultado.get("ok", false)):
		if existencias_reservadas:
			GameState.ajustar_existencias_edificio(str(_tienda.get("ubicacion", "")), item_id, 1)
		_mostrar_error_comercio(str(resultado.get("error", "")))
		_actualizar_catalogo()
		return
	item_id = str(resultado.get("item_id", item_id))
	if _usa_existencias_edificio():
		var negocio_id := clave_negocio_para_ubicacion(str(_tienda.get("ubicacion", "")))
		var referencia_ingreso := "venta_jugador_tienda:%s:%s:%d" % [
			negocio_id, _dia_clave, Time.get_ticks_usec()
		]
		var ingreso: Dictionary = GameState.registrar_ingreso_negocio(
			negocio_id, precio, _dia_clave, referencia_ingreso
		)
		if not bool(ingreso.get("ok", false)):
			push_warning("GarliaShopUI: no se pudo acreditar la venta a %s: %s" % [
				negocio_id, str(ingreso.get("error", "desconocido"))
			])
	if _usa_existencias_edificio():
		_cargar_stock_persistente()
	else:
		_stock[item_id] = maxi(0, int(_stock.get(item_id, 0)) - 1)
		_guardar_stock_persistente()
	_actualizar_catalogo()
	_actualizar_balance()
	_mostrar_estado("Compraste %s." % str(producto.get("nombre", "el objeto")))
	Events.notification_pushed.emit("Compraste " + str(producto.get("nombre", "un objeto")))


func _crear_lista_venta() -> void:
	if not is_instance_valid(_inventario):
		_mostrar_estado("No se encontró tu inventario.")
		return
	var objetos: Array[Dictionary] = _inventario.obtener_objetos()
	var cantidad_vendible := 0
	var primer_objeto: Dictionary = {}
	var primer_indice := -1
	var primer_precio := 1
	for indice in range(objetos.size()):
		var objeto: Dictionary = objetos[indice]
		if objeto.is_empty() or not _es_comerciable(objeto) or not _producto_aceptado_por_tienda(objeto):
			continue
		cantidad_vendible += 1
		var precio := _precio_venta(objeto)
		if primer_objeto.is_empty():
			primer_objeto = objeto.duplicate(true)
			primer_indice = indice
			primer_precio = precio
		_crear_boton_producto(objeto, indice, precio)
	if cantidad_vendible == 0:
		_mostrar_estado("No tienes objetos que esta tienda pueda comprar.")
	else:
		_seleccionar_producto(primer_objeto, primer_indice, primer_precio)

func _vender_producto(indice: int, item_id: String, precio: int) -> void:
	var existencias_reservadas := false
	if _usa_existencias_edificio():
		if not GameState.ajustar_existencias_edificio(str(_tienda.get("ubicacion", "")), item_id, 1):
			_mostrar_estado("No se pudieron actualizar las existencias de la tienda.")
			return
		existencias_reservadas = true
	var resultado: Dictionary = COMMERCE_SERVICE.ejecutar_venta(_inventario, GameState, indice, item_id, precio)
	if not bool(resultado.get("ok", false)):
		if existencias_reservadas:
			GameState.ajustar_existencias_edificio(str(_tienda.get("ubicacion", "")), item_id, -1)
		_mostrar_error_comercio(str(resultado.get("error", "")))
		_actualizar_catalogo()
		return
	if _usa_existencias_edificio():
		var negocio_id := clave_negocio_para_ubicacion(str(_tienda.get("ubicacion", "")))
		var referencia_gasto := "compra_jugador_tienda:%s:%s:%d" % [
			negocio_id, _dia_clave, Time.get_ticks_usec()
		]
		var gasto: Dictionary = GameState.registrar_gasto_negocio(
			negocio_id, precio, _dia_clave, referencia_gasto
		)
		if not bool(gasto.get("ok", false)):
			push_warning("GarliaShopUI: no se pudo contabilizar la compra de mercancía de %s: %s" % [
				negocio_id, str(gasto.get("error", "desconocido"))
			])
	if _usa_existencias_edificio():
		_cargar_stock_persistente()
	else:
		_stock[item_id] = mini(STOCK_MAXIMO * 2, int(_stock.get(item_id, 0)) + 1)
		_guardar_stock_persistente()
	_actualizar_catalogo()
	_actualizar_balance()
	_mostrar_estado("Venta realizada: %d monedas." % precio)


func _producto_aceptado_por_tienda(item: Dictionary) -> bool:
	if not _usa_existencias_edificio():
		return true
	var nombre := str(item.get("nombre", "")).strip_edges().to_lower()
	var productos: Array = _tienda.get("productos", [])
	if nombre in productos:
		return true
	if not is_instance_valid(_world_items):
		return false
	var item_id := str(item.get("item_id", item.get("id", ""))).strip_edges()
	if item_id.is_empty():
		return false
	var ingredientes_aceptados := _world_items.obtener_ingredientes_aceptados_para_edificio(
		str(_tienda.get("ubicacion", ""))
	)
	return ingredientes_aceptados.has(item_id)


func _es_comerciable(item: Dictionary) -> bool:
	if not ItemIconResolver.tiene_icono(item):
		return false
	var propiedades_variant: Variant = item.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	return bool(propiedades.get("comerciable", true)) and not bool(propiedades.get("objeto_de_mision", false)) and not bool(propiedades.get("no_vendible", false)) and not str(item.get("item_id", item.get("id", ""))).strip_edges().is_empty()


func _precio_venta(item: Dictionary) -> int:
	var item_id := str(item.get("item_id", item.get("id", "")))
	var stock := int(_stock.get(item_id, 0))
	return COMMERCE_SERVICE.calcular_precio_venta(_precio_base(item))


func _precio_dinamico(item: Dictionary) -> int:
	var item_id := str(item.get("item_id", item.get("id", "")))
	return COMMERCE_SERVICE.calcular_precio_compra(_precio_base(item))


func _precio_base(item: Dictionary) -> int:
	return COMMERCE_SERVICE.precio_base_catalogo(item, 10)


func _obtener_dia_clave() -> String:
	# configurar_vista_admin() se invoca antes de agregar esta capa al árbol.
	# En ese momento get_tree() es null; usamos una clave provisional y _ready()
	# la reemplaza por la fecha real al entrar en el árbol.
	if not is_inside_tree():
		return COMMERCE_SERVICE.clave_dia_mundo({})
	var arbol := get_tree()
	if arbol == null or arbol.root == null:
		return COMMERCE_SERVICE.clave_dia_mundo({})
	var atmosfera := arbol.root.find_child("WorldAtmosphere", true, false)
	if not is_instance_valid(atmosfera) or not atmosfera.has_method("obtener_tiempo"):
		return COMMERCE_SERVICE.clave_dia_mundo({})
	var tiempo: Dictionary = atmosfera.call("obtener_tiempo")
	return COMMERCE_SERVICE.clave_dia_mundo(tiempo)


static func ubicacion_usa_existencias_edificio(ubicacion: String) -> bool:
	return ubicacion.strip_edges().to_lower() in ["panaderia", "forja", "casa_comercio"]


static func clave_stock_diario(ubicacion: String, dia_clave: String) -> String:
	return "tienda_normal_v2:%s:%s" % [ubicacion.strip_edges().to_lower(), dia_clave.strip_edges()]


func _clave_stock() -> String:
	return clave_stock_diario(str(_tienda.get("ubicacion", "comercio")), _dia_clave)


func _obtener_flags_partida() -> Dictionary:
	var estado_variant: Variant = GameState.get("world_state")
	if not estado_variant is Object:
		return {}
	var flags_variant: Variant = (estado_variant as Object).get("flags")
	return flags_variant as Dictionary if flags_variant is Dictionary else {}


func _usa_existencias_edificio() -> bool:
	return ubicacion_usa_existencias_edificio(str(_tienda.get("ubicacion", "")))


func _cargar_stock_persistente() -> void:
	if _usa_existencias_edificio():
		var existencias: Dictionary = GameState.obtener_existencias_edificio(str(_tienda.get("ubicacion", "")))
		_stock.clear()
		for producto in _productos:
			var item_id := str(producto.get("item_id", "")).strip_edges()
			if not item_id.is_empty():
				_stock[item_id] = maxi(0, int(existencias.get(item_id, 0)))
		return
	var flags := _obtener_flags_partida()
	var todos_variant: Variant = flags.get("mercado_stock", {})
	var todos: Dictionary = todos_variant as Dictionary if todos_variant is Dictionary else {}
	var stock_variant: Variant = todos.get(_clave_stock(), {})
	var stock_guardado: Dictionary = stock_variant as Dictionary if stock_variant is Dictionary else {}
	_stock.clear()
	var cambio := false
	for producto in _productos:
		var item_id := str(producto.get("item_id", "")).strip_edges()
		if item_id.is_empty():
			continue
		if stock_guardado.has(item_id):
			_stock[item_id] = maxi(0, int(stock_guardado.get(item_id, 0)))
			continue
		_stock[item_id] = COMMERCE_SERVICE.stock_inicial(item_id, absi(_dia_clave.hash()), STOCK_MINIMO, STOCK_MAXIMO)
		cambio = true
	# Si el catálogo cambió, descarta del guardado IDs de los productos retirados.
	if stock_guardado.size() != _stock.size():
		cambio = true
	if cambio:
		_guardar_stock_persistente()


func _guardar_stock_persistente() -> void:
	if _usa_existencias_edificio():
		return
	var flags := _obtener_flags_partida()
	var todos_variant: Variant = flags.get("mercado_stock", {})
	var todos: Dictionary = todos_variant.duplicate(true) if todos_variant is Dictionary else {}
	todos[_clave_stock()] = _stock.duplicate(true)
	flags["mercado_stock"] = todos
	if GameState.has_signal("mercado_stock_cambiado"):
		GameState.emit_signal("mercado_stock_cambiado")
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _mostrar_error_comercio(error: String) -> void:
	match error:
		"fondos_insuficientes":
			_mostrar_estado("No tienes suficientes monedas.")
		"inventario_lleno":
			_mostrar_estado("No tienes espacio en el inventario.")
		"inventario_cambio":
			_mostrar_estado("El inventario cambió. Selecciona el objeto otra vez.")
		"pago_rechazado":
			_mostrar_estado("No se pudo completar la transacción.")
		_:
			_mostrar_estado("No se pudo completar la transacción.")


func _al_cambiar_dinero(_cantidad: int) -> void:
	_actualizar_balance()


func _al_existencias_edificio_cambiadas(edificio_id: String) -> void:
	if edificio_id != str(_tienda.get("ubicacion", "")).strip_edges().to_lower():
		return
	# La notificación puede llegar durante la reserva transaccional de una
	# compra/venta. Diferir la reconstrucción evita leer el stock a medio cambio.
	call_deferred("_actualizar_catalogo")


func _actualizar_balance() -> void:
	if is_instance_valid(_balance):
		_balance.text = "¤ %d" % GameState.obtener_dinero()


func _mostrar_estado(mensaje: String) -> void:
	if is_instance_valid(_estado):
		MENU_LAYOUT.actualizar_mensaje_button(_estado, mensaje)


func _hablar_con_vendedor() -> void:
	var npc := _vendedor
	cerrar_tienda()
	if is_instance_valid(npc) and npc.has_method("abrir_dialogo"):
		npc.call("abrir_dialogo")


func cerrar_tienda() -> void:
	if is_instance_valid(_world_items) and _world_items.catalogo_cargado.is_connected(_al_catalogo_cargado):
		_world_items.catalogo_cargado.disconnect(_al_catalogo_cargado)
	if GameState.dinero_cambiado.is_connected(_al_cambiar_dinero):
		GameState.dinero_cambiado.disconnect(_al_cambiar_dinero)
	if GameState.existencias_edificio_cambiadas.is_connected(_al_existencias_edificio_cambiadas):
		GameState.existencias_edificio_cambiadas.disconnect(_al_existencias_edificio_cambiadas)
	if is_in_group("modal_ui"):
		remove_from_group("modal_ui")
	get_viewport().gui_release_focus()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cerrar_tienda()
			get_viewport().set_input_as_handled()
