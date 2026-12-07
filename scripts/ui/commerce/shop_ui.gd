extends CanvasLayer
class_name GarliaShopUI

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")

const TIENDAS: Dictionary = {
	"panaderia": {
		"nombre": "Panadería",
		"productos": ["pan"],
		"actividades": ["atender"]
	},
	"forja": {
		"nombre": "Forja",
		"productos": ["espada de madera", "espada de piedra"],
		"actividades": ["forjar", "revisar_herramientas"]
	},
	"casa_comercio": {
		"nombre": "Casa de comercio",
		"productos": ["carta aoris", "pluma aoris", "arco aoris", "espada aoris", "casco aoris", "pechera aoris"],
		"actividades": ["comerciar"]
	}
}

const PRECIOS_BASE: Dictionary = {
	"pan": 4,
	"manzana": 3,
	"espada de madera": 20,
	"espada de piedra": 35,
	"flecha de madera": 2,
	"escudo": 28,
	"botas de hierro": 45,
	"pala de madera": 12,
	"pico de madera": 14,
	"pala de piedra": 20,
	"pico de piedra": 24,
	"pluma aoris": 4,
	"carta aoris": 18,
	"arco aoris": 30,
	"espada aoris": 90,
	"casco aoris": 80,
	"pechera aoris": 100,
	"botas aoris": 60,
	"sombrero aoris": 70
}

var _vendedor: Node = null
var _inventario: GarliaInventory = null
var _world_items: GarliaWorldItems = null
var _tienda: Dictionary = {}
var _productos: Array[Dictionary] = []
var _panel: PanelContainer
var _lista: VBoxContainer
var _balance: Label
var _estado: Label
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


func configurar(vendedor: Node, inventario: GarliaInventory, world_items: GarliaWorldItems, jugador: Node) -> void:
	_vendedor = vendedor
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	_tienda = tienda_para_npc(vendedor)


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

	if _productos.is_empty():
		if str(_tienda.get("ubicacion", "")) == "panaderia":
			_mostrar_estado("Todavía no hay pan registrado en el catálogo del juego.")
		else:
			_mostrar_estado("Esta tienda todavía no tiene productos con imagen disponibles en el catálogo.")
		return

	_estado.text = ""
	for producto in _productos:
		_crear_fila_producto(producto)
	_actualizar_balance()


func _crear_fila_producto(producto: Dictionary) -> void:
	var compacto := get_viewport().get_visible_rect().size.x < 600.0
	var fila: Control = VBoxContainer.new() if compacto else HBoxContainer.new()
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_theme_constant_override("separation", 5 if compacto else 10)
	_lista.add_child(fila)

	# En móvil el producto ocupa una fila completa y las acciones quedan debajo,
	# evitando comprimir nombre, precio y compra en tres columnas estrechas.
	var producto_boton := Button.new()
	producto_boton.name = "ShopProductButton"
	producto_boton.toggle_mode = true
	producto_boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	producto_boton.custom_minimum_size = Vector2(0.0, 64.0 if compacto else 72.0)
	producto_boton.text = str(producto.get("nombre", "Objeto"))
	producto_boton.icon = ITEM_ICON_RESOLVER.obtener_icono(producto)
	producto_boton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	producto_boton.expand_icon = true
	producto_boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	producto_boton.add_theme_font_size_override("font_size", 12)
	producto_boton.tooltip_text = ""
	producto_boton.pressed.connect(func() -> void:
		for otro in _lista.find_children("ShopProductButton", "Button", true, false):
			if otro != producto_boton:
				(otro as Button).button_pressed = false
		producto_boton.button_pressed = true
		var descripcion_texto := str(producto.get("descripcion", "")).strip_edges()
		_mostrar_estado(descripcion_texto)
	)
	fila.add_child(producto_boton)
	PIXEL_UI_THEME.apply(producto_boton, false)

	var acciones: Control = HBoxContainer.new() if compacto else fila
	if compacto:
		acciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acciones.add_theme_constant_override("separation", 8)
		fila.add_child(acciones)
	var precio := Label.new()
	precio.text = "¤ %d" % int(producto.get("precio_tienda", 1))
	precio.custom_minimum_size = Vector2(84.0 if not compacto else 0.0, 42.0)
	precio.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compacto else Control.SIZE_SHRINK_CENTER
	precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	precio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	acciones.add_child(precio)

	var comprar := Button.new()
	comprar.name = "ShopBuyButton"
	comprar.text = "Comprar"
	comprar.custom_minimum_size = Vector2(104.0 if not compacto else 116.0, 44.0)
	comprar.pressed.connect(func() -> void:
		_comprar_producto(producto)
	)
	acciones.add_child(comprar)
	PIXEL_UI_THEME.apply(comprar, false)


func _obtener_precio(item: Dictionary) -> int:
	var propiedades_variant: Variant = item.get("propiedades_game", {})
	if propiedades_variant is Dictionary:
		var propiedades := propiedades_variant as Dictionary
		for clave in ["precio", "precio_compra", "valor_compra"]:
			if propiedades.has(clave):
				return maxi(1, int(propiedades.get(clave, 1)))
	var nombre := str(item.get("nombre", "")).strip_edges().to_lower()
	if PRECIOS_BASE.has(nombre):
		return int(PRECIOS_BASE[nombre])
	return 10


func _comprar_producto(producto: Dictionary) -> void:
	if not is_instance_valid(_inventario):
		_mostrar_estado("No se encontró tu inventario.")
		return
	var precio := maxi(1, int(producto.get("precio_tienda", 1)))
	if GameState.obtener_dinero() < precio:
		_mostrar_estado("No tienes suficientes monedas.")
		return
	if not GameState.modificar_dinero(-precio):
		_mostrar_estado("No se pudo completar el pago.")
		return

	var objeto := producto.duplicate(true)
	objeto["cantidad"] = 1
	objeto["max_stack"] = maxi(1, int(objeto.get("max_stack", 1)))
	if not _inventario.agregar_objeto_desde_ui(objeto):
		GameState.modificar_dinero(precio)
		_mostrar_estado("No tienes espacio en el inventario.")
		return

	_actualizar_balance()
	_mostrar_estado("Compraste %s." % str(producto.get("nombre", "el objeto")))
	Events.notification_pushed.emit("Compraste " + str(producto.get("nombre", "un objeto")))


func _al_cambiar_dinero(_cantidad: int) -> void:
	_actualizar_balance()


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
