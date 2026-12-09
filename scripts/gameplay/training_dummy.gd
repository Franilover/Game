extends Entity
class_name TrainingDummy

const MANIQUI_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Props/Maniqui.png")
const ALTURA_VISUAL_MANiquI := 56.0

var dano_acumulado := 0


func _ready() -> void:
	max_health = 1000000
	collision_layer = 0
	collision_mask = 0
	super._ready()
	_configurar_sprite()


func _configurar_sprite() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "SpriteManiqui"
	sprite.texture = MANIQUI_TEXTURE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.position = Vector2(0.0, -18.0)
	var lado_mayor := maxf(float(MANIQUI_TEXTURE.get_width()), float(MANIQUI_TEXTURE.get_height()))
	if lado_mayor > 0.0:
		var escala := ALTURA_VISUAL_MANiquI / lado_mayor
		sprite.scale = Vector2.ONE * escala
	add_child(sprite)


func take_damage(cantidad: int, origen: String = "desconocido") -> int:
	if not is_alive or cantidad <= 0:
		return 0
	var dano := mini(cantidad, 100000)
	dano_acumulado += dano
	health_changed.emit(health, max_health)
	return dano
