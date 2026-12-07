extends Node

const WorldMapScript = preload("res://scripts/ui/inventory/world_map.gd")


func _ready() -> void:
	var mapa := WorldMapScript.new()
	var rect_horizontal: Rect2 = mapa.call("_rect_ajustado_a_proporcion", Vector2(50, 50), Vector2(20, 20), 2.0)
	if not is_equal_approx(rect_horizontal.size.x / rect_horizontal.size.y, 2.0):
		push_error("WorldMapSpriteAspect: FAIL: el sprite horizontal perdió su proporción.")
		get_tree().quit(1)
		return
	if rect_horizontal.size != Vector2(20, 10):
		push_error("WorldMapSpriteAspect: FAIL: el sprite horizontal no se ajustó dentro del espacio disponible.")
		get_tree().quit(1)
		return

	var rect_vertical: Rect2 = mapa.call("_rect_ajustado_a_proporcion", Vector2(50, 50), Vector2(20, 20), 0.5)
	if not is_equal_approx(rect_vertical.size.x / rect_vertical.size.y, 0.5):
		push_error("WorldMapSpriteAspect: FAIL: el sprite vertical perdió su proporción.")
		get_tree().quit(1)
		return
	if rect_vertical.size != Vector2(10, 20):
		push_error("WorldMapSpriteAspect: FAIL: el sprite vertical no se ajustó dentro del espacio disponible.")
		get_tree().quit(1)
		return

	var rect_invalido: Rect2 = mapa.call("_rect_ajustado_a_proporcion", Vector2.ZERO, Vector2.ZERO, 1.0)
	if rect_invalido.size != Vector2.ZERO:
		push_error("WorldMapSpriteAspect: FAIL: no se protegió el tamaño inválido.")
		get_tree().quit(1)
		return

	var atras := Sprite2D.new()
	atras.z_index = 0
	atras.position = Vector2(0, 20)
	var delante := Sprite2D.new()
	delante.z_index = 0
	delante.position = Vector2(0, 40)
	var capa_superior := Sprite2D.new()
	capa_superior.z_index = 1
	capa_superior.position = Vector2(0, -100)
	add_child(atras)
	add_child(delante)
	add_child(capa_superior)
	var sprites: Array[Node] = [capa_superior, delante, atras]
	mapa.call("_ordenar_sprites_mapa", sprites)
	if sprites[0] != atras or sprites[1] != delante or sprites[2] != capa_superior:
		push_error("WorldMapSpriteAspect: FAIL: el orden de profundidad no respeta z_index y posición Y.")
		get_tree().quit(1)
		return

	var capa_base := TileMapLayer.new()
	capa_base.z_index = -2
	var capa_detalle := TileMapLayer.new()
	capa_detalle.z_index = 3
	var capa_intermedia := TileMapLayer.new()
	capa_intermedia.z_index = 0
	add_child(capa_base)
	add_child(capa_detalle)
	add_child(capa_intermedia)
	var capas: Array[Node] = [capa_detalle, capa_base, capa_intermedia]
	mapa.call("_ordenar_capas_terreno_mapa", capas)
	if capas[0] != capa_base or capas[1] != capa_intermedia or capas[2] != capa_detalle:
		push_error("WorldMapSpriteAspect: FAIL: las capas de terreno no respetan z_index.")
		get_tree().quit(1)
		return

	# El mapa debe recuperar la región original del atlas, no sustituirla
	# por una celda coloreada. Esto cubre la ruta usada por DisplayLayer.
	var imagen := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	var textura := ImageTexture.create_from_image(imagen)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = textura
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.create_tile(Vector2i(1, 0))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	tile_set.add_source(atlas, 0)
	var capa_atlas := TileMapLayer.new()
	capa_atlas.tile_set = tile_set
	capa_atlas.set_cell(Vector2i.ZERO, 0, Vector2i(1, 0))
	add_child(capa_atlas)
	var datos_textura: Dictionary = mapa.call("_obtener_datos_textura_celda", capa_atlas, Vector2i.ZERO)
	var region: Rect2 = datos_textura.get("region", Rect2())
	if datos_textura.get("texture") != textura or region.position != Vector2(32, 0) or region.size != Vector2(32, 32):
		push_error("WorldMapSpriteAspect: FAIL: no se recuperó la región de atlas original.")
		get_tree().quit(1)
		return

	print("WorldMapSpriteAspect: PASS horizontal=true vertical=true invalid_size=true sprite_depth_order=true terrain_layer_order=true atlas_region=true")
	mapa.free()
	get_tree().quit(0)
