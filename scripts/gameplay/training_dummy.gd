extends Entity
class_name TrainingDummy

var dano_acumulado := 0


func _ready() -> void:
	max_health = 1000000
	collision_layer = 0
	collision_mask = 0
	super._ready()
	queue_redraw()


func take_damage(cantidad: int, origen: String = "desconocido") -> int:
	if not is_alive or cantidad <= 0:
		return 0
	var dano := mini(cantidad, 100000)
	dano_acumulado += dano
	health_changed.emit(health, max_health)
	return dano


func _draw() -> void:
	# Maniquí de madera dibujado con primitivas pixeladas, sin añadir arte externo.
	draw_rect(Rect2(Vector2(-7.0, -24.0), Vector2(14.0, 35.0)), Color("#76502F"))
	draw_rect(Rect2(Vector2(-5.0, -22.0), Vector2(10.0, 30.0)), Color("#A87949"))
	draw_rect(Rect2(Vector2(-24.0, -18.0), Vector2(48.0, 7.0)), Color("#76502F"))
	draw_rect(Rect2(Vector2(-22.0, -17.0), Vector2(44.0, 4.0)), Color("#A87949"))
	draw_rect(Rect2(Vector2(-5.0, 11.0), Vector2(10.0, 8.0)), Color("#4B3829"))
	draw_rect(Rect2(Vector2(-17.0, 19.0), Vector2(34.0, 5.0)), Color("#4B3829"))
	draw_rect(Rect2(Vector2(-3.0, -19.0), Vector2(6.0, 22.0)), Color("#D4B17A"))
