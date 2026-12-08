extends RefCounted
class_name InventoryRuntime

func _garlia_debug() -> Node:
	var main_loop := Engine.get_main_loop()
	if main_loop == null:
		return null
	return main_loop.root.get_node_or_null("GarliaDebug")


func _debug_call(method: String, arguments: Array = []) -> void:
	var debug := _garlia_debug()
	if debug == null or not is_instance_valid(debug) or not debug.has_method(method):
		return
	debug.callv(method, arguments)




## Estado runtime del inventario.
## Objetos, hotbar y equipamiento son estados independientes.

var state := InventoryState.new()
var hotbar := InventoryHotbarState.new()
var equipment := InventoryEquipment.new()

func limpiar() -> void:
	state.limpiar()
	hotbar.configurar([])
	equipment.limpiar()

func establecer_items(items: Array) -> void:
	state.establecer_items(items)

func obtener_item(indice: int) -> Dictionary:
	return state.obtener_item(indice)

func seleccionar_hotbar(indice: int) -> bool:
	return hotbar.seleccionar(indice)

func establecer_equipamiento(equipamiento: Dictionary) -> void:
	# La carga reemplaza el conjunto completo: nunca conserva piezas de otra
	# instancia/partida y tampoco admite ranuras heredadas o fichas incompatibles.
	equipment.limpiar()
	for clave_variant in equipamiento.keys():
		var clave := str(clave_variant)
		var item_variant: Variant = equipamiento.get(clave_variant, {})
		if not item_variant is Dictionary:
			continue
		var item := item_variant as Dictionary
		if EquipmentState.es_objeto_compatible(clave, item):
			equipment.equipar(clave, item)

func equipar(slot: String, item: Dictionary) -> void:
	if not EquipmentState.es_objeto_compatible(slot, item):
		return
	equipment.equipar(slot, item)

func desequipar(slot: String) -> Dictionary:
	return equipment.desequipar(slot)

func obtener_equipo(slot: String) -> Dictionary:
	return equipment.obtener(slot)

func obtener_equipamiento() -> Dictionary:
	return equipment.state.slots.duplicate(true)

func agregar_objeto(datos: Dictionary) -> bool:
	_debug_call("registrar", ["INVENTORY", "agregar_objeto solicitado", {
		"item_id": str(datos.get("item_id", datos.get("id", ""))),
		"nombre": str(datos.get("nombre", ""))
	}])
	_debug_call("flujo_inicio", ["InventoryRuntime.agregar_objeto", {
		"item_id": str(datos.get("item_id", datos.get("id", ""))),
		"nombre": str(datos.get("nombre", "")),
		"cantidad_solicitada": int(datos.get("cantidad", 1)),
		"slots": state.items.size()
	}])
	if datos.is_empty():
		_debug_call("flujo_error", ["Inventario recibió un Dictionary vacío."])
		return false

	var objeto := datos.duplicate(true)
	var cantidad: int = maxi(1, int(objeto.get("cantidad", 1)))
	var es_ejemplar := (
		bool(objeto.get("es_ejemplar", false))
		or not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty()
	)
	if es_ejemplar and cantidad != 1:
		_debug_call("flujo_error", [
			"Un ejemplar único no puede insertarse con cantidad mayor que uno.",
			{"ejemplar_id": str(objeto.get("ejemplar_id", "")), "cantidad": cantidad}
		])
		return false

	var ejemplar_id := str(objeto.get("ejemplar_id", "")).strip_edges()
	if not ejemplar_id.is_empty():
		for existente in state.items:
			if str(existente.get("ejemplar_id", "")).strip_edges() == ejemplar_id:
				_debug_call("flujo_error", [
					"El ejemplar ya existe en el inventario.",
					{"ejemplar_id": ejemplar_id}
				])
				return false

	var max_stack: int = 1 if es_ejemplar else maxi(1, int(objeto.get("max_stack", 1)))
	objeto["cantidad"] = cantidad
	objeto["max_stack"] = max_stack
	if es_ejemplar:
		objeto["es_ejemplar"] = true

	# La operación se prepara en una copia aislada y se confirma una sola vez.
	# Si no cabe todo, el estado original nunca llega a modificarse.
	var propuesta: Array[Dictionary] = []
	for item_actual in state.items:
		propuesta.append(item_actual.duplicate(true))

	var restante := cantidad
	var inicio_mochila := mini(6, propuesta.size())
	var fin_mochila := mini(12, propuesta.size())

	# Primero se completan pilas compatibles de la mochila.
	if max_stack > 1:
		for i in range(inicio_mochila, fin_mochila):
			if restante <= 0:
				break
			var existente: Dictionary = propuesta[i]
			if not _puede_apilar_con(existente, objeto):
				continue
			var ocupacion := maxi(1, int(existente.get("cantidad", 1)))
			var capacidad := max_stack - ocupacion
			if capacidad <= 0:
				continue
			var anadido := mini(restante, capacidad)
			propuesta[i]["cantidad"] = ocupacion + anadido
			restante -= anadido

	if restante > 0:
		# Prioridad estable: mochila, mano izquierda, mano derecha y extras.
		var orden_destinos: Array[int] = []
		for i in range(inicio_mochila, fin_mochila):
			orden_destinos.append(i)
		for i in range(mini(6, propuesta.size())):
			orden_destinos.append(i)
		for i in range(12, mini(18, propuesta.size())):
			orden_destinos.append(i)
		for i in range(propuesta.size()):
			if not orden_destinos.has(i):
				orden_destinos.append(i)

		for i in orden_destinos:
			if restante <= 0:
				break
			if not propuesta[i].is_empty():
				continue
			var lote := mini(restante, max_stack)
			var nuevo := objeto.duplicate(true)
			nuevo["cantidad"] = lote
			propuesta[i] = nuevo
			restante -= lote

	if restante > 0:
		var libres := 0
		for slot in propuesta:
			if slot.is_empty():
				libres += 1
		_debug_call("registrar", [
			"INVENTORY",
			"Inserción rechazada: capacidad insuficiente; no se modificó el inventario.",
			{"restante": restante, "slots": propuesta.size()}
		])
		_debug_call("flujo_error", ["No hubo capacidad suficiente.", {
			"restante": restante,
			"slots": propuesta.size(),
			"slots_libres": libres,
			"max_stack": max_stack
		}])
		return false

	state.items = propuesta
	_debug_call("registrar", ["INVENTORY", "Objeto insertado correctamente."])
	_debug_call("flujo_ok", ["Objeto insertado en inventario.", {"restante": 0}])
	return true


## Ejecuta una receta sobre una copia aislada y confirma todos los cambios juntos.
## Los ingredientes se consumen antes de insertar el resultado para permitir
## reutilizar los slots liberados; cualquier fallo descarta la propuesta completa.
func fabricar(ingredientes: Array, resultado: Dictionary) -> bool:
	if ingredientes.is_empty() or resultado.is_empty():
		return false

	var propuesta := InventoryRuntime.new()
	propuesta.establecer_items(state.items)

	for ingrediente_variant in ingredientes:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return false

		var restante := cantidad
		for indice in range(propuesta.state.items.size()):
			if restante <= 0:
				break
			var objeto := propuesta.obtener_item(indice)
			if objeto.is_empty():
				continue
			# Las recetas comunes consumen materiales, nunca ejemplares únicos
			# que compartan el item_id de su objeto base.
			if bool(objeto.get("es_ejemplar", false)):
				continue
			if not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty():
				continue
			var identidad := str(objeto.get("item_id", "")).strip_edges()
			if identidad.is_empty():
				identidad = str(objeto.get("id", "")).strip_edges()
			if identidad != item_id:
				continue
			var disponible := maxi(1, int(objeto.get("cantidad", 1)))
			var retirar := mini(restante, disponible)
			if not propuesta.quitar_cantidad(indice, retirar):
				return false
			restante -= retirar
		if restante > 0:
			return false

	if not propuesta.agregar_objeto(resultado):
		return false

	state.items = propuesta.state.items
	return true

## Consume materiales de una receta sin producir un objeto.
## Se prepara sobre una copia para que un fallo nunca retire sólo parte de los ingredientes.
func consumir_ingredientes(ingredientes: Array) -> bool:
	if ingredientes.is_empty():
		return false
	var propuesta := InventoryRuntime.new()
	propuesta.establecer_items(state.items)
	for ingrediente_variant in ingredientes:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return false
		var restante := cantidad
		for indice in range(propuesta.state.items.size()):
			if restante <= 0:
				break
			var objeto := propuesta.obtener_item(indice)
			if objeto.is_empty() or bool(objeto.get("es_ejemplar", false)):
				continue
			if not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty():
				continue
			var identidad := str(objeto.get("item_id", "")).strip_edges()
			if identidad.is_empty():
				identidad = str(objeto.get("id", "")).strip_edges()
			if identidad != item_id:
				continue
			var disponible := maxi(1, int(objeto.get("cantidad", 1)))
			var retirar := mini(restante, disponible)
			if not propuesta.quitar_cantidad(indice, retirar):
				return false
			restante -= retirar
		if restante > 0:
			return false
	state.items = propuesta.state.items
	return true


func quitar_cantidad(indice: int, cantidad: int = 1) -> bool:
	if indice < 0 or indice >= state.items.size() or state.items[indice].is_empty():
		return false
	var actual := maxi(1, int(state.items[indice].get("cantidad", 1)))
	var quitar := maxi(1, cantidad)
	if quitar >= actual:
		state.items[indice] = {}
	else:
		state.items[indice]["cantidad"] = actual - quitar
	return true

func establecer_objeto(indice: int, datos: Dictionary) -> bool:
	if indice < 0 or indice >= state.items.size():
		return false
	state.items[indice] = datos.duplicate(true)
	return true

static func _identidad_objeto_para_apilado(objeto: Dictionary) -> String:
	var identidad := str(objeto.get("id", "")).strip_edges()
	if identidad.is_empty():
		identidad = str(objeto.get("item_id", "")).strip_edges()
	return identidad


static func puede_apilar_objetos(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	# Los ejemplares tienen identidad propia y nunca se fusionan.
	if bool(a.get("es_ejemplar", false)) or bool(b.get("es_ejemplar", false)):
		return false
	if not str(a.get("ejemplar_id", "")).strip_edges().is_empty():
		return false
	if not str(b.get("ejemplar_id", "")).strip_edges().is_empty():
		return false
	if int(a.get("max_stack", 1)) <= 1 or int(b.get("max_stack", 1)) <= 1:
		return false
	var id_a := _identidad_objeto_para_apilado(a)
	var id_b := _identidad_objeto_para_apilado(b)
	# Si uno tiene ID, ambos deben tener la misma identidad.
	# El nombre sólo es fallback para objetos legacy sin ID.
	if not id_a.is_empty() or not id_b.is_empty():
		return not id_a.is_empty() and id_a == id_b
	var nombre_a := str(a.get("nombre", "")).strip_edges().to_lower()
	var nombre_b := str(b.get("nombre", "")).strip_edges().to_lower()
	return not nombre_a.is_empty() and nombre_a == nombre_b


static func intercambiar_o_apilar_arrays(
	origen_items: Array,
	indice_origen: int,
	destino_items: Array,
	indice_destino: int
) -> bool:
	if indice_origen < 0 or indice_destino < 0:
		return false
	if indice_origen >= origen_items.size() or indice_destino >= destino_items.size():
		return false
	var origen_variant: Variant = origen_items[indice_origen]
	var destino_variant: Variant = destino_items[indice_destino]
	if not origen_variant is Dictionary or not destino_variant is Dictionary:
		return false
	var origen := (origen_variant as Dictionary).duplicate(true)
	var destino := (destino_variant as Dictionary).duplicate(true)
	if origen.is_empty():
		return false
	if not destino.is_empty() and puede_apilar_objetos(destino, origen):
		var maximo := mini(
			maxi(1, int(destino.get("max_stack", 1))),
			maxi(1, int(origen.get("max_stack", 1)))
		)
		var cantidad_destino := maxi(1, int(destino.get("cantidad", 1)))
		var cantidad_origen := maxi(1, int(origen.get("cantidad", 1)))
		var espacio := maximo - cantidad_destino
		if espacio > 0:
			var movido := mini(espacio, cantidad_origen)
			destino["cantidad"] = cantidad_destino + movido
			cantidad_origen -= movido
			destino_items[indice_destino] = destino
			if cantidad_origen <= 0:
				origen_items[indice_origen] = {}
			else:
				origen["cantidad"] = cantidad_origen
				origen_items[indice_origen] = origen
			return true
	origen_items[indice_origen] = destino
	destino_items[indice_destino] = origen
	return true


func _puede_apilar_con(a: Dictionary, b: Dictionary) -> bool:
	return puede_apilar_objetos(a, b)


func intercambiar_o_apilar(origen: int, destino: int) -> bool:
	return intercambiar_o_apilar_arrays(state.items, origen, state.items, destino)

func equipar_desde_inventario(slot: String, indice: int, _item: Dictionary = {}) -> bool:
	if indice < 0 or indice >= state.items.size():
		return false

	# El slot del runtime es la fuente de verdad. La copia que entrega la UI
	# puede haber quedado obsoleta durante un arrastre o una actualización.
	var seleccionado: Dictionary = state.items[indice].duplicate(true)
	if not EquipmentState.es_objeto_compatible(slot, seleccionado):
		return false

	var anterior := equipment.obtener(slot)
	state.items[indice] = anterior.duplicate(true) if not anterior.is_empty() else {}
	equipment.equipar(slot, seleccionado)
	return true

func desequipar_a_inventario(slot: String) -> bool:
	if not EquipmentState.es_ranura_valida(slot):
		return false
	var objeto := equipment.obtener(slot)
	if objeto.is_empty():
		return false
	var libre := -1
	for i in range(state.items.size()):
		if state.items[i].is_empty():
			libre = i
			break
	if libre < 0:
		return false
	state.items[libre] = objeto.duplicate(true)
	equipment.desequipar(slot)
	return true

func establecer_hotbar_slot(indice_hotbar: int, indice_inventario: int) -> bool:
	if indice_hotbar < 0 or indice_hotbar >= hotbar.indices.size():
		return false
	# La hotbar referencia exclusivamente la mochila (slots 6–11).
	# Las manos y los espacios adicionales no son asignables a esta barra.
	if indice_inventario < 6 or indice_inventario > 11:
		return false
	if indice_inventario >= state.items.size():
		return false
	hotbar.indices[indice_hotbar] = indice_inventario
	return true

func _consumir_durabilidad_objeto(objeto: Dictionary) -> bool:
	if objeto.is_empty():
		return false
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return false
	var propiedades: Dictionary = propiedades_variant as Dictionary
	var maxima_variant: Variant = propiedades.get("durabilidad", null)
	if not (maxima_variant is int or maxima_variant is float):
		return false

	var maxima := maxi(1, int(maxima_variant))
	var actual := maxi(0, int(objeto.get("durabilidad_actual", maxima))) - 1
	if actual <= 0:
		objeto.clear()
	else:
		objeto["durabilidad_actual"] = actual
	return true


func consumir_durabilidad(indice: int) -> bool:
	if indice < 0 or indice >= state.items.size() or state.items[indice].is_empty():
		return false
	var objeto: Dictionary = state.items[indice]
	if not _consumir_durabilidad_objeto(objeto):
		return false
	if objeto.is_empty():
		state.items[indice] = {}
	return true

func robar_equipamiento(slot: String) -> Dictionary:
	var objeto := equipment.desequipar(slot)
	return objeto

func consumir_durabilidad_equipo(slot: String) -> bool:
	if not EquipmentState.es_ranura_valida(slot):
		return false
	var objeto := equipment.obtener(slot)
	if not _consumir_durabilidad_objeto(objeto):
		return false
	if objeto.is_empty():
		equipment.desequipar(slot)
	else:
		equipment.equipar(slot, objeto)
	return true
