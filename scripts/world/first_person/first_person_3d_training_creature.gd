extends CharacterBody3D
class_name FirstPerson3DTrainingCreature

## Criatura móvil de entrenamiento para validar combate y navegación 3D.
## Sus puntos de vida son locales a esta escena: no alteran el catálogo ni el canon.

const COMBAT_ITEM_RESOLVER = preload("res://scripts/gameplay/combat/combat_item_resolver.gd")
const SHARED_SPRITE_ANIMATOR_SCRIPT: Script = preload("res://scripts/shared/animation/shared_sprite_animation_controller.gd")

@export_range(1, 200, 1) var salud_maxima: int = 30
@export_range(0.5, 5.0, 0.1) var velocidad_movimiento: float = 1.5
@export_range(2.0, 12.0, 0.5) var distancia_alerta: float = 7.0
@export_range(1.0, 8.0, 0.5) var radio_patrulla: float = 4.0

@onready var sprite: Sprite3D = $Sprite3D

const ZLISH_IDLE_FRAMES := 11
const ZLISH_IDLE_FPS := 5.0

var salud: int = 30
var _sprite_animator: SharedSpriteAnimationController = SHARED_SPRITE_ANIMATOR_SCRIPT.new()
var _jugador: Node3D
var _origen: Vector3
var _direccion_patrulla := Vector3.ZERO
var _tiempo_patrulla: float = 0.0
var _gravedad: float = 9.8
var _rng := RandomNumberGenerator.new()
var _derrotada: bool = false


func _ready() -> void:
	add_to_group("first_person_targets")
	_origen = global_position
	if is_instance_valid(sprite):
		# Zlish usa la misma hoja Idle de 11 cuadros que su escena canónica 2D.
		# Sprite3D necesita declarar la grilla y avanzar el frame explícitamente.
		sprite.hframes = ZLISH_IDLE_FRAMES
		sprite.vframes = 1
		sprite.frame = 0
		_sprite_animator.configurar(sprite)
		_sprite_animator.reproducir(ZLISH_IDLE_FPS, 0, ZLISH_IDLE_FRAMES, true)
		sprite.set_meta("hud_nombre", "Criatura")
	salud = salud_maxima
	_gravedad = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_rng.randomize()
	_elegir_direccion_patrulla()


func _process(delta: float) -> void:
	if _derrotada or not is_instance_valid(sprite):
		return
	_sprite_animator.actualizar(delta)


func _physics_process(delta: float) -> void:
	if _derrotada:
		return
	if not is_instance_valid(_jugador):
		var candidato := get_tree().get_first_node_in_group("first_person_player")
		if candidato is Node3D:
			_jugador = candidato as Node3D

	var direccion := Vector3.ZERO
	if is_instance_valid(_jugador):
		var diferencia := _jugador.global_position - global_position
		diferencia.y = 0.0
		if diferencia.length() <= distancia_alerta and diferencia.length() > 1.35:
			direccion = diferencia.normalized()

	if direccion == Vector3.ZERO:
		_tiempo_patrulla -= delta
		if _tiempo_patrulla <= 0.0 or global_position.distance_to(_origen) > radio_patrulla + 1.0:
			_elegir_direccion_patrulla()
		direccion = _direccion_patrulla

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= _gravedad * delta

	velocity.x = direccion.x * velocidad_movimiento
	velocity.z = direccion.z * velocidad_movimiento
	move_and_slide()


func _elegir_direccion_patrulla() -> void:
	_direccion_patrulla = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized()
	_tiempo_patrulla = _rng.randf_range(1.0, 2.8)


func recibir_ataque_3d(objeto: Dictionary, atacante: Node, _punto_impacto: Vector3) -> bool:
	if _derrotada or not is_inside_tree():
		return false
	var danio := COMBAT_ITEM_RESOLVER.obtener_danio_arma(objeto, 8)
	if danio <= 0:
		return false
	salud = maxi(salud - danio, 0)
	if is_instance_valid(sprite):
		sprite.modulate = Color(1.0, 0.45, 0.45, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.18)
	if atacante is Node3D:
		var empuje := global_position - (atacante as Node3D).global_position
		empuje.y = 0.0
		if empuje.length_squared() > 0.001:
			velocity += empuje.normalized() * 2.2
			velocity.y = maxf(velocity.y, 1.0)
	if salud <= 0:
		_derrotada = true
		set_physics_process(false)
		if is_instance_valid(sprite):
			var muerte := create_tween()
			muerte.tween_property(sprite, "modulate:a", 0.0, 0.2)
			muerte.tween_callback(queue_free)
		else:
			queue_free()
	else:
		Events.notification_pushed.emit("Golpe: %d · Resistencia: %d/%d" % [danio, salud, salud_maxima])
	return true
