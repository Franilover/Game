extends Node2D
class_name MarineExpedition

const BOAT_VISUAL_SCRIPT = preload("res://scripts/world/expeditions/marine_boat_visual.gd")
const WATER_NAVIGATION_SHADER = preload("res://assets/shaders/agua_marina_navegacion.gdshader")
const MARINO_TEXTURE_PATH := "res://assets/tilesets/Marino.png"
const BIOMA_CANONICO_ID := "4c7ac11b-98d2-4ef8-862c-6739f5b3ccec"
const TILE_SIZE := 32
const TILE_ATLAS_INTERIOR := Vector2i(2, 1)
const MAP_LEFT := -64
const MAP_RIGHT := 64
const MAP_TOP := -32
const MAP_BOTTOM := 32
const FLUSH_BATCH := 512

var _terrain_renderer: TileMapLayer
var _player: Node2D
var _mapa_listo: bool = false
var _agua_navegacion_activa: bool = false


func _ready() -> void:
	add_to_group("marine_expedition")
	call_deferred("_configurar_barco")
	call_deferred("_construir_mapa")


func _construir_mapa() -> void:
	var textura := load(MARINO_TEXTURE_PATH) as Texture2D
	if not is_instance_valid(textura):
		push_error("MarineExpedition: no se pudo cargar el atlas Marino.png.")
		return
	if textura.get_width() < TILE_SIZE * 4 or textura.get_height() < TILE_SIZE * 4:
		push_error("MarineExpedition: Marino.png debe contener un atlas 4x4 de tiles de 32 px.")
		return

	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = textura
	atlas.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	# Marino.png es un atlas Dual Grid 4x4. (2, 1) corresponde al tile
	# interior con sus cuatro esquinas conectadas: agua continua sin bordes.
	atlas.create_tile(TILE_ATLAS_INTERIOR)
	tile_set.add_source(atlas, 0)

	_terrain_renderer = TileMapLayer.new()
	_terrain_renderer.name = "MarineTerrain"
	_terrain_renderer.tile_set = tile_set
	_terrain_renderer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_terrain_renderer.rendering_quadrant_size = 16
	var material := ShaderMaterial.new()
	material.shader = WATER_NAVIGATION_SHADER
	_terrain_renderer.material = material
	add_child(_terrain_renderer)
	_agua_navegacion_activa = true

	var celdas_en_lote := 0
	for y in range(MAP_TOP, MAP_BOTTOM):
		for x in range(MAP_LEFT, MAP_RIGHT):
			_terrain_renderer.set_cell(Vector2i(x, y), 0, TILE_ATLAS_INTERIOR)
			celdas_en_lote += 1
			if celdas_en_lote >= FLUSH_BATCH:
				celdas_en_lote = 0
				await get_tree().process_frame

	_crear_limites_navegacion()
	_mapa_listo = true
	_configurar_barco()
	print("MarineExpedition: atlas Marino.png aplicado | celdas=", (MAP_RIGHT - MAP_LEFT) * (MAP_BOTTOM - MAP_TOP))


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
		"celdas": _terrain_renderer.get_used_cells().size() if is_instance_valid(_terrain_renderer) else 0,
		"limites_activos": get_node_or_null("LimitesMar") != null,
		"agua_animada": _agua_navegacion_activa,
		"bioma": "Marino",
		"bioma_id": BIOMA_CANONICO_ID
	}


func _exit_tree() -> void:
	if is_instance_valid(_player):
		var barco := _player.get_node_or_null("MarineBoatVisual")
		if is_instance_valid(barco):
			barco.queue_free()
