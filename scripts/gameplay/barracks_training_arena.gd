extends Node2D

const HALF_SIZE := Vector2(210.0, 140.0)
const WALL_THICKNESS := 18.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_suelo()
	_crear_limites()
	_crear_detalles()


func _crear_suelo() -> void:
	var suelo := Polygon2D.new()
	suelo.name = "SueloArena"
	suelo.color = Color("#62513D")
	suelo.polygon = PackedVector2Array([
		Vector2(-HALF_SIZE.x, -HALF_SIZE.y),
		Vector2(HALF_SIZE.x, -HALF_SIZE.y),
		Vector2(HALF_SIZE.x, HALF_SIZE.y),
		Vector2(-HALF_SIZE.x, HALF_SIZE.y)
	])
	 suelo.z_index = -20
	add_child(suelo)
	var borde := Line2D.new()
	borde.name = "BordeArena"
	borde.width = 5.0
	borde.default_color = Color("#C4A77D")
	borde.antialiased = false
	borde.points = PackedVector2Array([
		Vector2(-HALF_SIZE.x, -HALF_SIZE.y),
		Vector2(HALF_SIZE.x, -HALF_SIZE.y),
		Vector2(HALF_SIZE.x, HALF_SIZE.y),
		Vector2(-HALF_SIZE.x, HALF_SIZE.y),
		Vector2(-HALF_SIZE.x, -HALF_SIZE.y)
	])
	borde.z_index = -10
	add_child(borde)


func _crear_limites() -> void:
	_crear_muro(Vector2(0.0, -HALF_SIZE.y), Vector2(HALF_SIZE.x * 2.0, WALL_THICKNESS))
	_crear_muro(Vector2(0.0, HALF_SIZE.y), Vector2(HALF_SIZE.x * 2.0, WALL_THICKNESS))
	_crear_muro(Vector2(-HALF_SIZE.x, 0.0), Vector2(WALL_THICKNESS, HALF_SIZE.y * 2.0))
	_crear_muro(Vector2(HALF_SIZE.x, 0.0), Vector2(WALL_THICKNESS, HALF_SIZE.y * 2.0))


func _crear_muro(posicion: Vector2, tamano: Vector2) -> void:
	var muro := StaticBody2D.new()
	muro.position = posicion
	muro.collision_layer = 1
	muro.collision_mask = 0
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = tamano
	colision.shape = forma
	muro.add_child(colision)
	add_child(muro)


func _crear_detalles() -> void:
	for x in [-120.0, -60.0, 0.0, 60.0, 120.0]:
		var marca := Line2D.new()
		marca.width = 1.0
		marca.default_color = Color("#79664D")
		marca.points = PackedVector2Array([Vector2(x, -HALF_SIZE.y + 12.0), Vector2(x, HALF_SIZE.y - 12.0)])
		marca.z_index = -15
		add_child(marca)
