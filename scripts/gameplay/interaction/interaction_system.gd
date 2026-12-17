extends Node
class_name InteractionSystem


signal objetivo_cambiado(objetivo: Node)


@export var interaction_distance: float = 48.0
@export var scan_interval: float = 0.10


var player: Player = null
var inventory: InventoryController = null
var world_items: GarliaWorldItems = null
var input_gate: GameplayInputGate = null
var entity_manager: WorldEntityManager = null
var _npc_conversation_system: Node = null
var _dialogue_system: DialogueSystem = null

var interaction_controller := InteractionController.new()
var objetivo_actual: Node = null

var _scan_timer: float = 0.0
var _activo: bool = true

var _debug_performance_node: Node = null

func configurar(
	nuevo_player: Player,
	nuevo_inventory: InventoryController = null,
	nuevo_world_items: GarliaWorldItems = null,
	nuevo_input_gate: GameplayInputGate = null,
	nuevo_entity_manager: WorldEntityManager = null
) -> void:
	player = nuevo_player if is_instance_valid(nuevo_player) else null
	inventory = nuevo_inventory if is_instance_valid(nuevo_inventory) else null
	world_items = nuevo_world_items if is_instance_valid(nuevo_world_items) else null
	input_gate = nuevo_input_gate if is_instance_valid(nuevo_input_gate) else null
	entity_manager = nuevo_entity_manager if is_instance_valid(nuevo_entity_manager) else null
	if not interaction_controller.objetivo_cambiado.is_connected(_cambiar_objetivo):
		interaction_controller.objetivo_cambiado.connect(_cambiar_objetivo)
	interaction_controller.configurar_entidades(entity_manager)

	_cambiar_objetivo(null)
	_buscar_objetivo()


## Main mantiene este sistema global, pero algunas zonas (como Saltus) no
## comparten la posición del Player principal. Desactivarlo limpia objetivos
## antiguos y deja que el InputRouter entregue la acción al CombatSystem.
func establecer_activo(activo: bool) -> void:
	_activo = activo
	if not activo:
		_cambiar_objetivo(null)
	set_process(activo)
	if activo:
		_scan_timer = 0.0
		call_deferred("_buscar_objetivo")


func _process(delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	frame(delta)
	_registrar_medicion_rendimiento("InteractionSystem/Process", inicio_usec)


func frame(delta: float) -> void:
	if not is_instance_valid(player):
		_cambiar_objetivo(null)
		return

	# El objetivo contextual pierde validez en cuanto el jugador sale de alcance.
	# Esto se comprueba incluso si otra interfaz está bloqueando temporalmente la entrada.
	if objetivo_actual != null and not _objetivo_sigue_disponible():
		_cambiar_objetivo(null)

	if _entrada_bloqueada_por_router():
		if objetivo_actual != null:
			_cambiar_objetivo(null)
		return

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = maxf(scan_interval, 0.05)
		_buscar_objetivo()

	if objetivo_actual != null and not is_instance_valid(objetivo_actual):
		_cambiar_objetivo(null)



func _ready() -> void:
	add_to_group("interaction_system")


func procesar_accion_primaria() -> bool:
	if not _activo:
		return false
	var objeto_mano: Dictionary = {}
	if is_instance_valid(inventory):
		objeto_mano = inventory.obtener_objeto_mano_activa("izquierda").duplicate(true)
	return _procesar_interaccion_de_mano(objeto_mano, true, "izquierda")


func procesar_accion_secundaria() -> bool:
	if not _activo:
		return false
	var objeto_mano: Dictionary = {}
	if is_instance_valid(inventory):
		objeto_mano = inventory.obtener_objeto_mano_activa("derecha").duplicate(true)
	return _procesar_interaccion_de_mano(objeto_mano, true, "derecha")


func _procesar_interaccion_de_mano(objeto: Dictionary, permite_colocacion: bool, mano: String) -> bool:
	if not _activo or not is_instance_valid(player) or not player.is_alive:
		return false

	# La interacción contextual tiene prioridad real sobre el uso de la mano.
	# Así un objeto recogible cercano se puede recoger aunque el jugador tenga
	# un arma u otro objeto seleccionado en la mano.
	_buscar_objetivo()
	if interaction_controller.objetivo_actual != null:
		var objetivo_ejecutado := interaction_controller.objetivo_actual
		# Un arma equipada debe poder atacar a una criatura dañable cercana.
		# Las criaturas dialogables también son objetivos contextuales y, sin
		# esta prioridad, interactuar() consume el clic antes de que CombatSystem
		# reciba la acción; por eso no se reproduce la animación ni hay daño.
		if (
			objetivo_ejecutado is Creature
			and objetivo_ejecutado.is_in_group("damageable")
			and _mano_tiene_arma(mano)
		):
			return false
		if (
			objetivo_ejecutado is Creature
			and is_instance_valid(_npc_conversation_system)
			and _npc_conversation_system.has_method("intentar_intervenir_conversacion")
			and _npc_conversation_system.call(
				"intentar_intervenir_conversacion",
				objetivo_ejecutado,
				player,
				_dialogue_system if is_instance_valid(_dialogue_system) else null
			)
		):
			return true
		var resultado := interaction_controller.interactuar(player, mano)

		# Una recolección exitosa puede llamar queue_free(), que no elimina el
		# nodo hasta el final del frame. Limpiar el objetivo aquí oculta el prompt
		# inmediatamente, sin esperar al siguiente escaneo de proximidad.
		if (
			is_instance_valid(objetivo_ejecutado)
			and objetivo_ejecutado.is_queued_for_deletion()
		):
			interaction_controller.establecer_objetivo(null)

		if resultado:
			return true

	# Los alimentos requieren mantener el clic durante un segundo; el
	# GameplayInputRouter gestiona ese gesto. Otros consumibles conservan el
	# uso inmediato para no alterar sus controles existentes.
	if is_instance_valid(inventory) and not inventory.es_alimento_en_mano(mano):
		if inventory.usar_objeto_mano(mano, player):
			return true

	# Si no hay una interacción contextual válida, la mano puede colocar su
	# objeto. El combate sigue después, en CombatSystem, si tampoco se colocó.
	if not objeto.is_empty():
		if permite_colocacion and is_instance_valid(world_items) and world_items.es_objeto_colocable(objeto):
			var colocado: bool = world_items.colocar_objeto(
				objeto,
				player.get_global_mouse_position()
			)
			if colocado and is_instance_valid(inventory):
				inventory.consumir_objeto_mano(mano, 1)
				return true

	return false


func _mano_tiene_arma(mano: String) -> bool:
	if not is_instance_valid(inventory):
		return false
	var objeto := inventory.obtener_objeto_mano_activa(mano).duplicate(true)
	if objeto.is_empty():
		return false
	# Los snapshots antiguos pueden conservar sólo item_id/nombre. Resolver
	# contra el catálogo evita que la prioridad dependa de datos incompletos.
	if is_instance_valid(world_items):
		var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		var canonico: Dictionary = world_items.buscar_item_por_id(item_id) if not item_id.is_empty() else {}
		if canonico.is_empty():
			canonico = world_items.buscar_item_por_nombre(str(objeto.get("nombre", "")))
		if not canonico.is_empty():
			for clave in ["nombre", "tipo", "categoria", "categoria_clave", "tipo_objeto", "propiedades_game"]:
				if not canonico.has(clave):
					continue
				var actual: Variant = objeto.get(clave, null)
				var incompleto := actual == null
				if actual is String:
					var texto_actual := str(actual).strip_edges().to_lower()
					incompleto = texto_actual.is_empty() or (clave in ["nombre", "tipo"] and texto_actual in ["objeto", "item", "desconocido"])
				elif actual is Dictionary:
					incompleto = (actual as Dictionary).is_empty()
				if incompleto:
					objeto[clave] = canonico[clave]
	return CombatItemResolver.es_arma(objeto)


func configurar_conversaciones(sistema: Node, dialogo: DialogueSystem) -> void:
	_npc_conversation_system = sistema if is_instance_valid(sistema) else null
	_dialogue_system = dialogo if is_instance_valid(dialogo) else null


func _entrada_bloqueada_por_router() -> bool:
	if not is_instance_valid(input_gate):
		return true
	return input_gate.esta_entrada_bloqueada(get_tree())


func _buscar_objetivo() -> void:
	if not is_instance_valid(player):
		interaction_controller.establecer_objetivo(null)
		return
	interaction_controller.buscar_objetivo(
		player,
		interaction_distance
	)


func _objetivo_sigue_disponible() -> bool:
	if not is_instance_valid(player):
		return false
	if objetivo_actual == null or not is_instance_valid(objetivo_actual):
		return false
	if not objetivo_actual.is_inside_tree():
		return false
	if objetivo_actual.has_method("can_interact"):
		return bool(objetivo_actual.call("can_interact", player))
	if objetivo_actual is Node2D:
		return player.global_position.distance_to((objetivo_actual as Node2D).global_position) <= interaction_distance
	return false


func hay_interaccion_contextual() -> bool:
	if not _activo:
		return false
	_buscar_objetivo()
	return interaction_controller.objetivo_actual != null


func obtener_texto_interaccion() -> String:
	return interaction_controller.obtener_texto()


func _cambiar_objetivo(nuevo_objetivo: Node) -> void:
	if objetivo_actual == nuevo_objetivo:
		return

	objetivo_actual = nuevo_objetivo
	objetivo_cambiado.emit(objetivo_actual)

	if objetivo_actual == null:
		return

	var texto := "Recoger"
	if objetivo_actual is Creature:
		texto = (objetivo_actual as Creature).get_interaction_text()




func _registrar_medicion_rendimiento(nombre: String, inicio_usec: int) -> void:
	if not is_instance_valid(_debug_performance_node):
		_debug_performance_node = get_node_or_null("/root/GarliaDebug")
	if not is_instance_valid(_debug_performance_node):
		return
	if not _debug_performance_node.has_method("rendimiento_acumular"):
		return
	_debug_performance_node.call(
		"rendimiento_acumular",
		nombre,
		float(Time.get_ticks_usec() - inicio_usec) / 1000.0
	)
