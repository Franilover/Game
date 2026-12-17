extends Entity
class_name Player

const INPUT_CONTROLLER_SCRIPT = preload("res://scripts/gameplay/player/player_input_controller.gd")
const PLAYER_MOVEMENT_PHYSICS_CONTROLLER_SCRIPT = preload("res://scripts/gameplay/player/player_movement_physics_controller.gd")
const SHARED_ASSET_LIBRARY: Script = preload("res://scripts/shared/assets/shared_asset_library.gd")
const SHIELD_TEXTURE: Texture2D = preload("res://assets/art/items/Escudo.png")
const PLAYER_DYNAMIC_SHADOW_SCRIPT: Script = preload("res://scripts/characters/player_dynamic_shadow.gd")


signal stamina_changed(current: float, maximum: float)
signal fisiologia_changed(vida_eterium_compartidos: bool)
signal configuracion_eterium_lista


@export_category("Movimiento")
@export var move_speed: float = 90.0
@export_range(100.0, 2400.0, 50.0) var move_acceleration: float = 900.0
@export_range(100.0, 3000.0, 50.0) var move_braking: float = 1400.0
@export var run_multiplier: float = 1.5


@export_category("Stamina")
@export var max_stamina: float = 1.0
@export var stamina_regeneration: float = 0.0
@export var stamina_regeneration_delay: float = 0.0


@export_category("Eterium")
## Las reglas de Eterium vienen de Supabase.
## Estos valores no son balance local: solo reflejan el estado cargado.


@export_category("Salto")
@export var jump_distance: float = 28.0
@export var jump_duration: float = 0.28
@export var jump_cooldown: float = 0.55
@export var jump_stamina_cost: float = 0.0


@export_category("Agarre de pared")
@export var wall_climb_speed: float = 48.0
@export var wall_jump_speed: float = 210.0
@export var wall_jump_duration: float = 0.24
@export var wall_grab_probe_distance: float = 9.0


@export_category("Dash")
@export var dash_distance: float = 64.0
@export var dash_duration: float = 0.12
@export var dash_cooldown: float = 0.8
@export var dash_stamina_cost: float = 1.0


@export_category("Correr")
@export var run_stamina_cost: float = 0.0


enum State {
	IDLE,
	WALK,
	RUN,
	JUMP,
	DASH
}


var state: State = State.IDLE
var facing: Vector2 = Vector2.DOWN


var stamina: float = 0.0
var stamina_controller := PlayerStaminaController.new()
var eterium_runtime := PlayerEteriumRuntime.new()
var eterium := PlayerEteriumCoordinator.new()
var input_gate := GameplayInputGate.new()
var exploration_controller := PlayerExplorationController.new()
var locomotion := PlayerLocomotionCoordinator.new()
var movement_controller := PlayerMovementController.new()
var action_controller := PlayerActionController.new()
var visual_controller := PlayerVisualController.new()
var input_controller = INPUT_CONTROLLER_SCRIPT.new()
var physics_movement_controller: RefCounted = PLAYER_MOVEMENT_PHYSICS_CONTROLLER_SCRIPT.new()

var _world_context_ref: WorldContext = null
var _game_state_ref: GameStateService = null
var _auth_ref: Node = null
var _inventory_ref: GarliaInventory = null
var _exploration_check_timer: float = 0.0
var _muerte_visual_procesada: bool = false
var _eterium_runtime_resuelto: bool = false
var _eterium_especie_resuelta: bool = false
var _configuracion_eterium_notificada: bool = false
var _death_tween: Tween = null
var _terrain_query_timer: float = 0.0
var _terrain_speed_multiplier: float = 1.0
var _terrain_visual_ref: Node = null
var _temporizador_pisadas: float = 0.0
var _lado_pisada: float = 1.0
var _wall_grabbed: bool = false
var _wall_normal: Vector2 = Vector2.ZERO
var _wall_jump_remaining: float = 0.0
var _wall_jump_total: float = 0.0
var _wall_jump_start_position: Vector2 = Vector2.ZERO
var _shield_guard_active: bool = false
var _shield_visual: Sprite2D = null
var _shield_tween: Tween = null
var _totem_scan_timer: float = 0.0
var _totem_target_cooldowns: Dictionary = {}
var _dash_visual_timer: float = 0.0

const WATER_SPEED_MULTIPLIER: float = 0.58
const WATER_ZONES: Array[int] = [4, 5, 6]




var _action_direction: Vector2 = Vector2.DOWN
var _movement_input_direction: Vector2 = Vector2.ZERO
var _base_visual_position: Vector2 = Vector2.ZERO
var _base_visual_scale: Vector2 = Vector2.ONE
var personaje_nombre: String = ""
var personaje_genero: String = ""
var personaje_especie: Dictionary = {}
var personaje_skin: String = ""
var personaje_apariencia: Dictionary = {}

# El cliente solo envía intención de movimiento; el servidor mueve al jugador remoto.
var _red_servidor_controlado: bool = false
var _red_direccion: Vector2 = Vector2.ZERO
var _red_correr: bool = false
var _red_dash_pendiente: bool = false
var _red_salto_pendiente: bool = false
var _red_eterium_sprint: bool = false
var _apariencia_red_aplicada: bool = false


@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var visual: Node2D = $Visual

@onready var facing_marker: ColorRect = $Visual/FacingMarker

var _debug_performance_node: Node = null

func configurar_dependencias(
	inventory: GarliaInventory = null,
	world_context: WorldContext = null,
	ium_manager: IUMManager = null,
	entity_manager: WorldEntityManager = null,
	supabase_client: GarliaSupabaseClient = null,
	game_state: GameStateService = null
) -> void:
	_inventory_ref = inventory
	_world_context_ref = world_context
	_ium_manager_ref = ium_manager
	_entity_manager_ref = entity_manager
	_supabase_client_ref = supabase_client
	_game_state_ref = game_state
	_aplicar_configuracion_personaje()
	_configurar_eterium_desde_supabase()
	_configurar_especie_eterium_game_desde_supabase()
	_actualizar_disponibilidad_restauracion_eterium()
	var dones_system := get_node_or_null("/root/DonesSystem")
	if is_instance_valid(dones_system):
		dones_system.call_deferred("configurar_jugador", self)


func get_jugador_id() -> String:
	if GarliaAuth != null and GarliaAuth.has_method("obtener_user_id"):
		return str(GarliaAuth.obtener_user_id())

	return ""


func _ready() -> void:
	super._ready()

	add_to_group("player")

	add_child(input_gate)
	if physics_movement_controller == null or not is_instance_valid(physics_movement_controller):
		physics_movement_controller = PLAYER_MOVEMENT_PHYSICS_CONTROLLER_SCRIPT.new()
	eterium.configurar(eterium_runtime, stamina_controller)
	eterium.configurar_vital(vital_state)
	if not eterium_runtime.mana_changed.is_connected(_al_cambio_mana_runtime):
		eterium_runtime.mana_changed.connect(_al_cambio_mana_runtime)
	exploration_controller.terreno_descubierto.connect(_al_terreno_descubierto)
	locomotion.configurar(movement_controller, action_controller, stamina_controller)
	if not stamina_controller.stamina_changed.is_connected(_al_cambio_stamina):
		stamina_controller.stamina_changed.connect(_al_cambio_stamina)
	stamina_controller.configurar(max_stamina)
	stamina_controller.establecer_regeneracion(stamina_regeneration, stamina_regeneration_delay)

	_base_visual_position = visual.position
	_base_visual_scale = visual.scale
	visual_controller.configurar(visual, facing_marker, anim)
	_crear_visual_escudo()
	_crear_sombra_dinamica()

	_aplicar_configuracion_personaje()
	_update_dir_marker()
	_update_visual()

	stamina_changed.emit(
		stamina,
		max_stamina
	)


func _process(delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	_procesar_frame(delta)
	_registrar_medicion_rendimiento("Player/Process", inicio_usec)


func _procesar_frame(delta: float) -> void:
	if not is_alive or _muerte_visual_procesada:
		return
	if not is_instance_valid(visual_controller):
		return
	visual_controller.actualizar_animacion_frontal(delta, state, facing)
	visual_controller.actualizar_movimiento_secundario(
		delta,
		velocity,
		state,
		_base_visual_position,
		_base_visual_scale
	)



func _crear_sombra_dinamica() -> void:
	if get_node_or_null("DynamicShadow") != null:
		return
	var sombra := PLAYER_DYNAMIC_SHADOW_SCRIPT.new() as Node2D
	sombra.name = "DynamicShadow"
	sombra.z_as_relative = true
	sombra.z_index = -2
	add_child(sombra)


func _procesar_curacion_eterium(delta: float) -> void:
	var resultado := eterium.calcular_curacion(delta)
	if resultado.is_empty():
		return

	var curacion := int(resultado.get("curacion", 0))
	var costo := int(resultado.get("costo_eterium", 0))
	if not eterium.aplicar_curacion(curacion, costo):
		return

	# La curación automática sólo se permite con vida y Eterium separados.
	# El gasto emite mana_changed; sincronizamos también la salud modificada.
	_sync_desde_vital()
	health_changed.emit(health, max_health)


func _actualizar_recuperacion_eterium(delta: float) -> void:
	# El runtime emite mana_changed; el adaptador sincroniza Player y HUD.
	eterium.actualizar_recuperacion(delta, true)


func _obtener_input_controller():
	# Recuperación defensiva: el controlador debe existir incluso si una escena,
	# herramienta o extensión externa limpió la referencia durante la partida.
	if input_controller == null or not is_instance_valid(input_controller):
		input_controller = INPUT_CONTROLLER_SCRIPT.new()
	return input_controller


func aplicar_identidad_red(
	nombre: String,
	genero: String,
	apariencia: Dictionary,
	especie: Dictionary = {}
) -> void:
	var nombre_limpio := nombre.strip_edges().left(24)
	if not nombre_limpio.is_empty():
		personaje_nombre = nombre_limpio
	personaje_genero = genero.strip_edges().left(32)
	if not especie.is_empty():
		personaje_especie = especie.duplicate(true)
		if is_instance_valid(_supabase_client_ref) and _supabase_client_ref.has_method("tiene_especie_eterium_game"):
			if _supabase_client_ref.tiene_especie_eterium_game():
				_aplicar_especie_eterium_game(_supabase_client_ref.obtener_especie_eterium_game())
	var capas := apariencia.duplicate(true)
	var cambio := capas != personaje_apariencia
	personaje_apariencia = capas
	if is_instance_valid(visual) and (cambio or not _apariencia_red_aplicada):
		visual_controller.aplicar_apariencia(personaje_apariencia, personaje_skin)
		_apariencia_red_aplicada = true


func configurar_equipo_visual(izquierda: Dictionary, derecha: Dictionary) -> void:
	visual_controller.configurar_equipo_visual(izquierda, derecha)


func configurar_armadura_visual(equipamiento: Dictionary) -> void:
	visual_controller.configurar_armadura_visual(equipamiento)


func configurar_apariencia_visual(apariencia: Dictionary) -> void:
	personaje_apariencia = apariencia.duplicate(true)
	_apariencia_red_aplicada = true
	visual_controller.aplicar_apariencia(personaje_apariencia, personaje_skin)


func aplicar_runtime_eterium_red(datos_runtime: Dictionary, reglas_especies: Array) -> void:
	var reglas_variant: Variant = datos_runtime.get("reglas", {})
	var organismos_variant: Variant = datos_runtime.get("organismos", [])
	if reglas_variant is Dictionary and organismos_variant is Array:
		eterium.aplicar_runtime(reglas_variant as Dictionary, organismos_variant as Array)
		_sync_vital_desde_eterium()
	if not reglas_especies.is_empty():
		_aplicar_especie_eterium_game(reglas_especies)


func configurar_control_remoto_servidor() -> void:
	_red_servidor_controlado = true
	_red_direccion = Vector2.ZERO
	_red_correr = false
	_red_dash_pendiente = false
	_red_salto_pendiente = false
	_red_eterium_sprint = false


func establecer_input_red(direccion: Vector2, correr: bool, dash: bool = false, sprint_eterium: bool = false, salto: bool = false, _curar_eterium: bool = false) -> void:
	if not _red_servidor_controlado:
		return
	_red_direccion = direccion.limit_length(1.0)
	_red_correr = correr
	_red_dash_pendiente = _red_dash_pendiente or dash
	_red_salto_pendiente = _red_salto_pendiente or salto
	_red_eterium_sprint = sprint_eterium


func _procesar_movimiento_red(delta: float) -> void:
	_actualizar_recuperacion_eterium(delta)
	_actualizar_multiplicador_terreno(delta)
	stamina_controller.actualizar(delta, true)
	locomotion.actualizar_cooldowns(delta)
	locomotion.avanzar_accion(delta)
	var direccion := _red_direccion.limit_length(1.0)
	_movement_input_direction = direccion
	if locomotion.actualizar_facing(direccion):
		facing = locomotion.obtener_facing()
		_update_dir_marker()
		_update_visual()

	if state == State.JUMP:
		_procesar_jump(delta)
		return
	if state == State.DASH:
		_procesar_dash(delta)
		return
	if _red_salto_pendiente:
		_red_salto_pendiente = false
		if _puede_hacer_jump():
			_iniciar_jump()
			if state == State.JUMP:
				_procesar_jump(delta)
				return
	if _red_dash_pendiente:
		_red_dash_pendiente = false
		if _puede_hacer_dash():
			_iniciar_dash()
			if state == State.DASH:
				_procesar_dash(delta)
				return

	_procesar_movimiento_normal_con_intencion(
		direccion,
		_red_correr,
		_red_eterium_sprint,
		delta
	)


func _physics_process(delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	physics_frame(delta)
	_registrar_medicion_rendimiento("Player/Physics", inicio_usec)


func physics_frame(delta: float) -> void:
	if _red_servidor_controlado:
		if not is_alive:
			velocity = Vector2.ZERO
			return
		_procesar_movimiento_red(delta)
		return

	if GarliaWorldNetwork.controla_jugador_local(self):
		# El autoload de red envía input incluso durante la animación de muerte;
		# así el cliente puede recibir una reaparición sin depender de este proceso.
		velocity = Vector2.ZERO
		return

	if not is_alive:
		velocity = Vector2.ZERO
		return

	# La recuperación pasiva ocurre continuamente mientras el personaje vive.
	_actualizar_recuperacion_eterium(delta)
	_actualizar_multiplicador_terreno(delta)
	stamina_controller.actualizar(delta, true)
	locomotion.actualizar_cooldowns(delta)
	_exploration_check_timer -= delta
	if _exploration_check_timer <= 0.0:
		_exploration_check_timer = 0.08
		_registrar_terreno_explorado()

	# Si una interfaz está bloqueando el gameplay,
	# no procesamos ningún input del jugador.
	if _esta_bloqueado_por_interfaz():
		_movement_input_direction = Vector2.ZERO
		velocity = Vector2.ZERO
		if state != State.IDLE:
			state = State.IDLE
			locomotion.reiniciar()
			_update_visual()
		return

	_actualizar_guardia_escudo()
	_actualizar_aura_totem_proteccion(delta)

	# El agarre y el salto de pared tienen prioridad sobre la locomoción normal.
	if _wall_jump_remaining > 0.0:
		_procesar_salto_pared(delta)
		return
	if _wall_grabbed and _procesar_agarre_pared(delta):
		return

	# El coordinador administra la ventana temporal de la acción.
	locomotion.avanzar_accion(delta)

	if state == State.JUMP:
		_procesar_jump(delta)
		return

	if state == State.DASH:
		_procesar_dash(delta)
		return

	# Capturar una sola instantánea de controles para este tick físico.
	var controlador_entrada = _obtener_input_controller()
	var entrada: Dictionary = controlador_entrada.capturar()

	# Sobre el barco la locomoción es de navegación: no se puede saltar
	# ni hacer dash fuera de la cubierta.
	var navegando_marino := _esta_en_bioma_marino()
	if not navegando_marino and bool(entrada.get("jump_just_pressed", false)) and _puede_hacer_jump():
		_iniciar_jump()
		if state == State.JUMP:
			_procesar_jump(delta)
			return

	# Shift conserva el dash en tierra; en el mar el barco responde al rumbo.
	if not navegando_marino and bool(entrada.get("dash_just_pressed", false)) and _puede_hacer_dash():
		_iniciar_dash()
		return

	var run_pressed := bool(entrada.get("run_pressed", false))

	# Movimiento normal.
	var direction: Vector2 = entrada.get("direction", Vector2.ZERO)
	_movement_input_direction = direction

	_procesar_movimiento_normal_con_intencion(
		direction,
		run_pressed,
		bool(entrada.get("eterium_sprint_pressed", false)),
		delta
	)


## Resuelve la misma intención de movimiento para jugador local y remoto.
## La adquisición de input y las reglas de exploración siguen siendo responsabilidad
## de cada ruta; velocidad, sprint y ejecución normal comparten una sola política.
func _esta_en_bioma_marino() -> bool:
	return get_tree().get_first_node_in_group("marine_expedition") != null



func _procesar_movimiento_normal_con_intencion(
	direccion: Vector2,
	correr_solicitado: bool,
	sprint_eterium_solicitado: bool,
	delta: float
) -> void:
	_movement_input_direction = direccion
	var eterium_sprint := (
		sprint_eterium_solicitado
		and direccion != Vector2.ZERO
		and eterium.procesar_carrera(delta)
	)
	var esta_corriendo := (
		correr_solicitado
		and direccion != Vector2.ZERO
		and not eterium_sprint
	)
	var multiplicador_velocidad := movement_controller.calcular_multiplicador_velocidad(
		run_multiplier,
		esta_corriendo,
		eterium_sprint,
		eterium.multiplicador_carrera()
	)
	_aplicar_movimiento_normal(
		direccion,
		multiplicador_velocidad,
		esta_corriendo or eterium_sprint,
		delta
	)


func _aplicar_movimiento_normal(
	direccion: Vector2,
	multiplicador_velocidad: float,
	estado_corriendo: bool,
	delta: float
) -> void:
	var velocidad_objetivo := _calcular_movimiento_normal(
		direccion,
		multiplicador_velocidad,
		estado_corriendo
	)
	var aceleracion := move_acceleration if direccion.length_squared() > 0.01 else move_braking
	var velocidad := PlayerMovementController.calcular_velocidad_progresiva(
		velocity,
		velocidad_objetivo,
		aceleracion,
		delta
	)
	# Recuperar el adaptador físico si una escena o extensión limpió su referencia.
	if physics_movement_controller == null or not is_instance_valid(physics_movement_controller):
		physics_movement_controller = PLAYER_MOVEMENT_PHYSICS_CONTROLLER_SCRIPT.new()
	if physics_movement_controller == null:
		velocity = velocidad
		move_and_slide()
	else:
		physics_movement_controller.establecer_velocidad(self, velocidad)
		physics_movement_controller.aplicar_desplazamiento(self)
	_actualizar_pisadas(delta, direccion)
	_detectar_agarre_pared()
	if direccion == Vector2.ZERO and state == State.IDLE:
		_procesar_curacion_eterium(delta)
	_sincronizar_estado_movimiento()


func _calcular_movimiento_normal(
	direccion: Vector2,
	multiplicador_velocidad: float,
	estado_corriendo: bool
) -> Vector2:
	var velocidad := locomotion.calcular_movimiento(
		direccion,
		move_speed,
		multiplicador_velocidad * _terrain_speed_multiplier,
		estado_corriendo
	)
	# No sobrescribir el facing visual cuando el input está en reposo:
	# el controlador puede haberse reiniciado durante una pausa/interfaz.
	if direccion.length_squared() > 0.01:
		var nuevo_facing := locomotion.obtener_facing()
		if not facing.is_equal_approx(nuevo_facing):
			facing = nuevo_facing
			_update_dir_marker()
			_update_visual()
	return velocidad


## Descarta referencias a renderers de zonas anteriores al viajar.
func invalidar_cache_terreno() -> void:
	_terrain_visual_ref = null
	_terrain_query_timer = 0.0


func _actualizar_multiplicador_terreno(delta: float) -> void:
	_terrain_query_timer -= delta
	if _terrain_query_timer > 0.0:
		return
	_terrain_query_timer = 0.08

	var zona := -1
	if is_instance_valid(_terrain_visual_ref) and _terrain_visual_ref.is_inside_tree() and _terrain_visual_ref.has_method("obtener_zona_en_posicion"):
		zona = int(_terrain_visual_ref.call("obtener_zona_en_posicion", global_position))
	else:
		_terrain_visual_ref = null

	# Puede haber más de un renderer activo al cambiar de zona. Elegir el que
	# realmente contiene la celda evita consultar un mapa anterior o inactivo.
	if zona < 0:
		for renderer_variant in get_tree().get_nodes_in_group("world_terrain_visual"):
			if not is_instance_valid(renderer_variant) or not renderer_variant.has_method("obtener_zona_en_posicion"):
				continue
			var zona_candidata := int(renderer_variant.call("obtener_zona_en_posicion", global_position))
			if zona_candidata >= 0:
				_terrain_visual_ref = renderer_variant
				zona = zona_candidata
				break

	if zona < 0 and is_instance_valid(_world_context_ref) and _world_context_ref.tiene_mundo_activo():
		var tile := _world_context_ref.get_tile_at(global_position)
		zona = _world_context_ref.get_zona_at(tile)

	_terrain_speed_multiplier = WATER_SPEED_MULTIPLIER if WATER_ZONES.has(zona) else 1.0


func _actualizar_pisadas(delta: float, direccion: Vector2) -> void:
	if direccion.length_squared() <= 0.01 or velocity.length() < 8.0 or state == State.JUMP or state == State.DASH:
		_temporizador_pisadas = 0.0
		return
	_temporizador_pisadas += delta
	var intervalo := 0.30 if velocity.length() >= move_speed * 1.2 else 0.42
	if _temporizador_pisadas < intervalo:
		return
	_temporizador_pisadas = fmod(_temporizador_pisadas, intervalo)

	var zona := -1
	if is_instance_valid(_terrain_visual_ref) and _terrain_visual_ref.is_inside_tree() and _terrain_visual_ref.has_method("obtener_zona_en_posicion"):
		zona = int(_terrain_visual_ref.call("obtener_zona_en_posicion", global_position))
	else:
		_terrain_visual_ref = null
	if zona < 0:
		for renderer_variant in get_tree().get_nodes_in_group("world_terrain_visual"):
			if not is_instance_valid(renderer_variant) or not renderer_variant.has_method("obtener_zona_en_posicion"):
				continue
			var candidata := int(renderer_variant.call("obtener_zona_en_posicion", global_position))
			if candidata >= 0:
				_terrain_visual_ref = renderer_variant
				zona = candidata
				break

	# Las capas con shader de huellas son Pradera, Tierra y Bosque.
	# Otros biomas conservan sus materiales y no reciben marcas artificiales.
	if zona not in [0, 1, 8]:
		return
	if not is_instance_valid(_terrain_visual_ref) or not _terrain_visual_ref.has_method("registrar_pisada"):
		return
	_terrain_visual_ref.call("registrar_pisada", global_position + Vector2(0.0, 3.0), facing, _lado_pisada)
	_lado_pisada *= -1.0


func _sincronizar_estado_movimiento() -> void:
	var nuevo_estado := State.IDLE
	match locomotion.obtener_estado_movimiento():
		PlayerMovementController.State.WALK:
			nuevo_estado = State.WALK
		PlayerMovementController.State.RUN:
			nuevo_estado = State.RUN

	if nuevo_estado == state:
		return
	state = nuevo_estado
	_update_visual()


func obtener_direccion_movimiento() -> Vector2:
	return _movement_input_direction


func _registrar_terreno_explorado() -> void:
	if not is_instance_valid(_world_context_ref):
		return
	if not _world_context_ref.tiene_mundo_activo():
		return
	exploration_controller.revisar(global_position, _world_context_ref)

func _al_terreno_descubierto(tile: Vector2i, descubrimiento: Dictionary) -> void:
	if _game_state_ref == null:
		return
	_game_state_ref.registrar_terreno_explorado(tile)
	var bioma: Variant = descubrimiento.get("bioma", {})
	var ecosistema: Variant = descubrimiento.get("ecosistema", {})
	var habitats: Variant = descubrimiento.get("habitats", [])
	if bioma is Dictionary and ecosistema is Dictionary:
		_game_state_ref.registrar_descubrimiento_mundo(
			bioma as Dictionary,
			ecosistema as Dictionary,
			habitats as Array if habitats is Array else [],
			[],
			tile
		)


func _esta_bloqueado_por_interfaz() -> bool:
	return input_gate.esta_bloqueado()


func _gastar_stamina(cantidad: float) -> bool:
	return stamina_controller.gastar(cantidad)

func _tiene_stamina(cantidad: float) -> bool:
	return stamina_controller.tiene(cantidad)


func restaurar_stamina(cantidad: float) -> bool:
	return stamina_controller.restaurar(cantidad)

## Punto de entrada para sentarse en un banco, descansar o dormir.
func recuperar_cargas_por_descanso() -> void:
	stamina_controller.reiniciar()

func restaurar_eterium(cantidad: float) -> bool:
	return eterium.restaurar(roundi(cantidad))

func _al_cambio_stamina(current: float, maximum: float) -> void:
	stamina = current
	stamina_changed.emit(current, maximum)


func _al_cambio_mana_runtime(_actual: int, _maximo: int) -> void:
	# El runtime modifica VitalState directamente; mantener sincronizadas las
	# propiedades públicas de Entity y avisar al HUD en cada cambio real.
	_sync_desde_vital()
	mana_changed.emit(mana, max_mana)
	if eterium.vida_eterium_compartidos():
		health_changed.emit(health, max_health)
		if not is_alive:
			_die()
			_morir_jugador()


# ============================================================
# ETERIUM
# ============================================================

func _configurar_especie_eterium_game_desde_supabase() -> void:
	if _supabase_client_ref == null or _supabase_especie_configurada:
		return
	_supabase_especie_configurada = true
	if not _supabase_client_ref.especie_eterium_game_cargado.is_connected(_al_especie_eterium_game_cargado):
		_supabase_client_ref.especie_eterium_game_cargado.connect(_al_especie_eterium_game_cargado)
	if personaje_especie.is_empty() or str(personaje_especie.get("id", "")).strip_edges().is_empty():
		_eterium_especie_resuelta = true
		eterium.marcar_especie_configuracion_resuelta()
	elif _supabase_client_ref.especie_eterium_game_esta_cargado():
		_aplicar_especie_eterium_game(_supabase_client_ref.obtener_especie_eterium_game())
		_eterium_especie_resuelta = true
		eterium.marcar_especie_configuracion_resuelta()


	
func _al_especie_eterium_game_cargado(reglas: Array) -> void:
	_aplicar_especie_eterium_game(reglas)
	_eterium_especie_resuelta = true
	eterium.marcar_especie_configuracion_resuelta()
	_actualizar_disponibilidad_restauracion_eterium()


func _configurar_eterium_desde_supabase() -> void:
	if _supabase_client_ref == null or _supabase_runtime_configurado:
		return
	_supabase_runtime_configurado = true
	if not _supabase_client_ref.eterium_runtime_cargado.is_connected(
		_al_eterium_runtime_cargado
	):
		_supabase_client_ref.eterium_runtime_cargado.connect(
			_al_eterium_runtime_cargado
		)

	if _supabase_client_ref.tiene_eterium_runtime():
		_aplicar_eterium_runtime(
			_supabase_client_ref.obtener_eterium_reglas(),
			_supabase_client_ref.obtener_eterium_organismos()
		)
	else:
		_supabase_client_ref.cargar_eterium_runtime()


func _al_eterium_runtime_cargado(
	datos: Dictionary
) -> void:
	var reglas_variant: Variant = datos.get(
		"reglas",
		{}
	)
	var organismos_variant: Variant = datos.get(
		"organismos",
		[]
	)

	if not reglas_variant is Dictionary:
		return

	if not organismos_variant is Array:
		return

	_aplicar_eterium_runtime(
		reglas_variant as Dictionary,
		organismos_variant as Array
	)


func _aplicar_eterium_runtime(reglas: Dictionary, organismos: Array) -> void:
	eterium.aplicar_runtime(reglas, organismos)
	_eterium_runtime_resuelto = eterium.esta_listo()
	# Si las reglas de especie llegaron primero, el runtime general acaba de
	# establecer sus máximos globales. Reaplicar especie fija la capacidad final.
	if (
		_eterium_runtime_resuelto
		and _eterium_especie_resuelta
		and not _configuracion_eterium_notificada
		and _supabase_client_ref != null
	):
		_aplicar_especie_eterium_game(_supabase_client_ref.obtener_especie_eterium_game())
	_sync_vital_desde_eterium()
	_actualizar_disponibilidad_restauracion_eterium()


func _aplicar_especie_eterium_game(reglas: Array) -> void:
	var especie_id := str(personaje_especie.get("id", "")).strip_edges()
	if especie_id.is_empty():
		return

	for regla_variant in reglas:
		if not regla_variant is Dictionary:
			continue
		var regla := regla_variant as Dictionary
		var padre_variant: Variant = regla.get("especie_eterium_v1", {})
		if not padre_variant is Dictionary:
			continue
		var padre := padre_variant as Dictionary
		if str(padre.get("especie_id", "")) != especie_id:
			continue

		if eterium.aplicar_especie(regla, especie_id):
			_sync_vital_desde_eterium()
			fisiologia_changed.emit(eterium.vida_eterium_compartidos())
		return


func esta_listo_para_restaurar_estado() -> bool:
	return eterium.esta_listo_para_restaurar()


func _actualizar_disponibilidad_restauracion_eterium() -> void:
	if _configuracion_eterium_notificada or not _eterium_runtime_resuelto or not _eterium_especie_resuelta:
		return
	_configuracion_eterium_notificada = true
	configuracion_eterium_lista.emit()


func _eterium_vida_compartida() -> bool:
	return eterium.vida_eterium_compartidos()


func absorber_eterium_de_criatura(criatura: Node) -> int:
	if not eterium.esta_listo():
		return 0
	if criatura == null or not is_instance_valid(criatura):
		return 0
	if not criatura is Creature:
		return 0
	if criatura.has_meta("eterium_absorbido"):
		return 0

	var datos_variant: Variant = (criatura as Creature).get_datos()
	if not datos_variant is Dictionary:
		return 0

	var cantidad := eterium.calcular_absorcion(datos_variant as Dictionary)
	criatura.set_meta("eterium_absorbido", true)

	if cantidad <= 0:
		return 0

	var absorbido := eterium.absorber(cantidad)
	if absorbido <= 0:
		return 0

	# La señal del runtime ya actualizó las propiedades públicas y la HUD.
	return absorbido

# ============================================================
# JUMP
# ============================================================

func _puede_hacer_jump() -> bool:
	return locomotion.puede_saltar(jump_stamina_cost)


func _iniciar_jump() -> void:
	if not locomotion.iniciar_salto(_obtener_direccion_accion(), jump_duration, jump_cooldown, jump_stamina_cost):
		return
	_action_direction = locomotion.obtener_direccion_accion(_obtener_direccion_accion())
	facing = _action_direction
	_update_dir_marker()
	state = State.JUMP
	_update_visual()


func _procesar_jump(delta: float) -> void:
	var duracion := maxf(jump_duration, 0.001)
	var progreso := locomotion.obtener_progreso_salto(duracion)
	var velocidad := locomotion.obtener_velocidad_accion(duracion, jump_distance)
	physics_movement_controller.establecer_velocidad(self, _action_direction * velocidad * _terrain_speed_multiplier)
	physics_movement_controller.aplicar_desplazamiento(self)
	var curva_salto := sin(progreso * PI)
	var altura := curva_salto * 16.0
	visual.position = _base_visual_position + Vector2(0.0, -altura)
	# El proyecto no depende de clips jump_* vacíos en AnimationPlayer:
	# la elevación y el estiramiento se dibujan directamente en el sprite.
	visual.scale = _base_visual_scale * Vector2(
		1.0 - curva_salto * 0.07,
		1.0 + curva_salto * 0.10
	)
	if not locomotion.procesando_salto():
		facing = _action_direction
		locomotion.actualizar_facing(_action_direction)
		velocity = Vector2.ZERO
		visual.position = _base_visual_position
		visual.scale = _base_visual_scale
		visual_controller.registrar_aterrizaje()
		state = State.IDLE
		_update_visual()


# ============================================================
# AGARRE Y SALTO DE PARED
# ============================================================

func _ctrl_mantenido() -> bool:
	return Input.is_key_pressed(KEY_CTRL)


func _detectar_agarre_pared() -> void:
	if _red_servidor_controlado or _wall_grabbed or not _ctrl_mantenido():
		return

	# TileMapDual dibuja el terreno mediante capas Display, pero la colisión
	# pertenece al TileMapLayer fuente. No dependemos exclusivamente de
	# get_slide_collision(): consultamos también el espacio físico para detectar
	# los bordes de las celdas aunque el movimiento haya rozado una unión.
	var normal := _buscar_normal_pared()
	if normal.length_squared() < 0.5:
		for indice in range(get_slide_collision_count()):
			var colision := get_slide_collision(indice)
			if colision == null:
				continue
			if _es_superficie_unidireccional(colision.get_collider(), colision.get_position(), colision.get_normal()):
				continue
			var normal_colision := colision.get_normal()
			if absf(normal_colision.x) >= 0.72:
				normal = normal_colision.normalized()
				break

	if normal.length_squared() < 0.5:
		return
	_wall_normal = normal
	_wall_grabbed = true
	velocity = Vector2.ZERO


func _buscar_normal_pared() -> Vector2:
	if not is_inside_tree() or get_world_2d() == null:
		return Vector2.ZERO

	var espacio := get_world_2d().direct_space_state
	var exclusion: Array[RID] = [get_rid()]
	var offsets_y: Array[float] = [-8.0, 0.0, 8.0]
	var distancia := maxf(wall_grab_probe_distance, 4.0)

	# Consulta todas las capas físicas: el TileMapDual puede usar una capa
	# distinta de la que bloquea el movimiento normal del jugador.
	for lado in [-1.0, 1.0]:
		for offset_y in offsets_y:
			var origen := global_position + Vector2(0.0, offset_y)
			var destino := origen + Vector2(lado * distancia, 0.0)
			var consulta := PhysicsRayQueryParameters2D.create(
				origen,
				destino,
				0x7FFFFFFF,
				exclusion
			)
			consulta.collide_with_bodies = true
			consulta.collide_with_areas = false
			var impacto := espacio.intersect_ray(consulta)
			if impacto.is_empty():
				continue

			# El sensor de agarre es independiente del CollisionShape2D del
			# CharacterBody2D. Las plataformas one-way no cuentan como paredes.
			var collider_variant: Variant = impacto.get("collider")
			var punto_global: Vector2 = impacto.get("position", destino)
			var normal_impacto: Vector2 = impacto.get("normal", Vector2.ZERO)
			if _es_superficie_unidireccional(collider_variant, punto_global, normal_impacto):
				continue

			var normal: Vector2 = impacto.get("normal", Vector2.ZERO)
			if absf(normal.x) >= 0.72:
				return normal.normalized()
	return Vector2.ZERO


func _es_superficie_unidireccional(
	collider: Object,
	punto_global: Vector2,
	normal: Vector2 = Vector2.ZERO
) -> bool:
	if not collider is TileMapLayer:
		return false
	var terreno := collider as TileMapLayer
	var punto_interior := punto_global - normal * 0.5
	var celda := terreno.local_to_map(terreno.to_local(punto_interior))
	var datos := terreno.get_cell_tile_data(celda)
	if datos == null:
		return false
	for indice_poligono in range(datos.get_collision_polygons_count(0)):
		if datos.is_collision_polygon_one_way(0, indice_poligono):
			return true
	return false


func _procesar_agarre_pared(delta: float) -> bool:
	if not _ctrl_mantenido():
		_wall_grabbed = false
		_wall_normal = Vector2.ZERO
		return false

	# Recalcular contra la geometría física real cada tick. Esto mantiene el
	# agarre sobre TileMapDual y permite seguir paredes compuestas por celdas.
	var normal_actual := _buscar_normal_pared()
	if normal_actual.length_squared() >= 0.5:
		_wall_normal = normal_actual
	elif not test_move(global_transform, -_wall_normal * wall_grab_probe_distance):
		_wall_grabbed = false
		_wall_normal = Vector2.ZERO
		return false
	if Input.is_action_just_pressed("jump") or _direccion_alejamiento_just_pressed():
		_iniciar_salto_pared()
		return true

	var vertical := Input.get_axis("move_up", "move_down")
	velocity = Vector2(0.0, vertical * wall_climb_speed)
	move_and_slide()
	# Si el desplazamiento vertical encuentra una pared contigua, actualiza
	# la normal para permitir recorrer esquinas sin soltar CTRL.
	for indice in range(get_slide_collision_count()):
		var colision := get_slide_collision(indice)
		if colision != null and absf(colision.get_normal().x) >= 0.72:
			_wall_normal = colision.get_normal().normalized()
			break
	return true


func _direccion_alejamiento_just_pressed() -> bool:
	# En teclado, pulsar la dirección que se aleja de la pared también salta.
	# W/S quedan libres para trepar o descender mientras CTRL está sostenido.
	if _wall_normal.x < -0.72:
		return Input.is_action_just_pressed("move_left")
	if _wall_normal.x > 0.72:
		return Input.is_action_just_pressed("move_right")
	return false


func _iniciar_salto_pared() -> void:
	var direccion_salida := _wall_normal
	if direccion_salida.length_squared() < 0.5:
		direccion_salida = Vector2.LEFT if facing.x >= 0.0 else Vector2.RIGHT
	_wall_grabbed = false
	_wall_jump_total = maxf(wall_jump_duration, 0.08)
	_wall_jump_remaining = _wall_jump_total
	_wall_jump_start_position = visual.position
	# Impulso hacia el lado contrario de la pared, con un componente ascendente.
	velocity = direccion_salida * wall_jump_speed + Vector2.UP * wall_jump_speed * 0.42
	_wall_normal = Vector2.ZERO
	facing = direccion_salida
	_update_dir_marker()
	_update_visual()


func _procesar_salto_pared(delta: float) -> void:
	_wall_jump_remaining = maxf(0.0, _wall_jump_remaining - delta)
	velocity = velocity.move_toward(Vector2.ZERO, wall_jump_speed * 4.0 * delta)
	move_and_slide()
	var progreso := 1.0 - (_wall_jump_remaining / maxf(_wall_jump_total, 0.001))
	var altura := sin(progreso * PI) * 18.0
	visual.position = _base_visual_position + Vector2(0.0, -altura)
	if _wall_jump_remaining <= 0.0:
		velocity = Vector2.ZERO
		visual.position = _base_visual_position
		_wall_jump_total = 0.0
		visual_controller.registrar_aterrizaje()
		state = State.IDLE
		_update_visual()




# ============================================================
# DASH
# ============================================================

func _puede_hacer_dash() -> bool:
	return locomotion.puede_hacer_dash(dash_stamina_cost)


func _iniciar_dash() -> void:
	var direccion_dash := _obtener_direccion_accion()
	# El dash es movimiento; retirarse del combate se hace exclusivamente con el botón Huir.
	if not locomotion.iniciar_dash(direccion_dash, dash_duration, dash_cooldown, dash_stamina_cost):
		return
	_action_direction = locomotion.obtener_direccion_accion(direccion_dash)
	facing = _action_direction
	_dash_visual_timer = 0.0
	_update_dir_marker()
	state = State.DASH
	_update_visual()
	visual_controller.registrar_dash(_action_direction)
	visual_controller.crear_estela_dash()


func _procesar_dash(delta: float) -> void:
	_dash_visual_timer -= delta
	if _dash_visual_timer <= 0.0:
		visual_controller.crear_estela_dash()
		_dash_visual_timer = 0.045
	var velocidad := locomotion.obtener_velocidad_accion(dash_duration, dash_distance)
	physics_movement_controller.establecer_velocidad(self, _action_direction * velocidad * _terrain_speed_multiplier)
	physics_movement_controller.aplicar_desplazamiento(self)
	if not locomotion.procesando_dash():
		facing = _action_direction
		locomotion.actualizar_facing(_action_direction)
		velocity = Vector2.ZERO
		state = State.IDLE
		_update_visual()


func _obtener_direccion_accion() -> Vector2:
	if facing.length_squared() > 0.01:
		return facing.normalized()

	return Vector2.DOWN


# ============================================================
# COMBATE / DAÑO
# ============================================================

func take_damage(cantidad: int, origen: String = "desconocido") -> int:
	if not is_alive or state == State.DASH or _shield_guard_active:
		return 0

	var dano_recibido := maxi(cantidad, 0)
	var inventario: GarliaInventory = _inventory_ref
	if inventario != null:
		var equipo_variant: Dictionary = inventario.obtener_equipamiento()
		if equipo_variant is Dictionary:
			dano_recibido = CombatDefense.aplicar(
				dano_recibido,
				CombatDefense.obtener_defensa(equipo_variant as Dictionary)
			)

	# Las mejoras de una incursión sólo modifican las anomalías del Abismo.
	if origen.begins_with("anomalía"):
		var estado_abismo: Variant = GameState.world_state.flags.get("expedicion_abismo_estado", {})
		if estado_abismo is Dictionary and bool((estado_abismo as Dictionary).get("activa", false)):
			var mejoras_abismo: Variant = (estado_abismo as Dictionary).get("mejoras", [])
			if mejoras_abismo is Array and (mejoras_abismo as Array).has("manto"):
				dano_recibido = maxi(1, roundi(float(dano_recibido) * 0.75))

	var danio_real := 0
	if _eterium_vida_compartida():
		var dones_escudo := get_node_or_null("/root/DonesSystem")
		if is_instance_valid(dones_escudo) and dones_escudo.has_method("modificar_danio_recibido"):
			dano_recibido = int(dones_escudo.call("modificar_danio_recibido", self, dano_recibido))
		var eterium_antes := eterium.mana()
		if dano_recibido > 0:
			eterium.establecer_mana(
				maxi(eterium_antes - dano_recibido, 0)
			)
			danio_real = mini(dano_recibido, eterium_antes)
		if health <= 0:
			_die()
	else:
		danio_real = super.take_damage(dano_recibido, origen)

	if danio_real > 0:
		var dones_system := get_node_or_null("/root/DonesSystem")
		if is_instance_valid(dones_system):
			dones_system.call("interrumpir", "danio")
	if not is_alive:
		_morir_jugador()
	elif danio_real > 0:
		_recibir_golpe_visual()

	return danio_real


func _obtener_escudo_en_mano() -> Dictionary:
	for inventario_variant in get_tree().get_nodes_in_group("inventory"):
		if not is_instance_valid(inventario_variant) or not inventario_variant.has_method("obtener_objeto_mano_activa"):
			continue
		for mano in ["izquierda", "derecha"]:
			var objeto_variant: Variant = inventario_variant.call("obtener_objeto_mano_activa", mano)
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			var identidad := str(objeto.get("nombre", "")).to_lower() + " " + str(objeto.get("nombre_sprite", "")).to_lower()
			if "escudo" in identidad or "shield" in identidad:
				return objeto
	return {}


func _obtener_totem_proteccion_en_mano() -> Dictionary:
	for inventario_variant in get_tree().get_nodes_in_group("inventory"):
		if not is_instance_valid(inventario_variant) or not inventario_variant.has_method("obtener_objeto_mano_activa"):
			continue
		for mano in ["izquierda", "derecha"]:
			var objeto_variant: Variant = inventario_variant.call("obtener_objeto_mano_activa", mano)
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			var identidad := (str(objeto.get("nombre", "")) + " " + str(objeto.get("nombre_sprite", ""))).to_lower()
			if "totem" in identidad or "tótem" in identidad:
				return objeto
	return {}


func _actualizar_aura_totem_proteccion(delta: float) -> void:
	_totem_scan_timer = maxf(0.0, _totem_scan_timer - delta)
	for id_variant in _totem_target_cooldowns.keys():
		var id := int(id_variant)
		_totem_target_cooldowns[id] = maxf(0.0, float(_totem_target_cooldowns[id]) - delta)
		if float(_totem_target_cooldowns[id]) <= 0.0:
			_totem_target_cooldowns.erase(id)
	if _totem_scan_timer > 0.0:
		return
	_totem_scan_timer = 0.12
	var totem := _obtener_totem_proteccion_en_mano()
	if totem.is_empty():
		return
	var propiedades_variant: Variant = totem.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	var radio := maxf(float(propiedades.get("radio_proteccion", 96.0)), 24.0)
	for criatura_variant in get_tree().get_nodes_in_group("creatures"):
		if not criatura_variant is Creature:
			continue
		var criatura := criatura_variant as Creature
		if not is_instance_valid(criatura) or not criatura.is_alive or not _es_criatura_agresiva(criatura):
			continue
		if global_position.distance_squared_to(criatura.global_position) > radio * radio:
			continue
		var id := criatura.get_instance_id()
		if _totem_target_cooldowns.has(id):
			continue
		_totem_target_cooldowns[id] = 1.35
		criatura.aplicar_empuje_talisman(global_position, 250.0, 0.28)
		_reproducir_efecto_totem(criatura.global_position)


func _es_criatura_agresiva(criatura: Creature) -> bool:
	var conducta := criatura.comportamiento.strip_edges().to_lower()
	return conducta in ["agresivo", "agresiva", "cazador", "depredador"]


func _reproducir_efecto_totem(posicion: Vector2) -> void:
	if not is_inside_tree():
		return
	var efecto := Sprite2D.new()
	efecto.name = "EfectoEscudoTotem"
	efecto.texture = SHIELD_TEXTURE
	efecto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	efecto.centered = true
	efecto.global_position = posicion
	efecto.z_as_relative = false
	efecto.z_index = 4096
	efecto.modulate = Color(0.62, 0.9, 1.0, 0.0)
	efecto.scale = Vector2(0.35, 0.35)
	get_tree().current_scene.add_child(efecto)
	var tween := efecto.create_tween()
	tween.set_parallel(true)
	tween.tween_property(efecto, "scale", Vector2(1.25, 1.25), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(efecto, "modulate:a", 0.82, 0.07)
	tween.tween_property(efecto, "rotation", TAU * 0.18, 0.24)
	tween.chain().tween_property(efecto, "modulate:a", 0.0, 0.18)
	tween.tween_callback(efecto.queue_free)


func _crear_visual_escudo() -> void:
	if not is_instance_valid(visual) or is_instance_valid(_shield_visual):
		return
	_shield_visual = Sprite2D.new()
	_shield_visual.name = "EscudoDefensivoVisual"
	_shield_visual.texture = SHIELD_TEXTURE
	_shield_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shield_visual.centered = true
	_shield_visual.scale = Vector2(0.72, 0.72)
	_shield_visual.z_index = 12
	_shield_visual.visible = false
	visual.add_child(_shield_visual)


func _actualizar_guardia_escudo() -> void:
	var debe_proteger := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _obtener_escudo_en_mano().is_empty()
	if debe_proteger == _shield_guard_active:
		if _shield_guard_active and is_instance_valid(_shield_visual):
			var direccion_actual := facing.normalized()
			if direccion_actual.length_squared() < 0.01:
				direccion_actual = Vector2.DOWN
			_shield_visual.position = Vector2(0.0, -23.0) + direccion_actual * 17.0
			_shield_visual.rotation = direccion_actual.angle() + PI * 0.5
		return
	_shield_guard_active = debe_proteger
	if not is_instance_valid(_shield_visual):
		return
	if is_instance_valid(_shield_tween) and _shield_tween.is_running():
		_shield_tween.kill()
	_shield_tween = create_tween()
	if _shield_guard_active:
		var direccion := facing.normalized()
		if direccion.length_squared() < 0.01:
			direccion = Vector2.DOWN
		_shield_visual.position = Vector2(0.0, -23.0) + direccion * 17.0
		_shield_visual.rotation = direccion.angle() + PI * 0.5
		_shield_visual.visible = true
		_shield_visual.modulate.a = 0.0
		_shield_visual.scale = Vector2(0.48, 0.48)
		_shield_tween.set_parallel(true)
		_shield_tween.tween_property(_shield_visual, "scale", Vector2(1.08, 1.08), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_shield_tween.tween_property(_shield_visual, "modulate:a", 1.0, 0.08)
	else:
		_shield_tween.tween_property(_shield_visual, "scale", Vector2(0.48, 0.48), 0.09)
		_shield_tween.tween_property(_shield_visual, "modulate:a", 0.0, 0.09)
		_shield_tween.finished.connect(func() -> void:
			if not _shield_guard_active and is_instance_valid(_shield_visual):
				_shield_visual.visible = false
		)


func _recibir_golpe_visual() -> void:
	if visual == null:
		return

	var tween := create_tween()

	tween.tween_property(
		visual,
		"modulate",
		Color(
			1.0,
			0.35,
			0.35
		),
		0.06
	)

	tween.tween_property(
		visual,
		"modulate",
		Color.WHITE,
		0.12
	)


func _morir_jugador() -> void:
	if _muerte_visual_procesada:
		return
	_muerte_visual_procesada = true
	velocity = Vector2.ZERO

	set_physics_process(false)

	if visual == null:
		return

	_death_tween = create_tween()

	_death_tween.set_parallel(true)

	_death_tween.tween_property(
		visual,
		"modulate:a",
		0.0,
		0.35
	)

	_death_tween.tween_property(
		visual,
		"scale",
		Vector2(
			0.75,
			0.75
		),
		0.35
	)


func _cancelar_animacion_muerte() -> void:
	if is_instance_valid(_death_tween):
		# kill() también cancela tweens creados este mismo frame que aún no
		# comenzaron a ejecutarse; is_running() todavía puede ser false ahí.
		_death_tween.kill()
	_death_tween = null


## Entrada común para los sistemas que detecten un desmayo por agotamiento.
## La recuperación conserva el inventario y utiliza la misma cama que la muerte.
func desmayarse() -> void:
	if not is_alive:
		return
	var menu_muerte := get_tree().get_first_node_in_group("death_menu")
	if not is_instance_valid(menu_muerte) or not menu_muerte.has_method("resolver_desmayo"):
		push_warning("Player: no se encontró DeathMenu para resolver el desmayo.")
		return
	menu_muerte.call_deferred("resolver_desmayo")


func reaparecer_en_red(posicion: Vector2) -> void:
	_cancelar_animacion_muerte()
	_muerte_visual_procesada = false
	restaurar_estado_vital(max_health, true, max_mana)
	eterium.reiniciar()
	stamina_controller.reiniciar()
	global_position = posicion
	velocity = Vector2.ZERO
	state = State.IDLE
	_red_direccion = Vector2.ZERO
	_red_correr = false
	_red_dash_pendiente = false
	_red_salto_pendiente = false
	_red_eterium_sprint = false
	locomotion.reiniciar()
	visible = true
	if is_instance_valid(visual):
		visual.position = _base_visual_position
		visual.modulate = Color.WHITE
		visual.scale = Vector2.ONE
	set_physics_process(true)
	_update_dir_marker()
	_update_visual()
	stamina_changed.emit(stamina, max_stamina)


func reaparecer() -> void:
	_cancelar_animacion_muerte()
	_muerte_visual_procesada = false
	restaurar_estado_vital(max_health, true, max_mana)
	eterium.reiniciar()
	stamina_controller.reiniciar()

	velocity = Vector2.ZERO
	state = State.IDLE

	locomotion.reiniciar()

	# El contexto compartido proporciona el spawn al reaparecer.
	# En zonas fijas (sin terreno procedural) se conserva la posición actual.
	if is_instance_valid(_world_context_ref) and _world_context_ref.tiene_mundo_activo():
		global_position = _world_context_ref.get_spawn_position()

	if visual != null:
		visual.position = _base_visual_position
		visual.modulate = Color.WHITE
		visual.scale = Vector2.ONE

	set_physics_process(true)

	_update_dir_marker()
	_update_visual()

	stamina_changed.emit(
		stamina,
		max_stamina
	)


# ============================================================
# VISUAL / ANIMACIONES
# ============================================================

func _aplicar_configuracion_personaje() -> void:
	if _game_state_ref == null or not is_instance_valid(_game_state_ref):
		return

	var personaje_variant: Variant = _game_state_ref.obtener_configuracion_personaje()
	if not personaje_variant is Dictionary:
		return

	var personaje := personaje_variant as Dictionary
	personaje_nombre = str(personaje.get("nombre", "")).strip_edges()
	personaje_genero = str(personaje.get("genero", "")).strip_edges()
	personaje_skin = str(personaje.get("skin", "")).strip_edges()
	var especie_variant: Variant = personaje.get("especie", {})
	if especie_variant is Dictionary:
		personaje_especie = (especie_variant as Dictionary).duplicate(true)
	var apariencia_variant: Variant = personaje.get("personalizacion", {})
	if apariencia_variant is Dictionary:
		personaje_apariencia = (apariencia_variant as Dictionary).duplicate(true)

	visual_controller.aplicar_apariencia(personaje_apariencia, personaje_skin)


func admin_obtener_configuracion() -> Dictionary:
	return {
		"nombre": personaje_nombre,
		"especie": personaje_especie.duplicate(true),
		"vida_maxima": max_health,
		"eterium_maximo": max_mana,
		"energia_maxima": max_stamina
	}


func admin_cambiar_nombre(nuevo_nombre: String) -> bool:
	var nombre := nuevo_nombre.strip_edges()
	if nombre.is_empty():
		return false

	personaje_nombre = nombre
	var personaje_variant: Variant = _game_state_ref.obtener_configuracion_personaje()
	var personaje: Dictionary = {}
	if personaje_variant is Dictionary:
		personaje = (personaje_variant as Dictionary).duplicate(true)

	personaje["nombre"] = nombre
	personaje["especie"] = personaje_especie.duplicate(true)
	personaje["skin"] = personaje_skin
	_game_state_ref.establecer_configuracion_personaje(personaje)
	return true


func admin_cambiar_especie(nueva_especie: Dictionary) -> bool:
	var especie_id := str(nueva_especie.get("id", "")).strip_edges()
	if especie_id.is_empty():
		return false

	personaje_especie = nueva_especie.duplicate(true)

	var personaje_variant: Variant = _game_state_ref.obtener_configuracion_personaje()
	var personaje: Dictionary = {}
	if personaje_variant is Dictionary:
		personaje = (personaje_variant as Dictionary).duplicate(true)

	personaje["nombre"] = personaje_nombre
	personaje["genero"] = personaje_genero
	personaje["especie"] = personaje_especie.duplicate(true)
	personaje["skin"] = personaje_skin
	_game_state_ref.establecer_configuracion_personaje(personaje)

	var reglas: Array = _supabase_client_ref.obtener_especie_eterium_game()
	if not reglas.is_empty():
		_aplicar_especie_eterium_game(reglas)

	return true


func admin_establecer_maximos(
	vida: int,
	eterium_maximo: int,
	_energia: float
) -> bool:
	max_health = maxi(1, vida)
	max_mana = maxi(1, eterium_maximo)
	# El dash tiene una única carga; la capacidad ya no se modifica desde administración.
	max_stamina = 1.0

	var estaba_vivo := vital_state.is_alive
	if eterium.vida_eterium_compartidos():
		# La fisiología compartida usa una sola capacidad para vida y Eterium.
		max_health = max_mana
	vital_state.max_health = max_health
	vital_state.max_mana = max_mana
	var vida_actual := clampi(vital_state.health, 0, max_health)
	var eterium_actual := clampi(vital_state.mana, 0, max_mana)
	if eterium.vida_eterium_compartidos():
		vida_actual = eterium_actual
	restaurar_estado_vital(vida_actual, estaba_vivo, eterium_actual)

	stamina_controller.establecer_maximo(1.0)
	max_stamina = 1.0
	stamina_controller.establecer_actual(minf(stamina, max_stamina))
	return true


func admin_restaurar_defaults() -> bool:
	var reglas: Array = _supabase_client_ref.obtener_especie_eterium_game()
	var especie_id := str(personaje_especie.get("id", ""))
	var eterium_default := 100
	var vida_default := 100

	for regla_variant in reglas:
		if not regla_variant is Dictionary:
			continue
		var regla := regla_variant as Dictionary
		var padre_variant: Variant = regla.get("especie_eterium_v1", {})
		if not padre_variant is Dictionary:
			continue
		var padre := padre_variant as Dictionary
		if str(padre.get("especie_id", "")) != especie_id:
			continue
		eterium_default = maxi(1, roundi(float(padre.get("capacidad_base", 100))))
		if bool(regla.get("vida_eterium_compartidos", false)):
			vida_default = eterium_default
		break

	admin_establecer_maximos(
		vida_default,
		eterium_default,
		100.0
	)
	return true


func admin_guardar_estado() -> void:
	_game_state_ref.establecer_configuracion_personaje_admin({
		"rol": "admin" if bool(_game_state_ref.obtener_configuracion_personaje_admin().get("rol", "") == "admin") else "jugador",
		"capacidades": _game_state_ref.obtener_configuracion_personaje_admin().get("capacidades", []).duplicate(true),
		"maximos": {
			"vida": max_health,
			"eterium": max_mana,
			"energia": max_stamina
		}
	})
	_game_state_ref.guardar_progreso_actual("cambio de estado del jugador")

func reproducir_animacion_comer(objeto: Dictionary) -> void:
	if not is_instance_valid(visual_controller):
		return
	visual_controller.reproducir_animacion_comer(objeto)


func reproducir_animacion_herramienta(objeto: Dictionary, objetivo_global: Vector2) -> void:
	var direccion := global_position.direction_to(objetivo_global)
	if direccion.length_squared() > 0.01:
		facing = direccion.normalized()
		_update_dir_marker()
		_update_visual()
	if is_instance_valid(visual_controller):
		visual_controller.reproducir_animacion_herramienta(objeto, facing)


func _update_visual() -> void:
	visual_controller.actualizar_estado(state, facing)


func _update_dir_marker() -> void:
	visual_controller.actualizar_direccion(facing)


# ============================================================
# MAGIA IUM
# ============================================================

var _proceso_ium_equipado: Dictionary = {}
var _ium_manager_ref: IUMManager = null
var _entity_manager_ref: WorldEntityManager = null
var _supabase_client_ref: GarliaSupabaseClient = null
var _supabase_runtime_configurado: bool = false
var _supabase_especie_configurada: bool = false


func equipar_proceso_ium(proceso: Dictionary) -> void:
	_proceso_ium_equipado = proceso

func obtener_estado_ium() -> Dictionary:
	return _proceso_ium_equipado.duplicate(true)


func cargar_estado_ium(proceso: Dictionary) -> void:
	_proceso_ium_equipado = proceso.duplicate(true)




func _usar_proceso_ium() -> void:
	if _proceso_ium_equipado.is_empty():
		return

	if _ium_manager_ref == null:
		return

	var objetivo: Node = _buscar_objetivo_cercano()

	_ium_manager_ref.usar_proceso_equipado(objetivo)


func _buscar_objetivo_cercano() -> Node:
	if _entity_manager_ref == null or not is_instance_valid(_entity_manager_ref):
		return null

	# La interacción sólo necesita conservar el mejor candidato; no hace falta
	# crear primero un Array intermedio ni calcular raíces cuadradas por entidad.
	var mas_cercana: Node2D = null
	var distancia_minima_cuadrada := 160.0 * 160.0
	for entidad_variant in _entity_manager_ref.obtener_entidades_activas():
		if not entidad_variant is Node2D:
			continue
		var criatura := entidad_variant as Node2D
		if not is_instance_valid(criatura) or not criatura.is_in_group("creatures"):
			continue
		var distancia_cuadrada := global_position.distance_squared_to(criatura.global_position)
		if distancia_cuadrada < distancia_minima_cuadrada:
			distancia_minima_cuadrada = distancia_cuadrada
			mas_cercana = criatura

	return mas_cercana


func aplicar_efecto_slow(duracion: float) -> void:
	var speed_original := move_speed

	move_speed = move_speed * 0.4

	await get_tree().create_timer(duracion).timeout

	if is_instance_valid(self):
		move_speed = speed_original


# ============================================================
# SPAWN
# ============================================================

func set_spawn_from_world(
	world_gen: WorldGenerator
) -> void:
	if not is_instance_valid(world_gen):
		return

	global_position = world_gen.get_spawn_position()


func _sync_vital_desde_eterium() -> void:
	if eterium_runtime == null:
		return
	health = vital_state.health
	mana = vital_state.mana
	max_health = vital_state.max_health
	max_mana = vital_state.max_mana
	is_alive = vital_state.is_alive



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
