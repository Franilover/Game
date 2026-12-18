extends RefCounted
class_name BuildingStockPanel

## Transfiere materiales apilables entre la mochila y el almacén de un edificio.
## Los cambios de stock y de inventario conservan la ruta de reversión original.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")

var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _agregar_titulo: Callable
var _mostrar_estado: Callable
var _actualizar: Callable


func configurar(
	inventario: InventoryController,
	world_items: GarliaWorldItems,
	callbacks: Dictionary
) -> void:
	_inventario = inventario
	_world_items = world_items
	_agregar_titulo = callbacks.get("agregar_titulo", Callable())
	_mostrar_estado = callbacks.get("mostrar_estado", Callable())
	_actualizar = callbacks.get("actualizar", Callable())


func construir(detalle: VBoxContainer, edificio_id: String) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return

	var almacen := MENU_LAYOUT.crear_superficie_contenido(
		detalle,
		"BuildingStockStoredSection"
	)
	var titulo_almacen := Label.new()
	titulo_almacen.text = "Existencias"
	titulo_almacen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	almacen.add_child(titulo_almacen)

	var stock := GameState.obtener_existencias_edificio(edificio_id)
	var ids_stock: Array[String] = []
	for clave in stock.keys():
		ids_stock.append(str(clave))
	ids_stock.sort()
	if ids_stock.is_empty():
		var vacio := Label.new()
		vacio.text = "Almacén vacío"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		almacen.add_child(vacio)
	else:
		for item_id in ids_stock:
			var cantidad := int(stock.get(item_id, 0))
			if cantidad <= 0:
				continue
			var objeto := _world_items.buscar_item_por_id(item_id)
			if objeto.is_empty() or int(objeto.get("max_stack", 1)) <= 1:
				continue
			var fila := HBoxContainer.new()
			fila.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
			almacen.add_child(fila)
			var nombre := Label.new()
			nombre.text = "%s · %d" % [str(objeto.get("nombre", item_id)), cantidad]
			nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fila.add_child(nombre)
			var retirar := Button.new()
			retirar.text = "Retirar 1"
			retirar.disabled = not puede_retirar_existencia(edificio_id, item_id, 1)
			retirar.pressed.connect(retirar_existencia.bind(edificio_id, item_id))
			fila.add_child(retirar)
			PIXEL_UI_THEME.apply(retirar, false)

	var mochila := MENU_LAYOUT.crear_superficie_contenido(
		detalle,
		"BuildingStockInventorySection"
	)
	var titulo_mochila := Label.new()
	titulo_mochila.text = "Tu mochila"
	titulo_mochila.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mochila.add_child(titulo_mochila)

	# Agrupa pilas separadas del mismo material para evitar filas duplicadas.
	var materiales_mochila: Dictionary = {}
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto_jugador: Dictionary = _inventario.runtime.state.items[indice]
		if objeto_jugador.is_empty() or bool(objeto_jugador.get("es_ejemplar", false)):
			continue
		var item_id := str(objeto_jugador.get("item_id", objeto_jugador.get("id", ""))).strip_edges()
		if item_id.is_empty():
			continue
		var canonico := _world_items.buscar_item_por_id(item_id)
		if canonico.is_empty() or int(canonico.get("max_stack", 1)) <= 1:
			continue
		var cantidad_pila := int(objeto_jugador.get("cantidad", 1))
		if cantidad_pila <= 0:
			continue
		if not materiales_mochila.has(item_id):
			materiales_mochila[item_id] = {
				"nombre": str(objeto_jugador.get("nombre", canonico.get("nombre", item_id))),
				"cantidad": 0,
				"indices": []
			}
		var grupo: Dictionary = materiales_mochila[item_id]
		grupo["cantidad"] = int(grupo.get("cantidad", 0)) + cantidad_pila
		var indices: Array = grupo.get("indices", [])
		indices.append(indice)
		grupo["indices"] = indices
		materiales_mochila[item_id] = grupo

	var ids_mochila: Array[String] = []
	for clave in materiales_mochila.keys():
		ids_mochila.append(str(clave))
	ids_mochila.sort()
	for item_id in ids_mochila:
		var grupo: Dictionary = materiales_mochila[item_id]
		var cantidad_total := int(grupo.get("cantidad", 0))
		if cantidad_total <= 0:
			continue
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
		mochila.add_child(fila)
		var nombre := Label.new()
		nombre.text = "%s · %d" % [str(grupo.get("nombre", item_id)), cantidad_total]
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(nombre)
		var depositar := Button.new()
		depositar.text = "Guardar todo"
		depositar.disabled = false
		depositar.pressed.connect(depositar_existencias.bind(edificio_id, item_id))
		fila.add_child(depositar)
		PIXEL_UI_THEME.apply(depositar, false)
	if ids_mochila.is_empty():
		var sin_materiales := Label.new()
		sin_materiales.text = "No tienes materiales apilables para guardar."
		sin_materiales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mochila.add_child(sin_materiales)


func depositar_existencias(edificio_id: String, item_id: String) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return
	var canonico := _world_items.buscar_item_por_id(item_id)
	if canonico.is_empty() or int(canonico.get("max_stack", 1)) <= 1:
		_mostrar_estado.call("El material ya no pertenece al catálogo apilable.")
		_actualizar.call()
		return
	# Captura índices actuales y elimina de mayor a menor para que cada
	# eliminación no desplace los índices que todavía faltan procesar.
	var indices: Array[int] = []
	var cantidad_total := 0
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var identidad := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		if identidad != item_id or bool(objeto.get("es_ejemplar", false)):
			continue
		var cantidad := int(objeto.get("cantidad", 1))
		if cantidad <= 0:
			continue
		indices.append(indice)
		cantidad_total += cantidad
	if cantidad_total <= 0:
		_actualizar.call()
		return
	var snapshot: Array = _inventario.runtime.state.items.duplicate(true)
	if not GameState.ajustar_existencias_edificio(edificio_id, item_id, cantidad_total):
		_mostrar_estado.call("No se pudo guardar el material.")
		_actualizar.call()
		return
	indices.reverse()
	for indice in indices:
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var cantidad := int(objeto.get("cantidad", 1))
		if not _inventario.quitar_cantidad_desde_ui(indice, cantidad):
			GameState.ajustar_existencias_edificio(edificio_id, item_id, -cantidad_total)
			_inventario.runtime.establecer_items(snapshot)
			_inventario.inventario_cambio.emit()
			_mostrar_estado.call("No se pudo completar la transferencia; se revirtió.")
			_actualizar.call()
			return
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_actualizar.call()


func puede_retirar_existencia(edificio_id: String, item_id: String, cantidad: int) -> bool:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return false
	if cantidad <= 0 or int(GameState.obtener_existencias_edificio(edificio_id).get(item_id, 0)) < cantidad:
		return false
	var canonico := _world_items.buscar_item_por_id(item_id)
	return not canonico.is_empty() and int(canonico.get("max_stack", 1)) > 1


func retirar_existencia(edificio_id: String, item_id: String) -> void:
	if not puede_retirar_existencia(edificio_id, item_id, 1):
		_mostrar_estado.call("No hay existencias disponibles para retirar.")
		_actualizar.call()
		return
	var canonico := _world_items.buscar_item_por_id(item_id)
	canonico["cantidad"] = 1
	var snapshot: Array = _inventario.runtime.state.items.duplicate(true)
	if not _inventario.agregar_objeto_desde_ui(canonico):
		_mostrar_estado.call("No tienes espacio en el inventario.")
		return
	if not GameState.ajustar_existencias_edificio(edificio_id, item_id, -1):
		_inventario.runtime.establecer_items(snapshot)
		_inventario.inventario_cambio.emit()
		_mostrar_estado.call("No se pudo retirar el material; se revirtió.")
		_actualizar.call()
		return
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_actualizar.call()