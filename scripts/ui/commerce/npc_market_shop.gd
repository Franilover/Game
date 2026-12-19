extends PanelContainer
class_name NPCMarketShop

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")
const COMMERCE_ROW = preload("res://scripts/ui/commerce/commerce_row.gd")
const SHOP_LAYOUT = preload("res://scripts/ui/commerce/shop_layout.gd")
const NPC_SHOP_CATALOG = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const MAX_PRODUCTOS := 7
const STOCK_MINIMO := 2
const STOCK_MAXIMO := 5

signal solicitar_cierre

var _npc: Creature = null
var _inventario: InventoryController = null
var _world_items: GarliaWorldItems = null
var _game_state: Node = null
var _dia_clave := "1"
var _modo := "comprar"
var _tienda_config: Dictionary = {}
var _productos: Array[Dictionary] = []
var _stock: Dictionary = {}
var _titulo: Label
var _saldo: Label
var _estado: Label
var _lista: GridContainer
var _detalle: VBoxContainer
var _detalle_icono: TextureRect
var _detalle_nombre: Label
var _detalle_accion: Button
var _panel_modal: PanelContainer
var _producto_seleccionado: Dictionary = {}
var _indice_seleccionado := -1
var _precio_seleccionado := 1
var _stock_seleccionado := 0


func configurar(
	npc: Creature,
	inventario: InventoryController,
	world_items: GarliaWorldItems,
	tienda_config: Dictionary = {}
) -> void:
	_npc = npc
	_inventario = inventario
	_world_items = world_items
	_tienda_config = tienda_config.duplicate(true)
	_game_state = get_node_or_null("/root/GameState")
	_dia_clave = _obtener_dia_clave()
	_generar_catalogo_personal()
	_cargar_stock_persistente()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("ui_background_role", "transparent")
	_crear_interfaz()
	PIXEL_UI_THEME.apply(self, false)
	# configurar() se invoca antes de add_child(). En ese instante no existe
	# WorldAtmosphere accesible desde este nodo y _dia_clave queda provisional.
	# Al entrar al árbol debemos cambiar a la clave real antes de mostrar stock.
	var dia_mundo_actual := _obtener_dia_clave()
	if not dia_mundo_actual.is_empty() and dia_mundo_actual != _dia_clave:
		_dia_clave = dia_mundo_actual
	if not get_viewport().size_changed.is_connected(_ajustar_menu_al_viewport):
		get_viewport().size_changed.connect(_ajustar_menu_al_viewport)
	call_deferred("_ajustar_menu_al_viewport")
	if is_instance_valid(_game_state) and _game_state.has_signal("existencias_edificio_cambiadas"):
		var callback := Callable(self, "_al_cambiar_existencias_edificio")
		if not _game_state.is_connected("existencias_edificio_cambiadas", callback):
			_game_state.connect("existencias_edificio_cambiadas", callback)
	if is_instance_valid(_world_items):
		if not _world_items.catalogo_cargado.is_connected(_al_catalogo_cargado):
			_world_items.catalogo_cargado.connect(_al_catalogo_cargado)
		# configurar() puede ejecutarse antes de que WorldItems termine su carga.
		# Si el catálogo ya llegó, reconstruimos aquí; si llega después, la señal
		# hará la misma actualización sin obligar a cerrar y reabrir la tienda.
		if _world_items.catalogo_disponible:
			_regenerar_catalogo_personal()
		else:
			# No persistir ni presentar el stock provisional calculado antes de
			# que el catálogo y el reloj del mundo estén disponibles.
			_productos.clear()
			_stock.clear()
	_actualizar_lista()


func _exit_tree() -> void:
	if is_instance_valid(_game_state) and _game_state.has_signal("existencias_edificio_cambiadas"):
		var callback := Callable(self, "_al_cambiar_existencias_edificio")
		if _game_state.is_connected("existencias_edificio_cambiadas", callback):
			_game_state.disconnect("existencias_edificio_cambiadas", callback)
	if is_instance_valid(_world_items) and _world_items.catalogo_cargado.is_connected(_al_catalogo_cargado):
		_world_items.catalogo_cargado.disconnect(_al_catalogo_cargado)


func _al_catalogo_cargado(_items: Array) -> void:
	if not is_inside_tree():
		return
	_regenerar_catalogo_personal()
	_actualizar_lista()


func _regenerar_catalogo_personal() -> void:
	_generar_catalogo_personal()
	_cargar_stock_persistente()


func _al_cambiar_existencias_edificio(edificio_id: String) -> void:
	if edificio_id.strip_edges().to_lower() != "casa_comercio":
		return
	# La señal puede llegar en mitad de una compra/venta; reconstruir las filas
	# al terminar el callback evita destruir el botón que inició la operación.
	call_deferred("_refrescar_stock_casa_comercio")


func _refrescar_stock_casa_comercio() -> void:
	if not is_inside_tree():
		return
	_cargar_stock_persistente()
	_actualizar_lista()


func _crear_interfaz() -> void:
	var capa_contenido := Control.new()
	capa_contenido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(capa_contenido)

	var fondo := ColorRect.new()
	fondo.color = Color(0.025, 0.02, 0.015, 0.78)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	capa_contenido.add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	_panel_modal = PanelContainer.new()
	_panel_modal.custom_minimum_size = Vector2(MENU_LAYOUT.ANCHO_MODAL_TIENDA, MENU_LAYOUT.ALTO_MODAL_TIENDA)
	_panel_modal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_modal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	centro.add_child(_panel_modal)
	MENU_LAYOUT.aplicar_superficie(_panel_modal, "floating")

	var margen: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		_panel_modal,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"NPCMarketShopMargin"
	)
	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	margen.add_child(contenido)

	var nombre_tienda := str(_tienda_config.get("nombre", "Mercado")).strip_edges()
	var encabezado := SHOP_LAYOUT.crear_encabezado(
		contenido,
		nombre_tienda,
		"¤ %d" % _obtener_saldo(),
		Callable(self, "_cerrar_tienda")
	)
	_titulo = encabezado.get("title") as Label
	_saldo = encabezado.get("balance") as Label

	var selector := SHOP_LAYOUT.crear_cuerpo(contenido, "NPCShop")
	_lista = selector.get("list_content") as GridContainer
	_detalle = selector.get("detail_content") as VBoxContainer
	_crear_panel_detalle()

	_estado = MENU_LAYOUT.crear_mensaje_button(contenido, "NPCShopStatus", 10)


func _ajustar_menu_al_viewport() -> void:
	if not is_instance_valid(_panel_modal) or not _panel_modal.is_inside_tree():
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var compacto := viewport_size.x < 600.0
	_panel_modal.custom_minimum_size = Vector2(
		minf(MENU_LAYOUT.ANCHO_MODAL_TIENDA, maxf(MENU_LAYOUT.ANCHO_MODAL_TIENDA_MINIMO, viewport_size.x - 24.0)),
		minf(MENU_LAYOUT.ALTO_MODAL_TIENDA, maxf(MENU_LAYOUT.ALTO_MODAL_TIENDA_MINIMO, viewport_size.y - 24.0))
	)
	var margen := _panel_modal.get_child(0) as MarginContainer if _panel_modal.get_child_count() > 0 else null
	if is_instance_valid(margen):
		var espacio := MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO if compacto else MENU_LAYOUT.MARGEN_PANEL_INTERNO
		margen.add_theme_constant_override("margin_left", espacio)
		margen.add_theme_constant_override("margin_right", espacio)
		margen.add_theme_constant_override("margin_top", espacio)
		margen.add_theme_constant_override("margin_bottom", espacio)
	for boton_nombre in ["ShopTalkButton", "ShopCloseButton"]:
		var boton := _panel_modal.find_child(boton_nombre, true, false) as Button
		if is_instance_valid(boton):
			boton.custom_minimum_size = Vector2(36.0, 36.0)
	MENU_LAYOUT.vigilar_panel_centrado(_panel_modal, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)


func _cerrar_tienda() -> void:
	solicitar_cierre.emit()


func _crear_panel_detalle() -> void:
	if not is_instance_valid(_detalle):
		return
	_detalle_nombre = Label.new()
	_detalle_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detalle_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(_detalle_nombre)
	_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa(
		_detalle, Vector2(112.0, 112.0), "NPCShopItemPreviewSurface", "NPCShopItemPreview",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	_detalle_icono.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detalle_accion = Button.new()
	_detalle_accion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle_accion.custom_minimum_size.y = 38.0
	_detalle_accion.pressed.connect(_ejecutar_accion_detalle)
	_detalle.add_child(_detalle_accion)
	PIXEL_UI_THEME.apply(_detalle_accion, false)
	_limpiar_detalle()


func _limpiar_detalle() -> void:
	if not is_instance_valid(_detalle_nombre):
		return
	_producto_seleccionado.clear()
	_detalle_icono.texture = null
	_detalle_nombre.text = ""
	MENU_LAYOUT.configurar_boton_accion_precio(_detalle_accion, "—")
	_detalle_accion.disabled = true


func _seleccionar_producto(item: Dictionary, indice: int, precio: int, stock: int) -> void:
	_producto_seleccionado = item.duplicate(true)
	_indice_seleccionado = indice
	_precio_seleccionado = maxi(1, precio)
	_stock_seleccionado = stock
	_detalle_icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)
	_detalle_nombre.text = str(item.get("nombre", "Objeto"))
	var accion := "Comprar" if _modo == "comprar" else "Vender"
	MENU_LAYOUT.configurar_boton_accion_precio(_detalle_accion, accion, "¤ %d" % _precio_seleccionado)
	_detalle_accion.disabled = (
		_stock_seleccionado <= 0 or _obtener_saldo() < _precio_seleccionado
	) if _modo == "comprar" else _indice_seleccionado < 0


func _ejecutar_accion_detalle() -> void:
	if _producto_seleccionado.is_empty():
		return
	var item_id := str(_producto_seleccionado.get("item_id", _producto_seleccionado.get("id", "")))
	if _modo == "comprar":
		_comprar(item_id)
	else:
		_vender(_indice_seleccionado, item_id, _precio_seleccionado)


func _actualizar_lista(mensaje_estado: String = "") -> void:
	if not is_instance_valid(_lista):
		return
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	_producto_seleccionado.clear()
	_limpiar_detalle()
	_titulo.text = str(_tienda_config.get("nombre", "Mercado")).strip_edges()
	_saldo.text = "¤ %d" % _obtener_saldo()
	MENU_LAYOUT.actualizar_mensaje_button(_estado, "")
	var grupo := ButtonGroup.new()
	if _modo == "comprar":
		if _productos.is_empty():
			var catalogo_pendiente := is_instance_valid(_world_items) and not _world_items.catalogo_disponible
			MENU_LAYOUT.actualizar_mensaje_button(
				_estado,
				"Cargando productos…" if catalogo_pendiente else "No quedan productos"
			)
			return
		var disponibles := 0
		for producto in _productos:
			var item_id := str(producto.get("item_id", ""))
			var cantidad := int(_stock.get(item_id, 0))
			if cantidad > 0:
				disponibles += 1
			_crear_fila_producto(producto, cantidad, grupo)
		if disponibles == 0:
			MENU_LAYOUT.actualizar_mensaje_button(_estado, "No quedan productos")
	else:
		var objetos: Array[Dictionary] = _inventario.runtime.state.items.duplicate(true) if is_instance_valid(_inventario) else []
		var vendibles := 0
		for indice in range(objetos.size()):
			var objeto: Dictionary = objetos[indice]
			if objeto.is_empty() or not _es_comerciable(objeto):
				continue
			vendibles += 1
			_crear_fila_venta(objeto, indice, grupo)
		if vendibles == 0:
			MENU_LAYOUT.actualizar_mensaje_button(_estado, "No tienes objetos que este aldeano pueda comprar.")

	if not mensaje_estado.strip_edges().is_empty():
		MENU_LAYOUT.actualizar_mensaje_button(_estado, mensaje_estado)


func _crear_fila_producto(producto: Dictionary, stock: int, grupo: ButtonGroup) -> void:
	var item_id := str(producto.get("item_id", ""))
	var item_completo := _world_items.buscar_item_por_id(item_id) if is_instance_valid(_world_items) else producto.duplicate(true)
	if item_completo.is_empty():
		item_completo = producto.duplicate(true)
	var precio := _precio_producto(item_id)
	var boton := MENU_LAYOUT.crear_boton_catalogo(
		ITEM_ICON_RESOLVER.obtener_icono(item_completo),
		str(item_completo.get("nombre", "Objeto")),
		stock,
		false,
		grupo,
		MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
		false,
		false,
		"",
		Color("#BBA98A"),
		stock <= 0
	)
	boton.name = "ShopProductCard"
	boton.pressed.connect(_seleccionar_producto.bind(item_completo, -1, precio, stock))
	_lista.add_child(boton)
	if stock > 0 and _producto_seleccionado.is_empty():
		boton.button_pressed = true
		_seleccionar_producto(item_completo, -1, precio, stock)


func _crear_fila_venta(objeto: Dictionary, indice: int, grupo: ButtonGroup) -> void:
	var precio := COMMERCE_SERVICE.calcular_precio_venta(_precio_base(objeto))
	var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
	var boton := MENU_LAYOUT.crear_boton_catalogo(
		ITEM_ICON_RESOLVER.obtener_icono(objeto),
		str(objeto.get("nombre", "Objeto")),
		cantidad,
		false,
		grupo,
		MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
		false,
		false
	)
	boton.name = "ShopProductCard"
	boton.pressed.connect(_seleccionar_producto.bind(objeto, indice, precio, cantidad))
	_lista.add_child(boton)
	if _producto_seleccionado.is_empty():
		boton.button_pressed = true
		_seleccionar_producto(objeto, indice, precio, cantidad)


func _al_accion_fila(item: Dictionary, indice: int, precio: int, modo: String) -> void:
	if modo == "comprar":
		_comprar(str(item.get("item_id", item.get("id", ""))))
	else:
		_vender(indice, str(item.get("item_id", item.get("id", ""))), precio)

func _comprar(item_id: String) -> void:
	if item_id.is_empty() or not is_instance_valid(_inventario) or not is_instance_valid(_world_items) or not is_instance_valid(_game_state):
		return
	var cantidad_stock := int(_stock.get(item_id, 0))
	if cantidad_stock <= 0:
		_actualizar_lista("No quedan productos")
		return
	var producto := _world_items.buscar_item_por_id(item_id)
	if producto.is_empty():
		MENU_LAYOUT.actualizar_mensaje_button(_estado, "El catálogo ya no contiene ese objeto.")
		return
	var pan_de_saira := _es_pan(item_id) and str(_tienda_config.get("ubicacion", "")).strip_edges().to_lower() == "casa_comercio"
	var usa_stock_edificio := _usa_existencias_edificio()
	if usa_stock_edificio and not bool(_game_state.call("ajustar_existencias_edificio", "casa_comercio", item_id, -1)):
		_cargar_stock_persistente()
		_actualizar_lista("Ese producto ya no está disponible. Actualizando existencias.")
		return
	var precio := _precio_producto(item_id)
	var resultado: Dictionary = COMMERCE_SERVICE.ejecutar_compra(_inventario, _game_state, producto, precio)
	if not bool(resultado.get("ok", false)):
		if usa_stock_edificio:
			_game_state.call("ajustar_existencias_edificio", "casa_comercio", item_id, 1)
		var mensaje_error := _mostrar_error_transaccion(str(resultado.get("error", "")))
		_cargar_stock_persistente()
		_actualizar_lista(mensaje_error)
		return
	if usa_stock_edificio:
		_cargar_stock_persistente()
	else:
		_stock[item_id] = cantidad_stock - 1
	_registrar_ingreso_vendedor(precio)
	if pan_de_saira:
		_liquidar_proveedor_pan(precio)
	_guardar_stock_persistente()
	_actualizar_lista("Compraste %s." % str(producto.get("nombre", "el objeto")))


func _vender(indice: int, item_id: String, precio: int) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_game_state):
		return
	var usa_stock_edificio := _usa_existencias_edificio()
	if usa_stock_edificio and not bool(_game_state.call("ajustar_existencias_edificio", "casa_comercio", item_id, 1)):
		MENU_LAYOUT.actualizar_mensaje_button(_estado, "No se pudo añadir el producto a las existencias.")
		return
	var resultado: Dictionary = COMMERCE_SERVICE.ejecutar_venta(_inventario, _game_state, indice, item_id, precio)
	if not bool(resultado.get("ok", false)):
		if usa_stock_edificio:
			_game_state.call("ajustar_existencias_edificio", "casa_comercio", item_id, -1)
		var mensaje_error := _mostrar_error_transaccion(str(resultado.get("error", "")))
		_actualizar_lista(mensaje_error)
		return
	if usa_stock_edificio:
		var negocio := _clave_negocio_vendedor()
		var referencia_gasto := "compra_jugador:%s:%s:%s:%d" % [
			negocio, _id_comerciante(), _dia_clave, Time.get_ticks_usec()
		]
		var gasto: Dictionary = _game_state.call(
			"registrar_gasto_negocio", negocio, precio, _dia_clave, referencia_gasto
		) if _game_state.has_method("registrar_gasto_negocio") else {"ok": false, "error": "metodo_no_disponible"}
		if not bool(gasto.get("ok", false)):
			push_warning("NPCMarketShop: no se pudo contabilizar la compra de mercancía de %s: %s" % [negocio, str(gasto.get("error", "desconocido"))])
	if usa_stock_edificio:
		_cargar_stock_persistente()
	else:
		_stock[item_id] = mini(STOCK_MAXIMO * 2, int(_stock.get(item_id, 0)) + 1)
	_guardar_stock_persistente()
	_actualizar_lista("Vendiste %s." % str(resultado.get("item_id", "el objeto")))

## Saira liquida a Panadería el precio mayorista de cada pan vendido
## al jugador, igual que cuando lo compran los hogares.
func _liquidar_proveedor_pan(precio_minorista: int) -> void:
	if precio_minorista <= 0 or not is_instance_valid(_game_state):
		return
	if not _game_state.has_method("transferir_fondos_negocios"):
		return
	var importe := COMMERCE_SERVICE.calcular_precio_venta(precio_minorista)
	if importe <= 0:
		return
	var referencia := "saira:proveedor:pan:jugador:%s:%d" % [
		_dia_clave, Time.get_ticks_usec()
	]
	var pago: Dictionary = _game_state.call(
		"transferir_fondos_negocios", "saira", "panaderia", importe,
		_dia_clave, referencia
	)
	if not bool(pago.get("ok", false)):
		push_warning("NPCMarketShop: Saira no pudo liquidar el pan vendido al jugador: %s" % str(pago.get("error", "desconocido")))


func _buscar_ultimo_item(item_id: String) -> int:
	if not is_instance_valid(_inventario):
		return -1
	var objetos: Array[Dictionary] = _inventario.runtime.state.items.duplicate(true)
	for indice in range(objetos.size() - 1, -1, -1):
		var item := _inventario.obtener_item(indice)
		if str(item.get("item_id", item.get("id", ""))) == item_id:
			return indice
	return -1


func _generar_catalogo_personal() -> void:
	_productos.clear()
	if not is_instance_valid(_world_items):
		return
	# En un edificio de trabajo, el catálogo respeta el oficio del vendedor.
	# En el mercado comunitario se conserva la selección personal del NPC.
	var productos_tienda: Variant = _tienda_config.get("productos", [])
	if productos_tienda is Array and not (productos_tienda as Array).is_empty():
		var permitidos: Array[String] = []
		for nombre_variant in productos_tienda as Array:
			permitidos.append(str(nombre_variant).strip_edges().to_lower())
		for item in _world_items.obtener_catalogo():
			if item.is_empty() or not _es_comerciable(item):
				continue
			var nombre_item := str(item.get("nombre", "")).strip_edges().to_lower()
			if not permitidos.has(nombre_item):
				continue
			_productos.append({
				"item_id": str(item.get("item_id", "")),
				"nombre": str(item.get("nombre", "Objeto")),
				"precio": _precio_base(item)
			})
		_productos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("nombre", "")) < str(b.get("nombre", ""))
		)
		return
	var perfil := _perfil_comerciante()
	var candidatos: Array[Dictionary] = []
	for item in _world_items.obtener_catalogo():
		if item.is_empty() or not _es_comerciable(item):
			continue
		var id := str(item.get("item_id", "")).strip_edges()
		if id.is_empty():
			continue
		var texto := (str(item.get("nombre", "")) + " " + str(item.get("descripcion", "")) + " " + str(item.get("tipo", "")) + " " + str((item.get("tipo_objeto", {}) as Dictionary).get("categoria_canonica", ""))).to_lower()
		var puntuacion := 0
		for palabra in perfil:
			if texto.contains(palabra):
				puntuacion += 3
		if puntuacion > 0:
			candidatos.append({"item_id": id, "nombre": str(item.get("nombre", "Objeto")), "precio": _precio_base(item), "puntuacion": puntuacion})
	if candidatos.is_empty():
		var catalogo_fallback: Array[Dictionary] = []
		for item in _world_items.obtener_catalogo():
			if item.is_empty() or not _es_comerciable(item):
				continue
			catalogo_fallback.append({"item_id": str(item.get("item_id", "")), "nombre": str(item.get("nombre", "Objeto")), "precio": _precio_base(item), "puntuacion": 0})
		catalogo_fallback.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("item_id", "")) < str(b.get("item_id", ""))
		)
		# Si no hay etiquetas semánticas en el catálogo, cada vecino recibe
		# una selección distinta y estable, no una copia de la tienda ajena.
		var inicio := posmod(_id_comerciante().hash(), maxi(1, catalogo_fallback.size()))
		for offset in range(catalogo_fallback.size()):
			candidatos.append(catalogo_fallback[posmod(inicio + offset, catalogo_fallback.size())])
	candidatos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("puntuacion", 0)) == int(b.get("puntuacion", 0)):
			return str(a.get("item_id", "")) < str(b.get("item_id", ""))
		return int(a.get("puntuacion", 0)) > int(b.get("puntuacion", 0))
	)
	if candidatos.is_empty():
		return
	var inicio_catalogo := 0
	if int(candidatos[0].get("puntuacion", 0)) == 0:
		inicio_catalogo = posmod(_id_comerciante().hash(), candidatos.size())
	for offset in range(mini(MAX_PRODUCTOS, candidatos.size())):
		_productos.append(candidatos[posmod(inicio_catalogo + offset, candidatos.size())].duplicate(true))
	# El pan está garantizado en el catálogo minorista de Saira, aunque sus
	# etiquetas no lo coloquen entre los productos mejor puntuados.
	if str(_tienda_config.get("vendedor", "")).strip_edges().to_lower() == "saira":
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var pan_id := str(pan.get("item_id", "")).strip_edges()
		if not pan_id.is_empty():
			var incluido := false
			for producto in _productos:
				if str(producto.get("item_id", "")) == pan_id:
					incluido = true
					break
			if not incluido:
				_productos.push_front({
					"item_id": pan_id,
					"nombre": str(pan.get("nombre", "Pan")),
					"precio": _precio_base(pan)
				})
				if _productos.size() > MAX_PRODUCTOS:
					_productos.resize(MAX_PRODUCTOS)


func _perfil_comerciante() -> Array[String]:
	var nombre := str(_tienda_config.get("vendedor", _npc.get_nombre_visual() if is_instance_valid(_npc) else "")).to_lower()
	match nombre:
		"elian":
			return ["pan", "harina", "comida", "alimento", "fruta", "horneado"]
		"bruna":
			return ["herramienta", "metal", "mineral", "hierro", "madera", "forja"]
		"darven":
			return ["protección", "armadura", "curación", "salud", "comida", "antorcha"]
		"saira":
			return ["ropa", "comida", "material", "herramienta", "objeto"]
		"narel", "nima":
			return ["libro", "papel", "tinta", "cristal", "mineral", "investigación", "oris", "aoris", "carta", "espada", "armadura", "arco", "pluma"]
		"mara":
			return ["ropa", "comida", "herramienta", "material", "medicina"]
		"ivo":
			return ["comida", "juego", "libro", "música", "ropa"]
	return ["comida", "material", "herramienta"]


static func producto_comerciable(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var propiedades_variant: Variant = item.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	if not bool(propiedades.get("comerciable", true)) or bool(propiedades.get("objeto_de_mision", false)) or bool(propiedades.get("no_vendible", false)):
		return false
	return not str(item.get("item_id", item.get("id", ""))).strip_edges().is_empty()


func _es_comerciable(item: Dictionary) -> bool:
	# La presencia del sprite no determina si un objeto existe o puede venderse.
	# La tarjeta conserva el nombre y la acción aunque el recurso gráfico falte.
	return producto_comerciable(item)


func _precio_base(item: Dictionary) -> int:
	return COMMERCE_SERVICE.precio_base_catalogo(item, 10)


func _precio_producto(item_id: String) -> int:
	for producto in _productos:
		if str(producto.get("item_id", "")) == item_id:
			return COMMERCE_SERVICE.calcular_precio_compra(int(producto.get("precio", 1)))
	return 1


func _id_comerciante() -> String:
	if is_instance_valid(_npc):
		var id_personaje := _npc.get_personaje_game_id().strip_edges().to_lower()
		if not id_personaje.is_empty():
			return id_personaje
	var id_configurado := str(_tienda_config.get("vendedor_id", _tienda_config.get("vendedor", "aldeano"))).strip_edges().to_lower()
	return id_configurado if not id_configurado.is_empty() else "aldeano"


func _clave_tienda() -> String:
	return COMMERCE_SERVICE.clave_economia("torres")


func _mostrar_error_transaccion(error: String) -> String:
	match error:
		"fondos_insuficientes":
			return "No tienes suficientes monedas."
		"inventario_lleno":
			return "No tienes espacio en el inventario."
		"inventario_cambio":
			return "El inventario cambió. Inténtalo otra vez."
		"producto_invalido":
			return "El objeto ya no está disponible."
		"pago_rechazado":
			return "No se pudo completar la transacción."
		"retiro_rechazado":
			return "No se pudo retirar el objeto."
		_:
			return "No se pudo completar la transacción."

func _obtener_saldo() -> int:
	return int(_game_state.call("obtener_dinero")) if is_instance_valid(_game_state) else 0


## La recaudación de cada puesto pertenece a su dueño aunque Saira atienda.
## Se guarda en el estado local de la partida, separada del dinero del jugador.
func _registrar_ingreso_vendedor(cantidad: int) -> void:
	if cantidad <= 0:
		return
	var negocio := _clave_negocio_vendedor()
	if is_instance_valid(_game_state) and _game_state.has_method("registrar_ingreso_negocio"):
		var referencia := "venta_jugador:%s:%s:%d:%d" % [
			_id_comerciante(), _dia_clave, Time.get_ticks_msec(), cantidad
		]
		var ingreso: Dictionary = _game_state.call(
			"registrar_ingreso_negocio", negocio, cantidad, _dia_clave, referencia
		)
		if not bool(ingreso.get("ok", false)):
			push_warning("NPCMarketShop: no se pudo acreditar la venta a %s: %s" % [negocio, str(ingreso.get("error", "desconocido"))])
	var flags := _obtener_flags_partida()
	var ingresos_variant: Variant = flags.get("mercado_ingresos_vendedores", {})
	var ingresos: Dictionary = ingresos_variant.duplicate(true) if ingresos_variant is Dictionary else {}
	var id_vendedor := _id_comerciante()
	ingresos[id_vendedor] = int(ingresos.get(id_vendedor, 0)) + cantidad
	flags["mercado_ingresos_vendedores"] = ingresos


func _clave_negocio_vendedor() -> String:
	return NPC_SHOP_CATALOG.clave_negocio_para_ubicacion(
		str(_tienda_config.get("ubicacion", "")),
		_id_comerciante()
	)


func _obtener_ingresos_vendedor() -> int:
	var flags := _obtener_flags_partida()
	var ingresos_variant: Variant = flags.get("mercado_ingresos_vendedores", {})
	if not ingresos_variant is Dictionary:
		return 0
	return int((ingresos_variant as Dictionary).get(_id_comerciante(), 0))


func _obtener_dia_clave() -> String:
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


static func usa_existencias_edificio(ubicacion: String) -> bool:
	return ubicacion.strip_edges().to_lower() == "casa_comercio"


func _usa_existencias_edificio() -> bool:
	return usa_existencias_edificio(str(_tienda_config.get("ubicacion", "")))


static func clave_stock_diario(ubicacion: String, vendedor_id: String, dia_clave: String) -> String:
	var tipo_tienda := ubicacion.strip_edges().to_lower()
	var vendedor := vendedor_id.strip_edges().to_lower()
	var dia := dia_clave.strip_edges()
	# v2 descarta una vez las claves históricas creadas antes de que la tienda
	# pudiera leer el día del mundo; esas claves podían quedar agotadas a perpetuidad.
	return "tienda_v2:%s:%s:%s" % [tipo_tienda, vendedor, dia]


func _clave_stock() -> String:
	return clave_stock_diario(
		str(_tienda_config.get("ubicacion", "mercado")),
		_id_comerciante(),
		_dia_clave
	)


func _obtener_flags_partida() -> Dictionary:
	if not is_instance_valid(_game_state):
		return {}
	var estado_variant: Variant = _game_state.get("world_state")
	if not estado_variant is Object:
		return {}
	var flags_variant: Variant = (estado_variant as Object).get("flags")
	return flags_variant as Dictionary if flags_variant is Dictionary else {}


func _cargar_stock_persistente() -> void:
	if not is_instance_valid(_game_state):
		return
	if _usa_existencias_edificio():
		var existencias: Dictionary = _game_state.call("obtener_existencias_edificio", "casa_comercio")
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
	_stock = stock_variant.duplicate(true) if stock_variant is Dictionary else {}
	var dia_semilla := absi(_dia_clave.hash())
	var cambio_stock := false
	for producto in _productos:
		var item_id := str(producto.get("item_id", "")).strip_edges()
		if item_id.is_empty():
			continue
		if _es_pan(item_id) and str(_tienda_config.get("ubicacion", "")).strip_edges().to_lower() == "casa_comercio":
			var existencias: Dictionary = _game_state.call("obtener_existencias_edificio", "casa_comercio")
			_stock[item_id] = maxi(0, int(existencias.get(item_id, 0)))
			continue
		if _stock.has(item_id):
			continue
		_stock[item_id] = COMMERCE_SERVICE.stock_inicial(item_id, dia_semilla, STOCK_MINIMO, STOCK_MAXIMO)
		cambio_stock = true
	if cambio_stock or _stock.is_empty():
		_guardar_stock_persistente()


func _guardar_stock_persistente() -> void:
	if not is_instance_valid(_game_state) or _usa_existencias_edificio():
		return
	var flags := _obtener_flags_partida()
	var todos_variant: Variant = flags.get("mercado_stock", {})
	var todos: Dictionary = todos_variant.duplicate(true) if todos_variant is Dictionary else {}
	var stock_guardable := _stock.duplicate(true)
	var pan := _world_items.buscar_item_por_nombre("Pan") if is_instance_valid(_world_items) else {}
	var pan_id := str(pan.get("item_id", "")).strip_edges()
	if str(_tienda_config.get("ubicacion", "")).strip_edges().to_lower() == "casa_comercio" and not pan_id.is_empty():
		stock_guardable.erase(pan_id)
	todos[_clave_stock()] = stock_guardable
	flags["mercado_stock"] = todos
	if _game_state.has_signal("mercado_stock_cambiado"):
		_game_state.emit_signal("mercado_stock_cambiado")
	_game_state.call_deferred("_ejecutar_guardado_rapido")


func _es_pan(item_id: String) -> bool:
	if not is_instance_valid(_world_items):
		return false
	var pan := _world_items.buscar_item_por_nombre("Pan")
	return not str(pan.get("item_id", "")).is_empty() and str(pan.get("item_id", "")) == item_id
