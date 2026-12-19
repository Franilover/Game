extends Node
class_name GarliaWorldItems


const WORLD_ITEM_SCENE: PackedScene = preload("res://scenes/world/entities/world_item.tscn")


const MAX_OBJECTOS_EN_MUNDO: int = 3
const CATALOG_CACHE_PATH: String = "user://cache/items_game.json"
const RECIPES_CACHE_PATH: String = "user://cache/recetas_game.json"
const DROPS_CACHE_PATH: String = "user://cache/criatura_drops.json"
const EXEMPLARES_CACHE_PATH: String = "user://cache/item_ejemplares.json"
const BUNDLED_CATALOGS_PATH := "res://data/offline_gameplay_catalogs.json"
const MAX_RECIPES_RETRIES: int = 3
const INTERVALO_REINTENTO_OFFLINE: float = 30.0
const INTERVALO_ACTUALIZACION_CATALOGOS: float = 300.0
const MAX_CATALOG_RETRIES: int = 3
const CATALOG_RETRY_DELAY: float = 1.5


signal catalogo_cargado(items: Array)
signal recetas_cargadas(recetas: Array)
signal carga_fallida(mensaje: String)
signal objeto_recogido(datos: Dictionary)
signal drops_generados(drops: Array)
signal ejemplares_cargados(ejemplares: Array)


var _request_id_catalogo: int = -1
var _request_id_recetas: int = -1
var _request_id_drops: int = -1
var _request_id_ejemplares: int = -1
var _timer_actualizacion_catalogos: Timer

var _cargando: bool = false
var _intentos_catalogo: int = 0
var _intentos_recetas: int = 0
var _intentos_catalogo_drops: int = 0
var _aviso_catalogo_ausente_emitido: bool = false
var _aviso_recetas_ausentes_emitido: bool = false
var _aviso_drops_ausentes_emitido: bool = false
var _cargando_recetas: bool = false
var _cargando_drops: bool = false
var _cargando_ejemplares: bool = false
var _procesando_drop_actual: bool = false
var _cola_drops: Array[Dictionary] = []
var _reglas_drops_por_criatura: Dictionary = {}
var drops_disponibles: bool = false

var catalogo: Array[Dictionary] = []
var catalogo_disponible: bool = false
var origen_catalogo: String = ""
var recetas: Array[Dictionary] = []
var recetas_disponibles: bool = false
var origen_recetas: String = ""
var _items_por_id: Dictionary = {}
var _items_por_nombre: Dictionary = {}
var _items_por_prop_id: Dictionary = {}
var ejemplares: Array[Dictionary] = []
var _ejemplares_por_id: Dictionary = {}
var ejemplares_disponibles: bool = false

var _objetos_generados_en_escena: bool = false
var _generacion_habilitada: bool = true

var _posicion_drops_pendiente: Vector2 = Vector2.ZERO
var _player: Player = null
var _inventory: GarliaInventory = null
var _entities_root: Node = null
var _entity_manager: WorldEntityManager = null
var _world_context: WorldContext = null
var _mission_manager: MissionManagerService = null
var _world_items: Array[Node2D] = []

var _debug_performance_node: Node = null

func configurar_dependencias(jugador: Player, inventario: GarliaInventory, entities_root: Node, entity_manager: WorldEntityManager, world_context: WorldContext, mission_manager: MissionManagerService) -> void:
	var root_cambio := _entities_root != entities_root
	_player = jugador
	_inventory = inventario
	_entities_root = entities_root
	_entity_manager = entity_manager
	_world_context = world_context
	_mission_manager = mission_manager
	if root_cambio:
		_objetos_generados_en_escena = false
		_world_items.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if not SupabaseClient.request_completed.is_connected(_al_respuesta_catalogos):
		SupabaseClient.request_completed.connect(_al_respuesta_catalogos)
	catalogo_cargado.connect(_al_catalogo_disponible_para_drops)

	_cargar_catalogo_local()
	_cargar_recetas_local()
	_cargar_drops_local()
	_cargar_ejemplares_local()
	call_deferred("cargar_catalogo")
	call_deferred("cargar_recetas")
	call_deferred("cargar_drops")
	call_deferred("cargar_ejemplares")
	_timer_actualizacion_catalogos = Timer.new()
	_timer_actualizacion_catalogos.one_shot = true
	_timer_actualizacion_catalogos.wait_time = INTERVALO_ACTUALIZACION_CATALOGOS
	add_child(_timer_actualizacion_catalogos)
	_timer_actualizacion_catalogos.timeout.connect(_actualizar_catalogos_periodicamente)
	_timer_actualizacion_catalogos.start()


func establecer_generacion_habilitada(habilitada: bool) -> void:
	_generacion_habilitada = habilitada
	if not habilitada:
		_objetos_generados_en_escena = true
	else:
		_objetos_generados_en_escena = false


func _process(_delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	_procesar_frame(_delta)
	_registrar_medicion_rendimiento("WorldItems/Process", inicio_usec)


func _procesar_frame(delta: float) -> void:
	if not _generacion_habilitada:
		return
	if catalogo.is_empty() or _objetos_generados_en_escena:
		return
	if _player == null or not is_instance_valid(_player):
		return
	if _entities_root == null or not is_instance_valid(_entities_root):
		return
	_generar_objetos_en_mundo(_player)



func cargar_catalogo() -> void:
	if _cargando:
		return

	_cargando = true
	_intentos_catalogo += 1

	var consulta := (
		"select=item_id,tipo,max_stack,propiedades,"
		+ "categoria:categorias_items_game!items_game_categoria_clave_fkey(clave,nombre,descripcion,orden),"
		+ "item:items!inner("
		+ "id,nombre,descripcion,descripcion_detallada,origen,"
		+ "propiedades_fisicas,estado_fisico,"
		+ "geometria_fisica,material_id,creador_id,"
		+ "tipo_objeto:worldbuilder_tipos_objeto!items_tipo_objeto_id_fkey("
		+ "id,clave,nombre_humano,categoria_canonica,plantilla_id,"
		+ "plantilla:plantillas_geometricas!worldbuilder_tipos_objeto_plantilla_id_fkey(categoria)"
		+ ")"
		+ ")"
	)
	_request_id_catalogo = SupabaseClient.get_rest("items_game", consulta)
	if _request_id_catalogo < 0:
		_cargando = false
		_cargar_catalogo_reintentando("SupabaseClient no pudo iniciar la consulta de items_game.")


func _cargar_catalogo_reintentando(mensaje: String) -> void:
	if _intentos_catalogo >= MAX_CATALOG_RETRIES:
		carga_fallida.emit(mensaje)
		if not catalogo_disponible and not _aviso_catalogo_ausente_emitido:
			push_warning("GarliaWorldItems: no hay catálogo local utilizable y Supabase no respondió tras " + str(MAX_CATALOG_RETRIES) + " intentos. " + mensaje)
			_aviso_catalogo_ausente_emitido = true
		await get_tree().create_timer(INTERVALO_REINTENTO_OFFLINE).timeout
		if is_inside_tree() and not _cargando:
			_intentos_catalogo = 0
			cargar_catalogo()
		return

	await get_tree().create_timer(CATALOG_RETRY_DELAY).timeout
	if is_inside_tree() and not _cargando:
		cargar_catalogo()


func _al_respuesta_catalogos(
	request_id: int,
	resultado: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	if request_id == _request_id_catalogo:
		_request_id_catalogo = -1
		_al_recibir_catalogo(resultado, response_code, headers, body)
	elif request_id == _request_id_recetas:
		_request_id_recetas = -1
		_al_recibir_recetas(resultado, response_code, headers, body)
	elif request_id == _request_id_drops:
		_request_id_drops = -1
		_al_recibir_drops(resultado, response_code, headers, body)
	elif request_id == _request_id_ejemplares:
		_request_id_ejemplares = -1
		_al_recibir_ejemplares(resultado, response_code, headers, body)


func _al_recibir_catalogo(
	resultado: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	_cargando = false

	if resultado != HTTPRequest.RESULT_SUCCESS:
		var mensaje := (
			"Falló la conexión con Supabase. Resultado: "
			+ str(resultado)
		)
		_cargar_catalogo_reintentando(mensaje)
		return

	var texto := body.get_string_from_utf8()

	if response_code < 200 or response_code >= 300:
		var mensaje := (
			"Supabase respondió HTTP "
			+ str(response_code)
		)
		_cargar_catalogo_reintentando(mensaje)
		return

	var datos: Variant = JSON.parse_string(texto)

	if not datos is Array:
		var mensaje := "Supabase devolvió una respuesta de catálogo inválida."
		_cargar_catalogo_reintentando(mensaje)
		return

	_intentos_catalogo = 0
	_procesar_catalogo(datos, "Supabase", true)


func _cargar_catalogo_local() -> void:
	var datos := _leer_cache_catalogo(CATALOG_CACHE_PATH)
	var origen := "caché local"
	if datos.is_empty():
		datos = _leer_catalogo_incluido("items_game")
		origen = "snapshot incluido"
	if datos.is_empty():
		return
	_procesar_catalogo(datos, origen, false)


func _procesar_catalogo(datos: Array, origen: String, guardar_cache: bool) -> void:
	var catalogo_nuevo: Array[Dictionary] = []

	for fila in datos:
		if not fila is Dictionary:
			continue

		var fila_game := fila as Dictionary
		var item_variant: Variant = fila_game.get("item", null)
		if not item_variant is Dictionary:
			continue

		var item := (item_variant as Dictionary).duplicate(true)
		item["item_id"] = str(fila_game.get("item_id", item.get("id", "")))
		var tipo_objeto_variant: Variant = fila_game.get("tipo_objeto", item.get("tipo_objeto", null))
		if tipo_objeto_variant is Dictionary:
			item["tipo_objeto"] = (tipo_objeto_variant as Dictionary).duplicate(true)
		else:
			item["tipo_objeto"] = {}
		item["tipo"] = str(fila_game.get("tipo", ""))
		item["max_stack"] = maxi(1, int(fila_game.get("max_stack", 1)))

		var propiedades: Variant = fila_game.get("propiedades", {})
		item["propiedades_game"] = (propiedades as Dictionary).duplicate(true) if propiedades is Dictionary else {}

		var categoria_variant: Variant = fila_game.get("categoria", null)
		if categoria_variant is Dictionary:
			item["categoria"] = (categoria_variant as Dictionary).duplicate(true)
			item["categoria_clave"] = str((categoria_variant as Dictionary).get("clave", ""))
		else:
			item["categoria"] = {}
			item["categoria_clave"] = ""

		catalogo_nuevo.append(item)

	if catalogo_nuevo.is_empty() and not datos.is_empty():
		push_warning("GarliaWorldItems: " + origen + " no contiene objetos interpretables; se conserva el catálogo anterior.")
		return

	catalogo = catalogo_nuevo
	_items_por_id.clear()
	_items_por_nombre.clear()
	_items_por_prop_id.clear()
	for item in catalogo:
		var id := str(item.get("item_id", item.get("id", ""))).strip_edges()
		var nombre := str(item.get("nombre", "")).strip_edges().to_lower()
		if not id.is_empty():
			_items_por_id[id] = item
		if not nombre.is_empty():
			_items_por_nombre[nombre] = item
		var propiedades_variant: Variant = item.get("propiedades_game", {})
		if propiedades_variant is Dictionary:
			var prop_id := str((propiedades_variant as Dictionary).get("prop_id", "")).strip_edges()
			if not prop_id.is_empty():
				_items_por_prop_id[prop_id] = item
	catalogo_disponible = true
	origen_catalogo = origen
	_aviso_catalogo_ausente_emitido = false

	if guardar_cache:
		_guardar_cache_catalogo(CATALOG_CACHE_PATH, datos, "objetos")

	catalogo_cargado.emit(catalogo.duplicate(true))


func _guardar_cache_catalogo(ruta: String, datos: Array, etiqueta: String) -> void:
	var directorio := ProjectSettings.globalize_path("user://cache")
	var error_directorio := DirAccess.make_dir_recursive_absolute(directorio)
	if error_directorio != OK:
		push_warning("GarliaWorldItems: no se pudo crear la carpeta de caché (%s)." % str(error_directorio))
		return
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if archivo == null:
		push_warning("GarliaWorldItems: no se pudo guardar caché de %s (%s)." % [etiqueta, str(FileAccess.get_open_error())])
		return
	archivo.store_string(JSON.stringify({
		"version": 1,
		"actualizado_en": Time.get_datetime_string_from_system(true),
		"datos": datos
	}))
	archivo.close()


func _leer_catalogo_incluido(clave: String) -> Array:
	if not FileAccess.file_exists(BUNDLED_CATALOGS_PATH):
		return []
	var archivo := FileAccess.open(BUNDLED_CATALOGS_PATH, FileAccess.READ)
	if archivo == null:
		return []
	var datos: Variant = JSON.parse_string(archivo.get_as_text())
	archivo.close()
	if not datos is Dictionary:
		return []
	var registros: Variant = (datos as Dictionary).get(clave, [])
	if not registros is Array:
		return []
	return (registros as Array).duplicate(true)


func _leer_cache_catalogo(ruta: String) -> Array:
	if not FileAccess.file_exists(ruta):
		return []
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		push_warning("GarliaWorldItems: no se pudo abrir caché %s." % ruta)
		return []
	var texto := archivo.get_as_text()
	archivo.close()
	var datos: Variant = JSON.parse_string(texto)
	if datos is Array:
		return datos
	if datos is Dictionary:
		var contenido: Variant = (datos as Dictionary).get("datos", [])
		if contenido is Array:
			return contenido
	push_warning("GarliaWorldItems: caché inválida en %s." % ruta)
	return []


func cargar_recetas() -> void:
	if _cargando_recetas:
		return
	_cargando_recetas = true
	_intentos_recetas += 1
	var consulta := "select=id,nombre,descripcion,categoria,ingredientes,resultado,propiedades&order=nombre.asc"
	_request_id_recetas = SupabaseClient.get_rest("recetas_game", consulta)
	if _request_id_recetas < 0:
		_cargando_recetas = false
		_reintentar_recetas("SupabaseClient no pudo iniciar la consulta de recetas.")


func _cargar_recetas_local() -> void:
	var snapshot := _leer_catalogo_incluido("recetas_game")
	var datos := _leer_cache_catalogo(RECIPES_CACHE_PATH)
	var origen := "caché local"
	if datos.is_empty():
		datos = snapshot
		origen = "snapshot incluido"
	if datos.is_empty():
		return
	# Una caché vieja podía conservar las recetas, pero no sus metadatos de
	# edificio/actividad. El snapshot incluido corrige sólo las recetas de Forja
	# y añade las que falten, sin reemplazar otros datos de la caché.
	if not snapshot.is_empty():
		datos = fusionar_metadatos_forja_en_cache(datos, snapshot)
	_procesar_recetas(datos, origen, false)


static func fusionar_metadatos_forja_en_cache(cache: Array, snapshot: Array) -> Array[Dictionary]:
	var canonicas: Dictionary = {}
	for fila_variant in snapshot:
		if not fila_variant is Dictionary:
			continue
		var fila := fila_variant as Dictionary
		var propiedades_variant: Variant = fila.get("propiedades", {})
		if not propiedades_variant is Dictionary:
			continue
		var propiedades := propiedades_variant as Dictionary
		if str(propiedades.get("edificio_id", "")).strip_edges().to_lower() != "forja":
			continue
		if str(propiedades.get("actividad_clave", "")).strip_edges().to_lower() != "forjar":
			continue
		var item_id := str(fila.get("id", "")).strip_edges()
		if not item_id.is_empty():
			canonicas[item_id] = fila.duplicate(true)

	var resultado: Array[Dictionary] = []
	var presentes: Dictionary = {}
	for fila_variant in cache:
		if not fila_variant is Dictionary:
			continue
		var fila := (fila_variant as Dictionary).duplicate(true)
		var item_id := str(fila.get("id", "")).strip_edges()
		if canonicas.has(item_id):
			var canonica: Dictionary = canonicas[item_id]
			var propiedades_variant: Variant = canonica.get("propiedades", {})
			if propiedades_variant is Dictionary:
				fila["propiedades"] = (propiedades_variant as Dictionary).duplicate(true)
			presentes[item_id] = true
		resultado.append(fila)

	# Si la caché se creó antes de que existieran recetas de Forja, incorpora
	# los registros canónicos ausentes para que el juego nunca pierda el catálogo.
	for item_id_variant in canonicas.keys():
		var item_id := str(item_id_variant)
		if presentes.has(item_id):
			continue
		resultado.append((canonicas[item_id] as Dictionary).duplicate(true))
	return resultado


func _al_recibir_recetas(resultado: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_cargando_recetas = false
	var texto := body.get_string_from_utf8()
	if resultado != HTTPRequest.RESULT_SUCCESS:
		_reintentar_recetas("falló conexión: " + str(resultado))
		return
	if response_code < 200 or response_code >= 300:
		_reintentar_recetas("HTTP " + str(response_code) + ": " + texto.left(400))
		return
	var datos: Variant = JSON.parse_string(texto)
	if not datos is Array:
		_reintentar_recetas("respuesta JSON de recetas inválida")
		return
	_procesar_recetas(datos as Array, "Supabase", true)


func _procesar_recetas(datos: Array, origen: String, guardar_cache: bool) -> void:
	var nuevas: Array[Dictionary] = []
	for fila in datos:
		if fila is Dictionary:
			nuevas.append((fila as Dictionary).duplicate(true))
	if nuevas.is_empty() and not datos.is_empty():
		push_warning("GarliaWorldItems: la respuesta de " + origen + " no contiene recetas interpretables.")
		return
	recetas = nuevas
	recetas_disponibles = true
	origen_recetas = origen
	_aviso_recetas_ausentes_emitido = false
	if guardar_cache:
		_guardar_cache_catalogo(RECIPES_CACHE_PATH, datos, "recetas")
	_intentos_recetas = 0
	recetas_cargadas.emit(obtener_recetas())


func _reintentar_recetas(mensaje: String) -> void:
	if _intentos_recetas >= MAX_RECIPES_RETRIES:
		if not recetas_disponibles and not _aviso_recetas_ausentes_emitido:
			push_warning("GarliaWorldItems: no hay recetas locales utilizables y no se pudieron cargar tras " + str(MAX_RECIPES_RETRIES) + " intentos. " + mensaje)
			_aviso_recetas_ausentes_emitido = true
		await get_tree().create_timer(INTERVALO_REINTENTO_OFFLINE).timeout
		if is_inside_tree() and not _cargando_recetas:
			_intentos_recetas = 0
			cargar_recetas()
		return
	await get_tree().create_timer(CATALOG_RETRY_DELAY * float(_intentos_recetas)).timeout
	if is_inside_tree() and not _cargando_recetas:
		cargar_recetas()


## Sólo devuelve recetas cuyo metadata declara explícitamente edificio y actividad.
## No deduce recetas por nombre/categoría ni inventa equivalencias de canon.
func buscar_receta_para_actividad(edificio_id: String, actividad_clave: String) -> Dictionary:
	var encontradas := buscar_recetas_para_actividad(edificio_id, actividad_clave)
	return encontradas[0].duplicate(true) if not encontradas.is_empty() else {}


## Devuelve todas las recetas canónicas de la tarea. Los objetos únicos se
## cuentan en stock como unidades, y conservan sus propiedades al entrar al inventario.
func buscar_recetas_para_actividad(edificio_id: String, actividad_clave: String) -> Array[Dictionary]:
	var edificio := edificio_id.strip_edges().to_lower()
	var actividad := actividad_clave.strip_edges().to_lower()
	var encontradas: Array[Dictionary] = []
	if edificio.is_empty() or actividad.is_empty() or not recetas_disponibles:
		return encontradas
	for receta in recetas:
		var propiedades_variant: Variant = receta.get("propiedades", {})
		if not propiedades_variant is Dictionary:
			continue
		var propiedades := propiedades_variant as Dictionary
		if str(propiedades.get("edificio_id", "")).strip_edges().to_lower() != edificio:
			continue
		if str(propiedades.get("actividad_clave", "")).strip_edges().to_lower() != actividad:
			continue
		if not receta_compatible_con_existencias(receta, _items_por_id, true):
			continue
		encontradas.append(receta.duplicate(true))
	return encontradas


## Devuelve sólo ingredientes declarados por recetas asignadas explícitamente
## al edificio. No infiere materiales por nombre, categoría o resultado.
static func obtener_ids_ingredientes_para_edificio(
	recetas_fuente: Array,
	edificio_id: String,
	catalogo_por_id: Dictionary
) -> Array[String]:
	var edificio := edificio_id.strip_edges().to_lower()
	var ids: Array[String] = []
	if edificio.is_empty() or catalogo_por_id.is_empty():
		return ids
	for receta_variant in recetas_fuente:
		if not receta_variant is Dictionary:
			continue
		var receta := receta_variant as Dictionary
		var propiedades_variant: Variant = receta.get("propiedades", {})
		if not propiedades_variant is Dictionary:
			continue
		var propiedades := propiedades_variant as Dictionary
		if str(propiedades.get("edificio_id", "")).strip_edges().to_lower() != edificio:
			continue
		# El mismo par edificio/actividad habilita producción en NPCs y recepción de insumos.
		if str(propiedades.get("actividad_clave", "")).strip_edges().is_empty():
			continue
		if not receta_compatible_con_existencias(receta, catalogo_por_id, true):
			continue
		var ingredientes_variant: Variant = receta.get("ingredientes", [])
		for ingrediente_variant in ingredientes_variant as Array:
			var ingrediente := ingrediente_variant as Dictionary
			var item_id := str(ingrediente.get("item_id", "")).strip_edges()
			if not item_id.is_empty() and not ids.has(item_id):
				ids.append(item_id)
	return ids


func obtener_ingredientes_aceptados_para_edificio(edificio_id: String) -> Array[String]:
	return obtener_ids_ingredientes_para_edificio(recetas, edificio_id, _items_por_id)


## Los almacenes cuentan unidades. Las herramientas únicas pueden estar en stock
## sin apilarse; al venderlas se crea el objeto desde el catálogo canónico.
static func receta_compatible_con_existencias(
	receta: Dictionary,
	catalogo_por_id: Dictionary,
	permitir_resultado_unico: bool = false
) -> bool:
	if receta.is_empty() or catalogo_por_id.is_empty():
		return false
	var ingredientes_variant: Variant = receta.get("ingredientes", null)
	var resultado_variant: Variant = receta.get("resultado", null)
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return false
	if not resultado_variant is Dictionary:
		return false
	var resultado := resultado_variant as Dictionary
	var item_resultado := str(resultado.get("item_id", "")).strip_edges()
	var cantidad_resultado := int(resultado.get("cantidad", 0))
	if not _item_apilable_en_catalogo(item_resultado, cantidad_resultado, catalogo_por_id):
		if not permitir_resultado_unico or cantidad_resultado != 1:
			return false
		var resultado_unico: Variant = catalogo_por_id.get(item_resultado, {})
		if not resultado_unico is Dictionary or int((resultado_unico as Dictionary).get("max_stack", 1)) != 1:
			return false
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		if not _item_apilable_en_catalogo(
			str(ingrediente.get("item_id", "")).strip_edges(),
			int(ingrediente.get("cantidad", 0)),
			catalogo_por_id
		):
			return false
	return true


static func _item_apilable_en_catalogo(item_id: String, cantidad: int, catalogo_por_id: Dictionary) -> bool:
	if item_id.is_empty() or cantidad <= 0:
		return false
	var item_variant: Variant = catalogo_por_id.get(item_id, {})
	if not item_variant is Dictionary:
		return false
	return int((item_variant as Dictionary).get("max_stack", 1)) > 1


func obtener_recetas() -> Array[Dictionary]:
	return recetas.duplicate(true)


func obtener_catalogo() -> Array[Dictionary]:
	return catalogo.duplicate(true)


func buscar_item_por_id(item_id: String) -> Dictionary:
	var buscado := item_id.strip_edges()
	if buscado.is_empty():
		return {}
	var item: Variant = _items_por_id.get(buscado, {})
	return (item as Dictionary).duplicate(true) if item is Dictionary else {}


func buscar_item_por_nombre(nombre: String) -> Dictionary:
	var buscado := nombre.strip_edges().to_lower()
	if buscado.is_empty():
		return {}
	var item: Variant = _items_por_nombre.get(buscado, {})
	return (item as Dictionary).duplicate(true) if item is Dictionary else {}


func buscar_item_por_prop_id(prop_id: String) -> Dictionary:
	var buscado := prop_id.strip_edges()
	if buscado.is_empty():
		return {}
	var item: Variant = _items_por_prop_id.get(buscado, {})
	return (item as Dictionary).duplicate(true) if item is Dictionary else {}


func obtener_ejemplares() -> Array[Dictionary]:
	return ejemplares.duplicate(true)


func buscar_ejemplar_por_id(ejemplar_id: String) -> Dictionary:
	var buscado := ejemplar_id.strip_edges()
	var fila: Variant = _ejemplares_por_id.get(buscado, {})
	return (fila as Dictionary).duplicate(true) if fila is Dictionary else {}


func crear_datos_ejemplar(ejemplar_id: String, cantidad: int = 1) -> Dictionary:
	var ejemplar := buscar_ejemplar_por_id(ejemplar_id)
	if ejemplar.is_empty():
		return {}
	var item_base_id := str(ejemplar.get("item_base_id", "")).strip_edges()
	var item_base := buscar_item_por_id(item_base_id)
	if item_base.is_empty():
		push_warning("GarliaWorldItems: el ejemplar referencia un objeto base que no está en el catálogo: " + item_base_id)
		return {}
	var resultado := item_base.duplicate(true)
	var nombre_base := str(item_base.get("nombre", "Objeto"))
	resultado["nombre_sprite"] = nombre_base
	resultado["ejemplar_id"] = str(ejemplar.get("id", ""))
	resultado["es_ejemplar"] = true
	resultado["nombre"] = str(ejemplar.get("nombre", nombre_base))
	var descripcion_variant: Variant = ejemplar.get("descripcion", null)
	resultado["descripcion"] = str(descripcion_variant).strip_edges() if descripcion_variant != null else ""
	if str(resultado["descripcion"]).is_empty():
		var descripcion_base_variant: Variant = item_base.get("descripcion", null)
		resultado["descripcion"] = str(descripcion_base_variant) if descripcion_base_variant != null else ""
	var descripcion_detallada_variant: Variant = ejemplar.get("descripcion_detallada", null)
	resultado["descripcion_detallada"] = str(descripcion_detallada_variant).strip_edges() if descripcion_detallada_variant != null else ""
	var vinculos_variant: Variant = ejemplar.get("vinculos", [])
	resultado["vinculos"] = (vinculos_variant as Array).duplicate(true) if vinculos_variant is Array else []
	var metadatos_variant: Variant = ejemplar.get("metadatos", {})
	resultado["metadatos_ejemplar"] = (metadatos_variant as Dictionary).duplicate(true) if metadatos_variant is Dictionary else {}
	resultado["max_stack"] = 1
	resultado["cantidad"] = maxi(1, cantidad)
	return resultado


func generar_ejemplar_en_mundo(ejemplar_id: String, posicion: Vector2) -> bool:
	var datos := crear_datos_ejemplar(ejemplar_id, 1)
	if datos.is_empty():
		return false
	return _generar_world_item(datos, posicion)


func _actualizar_catalogos_periodicamente() -> void:
	if not is_inside_tree():
		return
	cargar_catalogo()
	cargar_recetas()
	cargar_drops()
	cargar_ejemplares()
	_timer_actualizacion_catalogos.start()


func _al_catalogo_disponible_para_drops(_items: Array) -> void:
	_procesar_siguiente_drop()




func generar_drops_criatura(
	criatura_id: String,
	posicion: Vector2
) -> void:
	if criatura_id.is_empty():
		return

	_cola_drops.append({
		"criatura_id": criatura_id,
		"posicion": posicion
	})


	_procesar_siguiente_drop()


func cargar_ejemplares() -> void:
	if _cargando_ejemplares:
		return
	_cargando_ejemplares = true
	var consulta := "select=id,item_base_id,nombre,descripcion,descripcion_detallada,metadatos,vinculos:item_ejemplar_vinculos(id,tipo_vinculo,personaje_id,lugar_id,evento_id,etiqueta)&order=nombre.asc"
	_request_id_ejemplares = SupabaseClient.get_rest("item_ejemplares", consulta)
	if _request_id_ejemplares < 0:
		_cargando_ejemplares = false
		push_warning("GarliaWorldItems: no se pudo iniciar la carga de ejemplares.")


func _cargar_ejemplares_local() -> void:
	var datos := _leer_cache_catalogo(EXEMPLARES_CACHE_PATH)
	if not datos.is_empty():
		_procesar_ejemplares(datos, "caché local", false)


func _al_recibir_ejemplares(resultado: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_cargando_ejemplares = false
	var texto := body.get_string_from_utf8()
	if resultado != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("GarliaWorldItems: no se pudieron cargar los ejemplares (HTTP %s). Se conserva la caché." % str(response_code))
		return
	var datos: Variant = JSON.parse_string(texto)
	if not datos is Array:
		push_warning("GarliaWorldItems: respuesta de ejemplares inválida; se conserva la caché.")
		return
	_procesar_ejemplares(datos as Array, "Supabase", true)


func _procesar_ejemplares(datos: Array, origen: String, guardar_cache: bool) -> void:
	var nuevos: Array[Dictionary] = []
	var por_id: Dictionary = {}
	for fila_variant in datos:
		if not fila_variant is Dictionary:
			continue
		var fila := (fila_variant as Dictionary).duplicate(true)
		var id := str(fila.get("id", "")).strip_edges()
		var base_id := str(fila.get("item_base_id", "")).strip_edges()
		if id.is_empty() or base_id.is_empty():
			continue
		nuevos.append(fila)
		por_id[id] = fila
	ejemplares = nuevos
	_ejemplares_por_id = por_id
	ejemplares_disponibles = true
	if guardar_cache:
		_guardar_cache_catalogo(EXEMPLARES_CACHE_PATH, datos, "ejemplares")
	ejemplares_cargados.emit(obtener_ejemplares())


func cargar_drops() -> void:
	if _cargando_drops:
		return
	_cargando_drops = true
	_intentos_catalogo_drops += 1
	_request_id_drops = SupabaseClient.get_rest("criatura_drops", "select=criatura_id,item_id,probabilidad")
	if _request_id_drops < 0:
		_cargando_drops = false
		_reintentar_catalogo_drops("SupabaseClient no pudo iniciar la consulta de drops.")


func _cargar_drops_local() -> void:
	var datos := _leer_cache_catalogo(DROPS_CACHE_PATH)
	var origen := "caché local"
	if datos.is_empty():
		datos = _leer_catalogo_incluido("criatura_drops")
		origen = "snapshot incluido"
	if datos.is_empty():
		return
	_procesar_catalogo_drops(datos, origen, false)


func _al_recibir_drops(resultado: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_cargando_drops = false
	var texto := body.get_string_from_utf8()
	if resultado != HTTPRequest.RESULT_SUCCESS:
		_reintentar_catalogo_drops("falló conexión: " + str(resultado))
		return
	if response_code < 200 or response_code >= 300:
		_reintentar_catalogo_drops("HTTP " + str(response_code) + ": " + texto.left(400))
		return
	var datos: Variant = JSON.parse_string(texto)
	if not datos is Array:
		_reintentar_catalogo_drops("respuesta JSON de drops inválida")
		return
	_procesar_catalogo_drops(datos as Array, "Supabase", true)


func _procesar_catalogo_drops(datos: Array, origen: String, guardar_cache: bool) -> void:
	var reglas_nuevas: Dictionary = {}
	for fila_variant in datos:
		if not fila_variant is Dictionary:
			continue
		var fila := fila_variant as Dictionary
		var criatura_id := str(fila.get("criatura_id", "")).strip_edges()
		var item_id := str(fila.get("item_id", "")).strip_edges()
		if criatura_id.is_empty() or item_id.is_empty():
			continue
		if not reglas_nuevas.has(criatura_id):
			reglas_nuevas[criatura_id] = []
		(reglas_nuevas[criatura_id] as Array).append({
			"item_id": item_id,
			"probabilidad": clampf(float(fila.get("probabilidad", 100.0)), 0.0, 100.0)
		})
	if reglas_nuevas.is_empty() and not datos.is_empty():
		push_warning("GarliaWorldItems: respuesta de drops no interpretable; se conserva la caché.")
		return
	_reglas_drops_por_criatura = reglas_nuevas
	drops_disponibles = true
	_intentos_catalogo_drops = 0
	_aviso_drops_ausentes_emitido = false
	if guardar_cache:
		_guardar_cache_catalogo(DROPS_CACHE_PATH, datos, "drops")
	_procesar_siguiente_drop()


func _reintentar_catalogo_drops(mensaje: String) -> void:
	if _intentos_catalogo_drops >= MAX_CATALOG_RETRIES:
		if not drops_disponibles and not _aviso_drops_ausentes_emitido:
			push_warning("GarliaWorldItems: no hay reglas de drops locales utilizables y no se pudieron cargar tras " + str(MAX_CATALOG_RETRIES) + " intentos. " + mensaje)
			_aviso_drops_ausentes_emitido = true
		await get_tree().create_timer(INTERVALO_REINTENTO_OFFLINE).timeout
		if is_inside_tree() and not _cargando_drops:
			_intentos_catalogo_drops = 0
			cargar_drops()
		return
	await get_tree().create_timer(CATALOG_RETRY_DELAY * float(_intentos_catalogo_drops)).timeout
	if is_inside_tree() and not _cargando_drops:
		cargar_drops()


func _procesar_siguiente_drop() -> void:
	if _procesando_drop_actual or _cola_drops.is_empty():
		return
	if not catalogo_disponible or not drops_disponibles:
		return

	var solicitud_variant: Variant = _cola_drops.pop_front()
	if not solicitud_variant is Dictionary:
		_procesar_siguiente_drop()
		return
	var solicitud := solicitud_variant as Dictionary
	var criatura_id := str(solicitud.get("criatura_id", "")).strip_edges()
	_posicion_drops_pendiente = solicitud.get("posicion", Vector2.ZERO) as Vector2
	if criatura_id.is_empty():
		_procesar_siguiente_drop()
		return

	_procesando_drop_actual = true
	var reglas_variant: Variant = _reglas_drops_por_criatura.get(criatura_id, [])
	var resultado_drops: Array[Dictionary] = []
	if reglas_variant is Array:
		for regla_variant in reglas_variant as Array:
			if not regla_variant is Dictionary:
				continue
			var regla := regla_variant as Dictionary
			var probabilidad := clampf(float(regla.get("probabilidad", 100.0)), 0.0, 100.0)
			if randf() * 100.0 >= probabilidad:
				continue
			var item_id := str(regla.get("item_id", "")).strip_edges()
			var item := buscar_item_por_id(item_id)
			if item.is_empty():
				push_warning("GarliaWorldItems: drop referencia un item ausente del catálogo: " + item_id)
				continue
			item["cantidad"] = 1
			resultado_drops.append(item)

	for item in resultado_drops:
		_generar_world_item(item, _posicion_drops_pendiente)
	drops_generados.emit(resultado_drops.duplicate(true))
	_procesando_drop_actual = false
	_procesar_siguiente_drop()


func obtener_prop_por_id(prop_id: String) -> Dictionary:
	var buscado := prop_id.strip_edges()
	if buscado.is_empty():
		return {}

	for prop in WorldData.obtener_props_game():
		if str(prop.get("id", "")).strip_edges() == buscado:
			return prop.duplicate(true)

	return {}


func es_objeto_colocable(datos: Dictionary) -> bool:
	if datos.is_empty():
		return false

	var propiedades_variant: Variant = datos.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return false

	var propiedades := propiedades_variant as Dictionary
	var prop_id := str(propiedades.get("prop_id", "")).strip_edges()
	return bool(propiedades.get("colocable", false)) and not prop_id.is_empty()


func colocar_objeto(datos: Dictionary, posicion: Vector2) -> bool:
	if not es_objeto_colocable(datos):
		return false

	var propiedades := datos.get("propiedades_game", {}) as Dictionary
	var prop_id := str(propiedades.get("prop_id", "")).strip_edges()
	var prop := obtener_prop_por_id(prop_id)

	if prop.is_empty():
		push_warning("GarliaWorldItems: no existe el prop canónico → " + prop_id)
		return false

	var entities := _entities_root
	if entities == null or not is_instance_valid(entities):
		return false

	var prop_node := preload("res://scenes/world/entities/world_prop.tscn").instantiate() as WorldProp
	if prop_node == null:
		return false

	var datos_prop := prop.duplicate(true)
	var clave_prop := str(prop.get("clave", "")).strip_edges()
	if clave_prop == "flor_verde" or clave_prop.begins_with("flor_verde_"):
		datos_prop["asset_path"] = "res://assets/art/props/Flor Verdel.png"
	else:
		datos_prop["asset_path"] = "res://assets/art/props/" + str(prop.get("nombre", "")) + ".png"
	datos_prop["item_id"] = str(datos.get("item_id", datos.get("id", "")))
	datos_prop["colocado_por_jugador"] = true

	prop_node.configurar_dependencias(_world_context, _inventory, self)
	prop_node.configurar_desde_game_data(datos_prop)
	if _entity_manager == null or not is_instance_valid(_entity_manager):
		return false
	if not _entity_manager.registrar_global(prop_node):
		return false
	prop_node.global_position = posicion


	return true


func soltar_objeto_al_mundo(
	datos: Dictionary,
	posicion: Vector2
) -> bool:
	if datos.is_empty():
		return false

	return _generar_world_item(datos.duplicate(true), posicion)


## Crea el drop de un recurso recién extraído. Estos drops se recogen al pisarlos.
func generar_drop_recoleccion(datos: Dictionary, posicion: Vector2) -> bool:
	if datos.is_empty():
		return false
	var drop := datos.duplicate(true)
	drop["recogida_automatica"] = true
	return _generar_world_item(drop, posicion, false)


func _generar_world_item(
	datos: Dictionary,
	posicion: Vector2,
	dispersar: bool = true
) -> bool:
	if not ItemIconResolver.tiene_icono(datos):
		
		return false

	var entities := _entities_root
	if entities == null or not is_instance_valid(entities):
		push_error("GarliaWorldItems: no se configuró el root de entidades.")
		return false

	if _entity_manager == null or not is_instance_valid(_entity_manager):
		push_error("GarliaWorldItems: no se configuró WorldEntityManager.")
		return false

	var objeto := WORLD_ITEM_SCENE.instantiate() as WorldItem
	if objeto == null:
		push_error("GarliaWorldItems: no se pudo instanciar la escena WorldItem.")
		return false
	objeto.configurar_dependencias(_player, _inventory, _mission_manager)
	if not _entity_manager.registrar_global(objeto):
		objeto.free()
		push_warning("GarliaWorldItems: WorldEntityManager rechazó el WorldItem.")
		return false
	_world_items.append(objeto)

	objeto.global_position = posicion
	if dispersar:
		objeto.global_position += Vector2(
			randf_range(-10.0, 10.0),
			randf_range(-10.0, 10.0)
		)

	objeto.configurar(datos.duplicate(true))

	return true


func _generar_objetos_en_mundo(_jugador: Node2D) -> void:
	# El catálogo de items no es una lista de colocación inicial.
	# Los objetos del mundo deben aparecer por generación explícita de props
	# o por drops solicitados; nunca junto al jugador al iniciar una zona.
	_objetos_generados_en_escena = true


func intentar_recoger() -> void:
	var jugador_2d := _player
	if jugador_2d == null or not is_instance_valid(jugador_2d):
		return
	var inventario := _inventory
	if inventario == null or not is_instance_valid(inventario):
		return
	var objeto_cercano: Node2D = null
	var distancia_menor := INF

	for nodo_variant in _world_items:
		var nodo: Node = nodo_variant
		if not nodo is Node2D:
			continue

		var objeto := nodo as Node2D
		if not objeto.has_method("esta_cerca"):
			continue

		if not objeto.call("esta_cerca", jugador_2d):
			continue

		var distancia := objeto.global_position.distance_to(jugador_2d.global_position)
		if distancia < distancia_menor:
			distancia_menor = distancia
			objeto_cercano = objeto

	if objeto_cercano == null:
		return

	var datos: Dictionary = (objeto_cercano as WorldItem).obtener_datos()
	if not datos is Dictionary:
		return

	var datos_objeto := (datos as Dictionary).duplicate(true)
	if not datos_objeto.has("cantidad"):
		datos_objeto["cantidad"] = 1

	var agregado: bool = inventario.agregar_objeto(datos_objeto)
	if not agregado:
		return

	objeto_recogido.emit(datos_objeto.duplicate(true))
	objeto_cercano.queue_free()


func _eliminar_objetos_del_mundo() -> void:
	for item in _world_items:
		if is_instance_valid(item):
			item.queue_free()
	_world_items.clear()



func _registrar_medicion_rendimiento(nombre: String, inicio_usec: int) -> void:
	if not is_instance_valid(_debug_performance_node):
		_debug_performance_node = get_node_or_null("/root/GarliaDebug")
	if not is_instance_valid(_debug_performance_node):
		return
	if not _debug_performance_node.has_method("rendimiento_acumular"):
		return
	_debug_performance_node.call(
		"rendimiento_acumular",
		nombre,
		float(Time.get_ticks_usec() - inicio_usec) / 1000.0
	)
