extends Node

const AuthScript = preload("res://scripts/infrastructure/garlia_auth.gd")
const ClientScript = preload("res://scripts/infrastructure/supabase_client.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var auth = AuthScript.new()
	auth.simular_offline = true
	var auth_resultado: Variant = await auth._hacer_peticion(
		"https://example.invalid/auth/v1/token",
		HTTPClient.METHOD_POST,
		PackedStringArray(),
		"{}"
	)
	if not auth_resultado is Dictionary or int(auth_resultado.get("result_code", -1)) != HTTPRequest.RESULT_REQUEST_FAILED:
		errores.append("La autenticación no bloqueó su transporte HTTP en modo offline.")
	if auth.get("_request") != null:
		errores.append("La autenticación creó una solicitud HTTP estando offline.")

	GarliaAuth.simular_offline = true
	var sala_resultado: Variant = await GarliaSalas._hacer_peticion(
		"https://example.invalid/rest/v1/salas",
		HTTPClient.METHOD_GET,
		PackedStringArray()
	)
	if sala_resultado != null:
		errores.append("El transporte de salas no fue bloqueado por el modo offline.")
	var validacion_token: Dictionary = await GarliaWorldNetwork._validar_token_supabase("token")
	if not validacion_token.is_empty():
		errores.append("La validación de token siguió consultando Supabase estando offline.")
	var username_supabase: String = await GarliaWorldNetwork._obtener_username_supabase("usuario", "token")
	if not username_supabase.is_empty():
		errores.append("La consulta de identidad siguió consultando Supabase estando offline.")
	GarliaAuth.simular_offline = false

	var cliente = ClientScript.new()
	add_child(cliente)
	auth.access_token = "token-de-prueba"
	auth.user_id = "usuario-de-prueba"
	auth.perfil = {"username": "OfflineTest"}
	cliente.configurar_dependencias(auth)
	cliente.set("_simular_offline_prueba", true)

	var operaciones := {
		"RPC": cliente.solicitar_rpc("get_mundo_inicial_ambiental_v3"),
		"GET": cliente.get_rest("reinos_game", "select=id"),
		"POST": cliente.post_rest("reinos_game", {}),
		"PATCH": cliente.patch_rest("reinos_game", "id=eq.test", {}),
		"DELETE": cliente.delete_rest("reinos_game", "id=eq.test"),
		"probe": cliente.probar_conexion_debug()
	}
	for nombre in operaciones:
		if int(operaciones[nombre]) != -1:
			errores.append("La operación %s no fue bloqueada por el modo offline." % nombre)

	cliente.cargar_habilidades_dominios_game()
	cliente.cargar_perfiles_economicos()
	cliente.cargar_relaciones_ecologicas()
	cliente.cargar_reinos_game()
	cliente.cargar_personajes_game()
	if int(cliente.get("_request_personajes_game_id")) != -1:
		errores.append("El roster de personajes inició una solicitud estando offline.")
	cliente.cargar_especies_jugables()
	cliente.cargar_personaje_regalos()
	cliente.cargar_personaje_social()
	cliente.cargar_especie_eterium_game()
	cliente.cargar_eterium_runtime()
	if cliente.get("_requests_compartidos").size() != 0:
		errores.append("Se creó una solicitud compartida durante el modo offline.")

	for nombre in [
		"_http", "_http_eterium", "_http_especies", "_http_especie_eterium_game",
		"_http_personaje_social", "_http_personaje_regalos",
		"_http_relaciones_ecologicas", "_http_reinos_game"
	]:
		var request: HTTPRequest = cliente.get(nombre)
		if request != null and request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			errores.append("La solicitud dedicada %s quedó activa estando offline." % nombre)

	cliente.queue_free()
	auth.free()
	await get_tree().process_frame
	if not errores.is_empty():
		for error in errores:
			push_error("SupabaseOfflineTestMode: FAIL: " + error)
		get_tree().quit(1)
		return
	print("SupabaseOfflineTestMode: PASS auth_blocked=true rpc_rest_blocked=true catalog_requests_blocked=true roster_blocked=true")
	get_tree().quit(0)
