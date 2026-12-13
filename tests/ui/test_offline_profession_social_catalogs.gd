extends Node

const ProfessionPanelScript = preload("res://scripts/ui/professions/profession_panel.gd")
const SocialRepositoryScript = preload("res://scripts/infrastructure/social_repository.gd")
const RelationshipSystemScript = preload("res://scripts/gameplay/social/relationship_system.gd")
const RelationshipsUIScript = preload("res://scripts/ui/inventory/relationships.gd")
const SupabaseClientScript = preload("res://scripts/infrastructure/supabase_client.gd")
const IUMRepositoryScript = preload("res://scripts/infrastructure/ium_repository.gd")


class MockGameState:
	extends Node

	func obtener_relacion_social_jugador_npc(personaje_id: String) -> Dictionary:
		if personaje_id == "npc-offline":
			return {"amistad": 42.0, "confianza": 18.0, "respeto": 25.0, "afecto": 11.0}
		return {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var cache_client = SupabaseClientScript.new()
	var catalogo_prueba := [{"id": "cache-sync-test", "version": 2}]
	if not cache_client._guardar_cache_catalogo_remoto("test_sync_roundtrip", catalogo_prueba):
		errores.append("No se pudo persistir un catálogo remoto válido.")
	var catalogo_leido: Variant = cache_client._leer_cache_catalogo_remoto("test_sync_roundtrip", "array")
	if (
		not catalogo_leido is Array
		or (catalogo_leido as Array).size() != 1
		or str((catalogo_leido as Array)[0].get("id", "")) != "cache-sync-test"
		or not is_equal_approx(float((catalogo_leido as Array)[0].get("version", -1)), 2.0)
	):
		errores.append("La caché remota no restauró la última versión guardada.")
	if cache_client._guardar_cache_catalogo_remoto("test_sync_roundtrip", []):
		errores.append("Una respuesta remota vacía no debe reemplazar la caché válida.")
	var catalogo_tras_vacio: Variant = cache_client._leer_cache_catalogo_remoto("test_sync_roundtrip", "array")
	if (
		not catalogo_tras_vacio is Array
		or (catalogo_tras_vacio as Array).size() != 1
		or str((catalogo_tras_vacio as Array)[0].get("id", "")) != "cache-sync-test"
		or not is_equal_approx(float((catalogo_tras_vacio as Array)[0].get("version", -1)), 2.0)
	):
		errores.append("Una respuesta vacía borró la última versión offline.")
	var ruta_cache_prueba := ProjectSettings.globalize_path("user://cache/supabase_catalogs/test_sync_roundtrip.json")
	if FileAccess.file_exists("user://cache/supabase_catalogs/test_sync_roundtrip.json"):
		DirAccess.remove_absolute(ruta_cache_prueba)
	cache_client.free()

	var ruta_cache_iums := "user://cache/iums.json"
	var existia_cache_iums := FileAccess.file_exists(ruta_cache_iums)
	var cache_iums_anterior := FileAccess.get_file_as_string(ruta_cache_iums) if existia_cache_iums else ""
	var repositorio_iums = IUMRepositoryScript.new()
	var iums_prueba := [{"id": "offline-cache-test", "nombre": "IUM de prueba", "oris": []}]
	repositorio_iums._guardar_iums_cache(iums_prueba)
	var iums_leidos: Array = repositorio_iums._leer_iums_cache()
	if iums_leidos.size() != 1 or str(iums_leidos[0].get("id", "")) != "offline-cache-test":
		errores.append("El catálogo de IUMs no conserva su última versión remota para uso offline.")
	if existia_cache_iums:
		var restauracion_cache_iums := FileAccess.open(ruta_cache_iums, FileAccess.WRITE)
		if restauracion_cache_iums != null:
			restauracion_cache_iums.store_string(cache_iums_anterior)
			restauracion_cache_iums.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_cache_iums))
	repositorio_iums.free()

	var profesiones = ProfessionPanelScript.new()
	if not profesiones._cargar_catalogos_locales():
		errores.append("No se pudo cargar el snapshot local de profesiones.")
	if profesiones._instituciones.size() != 9 or profesiones._cargos.size() != 9:
		errores.append("El snapshot debe incluir las nueve instituciones y los nueve cargos actuales.")
	if (
		not profesiones._instituciones_cargadas
		or not profesiones._cargos_cargados
		or not profesiones._rangos_cargados
	):
		errores.append("Los catálogos deben estar disponibles sin red.")
	if not profesiones._rangos.is_empty():
		errores.append("El snapshot debe reflejar que actualmente no hay rangos publicados.")
	profesiones.free()

	var repositorio = SocialRepositoryScript.new()
	var reglas_recibidas: Array = []
	var regalos_recibidos: Array = []
	repositorio.reglas_cargadas.connect(
		func(reglas: Array) -> void:
			reglas_recibidas.append(reglas.duplicate(true))
	)
	repositorio.regalos_cargados.connect(
		func(regalos: Array) -> void:
			regalos_recibidos.append(regalos.duplicate(true))
	)
	repositorio._cargar_cache_local_si_necesario()
	if reglas_recibidas.is_empty() or (reglas_recibidas[0] as Array).size() < 10:
		errores.append("La copia offline debe incluir los perfiles sociales.")
	if regalos_recibidos.is_empty() or (regalos_recibidos[0] as Array).is_empty():
		errores.append("La copia offline debe incluir las preferencias de regalos.")
	repositorio.free()

	# RelationshipSystem debe reutilizar los catálogos que ya posee
	# SupabaseClient, sin abrir una segunda petición REST a las mismas tablas.
	var cliente_compartido = SupabaseClientScript.new() as GarliaSupabaseClient
	cliente_compartido._personaje_social = [{"personaje_game_id": "social-client-cache"}]
	cliente_compartido._personaje_regalos = [{"personaje_game_id": "gift-client-cache"}]
	var repositorio_compartido = SocialRepositoryScript.new()
	var reglas_compartidas: Array = []
	var regalos_compartidos: Array = []
	repositorio_compartido.reglas_cargadas.connect(
		func(reglas: Array) -> void:
			reglas_compartidas.append(reglas.duplicate(true))
	)
	repositorio_compartido.regalos_cargados.connect(
		func(regalos: Array) -> void:
			regalos_compartidos.append(regalos.duplicate(true))
	)
	repositorio_compartido.configurar(cliente_compartido)
	repositorio_compartido.cargar_reglas()
	repositorio_compartido.cargar_regalos()
	if reglas_compartidas.is_empty() or str((reglas_compartidas.back() as Array)[0].get("personaje_game_id", "")) != "social-client-cache":
		errores.append("SocialRepository no reutilizó el catálogo de reglas hidratado en SupabaseClient.")
	if regalos_compartidos.is_empty() or str((regalos_compartidos.back() as Array)[0].get("personaje_game_id", "")) != "gift-client-cache":
		errores.append("SocialRepository no reutilizó el catálogo de regalos hidratado en SupabaseClient.")
	repositorio_compartido.free()
	cliente_compartido.free()

	var sistema = RelationshipSystemScript.new()
	var estado_prueba = MockGameState.new()
	sistema._game_state = estado_prueba
	var guardada: Dictionary = sistema.obtener_relacion("npc-offline")
	if float(guardada.get("amistad", -1.0)) != 42.0:
		errores.append("No se devolvió la amistad guardada mientras las reglas siguen sin cargar.")

	var ui = RelationshipsUIScript.new()
	add_child(ui)
	ui.configurar(sistema)
	# La UI reserva amistad y recuerdos para personajes que el jugador ya conoce.
	GameState.registrar_personaje_conocido("npc-offline")
	ui._personajes_por_id["npc-offline"] = {
		"nombre": "Elian",
		"asset_key": "Elian",
		"sprite_key": "",
		"sprite_path": "",
		"portrait_path": "",
		"reino": "torres"
	}
	ui._seleccionar("npc-offline", "Elian")
	var ruta_barra := "FriendshipPanel/FriendshipMargin/FriendshipContent/FriendshipBar"
	var barra := ui.detalle.get_node_or_null(ruta_barra) as ProgressBar
	if barra == null:
		errores.append("La UI no creó la barra para una relación ya guardada.")
	elif not is_equal_approx(barra.value, 42.0):
		errores.append("La barra no refleja la amistad persistida.")
	for child in ui.detalle.get_children():
		if child is Label and (child as Label).text.to_lower().contains("cargando"):
			errores.append("La UI mostró un indicador de carga para una relación guardada.")
	ui.queue_free()
	estado_prueba.free()
	sistema.free()

	if not errores.is_empty():
		for error in errores:
			push_error("OfflineProfessionSocialCatalogs: FAIL: " + error)
		get_tree().quit(1)
		return
	var resumen := (
		"OfflineProfessionSocialCatalogs: PASS institutions=9 cargos=9 ranks=0 "
		+ "social_rules=%d gifts=%d saved_friendship=42"
		% [(reglas_recibidas[0] as Array).size(), (regalos_recibidos[0] as Array).size()]
	)
	print(resumen)
	get_tree().quit(0)
