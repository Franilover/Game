extends Entity
class_name TrainingDummy

const MANIQUI_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Props/Maniqui.png")
const ALTURA_VISUAL_MANiquI := 56.0

signal damage_received(amount: int)

var dano_acumulado := 0
var _sprite_maniqui: Sprite2D
var _rebote_tween: Tween
var _sentido_rebote := 1.0
const POSICION_SPRITE_BASE := Vector2(0.0, -18.0)


func _ready() -> void:
	max_health = 1000000
	collision_layer = 0
	collision_mask = 0
	super._ready()
	_configurar_sprite()


func _configurar_sprite() -> void:
	_sprite_maniqui = Sprite2D.new()
	_sprite_maniqui.name = "SpriteManiqui"
	_sprite_maniqui.texture = MANIQUI_TEXTURE
	_sprite_maniqui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_maniqui.centered = true
	_sprite_maniqui.position = POSICION_SPRITE_BASE
	var lado_mayor := maxf(float(MANIQUI_TEXTURE.get_width()), float(MANIQUI_TEXTURE.get_height()))
	if lado_mayor > 0.0:
		var escala := ALTURA_VISUAL_MANiquI / lado_mayor
		_sprite_maniqui.scale = Vector2.ONE * escala
	add_child(_sprite_maniqui)


func _reproducir_rebote() -> void:
	if not is_instance_valid(_sprite_maniqui):
		return
	if _rebote_tween and _rebote_tween.is_running():
		_rebote_tween.kill()

	var escala_base := Vector2.ONE * (ALTURA_VISUAL_MANiquI / maxf(float(MANIQUI_TEXTURE.get_width()), float(MANIQUI_TEXTURE.get_height())))
	var destino := POSICION_SPRITE_BASE + Vector2(3.0 * _sentido_rebote, -7.0)
	var inclinacion := 0.11 * _sentido_rebote
	_sentido_rebote *= -1.0

	_rebote_tween = create_tween()
	_rebote_tween.set_trans(Tween.TRANS_BACK)
	_rebote_tween.set_ease(Tween.EASE_OUT)
	_rebote_tween.tween_property(_sprite_maniqui, "position", destino, 0.09)
	_rebote_tween.parallel().tween_property(_sprite_maniqui, "rotation", inclinacion, 0.09)
	_rebote_tween.parallel().tween_property(_sprite_maniqui, "scale", escala_base * Vector2(0.92, 1.08), 0.09)
	_rebote_tween.set_trans(Tween.TRANS_ELASTIC)
	_rebote_tween.set_ease(Tween.EASE_OUT)
	_rebote_tween.tween_property(_sprite_maniqui, "position", POSICION_SPRITE_BASE, 0.18)
	_rebote_tween.parallel().tween_property(_sprite_maniqui, "rotation", 0.0, 0.18)
	_rebote_tween.parallel().tween_property(_sprite_maniqui, "scale", escala_base, 0.18)


func take_damage(cantidad: int, origen: String = "desconocido") -> int:
	if not is_alive or cantidad <= 0:
		return 0
	var dano := mini(cantidad, 100000)
	dano_acumulado += dano
	damage_received.emit(dano)
	health_changed.emit(health, max_health)
	_reproducir_rebote()
	return dano
