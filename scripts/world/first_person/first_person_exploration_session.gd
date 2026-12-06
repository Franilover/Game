extends Node
class_name FirstPersonExplorationSession

signal sesion_finalizada(sesion: Node, vuelve_a_historias: bool)

## Mantiene vivo el runtime principal y sustituye temporalmente sólo su presentación.
## El Player 2D, el inventario, GameState y las interfaces siguen siendo los originales.

const ESCENA_EXPLORACION_3D: PackedScene = preload("res://scenes/world/first_person/exploracion_3d.tscn")

var _activa: bool = false
var _volver_menu_historia: bool = false
var _escena_3d: Node3D = null
var _zona: Node = null
var _jugador: Node2D = null
var _hud_principal: Node = null
var _modo_presentacion_previo: String = ""
var _entidades_2d: Node2D = null
var _entidades_visible_previa: bool = true
var _camara_2d: Camera2D = null
var _interaccion: Node = null
var _input_router: Node = null
var _zona_visible_previa: bool = true
var _jugador_visible_previo: bool = true
var _camara_2d_habilitada_previa: bool = true
var _interaccion_activa_previa: bool = true
var _router_input_previo: bool = true
var _router_unhandled_previo: bool = true
var _estado_jugador: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func validar_escena_exploracion(escena: Node3D) -> bool:
	if not is_instance_valid(escena):
		return false
	# Todas las experiencias deben reutilizar el controlador compartido:
	# movimiento, inventario de manos, escalada, dash y entrada se mantienen
	# coherentes entre historias y exploraciones.
	var jugador := escena.get_node_or_null("Jugador") as FirstPerson3DController
	var camara := escena.get_node_or_null("Jugador/Camera3D") as Camera3D
	return is_instance_valid(jugador) and is_instance_valid(camara)


func iniciar() -> bool:
	return iniciar_escena("res://scenes/world/first_person/exploracion_3d.tscn", "Desconocido 3D", false)


func iniciar_escena(ruta_escena: String, nombre_experiencia: String, volver_a_historias: bool = false) -> bool:
	if _activa or get_tree().paused or ruta_escena.is_empty() or not ResourceLoader.exists(ruta_escena):
		return false
	var principal := get_parent()
	if not is_instance_valid(principal):
		return false
	var zone_manager := principal.get_node_or_null("World/ZoneManager")
	var zona_actual: Node = zone_manager.call("obtener_zona_actual") if is_instance_valid(zone_manager) and zone_manager.has_method("obtener_zona_actual") else null
	var jugador := principal.get_node_or_null("Entities/Player") as Node2D
	var entidades := principal.get_node_or_null("Entities") as Node2D
	var camara := principal.get_node_or_null("GameCamera") as Camera2D
	if not is_instance_valid(zona_actual) or not is_instance_valid(jugador) or not is_instance_valid(camara):
		push_warning("FirstPersonExplorationSession: faltan la zona, el jugador o la cámara 2D.")
		return false

	var recurso_escena := load(ruta_escena) as PackedScene
	if not is_instance_valid(recurso_escena):
		push_error("FirstPersonExplorationSession: no se pudo cargar la escena '%s'." % ruta_escena)
		return false
	var nueva_escena := recurso_escena.instantiate() as Node3D
	if not is_instance_valid(nueva_escena):
		push_error("FirstPersonExplorationSession: no se pudo instanciar la escena 3D.")
		return false

	# Validar el contrato de la experiencia antes de ocultar o suspender el mundo
	# actual. Una escena incompleta no debe dejar al jugador sin cámara ni control.
	if not validar_escena_exploracion(nueva_escena):
		push_error(
			"FirstPersonExplorationSession: '%s' debe contener Jugador (Node3D) y Jugador/Camera3D."
			% ruta_escena
		)
		nueva_escena.free()
		return false
	var jugador_3d := nueva_escena.get_node_or_null("Jugador") as Node3D

	_zona = zona_actual
	_jugador = jugador
	_entidades_2d = entidades
	_camara_2d = camara
	_zona_visible_previa = (_zona as CanvasItem).visible if _zona is CanvasItem else true
	_jugador_visible_previo = _jugador.visible
	_camara_2d_habilitada_previa = _camara_2d.enabled
	_estado_jugador = _suspender_subarbol(_jugador)
	if _zona is CanvasItem:
		# Se oculta la zona 2D, pero sus habitantes siguen simulando el reloj y sus rutinas.
		(_zona as CanvasItem).visible = false
	_jugador.visible = false
	if is_instance_valid(_entidades_2d):
		# Los NPC y criaturas 2D se instancian en Main/Entities, fuera de ZoneManager.
		# Ocultar sólo la zona deja esos sprites dibujándose sobre la cámara 3D.
		_entidades_visible_previa = _entidades_2d.visible
		_entidades_2d.visible = false
	_camara_2d.enabled = false

	_input_router = principal.get_node_or_null("Systems/GameplayInputRouter")
	if is_instance_valid(_input_router):
		_router_input_previo = _input_router.is_processing_input()
		_router_unhandled_previo = _input_router.is_processing_unhandled_input()
		_input_router.set_process_input(false)
		_input_router.set_process_unhandled_input(false)

	_interaccion = principal.get_node_or_null("Systems/InteractionSystem")
	if is_instance_valid(_interaccion):
		var activo_variant: Variant = _interaccion.get("_activo")
		_interaccion_activa_previa = bool(activo_variant) if activo_variant != null else true
		if _interaccion.has_method("establecer_activo"):
			_interaccion.call("establecer_activo", false)

	nueva_escena.name = "Exploracion3DActiva"
	principal.add_child(nueva_escena)
	_escena_3d = nueva_escena
	var inventario := principal.get_node_or_null("UI/Inventory")
	var world_items_actual := principal.get_node_or_null("Systems/WorldItems")
	if is_instance_valid(jugador_3d) and jugador_3d.has_method("configurar_contexto_objetos"):
		jugador_3d.call("configurar_contexto_objetos", inventario, _jugador, _jugador.get("visual_controller"), world_items_actual)
	_hud_principal = principal.get_node_or_null("UI/HUD")
	_modo_presentacion_previo = str(_hud_principal.call("obtener_modo_presentacion")) if is_instance_valid(_hud_principal) and _hud_principal.has_method("obtener_modo_presentacion") else ""
	if is_instance_valid(_hud_principal) and _hud_principal.has_method("establecer_modo_presentacion"):
		_hud_principal.call("establecer_modo_presentacion", "3d_normal")
	_activa = true
	_volver_menu_historia = volver_a_historias
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.notification_pushed.emit("%s · WASD moverse · Espacio saltar · Shift dash · V interactuar / mantener Ctrl + W/S escalar · F10 regresar." % nombre_experiencia)
	return true


func _process(_delta: float) -> void:
	if not _activa or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	# Solo hace falta consultar modales mientras la cámara está capturada.
	# Una vez visible, evitar recorrer el grupo modal_ui cada frame reduce trabajo
	# durante inventarios y diálogos sin cambiar la respuesta de entrada.
	if _hay_interfaz_abierta():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not _activa or get_tree().paused or _hay_interfaz_abierta():
		return
	if event is InputEventKey:
		var tecla := event as InputEventKey
		if tecla.pressed and not tecla.echo and tecla.keycode == KEY_F10:
			get_viewport().set_input_as_handled()
			salir()


func _hay_interfaz_abierta() -> bool:
	if get_tree().paused:
		return true
	var principal := get_parent()
	if is_instance_valid(principal):
		var inventario := principal.get_node_or_null("UI/Inventory")
		if is_instance_valid(inventario) and bool(inventario.get("_abierto")):
			return true
		var pausa := principal.get_node_or_null("UI/PauseMenu")
		if is_instance_valid(pausa) and bool(pausa.get("abierto")):
			return true
	for modal in get_tree().get_nodes_in_group("modal_ui"):
		if is_instance_valid(modal) and (not modal is CanvasItem or (modal as CanvasItem).is_visible_in_tree()):
			return true
	return false


## Cierra la sesión desde el panel Admin sin redirigir al hub narrativo.
func salir_para_viaje_admin() -> void:
	_volver_menu_historia = false
	await salir()


func salir() -> void:
	if not _activa:
		return
	_activa = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_escena_3d):
		_escena_3d.queue_free()
		await _escena_3d.tree_exited
	_escena_3d = null

	_restaurar_subarbol(_estado_jugador)
	_estado_jugador.clear()
	if is_instance_valid(_zona) and _zona is CanvasItem:
		(_zona as CanvasItem).visible = _zona_visible_previa
	if is_instance_valid(_jugador):
		_jugador.visible = _jugador_visible_previo
	if is_instance_valid(_entidades_2d):
		_entidades_2d.visible = _entidades_visible_previa
	if is_instance_valid(_camara_2d):
		_camara_2d.enabled = _camara_2d_habilitada_previa
		if _camara_2d_habilitada_previa:
			_camara_2d.make_current()
	if is_instance_valid(_interaccion) and _interaccion.has_method("establecer_activo"):
		_interaccion.call("establecer_activo", _interaccion_activa_previa)
	if is_instance_valid(_input_router):
		_input_router.set_process_input(_router_input_previo)
		_input_router.set_process_unhandled_input(_router_unhandled_previo)

	if is_instance_valid(_hud_principal) and _hud_principal.has_method("establecer_modo_presentacion"):
		_hud_principal.call("establecer_modo_presentacion", _modo_presentacion_previo)
	_hud_principal = null
	_modo_presentacion_previo = ""
	_zona = null
	_jugador = null
	_entidades_2d = null
	_camara_2d = null
	_interaccion = null
	_input_router = null
	Events.notification_pushed.emit("Has regresado al lugar desde el que entraste.")
	var volver_a_historias := _volver_menu_historia
	_volver_menu_historia = false
	sesion_finalizada.emit(self, volver_a_historias)
	if volver_a_historias:
		call_deferred("_volver_al_hub_historia")
	else:
		# ZoneManager libera su referencia al recibir la señal. Liberar también
		# el nodo evita bloquear futuras entradas a otras experiencias 3D.
		call_deferred("queue_free")


func _volver_al_hub_historia() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		var error := get_tree().change_scene_to_file("res://scenes/story/story_hub.tscn")
		if error != OK:
			push_error("Historia: no se pudo regresar al menú de Historias. Error: %s" % error)
			queue_free()


func _suspender_subarbol(raiz: Node) -> Array[Dictionary]:
	var estados: Array[Dictionary] = []
	if not is_instance_valid(raiz):
		return estados
	_registrar_y_suspender(raiz, estados)
	return estados


func _registrar_y_suspender(nodo: Node, estados: Array[Dictionary]) -> void:
	estados.append({
		"nodo": nodo,
		"process": nodo.is_processing(),
		"physics": nodo.is_physics_processing(),
		"input": nodo.is_processing_input(),
		"unhandled": nodo.is_processing_unhandled_input()
	})
	nodo.set_process(false)
	nodo.set_physics_process(false)
	nodo.set_process_input(false)
	nodo.set_process_unhandled_input(false)
	for hijo in nodo.get_children():
		_registrar_y_suspender(hijo, estados)


func _restaurar_subarbol(estados: Array[Dictionary]) -> void:
	for estado in estados:
		var nodo_variant: Variant = estado.get("nodo")
		if not is_instance_valid(nodo_variant) or not nodo_variant is Node:
			continue
		var nodo := nodo_variant as Node
		nodo.set_process(bool(estado.get("process", false)))
		nodo.set_physics_process(bool(estado.get("physics", false)))
		nodo.set_process_input(bool(estado.get("input", false)))
		nodo.set_process_unhandled_input(bool(estado.get("unhandled", false)))
