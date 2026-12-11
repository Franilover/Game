extends Node
class_name IUMRepository

signal iums_cargados(datos: Array)
signal procesos_cargados(datos: Array)
signal simulacion_completada(proceso: Dictionary)
signal simulacion_fallida(mensaje: String)
signal registro_completado()

const BUNDLED_GAMEPLAY_CATALOGS_PATH := "res://data/offline_gameplay_catalogs.json"
const IUM_CACHE_PATH := "user://cache/iums.json"

var _client: GarliaSupabaseClient
var _requests: Dictionary = {}

func configurar(client: GarliaSupabaseClient) -> void:
	_client = client
	if _client != null and not _client.request_completed.is_connected(_al_request):
		_client.request_completed.connect(_al_request)

func cargar_iums() -> void:
	var locales := _leer_iums_cache()
	if locales.is_empty():
		locales = _leer_iums_bundleados()
	if not locales.is_empty():
		iums_cargados.emit(locales)
	if _client == null:
		return
	var request_id := _client.solicitar_rpc("get_iums_disponibles")
	if request_id >= 0:
		_registrar(request_id, "iums")


func _leer_iums_cache() -> Array:
	if not FileAccess.file_exists(IUM_CACHE_PATH):
		return []
	var archivo := FileAccess.open(IUM_CACHE_PATH, FileAccess.READ)
	if archivo == null:
		return []
	var json := JSON.new()
	var error := json.parse(archivo.get_as_text())
	archivo.close()
	if error != OK:
		return []
	var datos: Variant = json.data
	if datos is Dictionary:
		datos = (datos as Dictionary).get("datos", [])
	if not datos is Array:
		return []
	return _normalizar_iums(datos as Array)


func _guardar_iums_cache(datos: Array) -> void:
	var normalizados := _normalizar_iums(datos)
	if normalizados.is_empty():
		return
	var directorio := ProjectSettings.globalize_path("user://cache")
	if not DirAccess.dir_exists_absolute(directorio):
		var error_directorio := DirAccess.make_dir_recursive_absolute(directorio)
		if error_directorio != OK and not DirAccess.dir_exists_absolute(directorio):
			push_warning("IUMRepository: no se pudo crear la caché offline.")
			return
	var archivo := FileAccess.open(IUM_CACHE_PATH, FileAccess.WRITE)
	if archivo == null:
		push_warning("IUMRepository: no se pudo guardar la caché de IUMs.")
		return
	archivo.store_string(JSON.stringify({
		"version": 1,
		"actualizado_en": Time.get_datetime_string_from_system(true),
		"datos": normalizados
	}))
	archivo.close()


func _normalizar_iums(datos: Array) -> Array:
	var resultado: Array = []
	for entrada_variant in datos:
		if not entrada_variant is Dictionary:
			continue
		var entrada := (entrada_variant as Dictionary).duplicate(true)
		if str(entrada.get("id", "")).strip_edges().is_empty():
			continue
		if str(entrada.get("nombre", "")).strip_edges().is_empty():
			continue
		if entrada.has("detalle") and not entrada.has("descripcion"):
			entrada["descripcion"] = str(entrada.get("detalle", ""))
		if entrada.has("extra") and not entrada.has("topologia"):
			entrada["topologia"] = str(entrada.get("extra", ""))
		if not entrada.has("oris"):
			entrada["oris"] = []
		resultado.append(entrada)
	return resultado


func _leer_iums_bundleados() -> Array:
	if not FileAccess.file_exists(BUNDLED_GAMEPLAY_CATALOGS_PATH):
		return []
	var archivo := FileAccess.open(BUNDLED_GAMEPLAY_CATALOGS_PATH, FileAccess.READ)
	if archivo == null:
		return []
	var datos: Variant = JSON.parse_string(archivo.get_as_text())
	archivo.close()
	if not datos is Dictionary:
		return []
	var registros: Variant = (datos as Dictionary).get("iums", [])
	if not registros is Array:
		return []
	var iums: Array = []
	for registro in registros as Array:
		if registro is Dictionary:
			iums.append((registro as Dictionary).duplicate(true))
	return iums

func cargar_procesos(jugador_id: String) -> void:
	if _client == null or jugador_id.is_empty():
		return
	_registrar(_client.solicitar_rpc("get_procesos_jugador", {"jugador_id": jugador_id}), "procesos")

func simular(jugador_id: String, nodos: Array, enlaces: Array) -> void:
	if _client == null:
		simulacion_fallida.emit("Repositorio IUM no configurado.")
		return
	var request_id := _client.solicitar_rpc("simular_organizacion_ium_v1", {
		"p_componentes": nodos,
		"p_enlaces": enlaces,
		"p_contexto": {}
	})
	if request_id < 0:
		simulacion_fallida.emit("No se pudo iniciar la simulación: Supabase no está configurado o rechazó la solicitud.")
		return
	_registrar(request_id, "simular")

func registrar_intento(jugador_id: String, proceso_id: String) -> void:
	if _client == null or jugador_id.is_empty():
		return
	_registrar(_client.solicitar_rpc("registrar_intento_simulador", {
		"jugador_id": jugador_id,
		"proceso_id": proceso_id,
		"exitoso": true
	}), "registrar")

func _registrar(request_id: int, tipo: String) -> void:
	_requests[request_id] = tipo

func _al_request(request_id: int, resultado: int, codigo_http: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
	var tipo := str(_requests.get(request_id, ""))
	_requests.erase(request_id)

	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http >= 300:
		if tipo == "iums":
			_registrar(_client.get_rest("iums", "select=id,orden,nombre,detalle,extra&order=orden"), "iums_fallback")
		elif tipo == "procesos":
			procesos_cargados.emit([])
		elif tipo == "simular":
			simulacion_fallida.emit("Error al simular IUM: " + cuerpo.get_string_from_utf8())
		return

	var datos: Variant = _parsear_json(cuerpo)
	match tipo:
		"iums":
			var registros: Array = []
			if datos is Array:
				registros = _normalizar_iums(datos as Array)
			elif datos is Dictionary and (datos as Dictionary).get("iums", null) is Array:
				registros = _normalizar_iums((datos as Dictionary).get("iums", []) as Array)
			if not registros.is_empty():
				_guardar_iums_cache(registros)
				iums_cargados.emit(registros)
			else:
				_registrar(_client.get_rest("iums", "select=id,orden,nombre,detalle,extra&order=orden"), "iums_fallback")
		"iums_fallback":
			if datos is Array:
				var normalizados := _normalizar_iums(datos as Array)
				if not normalizados.is_empty():
					_guardar_iums_cache(normalizados)
					iums_cargados.emit(normalizados)
			
		"procesos":
			if datos is Array:
				procesos_cargados.emit(datos)
			else:
				procesos_cargados.emit([])
		"simular":
			if datos is Dictionary and str(datos.get("estado", "")) == "simulado":
				simulacion_completada.emit(datos)
			elif datos is Dictionary:
				var motivo := str(datos.get("detalle", datos.get("motivo", "La simulación no pudo resolverse.")))
				simulacion_fallida.emit(motivo)
			else:
				simulacion_fallida.emit("Respuesta inesperada del simulador IUM.")
		"registrar":
			registro_completado.emit()

func _extraer_proceso(datos: Variant) -> Dictionary:
	if datos is Dictionary and (datos as Dictionary).has("proceso_id"):
		return datos as Dictionary
	if datos is Array and not (datos as Array).is_empty() and (datos as Array)[0] is Dictionary:
		return (datos as Array)[0] as Dictionary
	return {}

func _parsear_json(cuerpo: PackedByteArray) -> Variant:
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK:
		return null
	return json.data
