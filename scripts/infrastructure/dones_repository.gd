extends Node
class_name DonesRepositoryService
## Acceso de datos del sistema de Dones.
## Supabase conserva catálogo, aprendizaje y asignaciones; este nodo solo transporta y valida respuestas.

signal catalogo_cargado(catalogo: Dictionary)
signal estado_personaje_cargado(personaje_instancia_id: String, aprendizaje: Array, asignaciones: Array)
signal auditoria_cargada(don_id: String, entradas: Array)
signal operacion_completada(operacion: String, exito: bool, detalle: String)
signal error_repositorio(mensaje: String)

const TABLAS_CATALOGO := {
	"tipos": "dones_tipos",
	"categorias": "dones_categorias",
	"dones": "dones_catalogo_visible",
	"efectos": "dones_efectos_registro",
	"composicion": "dones_composicion",
	"especiales": "dones_comportamientos_especiales"
}

var _client: GarliaSupabaseClient = null
var _auth: GarliaAuth = null
var _requests: Dictionary = {}
var _catalogo: Dictionary = {
	"tipos": [],
	"categorias": [],
	"dones": [],
	"efectos": [],
	"composicion": [],
	"especiales": []
}
var _catalogo_pendiente: int = 0
var _catalogo_en_carga: bool = false
var _estado_pendiente: Dictionary = {}
var _personaje_actual_id: String = ""


func _ready() -> void:
	call_deferred("_configurar_cliente")


func _configurar_cliente() -> void:
	_client = get_node_or_null("/root/SupabaseClient") as GarliaSupabaseClient
	_auth = get_node_or_null("/root/GarliaAuth") as GarliaAuth
	if _client == null or _auth == null:
		error_repositorio.emit("DonesRepository: faltan SupabaseClient o GarliaAuth.")
		return
	if not _client.request_completed.is_connected(_al_request_completed):
		_client.request_completed.connect(_al_request_completed)
	if not _auth.login_succeeded.is_connected(_al_login_succeeded):
		_auth.login_succeeded.connect(_al_login_succeeded)
	if not _auth.session_restored.is_connected(_al_session_restored):
		_auth.session_restored.connect(_al_session_restored)
	if not _auth.session_restore_finished.is_connected(_al_session_restore_finished):
		_auth.session_restore_finished.connect(_al_session_restore_finished)
	if _auth.esta_autenticado():
		call_deferred("cargar_catalogo")


func _al_login_succeeded(_perfil: Dictionary) -> void:
	cargar_catalogo()


func _al_session_restored() -> void:
	cargar_catalogo()


func _al_session_restore_finished() -> void:
	# La restauración puede finalizar después de que el repositorio haya
	# perdido el primer intento de carga durante el arranque en frío.
	if _auth != null and _auth.esta_autenticado():
		cargar_catalogo()


func obtener_catalogo() -> Dictionary:
	return _catalogo.duplicate(true)


func obtener_personaje_actual_id() -> String:
	return _personaje_actual_id


func cargar_catalogo() -> void:
	if _client == null or _auth == null:
		_configurar_cliente()
	if _client == null or _auth == null or not _auth.esta_autenticado():
		return
	if _catalogo_en_carga:
		return
	_catalogo_en_carga = true
	_catalogo_pendiente = TABLAS_CATALOGO.size()
	for clave_variant in TABLAS_CATALOGO:
		var clave := str(clave_variant)
		var tabla := str(TABLAS_CATALOGO[clave_variant])
		var query := "select=*&order=1.asc"
		match clave:
			"tipos":
				query = "select=id,nombre,orden,activo&activo=eq.true&order=orden.asc"
			"categorias":
				query = "select=id,tipo_id,clave,nombre,referencia_tipo,referencia_id,orden,activo&activo=eq.true&order=tipo_id.asc,orden.asc"
			"dones":
				query = "select=id,clave,categoria_id,nombre,descripcion,icono,estado,visibilidad,visibilidad_requisitos,version_definicion,modalidad,activacion,coste,condiciones,objetivos,interrupciones,persistencia,requisitos_aprendizaje,comportamiento_especial&order=nombre.asc"
			"efectos":
				query = "select=clave,familia,nombre,descripcion,esquema_parametros,version_contrato,activo&activo=eq.true&order=familia.asc,clave.asc"
			"composicion":
				query = "select=id,don_id,efecto_clave,orden,parametros,objetivo,duracion&order=orden.asc"
			"especiales":
				query = "select=id,nombre,descripcion,version_contrato,activo&activo=eq.true&order=id.asc"
		_solicitar_rest("catalogo:" + clave, tabla, query)


func registrar_personaje(
	personaje_instancia_id: String,
	nombre: String,
	especie_id: String = ""
) -> void:
	var identidad := personaje_instancia_id.strip_edges()
	if identidad.is_empty():
		error_repositorio.emit("DonesRepository: falta la identidad estable del personaje.")
		return
	if _auth == null or not _auth.esta_autenticado():
		return
	_personaje_actual_id = identidad
	_solicitar_rpc(
		"registrar_personaje",
		"registrar_personaje_instancia_dones_v1",
		{
			"p_id": identidad,
			"p_nombre": nombre.strip_edges(),
			"p_especie_id": especie_id.strip_edges()
		},
		{"personaje_instancia_id": identidad}
	)


func cargar_estado_personaje(personaje_instancia_id: String) -> void:
	var identidad := personaje_instancia_id.strip_edges()
	if identidad.is_empty():
		error_repositorio.emit("DonesRepository: no se puede cargar progreso sin identidad de personaje.")
		return
	_personaje_actual_id = identidad
	_estado_pendiente[identidad] = {
		"aprendizaje": [],
		"asignaciones": [],
		"restantes": 2
	}
	_solicitar_rest(
		"estado:aprendizaje:" + identidad,
		"dones_aprendidos",
		"select=id,personaje_instancia_id,don_id,estado,descubierto_en,aprendido_en,retirado_en,origen,motivo&personaje_instancia_id=eq." + identidad
	)
	_solicitar_rest(
		"estado:asignaciones:" + identidad,
		"dones_asignaciones",
		"select=id,personaje_instancia_id,tipo_id,espacio,don_id,actualizado_en&personaje_instancia_id=eq." + identidad + "&order=actualizado_en.desc"
	)


func guardar_don_equipado(don_id: String = "") -> void:
	if _personaje_actual_id.is_empty():
		operacion_completada.emit("equipar", false, "No hay personaje activo.")
		return
	_solicitar_rpc(
		"equipar",
		"equipar_don_v1",
		{
			"p_personaje_instancia_id": _personaje_actual_id,
			"p_don_id": don_id if not don_id.is_empty() else null
		},
		{"personaje_instancia_id": _personaje_actual_id}
	)


func aprender_don(don_id: String) -> void:
	if _personaje_actual_id.is_empty():
		operacion_completada.emit("aprender", false, "No hay personaje activo.")
		return
	if don_id.strip_edges().is_empty():
		operacion_completada.emit("aprender", false, "No se seleccionó un Don.")
		return
	_solicitar_rpc(
		"aprender",
		"aprender_don_propio_v1",
		{
			"p_personaje_instancia_id": _personaje_actual_id,
			"p_don_id": don_id
		},
		{"personaje_instancia_id": _personaje_actual_id}
	)


func admin_conceder(don_id: String, motivo: String = "") -> void:
	if _personaje_actual_id.is_empty():
		operacion_completada.emit("conceder", false, "No hay personaje activo.")
		return
	_solicitar_rpc(
		"conceder",
		"admin_conceder_don_v1",
		{
			"p_personaje_instancia_id": _personaje_actual_id,
			"p_don_id": don_id,
			"p_motivo": motivo
		},
		{"personaje_instancia_id": _personaje_actual_id}
	)


func admin_retirar(don_id: String, motivo: String = "") -> void:
	if _personaje_actual_id.is_empty():
		operacion_completada.emit("retirar", false, "No hay personaje activo.")
		return
	_solicitar_rpc(
		"retirar",
		"admin_retirar_don_v1",
		{
			"p_personaje_instancia_id": _personaje_actual_id,
			"p_don_id": don_id,
			"p_motivo": motivo
		},
		{"personaje_instancia_id": _personaje_actual_id}
	)


func cargar_auditoria_don(don_id: String) -> void:
	var identidad := don_id.strip_edges()
	if identidad.is_empty() or _auth == null or not _auth.esta_autenticado() or not _auth.es_admin():
		return
	_solicitar_rest(
		"auditoria:" + identidad,
		"dones_catalogo_auditoria",
		"select=id,accion,version_definicion,cambios,creado_en,administrador_id&don_id=eq." + identidad + "&order=creado_en.desc&limit=12"
	)


func admin_crear_categoria(tipo_id: String, clave: String, nombre: String, orden: int = 0) -> void:
	var tipo := tipo_id.strip_edges()
	var id := clave.strip_edges().to_lower()
	var etiqueta := nombre.strip_edges()
	if tipo.is_empty() or id.is_empty() or etiqueta.is_empty():
		operacion_completada.emit("crear_categoria", false, "Faltan tipo, clave o nombre.")
		return
	_solicitar_rpc(
		"crear_categoria",
		"admin_crear_categoria_don_v1",
		{
			"p_tipo_id": tipo,
			"p_clave": id,
			"p_nombre": etiqueta,
			"p_orden": orden
		}
	)


func admin_guardar_don(don_id: String, payload: Dictionary) -> void:
	_solicitar_rpc(
		"guardar_don",
		"admin_guardar_don_v1",
		{"p_don_id": don_id if not don_id.is_empty() else null, "p_payload": payload.duplicate(true)}
	)


func admin_guardar_composicion(don_id: String, efectos: Array[Dictionary]) -> void:
	_solicitar_rpc(
		"guardar_composicion",
		"admin_guardar_composicion_don_v1",
		{"p_don_id": don_id, "p_efectos": efectos.duplicate(true)}
	)


func _solicitar_rest(clave: String, tabla: String, query: String) -> void:
	if _client == null:
		error_repositorio.emit("DonesRepository: SupabaseClient no configurado.")
		return
	var request_id := _client.get_rest(tabla, query)
	if request_id < 0:
		_error_solicitud(clave, "No se pudo iniciar la consulta.")
		return
	_requests[request_id] = {"clave": clave, "tipo": "rest"}


func _solicitar_rpc(clave: String, nombre: String, payload: Dictionary, contexto: Dictionary = {}) -> void:
	if _client == null:
		error_repositorio.emit("DonesRepository: SupabaseClient no configurado.")
		return
	var request_id := _client.solicitar_rpc(nombre, payload)
	if request_id < 0:
		_error_solicitud(clave, "No se pudo iniciar la operación.")
		return
	_requests[request_id] = {
		"clave": clave,
		"tipo": "rpc",
		"contexto": contexto.duplicate(true)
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
	var clave := str(pendiente.get("clave", ""))
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		_error_solicitud(clave, "HTTP %d · %s" % [codigo_http, cuerpo.get_string_from_utf8().left(240)])
		return

	var texto := cuerpo.get_string_from_utf8()
	var datos: Variant = JSON.parse_string(texto) if not texto.is_empty() else null
	if str(pendiente.get("tipo", "")) == "rpc":
		_al_rpc_completado(clave, pendiente, datos)
		return
	_al_rest_completado(clave, datos)


func _al_rpc_completado(clave: String, pendiente: Dictionary, datos: Variant) -> void:
	var contexto: Dictionary = pendiente.get("contexto", {})
	match clave:
		"registrar_personaje":
			var identidad := str(contexto.get("personaje_instancia_id", ""))
			operacion_completada.emit("registrar_personaje", true, identidad)
			cargar_estado_personaje(identidad)
		"equipar":
			operacion_completada.emit("equipar", true, "Don equipado actualizado.")
			cargar_estado_personaje(str(contexto.get("personaje_instancia_id", "")))
		"aprender":
			operacion_completada.emit("aprender", true, "Don añadido a tu partida.")
			cargar_estado_personaje(str(contexto.get("personaje_instancia_id", "")))
		"conceder":
			operacion_completada.emit("conceder", true, "Don concedido.")
			cargar_estado_personaje(str(contexto.get("personaje_instancia_id", "")))
		"retirar":
			operacion_completada.emit("retirar", true, "Don retirado.")
			cargar_estado_personaje(str(contexto.get("personaje_instancia_id", "")))
		"guardar_don":
			var don_id := str(datos) if datos is String else ""
			operacion_completada.emit("guardar_don", true, don_id)
			cargar_catalogo()
		"guardar_composicion":
			operacion_completada.emit("guardar_composicion", true, "Composición guardada.")
			cargar_catalogo()
		"crear_categoria":
			operacion_completada.emit("crear_categoria", true, "Categoría creada.")
			cargar_catalogo()


func _al_rest_completado(clave: String, datos: Variant) -> void:
	if not datos is Array:
		_error_solicitud(clave, "La respuesta no es una lista JSON.")
		return
	var filas: Array = []
	for fila_variant in datos as Array:
		if fila_variant is Dictionary:
			filas.append((fila_variant as Dictionary).duplicate(true))

	if clave.begins_with("catalogo:"):
		var seccion := clave.trim_prefix("catalogo:")
		_catalogo[seccion] = filas
		_catalogo_pendiente = maxi(_catalogo_pendiente - 1, 0)
		if _catalogo_pendiente == 0:
			_catalogo_en_carga = false
			catalogo_cargado.emit(_catalogo.duplicate(true))
		return

	if clave.begins_with("auditoria:"):
		var don_id := clave.trim_prefix("auditoria:")
		auditoria_cargada.emit(don_id, filas)
		return

	if clave.begins_with("estado:"):
		var partes := clave.split(":", false)
		if partes.size() != 3:
			return
		var tipo := partes[1]
		var identidad := partes[2]
		if not _estado_pendiente.has(identidad):
			return
		var estado: Dictionary = _estado_pendiente[identidad]
		if tipo == "aprendizaje":
			estado["aprendizaje"] = filas
		elif tipo == "asignaciones":
			estado["asignaciones"] = filas
		estado["restantes"] = maxi(int(estado.get("restantes", 1)) - 1, 0)
		if int(estado["restantes"]) == 0:
			_estado_pendiente.erase(identidad)
			estado_personaje_cargado.emit(
				identidad,
				(estado.get("aprendizaje", []) as Array).duplicate(true),
				(estado.get("asignaciones", []) as Array).duplicate(true)
			)


func _error_solicitud(clave: String, mensaje: String) -> void:
	if clave.begins_with("catalogo:"):
		_catalogo_pendiente = maxi(_catalogo_pendiente - 1, 0)
		if _catalogo_pendiente == 0:
			_catalogo_en_carga = false
			error_repositorio.emit("No se pudo completar la carga del catálogo de Dones: " + mensaje)
			return
	if clave.begins_with("estado:"):
		var partes := clave.split(":", false)
		if partes.size() == 3 and _estado_pendiente.has(partes[2]):
			_estado_pendiente.erase(partes[2])
	if clave in ["equipar", "aprender", "conceder", "retirar", "guardar_don", "guardar_composicion", "crear_categoria"]:
		operacion_completada.emit(clave, false, mensaje)
	error_repositorio.emit("DonesRepository · " + clave + ": " + mensaje)
