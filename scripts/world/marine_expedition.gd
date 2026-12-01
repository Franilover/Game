extends Node2D
class_name MarineExpedition

const TERRAIN_VISUAL_SCRIPT: Script = preload("res://scripts/world/world_terrain_visual.gd")
const BOAT_VISUAL_SCRIPT: Script = preload("res://scripts/world/marine_boat_visual.gd")
const BIOMA_CANONICO_ID := "4c7ac11b-98d2-4ef8-862c-6739f5b3ccec"
const TILE_SIZE := 32
const MAP_LEFT := -64
const MAP_RIGHT := 64
const MAP_TOP := -32
const MAP_BOTTOM := 32
const FLUSH_BATCH := 512

var _terrain_renderer: Node
var _player: Node2D
var _mapa_listo: bool = false


func _ready() -> void:
	add_to_group("marine_expedition")
	call_deferred("_configurar_barco")
	call_deferred("_construir_mapa")


func _construir_mapa() -> void:
	_terrain_renderer = TERRAIN_VISUAL_SCRIPT.new()
	_terrain_renderer.name = "MarineTerrain"
	add_child(_terrain_renderer)
	var zonas_marinas: Array[int] = [4]
	_terrain_renderer.call("configurar", TILE_SIZE, zonas_marinas, true)
	await get_tree().process_frame
	_terrain_renderer.call("finalizar_preparacion_renderer")
	_terrain_renderer.call("comenzar_lote")
	var celdas_en_lote := 0
	for y in range(MAP_TOP, MAP_BOTTOM):
		for x in range(MAP_LEFT, MAP_RIGHT):
			_terrain_renderer.call(
				"set_zone",
				Vector2i(x, y),
				4,
				4,
				"Marino"
			)
			celdas_en_lote += 1
			if celdas_en_lote >= FLUSH_BATCH:
				celdas_en_lote = 0
				await get_tree().process_frame
	_terrain_renderer.call("terminar_lote")
	while bool(_terrain_renderer.call("tiene_flush_pendiente")):
		_terrain_renderer.call("procesar_flush", FLUSH_BATCH)
		await get_tree().process_frame
	_crear_limites_navegacion()
	_mapa_listo = true
	_configurar_barco()
	print("MarineExpedition: mar preparado | celdas=", (MAP_RIGHT - MAP_LEFT) * (MAP_BOTTOM - MAP_TOP))


func _crear_limites_navegacion() -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "LimitesMar"
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	add_child(cuerpo)
	var ancho := float((MAP_RIGHT - MAP_LEFT) * TILE_SIZE)
	var alto := float((MAP_BOTTOM - MAP_TOP) * TILE_SIZE)
	var centro := Vector2(
		(float(MAP_LEFT + MAP_RIGHT) * 0.5) * TILE_SIZE,
		(float(MAP_TOP + MAP_BOTTOM) * 0.5) * TILE_SIZE
	)
	_agregar_muro(cuerpo, "Oeste", Vector2(centro.x - ancho * 0.5 - 16.0, centro.y), Vector2(32.0, alto))
	_agregar_muro(cuerpo, "Este", Vector2(centro.x + ancho * 0.5 + 16.0, centro.y), Vector2(32.0, alto))
	_agregar_muro(cuerpo, "Norte", Vector2(centro.x, centro.y - alto * 0.5 - 16.0), Vector2(ancho, 32.0))
	_agregar_muro(cuerpo, "Sur", Vector2(centro.x, centro.y + alto * 0.5 + 16.0), Vector2(ancho, 32.0))


func _agregar_muro(padre: StaticBody2D, nombre: String, posicion: Vector2, tamano: Vector2) -> void:
	var forma := CollisionShape2D.new()
	forma.name = nombre
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = tamano
	forma.shape = rectangulo
	forma.position = posicion
	padre.add_child(forma)


func _configurar_barco() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_player):
		push_warning("MarineExpedition: no se encontró al jugador principal para montar el barco.")
		return
	if _player.get_node_or_null("MarineBoatVisual") != null:
		return
	var barco := BOAT_VISUAL_SCRIPT.new() as Node2D
	barco.name = "MarineBoatVisual"
	_player.add_child(barco)
	_player.move_child(barco, 0)
	barco.position = Vector2(0.0, 3.0)


func obtener_diagnostico() -> Dictionary:
	return {
		"mapa_listo": _mapa_listo,
		"jugador_montado": is_instance_valid(_player) and _player.get_node_or_null("MarineBoatVisual") != null,
		"celdas": (MAP_RIGHT - MAP_LEFT) * (MAP_BOTTOM - MAP_TOP),
		"limites_activos": get_node_or_null("LimitesMar") != null,
		"agua_animada": is_instance_valid(_terrain_renderer) and bool(_terrain_renderer.get("_agua_navegacion_activa")),
		"bioma": "Marino",
		"bioma_id": BIOMA_CANONICO_ID
	}


func _exit_tree() -> void:
	if is_instance_valid(_player):
		var barco := _player.get_node_or_null("MarineBoatVisual")
		if is_instance_valid(barco):
			barco.queue_free()
