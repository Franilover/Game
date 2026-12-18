extends RefCounted
class_name CarpentryServicePanel

## Catálogo y contratación de muebles para la Posada. Mantiene la migración
## del inventario heredado y el almacén de habitación en un único componente.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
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

	var layout: Dictionary = MENU_LAYOUT.crear_selector_dos_paneles(
		_contenido,
		MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
		MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
		MENU_LAYOUT.SEPARACION_COMPONENTES,
		MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO,
		MENU_LAYOUT.ANCHO_DETALLE_SERVICIO,
		"Carpentry"
	)
	var rejilla := layout.get("list_content") as GridContainer
	var detalle := layout.get("detail_content") as VBoxContainer
	if not is_instance_valid(rejilla) or not is_instance_valid(detalle):
		return
	rejilla.name = "CarpentryFurnitureGrid"

	var vista_previa: TextureRect = MENU_LAYOUT.crear_superficie_vista_previa(
		detalle,
		Vector2(112.0, 112.0),
		"CarpentryFurniturePreviewSurface",
		"CarpentryFurniturePreview",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	var nombre := Label.new()
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.add_theme_font_size_override("font_size", 13)
	detalle.add_child(nombre)
	var fila_coste := HBoxContainer.new()
	fila_coste.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_coste.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	detalle.add_child(fila_coste)
	var icono_madera := TextureRect.new()
	icono_madera.custom_minimum_size = Vector2(22.0, 22.0)
	icono_madera.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_madera.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_madera.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_madera.texture = ITEM_ICON_RESOLVER.obtener_icono(_world_items.buscar_item_por_nombre("Madera")) if is_instance_valid(_world_items) else null
	fila_coste.add_child(icono_madera)
	var coste := Label.new()
	coste.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coste.add_theme_font_size_override("font_size", 11)
	coste.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fila_coste.add_child(coste)
	var encargar := Button.new()
	encargar.text = "+"
	encargar.custom_minimum_size = Vector2(0.0, 36.0)
	encargar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle.add_child(encargar)
	PIXEL_UI_THEME.apply(encargar, false)

	var grupo := ButtonGroup.new()
	var botones: Dictionary = {}
	for mueble in CATALOGO_CARPINTERIA:
		var id := str(mueble.get("id", ""))
		var nombre_mueble := str(mueble.get("nombre", "Mueble"))
		var boton: Button = MENU_LAYOUT.crear_boton_catalogo(
			ITEM_ICON_RESOLVER.obtener_icono({"nombre": nombre_mueble}),
			nombre_mueble,
			_contar_mueble_posada(id),
			id == _mueble_seleccionado,
			grupo,
			MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
			false,
			false
		)
		boton.pressed.connect(
			_mostrar_detalle_mueble.bind(mueble, vista_previa, nombre, coste, encargar)
		)
		rejilla.add_child(boton)
		botones[id] = boton

	if CATALOGO_CARPINTERIA.is_empty():
		return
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
	_mostrar_detalle_mueble(definicion_inicial, vista_previa, nombre, coste, encargar)


func _mostrar_detalle_mueble(
	definicion: Dictionary,
	vista_previa: TextureRect,
	nombre: Label,
	coste: Label,
	encargar: Button
) -> void:
	_mueble_seleccionado = str(definicion.get("id", ""))
	var nombre_mueble := str(definicion.get("nombre", "Mueble"))
	var cantidad_madera := int(definicion.get("madera", 0))
	var precio := int(definicion.get("precio", 0))
	vista_previa.texture = ITEM_ICON_RESOLVER.obtener_icono({"nombre": nombre_mueble})
	nombre.text = nombre_mueble
	coste.text = "×%d   ·   ¤ %d" % [cantidad_madera, precio]

	var item_madera_id: String = str(_obtener_item_id_catalogo.call("Madera"))
	encargar.disabled = (
		not is_instance_valid(_inventario)
		or item_madera_id.is_empty()
		or _contar_item.call(item_madera_id) < cantidad_madera
		or GameState.obtener_dinero() < precio
	)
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
	_mostrar_estado.call("Encargo guardado.")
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