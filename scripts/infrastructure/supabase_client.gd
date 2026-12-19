extends Node
class_name GarliaSupabaseClient

const WorldSnapshotValidatorScript = preload("res://scripts/state/world_snapshot_validator.gd")
const BUNDLED_GAMEPLAY_CATALOGS_PATH := "res://data/offline_gameplay_catalogs.json"
const BUNDLED_WORLD_PATH := "res://data/world_initial.json"
const BUNDLED_SOCIAL_PATH := "res://data/offline_profession_social_snapshot.json"
const REMOTE_CATALOG_CACHE_DIR := "user://cache/supabase_catalogs"

signal relaciones_ecologicas_cargadas(relaciones: Array)
signal reinos_game_cargados(reinos: Array)
signal personajes_game_cargados(personajes: Array)
signal mundo_cargado(datos: Dictionary)
signal eterium_runtime_cargado(datos: Dictionary)
signal especies_jugables_cargadas(especies: Array)
signal especie_eterium_game_cargado(reglas: Array)
signal personaje_social_cargado(reglas: Array)
signal personaje_regalos_cargados(regalos: Array)
signal perfiles_economicos_cargados(perfiles: Array)
signal reglas_economia_cargadas(reglas: Dictionary)
signal habilidades_dominios_game_cargadas(habilidades: Array)
signal error_conexion(mensaje: String)
signal request_completed(request_id: int, resultado: int, codigo_http: int, cabeceras: PackedStringArray, cuerpo: PackedByteArray)



const RPC_MUNDO := (
	"/rest/v1/rpc/get_mundo_inicial_ambiental_v3"
)


const HTTP_TIMEOUT: float = 20.0
const MAX_INTENTOS_INICIALES: int = 3
const RETRASO_REINTENTO: float = 1.5
const INTERVALO_REINTENTO_ESPECIES: float = 30.0
const INTERVALO_SINCRONIZACION: float = 60.0
const INTERVALO_ACTUALIZACION_CATALOGOS_MS: int = 300000
const RPC_ETERIUM_RUNTIME := (
	"/rest/v1/rpc/get_eterium_runtime_v1"
)
const API_ESPECIES_JUGABLES := (
	"/rest/v1/especies_jugables?select=id,clave,nombre,clado_id,orden&activo=eq.true&order=orden.asc"
)
const CACHE_ESPECIES_JUGABLES_PATH := "user://cache/especies_jugables.json"
const CACHE_ESPECIES_JUGABLES_VERSION := 1
const API_PERSONAJE_REGALOS := (
	"/rest/v1/personaje_regalos_v1?select=id,personaje_game_id,item_id,reaccion,amistad,confianza,respeto,afecto,activo&activo=eq.true"
)
const API_PERSONAJE_SOCIAL := (
	"/rest/v1/personaje_social_v1?select=personaje_game_id,amistad_inicial,confianza_inicial,respeto_inicial,afecto_inicial,sociabilidad,curiosidad,generosidad,prudencia,agresividad,activo,personajes_game(nombre)&activo=eq.true"
)
const API_ESPECIE_ETERIUM_GAME := (
	"/rest/v1/especie_eterium_game?select=especie_eterium_id,vida_eterium_compartidos,recuperacion_eterium,eterium_inicial,activo,especie_eterium_v1!inner(especie_id,capacidad_base)&activo=eq.true"
)
const API_REINOS_GAME := (
	"/rest/v1/reinos_game?select=id,reino_id,clave,activo,orden,propiedades&activo=eq.true&order=orden.asc"
)
const API_PERSONAJES_GAME := (
	"/rest/v1/personajes_game?select=id,nombre,criatura_id,personaje_id,reino_game_id,ubicacion_clave,reinos_game(clave)&activo=eq.true&order=nombre.asc"
)
const API_HABILIDADES_DOMINIOS_GAME := (
	"select=id,dominio_id,dominio_nombre,dominio_orden,nombre,descripcion,resumen,visible,orden_visual,"
	+ "requisitos,prerrequisitos,fuente_aprendizaje,efecto_tipo,efecto_referencia,efecto_descripcion"
	+ "&activo=eq.true&publicado=eq.true&order=dominio_orden.asc,orden_visual.asc"
)
const API_RELACIONES_ECOLOGICAS := (
	"/rest/v1/ecosistema_relaciones_criaturas?select=ecosistema_id,criatura_origen_id,criatura_destino_id,tipo_relacion,descripcion,origen,"
	+ "criatura_origen:criaturas!ecosistema_relaciones_criaturas_criatura_origen_id_fkey(id,nombre),"
	+ "criatura_destino:criaturas!ecosistema_relaciones_criaturas_criatura_destino_id_fkey(id,nombre)"
)


var _http: HTTPRequest
var _http_eterium: HTTPRequest
var _http_especies: HTTPRequest
var _http_especie_eterium_game: HTTPRequest
var _http_personaje_social: HTTPRequest
var _http_personaje_regalos: HTTPRequest
var _http_relaciones_ecologicas: HTTPRequest
var _http_reinos_game: HTTPRequest
var _next_request_id: int = 1
var _request_habilidades_dominios_id: int = -1
var _request_personajes_game_id: int = -1
var _timer: Timer
var _solicitud_en_curso: bool = false
var _intento_actual: int = 0
var _sincronizacion_inicial_realizada: bool = false
var _ultima_actualizacion_catalogos_ms: int = 0
var _eterium_runtime: Dictionary = {}
var _eterium_runtime_remoto_cargado := false
var _especie_eterium_game: Array = []
var _especie_eterium_game_cargado: bool = false
var _especie_eterium_game_remoto_cargado := false
var _especies_jugables: Array = []
var _ruta_cache_especies_jugables: String = CACHE_ESPECIES_JUGABLES_PATH
var _especies_jugables_remotas_cargadas: bool = false
var _intentos_especies_jugables: int = 0
var _reintento_especies_programado: bool = false
var _personaje_social: Array = []
var _personaje_social_remoto_cargado := false
var _personaje_regalos: Array = []
var _personaje_regalos_remoto_cargado := false
var _perfiles_economicos: Array = []
var _perfiles_economicos_cargados: bool = false
var _perfiles_economicos_remoto_cargado := false
var _request_perfiles_economicos_id: int = -1
var _reglas_economia: Dictionary = {}
var _reglas_economia_remotas_cargadas := false
var _request_reglas_economia_id: int = -1
var _relaciones_ecologicas: Array = []
var _relaciones_ecologicas_remotas_cargadas := false
var _reinos_game: Array = []
var _reinos_game_remotos_cargados := false
var _mundo_activo_en_escena: bool = false
var _auth: GarliaAuth = null
var _simular_offline_prueba: bool = false
var _requests_compartidos: Array[HTTPRequest] = []


func _leer_snapshot_bundleado(ruta: String) -> Dictionary:
	if not FileAccess.file_exists(ruta):
		return {}
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return {}
	var datos: Variant = JSON.parse_string(archivo.get_as_text())
	archivo.close()
	return datos as Dictionary if datos is Dictionary else {}



func _ruta_cache_catalogo_remoto(clave: String) -> String:
	return REMOTE_CATALOG_CACHE_DIR + "/" + clave + ".json"


func _guardar_cache_catalogo_remoto(clave: String, datos: Variant) -> bool:
	if datos is Array and (datos as Array).is_empty():
		return false
	if datos is Dictionary and (datos as Dictionary).is_empty():
		return false
	if not datos is Array and not datos is Dictionary:
		return false
	var directorio := ProjectSettings.globalize_path(REMOTE_CATALOG_CACHE_DIR)
	if not DirAccess.dir_exists_absolute(directorio):
		var error_directorio := DirAccess.make_dir_recursive_absolute(directorio)
		if error_directorio != OK and not DirAccess.dir_exists_absolute(directorio):
			push_warning("SupabaseClient: no se pudo crear la caché de catálogos.")
			return false
	var archivo := FileAccess.open(_ruta_cache_catalogo_remoto(clave), FileAccess.WRITE)
	if archivo == null:
		push_warning("SupabaseClient: no se pudo guardar caché de " + clave + ".")
		return false
	archivo.store_string(JSON.stringify({
		"version": 1,
		"actualizado_en": Time.get_datetime_string_from_system(true),
		"datos": datos
	}))
	archivo.close()
	return true


func _leer_cache_catalogo_remoto(clave: String, tipo: String) -> Variant:
	var ruta := _ruta_cache_catalogo_remoto(clave)
	if not FileAccess.file_exists(ruta):
		return [] if tipo == "array" else {}
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return [] if tipo == "array" else {}
	var json := JSON.new()
	var error := json.parse(archivo.get_as_text())
	archivo.close()
	if error != OK or not json.data is Dictionary:
		return [] if tipo == "array" else {}
	var datos: Variant = (json.data as Dictionary).get("datos", null)
	if tipo == "array" and datos is Array and not (datos as Array).is_empty():
		return (datos as Array).duplicate(true)
	if tipo == "dictionary" and datos is Dictionary and not (datos as Dictionary).is_empty():
		return (datos as Dictionary).duplicate(true)
	return [] if tipo == "array" else {}


func _cargar_cache_catalogos_remotos() -> void:
	var eterium: Variant = _leer_cache_catalogo_remoto("eterium_runtime", "dictionary")
	if eterium is Dictionary and not (eterium as Dictionary).is_empty():
		_eterium_runtime = (eterium as Dictionary).duplicate(true)
		eterium_runtime_cargado.emit(_eterium_runtime.duplicate(true))
	var especie_eterium: Variant = _leer_cache_catalogo_remoto("especie_eterium_game", "array")
	if especie_eterium is Array and not (especie_eterium as Array).is_empty():
		_especie_eterium_game = (especie_eterium as Array).duplicate(true)
		_especie_eterium_game_cargado = true
		especie_eterium_game_cargado.emit(_especie_eterium_game.duplicate(true))
	var social: Variant = _leer_cache_catalogo_remoto("personaje_social", "array")
	if social is Array and not (social as Array).is_empty():
		_personaje_social = (social as Array).duplicate(true)
		personaje_social_cargado.emit(_personaje_social.duplicate(true))
	var regalos: Variant = _leer_cache_catalogo_remoto("personaje_regalos", "array")
	if regalos is Array and not (regalos as Array).is_empty():
		_personaje_regalos = (regalos as Array).duplicate(true)
		personaje_regalos_cargados.emit(_personaje_regalos.duplicate(true))
	var perfiles: Variant = _leer_cache_catalogo_remoto("perfiles_economicos", "array")
	if perfiles is Array and not (perfiles as Array).is_empty():
		_perfiles_economicos = (perfiles as Array).duplicate(true)
		_perfiles_economicos_cargados = true
		perfiles_economicos_cargados.emit(_perfiles_economicos.duplicate(true))
	var reglas_economia: Variant = _leer_cache_catalogo_remoto("reglas_economia", "dictionary")
	if reglas_economia is Dictionary and not (reglas_economia as Dictionary).is_empty():
		_reglas_economia = (reglas_economia as Dictionary).duplicate(true)
		reglas_economia_cargadas.emit(_reglas_economia.duplicate(true))
	var ecologia: Variant = _leer_cache_catalogo_remoto("relaciones_ecologicas", "array")
	if ecologia is Array and not (ecologia as Array).is_empty():
		_relaciones_ecologicas = (ecologia as Array).duplicate(true)
		relaciones_ecologicas_cargadas.emit(_relaciones_ecologicas.duplicate(true))
	var reinos: Variant = _leer_cache_catalogo_remoto("reinos_game", "array")
	if reinos is Array and not (reinos as Array).is_empty():
		_reinos_game = (reinos as Array).duplicate(true)
		reinos_game_cargados.emit(_reinos_game.duplicate(true))
	var habilidades: Variant = _leer_cache_catalogo_remoto("habilidades_dominios_game", "array")
	if habilidades is Array and not (habilidades as Array).is_empty():
		habilidades_dominios_game_cargadas.emit((habilidades as Array).duplicate(true))


func _copiar_catalogo_bundleado(origen: Dictionary, clave: String) -> Array:

	var valor: Variant = origen.get(clave, [])
	if not valor is Array:
		return []
	var registros: Array = []
	for fila in valor as Array:
		if fila is Dictionary:
			registros.append((fila as Dictionary).duplicate(true))
	return registros


func _cargar_catalogos_bundleados() -> void:
	var gameplay := _leer_snapshot_bundleado(BUNDLED_GAMEPLAY_CATALOGS_PATH)
	var mundo := _leer_snapshot_bundleado(BUNDLED_WORLD_PATH)
	var social := _leer_snapshot_bundleado(BUNDLED_SOCIAL_PATH)

	var especies := _copiar_catalogo_bundleado(gameplay, "especies_jugables")
	if not especies.is_empty():
		_especies_jugables = _normalizar_especies_jugables(especies)
		especies_jugables_cargadas.emit(_especies_jugables.duplicate(true))

	var reglas_eterium: Variant = gameplay.get("eterium_runtime", {})
	if reglas_eterium is Dictionary and not (reglas_eterium as Dictionary).is_empty():
		_eterium_runtime = (reglas_eterium as Dictionary).duplicate(true)
		eterium_runtime_cargado.emit(_eterium_runtime.duplicate(true))

	_especie_eterium_game = _copiar_catalogo_bundleado(gameplay, "especie_eterium_game")
	_especie_eterium_game_cargado = not _especie_eterium_game.is_empty()
	if _especie_eterium_game_cargado:
		especie_eterium_game_cargado.emit(_especie_eterium_game.duplicate(true))

	_personaje_social = _copiar_catalogo_bundleado(social, "reglas_sociales")
	_personaje_regalos = _copiar_catalogo_bundleado(social, "regalos")
	if not _personaje_social.is_empty():
		personaje_social_cargado.emit(_personaje_social.duplicate(true))
	if not _personaje_regalos.is_empty():
		personaje_regalos_cargados.emit(_personaje_regalos.duplicate(true))

	_perfiles_economicos = _copiar_catalogo_bundleado(gameplay, "perfiles_economicos")
	_perfiles_economicos_cargados = not _perfiles_economicos.is_empty()
	if _perfiles_economicos_cargados:
		perfiles_economicos_cargados.emit(_perfiles_economicos.duplicate(true))

	_relaciones_ecologicas = _copiar_catalogo_bundleado(gameplay, "relaciones_ecologicas")
	if not _relaciones_ecologicas.is_empty():
		relaciones_ecologicas_cargadas.emit(_relaciones_ecologicas.duplicate(true))

	_reinos_game = _copiar_catalogo_bundleado(mundo, "reinos_game")
	if not _reinos_game.is_empty():
		reinos_game_cargados.emit(_reinos_game.duplicate(true))

	var habilidades := _copiar_catalogo_bundleado(mundo, "habilidades_dominios_game")
	if not habilidades.is_empty():
		habilidades_dominios_game_cargadas.emit(habilidades)

	_cargar_cache_catalogos_remotos()



func establecer_modo_offline_prueba(activar: bool) -> bool:
	if not OS.has_feature("editor"):
		return false
	_simular_offline_prueba = activar
	if activar:
		_solicitud_en_curso = false
		_request_perfiles_economicos_id = -1
		_request_reglas_economia_id = -1
		_request_habilidades_dominios_id = -1
		_request_personajes_game_id = -1
		for request in [
			_http, _http_eterium, _http_especies, _http_especie_eterium_game,
			_http_personaje_social, _http_personaje_regalos,
			_http_relaciones_ecologicas, _http_reinos_game
		]:
			_cancelar_request_si_activa(request)
		for request in _requests_compartidos.duplicate():
			_cancelar_request_si_activa(request)
	else:
		forzar_actualizacion_catalogos_remotos()
	return true


func esta_en_modo_offline_prueba() -> bool:
	return _simular_offline_prueba


func forzar_actualizacion_catalogos_remotos() -> void:
	if _simular_offline_prueba or _auth == null or not _auth.esta_autenticado():
		return
	_eterium_runtime_remoto_cargado = false
	_especie_eterium_game_remoto_cargado = false
	_personaje_social_remoto_cargado = false
	_personaje_regalos_remoto_cargado = false
	_relaciones_ecologicas_remotas_cargadas = false
	_reinos_game_remotos_cargados = false
	_perfiles_economicos_remoto_cargado = false
	_reglas_economia_remotas_cargadas = false
	_ultima_actualizacion_catalogos_ms = Time.get_ticks_msec()
	_cargar_catalogos_autenticados()
	cargar_especies_jugables()
	cargar_perfiles_economicos()
	cargar_reglas_economia()
	cargar_habilidades_dominios_game()


func _cancelar_request_si_activa(request: HTTPRequest) -> void:
	if request != null and is_instance_valid(request):
		if request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			request.cancel_request()


func configurar_dependencias(auth: GarliaAuth) -> void:
	_auth = auth
	if not _auth.login_succeeded.is_connected(_al_login_succeeded):
		_auth.login_succeeded.connect(_al_login_succeeded)
	if not _auth.session_restored.is_connected(_al_session_restored):
		_auth.session_restored.connect(_al_session_restored)

	# La dependencia puede inyectarse después del _ready del autoload.
	# La sesión puede terminar de restaurarse después de que los primeros
	# intentos de carga hayan salido; cubrimos también ese orden de arranque.
	if is_inside_tree():
		call_deferred("cargar_especies_jugables")
		call_deferred("cargar_perfiles_economicos")
		call_deferred("cargar_reglas_economia")
		if _auth.esta_autenticado():
			call_deferred("_cargar_catalogos_autenticados")


func _al_login_succeeded(_perfil: Dictionary) -> void:
	_cargar_catalogos_autenticados()


func _al_session_restored() -> void:
	_cargar_catalogos_autenticados()
	if not _simular_offline_prueba:
		forzar_actualizacion_catalogos_remotos()


func _cargar_catalogos_autenticados() -> void:
	if _auth == null or not _auth.esta_autenticado():
		return

	cargar_eterium_runtime()
	cargar_especie_eterium_game()
	cargar_personaje_social()
	cargar_personaje_regalos()
	cargar_relaciones_ecologicas()
	cargar_reinos_game()
	cargar_personajes_game()
	cargar_reglas_economia()


## Catálogo canónico de habilidades: independiente del snapshot geográfico.
func cargar_habilidades_dominios_game() -> void:
	if _simular_offline_prueba:
		return
	if not _esta_configurado():
		return
	if _request_habilidades_dominios_id >= 0:
		return
	_request_habilidades_dominios_id = get_rest("habilidades_dominios_game", API_HABILIDADES_DOMINIOS_GAME)
	if _request_habilidades_dominios_id < 0:
		push_warning("SupabaseClient: no se pudo solicitar el catálogo de habilidades.")


func _al_completar_habilidades_dominios_game(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	# La señal compartida multiplexa solicitudes; ignorar todo salvo la tabla propia.
	if request_id != _request_habilidades_dominios_id:
		return
	_request_habilidades_dominios_id = -1
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		push_warning("SupabaseClient: fallo al cargar habilidades_dominios_game (HTTP " + str(codigo_http) + ").")
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		push_warning("SupabaseClient: respuesta inválida del catálogo de habilidades.")
		return
	var habilidades: Array = []
	for registro_variant in json.data as Array:
		if not registro_variant is Dictionary:
			continue
		var registro := (registro_variant as Dictionary).duplicate(true)
		if str(registro.get("id", "")).strip_edges().is_empty():
			continue
		if str(registro.get("dominio_id", "")).strip_edges().is_empty():
			continue
		habilidades.append(registro)
	if not habilidades.is_empty():
		_guardar_cache_catalogo_remoto("habilidades_dominios_game", habilidades)
	habilidades_dominios_game_cargadas.emit(habilidades)


## Perfiles económicos canónicos: oficio, salario y consumo.
## Reglas económicas canónicas editables en Supabase.
## La última respuesta válida se conserva para partidas offline.
func cargar_reglas_economia() -> void:
	if _simular_offline_prueba or _reglas_economia_remotas_cargadas or _request_reglas_economia_id >= 0:
		return
	if not _esta_configurado():
		return
	_request_reglas_economia_id = get_rest(
		"game_economy_rules_v1",
		"select=rule_key,rule_value&rule_key=eq.torres_commerce_tax"
	)
	if _request_reglas_economia_id < 0:
		_request_reglas_economia_id = -1


func _al_completar_reglas_economia(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if request_id != _request_reglas_economia_id:
		return
	_request_reglas_economia_id = -1
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		push_warning("SupabaseClient: no se pudieron cargar las reglas económicas (HTTP %d). Se conserva la última caché válida." % codigo_http)
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		push_warning("SupabaseClient: las reglas económicas recibidas no tienen formato válido.")
		return
	var reglas_nuevas: Dictionary = {}
	for fila_variant in json.data as Array:
		if not fila_variant is Dictionary:
			continue
		var fila := fila_variant as Dictionary
		var clave := str(fila.get("rule_key", "")).strip_edges()
		var valor: Variant = fila.get("rule_value", null)
		if clave.is_empty() or not valor is Dictionary:
			continue
		reglas_nuevas[clave] = (valor as Dictionary).duplicate(true)
	if reglas_nuevas.is_empty():
		push_warning("SupabaseClient: Supabase no devolvió reglas económicas válidas; no se reemplaza la caché.")
		return
	_reglas_economia = reglas_nuevas
	_reglas_economia_remotas_cargadas = true
	_guardar_cache_catalogo_remoto("reglas_economia", _reglas_economia)
	reglas_economia_cargadas.emit(_reglas_economia.duplicate(true))


func obtener_regla_economia(clave: String) -> Dictionary:
	var valor: Variant = _reglas_economia.get(clave.strip_edges(), {})
	return (valor as Dictionary).duplicate(true) if valor is Dictionary else {}


func cargar_perfiles_economicos() -> void:
	if _simular_offline_prueba:
		return
	if _perfiles_economicos_remoto_cargado or _request_perfiles_economicos_id >= 0:
		return
	if not _esta_configurado():
		return
	_request_perfiles_economicos_id = get_rest(
		"personaje_game_perfiles_economicos",
		"select=personaje_game_id,oficio_clave,situacion_laboral,modalidad_ingreso,salario_diario,bono_diario,patrimonio_familiar,pagador_tipo,pagador_clave,presupuesto_pan_diario,reserva_pan_objetivo,preferencias_consumo,observaciones&activo=eq.true"
	)
	if _request_perfiles_economicos_id < 0:
		_request_perfiles_economicos_id = -1


func _al_completar_request_perfiles_economicos(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if request_id != _request_perfiles_economicos_id:
		return
	_request_perfiles_economicos_id = -1
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		push_warning("SupabaseClient: no se pudieron cargar los perfiles económicos (HTTP %d)." % codigo_http)
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		push_warning("SupabaseClient: perfiles económicos recibidos con formato inválido.")
		return
	var perfiles_nuevos: Array = []
	for perfil_variant in json.data as Array:
		if perfil_variant is Dictionary:
			perfiles_nuevos.append((perfil_variant as Dictionary).duplicate(true))
	if perfiles_nuevos.is_empty() and not _perfiles_economicos.is_empty():
		return
	_perfiles_economicos = perfiles_nuevos
	_perfiles_economicos_cargados = true
	_guardar_cache_catalogo_remoto("perfiles_economicos", _perfiles_economicos)
	_perfiles_economicos_remoto_cargado = true
	perfiles_economicos_cargados.emit(_perfiles_economicos.duplicate(true))


func obtener_perfiles_economicos() -> Array:
	return _perfiles_economicos.duplicate(true)


func obtener_perfil_economico_personaje(personaje_game_id: String) -> Dictionary:
	var id := personaje_game_id.strip_edges()
	if id.is_empty():
		return {}
	for perfil_variant in _perfiles_economicos:
		if not perfil_variant is Dictionary:
			continue
		var perfil := perfil_variant as Dictionary
		if str(perfil.get("personaje_game_id", "")) == id:
			return perfil.duplicate(true)
	return {}


func establecer_mundo_activo(activo: bool) -> void:
	_mundo_activo_en_escena = activo


func _ready() -> void:
	_cargar_catalogos_bundleados()
	_http = _crear_http_request()
	_http.request_completed.connect(_al_completar_solicitud)

	_http_eterium = _crear_http_request()
	_http_eterium.request_completed.connect(_al_completar_eterium_runtime)

	_http_especies = _crear_http_request()
	_http_especies.request_completed.connect(_al_completar_especies_jugables)

	_http_especie_eterium_game = _crear_http_request()
	_http_especie_eterium_game.request_completed.connect(_al_completar_especie_eterium_game)

	_http_personaje_social = _crear_http_request()
	_http_personaje_social.request_completed.connect(_al_completar_personaje_social)

	_http_personaje_regalos = _crear_http_request()
	_http_personaje_regalos.request_completed.connect(_al_completar_personaje_regalos)

	_http_relaciones_ecologicas = _crear_http_request()
	_http_relaciones_ecologicas.request_completed.connect(_al_completar_relaciones_ecologicas)

	_http_reinos_game = _crear_http_request()
	_http_reinos_game.request_completed.connect(_al_completar_reinos_game)

	_cargar_cache_especies_jugables(_ruta_cache_especies_jugables)
	call_deferred("cargar_eterium_runtime")
	call_deferred("cargar_especie_eterium_game")
	call_deferred("cargar_personaje_social")
	call_deferred("cargar_personaje_regalos")
	call_deferred("cargar_especies_jugables")
	call_deferred("cargar_relaciones_ecologicas")
	call_deferred("cargar_reinos_game")
	call_deferred("cargar_perfiles_economicos")
	request_completed.connect(_al_completar_request_perfiles_economicos)
	request_completed.connect(_al_completar_reglas_economia)
	request_completed.connect(_al_completar_habilidades_dominios_game)
	request_completed.connect(_al_completar_personajes_game)
	call_deferred("cargar_habilidades_dominios_game")

	_timer = Timer.new()
	_timer.wait_time = INTERVALO_SINCRONIZACION
	_timer.one_shot = true
	add_child(_timer)

	_timer.timeout.connect(
		_al_timer_sincronizacion
	)


func _crear_headers() -> PackedStringArray:
	if _auth == null:
		return PackedStringArray()

	var token: String = _auth.access_token if not _auth.access_token.is_empty() else _auth.SUPABASE_PUBLISHABLE_KEY
	return PackedStringArray([
		"apikey: " + _auth.SUPABASE_PUBLISHABLE_KEY,
		"Authorization: Bearer " + token,
		"Content-Type: application/json",
		"Accept: application/json"
	])


func _crear_http_request() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = HTTP_TIMEOUT
	add_child(request)
	return request


## Transporte REST/RPC compartido para repositories.
func solicitar_rpc(nombre: String, payload: Dictionary = {}) -> int:
	if not _esta_configurado():
		push_error("SupabaseClient: GarliaAuth no configurado.")
		return -1

	return _request_compartido("/rest/v1/rpc/" + nombre, HTTPClient.METHOD_POST, JSON.stringify(payload))

func get_rest(recurso: String, query: String = "") -> int:
	var path := "/rest/v1/" + recurso
	if not query.is_empty():
		path += "?" + query
	return _request_compartido(path, HTTPClient.METHOD_GET, "")

## Operaciones REST para repositorios de dominio. Conservan el transporte y los headers compartidos.
func post_rest(recurso: String, body: Dictionary, query: String = "") -> int:
	var path := "/rest/v1/" + recurso
	if not query.is_empty():
		path += "?" + query
	return _request_compartido(path, HTTPClient.METHOD_POST, JSON.stringify(body))


func patch_rest(recurso: String, query: String, body: Dictionary) -> int:
	var path := "/rest/v1/" + recurso
	if not query.is_empty():
		path += "?" + query
	return _request_compartido(path, HTTPClient.METHOD_PATCH, JSON.stringify(body))


func delete_rest(recurso: String, query: String) -> int:
	var path := "/rest/v1/" + recurso
	if not query.is_empty():
		path += "?" + query
	return _request_compartido(path, HTTPClient.METHOD_DELETE, "")

func _request_compartido(path: String, method: int, body: String) -> int:
	if _simular_offline_prueba:
		return -1
	if not _esta_configurado():
		push_error("SupabaseClient: no se puede realizar la solicitud sin GarliaAuth.")
		return -1

	var request_id := _next_request_id
	_next_request_id += 1
	var http := HTTPRequest.new()
	http.timeout = HTTP_TIMEOUT
	add_child(http)
	_requests_compartidos.append(http)
	var callback := func(resultado: int, codigo_http: int, cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
		_requests_compartidos.erase(http)
		if not _simular_offline_prueba:
			request_completed.emit(request_id, resultado, codigo_http, cabeceras, cuerpo)
		http.queue_free()
	http.request_completed.connect(callback, CONNECT_ONE_SHOT)
	var resultado := http.request(_auth.SUPABASE_URL + path, _crear_headers(), method, body)
	if resultado != OK:
		_requests_compartidos.erase(http)
		http.queue_free()
		call_deferred("_emitir_request_fallida", request_id)
	return request_id

func _emitir_request_fallida(request_id: int) -> void:
	request_completed.emit(request_id, HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


func obtener_diagnostico_debug() -> Dictionary:
	var auth_ok: bool = _auth != null
	var configurado: bool = _esta_configurado()
	var autenticado: bool = _auth != null and _auth.esta_autenticado()
	var solicitudes: Array[Dictionary] = []
	for par in [
		["mundo", _http],
		["eterium", _http_eterium],
		["especies", _http_especies],
		["especie_eterium_game", _http_especie_eterium_game],
		["personaje_social", _http_personaje_social],
		["personaje_regalos", _http_personaje_regalos],
		["relaciones_ecologicas", _http_relaciones_ecologicas],
		["reinos_game", _http_reinos_game]
	]:
		var nombre: String = str(par[0])
		var request: HTTPRequest = par[1] as HTTPRequest
		solicitudes.append({
			"nombre": nombre,
			"existe": is_instance_valid(request),
			"estado": request.get_http_client_status() if is_instance_valid(request) else -1
		})
	return {
		"auth_node": auth_ok,
		"configurado": configurado,
		"autenticado": autenticado,
		"url_configurada": _auth != null and not _auth.SUPABASE_URL.is_empty(),
		"publishable_key_configurada": _auth != null and not _auth.SUPABASE_PUBLISHABLE_KEY.is_empty(),
		"supabase_url": _auth.SUPABASE_URL if _auth != null else "<sin auth>",
		"requests": solicitudes,
		"cache": {
			"reinos_game": _reinos_game.size(),
			"especies_jugables": _especies_jugables.size(),
			"especie_eterium_game": _especie_eterium_game.size(),
			"personaje_social": _personaje_social.size(),
			"personaje_regalos": _personaje_regalos.size(),
			"relaciones_ecologicas": _relaciones_ecologicas.size(),
			"eterium_runtime": not _eterium_runtime.is_empty(),
			"mundo_activo": _mundo_activo_en_escena
		}
	}

func probar_conexion_debug() -> int:
	if _simular_offline_prueba:
		return -1
	if not _esta_configurado():
		return -1
	return get_rest("reinos_game", "select=id,clave,activo,orden&activo=eq.true&limit=1")

func _esta_configurado() -> bool:
	return _auth != null and not _auth.SUPABASE_URL.is_empty() and not _auth.SUPABASE_PUBLISHABLE_KEY.is_empty()


func esta_autenticado() -> bool:
	return _auth != null and _auth.esta_autenticado()


func cargar_relaciones_ecologicas() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null or not _auth.esta_autenticado():
		return
	if _relaciones_ecologicas_remotas_cargadas or _http_relaciones_ecologicas == null:
		return
	if _http_relaciones_ecologicas.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	var headers := _crear_headers()

	var resultado := _http_relaciones_ecologicas.request(
		_auth.SUPABASE_URL + API_RELACIONES_ECOLOGICAS,
		headers,
		HTTPClient.METHOD_GET
	)

	if resultado != OK:
		print(
			"SupabaseClient: no se pudo solicitar relaciones ecológicas → ",
			resultado
		)


func _al_completar_relaciones_ecologicas(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando relaciones ecológicas.")
		return

	if codigo_http < 200 or codigo_http >= 300:
		print(
			"SupabaseClient: HTTP ",
			codigo_http,
			" cargando relaciones ecológicas → ",
			cuerpo.get_string_from_utf8()
		)
		return

	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK:
		print("SupabaseClient: relaciones ecológicas no son JSON válido.")
		return

	if not json.data is Array:
		print("SupabaseClient: relaciones ecológicas no son una lista.")
		return

	var relaciones_nuevas: Array = []
	for relacion_variant in json.data as Array:
		if relacion_variant is Dictionary:
			relaciones_nuevas.append((relacion_variant as Dictionary).duplicate(true))
	if relaciones_nuevas.is_empty() and not _relaciones_ecologicas.is_empty():
		return
	_relaciones_ecologicas = relaciones_nuevas
	_relaciones_ecologicas_remotas_cargadas = true
	_guardar_cache_catalogo_remoto("relaciones_ecologicas", _relaciones_ecologicas)

	relaciones_ecologicas_cargadas.emit(_relaciones_ecologicas.duplicate(true))



func obtener_relaciones_ecologicas() -> Array:
	return _relaciones_ecologicas.duplicate(true)


## Catálogo liviano para actualizar el roster social sin descargar el snapshot
## geográfico completo mientras la partida está activa.
func cargar_personajes_game() -> void:
	if _simular_offline_prueba or not _esta_configurado():
		return
	if _request_personajes_game_id >= 0:
		return
	_request_personajes_game_id = get_rest("personajes_game", API_PERSONAJES_GAME.trim_prefix("/rest/v1/personajes_game?"))
	if _request_personajes_game_id < 0:
		_request_personajes_game_id = -1


func _al_completar_personajes_game(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if request_id != _request_personajes_game_id:
		return
	_request_personajes_game_id = -1
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		push_warning("SupabaseClient: no se pudo actualizar personajes_game (HTTP " + str(codigo_http) + ").")
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		push_warning("SupabaseClient: personajes_game no devolvió una lista JSON válida.")
		return
	var personajes: Array = []
	var ids_vistos: Dictionary = {}
	for personaje_variant in json.data as Array:
		if not personaje_variant is Dictionary:
			return
		var personaje := (personaje_variant as Dictionary).duplicate(true)
		var personaje_id := str(personaje.get("id", "")).strip_edges()
		if personaje_id.is_empty() or ids_vistos.has(personaje_id):
			return
		ids_vistos[personaje_id] = true
		personajes.append(personaje)
	if personajes.is_empty():
		return
	personajes_game_cargados.emit(personajes)


func cargar_reinos_game() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null:
		return
	if _http_reinos_game == null:
		return
	if _reinos_game_remotos_cargados:
		return
	if _http_reinos_game.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	var headers := _crear_headers()
	var resultado := _http_reinos_game.request(
		_auth.SUPABASE_URL + API_REINOS_GAME,
		headers,
		HTTPClient.METHOD_GET
	)

	if resultado != OK:
		print("SupabaseClient: no se pudo solicitar reinos_game → ", resultado)


func _al_completar_reinos_game(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando reinos_game.")
		return
	if codigo_http < 200 or codigo_http >= 300:
		print("SupabaseClient: HTTP ", codigo_http, " cargando reinos_game → ", cuerpo.get_string_from_utf8())
		return

	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		print("SupabaseClient: reinos_game no son una lista JSON válida.")
		return

	var reinos_nuevos: Array = []
	for reino_variant in json.data as Array:
		if reino_variant is Dictionary:
			reinos_nuevos.append((reino_variant as Dictionary).duplicate(true))
	if reinos_nuevos.is_empty() and not _reinos_game.is_empty():
		return
	_reinos_game = reinos_nuevos
	_reinos_game_remotos_cargados = true
	_guardar_cache_catalogo_remoto("reinos_game", _reinos_game)
	reinos_game_cargados.emit(_reinos_game.duplicate(true))


func obtener_reinos_game() -> Array:
	return _reinos_game.duplicate(true)


func obtener_reino_game(clave: String) -> Dictionary:
	for reino_variant in _reinos_game:
		if not reino_variant is Dictionary:
			continue
		var reino := reino_variant as Dictionary
		if str(reino.get("clave", "")) == clave:
			return reino.duplicate(true)
	return {}


func cargar_especies_jugables() -> void:
	if _simular_offline_prueba:
		return
	# Las especies jugables son catálogo público del juego.
	# Supabase RLS permite SELECT a anon y authenticated; no requieren sesión.
	if _auth == null:
		return

	# La caché local sirve inmediatamente a las escenas, pero no debe impedir
	# consultar Supabase para recibir cambios canónicos más recientes.
	if not _especies_jugables.is_empty():
		especies_jugables_cargadas.emit(_especies_jugables.duplicate(true))
	if _especies_jugables_remotas_cargadas:
		return
	if _http_especies == null:
		return
	if _http_especies.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	_intentos_especies_jugables += 1
	var headers := _crear_headers()
	var resultado := _http_especies.request(
		_auth.SUPABASE_URL + API_ESPECIES_JUGABLES,
		headers,
		HTTPClient.METHOD_GET
	)

	if resultado != OK:
		print("SupabaseClient: no se pudo solicitar especies jugables → ", resultado)
		_reintentar_carga_especies_jugables("inicio de solicitud " + str(resultado))


func _al_completar_especies_jugables(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando especies jugables. Resultado: ", resultado)
		_reintentar_carga_especies_jugables("resultado de red " + str(resultado))
		return

	if codigo_http < 200 or codigo_http >= 300:
		if codigo_http == 408 or codigo_http == 425 or codigo_http == 429 or codigo_http >= 500:
			_reintentar_carga_especies_jugables("HTTP " + str(codigo_http))
		else:
			print("SupabaseClient: HTTP ", codigo_http, " cargando especies jugables → ", cuerpo.get_string_from_utf8())
		return

	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK:
		print("SupabaseClient: especies jugables no son JSON válido.")
		_reintentar_carga_especies_jugables("respuesta JSON inválida")
		return

	if not json.data is Array:
		print("SupabaseClient: especies jugables no son una lista.")
		_reintentar_carga_especies_jugables("formato de respuesta inesperado")
		return

	var especies := _normalizar_especies_jugables(json.data as Array)

	if especies.is_empty():
		# Una respuesta vacía no debe borrar un catálogo válido que ya se
		# recuperó de la caché local. Sin caché, conservamos el reintento normal.
		print("SupabaseClient: Supabase respondió sin especies activas.")
		if _especies_jugables.is_empty():
			especies_jugables_cargadas.emit([])
			_reintentar_carga_especies_jugables("catálogo vacío")
		else:
			_reintentar_carga_especies_jugables("catálogo remoto vacío; se conserva la caché")
		return

	_intentos_especies_jugables = 0
	_especies_jugables = especies
	_especies_jugables_remotas_cargadas = true
	_guardar_cache_especies_jugables(especies, _ruta_cache_especies_jugables)
	especies_jugables_cargadas.emit(especies.duplicate(true))



func _normalizar_especies_jugables(datos: Array) -> Array:
	var especies: Array = []
	for item_variant in datos:
		if not item_variant is Dictionary:
			continue
		var item := (item_variant as Dictionary).duplicate(true)
		if str(item.get("id", "")).strip_edges().is_empty():
			continue
		if str(item.get("clave", "")).strip_edges().is_empty():
			continue
		if str(item.get("nombre", "")).strip_edges().is_empty():
			continue
		especies.append(item)
	return especies


func _cargar_cache_especies_jugables(
	ruta: String = CACHE_ESPECIES_JUGABLES_PATH
) -> bool:
	if not FileAccess.file_exists(ruta):
		return false
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return false
	var contenido := archivo.get_as_text()
	archivo.close()
	var json := JSON.new()
	if json.parse(contenido) != OK or not json.data is Dictionary:
		push_warning("SupabaseClient: caché local de especies inválida; se solicitará el catálogo remoto.")
		return false
	var raiz := json.data as Dictionary
	if int(raiz.get("version", 0)) != CACHE_ESPECIES_JUGABLES_VERSION:
		push_warning("SupabaseClient: versión de caché de especies no compatible.")
		return false
	var datos_variant: Variant = raiz.get("especies", [])
	if not datos_variant is Array:
		return false
	var especies := _normalizar_especies_jugables(datos_variant as Array)
	if especies.is_empty():
		return false
	_especies_jugables = especies
	especies_jugables_cargadas.emit(especies.duplicate(true))
	return true


func _guardar_cache_especies_jugables(
	especies: Array,
	ruta: String = CACHE_ESPECIES_JUGABLES_PATH
) -> bool:
	var normalizadas := _normalizar_especies_jugables(especies)
	if normalizadas.is_empty():
		return false
	var directorio := ProjectSettings.globalize_path(ruta).get_base_dir()
	var error_directorio := DirAccess.make_dir_recursive_absolute(directorio)
	if error_directorio != OK and error_directorio != ERR_ALREADY_EXISTS:
		push_warning("SupabaseClient: no se pudo crear el directorio de caché de especies.")
		return false
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if archivo == null:
		push_warning("SupabaseClient: no se pudo escribir la caché local de especies.")
		return false
	archivo.store_string(JSON.stringify({
		"version": CACHE_ESPECIES_JUGABLES_VERSION,
		"especies": normalizadas
	}))
	archivo.close()
	return true


func _reintentar_carga_especies_jugables(motivo: String) -> void:
	if _reintento_especies_programado or _especies_jugables_remotas_cargadas:
		return
	var espera := RETRASO_REINTENTO * float(maxi(_intentos_especies_jugables, 1))
	if _intentos_especies_jugables >= MAX_INTENTOS_INICIALES:
		# Tras los intentos rápidos iniciales, conservar recuperación automática
		# sin martillar el endpoint: una comprobación cada 30 segundos.
		_intentos_especies_jugables = 0
		espera = INTERVALO_REINTENTO_ESPECIES

	_reintento_especies_programado = true
	await get_tree().create_timer(espera).timeout
	_reintento_especies_programado = false
	if not is_inside_tree() or _especies_jugables_remotas_cargadas:
		return
	cargar_especies_jugables()

func obtener_especies_jugables() -> Array:
	return _especies_jugables.duplicate(true)

func cargar_personaje_regalos() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null or not _auth.esta_autenticado():
		return

	if _personaje_regalos_remoto_cargado or _http_personaje_regalos == null:
		return
	if _http_personaje_regalos.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var headers := _crear_headers()
	var resultado := _http_personaje_regalos.request(
		_auth.SUPABASE_URL + API_PERSONAJE_REGALOS,
		headers,
		HTTPClient.METHOD_GET
	)
	if resultado != OK:
		print("SupabaseClient: no se pudo solicitar preferencias de regalos → ", resultado)


func _al_completar_personaje_regalos(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando preferencias de regalos.")
		return
	if codigo_http < 200 or codigo_http >= 300:
		print("SupabaseClient: HTTP ", codigo_http, " cargando preferencias de regalos → ", cuerpo.get_string_from_utf8())
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		print("SupabaseClient: preferencias de regalos no son JSON válido.")
		return
	var regalos_nuevos: Array = []
	for regalo_variant in json.data as Array:
		if regalo_variant is Dictionary:
			regalos_nuevos.append((regalo_variant as Dictionary).duplicate(true))
	if regalos_nuevos.is_empty() and not _personaje_regalos.is_empty():
		return
	_personaje_regalos = regalos_nuevos
	_personaje_regalos_remoto_cargado = true
	_guardar_cache_catalogo_remoto("personaje_regalos", _personaje_regalos)
	personaje_regalos_cargados.emit(_personaje_regalos.duplicate(true))


func obtener_personaje_regalos() -> Array:
	return _personaje_regalos.duplicate(true)


func cargar_personaje_social() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null or not _auth.esta_autenticado():
		return

	if _personaje_social_remoto_cargado or _http_personaje_social == null:
		return
	if _http_personaje_social.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	var headers := _crear_headers()

	var resultado := _http_personaje_social.request(
		_auth.SUPABASE_URL + API_PERSONAJE_SOCIAL,
		headers,
		HTTPClient.METHOD_GET
	)

	if resultado != OK:
		print("SupabaseClient: no se pudo solicitar reglas sociales → ", resultado)


func _al_completar_personaje_social(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando reglas sociales.")
		return
	if codigo_http < 200 or codigo_http >= 300:
		print("SupabaseClient: HTTP ", codigo_http, " cargando reglas sociales → ", cuerpo.get_string_from_utf8())
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		print("SupabaseClient: reglas sociales no son una lista JSON válida.")
		return
	var reglas_nuevas: Array = []
	for regla_variant in json.data as Array:
		if regla_variant is Dictionary:
			reglas_nuevas.append((regla_variant as Dictionary).duplicate(true))
	if reglas_nuevas.is_empty() and not _personaje_social.is_empty():
		return
	_personaje_social = reglas_nuevas
	_personaje_social_remoto_cargado = true
	_guardar_cache_catalogo_remoto("personaje_social", _personaje_social)
	personaje_social_cargado.emit(_personaje_social.duplicate(true))


func obtener_personaje_social() -> Array:
	return _personaje_social.duplicate(true)


func obtener_regla_social_personaje(personaje_id: String) -> Dictionary:
	for regla_variant in _personaje_social:
		if not regla_variant is Dictionary:
			continue
		var regla := regla_variant as Dictionary
		if str(regla.get("personaje_game_id", "")) == personaje_id:
			return regla.duplicate(true)
	return {}


func cargar_especie_eterium_game() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null or not _auth.esta_autenticado():
		return

	if _especie_eterium_game_remoto_cargado:
		return
	if _http_especie_eterium_game == null:
		return
	if _http_especie_eterium_game.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var headers := _crear_headers()
	var resultado := _http_especie_eterium_game.request(
		_auth.SUPABASE_URL + API_ESPECIE_ETERIUM_GAME,
		headers,
		HTTPClient.METHOD_GET
	)
	if resultado != OK:
		print("SupabaseClient: no se pudo solicitar reglas Eterium de especies → ", resultado)


func _al_completar_especie_eterium_game(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando reglas Eterium de especies.")
		return
	if codigo_http < 200 or codigo_http >= 300:
		print("SupabaseClient: HTTP ", codigo_http, " cargando reglas Eterium de especies → ", cuerpo.get_string_from_utf8())
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK or not json.data is Array:
		print("SupabaseClient: reglas Eterium de especies no son una lista JSON válida.")
		return
	var reglas_nuevas: Array = []
	for regla_variant in json.data as Array:
		if regla_variant is Dictionary:
			reglas_nuevas.append((regla_variant as Dictionary).duplicate(true))
	if reglas_nuevas.is_empty() and not _especie_eterium_game.is_empty():
		return
	_especie_eterium_game = reglas_nuevas
	_especie_eterium_game_cargado = not _especie_eterium_game.is_empty()
	_especie_eterium_game_remoto_cargado = true
	_guardar_cache_catalogo_remoto("especie_eterium_game", _especie_eterium_game)
	especie_eterium_game_cargado.emit(_especie_eterium_game.duplicate(true))


func tiene_especie_eterium_game() -> bool:
	return not _especie_eterium_game.is_empty()


func especie_eterium_game_esta_cargado() -> bool:
	return _especie_eterium_game_cargado


func obtener_especie_eterium_game() -> Array:
	return _especie_eterium_game.duplicate(true)


func cargar_eterium_runtime() -> void:
	if _simular_offline_prueba:
		return
	if _auth == null or not _auth.esta_autenticado():
		return

	if _eterium_runtime_remoto_cargado:
		return

	if _http_eterium == null:
		return
	if _http_eterium.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	if _auth.SUPABASE_PUBLISHABLE_KEY.is_empty():
		return

	var headers := _crear_headers()

	var resultado := _http_eterium.request(
		_auth.SUPABASE_URL + RPC_ETERIUM_RUNTIME,
		headers,
		HTTPClient.METHOD_POST,
		"{}"
	)

	if resultado != OK:
		print(
			"SupabaseClient: no se pudo iniciar carga de Eterium → ",
			resultado
		)


func _al_completar_eterium_runtime(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		print("SupabaseClient: error de red cargando Eterium.")
		return

	if codigo_http < 200 or codigo_http >= 300:
		print(
			"SupabaseClient: HTTP ",
			codigo_http,
			" cargando Eterium → ",
			cuerpo.get_string_from_utf8()
		)
		return

	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK:
		print("SupabaseClient: respuesta Eterium no es JSON válido.")
		return

	if not json.data is Dictionary:
		print("SupabaseClient: respuesta Eterium no es un objeto JSON.")
		return

	var datos := json.data as Dictionary
	var reglas_variant: Variant = datos.get("reglas", {})
	var organismos_variant: Variant = datos.get("organismos", [])

	if not reglas_variant is Dictionary:
		print("SupabaseClient: faltan las reglas canónicas de Eterium.")
		return

	if not organismos_variant is Array:
		print("SupabaseClient: faltan los perfiles canónicos de organismos.")
		return

	_eterium_runtime = datos.duplicate(true)
	_eterium_runtime_remoto_cargado = true
	_guardar_cache_catalogo_remoto("eterium_runtime", _eterium_runtime)


	eterium_runtime_cargado.emit(
		_eterium_runtime.duplicate(true)
	)


func tiene_eterium_runtime() -> bool:
	return not _eterium_runtime.is_empty()


func obtener_eterium_reglas() -> Dictionary:
	var reglas_variant: Variant = _eterium_runtime.get(
		"reglas",
		{}
	)

	if reglas_variant is Dictionary:
		return (reglas_variant as Dictionary).duplicate(true)

	return {}


func obtener_eterium_organismos() -> Array:
	var organismos_variant: Variant = _eterium_runtime.get(
		"organismos",
		[]
	)

	if organismos_variant is Array:
		return (organismos_variant as Array).duplicate(true)

	return []


func obtener_eterium_organismo(organismo_id: String) -> Dictionary:
	if organismo_id.is_empty():
		return {}

	for organismo_variant in obtener_eterium_organismos():
		if not organismo_variant is Dictionary:
			continue

		var organismo := organismo_variant as Dictionary
		if str(organismo.get("organismo_id", "")) == organismo_id:
			return organismo.duplicate(true)

	return {}


func esta_conectado() -> bool:
	return _sincronizacion_inicial_realizada

func iniciar_sincronizacion() -> void:
	if _solicitud_en_curso:
		return

	_intento_actual = 0
	_solicitar_mundo()


func cargar_mundo_inicial() -> void:
	iniciar_sincronizacion()


func solicitar_actualizacion() -> void:
	if _solicitud_en_curso:
		return

	_intento_actual = 0
	_solicitar_mundo()


func _solicitar_mundo() -> void:
	if _simular_offline_prueba:
		_solicitud_en_curso = false
		_programar_siguiente_sincronizacion()
		return
	if _solicitud_en_curso:
		return

	if not _esta_configurado():
		error_conexion.emit(
			"Falta configurar las credenciales públicas de Supabase."
		)

		_programar_siguiente_sincronizacion()
		return

	if _intento_actual >= MAX_INTENTOS_INICIALES:
		_solicitud_en_curso = false
		_programar_siguiente_sincronizacion()
		return

	_intento_actual += 1
	_solicitud_en_curso = true

	var headers := _crear_headers()

	var resultado := _http.request(
		_auth.SUPABASE_URL + RPC_MUNDO,
		headers,
		HTTPClient.METHOD_POST,
		"{}"
	)

	if resultado != OK:
		_solicitud_en_curso = false
		_manejar_error(
			"No se pudo iniciar la solicitud HTTP: "
			+ str(resultado)
		)


func _al_completar_solicitud(
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if _simular_offline_prueba:
		return
	_solicitud_en_curso = false

	if resultado != HTTPRequest.RESULT_SUCCESS:
		_manejar_error(
			"Error de red: "
			+ str(resultado)
		)
		return

	var texto := cuerpo.get_string_from_utf8()

	if codigo_http < 200 or codigo_http >= 300:
		_manejar_error(
			"HTTP "
			+ str(codigo_http)
			+ ": "
			+ texto
		)
		return

	var json := JSON.new()
	var error_parseo := json.parse(texto)

	if error_parseo != OK:
		_manejar_error(
			"La respuesta no es JSON válido."
		)
		return

	if not json.data is Dictionary:
		_manejar_error(
			"La respuesta del mundo no es un objeto JSON."
		)
		return

	var datos: Dictionary = json.data

	if not _mundo_valido(datos):
		_manejar_error(
			"La respuesta no contiene los datos "
			+ "necesarios del mundo."
		)
		return

	_sincronizacion_inicial_realizada = true


	mundo_cargado.emit(
		datos
	)

	_programar_siguiente_sincronizacion()


func _mundo_valido(
	datos: Dictionary
) -> bool:
	return WorldSnapshotValidatorScript.es_valido(datos)


func _manejar_error(
	mensaje: String
) -> void:
	print(
		"SupabaseClient: ",
		mensaje
	)

	if _intento_actual < MAX_INTENTOS_INICIALES:
		await get_tree().create_timer(
			RETRASO_REINTENTO
		).timeout

		if not is_inside_tree():
			return

		_solicitar_mundo()
		return

	error_conexion.emit(
		mensaje
	)

	_programar_siguiente_sincronizacion()


func _programar_siguiente_sincronizacion() -> void:
	if _timer == null:
		return

	if not is_inside_tree():
		return

	_timer.start(
		INTERVALO_SINCRONIZACION
	)


func _al_timer_sincronizacion() -> void:
	if _simular_offline_prueba:
		_programar_siguiente_sincronizacion()
		return
	# Los catálogos son pequeños y se pueden reintentar mientras hay partida.
	# Una descarga fallida conserva la última caché; una respuesta válida la
	# reemplaza. La actualización periódica también detecta cambios nuevos.
	_actualizar_catalogos_remotos_si_corresponde()

	if _solicitud_en_curso:
		_programar_siguiente_sincronizacion()
		return

	# El mundo completo (~0.86 MB actualmente) no se necesita en tiempo real
	# durante una partida. Evitamos descargar y parsear ese snapshot mientras
	# el jugador está jugando para no provocar picos de CPU/IO.
	if _mundo_activo_en_escena:
		_programar_siguiente_sincronizacion()
		return

	_intento_actual = 0
	_solicitar_mundo()


func _actualizar_catalogos_remotos_si_corresponde() -> void:
	if _auth == null or not _auth.esta_autenticado():
		return
	var ahora := Time.get_ticks_msec()
	if (
		_ultima_actualizacion_catalogos_ms == 0
		or ahora - _ultima_actualizacion_catalogos_ms >= INTERVALO_ACTUALIZACION_CATALOGOS_MS
	):
		_eterium_runtime_remoto_cargado = false
		_especie_eterium_game_remoto_cargado = false
		_personaje_social_remoto_cargado = false
		_personaje_regalos_remoto_cargado = false
		_relaciones_ecologicas_remotas_cargadas = false
		_reinos_game_remotos_cargados = false
		_perfiles_economicos_remoto_cargado = false
		_reglas_economia_remotas_cargadas = false
		_ultima_actualizacion_catalogos_ms = ahora
	_cargar_catalogos_autenticados()
	cargar_perfiles_economicos()
	cargar_habilidades_dominios_game()
