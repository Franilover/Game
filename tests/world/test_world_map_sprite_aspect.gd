extends Node

const WorldMapScript = preload("res://scripts/ui/inventory/world_map.gd")


class FakeBuildingMapZone:
	extends Node2D

	var fachada: Sprite2D

	func obtener_id_edificio_mapa_en_posicion(posicion: Vector2) -> String:
		return "panaderia" if Rect2(0.0, 0.0, 1000.0, 500.0).has_point(posicion) else ""

	func obtener_id_edificio_mapa_por_sprite(sprite: Sprite2D) -> String:
		return "panaderia" if sprite == fachada else ""

class FakeBuildingSpriteZone:
	extends Node2D

	var sprite: Sprite2D

	func obtener_id_edificio_mapa_en_posicion(posicion: Vector2) -> String:
		var rect := sprite.get_rect()
		var corners := [
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]
		var bounds := Rect2()
		for index in range(corners.size()):
			var point := to_local(sprite.to_global(corners[index]))
			if index == 0:
				bounds = Rect2(point, Vector2.ZERO)
			else:
				bounds = bounds.expand(point)
		return "panaderia" if bounds.has_point(posicion) else ""


class FakeNPCMapSprite:
	extends Node2D

	var textura_frontal: Texture2D
	var textura_head: Texture2D

	func obtener_textura_mapa_frente() -> Texture2D:
		return textura_frontal

	func obtener_textura_retrato_head() -> Texture2D:
		return textura_head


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

	# El redondeo a píxel entero evita el muestreo fraccional del pixel art.
	var rect_pixel: Rect2 = mapa.call("_ajustar_rect_pixel_art", Rect2(Vector2(10.4, 20.6), Vector2(5.4, 3.2)))
	if rect_pixel.position != Vector2(10, 21) or rect_pixel.size != Vector2(5, 3):
		push_error("WorldMapSpriteAspect: FAIL: el sprite no se alineó a píxeles enteros.")
		get_tree().quit(1)
		return

	# El terreno no debe redondear cada celda por separado: las regiones
	# vecinas se solapan medio píxel para que el zoom fraccionario no deje juntas.
	var rect_terreno: Rect2 = mapa.call("_expandir_rect_terreno", Rect2(Vector2(10.25, 20.5), Vector2(31.5, 31.5)))
	if rect_terreno.position != Vector2(9.75, 20.0) or rect_terreno.size != Vector2(32.5, 32.5):
		push_error("WorldMapSpriteAspect: FAIL: las juntas del terreno no reciben solapamiento subpíxel.")
		get_tree().quit(1)
		return

	# Al acercar, la ventana de mundo se reduce (los elementos crecen en
	# pantalla) y el punto bajo el cursor permanece anclado.
	mapa.size = Vector2(400, 200)
	mapa.set("_tipo_zona", "reino_torres")
	mapa.set("_limites_mapa_fijo", Rect2(0, 0, 1000, 500))
	mapa.set("_centro_mapa_fijo", Vector2(500, 250))
	mapa.set("_zoom_mapa_fijo", 1.0)
	var vista_antes: Rect2 = mapa.call("_obtener_limites_vista", Rect2(Vector2.ZERO, mapa.size))
	var cursor := Vector2(300, 80)
	var mundo_antes := vista_antes.position + Vector2(cursor.x / mapa.size.x, cursor.y / mapa.size.y) * vista_antes.size
	mapa.call("_aplicar_zoom", 1.15, cursor)
	var vista_despues: Rect2 = mapa.call("_obtener_limites_vista", Rect2(Vector2.ZERO, mapa.size))
	var mundo_despues := vista_despues.position + Vector2(cursor.x / mapa.size.x, cursor.y / mapa.size.y) * vista_despues.size
	if vista_despues.size.x >= vista_antes.size.x or vista_despues.size.y >= vista_antes.size.y:
		push_error("WorldMapSpriteAspect: FAIL: acercar no aumenta la escala del mapa.")
		get_tree().quit(1)
		return
	if mundo_antes.distance_to(mundo_despues) > 0.01:
		push_error("WorldMapSpriteAspect: FAIL: el zoom no conserva el punto bajo el cursor.")
		get_tree().quit(1)
		return

	# El mapa debe pedir la pose frontal estable y no la hoja de caminata
	# que pueda estar activa en el Sprite2D del NPC.
	var textura_frente := ImageTexture.create_from_image(Image.create(32, 48, false, Image.FORMAT_RGBA8))
	var textura_caminata := ImageTexture.create_from_image(Image.create(128, 48, false, Image.FORMAT_RGBA8))
	var npc_prueba := FakeNPCMapSprite.new()
	npc_prueba.textura_frontal = textura_frente
	var sprite_npc := Sprite2D.new()
	sprite_npc.texture = textura_caminata
	sprite_npc.hframes = 4
	npc_prueba.add_child(sprite_npc)
	add_child(npc_prueba)
	var textura_mapa_npc: Texture2D = mapa.call("_obtener_textura_mapa_npc", npc_prueba)
	if textura_mapa_npc != textura_frente:
		push_error("WorldMapSpriteAspect: FAIL: el mapa utilizó la hoja animada en vez de la pose frontal.")
		get_tree().quit(1)
		return
	var tamano_npc_antes: Vector2 = mapa.call(
		"_obtener_tamano_marcador_npc",
		textura_frente,
		Rect2(Vector2.ZERO, Vector2(400, 200)),
		Rect2(0, 0, 1000, 500),
		npc_prueba
	)
	var tamano_npc_zoom: Vector2 = mapa.call(
		"_obtener_tamano_marcador_npc",
		textura_frente,
		Rect2(Vector2.ZERO, Vector2(400, 200)),
		Rect2(250, 125, 500, 250),
		npc_prueba
	)
	if tamano_npc_zoom.y <= tamano_npc_antes.y or not is_equal_approx(tamano_npc_antes.x / tamano_npc_antes.y, 32.0 / 48.0):
		push_error("WorldMapSpriteAspect: FAIL: el marcador NPC no conserva proporción o no acompaña al zoom.")
		get_tree().quit(1)
		return

	# El cursor se transforma a coordenadas del mundo y resuelve el edificio
	# mediante la huella real del reino, sin mover al jugador.
	var zona_falsa := FakeBuildingMapZone.new()
	var fachada_falsa := Sprite2D.new()
	fachada_falsa.texture = ImageTexture.create_from_image(Image.create(1000, 500, false, Image.FORMAT_RGBA8))
	fachada_falsa.position = Vector2(500, 250)
	zona_falsa.fachada = fachada_falsa
	zona_falsa.add_child(fachada_falsa)
	add_child(zona_falsa)
	mapa.set("_zona_fija", zona_falsa)
	mapa.set("_centro_mapa_fijo", Vector2(500, 250))
	mapa.set("_zoom_mapa_fijo", 1.0)
	mapa.call("_actualizar_edificio_hover", mapa.size * 0.5)
	if str(mapa.get("_edificio_hover_id")) != "panaderia":
		push_error("WorldMapSpriteAspect: FAIL: el cursor no detectó el edificio bajo el puntero.")
		get_tree().quit(1)
		return

	# La detección visual debe probar el mismo rectángulo escalado y ajustado
	# que se dibuja, no sólo la coordenada de origen del sprite en el mundo.
	var zona_hover := FakeBuildingMapZone.new()
	var fachada_hover := Sprite2D.new()
	fachada_hover.texture = ImageTexture.create_from_image(Image.create(96, 64, false, Image.FORMAT_RGBA8))
	fachada_hover.position = Vector2(500, 250)
	zona_hover.fachada = fachada_hover
	zona_hover.add_child(fachada_hover)
	add_child(zona_hover)
	mapa.set("_zona_fija", zona_hover)
	var rect_mapa_hover := Rect2(Vector2.ZERO, mapa.size)
	var limites_hover := Rect2(0, 0, 1000, 500)
	var centro_fachada: Vector2 = mapa.call("_punto_a_mapa", Vector2(500, 250), rect_mapa_hover, limites_hover)
	var id_hover_visual: String = mapa.call(
		"_obtener_edificio_mapa_bajo_cursor",
		centro_fachada,
		rect_mapa_hover,
		limites_hover
	)
	if id_hover_visual != "panaderia":
		push_error("WorldMapSpriteAspect: FAIL: el hover no coincide con el rectángulo visible de la fachada.")
		get_tree().quit(1)
		return
	if not is_equal_approx(float(mapa.call("_opacidad_retrato_mapa", true)), 1.0):
		push_error("WorldMapSpriteAspect: FAIL: el retrato de un NPC presente no conserva opacidad completa.")
		get_tree().quit(1)
		return
	if not is_equal_approx(float(mapa.call("_opacidad_retrato_mapa", false)), 0.35):
		push_error("WorldMapSpriteAspect: FAIL: el retrato de un NPC ausente no se atenúa.")
		get_tree().quit(1)
		return
	var textura_head_prueba := ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBA8))
	var npc_head_prueba := FakeNPCMapSprite.new()
	npc_head_prueba.textura_head = textura_head_prueba
	if mapa.call("_obtener_textura_retrato_head", npc_head_prueba) != textura_head_prueba:
		push_error("WorldMapSpriteAspect: FAIL: la ficha no solicita la textura head del personaje.")
		get_tree().quit(1)
		return

	# Un residente/trabajador que ya aparece en la primera fila no se repite
	# en «Dentro», y las secciones sin retratos no deben crear controles.
	var personaje_prueba: Dictionary = {"npc": npc_head_prueba, "nombre": "Bruna", "dentro": true, "trabajando": true}
	var principales: Array[Dictionary] = mapa.call("_filtrar_personajes_retrato", [personaje_prueba])
	var ids_principales: Dictionary = {npc_head_prueba.get_instance_id(): true}
	var dentro_filtrado: Array[Dictionary] = mapa.call("_filtrar_personajes_retrato", [personaje_prueba], ids_principales)
	if principales.size() != 1 or not dentro_filtrado.is_empty():
		push_error("WorldMapSpriteAspect: FAIL: el mismo NPC aparece duplicado entre trabajadores/residentes y dentro.")
		get_tree().quit(1)
		return
	var secciones_prueba := VBoxContainer.new()
	mapa.call("_agregar_seccion_retratos", secciones_prueba, "Dentro:", dentro_filtrado, "dentro")
	if secciones_prueba.get_child_count() != 0:
		push_error("WorldMapSpriteAspect: FAIL: se creó una sección vacía de ocupantes.")
		get_tree().quit(1)
		return
	mapa.call("_agregar_seccion_retratos", secciones_prueba, "Residentes", principales, "dentro")
	if secciones_prueba.get_child_count() != 2:
		push_error("WorldMapSpriteAspect: FAIL: una sección con retratos no creó título y fila.")
		get_tree().quit(1)
		return
	secciones_prueba.free()
	npc_head_prueba.free()
	mapa.call("_al_salir_mapa")
	if not str(mapa.get("_edificio_hover_id")).is_empty():
		push_error("WorldMapSpriteAspect: FAIL: la ficha no se ocultó al salir del mapa.")
		get_tree().quit(1)
		return

	# El hitbox de la fachada debe respetar centered=false y offset, no asumir
	# que el origen del Sprite2D es el centro de la textura.
	var zona_sprite := FakeBuildingSpriteZone.new()
	var fachada := Sprite2D.new()
	fachada.texture = ImageTexture.create_from_image(Image.create(80, 48, false, Image.FORMAT_RGBA8))
	fachada.centered = false
	fachada.offset = Vector2(-12, 7)
	fachada.position = Vector2(180, 120)
	fachada.scale = Vector2(1.5, 1.25)
	zona_sprite.sprite = fachada
	zona_sprite.add_child(fachada)
	add_child(zona_sprite)
	var rect_fachada := fachada.get_rect()
	var punto_visible := zona_sprite.to_local(fachada.to_global(rect_fachada.position + rect_fachada.size * 0.5))
	if zona_sprite.obtener_id_edificio_mapa_en_posicion(punto_visible) != "panaderia":
		push_error("WorldMapSpriteAspect: FAIL: la detección ignora el offset/centered real de la fachada.")
		get_tree().quit(1)
		return

	print("WorldMapSpriteAspect: PASS aspect=true depth=true atlas=true pixel_snap=true zoom_in=true zoom_anchor=true building_hover=true portrait_opacity=true head_portrait=true npc_front=true npc_zoom_scale=true")
	mapa.free()
	get_tree().quit(0)
