extends RefCounted
class_name CarpentryServicePanel

## Catálogo y contratación de muebles para la Posada. Mantiene la migración
## del inventario heredado y el almacén de habitación en un único componente.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")

const CATALOGO_CARPINTERIA: Array[Dictionary] = [
	{"id":"silla", "nombre":"Silla", "madera":2, "precio":8},
	{"id":"mesa", "nombre":"Mesa", "madera":3, "precio":12},
	{"id":"cofre", "nombre":"Cofre", "madera":4, "precio":18},
	{"id":"armario", "nombre":"Armario", "madera":6, "precio":25}
]

var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _contenido: VBoxContainer
var _mueble_seleccionado := "silla"
var _agregar_texto: Callable
var _obtener_item_id_catalogo: Callable
var _contar_item: Callable
var _consumir_item_total: Callable
var _mostrar_estado: Callable
var _actualizar: Callable


func configurar(
	inventario: InventoryController,
	world_items: GarliaWorldItems,
	contenido: VBoxContainer,
	agregar_texto: Callable,
	obtener_item_id_catalogo: Callable,
	contar_item: Callable,
	consumir_item_total: Callable,
	mostrar_estado: Callable,
	actualizar: Callable
) -> void:
	_inventario = inventario
	_world_items = world_items
	_contenido = contenido
	_agregar_texto = agregar_texto
	_obtener_item_id_catalogo = obtener_item_id_catalogo
	_contar_item = contar_item
	_consumir_item_total = consumir_item_total
	_mostrar_estado = mostrar_estado
	_actualizar = actualizar


func _migrar_muebles_antiguos_a_posada() -> void:
	if not is_instance_valid(_inventario):
		return
	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	var cambio := false
	for indice in range(_inventario.runtime.state.items.size() - 1, -1, -1):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var item_id := str(objeto.get("item_id", objeto.get("id", "")))
		if not item_id.begins_with("carpinteria_mueble_"):
			continue
		var mueble_id := item_id.trim_prefix("carpinteria_mueble_")
		var reconocido := false
		for definicion in CATALOGO_CARPINTERIA:
			if str(definicion.get("id", "")) == mueble_id:
				reconocido = true
				break
		if not reconocido:
			continue
		var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
		disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + cantidad
		_inventario.quitar_cantidad_desde_ui(indice, cantidad)
		cambio = true
	if cambio:
		estado["muebles_disponibles"] = disponibles
		GameState.world_state.flags["posada_estado"] = estado
		GameState.call_deferred("_ejecutar_guardado_rapido")


func construir() -> void:
	_migrar_muebles_antiguos_a_posada()
	if not is_instance_valid(_inventario):
		_agregar_texto.call("No se pudo acceder al inventario.")
		return

	# Distribución compartida con Crafteo nuevo: catálogo a la izquierda
	# y detalle fijo a la derecha, sin desplazar las columnas al seleccionar.
	var contenido := HBoxContainer.new()
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 8)
	_contenido.add_child(contenido)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	contenido.add_child(scroll)

	var rejilla := GridContainer.new()
	rejilla.name = "CarpentryFurnitureGrid"
	rejilla.columns = 3
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 6)
	rejilla.add_theme_constant_override("v_separation", 6)
	scroll.add_child(rejilla)

	var detalle_panel := PanelContainer.new()
	detalle_panel.custom_minimum_size = Vector2(210, 0)
	detalle_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detalle_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(detalle_panel)
	detalle_panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 6)
	margen.add_theme_constant_override("margin_top", 6)
	margen.add_theme_constant_override("margin_right", 6)
	margen.add_theme_constant_override("margin_bottom", 6)
	detalle_panel.add_child(margen)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	margen.add_child(columna)

	var visuales := HBoxContainer.new()
	visuales.alignment = BoxContainer.ALIGNMENT_CENTER
	visuales.add_theme_constant_override("separation", 5)
	columna.add_child(visuales)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(76, 76)
	salida.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	salida.text = ""
	salida.disabled = true
	visuales.add_child(salida)
	PIXEL_UI_THEME.apply(salida, false)
	var icono_salida := TextureRect.new()
	icono_salida.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono_salida.offset_left = 6
	icono_salida.offset_top = 6
	icono_salida.offset_right = -6
	icono_salida.offset_bottom = -6
	icono_salida.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_salida.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_salida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_salida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	salida.add_child(icono_salida)

	var materiales := GridContainer.new()
	materiales.columns = 2
	materiales.add_theme_constant_override("h_separation", 4)
	materiales.add_theme_constant_override("v_separation", 4)
	visuales.add_child(materiales)

	var nombre := Label.new()
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.add_theme_font_size_override("font_size", 13)
	columna.add_child(nombre)
	var precio := Label.new()
	precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(precio)
	var inventario := Label.new()
	inventario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(inventario)
	var encargar := Button.new()
	encargar.text = "Encargar"
	encargar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_child(encargar)
	PIXEL_UI_THEME.apply(encargar, false)

	var grupo := ButtonGroup.new()
	var botones: Dictionary = {}
	for mueble in CATALOGO_CARPINTERIA:
		var id := str(mueble.get("id", ""))
		var seleccionado := id == _mueble_seleccionado
		var tarjeta := Button.new()
		tarjeta.custom_minimum_size = Vector2(64, 64)
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tarjeta.toggle_mode = true
		tarjeta.button_group = grupo
		tarjeta.button_pressed = seleccionado
		tarjeta.text = ""
		tarjeta.tooltip_text = str(mueble.get("nombre", "Mueble"))
		var icono := TextureRect.new()
		icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icono.offset_left = 6
		icono.offset_top = 6
		icono.offset_right = -6
		icono.offset_bottom = -6
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icono.texture = ITEM_ICON_RESOLVER.obtener_icono({"nombre": str(mueble.get("nombre", ""))})
		tarjeta.add_child(icono)
		tarjeta.pressed.connect(_mostrar_detalle_mueble.bind(mueble, icono_salida, nombre, precio, inventario, materiales, encargar))
		rejilla.add_child(tarjeta)
		PIXEL_UI_THEME.apply(tarjeta, false)
		botones[id] = tarjeta

	if not CATALOGO_CARPINTERIA.is_empty():
		var definicion_inicial: Dictionary = {}
		for mueble in CATALOGO_CARPINTERIA:
			if str(mueble.get("id", "")) == _mueble_seleccionado:
				definicion_inicial = mueble
				break
		if definicion_inicial.is_empty():
			definicion_inicial = CATALOGO_CARPINTERIA[0]
			_mueble_seleccionado = str(definicion_inicial.get("id", "silla"))
		if botones.has(_mueble_seleccionado):
			(botones[_mueble_seleccionado] as Button).button_pressed = true
		_mostrar_detalle_mueble(definicion_inicial, icono_salida, nombre, precio, inventario, materiales, encargar)


func _mostrar_detalle_mueble(
	definicion: Dictionary,
	icono_salida: TextureRect,
	nombre: Label,
	precio: Label,
	inventario: Label,
	materiales: GridContainer,
	encargar: Button
) -> void:
	_mueble_seleccionado = str(definicion.get("id", ""))
	icono_salida.texture = ITEM_ICON_RESOLVER.obtener_icono({"nombre": str(definicion.get("nombre", ""))})
	nombre.text = str(definicion.get("nombre", "Mueble"))
	var cantidad_madera := int(definicion.get("madera", 0))
	var costo := int(definicion.get("precio", 0))
	precio.text = "%d monedas" % costo
	inventario.text = "En tu habitación: %d" % _contar_mueble_posada(_mueble_seleccionado)

	for hijo in materiales.get_children():
		materiales.remove_child(hijo)
		hijo.queue_free()
	var item_madera_id: String = str(_obtener_item_id_catalogo.call("Madera"))
	var madera: Dictionary = _world_items.buscar_item_por_id(item_madera_id) if not item_madera_id.is_empty() else {"nombre": "Madera"}
	var boton_material := Button.new()
	boton_material.custom_minimum_size = Vector2(48, 48)
	boton_material.text = ""
	boton_material.disabled = true
	materiales.add_child(boton_material)
	PIXEL_UI_THEME.apply(boton_material, false)
	var contenido_material := VBoxContainer.new()
	contenido_material.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido_material.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton_material.add_child(contenido_material)
	var icono_material := TextureRect.new()
	icono_material.custom_minimum_size = Vector2(0, 26)
	icono_material.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icono_material.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_material.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_material.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_material.texture = ITEM_ICON_RESOLVER.obtener_icono(madera)
	contenido_material.add_child(icono_material)
	var cantidad := Label.new()
	cantidad.text = str(cantidad_madera)
	cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cantidad.add_theme_font_size_override("font_size", 10)
	cantidad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido_material.add_child(cantidad)
	for _i in range(3):
		var hueco := Button.new()
		hueco.custom_minimum_size = Vector2(48, 48)
		hueco.text = ""
		hueco.disabled = true
		materiales.add_child(hueco)
		PIXEL_UI_THEME.apply(hueco, false)

	encargar.disabled = not is_instance_valid(_inventario) or item_madera_id.is_empty() or _contar_item.call(item_madera_id) < cantidad_madera or GameState.obtener_dinero() < costo
	for conexion in encargar.pressed.get_connections():
		encargar.pressed.disconnect(conexion.callable)
	encargar.pressed.connect(_encargar_mueble.bind(_mueble_seleccionado))


func _encargar_mueble(mueble_id: String) -> void:
	var definicion: Dictionary = {}
	for mueble in CATALOGO_CARPINTERIA:
		if str(mueble.id) == mueble_id:
			definicion = mueble
			break
	if definicion.is_empty() or not is_instance_valid(_inventario):
		return
	var madera := int(definicion.get("madera", 0))
	var precio := int(definicion.get("precio", 0))
	var item_madera_id: String = str(_obtener_item_id_catalogo.call("Madera"))
	if madera <= 0 or precio < 0 or item_madera_id.is_empty() or _contar_item.call(item_madera_id) < madera or GameState.obtener_dinero() < precio:
		_mostrar_estado.call("Te faltan madera o monedas.")
		return

	# Los muebles encargados van directamente al almacén de la habitación,
	# no ocupan una casilla de la mochila. La compra y los materiales se
	# confirman antes de aumentar las existencias del panel de la Posada.
	if not GameState.modificar_dinero(-precio):
		_mostrar_estado.call("No se pudo cobrar el encargo.")
		return
	if not bool(_consumir_item_total.call(item_madera_id, madera)):
		GameState.modificar_dinero(precio)
		_mostrar_estado.call("No se pudo consumir la madera; se revirtió el pago.")
		return

	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	GameState.world_state.flags["posada_estado"] = estado

	GameState.call_deferred("_ejecutar_guardado_rapido")
	_mostrar_estado.call("%s quedó guardado en el panel de muebles de tu habitación." % str(definicion.get("nombre", "El mueble")))
	_actualizar.call()


func _contar_mueble_posada(mueble_id: String) -> int:
	var total: int = int(_contar_item.call("carpinteria_mueble_" + mueble_id))
	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	if not estado_variant is Dictionary:
		return total
	var disponibles_variant: Variant = (estado_variant as Dictionary).get("muebles_disponibles", {})
	if disponibles_variant is Dictionary:
		total += maxi(0, int((disponibles_variant as Dictionary).get(mueble_id, 0)))
	return total