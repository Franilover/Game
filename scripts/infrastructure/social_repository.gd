extends Node
## SocialRepository — acceso de infraestructura para reglas sociales.
## RelationshipSystem recibe datos; no conoce HTTP ni Supabase REST.

signal reglas_cargadas(reglas: Array)
signal regalos_cargados(regalos: Array)
signal error_repositorio(mensaje: String)

const BUNDLED_SNAPSHOT_PATH := "res://data/offline_profession_social_snapshot.json"
const USER_CACHE_PATH := "user://cache/social_catalog.json"

var _client: GarliaSupabaseClient = null
var _requests: Dictionary = {}
var _cache_local_cargado := false


func configurar(client: GarliaSupabaseClient) -> void:
	_client = client
	if _client != null and not _client.request_completed.is_connected(_al_request_completed):
		_client.request_completed.connect(_al_request_completed)


func cargar_reglas() -> void:
	_cargar_cache_local_si_necesario()
	_request("reglas", func(datos: Variant) -> void:
		if not datos is Array:
			error_repositorio.emit("SocialRepository: catálogo de reglas con formato inválido.")
			return
		var resultado := _copiar_registros(datos as Array)
		_guardar_cache_local("reglas_sociales", resultado)
		reglas_cargadas.emit(resultado)
	)


func cargar_regalos() -> void:
	_cargar_cache_local_si_necesario()
	_request("regalos", func(datos: Variant) -> void:
		if not datos is Array:
			error_repositorio.emit("SocialRepository: catálogo de regalos con formato inválido.")
			return
		var resultado := _copiar_registros(datos as Array)
		_guardar_cache_local("regalos", resultado)
		regalos_cargados.emit(resultado)
	)


func _cargar_cache_local_si_necesario() -> void:
	if _cache_local_cargado:
		return
	_cache_local_cargado = true
	var cache := _leer_snapshot_local(USER_CACHE_PATH)
	var incluido := _leer_snapshot_local(BUNDLED_SNAPSHOT_PATH)
	var reglas_variant: Variant = cache.get("reglas_sociales", incluido.get("reglas_sociales", null))
	var regalos_variant: Variant = cache.get("regalos", incluido.get("regalos", null))
	if reglas_variant is Array:
		reglas_cargadas.emit(_copiar_registros(reglas_variant as Array))
	if regalos_variant is Array:
		regalos_cargados.emit(_copiar_registros(regalos_variant as Array))


func _leer_snapshot_local(ruta: String) -> Dictionary:
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return {}
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return {}
	var texto := archivo.get_as_text()
	archivo.close()
	var datos: Variant = JSON.parse_string(texto)
	return datos as Dictionary if datos is Dictionary else {}


func _copiar_registros(origen: Array) -> Array:
	var resultado: Array = []
	for fila in origen:
		if fila is Dictionary:
			resultado.append((fila as Dictionary).duplicate(true))
	return resultado


func _guardar_cache_local(clave: String, registros: Array) -> void:
	var cache := _leer_snapshot_local(USER_CACHE_PATH)
	if cache.is_empty():
		cache = _leer_snapshot_local(BUNDLED_SNAPSHOT_PATH)
	cache[clave] = registros.duplicate(true)
	cache["actualizado_en"] = Time.get_datetime_string_from_system(true)
	var directorio := ProjectSettings.globalize_path("user://cache")
	var error := DirAccess.make_dir_recursive_absolute(directorio)
	if error != OK and error != ERR_ALREADY_EXISTS:
		error_repositorio.emit("SocialRepository: no se pudo crear la caché local.")
		return
	var archivo := FileAccess.open(USER_CACHE_PATH, FileAccess.WRITE)
	if archivo == null:
		error_repositorio.emit("SocialRepository: no se pudo actualizar la caché local.")
		return
	archivo.store_string(JSON.stringify(cache))
	archivo.close()


func _request(tipo: String, callback: Callable) -> void:
	if _client == null:
		error_repositorio.emit("SocialRepository: SupabaseClient no configurado.")
		return

	var request_id := -1
	match tipo:
		"reglas":
			request_id = _client.get_rest(
				"personaje_social_v1",
				"select=*"
			)
		"regalos":
			request_id = _client.get_rest(
				"personaje_regalos_v1",
				"select=*"
			)

	if request_id < 0:
		error_repositorio.emit("SocialRepository: no se pudo crear la petición.")
		return

	_requests[request_id] = {
		"tipo": tipo,
		"callback": callback
	}


func _al_request_completed(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if not _requests.has(request_id):
		return

	var pendiente: Dictionary = _requests[request_id]
	_requests.erase(request_id)

	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		error_repositorio.emit(
			"SocialRepository: HTTP "
			+ str(codigo_http)
			+ " para "
			+ str(pendiente.get("tipo", "petición"))
		)
		return

	var texto := cuerpo.get_string_from_utf8()
	var datos: Variant = JSON.parse_string(texto)
	if datos == null:
		error_repositorio.emit("SocialRepository: respuesta JSON inválida.")
		return

	var callback_variant: Variant = pendiente.get("callback")
	if callback_variant is Callable:
		(callback_variant as Callable).call(datos)
