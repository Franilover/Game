extends Node2D
class_name StaticForestMap

const TILE_SIZE := 32
const MAP_LEFT := 0
const MAP_RIGHT := 160
const MAP_TOP := -32
const MAP_BOTTOM := 32

const ZONE_GRASS := 0
const ZONE_DIRT := 1
const ZONE_FOREST := 8

const TREE_TEXTURE: Texture2D = preload("res://assets/art/props/Árbol.png")
const BUSH_TEXTURES: Array[Texture2D] = [
	preload("res://assets/art/props/Arbusto Mediano.png"),
	preload("res://assets/art/props/Arbusto Pequeño.png")
]
const FLOWER_TEXTURES: Array[Texture2D] = [
	preload("res://assets/art/props/Flor Azul.png"),
	preload("res://assets/art/props/Flor Morada.png"),
	preload("res://assets/art/props/Flor Verdel.png")
]

const TERRAIN_VISUAL_SCRIPT := preload("res://scripts/world/world_terrain_visual.gd")
const WORLD_SPRITE_OCCLUSION_SCRIPT := preload("res://scripts/world/world_sprite_occlusion.gd")

var terrain_renderer: Node
var vegetation_root: Node2D


func _puntos_sendero_principal() -> Array[Vector2]:
	return [
		Vector2(560, 120),
		Vector2(820, 120),
		Vector2(1080, 120),
		Vector2(1360, 40),
		Vector2(1600, -80),
		Vector2(1800, -160),
		Vector2(2080, -80),
		Vector2(2380, 20),
		Vector2(2680, 120),
		Vector2(3100, 120),
		Vector2(3600, 120),
		Vector2(4040, 120),
		Vector2(4480, 120)
	]


func _puntos_sendero_secreto() -> Array[Vector2]:
	return [
		Vector2(1800, -160),
		Vector2(1880, -300),
		Vector2(1980, -560)
	]


func _ready() -> void:
	_construir_mapa()
	_crear_limites()
	_crear_sistema_occlusion_bosque()


func _crear_sistema_occlusion_bosque() -> void:
	var sistema := WORLD_SPRITE_OCCLUSION_SCRIPT.new() as Node
	sistema.name = "WorldSpriteOcclusionBosque"
	add_child(sistema)
	sistema.call("configurar", get_tree().get_first_node_in_group("player") as Node2D)


func _construir_mapa() -> void:
	# Reutilizar el renderer canónico del mundo: crea TileMapDual, registra
	# los 16 patrones de esquina de cada atlas y compone los bordes mediante
	# el addon. No pintar TileMapLayer con un atlas_coords fijo.
	terrain_renderer = TERRAIN_VISUAL_SCRIPT.new()
	terrain_renderer.name = "TerrainRenderer"
	add_child(terrain_renderer)
	terrain_renderer.call("configurar", TILE_SIZE)

	# TileMapDual crea sus nodos Display durante _ready().
	await get_tree().process_frame
	terrain_renderer.call("finalizar_preparacion_renderer")

	# Base de pradera y anillo de bosque. Cada celda pertenece a un terreno;
	# TileMapDual resuelve automáticamente sus cuatro esquinas.
	for y in range(MAP_TOP, MAP_BOTTOM):
		for x in range(MAP_LEFT, MAP_RIGHT):
			var cell := Vector2i(x, y)
			if _es_borde_bosque(cell):
				_establecer_terreno(cell, ZONE_FOREST, "Bosque")
			else:
				_establecer_terreno(cell, ZONE_GRASS, "Pradera")

	# Sendero principal: se pinta como zona Tierra dentro del terreno de
	# pradera; las uniones se resuelven por el mismo DualGrid.
	_pintar_sendero(_puntos_sendero_principal(), 1)

	# Desvío opcional hacia el claro escondido.
	_pintar_sendero(_puntos_sendero_secreto(), 0)

	# set_zone registra las celdas y las fronteras dirty. Procesar el Display
	# por tandas entre frames evita un único flush gigante al entrar.
	while bool(terrain_renderer.call("tiene_flush_pendiente")):
		terrain_renderer.call("procesar_flush", 512)
		await get_tree().process_frame

	_crear_vegetacion_aleatoria()


func _establecer_terreno(cell: Vector2i, zone: int, bioma: String) -> void:
	terrain_renderer.call("set_zone", cell, zone, zone, bioma)

func _crear_vegetacion_aleatoria() -> void:
	vegetation_root = Node2D.new()
	vegetation_root.name = "Vegetacion"
	add_child(vegetation_root)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var generador := get_parent().get_node_or_null("WorldGenerator") as WorldGenerator
	if generador == null:
		# Permite probar el mapa aislado en el contrato visual; la escena real
		# siempre incluye WorldGenerator y usa props interactivos canónicos.
		_generar_vegetacion_decorativa_fallback(rng)
		return
	if not generador.is_world_ready():
		await generador.mundo_inicializado

	var world_data := generador.get("_world_data") as WorldDataService
	var entity_factory := generador.entity_factory
	var entity_manager := generador.entity_manager
	if world_data == null or entity_factory == null or entity_manager == null:
		push_error("StaticForestMap: los servicios de entidades del bosque no están listos.")
		return

	var catalogo := world_data.obtener_props_game()
	var arbol := _buscar_prop_canonico(catalogo, "arbol_bosque_humedo")
	var flores: Array[Dictionary] = [
		_buscar_prop_canonico(catalogo, "flor_azul_bosque_humedo"),
		_buscar_prop_canonico(catalogo, "flor_morada_bosque_humedo"),
		_buscar_prop_canonico(catalogo, "flor_verde_bosque_humedo")
	]
	var catalogo_incompleto := arbol.is_empty()
	for flor in flores:
		if flor.is_empty():
			catalogo_incompleto = true
	if catalogo_incompleto:
		push_error("StaticForestMap: faltan props canónicos de árboles o flores del Bosque húmedo en Supabase.")
		return

	_generar_arboles(rng, 38, arbol, entity_factory, entity_manager)
	_generar_arboles_interiores(rng, 14, arbol, entity_factory, entity_manager)
	_generar_arbustos(rng, 16)
	_generar_flores(rng, 58, flores, entity_factory, entity_manager)


func _generar_arboles(rng: RandomNumberGenerator, cantidad: int, datos_arbol: Dictionary, factory: WorldEntityFactory, manager: WorldEntityManager) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 40:
		intentos += 1
		var lado := rng.randi_range(0, 3)
		var posicion := Vector2.ZERO
		match lado:
			0:
				posicion = Vector2(rng.randf_range(220.0, 4900.0), rng.randf_range(-980.0, -850.0))
			1:
				posicion = Vector2(rng.randf_range(220.0, 4900.0), rng.randf_range(850.0, 980.0))
			2:
				posicion = Vector2(rng.randf_range(190.0, 310.0), rng.randf_range(-820.0, 820.0))
			3:
				posicion = Vector2(rng.randf_range(4810.0, 4930.0), rng.randf_range(-820.0, 820.0))
		if _cerca_de_senderos(posicion, 145.0):
			continue
		if _demasiado_cerca_de_otras(posicion, posiciones, 105.0):
			continue
		posiciones.append(posicion)
		_crear_prop_interactivo("Arbol_%02d" % posiciones.size(), datos_arbol, TREE_TEXTURE, posicion, rng.randf_range(0.9, 1.1), factory, manager)


func _generar_arboles_interiores(rng: RandomNumberGenerator, cantidad: int, datos_arbol: Dictionary, factory: WorldEntityFactory, manager: WorldEntityManager) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 45:
		intentos += 1
		var posicion := Vector2(rng.randf_range(320.0, 4800.0), rng.randf_range(-790.0, 790.0))
		if _cerca_de_senderos(posicion, 190.0):
			continue
		if _demasiado_cerca_de_otras(posicion, posiciones, 185.0):
			continue
		posiciones.append(posicion)
		_crear_prop_interactivo("ArbolInterior_%02d" % posiciones.size(), datos_arbol, TREE_TEXTURE, posicion, rng.randf_range(0.9, 1.1), factory, manager)


func _generar_arbustos(rng: RandomNumberGenerator, cantidad: int) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 30:
		intentos += 1
		var posicion := Vector2(rng.randf_range(320.0, 4800.0), rng.randf_range(-790.0, 790.0))
		if _cerca_de_senderos(posicion, 115.0) or _demasiado_cerca_de_otras(posicion, posiciones, 100.0):
			continue
		posiciones.append(posicion)
		var textura: Texture2D = BUSH_TEXTURES[rng.randi_range(0, BUSH_TEXTURES.size() - 1)]
		_agregar_sprite_decorativo("Arbusto_%02d" % posiciones.size(), textura, posicion, rng.randf_range(0.72, 0.94))


func _generar_flores(rng: RandomNumberGenerator, cantidad: int, datos_flores: Array[Dictionary], factory: WorldEntityFactory, manager: WorldEntityManager) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 35:
		intentos += 1
		var posicion := Vector2(rng.randf_range(330.0, 4790.0), rng.randf_range(-790.0, 790.0))
		if _cerca_de_senderos(posicion, 100.0) or _demasiado_cerca_de_otras(posicion, posiciones, 66.0):
			continue
		posiciones.append(posicion)
		var indice_flor := rng.randi_range(0, datos_flores.size() - 1)
		var textura: Texture2D = FLOWER_TEXTURES[indice_flor]
		_crear_prop_interactivo("Flor_%02d" % posiciones.size(), datos_flores[indice_flor], textura, posicion, rng.randf_range(0.9, 1.1), factory, manager)


func _generar_vegetacion_decorativa_fallback(rng: RandomNumberGenerator) -> void:
	_generar_arboles_decorativos_fallback(rng, 38)
	_generar_arboles_interiores_decorativos_fallback(rng, 14)
	_generar_arbustos(rng, 16)
	_generar_flores_decorativas_fallback(rng, 58)


func _generar_arboles_decorativos_fallback(rng: RandomNumberGenerator, cantidad: int) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 40:
		intentos += 1
		var posicion := Vector2(rng.randf_range(220.0, 4900.0), rng.randf_range(-980.0, 980.0))
		if _cerca_de_senderos(posicion, 145.0) or _demasiado_cerca_de_otras(posicion, posiciones, 105.0):
			continue
		posiciones.append(posicion)
		_agregar_sprite_decorativo("Arbol_%02d" % posiciones.size(), TREE_TEXTURE, posicion, rng.randf_range(1.8, 2.2))


func _generar_arboles_interiores_decorativos_fallback(rng: RandomNumberGenerator, cantidad: int) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 45:
		intentos += 1
		var posicion := Vector2(rng.randf_range(320.0, 4800.0), rng.randf_range(-790.0, 790.0))
		if _cerca_de_senderos(posicion, 190.0) or _demasiado_cerca_de_otras(posicion, posiciones, 185.0):
			continue
		posiciones.append(posicion)
		_agregar_sprite_decorativo("ArbolInterior_%02d" % posiciones.size(), TREE_TEXTURE, posicion, rng.randf_range(1.8, 2.2))


func _generar_flores_decorativas_fallback(rng: RandomNumberGenerator, cantidad: int) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 35:
		intentos += 1
		var posicion := Vector2(rng.randf_range(330.0, 4790.0), rng.randf_range(-790.0, 790.0))
		if _cerca_de_senderos(posicion, 100.0) or _demasiado_cerca_de_otras(posicion, posiciones, 66.0):
			continue
		posiciones.append(posicion)
		var textura: Texture2D = FLOWER_TEXTURES[rng.randi_range(0, FLOWER_TEXTURES.size() - 1)]
		_agregar_sprite_decorativo("Flor_%02d" % posiciones.size(), textura, posicion, rng.randf_range(0.9, 1.1))


func _buscar_prop_canonico(catalogo: Array[Dictionary], clave: String) -> Dictionary:
	for prop in catalogo:
		if str(prop.get("clave", "")).strip_edges() == clave and bool(prop.get("activo", true)):
			return prop.duplicate(true)
	return {}


func _crear_prop_interactivo(
	nombre_instancia: String,
	datos_canonicos: Dictionary,
	textura: Texture2D,
	posicion: Vector2,
	escala_visual: float,
	factory: WorldEntityFactory,
	manager: WorldEntityManager
) -> void:
	var datos := datos_canonicos.duplicate(true)
	datos["asset_path"] = _ruta_textura_prop(textura)
	# La escala base procede de props_game; el factor sólo introduce una
	# variación visual pequeña sin alterar el registro canónico.
	datos["escala"] = float(datos.get("escala", 1.0)) * escala_visual
	var prop := factory.crear_prop(datos)
	if prop == null:
		push_warning("StaticForestMap: no se pudo crear el prop interactivo " + nombre_instancia)
		return
	prop.name = nombre_instancia
	if not manager.registrar_global(prop):
		factory.reciclar_prop(prop)
		push_warning("StaticForestMap: no se pudo registrar el prop interactivo " + nombre_instancia)
		return
	# Estos props viven bajo Main/Entities para ser interactivos; se etiquetan
	# por zona para retirarlos al abandonar el bioma y evitar que contaminen otros reinos.
	prop.add_to_group("bioma_bosque_vegetacion_interactiva")
	prop.set_meta("zona_vegetacion_origen", "expedicion:bosque")
	prop.set_meta("runtime_instance_key", "bosque_estatico:" + nombre_instancia)
	prop.global_position = posicion
	if nombre_instancia.begins_with("Arbol"):
		var sprite_arbol := prop.get_node_or_null("Sprite") as Sprite2D
		if is_instance_valid(sprite_arbol):
			sprite_arbol.add_to_group("world_sprite_occluders")
			for sistema in get_tree().get_nodes_in_group("world_sprite_occlusion_manager"):
				if is_instance_valid(sistema) and sistema.has_method("registrar_sprite"):
					sistema.call("registrar_sprite", sprite_arbol)
	prop.call("_actualizar_profundidad")


func _ruta_textura_prop(textura: Texture2D) -> String:
	if textura == TREE_TEXTURE:
		return "res://assets/art/props/Árbol.png"
	if textura == FLOWER_TEXTURES[0]:
		return "res://assets/art/props/Flor Azul.png"
	if textura == FLOWER_TEXTURES[1]:
		return "res://assets/art/props/Flor Morada.png"
	return "res://assets/art/props/Flor Verdel.png"


func _cerca_de_senderos(posicion: Vector2, distancia_minima: float) -> bool:
	for puntos in [_puntos_sendero_principal(), _puntos_sendero_secreto()]:
		for indice in range(puntos.size() - 1):
			var cercano := Geometry2D.get_closest_point_to_segment(posicion, puntos[indice], puntos[indice + 1])
			if posicion.distance_to(cercano) < distancia_minima:
				return true
	return false


func _demasiado_cerca_de_otras(posicion: Vector2, existentes: Array[Vector2], distancia_minima: float) -> bool:
	for otra in existentes:
		if posicion.distance_to(otra) < distancia_minima:
			return true
	return false


func _agregar_sprite_decorativo(nombre: String, textura: Texture2D, posicion: Vector2, escala: float) -> void:
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = Vector2.ONE * escala
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.z_as_relative = false
	sprite.z_index = clampi(1000 + int(posicion.y), 1, 4096)
	if nombre.begins_with("Arbol"):
		sprite.add_to_group("world_sprite_occluders")
	vegetation_root.add_child(sprite)
	if sprite.is_in_group("world_sprite_occluders"):
		for sistema in get_tree().get_nodes_in_group("world_sprite_occlusion_manager"):
			if is_instance_valid(sistema) and sistema.has_method("registrar_sprite"):
				sistema.call("registrar_sprite", sprite)




func _es_borde_bosque(cell: Vector2i) -> bool:
	return (
		cell.x < MAP_LEFT + 5
		or cell.x >= MAP_RIGHT - 5
		or cell.y < MAP_TOP + 5
		or cell.y >= MAP_BOTTOM - 5
	)


func _pintar_sendero(puntos: Array[Vector2], ancho: int) -> void:
	if puntos.size() < 2:
		return
	for i in range(puntos.size() - 1):
		var inicio := puntos[i]
		var fin := puntos[i + 1]
		var pasos := maxi(1, int(ceil(inicio.distance_to(fin) / float(TILE_SIZE * 0.45))))
		for paso in range(pasos + 1):
			var posicion := inicio.lerp(fin, float(paso) / float(pasos))
			var centro := Vector2i(roundi(posicion.x / TILE_SIZE), roundi(posicion.y / TILE_SIZE))
			for y in range(-ancho, ancho + 1):
				for x in range(-ancho, ancho + 1):
					if Vector2(x, y).length() > float(ancho) + 0.35:
						continue
					var cell := centro + Vector2i(x, y)
					if (
						cell.x >= MAP_LEFT + 5
						and cell.x < MAP_RIGHT - 5
						and cell.y >= MAP_TOP + 5
						and cell.y < MAP_BOTTOM - 5
				):
						_establecer_terreno(cell, ZONE_DIRT, "Tierra")


func _crear_limites() -> void:
	var izquierda := float(MAP_LEFT * TILE_SIZE)
	var derecha := float(MAP_RIGHT * TILE_SIZE)
	var arriba := float(MAP_TOP * TILE_SIZE)
	var abajo := float(MAP_BOTTOM * TILE_SIZE)
	_crear_muro("LimiteOeste", Vector2(izquierda, (arriba + abajo) * 0.5), Vector2(64, abajo - arriba))
	_crear_muro("LimiteEste", Vector2(derecha, (arriba + abajo) * 0.5), Vector2(64, abajo - arriba))
	_crear_muro("LimiteNorte", Vector2((izquierda + derecha) * 0.5, arriba), Vector2(derecha - izquierda, 64))
	_crear_muro("LimiteSur", Vector2((izquierda + derecha) * 0.5, abajo), Vector2(derecha - izquierda, 64))


func _crear_muro(nombre: String, posicion: Vector2, tamano: Vector2) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	cuerpo.position = posicion
	var colision := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = tamano
	colision.shape = rectangulo
	cuerpo.add_child(colision)
	add_child(cuerpo)


func obtener_limites_mapa() -> Rect2:
	return Rect2(
		Vector2(MAP_LEFT * TILE_SIZE, MAP_TOP * TILE_SIZE),
		Vector2((MAP_RIGHT - MAP_LEFT) * TILE_SIZE, (MAP_BOTTOM - MAP_TOP) * TILE_SIZE)
	)
