extends Node
## SocialRepository — acceso de infraestructura para reglas sociales.
## RelationshipSystem recibe datos; no conoce HTTP ni Supabase REST.

signal reglas_cargadas(reglas: Array)
signal regalos_cargados(regalos: Array)
signal error_repositorio(mensaje: String)

const BUNDLED_SNAPSHOT_PATH := "res://data/offline_profession_social_snapshot.json"
const USER_CACHE_PATH := "user://cache/social_catalog.json"

var _client: GarliaSupabaseClient = null


func configurar(client: GarliaSupabaseClient) -> void:
	if _client == client:
		return
	if is_instance_valid(_client):
		if _client.personaje_social_cargado.is_connected(_al_reglas_cargadas):
			_client.personaje_social_cargado.disconnect(_al_reglas_cargadas)
		if _client.personaje_regalos_cargados.is_connected(_al_regalos_cargados):
			_client.personaje_regalos_cargados.disconnect(_al_regalos_cargados)
	_client = client
	if not is_instance_valid(_client):
		return
	if not _client.personaje_social_cargado.is_connected(_al_reglas_cargadas):
		_client.personaje_social_cargado.connect(_al_reglas_cargadas)
	if not _client.personaje_regalos_cargados.is_connected(_al_regalos_cargados):
		_client.personaje_regalos_cargados.connect(_al_regalos_cargados)


func cargar_reglas() -> void:
	if is_instance_valid(_client):
		# El catálogo del cliente central tiene prioridad: ya combina la copia
		# incluida y su caché remota versionada. La caché legacy sólo sirve como
		# último recurso para instalaciones antiguas sin datos en ese cliente.
		var actuales := _client.obtener_personaje_social()
		if not actuales.is_empty():
			_al_reglas_cargadas(actuales)
		else:
			_cargar_cache_local_si_necesario("reglas_sociales")
		_client.cargar_personaje_social()
		return
	_cargar_cache_local_si_necesario("reglas_sociales")
	error_repositorio.emit("SocialRepository: SupabaseClient no configurado; se usa la copia local disponible.")


func cargar_regalos() -> void:
	if is_instance_valid(_client):
		var actuales := _client.obtener_personaje_regalos()
		if not actuales.is_empty():
			_al_regalos_cargados(actuales)
		else:
			_cargar_cache_local_si_necesario("regalos")
		_client.cargar_personaje_regalos()
		return
	_cargar_cache_local_si_necesario("regalos")
	error_repositorio.emit("SocialRepository: SupabaseClient no configurado; se usa la copia local disponible.")


func _cargar_cache_local_si_necesario(clave: String) -> void:
	var cache := _leer_snapshot_local(USER_CACHE_PATH)
	var incluido := _leer_snapshot_local(BUNDLED_SNAPSHOT_PATH)
	var registros_variant: Variant = cache.get(clave, incluido.get(clave, null))
	if not registros_variant is Array:
		return
	var registros := _copiar_registros(registros_variant as Array)
	if clave == "reglas_sociales":
		reglas_cargadas.emit(registros)
	elif clave == "regalos":
		regalos_cargados.emit(registros)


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


func _al_reglas_cargadas(reglas: Array) -> void:
	var resultado := _copiar_registros(reglas)
	if not resultado.is_empty():
		_guardar_cache_local("reglas_sociales", resultado)
	reglas_cargadas.emit(resultado)


func _al_regalos_cargados(regalos: Array) -> void:
	var resultado := _copiar_registros(regalos)
	if not resultado.is_empty():
		_guardar_cache_local("regalos", resultado)
	regalos_cargados.emit(resultado)
