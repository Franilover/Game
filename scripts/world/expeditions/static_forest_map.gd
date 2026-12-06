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
const STUMP_TEXTURE_PATH := "res://assets/art/props/Troncos/Tocon_Grande.png"
const FOREST_RESOURCE_STATE_KEY := "bosque_recursos_regenerables"
const FOREST_MAP_SEED: int = 31415926
const FLOWER_RESPAWN_DAYS: int = 3
const TREE_RESPAWN_DAYS: int = 14

const TERRAIN_VISUAL_SCRIPT := preload("res://scripts/world/render/world_terrain_visual.gd")
const WORLD_SPRITE_OCCLUSION_SCRIPT := preload("res://scripts/world/render/world_sprite_occlusion.gd")

var terrain_renderer: Node
var vegetation_root: Node2D
var _props_regenerables: Dictionary = {}
var _estados_regeneracion: Dictionary = {}
var _atmosfera: Node = null
var _dia_global_actual: int = 0
var _jugador_niebla: Node2D = null
var _elementos_niebla: Array[Node2D] = []
var _opacidad_niebla_original: Dictionary = {}
var _temporizador_niebla: float = 0.0
# La cámara muestra aproximadamente 480 px a cada lado; el bosque debe
# ocultar la vegetación antes de que alcance el borde de la pantalla.
const NIEBLA_INICIO: float = 220.0
const NIEBLA_FIN: float = 360.0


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
	_cargar_estados_regeneracion()
	_conectar_reloj_mundo()
	_construir_mapa()
	_crear_limites()
	_crear_sistema_occlusion_bosque()


func _process(delta: float) -> void:
	_temporizador_niebla -= delta
	if _temporizador_niebla > 0.0:
		return
	_temporizador_niebla = 0.12
	_actualizar_niebla_distancia()


func _registrar_elemento_niebla(nodo: Node2D) -> void:
	if not is_instance_valid(nodo) or _elementos_niebla.has(nodo):
		return
	_elementos_niebla.append(nodo)
	if nodo is Sprite2D:
		_opacidad_niebla_original[nodo.get_instance_id()] = (nodo as Sprite2D).self_modulate.a
	elif nodo is CanvasItem:
		_opacidad_niebla_original[nodo.get_instance_id()] = (nodo as CanvasItem).modulate.a


func _registrar_entidades_dinamicas_niebla() -> void:
	# No todos los props del bosque nacen en esta escena: WorldStreamer y
	# WorldEntityFactory crean otros durante el recorrido. Incorporarlos por
	# grupos evita que queden fuera de la niebla.
	for grupo in ["world_props", "creatures"]:
		for nodo in get_tree().get_nodes_in_group(grupo):
			if nodo is Node2D:
				_registrar_elemento_niebla(nodo as Node2D)


func _actualizar_niebla_distancia() -> void:
	_registrar_entidades_dinamicas_niebla()
	if not is_instance_valid(_jugador_niebla):
		_jugador_niebla = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador_niebla):
		return
	for indice in range(_elementos_niebla.size() - 1, -1, -1):
		var elemento := _elementos_niebla[indice]
		if not is_instance_valid(elemento):
			_elementos_niebla.remove_at(indice)
			continue
		var distancia := elemento.global_position.distance_to(_jugador_niebla.global_position)
		var factor := 1.0 - clampf((distancia - NIEBLA_INICIO) / (NIEBLA_FIN - NIEBLA_INICIO), 0.0, 1.0)
		if elemento is Sprite2D:
			var sprite := elemento as Sprite2D
			var color_sprite := sprite.self_modulate
			color_sprite.a = float(_opacidad_niebla_original.get(elemento.get_instance_id(), 1.0)) * factor
			sprite.self_modulate = color_sprite
		elif elemento is CanvasItem:
			var visual := elemento as CanvasItem
			var color := visual.modulate
			color.a = float(_opacidad_niebla_original.get(elemento.get_instance_id(), 1.0)) * factor
			visual.modulate = color
		if elemento is WorldProp:
			var colision_prop := elemento.get_node_or_null("TreeCollision/CollisionShape2D") as CollisionShape2D
			if is_instance_valid(colision_prop):
				colision_prop.set_deferred("disabled", factor <= 0.01 or not (elemento as WorldProp).interactuable)
		elif elemento is StaticBody2D:
			var colision_decorativa := elemento.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if is_instance_valid(colision_decorativa):
				colision_decorativa.set_deferred("disabled", factor <= 0.01)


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
	rng.seed = FOREST_MAP_SEED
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
	var claves_hongos_disponibles := (
		not _buscar_prop_canonico(catalogo, "hongo_marron_bosque_humedo").is_empty()
		and not _buscar_prop_canonico(catalogo, "hongo_luminoso_bosque_humedo").is_empty()
	)
	if not claves_hongos_disponibles and world_data.has_signal("props_game_actualizados"):
		await world_data.props_game_actualizados
		catalogo = world_data.obtener_props_game()
	var arbol := _buscar_prop_canonico(catalogo, "arbol_bosque_humedo")
	var flores: Array[Dictionary] = [
		_buscar_prop_canonico(catalogo, "flor_azul_bosque_humedo"),
		_buscar_prop_canonico(catalogo, "flor_morada_bosque_humedo"),
		_buscar_prop_canonico(catalogo, "flor_verde_bosque_humedo")
	]
	var hongos: Array[Dictionary] = [
		_buscar_prop_canonico(catalogo, "hongo_marron_bosque_humedo"),
		_buscar_prop_canonico(catalogo, "hongo_luminoso_bosque_humedo")
	]
	var catalogo_incompleto := arbol.is_empty()
	for flor in flores:
		if flor.is_empty():
			catalogo_incompleto = true
	for hongo in hongos:
		if hongo.is_empty():
			catalogo_incompleto = true
	if catalogo_incompleto:
		push_error("StaticForestMap: faltan props canónicos de árboles, flores u hongos del Bosque húmedo en Supabase.")
		return

	_generar_arboles(rng, 38, arbol, entity_factory, entity_manager)
	_generar_arboles_interiores(rng, 14, arbol, entity_factory, entity_manager)
	_generar_arbustos(rng, 16)
	_generar_flores(rng, 58, flores, entity_factory, entity_manager)
	_generar_hongos(rng, 72, hongos, entity_factory, entity_manager)
	_generar_tocones_decorativos(rng, 9)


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



func _generar_hongos(
	rng: RandomNumberGenerator,
	cantidad: int,
	datos_hongos: Array[Dictionary],
	factory: WorldEntityFactory,
	manager: WorldEntityManager
) -> void:
	var posiciones: Array[Vector2] = []
	var intentos := 0
	while posiciones.size() < cantidad and intentos < cantidad * 30:
		intentos += 1
		var posicion := Vector2(rng.randf_range(250.0, 4900.0), rng.randf_range(-900.0, 900.0))
		if _cerca_de_senderos(posicion, 90.0) or _demasiado_cerca_de_otras(posicion, posiciones, 48.0):
			continue
		posiciones.append(posicion)
		var indice_hongo := rng.randi_range(0, datos_hongos.size() - 1)
		var datos_hongo := datos_hongos[indice_hongo]
		var textura := _seleccionar_textura_hongo(datos_hongo, rng)
		if textura == null:
			push_warning("StaticForestMap: el prop de hongo no tiene una variante visual válida en Supabase.")
			continue
		_crear_prop_interactivo(
			"Hongo_%02d" % posiciones.size(),
			datos_hongo,
			textura,
			posicion,
			rng.randf_range(1.0, 1.35),
			factory,
			manager
		)


func _seleccionar_textura_hongo(datos_hongo: Dictionary, rng: RandomNumberGenerator) -> Texture2D:
	var propiedades_variant: Variant = datos_hongo.get("propiedades", {})
	var rutas: Array = []
	if propiedades_variant is Dictionary:
		var variantes_variant: Variant = (propiedades_variant as Dictionary).get("variantes_visual", [])
		if variantes_variant is Array:
			rutas = variantes_variant
	if rutas.is_empty():
		var ruta_base := str(datos_hongo.get("asset_path", "")).strip_edges()
		if not ruta_base.is_empty():
			rutas.append(ruta_base)
	if rutas.is_empty():
		return null

	var rutas_validas: Array[String] = []
	for ruta_variant in rutas:
		var ruta := str(ruta_variant).strip_edges()
		if ruta.begins_with("res://") and ResourceLoader.exists(ruta):
			rutas_validas.append(ruta)
	if rutas_validas.is_empty():
		return null

	var ruta_elegida := rutas_validas[rng.randi_range(0, rutas_validas.size() - 1)]
	return load(ruta_elegida) as Texture2D


func _generar_tocones_decorativos(rng: RandomNumberGenerator, cantidad: int) -> void:
	var textura_grande: Texture2D = load(STUMP_TEXTURE_PATH)
	var textura_pequena: Texture2D = load("res://assets/art/props/Troncos/Tocon_Pequeño.png")
	for indice in range(cantidad):
		var posicion := Vector2(rng.randf_range(300.0, 4750.0), rng.randf_range(-780.0, 780.0))
		if _cerca_de_senderos(posicion, 125.0):
			continue
		var textura: Texture2D = textura_grande if indice % 3 == 0 else textura_pequena
		_agregar_sprite_decorativo("ToconDecorativo_%02d" % indice, textura, posicion, rng.randf_range(0.85, 1.1))


func _cargar_estados_regeneracion() -> void:
	var flags: Dictionary = GameState.world_state.flags
	var guardado: Variant = flags.get(FOREST_RESOURCE_STATE_KEY, {})
	if guardado is Dictionary:
		_estados_regeneracion = (guardado as Dictionary).duplicate(true)
	var atmosfera := get_tree().root.find_child("WorldAtmosphere", true, false)
	if is_instance_valid(atmosfera):
		_atmosfera = atmosfera
		_actualizar_dia_global()
		if _atmosfera.has_signal("dia_cambiado"):
			var callback := Callable(self, "_al_cambiar_dia")
			if not _atmosfera.is_connected("dia_cambiado", callback):
				_atmosfera.connect("dia_cambiado", callback)


func _conectar_reloj_mundo() -> void:
	if is_instance_valid(_atmosfera):
		return
	_atmosfera = get_tree().root.find_child("WorldAtmosphere", true, false)
	if is_instance_valid(_atmosfera):
		_actualizar_dia_global()
		if _atmosfera.has_signal("dia_cambiado"):
			var callback := Callable(self, "_al_cambiar_dia")
			if not _atmosfera.is_connected("dia_cambiado", callback):
				_atmosfera.connect("dia_cambiado", callback)


func _actualizar_dia_global() -> void:
	if not is_instance_valid(_atmosfera):
		return
	var dia := int(_atmosfera.get("dia_del_anio"))
	var anio := int(_atmosfera.get("anio"))
	var dias_anio := maxi(1, int(_atmosfera.get("dias_por_anio")))
	_dia_global_actual = anio * dias_anio + dia


func _al_cambiar_dia(_dia_del_anio: int, _anio: int) -> void:
	_actualizar_dia_global()
	var cambios := false
	for clave_variant in _estados_regeneracion.keys():
		var clave := str(clave_variant)
		var estado_variant: Variant = _estados_regeneracion.get(clave, {})
		if not estado_variant is Dictionary:
			continue
		var estado := estado_variant as Dictionary
		if _dia_global_actual < int(estado.get("reaparece_en", 2147483647)):
			continue
		_estados_regeneracion.erase(clave)
		var prop_variant: Variant = _props_regenerables.get(clave)
		if prop_variant is WorldProp and is_instance_valid(prop_variant):
			var prop := prop_variant as WorldProp
			prop.call("aplicar_estado_regenerable", true, str(prop.get_meta("bosque_asset_original", "")), true)
		cambios = true
	if cambios:
		_guardar_estados_regeneracion()


func _al_recolectar_prop_bosque(prop: Node2D) -> void:
	if not is_instance_valid(prop):
		return
	var clave := str(prop.get_meta("runtime_instance_key", "")).strip_edges()
	if clave.is_empty():
		return
	_actualizar_dia_global()
	var tipo_recurso := str(prop.get_meta("bosque_tipo_recurso", "flor"))
	var dias_regeneracion := TREE_RESPAWN_DAYS if tipo_recurso == "arbol" else FLOWER_RESPAWN_DAYS
	_estados_regeneracion[clave] = {
		"tipo": tipo_recurso,
		"recolectado_en": _dia_global_actual,
		"reaparece_en": _dia_global_actual + dias_regeneracion
	}
	if tipo_recurso == "arbol":
		prop.call("aplicar_estado_regenerable", true, STUMP_TEXTURE_PATH, false)
	else:
		prop.call("aplicar_estado_regenerable", false, "", false)
	_guardar_estados_regeneracion()


func _aplicar_estado_guardado_prop(clave: String, prop: WorldProp) -> void:
	var estado_variant: Variant = _estados_regeneracion.get(clave, {})
	if not estado_variant is Dictionary:
		return
	var estado := estado_variant as Dictionary
	if _dia_global_actual >= int(estado.get("reaparece_en", 2147483647)):
		_estados_regeneracion.erase(clave)
		_guardar_estados_regeneracion()
		return
	var tipo_recurso := str(estado.get("tipo", "flor"))
	if tipo_recurso == "arbol":
		prop.call("aplicar_estado_regenerable", true, STUMP_TEXTURE_PATH, false)
	else:
		prop.call("aplicar_estado_regenerable", false, "", false)


func _guardar_estados_regeneracion() -> void:
	GameState.world_state.flags[FOREST_RESOURCE_STATE_KEY] = _estados_regeneracion.duplicate(true)
	if not GameState.active_save_id.is_empty():
		GameState.call_deferred("guardar_partida")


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
	# props_game puede clasificar el árbol como decoración. Esta marca es
	# runtime y no modifica el registro canónico de Supabase.
	datos["es_arbol_runtime"] = nombre_instancia.begins_with("Arbol")
	# La escala base procede de props_game; el factor sólo introduce una
	# variación visual pequeña sin alterar el registro canónico.
	datos["escala"] = float(datos.get("escala", 1.0)) * escala_visual
	var prop := factory.crear_prop(datos)
	if prop == null:
		push_warning("StaticForestMap: no se pudo crear el prop interactivo " + nombre_instancia)
		return
	prop.name = nombre_instancia
	if nombre_instancia.begins_with("Arbol"):
		prop.set_meta("bosque_es_arbol", true)
	if not manager.registrar_global(prop):
		factory.reciclar_prop(prop)
		push_warning("StaticForestMap: no se pudo registrar el prop interactivo " + nombre_instancia)
		return
	# Estos props viven bajo Main/Entities para ser interactivos; se etiquetan
	# por zona para retirarlos al abandonar el bioma y evitar que contaminen otros reinos.
	prop.add_to_group("bioma_bosque_vegetacion_interactiva")
	prop.set_meta("zona_vegetacion_origen", "expedicion:bosque")
	var clave_instancia := "bosque_estatico:" + nombre_instancia
	prop.set_meta("runtime_instance_key", clave_instancia)
	prop.set_meta("bosque_regenerable", true)
	var tipo_recurso := "arbol" if nombre_instancia.begins_with("Arbol") else "hongo" if nombre_instancia.begins_with("Hongo") else "flor"
	prop.set_meta("bosque_tipo_recurso", tipo_recurso)
	var ruta_original := _ruta_textura_prop(textura)
	prop.set_meta("bosque_asset_original", ruta_original)
	prop.global_position = posicion
	prop.call("_configurar_colision_arbol")
	_registrar_elemento_niebla(prop)
	_props_regenerables[clave_instancia] = prop
	if prop.has_signal("recolectado"):
		var callback := Callable(self, "_al_recolectar_prop_bosque")
		if not prop.is_connected("recolectado", callback):
			prop.connect("recolectado", callback)
	_aplicar_estado_guardado_prop(clave_instancia, prop)
	if nombre_instancia.begins_with("Arbol"):
		var sprite_arbol := prop.get_node_or_null("Sprite") as Sprite2D
		if is_instance_valid(sprite_arbol):
			sprite_arbol.add_to_group("world_sprite_occluders")
			for sistema in get_tree().get_nodes_in_group("world_sprite_occlusion_manager"):
				if is_instance_valid(sistema) and sistema.has_method("registrar_sprite"):
					sistema.call("registrar_sprite", sprite_arbol)
	prop.call("_actualizar_profundidad")


func _ruta_textura_prop(textura: Texture2D) -> String:
	if textura == null:
		return ""
	return textura.resource_path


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
	sprite.scale = Vector2.ONE * escala
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.z_as_relative = false
	var es_arbol := nombre.begins_with("Arbol")
	# La coordenada recibida es la base del tronco; el sprite se dibuja hacia arriba.
	sprite.position = posicion - (Vector2(0.0, float(textura.get_height()) * absf(escala) * 0.5) if es_arbol else Vector2.ZERO)
	sprite.z_index = clampi(1000 + int(posicion.y), 1, 4096)
	if es_arbol:
		sprite.add_to_group("world_sprite_occluders")
	vegetation_root.add_child(sprite)
	_registrar_elemento_niebla(sprite)
	if es_arbol:
		var cuerpo := StaticBody2D.new()
		cuerpo.name = nombre + "_Collision"
		cuerpo.position = posicion
		cuerpo.collision_layer = 1
		cuerpo.collision_mask = 1
		var colision := CollisionShape2D.new()
		var forma := RectangleShape2D.new()
		forma.size = Vector2(16.0, 24.0) * absf(escala)
		colision.shape = forma
		colision.position = Vector2(0.0, -12.0 * absf(escala))
		cuerpo.add_child(colision)
		vegetation_root.add_child(cuerpo)
		_registrar_elemento_niebla(cuerpo)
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
