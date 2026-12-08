extends Node
class_name InventoryController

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




## Coordina el runtime del inventario con una implementación de UI.
## No contiene el estado canónico de items, hotbar o equipamiento.

signal inventario_cambio
signal hotbar_cambio(indice: int)
signal equipo_cambio(slot: String, item: Dictionary)
signal mano_objeto_cambiado(mano: String, slot_index: int, item: Dictionary)

var runtime := InventoryRuntime.new()
var input_gate: GameplayInputGate = null
var mano_izquierda_activa: int = 0
var mano_derecha_activa: int = 0

func configurar_gate(gate: GameplayInputGate) -> void:
	if input_gate == gate:
		return
	if is_instance_valid(input_gate):
		input_gate.queue_free()

	input_gate = gate
	if not is_instance_valid(input_gate):
		return
	# GameplayInputGate extiende Node: InventoryController es responsable
	# de su ciclo de vida y debe mantenerlo dentro del árbol de escenas.
	if input_gate.get_parent() != self:
		if input_gate.get_parent() != null:
			input_gate.reparent(self)
		else:
			add_child(input_gate)

func puede_interactuar() -> bool:
	if input_gate == null or not is_instance_valid(input_gate):
		return true
	return not input_gate.esta_bloqueado()

func configurar_items(items: Array, hotbar_indices: Array = []) -> void:
	runtime.establecer_items(items)
	runtime.hotbar.configurar(hotbar_indices)
	inventario_cambio.emit()
	hotbar_cambio.emit(runtime.hotbar.indice_activo)

func cargar_items(items: Array) -> void:
	runtime.establecer_items(items)
	inventario_cambio.emit()


func establecer_equipamiento(equipamiento: Dictionary) -> void:
	runtime.establecer_equipamiento(equipamiento)
	for slot in ["cabeza", "torso", "pies"]:
		equipo_cambio.emit(slot, runtime.obtener_equipo(slot))
 
func obtener_item(indice: int) -> Dictionary:
	return runtime.obtener_item(indice)


## Snapshot de lectura para interfaces como Crafteo y estaciones.
## Devuelve copias para que la UI no pueda mutar el estado runtime directamente.
func obtener_objetos() -> Array[Dictionary]:
	return runtime.state.items.duplicate(true)

func seleccionar_slot_mano(mano: String, slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= 6:
		return false
	if mano == "izquierda":
		mano_izquierda_activa = slot_index
	elif mano == "derecha":
		mano_derecha_activa = slot_index
	else:
		return false
	return true


func obtener_indice_mano_activa(mano: String) -> int:
	if mano == "izquierda":
		return mano_izquierda_activa
	if mano == "derecha":
		return 12 + mano_derecha_activa
	return -1


func obtener_objeto_mano_activa(mano: String) -> Dictionary:
	return runtime.obtener_item(obtener_indice_mano_activa(mano))


func usar_objeto_mano(mano: String, usuario: Player = null, objeto_override: Dictionary = {}) -> bool:
	if mano not in ["izquierda", "derecha"]:
		return false
	return _usar_objeto_en_indice(obtener_indice_mano_activa(mano), usuario, mano, true, objeto_override)


func es_alimento_en_mano(mano: String) -> bool:
	if mano not in ["izquierda", "derecha"]:
		return false
	return _es_categoria_alimento(obtener_objeto_mano_activa(mano))


func _es_categoria_alimento(objeto: Dictionary) -> bool:
	if objeto.is_empty():
		return false
	var categoria_variant: Variant = objeto.get("categoria", {})
	var clave := str(objeto.get("categoria_clave", ""))
	if categoria_variant is Dictionary:
		clave = str((categoria_variant as Dictionary).get("clave", clave))
	elif categoria_variant is String and not str(categoria_variant).strip_edges().is_empty():
		clave = str(categoria_variant)
	return clave.strip_edges().to_lower() == "alimentos_bebidas"


func puede_usar_alimento_en_mano(mano: String) -> bool:
	if not es_alimento_en_mano(mano):
		return false
	var objeto := obtener_objeto_mano_activa(mano)
	return not _obtener_definicion_uso(objeto).is_empty()


func usar_objeto_desde_ui(indice: int, usuario: Player, objeto_override: Dictionary = {}) -> bool:
	return _usar_objeto_en_indice(indice, usuario, "", false, objeto_override)


func usar_objeto_en_indice(
	indice: int,
	usuario: Player = null,
	mano: String = ""
) -> bool:
	return _usar_objeto_en_indice(indice, usuario, mano, true)


func _usar_objeto_en_indice(
	indice: int,
	usuario: Player,
	mano: String,
	validar_input: bool,
	objeto_override: Dictionary = {}
) -> bool:
	if validar_input and not puede_interactuar():
		return false
	if indice < 0 or indice >= runtime.state.items.size():
		return false

	var objeto_actual := runtime.obtener_item(indice)
	if objeto_actual.is_empty():
		return false
	var objeto := objeto_override.duplicate(true) if not objeto_override.is_empty() else objeto_actual
	if not objeto_override.is_empty():
		var identidad_actual := str(objeto_actual.get("item_id", objeto_actual.get("id", ""))).strip_edges()
		var identidad_override := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		if not identidad_actual.is_empty() and not identidad_override.is_empty():
			if identidad_actual != identidad_override:
				return false
		elif str(objeto_actual.get("nombre", "")) != str(objeto.get("nombre", "")):
			return false

	var uso := _obtener_definicion_uso(objeto)
	if uso.is_empty():
		return false

	if usuario == null or not is_instance_valid(usuario):
		return false

	var es_alimento := _es_categoria_alimento(objeto)
	# Validar primero que un consumible no alimenticio pueda producir algún
	# efecto. La mutación de recursos ocurre sólo después de retirar el objeto.
	if not es_alimento and not _uso_tiene_efecto_aplicable(uso, usuario):
		return false

	var retirado := false
	if validar_input:
		retirado = quitar_cantidad(indice, 1)
	else:
		# La propia ventana del inventario mantiene activo el input gate.
		# La acción explícita desde su botón puede retirar el objeto directamente
		# del runtime sin habilitar otras acciones de gameplay.
		retirado = runtime.quitar_cantidad(indice, 1)
		if retirado:
			inventario_cambio.emit()
	if not retirado:
		return false

	_aplicar_efectos_uso(uso, usuario)
	Events.notification_pushed.emit(
		("Comiste " if es_alimento else "Usaste ") + str(objeto.get("nombre", "Objeto"))
	)
	if es_alimento and usuario.has_method("reproducir_animacion_comer"):
		usuario.call("reproducir_animacion_comer", objeto)
	if mano in ["izquierda", "derecha"]:
		_emitir_mano_objeto_cambiado(mano)
	return true


func consumir_objeto_mano(mano: String, cantidad: int = 1) -> bool:
	if mano not in ["izquierda", "derecha"]:
		return false
	var indice := obtener_indice_mano_activa(mano)
	if not quitar_cantidad(indice, maxi(1, cantidad)):
		return false
	_emitir_mano_objeto_cambiado(mano)
	return true


func _emitir_mano_objeto_cambiado(mano: String) -> void:
	var indice := obtener_indice_mano_activa(mano)
	if indice < 0:
		return
	var slot_index := mano_izquierda_activa if mano == "izquierda" else mano_derecha_activa
	mano_objeto_cambiado.emit(
		mano,
		slot_index,
		runtime.obtener_item(indice)
	)


func _obtener_definicion_uso(objeto: Dictionary) -> Dictionary:
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return {}

	var propiedades := propiedades_variant as Dictionary
	var uso_variant: Variant = propiedades.get("uso", {})
	if not uso_variant is Dictionary:
		return {}

	var uso := uso_variant as Dictionary
	if not bool(uso.get("permitido", true)):
		return {}

	if str(uso.get("tipo", "")).strip_edges().is_empty():
		return {}
	return uso.duplicate(true)



## Valida la definición estática que usa la interfaz para mostrar el botón.
## La aplicabilidad real sigue dependiendo de los recursos actuales del actor.
func tiene_uso_valido(objeto: Dictionary) -> bool:
	var uso := _obtener_definicion_uso(objeto)
	if uso.is_empty():
		return false
	var efectos_variant: Variant = uso.get("efectos", null)
	if efectos_variant is Array:
		for efecto_variant in efectos_variant as Array:
			if efecto_variant is Dictionary and _efecto_tiene_recurso_valido(efecto_variant as Dictionary):
				return true
		return false
	return _efecto_tiene_recurso_valido(uso)


func _efecto_tiene_recurso_valido(efecto: Dictionary) -> bool:
	var recurso := str(efecto.get("recurso", efecto.get("efecto", ""))).strip_edges().to_lower()
	var magnitud: Variant = efecto.get("magnitud", efecto.get("cantidad", 0))
	if not (magnitud is int or magnitud is float) or float(magnitud) <= 0.0:
		return false
	return recurso in ["vida", "salud", "health", "stamina", "eterium", "mana"]


func _uso_tiene_efecto_aplicable(uso: Dictionary, actor: Player) -> bool:
	var efectos_variant: Variant = uso.get("efectos", null)
	if efectos_variant is Array:
		for efecto_variant in efectos_variant as Array:
			if efecto_variant is Dictionary and _efecto_recurso_es_aplicable(efecto_variant as Dictionary, actor):
				return true
		return false
	return _efecto_recurso_es_aplicable(uso, actor)


func _efecto_recurso_es_aplicable(efecto: Dictionary, actor: Player) -> bool:
	var recurso := str(efecto.get("recurso", efecto.get("efecto", ""))).strip_edges().to_lower()
	var magnitud: Variant = efecto.get("magnitud", efecto.get("cantidad", 0))
	if not (magnitud is int or magnitud is float) or float(magnitud) <= 0.0:
		return false
	match recurso:
		"vida", "salud", "health":
			return actor.is_alive and actor.health < actor.max_health
		"stamina":
			return actor.stamina < actor.max_stamina
		"eterium", "mana":
			return actor.mana < actor.max_mana
	return false


func _aplicar_efectos_uso(uso: Dictionary, actor: Player) -> int:
	var aplicados := 0
	var efectos_variant: Variant = uso.get("efectos", null)
	if efectos_variant is Array:
		for efecto_variant in efectos_variant as Array:
			if not efecto_variant is Dictionary:
				continue
			if _aplicar_efecto_recurso(efecto_variant as Dictionary, actor):
				aplicados += 1
		return aplicados

	if _aplicar_efecto_recurso(uso.duplicate(true), actor):
		aplicados += 1
	return aplicados


func _aplicar_efecto_recurso(efecto: Dictionary, actor: Player) -> bool:
	var recurso := str(
		efecto.get("recurso", efecto.get("efecto", ""))
	).strip_edges().to_lower()
	var magnitud_variant: Variant = efecto.get(
		"magnitud",
		efecto.get("cantidad", 0)
	)
	if not (magnitud_variant is int or magnitud_variant is float):
		return false

	var magnitud := maxf(float(magnitud_variant), 0.0)
	if magnitud <= 0.0:
		return false

	match recurso:
		"vida", "salud", "health":
			var antes := actor.health
			if antes >= actor.max_health:
				return false
			actor.heal(roundi(magnitud))
			return actor.health > antes
		"stamina":
			var antes_stamina := actor.stamina
			if antes_stamina >= actor.max_stamina:
				return false
			return actor.restaurar_stamina(magnitud)
		"eterium", "mana":
			var antes_eterium := actor.mana
			if antes_eterium >= actor.max_mana:
				return false
			return actor.restaurar_eterium(magnitud)

	return false

func consumir_durabilidad_mano_activa(mano: String) -> bool:
	if mano not in ["izquierda", "derecha"]:
		return false
	var indice := obtener_indice_mano_activa(mano)
	if indice < 0 or not consumir_durabilidad(indice):
		return false
	_emitir_mano_objeto_cambiado(mano)
	return true

func agregar_objeto(datos: Dictionary) -> bool:
	if not puede_interactuar():
		_debug_call("registrar", ["INVENTORY", "agregar_objeto bloqueado por GameplayInputGate."])
		_debug_call("flujo_error", ["InventoryController bloqueó agregar_objeto por GameplayInputGate."])
		return false
	if datos.is_empty():
		_debug_call("flujo_error", ["InventoryController recibió objeto vacío."])
		return false
	var resultado: bool = runtime.agregar_objeto(datos)
	if resultado:
		_debug_call("flujo_paso", ["InventoryController aceptó el objeto."])
		inventario_cambio.emit()
	return resultado


## Fabricación transaccional: el runtime confirma ingredientes y resultado juntos.
func fabricar(ingredientes: Array, resultado: Dictionary) -> bool:
	if not puede_interactuar() or resultado.is_empty():
		return false
	if not runtime.fabricar(ingredientes, resultado):
		return false
	inventario_cambio.emit()
	return true

## Fabricación desde una estación abierta por interfaz.
## Mantiene la misma transacción del runtime sin depender del input gate del jugador.
func fabricar_desde_ui(ingredientes: Array, resultado: Dictionary) -> bool:
	if resultado.is_empty() or not runtime.fabricar(ingredientes, resultado):
		return false
	inventario_cambio.emit()
	return true

func agregar_objeto_desde_ui(datos: Dictionary) -> bool:
	# La entrega desde la interfaz administrativa no representa una acción
	# del personaje; conserva las mismas reglas de capacidad del runtime.
	if datos.is_empty():
		return false
	var resultado: bool = runtime.agregar_objeto(datos)
	if resultado:
		inventario_cambio.emit()
	return resultado

## Operación de interfaz para entregar objetos a otro personaje.
## No representa una acción de gameplay y por eso no depende del input gate.
## Penalización de una estación: retira materiales sin entregar un resultado.
func consumir_ingredientes_desde_ui(ingredientes: Array) -> bool:
	if not runtime.consumir_ingredientes(ingredientes):
		return false
	inventario_cambio.emit()
	return true


func quitar_cantidad_desde_ui(indice: int, cantidad: int = 1) -> bool:
	var resultado: bool = runtime.quitar_cantidad(indice, cantidad)
	if resultado:
		inventario_cambio.emit()
	return resultado


func quitar_cantidad(indice: int, cantidad: int = 1) -> bool:
	if not puede_interactuar():
		return false
	var resultado: bool = runtime.quitar_cantidad(indice, cantidad)
	if resultado:
		inventario_cambio.emit()
	return resultado

func quitar_objeto(indice: int) -> bool:
	return quitar_cantidad(indice, 999999)

func colocar_objeto_desde_ui(
	indice: int,
	posicion: Vector2,
	world_items: GarliaWorldItems
) -> bool:
	if indice < 0 or indice >= runtime.state.items.size():
		return false
	if world_items == null or not is_instance_valid(world_items):
		return false

	# Usar el objeto canónico del runtime evita colocar una selección obsoleta.
	var objeto := runtime.obtener_item(indice)
	if objeto.is_empty():
		return false

	# Retirar primero permite revertir exactamente el snapshot si el mundo
	# rechaza la colocación; así no queda un prop duplicado ni se pierde el item.
	var snapshot_items: Array = runtime.state.items.duplicate(true)
	if not runtime.quitar_cantidad(indice, 1):
		return false
	if not world_items.colocar_objeto(objeto, posicion):
		runtime.establecer_items(snapshot_items)
		return false

	inventario_cambio.emit()
	return true


func soltar_objeto_al_mundo(
	indice: int,
	posicion: Vector2,
	world_items: GarliaWorldItems
) -> bool:
	if indice < 0 or indice >= runtime.state.items.size():
		return false
	if world_items == null or not is_instance_valid(world_items):
		return false
	# El controller usa el objeto actual del runtime, nunca una copia antigua
	# que la UI haya conservado durante el arrastre.
	var objeto := runtime.obtener_item(indice)
	if objeto.is_empty():
		return false

	# La transferencia completa se confirma o revierte como una sola operación.
	# El input gate no aplica: soltar desde el inventario es una acción de UI.
	var snapshot_items: Array = runtime.state.items.duplicate(true)
	var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
	if not runtime.quitar_cantidad(indice, cantidad):
		return false
	if not world_items.soltar_objeto_al_mundo(objeto, posicion):
		runtime.establecer_items(snapshot_items)
		return false

	inventario_cambio.emit()
	return true

func establecer_objeto(indice: int, datos: Dictionary) -> bool:
	if not puede_interactuar():
		return false
	var resultado: bool = runtime.establecer_objeto(indice, datos)
	if resultado:
		inventario_cambio.emit()
	return resultado

func intercambiar_o_apilar(origen: int, destino: int) -> bool:
	# Mover/apilar ranuras es una operación de la UI. El input gate bloquea
	# acciones del personaje mientras el inventario está abierto, así que no
	# debe bloquear esta operación interna.
	var resultado: bool = runtime.intercambiar_o_apilar(origen, destino)
	if resultado:
		inventario_cambio.emit()
	return resultado

func seleccionar_hotbar(indice: int) -> bool:
	if not runtime.seleccionar_hotbar(indice):
		return false
	hotbar_cambio.emit(runtime.hotbar.indice_activo)
	return true

func equipar(slot: String, item: Dictionary) -> void:
	if not EquipmentState.es_objeto_compatible(slot, item):
		return
	runtime.equipar(slot, item)
	equipo_cambio.emit(slot, item.duplicate(true))


func puede_equipar_en_slot(slot: String, item: Dictionary) -> bool:
	return EquipmentState.es_objeto_compatible(slot, item)

func desequipar(slot: String) -> Dictionary:
	if not EquipmentState.es_ranura_valida(slot):
		return {}
	var anterior := runtime.desequipar(slot)
	equipo_cambio.emit(slot, {})
	return anterior

func obtener_equipo(slot: String) -> Dictionary:
	return runtime.obtener_equipo(slot)

func obtener_equipamiento() -> Dictionary:
	return runtime.obtener_equipamiento()

func serializar() -> Dictionary:
	return {
		"items": runtime.state.items.duplicate(true),
		"hotbar_indices": runtime.hotbar.indices.duplicate(),
		"indice_hotbar_activo": runtime.hotbar.indice_activo,
		"equipo": runtime.equipment.state.slots.duplicate(true)
	}

func equipar_desde_inventario(slot: String, indice: int, item: Dictionary) -> bool:
	# Equipar desde la interfaz es una acción de inventario, no una entrada
	# de gameplay. El gate bloquea movimiento/combate, no operaciones de UI.
	var resultado: bool = runtime.equipar_desde_inventario(slot, indice, item)
	if resultado:
		equipo_cambio.emit(slot, runtime.obtener_equipo(slot))
		inventario_cambio.emit()
	return resultado

func desequipar_a_inventario(slot: String) -> bool:
	# La interfaz debe poder devolver objetos al inventario aunque el gate
	# esté bloqueando las acciones del personaje.
	var resultado: bool = runtime.desequipar_a_inventario(slot)
	if resultado:
		equipo_cambio.emit(slot, {})
		inventario_cambio.emit()
	return resultado

func establecer_hotbar_slot(indice_hotbar: int, indice_inventario: int) -> bool:
	if not puede_interactuar():
		return false
	if not runtime.establecer_hotbar_slot(indice_hotbar, indice_inventario):
		return false
	hotbar_cambio.emit(indice_hotbar)
	return true

func consumir_durabilidad(indice: int) -> bool:
	if not puede_interactuar():
		return false
	var resultado: bool = runtime.consumir_durabilidad(indice)
	if resultado:
		inventario_cambio.emit()
	return resultado

func limpiar() -> void:
	runtime.limpiar()
	inventario_cambio.emit()

func robar_objeto_equipado(slot: String) -> Dictionary:
	if not puede_interactuar() or not EquipmentState.es_ranura_valida(slot):
		return {}
	var objeto := runtime.robar_equipamiento(slot)
	if objeto.is_empty():
		return {}
	equipo_cambio.emit(slot, {})
	inventario_cambio.emit()
	return objeto

func consumir_durabilidad_equipo(slot: String) -> bool:
	if not puede_interactuar():
		return false
	var resultado: bool = runtime.consumir_durabilidad_equipo(slot)
	if resultado:
		equipo_cambio.emit(slot, runtime.obtener_equipo(slot))
		inventario_cambio.emit()
	return resultado

func obtener_objeto_equipado(slot: String = "torso") -> Dictionary:
	return runtime.obtener_equipo(slot)
