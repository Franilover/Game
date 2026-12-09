extends Node2D

const HALF_SIZE := Vector2(210.0, 140.0)
const WALL_THICKNESS := 18.0
const BUILDING_INTERIOR_STYLE_SCRIPT: Script = preload("res://scripts/world/interiors/building_interior_style.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configurar_acabado_interior()
	_crear_limites()


func _configurar_acabado_interior() -> void:
	var acabado := Node2D.new()
	acabado.name = "AcabadoArena"
	acabado.set_script(BUILDING_INTERIOR_STYLE_SCRIPT)
	acabado.z_index = -10
	add_child(acabado)
	acabado.call("configurar", "forja", HALF_SIZE * 2.0, "cuartel")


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
