extends CanvasLayer
class_name GarliaShopUI

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")
const COMMERCE_ROW = preload("res://scripts/ui/commerce/commerce_row.gd")
const POSADA_FURNITURE_CATALOG = preload("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
const MUEBLE_COCINA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Cocina.png")
const STOCK_MINIMO := 2
const STOCK_MAXIMO := 5

const TIENDAS: Dictionary = {
	"panaderia": {
		"nombre": "Panadería",
		"productos": ["pan"],
		"actividades": ["atender"]
	},
	"forja": {
		"nombre": "Forja",
		"productos": ["espada de madera", "espada de piedra", "hacha de hierro", "azada de hierro", "pala de hierro", "pico de hierro"],
		"actividades": ["forjar", "revisar_herramientas"]
	},
	"casa_comercio": {
		"nombre": "Casa de comercio",
		"productos": ["carta aoris", "pluma aoris", "arco aoris", "espada aoris", "casco aoris", "pechera aoris"],
		"actividades": ["comerciar"]
	}
}


var _vendedor: Node = null
var _inventario: InventoryController = null
var _world_items: GarliaWorldItems = null
var _tienda: Dictionary = {}
var _productos: Array[Dictionary] = []
var _stock: Dictionary = {}
var _panel: PanelContainer
var _lista: VBoxContainer
var _balance: Label
var _estado: Label
var _boton_comprar: Button
var _boton_vender: Button
var _modo := "comprar"
var _dia_clave := "1"
var _jugador: Node = null
var _jugador_fisica_previa := true
var _jugador_input_previo := true
var _jugador_unhandled_previo := true


static func tienda_para_npc(npc: Node) -> Dictionary:
	if not is_instance_valid(npc):
		return {}
	# Estas metadata no existen en todos los estados del NPC. Comprobarlas
	# explícitamente evita errores de Object.get_meta() en personajes sin rutina.
	if not npc.has_meta("rutina_en_edificio") or not bool(npc.get_meta("rutina_en_edificio")):
		return {}
	if not npc.has_meta("rutina_ubicacion"):
		return {}
	var ubicacion := str(npc.get_meta("rutina_ubicacion")).strip_edges().to_lower()
	var tienda_variant: Variant = TIENDAS.get(ubicacion, {})
	if not tienda_variant is Dictionary:
		return {}
	var resultado := (tienda_variant as Dictionary).duplicate(true)
	var datos_variant: Variant = npc.get("datos")
	var actividad := str((datos_variant as Dictionary).get("actividad_actual", "")) if datos_variant is Dictionary else ""
	var actividades: Array = resultado.get("actividades", [])
	if not actividades.has(actividad):
		return {}
	resultado["ubicacion"] = ubicacion
	resultado["vendedor"] = str(npc.call("get_nombre_visual")) if npc.has_method("get_nombre_visual") else "Comerciante"
	return resultado


func configurar(vendedor: Node, inventario: InventoryController, world_items: GarliaWorldItems, jugador: Node) -> void:
	_vendedor = vendedor
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	_tienda = tienda_para_npc(vendedor)
	_dia_clave = _obtener_dia_clave()

func configurar_vista_admin(ubicacion: String, inventario: InventoryController, world_items: GarliaWorldItems, jugador: Node) -> void:
	_vendedor = null
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	var clave := ubicacion.strip_edges().to_lower()
	var definicion: Variant = TIENDAS.get(clave, {})
	_tienda = definicion.duplicate(true) if definicion is Dictionary else {}
	if _tienda.is_empty():
		push_warning("GarliaShopUI: no existe una tienda registrada para '%s'." % clave)
		return
	_tienda["ubicacion"] = clave
	_tienda["vendedor"] = "Elian" if clave == "panaderia" else "Bruna"
	_dia_clave = _obtener_dia_clave()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")
	_bloquear_jugador()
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
		minf(620.0, maxf(280.0, viewport_size.x - 24.0)),
		minf(420.0, maxf(260.0, viewport_size.y - 24.0))
	)
	var margen := _panel.get_child(0) as MarginContainer if _panel.get_child_count() > 0 else null
	if is_instance_valid(margen):
		var horizontal := 8 if compacto else 16
		margen.add_theme_constant_override("margin_left", horizontal)
		margen.add_theme_constant_override("margin_right", horizontal)
		margen.add_theme_constant_override("margin_top", 8 if compacto else 12)
		margen.add_theme_constant_override("margin_bottom", 8 if compacto else 12)
	for boton_nombre in ["ShopTalkButton", "ShopCloseButton"]:
		var boton := _panel.find_child(boton_nombre, true, false) as Button
		if is_instance_valid(boton):
			boton.custom_minimum_size = Vector2(76.0 if compacto else (104.0 if boton_nombre == "ShopTalkButton" else 92.0), 42.0 if compacto else 36.0)
	MENU_LAYOUT.vigilar_panel_centrado(_panel, 12.0)


func _bloquear_jugador() -> void:
	if not is_instance_valid(_jugador):
		return
	_jugador_fisica_previa = _jugador.is_physics_processing()
	_jugador_input_previo = _jugador.is_processing_input()
	_jugador_unhandled_previo = _jugador.is_processing_unhandled_input()
	_jugador.set_physics_process(false)
	_jugador.set_process_input(false)
	_jugador.set_process_unhandled_input(false)
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO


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
	_panel.custom_minimum_size = Vector2(620.0, 420.0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.set_meta("ui_background_role", "floating")
	centro.add_child(_panel)
	PIXEL_UI_THEME.apply(_panel, false)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 16)
	margen.add_theme_constant_override("margin_top", 12)
	margen.add_theme_constant_override("margin_right", 16)
	margen.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)

	var encabezado := HBoxContainer.new()
	columna.add_child(encabezado)

	var titulo := Label.new()
	titulo.text = "%s · %s" % [str(_tienda.get("nombre", "Tienda")), str(_tienda.get("vendedor", "Comerciante"))]
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.add_theme_font_size_override("font_size", 18)
	encabezado.add_child(titulo)

	var hablar := Button.new()
	hablar.name = "ShopTalkButton"
	hablar.visible = is_instance_valid(_vendedor)
	hablar.text = "Hablar"
	hablar.custom_minimum_size = Vector2(104.0, 36.0)
	hablar.pressed.connect(_hablar_con_vendedor)
	encabezado.add_child(hablar)
	PIXEL_UI_THEME.apply(hablar, false)

	var cerrar := Button.new()
	cerrar.name = "ShopCloseButton"
	cerrar.text = "Cerrar"
	cerrar.custom_minimum_size = Vector2(92.0, 36.0)
	cerrar.pressed.connect(cerrar_tienda)
	encabezado.add_child(cerrar)
	PIXEL_UI_THEME.apply(cerrar, false)

	var balance_panel := PanelContainer.new()
	balance_panel.set_meta("ui_background_role", "button")
	balance_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var fondo_balance := PIXEL_UI_THEME.button_surface_style()
	if fondo_balance != null:
		balance_panel.add_theme_stylebox_override("panel", fondo_balance)
	var balance_margen := MarginContainer.new()
	balance_margen.add_theme_constant_override("margin_left", 8)
	balance_margen.add_theme_constant_override("margin_top", 4)
	balance_margen.add_theme_constant_override("margin_right", 8)
	balance_margen.add_theme_constant_override("margin_bottom", 4)
	balance_panel.add_child(balance_margen)
	_balance = Label.new()
	_balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balance_margen.add_child(_balance)
	columna.add_child(balance_panel)
	PIXEL_UI_THEME.apply(balance_panel, false)

	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override("separation", 6)
	columna.add_child(pestanas)
	_boton_comprar = Button.new()
	_boton_comprar.text = "Comprar"
	_boton_comprar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_comprar.pressed.connect(func() -> void:
		_modo = "comprar"
		_actualizar_catalogo()
	)
	pestanas.add_child(_boton_comprar)
	PIXEL_UI_THEME.apply(_boton_comprar, false)
	_boton_vender = Button.new()
	_boton_vender.text = "Vender"
	_boton_vender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_vender.pressed.connect(func() -> void:
		_modo = "vender"
		_actualizar_catalogo()
	)
	pestanas.add_child(_boton_vender)
	PIXEL_UI_THEME.apply(_boton_vender, false)

	var separador := HSeparator.new()
	columna.add_child(separador)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_child(scroll)

	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 7)
	scroll.add_child(_lista)

	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_estado)

	_actualizar_balance()


func _al_catalogo_cargado(_items: Array) -> void:
	_actualizar_catalogo()


func _actualizar_catalogo() -> void:
	if not is_instance_valid(_lista):
		return
	for hijo in _lista.get_children():
		hijo.queue_free()
	_productos.clear()

	# La cocina es mobiliario de la habitación, no un item de items_game.
	# Se ofrece como producto propio de la Forja y se guarda en el stock de la Posada.
	if _modo == "comprar" and str(_tienda.get("ubicacion", "")).to_lower() == "forja":
		_crear_fila_mueble_cocina()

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
		var textura := ITEM_ICON_RESOLVER.obtener_icono(item)
		if textura == null:
			continue
		item["precio_tienda"] = _obtener_precio(item)
		_productos.append(item)

	_productos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")) < str(b.get("nombre", ""))
	)
	_cargar_stock_persistente()

	_estado.text = ""
	_boton_comprar.disabled = _modo == "comprar"
	_boton_vender.disabled = _modo == "vender"
	if _modo == "comprar":
		if _productos.is_empty():
			if str(_tienda.get("ubicacion", "")) == "panaderia":
				_mostrar_estado("Todavía no hay pan registrado en el catálogo del juego.")
			else:
				_mostrar_estado("Esta tienda todavía no tiene productos disponibles.")
			return
		for producto in _productos:
			producto["precio_tienda"] = _precio_dinamico(producto)
			_crear_fila_producto(producto)
		if _todos_productos_agotados():
			_mostrar_estado("La tienda agotó sus existencias de hoy.")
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


func _crear_fila_mueble_cocina() -> void:
	var fila := PanelContainer.new()
	fila.name = "ShopKitchenFurnitureCard"
	fila.custom_minimum_size = Vector2(0.0, 86.0)
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(fila, false)
	_lista.add_child(fila)

	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 6)
	fila.add_child(margen)

	var contenido := HBoxContainer.new()
	contenido.add_theme_constant_override("separation", 10)
	margen.add_child(contenido)

	var imagen := TextureRect.new()
	imagen.texture = MUEBLE_COCINA_TEXTURE
	imagen.custom_minimum_size = Vector2(66.0, 66.0)
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	contenido.add_child(imagen)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	textos.add_theme_constant_override("separation", 3)
	contenido.add_child(textos)

	var nombre := Label.new()
	nombre.text = POSADA_FURNITURE_CATALOG.COCINA_NOMBRE
	nombre.add_theme_font_size_override("font_size", 14)
	textos.add_child(nombre)

	var descripcion := Label.new()
	descripcion.text = "Mueble para tu habitación. Permite preparar recetas cuando lo coloques."
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	descripcion.add_theme_font_size_override("font_size", 10)
	textos.add_child(descripcion)

	var comprar := Button.new()
	comprar.text = "Comprar · %d ¤" % POSADA_FURNITURE_CATALOG.COCINA_PRECIO
	comprar.custom_minimum_size = Vector2(142.0, 42.0)
	comprar.disabled = GameState.obtener_dinero() < POSADA_FURNITURE_CATALOG.COCINA_PRECIO
	comprar.pressed.connect(_comprar_mueble_cocina)
	PIXEL_UI_THEME.apply(comprar, false)
	contenido.add_child(comprar)


func _comprar_mueble_cocina() -> void:
	if _modo != "comprar" or str(_tienda.get("ubicacion", "")).strip_edges().to_lower() != "forja":
		return
	var precio := POSADA_FURNITURE_CATALOG.COCINA_PRECIO
	if not GameState.modificar_dinero(-precio):
		_mostrar_estado("No tienes suficientes monedas.")
		return

	var flags: Dictionary = GameState.world_state.flags
	var estado_variant: Variant = flags.get(POSADA_FURNITURE_CATALOG.POSADA_ESTADO_FLAG, {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var muebles_variant: Variant = estado.get("muebles_disponibles", {})
	var muebles: Dictionary = muebles_variant.duplicate(true) if muebles_variant is Dictionary else {}
	var id := POSADA_FURNITURE_CATALOG.COCINA_ID
	muebles[id] = maxi(0, int(muebles.get(id, 0))) + 1
	estado["muebles_disponibles"] = muebles
	flags[POSADA_FURNITURE_CATALOG.POSADA_ESTADO_FLAG] = estado
	GameState.world_state.flags = flags
	GameState.call_deferred("_ejecutar_guardado_rapido")

	_actualizar_catalogo()
	_mostrar_estado("Compraste la cocina. Entra a Editar habitación para colocarla.")
	Events.notification_pushed.emit("Compraste la cocina para tu habitación.")


func _crear_fila_producto(producto: Dictionary) -> void:
	var precio := maxi(1, int(producto.get("precio_tienda", 1)))
	var fila = COMMERCE_ROW.new()
	fila.name = "ShopProductCard"
	var stock_actual := int(_stock.get(str(producto.get("item_id", "")), 0))
	fila.configurar(producto, "comprar", precio, stock_actual, -1, stock_actual > 0 and GameState.obtener_dinero() >= precio)
	fila.accion_solicitada.connect(_al_accion_fila.bind("comprar"))
	_lista.add_child(fila)


func _al_accion_fila(item: Dictionary, indice: int, precio: int, modo: String) -> void:
	if modo == "comprar":
		_comprar_producto(item)
	else:
		_vender_producto(indice, str(item.get("item_id", item.get("id", ""))), precio)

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
	for indice in range(objetos.size()):
		var objeto: Dictionary = objetos[indice]
		if objeto.is_empty() or not _es_comerciable(objeto) or not _producto_aceptado_por_tienda(objeto):
			continue
		cantidad_vendible += 1
		var item_id := str(objeto.get("item_id", objeto.get("id", "")))
		var precio := _precio_venta(objeto)
		var fila = COMMERCE_ROW.new()
		fila.name = "ShopProductCard"
		fila.configurar(objeto, "vender", precio, int(objeto.get("cantidad", 1)), indice)
		fila.accion_solicitada.connect(_al_accion_fila.bind("vender"))
		_lista.add_child(fila)
	if cantidad_vendible == 0:
		_mostrar_estado("No tienes objetos que esta tienda pueda comprar.")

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
	var atmosfera := get_tree().root.find_child("WorldAtmosphere", true, false)
	if not is_instance_valid(atmosfera) or not atmosfera.has_method("obtener_tiempo"):
		return COMMERCE_SERVICE.clave_dia_mundo({})
	var tiempo: Dictionary = atmosfera.call("obtener_tiempo")
	return COMMERCE_SERVICE.clave_dia_mundo(tiempo)


func _clave_stock() -> String:
	return "tienda_normal:%s:%s" % [str(_tienda.get("ubicacion", "comercio")).strip_edges().to_lower(), _dia_clave]


func _obtener_flags_partida() -> Dictionary:
	var estado_variant: Variant = GameState.get("world_state")
	if not estado_variant is Object:
		return {}
	var flags_variant: Variant = (estado_variant as Object).get("flags")
	return flags_variant as Dictionary if flags_variant is Dictionary else {}


func _usa_existencias_edificio() -> bool:
	var ubicacion := str(_tienda.get("ubicacion", "")).strip_edges().to_lower()
	return ubicacion == "panaderia" or ubicacion == "forja"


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
	_stock = stock_variant.duplicate(true) if stock_variant is Dictionary else {}
	var cambio := false
	for producto in _productos:
		var item_id := str(producto.get("item_id", "")).strip_edges()
		if item_id.is_empty() or _stock.has(item_id):
			continue
		_stock[item_id] = COMMERCE_SERVICE.stock_inicial(item_id, absi(_dia_clave.hash()), STOCK_MINIMO, STOCK_MAXIMO)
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
		_estado.text = mensaje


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
	if is_instance_valid(_jugador):
		_jugador.set_physics_process(_jugador_fisica_previa)
		_jugador.set_process_input(_jugador_input_previo)
		_jugador.set_process_unhandled_input(_jugador_unhandled_previo)
	if is_in_group("modal_ui"):
		remove_from_group("modal_ui")
	get_viewport().gui_release_focus()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cerrar_tienda()
			get_viewport().set_input_as_handled()
