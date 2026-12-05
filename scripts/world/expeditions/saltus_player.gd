extends Entity
class_name SaltusPlayer

const PLAYER_VISUAL_CONTROLLER_SCRIPT: Script = preload("res://scripts/characters/player_visual_controller.gd")
const COMBAT_ATTACK_AREA_SCRIPT: Script = preload("res://scripts/gameplay/combat/combat_attack_area.gd")

@export var move_speed: float = 190.0
@export var run_multiplier: float = 1.35
@export var jump_velocity: float = -420.0
@export var gravity: float = 1100.0
@export var acceleration: float = 1500.0
@export var friction: float = 1900.0
@export var dash_distance: float = 64.0
@export var dash_duration: float = 0.12
@export var dash_cooldown: float = 0.8
@export var wall_climb_speed: float = 72.0
@export var wall_grab_probe_distance: float = 13.0
@export var wall_jump_speed: float = 260.0
@export var wall_jump_duration: float = 0.24

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D

var _jump_requested: bool = false
var _dash_requested: bool = false
var _dash_time_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _dash_direction: Vector2 = Vector2.RIGHT
var _air_dash_unlocked: bool = true
var _air_dash_available: bool = true
var _elapsed: float = 0.0
var _estaba_en_suelo: bool = false
var _presentacion_iniciada: bool = false
var _impacto_aterrizaje_tween: Tween = null
var _attack_cooldown_left: float = 0.0
var _dash_ghost_timer: float = 0.0
var _wall_grabbed: bool = false
var _wall_normal: Vector2 = Vector2.ZERO
var _wall_jump_remaining: float = 0.0
var _wall_jump_total: float = 0.0
var facing: Vector2 = Vector2.DOWN
var _visual_controller: PlayerVisualController = PLAYER_VISUAL_CONTROLLER_SCRIPT.new()


func _ready() -> void:
	_estaba_en_suelo = is_on_floor()
	# El TileSet de Saltus usa la capa física 1 para el terreno.
	# El cuerpo del personaje escucha esa capa; su Hurtbox de Entity conserva
	# la capa 2 para que los ataques sigan detectándolo.
	collision_layer = 2
	collision_mask = 1
	super._ready()
	add_to_group("saltus_player")
	if sprite != null:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual_controller.configurar(visual, null, null, "platformer")
	_visual_controller.actualizar_presentacion_plataforma(0.0, 0.0, false)


## La UI y el personaje de Saltus leen el mismo equipamiento del InventoryController.
## Este método solo refleja los objetos recibidos; no mantiene un inventario local.
func configurar_equipo_visual(izquierda: Dictionary, derecha: Dictionary) -> void:
	_visual_controller.configurar_equipo_visual(izquierda, derecha)


func configurar_apariencia_visual(apariencia: Dictionary, skin_path: String = "") -> void:
	_visual_controller.aplicar_apariencia(apariencia, skin_path)


func reproducir_animacion_herramienta(objeto: Dictionary, objetivo_global: Vector2) -> void:
	var direccion := global_position.direction_to(objetivo_global)
	if direccion.length_squared() > 0.01:
		facing = direccion.normalized()
		if absf(facing.x) > 0.01 and sprite != null:
			sprite.flip_h = facing.x > 0.0
	_visual_controller.reproducir_animacion_herramienta(objeto, facing)


func restaurar_tras_reaparicion(posicion: Vector2) -> void:
	global_position = posicion
	velocity = Vector2.ZERO
	_jump_requested = false
	_dash_requested = false
	_dash_time_left = 0.0
	_dash_cooldown_left = 0.0
	_dash_ghost_timer = 0.0
	_wall_grabbed = false
	_wall_normal = Vector2.ZERO
	_wall_jump_remaining = 0.0
	_wall_jump_total = 0.0
	_air_dash_available = true
	visible = true
	restaurar_estado_vital(max_health, true, max_mana)


func unlock_air_dash() -> void:
	_air_dash_unlocked = true
	_air_dash_available = true


func _input(event: InputEvent) -> void:
	if GameplayInputGate.esta_entrada_bloqueada(get_tree()):
		return
	if event is not InputEventKey:
		return
	var tecla := event as InputEventKey
	# En Saltus, ESPACIO salta y SHIFT solicita el dash.
	if tecla.pressed and not tecla.echo:
		if tecla.keycode == KEY_SPACE or tecla.physical_keycode == KEY_SPACE:
			_jump_requested = true
		elif tecla.keycode == KEY_SHIFT or tecla.physical_keycode == KEY_SHIFT:
			_dash_requested = true


func _unhandled_input(event: InputEvent) -> void:
	if GameplayInputGate.esta_entrada_bloqueada(get_tree()):
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_SPACE or key.physical_keycode == KEY_SPACE):
			_jump_requested = true
		elif key.pressed and not key.echo and (key.keycode == KEY_E or key.physical_keycode == KEY_E):
			var gestor := get_tree().get_first_node_in_group("zone_manager")
			if is_instance_valid(gestor) and gestor.has_method("salir_expedicion_saltus"):
				gestor.call("salir_expedicion_saltus")


func _physics_process(delta: float) -> void:
	if GameplayInputGate.esta_entrada_bloqueada(get_tree()):
		_jump_requested = false
		_dash_requested = false
		velocity = Vector2.ZERO
		return
	_elapsed += delta
	_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	if Input.is_action_just_pressed("primary_action"):
		_ejecutar_ataque()
	if is_on_floor() and _air_dash_unlocked:
		_air_dash_available = true

	var direction := Input.get_axis("move_left", "move_right")
	var aim_vertical := Input.get_axis("move_up", "move_down")
	var dash_aim := Vector2(direction, aim_vertical).normalized()

	if _dash_time_left > 0.0:
		_dash_time_left = maxf(0.0, _dash_time_left - delta)
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_crear_estela_dash()
			_dash_ghost_timer = 0.035
		velocity = _dash_direction * (dash_distance / maxf(dash_duration, 0.01))
		move_and_slide()
		if _dash_time_left <= 0.0:
			velocity = Vector2.ZERO
		_actualizar_presentacion(_dash_direction.x, delta, true)
		return

	if _dash_requested:
		_dash_requested = false
		if _puede_iniciar_dash(is_on_floor()):
			if not is_on_floor():
				_air_dash_available = false
			if dash_aim.length_squared() > 0.01:
				_dash_direction = dash_aim
			elif absf(direction) > 0.01:
				_dash_direction = Vector2(signf(direction), 0.0)
			else:
				_dash_direction = Vector2.LEFT if sprite != null and sprite.flip_h else Vector2.RIGHT
			_dash_time_left = dash_duration
			_dash_ghost_timer = 0.0
			_visual_controller.registrar_dash(_dash_direction)
			_crear_estela_dash()
			_dash_cooldown_left = dash_cooldown
			velocity = _dash_direction * (dash_distance / maxf(dash_duration, 0.01))
			move_and_slide()
			_actualizar_presentacion(_dash_direction.x, delta, true)
			return

	if _wall_jump_remaining > 0.0:
		_procesar_salto_pared(delta)
		_actualizar_presentacion(direction, delta)
		return
	if _wall_grabbed and _procesar_agarre_pared(delta):
		_actualizar_presentacion(direction, delta)
		return

	var speed := move_speed
	if Input.is_action_pressed("run"):
		speed *= run_multiplier

	if absf(direction) > 0.01:
		velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)

	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	var jump_pressed := _jump_requested or Input.is_action_just_pressed("jump")
	_jump_requested = false
	if jump_pressed and is_on_floor():
		velocity.y = jump_velocity

	move_and_slide()
	_detectar_agarre_pared()
	_actualizar_presentacion(direction, delta)


## El sensor de escalada solo busca superficies físicas laterales. El cuerpo
## CharacterBody2D conserva su propia colisión sólida con el TileMapLayer.
func _detectar_agarre_pared() -> void:
	if _wall_grabbed or not Input.is_key_pressed(KEY_CTRL):
		return
	var normal := _buscar_normal_pared()
	if normal.length_squared() < 0.5:
		return
	_wall_normal = normal
	_wall_grabbed = true
	velocity = Vector2.ZERO
	facing = -normal
	_visual_controller.actualizar_direccion(facing)


func _buscar_normal_pared() -> Vector2:
	if not is_inside_tree() or get_world_2d() == null:
		return Vector2.ZERO
	var espacio := get_world_2d().direct_space_state
	var exclusion: Array[RID] = [get_rid()]
	var offsets_y: Array[float] = [-17.0, -11.0, -5.0]
	var distancia := maxf(wall_grab_probe_distance, 8.0)
	for lado in [-1.0, 1.0]:
		for offset_y in offsets_y:
			var origen := global_position + Vector2(0.0, offset_y)
			var destino := origen + Vector2(lado * distancia, 0.0)
			var consulta := PhysicsRayQueryParameters2D.create(
				origen,
				destino,
				1,
				exclusion
			)
			consulta.collide_with_bodies = true
			consulta.collide_with_areas = false
			var impacto := espacio.intersect_ray(consulta)
			if impacto.is_empty():
				continue
			var collider_variant: Variant = impacto.get("collider")
			if collider_variant is TileMapLayer:
				var terreno := collider_variant as TileMapLayer
				var punto_global: Vector2 = impacto.get("position", destino)
				var normal_impacto: Vector2 = impacto.get("normal", Vector2.ZERO)
				# Desplazar levemente el punto hacia el interior del tile evita
				# resolver el borde exacto en la celda vecina.
				var punto_interior := punto_global - normal_impacto * 0.5
				var celda := terreno.local_to_map(terreno.to_local(punto_interior))
				var datos := terreno.get_cell_tile_data(celda)
				if datos != null:
					var es_one_way := false
					for indice_poligono in range(datos.get_collision_polygons_count(0)):
						if datos.is_collision_polygon_one_way(0, indice_poligono):
							es_one_way = true
							break
					if es_one_way:
						continue
			var normal: Vector2 = impacto.get("normal", Vector2.ZERO)
			if absf(normal.x) >= 0.72:
				return normal.normalized()
	return Vector2.ZERO


func _procesar_agarre_pared(_delta: float) -> bool:
	if not Input.is_key_pressed(KEY_CTRL):
		_wall_grabbed = false
		_wall_normal = Vector2.ZERO
		return false
	var normal_actual := _buscar_normal_pared()
	if normal_actual.length_squared() >= 0.5:
		_wall_normal = normal_actual
	else:
		_wall_grabbed = false
		_wall_normal = Vector2.ZERO
		return false
	var salto_solicitado := _jump_requested or Input.is_action_just_pressed("jump")
	_jump_requested = false
	if salto_solicitado or _direccion_alejamiento_just_pressed():
		_iniciar_salto_pared()
		return true
	var vertical := Input.get_axis("move_up", "move_down")
	velocity = Vector2(0.0, vertical * wall_climb_speed)
	move_and_slide()
	return true


func _direccion_alejamiento_just_pressed() -> bool:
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
	_wall_normal = Vector2.ZERO
	_wall_jump_total = maxf(wall_jump_duration, 0.08)
	_wall_jump_remaining = _wall_jump_total
	# El componente vertical usa el salto base del personaje: amortiguar solo
	# el 42% de la velocidad lateral dejaba un impulso de apenas unos píxeles.
	velocity = direccion_salida * wall_jump_speed + Vector2.UP * absf(jump_velocity) * 0.95
	facing = direccion_salida


func _procesar_salto_pared(delta: float) -> void:
	_wall_jump_remaining = maxf(0.0, _wall_jump_remaining - delta)
	velocity = velocity.move_toward(Vector2.ZERO, wall_jump_speed * 4.0 * delta)
	move_and_slide()
	if _wall_jump_remaining <= 0.0:
		velocity = Vector2.ZERO
		_wall_jump_total = 0.0


func _puede_iniciar_dash(en_suelo: bool) -> bool:
	if _dash_cooldown_left > 0.0:
		return false
	return en_suelo or (_air_dash_unlocked and _air_dash_available)


func _actualizar_presentacion(direction: float, delta: float, dash_activo: bool = false) -> void:
	if not is_instance_valid(sprite):
		return
	var en_suelo := is_on_floor()
	var en_movimiento := dash_activo or absf(direction) > 0.05
	if absf(direction) > 0.05:
		facing = Vector2(signf(direction), 0.0)
	if en_suelo:
		var rebote := sin(_elapsed * 15.0) * 1.3 if absf(velocity.x) > 18.0 and not dash_activo else 0.0
		sprite.position.y = -22.0 + rebote
		if _presentacion_iniciada and not _estaba_en_suelo:
			_visual_controller.registrar_aterrizaje()
			if is_instance_valid(_impacto_aterrizaje_tween):
				_impacto_aterrizaje_tween.kill()
			_impacto_aterrizaje_tween = visual.create_tween()
			_impacto_aterrizaje_tween.tween_property(visual, "scale", Vector2(1.12, 0.84), 0.055)
			_impacto_aterrizaje_tween.tween_property(visual, "scale", Vector2.ONE, 0.12)
	else:
		# Elevar la silueta según la velocidad vertical y estirarla al ascender;
		# la colisión permanece anclada al CharacterBody2D.
		var elevacion := clampf(absf(velocity.y) * 0.022, 0.0, 13.0)
		sprite.position.y = -22.0 - elevacion
		if not dash_activo:
			var estiramiento := clampf(absf(velocity.y) * 0.00012, 0.0, 0.075)
			visual.scale = Vector2(1.0 - estiramiento * 0.45, 1.0 + estiramiento)
	if not _presentacion_iniciada:
		_presentacion_iniciada = true
	_estaba_en_suelo = en_suelo
	_visual_controller.actualizar_direccion(facing)
	var en_caida := not en_suelo and velocity.y > 35.0 and not dash_activo
	_visual_controller.actualizar_presentacion_plataforma(
		delta, direction, en_movimiento, en_caida, velocity.x
	)


func _crear_estela_dash() -> void:
	# La estela usa la misma silueta recortada que el jugador: nunca duplica
	# simultáneamente las capas de pelo, ropa y cuerpo.
	_visual_controller.crear_estela_dash()


## Ataque cuerpo a cuerpo propio de la expedición 2D. Usa el mismo contrato
## de hitbox y resolución de daño que el combate general.
func _ejecutar_ataque() -> void:
	if _attack_cooldown_left > 0.0 or not is_alive:
		return
	var direccion := global_position.direction_to(get_global_mouse_position())
	if direccion.length_squared() < 0.01:
		direccion = facing.normalized() if facing.length_squared() > 0.01 else Vector2.RIGHT
	facing = direccion
	var ataque := COMBAT_ATTACK_AREA_SCRIPT.new() as CombatAttackArea
	ataque.objetivo_detectado.connect(_al_golpear_objetivo)
	ataque.configurar(self, direccion, 46.0, 30.0, {"nombre": "Ataque de Saltus"}, 0.14, Color(0.0, 0.0, 0.0, 0.0))
	ataque.global_position = global_position + direccion * 12.0
	get_tree().current_scene.add_child(ataque)
	_attack_cooldown_left = 0.42


func _al_golpear_objetivo(objetivo: Entity) -> void:
	if not is_instance_valid(objetivo) or objetivo == self:
		return
	CombatDamage.aplicar(objetivo, 18, "Jugador/Saltus", Callable(), self)
