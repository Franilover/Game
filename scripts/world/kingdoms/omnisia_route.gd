extends Node2D
## Primer tramo de Omnisia: recorrido fijo, diseñado a mano y sin generación procedural.

const TILE_SIZE := 32
const LEFT := 0
const RIGHT := 88
const TOP := -14
const BOTTOM := 14
const GRASS := 0
const PATH := 1
const FOREST := 8
const TERRAIN_VISUAL_SCRIPT: Script = preload("res://scripts/world/render/world_terrain_visual.gd")

var terrain_renderer: Node
var mapa_listo := false


func _ready() -> void:
	construir_ruta()


func construir_ruta() -> void:
	terrain_renderer = TERRAIN_VISUAL_SCRIPT.new()
	terrain_renderer.name = "TerrainRenderer"
	add_child(terrain_renderer)
	terrain_renderer.call("configurar", TILE_SIZE)
	await get_tree().process_frame
	terrain_renderer.call("finalizar_preparacion_renderer")
	terrain_renderer.call("comenzar_lote")

	# El exterior es bosque; el camino dibuja una única ruta entre claros.
	for y in range(TOP, BOTTOM + 1):
		for x in range(LEFT, RIGHT + 1):
			var zona := GRASS
			var bioma := "Pradera"
			if y <= TOP + 2 or y >= BOTTOM - 2:
				zona = FOREST
				bioma = "Bosque"
			terrain_renderer.call("set_zone", Vector2i(x, y), zona, zona, bioma)

	# Tres claros unidos por pasillos estrechos: sin bifurcaciones de mundo abierto.
	_pintar_rect(Vector2i(2, -5), Vector2i(15, 5), PATH, "Sendero")
	_pintar_rect(Vector2i(15, -2), Vector2i(27, 2), PATH, "Sendero")
	_pintar_rect(Vector2i(27, -7), Vector2i(43, 7), PATH, "Sendero")
	_pintar_rect(Vector2i(43, -2), Vector2i(58, 2), PATH, "Sendero")
	_pintar_rect(Vector2i(58, -7), Vector2i(74, 7), PATH, "Sendero")
	_pintar_rect(Vector2i(74, -2), Vector2i(86, 2), PATH, "Sendero")

	terrain_renderer.call("terminar_lote")
	while bool(terrain_renderer.call("tiene_flush_pendiente")):
		terrain_renderer.call("procesar_flush", 384)
		await get_tree().process_frame
	_crear_limites()
	mapa_listo = true


func _pintar_rect(inicio: Vector2i, fin: Vector2i, zona: int, bioma: String) -> void:
	for y in range(inicio.y, fin.y + 1):
		for x in range(inicio.x, fin.x + 1):
			terrain_renderer.call("set_zone", Vector2i(x, y), zona, zona, bioma)


func _crear_limites() -> void:
	var ancho := float((RIGHT - LEFT + 1) * TILE_SIZE)
	var alto := float((BOTTOM - TOP + 1) * TILE_SIZE)
	var centro := Vector2((LEFT + RIGHT) * TILE_SIZE * 0.5, (TOP + BOTTOM) * TILE_SIZE * 0.5)
	_crear_muro("LimiteOeste", centro + Vector2(-ancho * 0.5, 0), Vector2(48, alto))
	_crear_muro("LimiteEste", centro + Vector2(ancho * 0.5, 0), Vector2(48, alto))
	_crear_muro("LimiteNorte", centro + Vector2(0, -alto * 0.5), Vector2(ancho, 48))
	_crear_muro("LimiteSur", centro + Vector2(0, alto * 0.5), Vector2(ancho, 48))


func _crear_muro(nombre: String, posicion: Vector2, tamano: Vector2) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	cuerpo.position = posicion
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = tamano
	colision.shape = forma
	cuerpo.add_child(colision)
	add_child(cuerpo)


func obtener_limites_mapa() -> Rect2:
	return Rect2(Vector2(LEFT * TILE_SIZE, TOP * TILE_SIZE), Vector2((RIGHT - LEFT + 1) * TILE_SIZE, (BOTTOM - TOP + 1) * TILE_SIZE))
