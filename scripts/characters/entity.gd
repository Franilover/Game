extends CharacterBody2D
class_name Entity

@export var max_health: int = 100
@export var max_mana: int = 100

var health: int = 100
var mana: int = 100
var is_alive: bool = true

const PROFUNDIDAD_BASE: int = 1000

signal health_changed(current: int, maximum: int)
signal mana_changed(current: int, maximum: int)
signal died

var vital_state := VitalState.new()
var _death_emitted: bool = false
var _ultima_y_profundidad: int = 2147483647

func _ready() -> void:
	_configurar_estado_vital()
	if _debe_aceptar_danio():
		add_to_group("damageable")
		_crear_hurtbox()
		_emitir_estado_vital()
	_actualizar_profundidad()


func _debe_aceptar_danio() -> bool:
	return true

func _process(_delta: float) -> void:
	# La profundidad solo cambia cuando cambia Y.
	var y_actual := int(global_position.y + 2.0)
	if y_actual == _ultima_y_profundidad:
		return
	_ultima_y_profundidad = y_actual
	_actualizar_profundidad()

func _configurar_estado_vital() -> void:
	vital_state.configurar(max_health, max_mana)
	_sync_desde_vital()
	_death_emitted = not is_alive

func _sync_desde_vital() -> void:
	health = vital_state.health
	mana = vital_state.mana
	is_alive = vital_state.is_alive

func _emitir_estado_vital() -> void:
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)

func _actualizar_profundidad() -> void:
	_ultima_y_profundidad = int(global_position.y + 2.0)
	z_index = clampi(
		PROFUNDIDAD_BASE + int(global_position.y + 2.0),
		-4096,
		4096
	)

func _crear_hurtbox() -> void:
	if get_node_or_null("Hurtbox") != null:
		return

	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision == null or collision.shape == null:
		return

	var hurtbox := Area2D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 2
	hurtbox.collision_mask = 0
	hurtbox.monitoring = true
	hurtbox.monitorable = true
	hurtbox.set_meta("damageable_owner", self)
	add_child(hurtbox)

	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	shape.shape = collision.shape.duplicate(true)
	shape.position = collision.position
	hurtbox.add_child(shape)

func restaurar_estado_vital(
	vida: int,
	vivo: bool,
	mana_guardado: int = -1
) -> void:
	if not _debe_aceptar_danio():
		return
	var vida_segura := clampi(vida, 0, max_health)
	vital_state.health = vida_segura
	if mana_guardado >= 0:
		vital_state.mana = clampi(mana_guardado, 0, max_mana)
	vital_state.is_alive = vivo and vida_segura > 0
	_sync_desde_vital()
	# Restaurar una partida no reproduce el evento histórico de muerte.
	# Una entidad restaurada viva sí puede emitirlo en su siguiente muerte.
	_death_emitted = not is_alive
	_emitir_estado_vital()


func take_damage(cantidad: int, origen: String = "desconocido") -> int:
	if not _debe_aceptar_danio() or not is_alive:
		return 0

	var dano_aplicado := maxi(cantidad, 0)
	var dones_system := get_node_or_null("/root/DonesSystem")
	if is_instance_valid(dones_system) and dones_system.has_method("modificar_danio_recibido"):
		dano_aplicado = int(dones_system.call("modificar_danio_recibido", self, dano_aplicado))
	var dano_real := vital_state.recibir_danio(dano_aplicado)
	if dano_real <= 0:
		return 0

	_sync_desde_vital()
	health_changed.emit(health, max_health)

	print(
		"Damage: ",
		origen,
		" → ",
		name,
		" | -",
		dano_real,
		" | Vida: ",
		health,
		"/",
		max_health
	)

	if not is_alive:
		_die()

	return dano_real

func heal(cantidad: int) -> void:
	if not _debe_aceptar_danio() or not is_alive:
		return

	var curacion := vital_state.curar(cantidad)
	if curacion <= 0:
		return

	_sync_desde_vital()
	health_changed.emit(health, max_health)

func _die() -> void:
	if _death_emitted:
		return

	_death_emitted = true
	is_alive = false
	vital_state.is_alive = false
	died.emit()

	print(name, " murió.")
