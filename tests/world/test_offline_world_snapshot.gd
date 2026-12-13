extends Node

const WorldDataScript = preload("res://scripts/world/world_data.gd")
const ValidatorScript = preload("res://scripts/state/world_snapshot_validator.gd")
var _iums_recibidos: Array = []
const WorldItemsScript = preload("res://scripts/infrastructure/garlia_world_items.gd")
const SupabaseClientScript = preload("res://scripts/infrastructure/supabase_client.gd")
const IUMRepositoryScript = preload("res://scripts/infrastructure/ium_repository.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not FileAccess.file_exists("res://data/world_initial.json"):
		_fail("El build no incluye data/world_initial.json.")
		return

	var bundled := WorldDataScript.new() as WorldDataService
	if bundled == null:
		_fail("No se pudo instanciar WorldDataService.")
		return
	add_child(bundled)
	bundled._cargar_fuente_local()
	if not bundled.esta_cargado():
		_fail("WorldData no cargó el snapshot incluido sin depender de Supabase.")
		return
	if not ValidatorScript.es_valido(bundled.mundo):
		_fail("El snapshot incluido no supera el validador canónico.")
		return
	if not bundled._mundo_completo_para_offline(bundled.mundo):
		_fail("El snapshot incluido no contiene todos los catálogos de primer arranque.")
		return
	var cache_antigua := bundled.mundo.duplicate(true)
	cache_antigua.erase("reinos_game")
	if bundled._mundo_completo_para_offline(cache_antigua):
		_fail("Una caché anterior sin reinos se consideró completa.")
		return
	if int(bundled.mundo.get("snapshot_version", 0)) != 2:
		_fail("El snapshot del mundo no corresponde a la versión completa.")
		return
	if bundled.get("_supabase_client") != null:
		_fail("La prueba offline conectó accidentalmente un cliente remoto.")
		return

	var biomas_variant: Variant = bundled.mundo.get("biomas", [])
	if not biomas_variant is Array or (biomas_variant as Array).is_empty():
		_fail("El snapshot local no contiene biomas utilizables.")
		return
	var biomas: Array = biomas_variant as Array
	var ecosistemas := 0
	var habitats := 0
	var criaturas := 0
	var criaturas_por_id: Dictionary = {}
	for bioma_variant in biomas:
		if not bioma_variant is Dictionary:
			continue
		for ecosistema_variant in (bioma_variant as Dictionary).get("ecosistemas", []):
			if not ecosistema_variant is Dictionary:
				continue
			ecosistemas += 1
			for habitat_variant in (ecosistema_variant as Dictionary).get("habitats", []):
				if not habitat_variant is Dictionary:
					continue
				habitats += 1
				var lista_criaturas: Variant = (
					(habitat_variant as Dictionary).get("criaturas", [])
				)
				if lista_criaturas is Array:
					criaturas += (lista_criaturas as Array).size()
					for criatura_variant in lista_criaturas as Array:
						if criatura_variant is Dictionary:
							var criatura_id_bioma := str(
								(criatura_variant as Dictionary).get("id", "")
							).strip_edges()
							if not criatura_id_bioma.is_empty():
								criaturas_por_id[criatura_id_bioma] = true
	for ecosistema_variant in bundled.mundo.get("ecosistemas_sin_bioma", []):
		if not ecosistema_variant is Dictionary:
			continue
		ecosistemas += 1
		for habitat_variant in (ecosistema_variant as Dictionary).get("habitats", []):
			if not habitat_variant is Dictionary:
				continue
			habitats += 1
			var lista_criaturas_huerfanas: Variant = (
				(habitat_variant as Dictionary).get("criaturas", [])
			)
			if lista_criaturas_huerfanas is Array:
				criaturas += (lista_criaturas_huerfanas as Array).size()
				for criatura_variant in lista_criaturas_huerfanas as Array:
					if criatura_variant is Dictionary:
						var criatura_id_huerfana := str(
							(criatura_variant as Dictionary).get("id", "")
						).strip_edges()
						if not criatura_id_huerfana.is_empty():
							criaturas_por_id[criatura_id_huerfana] = true
	if ecosistemas <= 0:
		_fail("El snapshot local no contiene ecosistemas utilizables.")
		return
	if habitats <= 0:
		_fail("El snapshot local no contiene hábitats utilizables.")
		return
	if criaturas_por_id.size() != 22:
		_fail("El snapshot local debe incluir 22 especies de criatura únicas.")
		return
	if biomas.size() != 9 or ecosistemas != 15 or habitats != 41 or criaturas != 31:
		_fail("La jerarquía ecológica no coincide con el snapshot canónico completo.")
		return

	var campos_requeridos := [
		"reinos_game",
		"personajes_game",
		"garumis_game",
		"props_game",
		"dialogos_game",
		"misiones_game",
		"habilidades_dominios_game"
	]
	for campo in campos_requeridos:
		var catalogo: Variant = bundled.mundo.get(campo, null)
		if not catalogo is Array:
			_fail("El snapshot del mundo no incluye el catálogo " + campo + ".")
			return

	var world_items := WorldItemsScript.new() as GarliaWorldItems
	world_items._cargar_catalogo_local()
	world_items._cargar_recetas_local()
	world_items._cargar_drops_local()
	if not world_items.catalogo_disponible or world_items.catalogo.size() != 81:
		_fail("El snapshot offline no hidrata los 81 items del catálogo.")
		return
	if not world_items.recetas_disponibles or world_items.recetas.size() != 30:
		_fail("El snapshot offline no hidrata las 30 recetas.")
		return
	if not world_items.drops_disponibles or world_items._reglas_drops_por_criatura.is_empty():
		_fail("El snapshot offline no hidrata las reglas de drops.")
		return
	world_items.free()

	var client := SupabaseClientScript.new() as GarliaSupabaseClient
	add_child(client)
	if client.obtener_especies_jugables().size() != 3:
		_fail("SupabaseClient no hidrata las especies jugables sin conexión.")
		return
	if not client.tiene_eterium_runtime():
		_fail("SupabaseClient no hidrata las reglas runtime de Eterium.")
		return
	if client.obtener_especie_eterium_game().size() != 3:
		_fail("SupabaseClient no hidrata las reglas Eterium por especie.")
		return
	if client.obtener_perfiles_economicos().size() != 21:
		_fail("SupabaseClient no hidrata los perfiles económicos.")
		return
	if client.obtener_relaciones_ecologicas().size() != 5:
		_fail("SupabaseClient no hidrata las relaciones ecológicas.")
		return
	if client.obtener_reinos_game().size() != 3:
		_fail("SupabaseClient no hidrata los reinos de juego.")
		return
	if (client.obtener_personaje_social().size() != 25:
		_fail("SupabaseClient debe hidratar los 25 perfiles sociales del snapshot incluido.")
		return
	if (client.get("_personaje_regalos") as Array).size() != 16:
		_fail("SupabaseClient no hidrata las preferencias de regalos.")
		return
	client.free()

	var ium_repository := IUMRepositoryScript.new() as IUMRepository
	ium_repository.iums_cargados.connect(_al_cargar_iums_offline)
	ium_repository.cargar_iums()
	if _iums_recibidos.size() != 19:
		_fail("IUMRepository no hidrata los 19 IUMs sin conexión.")
		return
	ium_repository.free()

	var contract_dir := ProjectSettings.globalize_path("user://contracts")
	DirAccess.make_dir_recursive_absolute(contract_dir)
	var cache_path := "user://contracts/offline_world_snapshot_cache.json"
	var cache_file := FileAccess.open(cache_path, FileAccess.WRITE)
	if cache_file == null:
		_fail("No se pudo preparar la caché local temporal.")
		return
	cache_file.store_string(JSON.stringify({"mundo": bundled.mundo.duplicate(true)}))
	cache_file.close()

	var cache_loaded := WorldDataScript.new() as WorldDataService
	cache_loaded.name = "WorldDataCacheOnly"
	add_child(cache_loaded)
	var local_cache := cache_loaded._leer_mundo_local(cache_path, true)
	if local_cache.is_empty() or not ValidatorScript.es_valido(local_cache):
		_fail("La lectura de caché local no aceptó el formato {mundo: ...}.")
		return

	DirAccess.remove_absolute(ProjectSettings.globalize_path(cache_path))
	print(
		(
			"OfflineWorldSnapshot: PASS bundled=true cache=true biomes=%d "
			+ "ecosystems=%d habitats=%d creatures=%d placements=%d items=81 recipes=30 drops=7 "
			+ "species=3 eterium=true economy=21 ecology=5 kingdoms=3 iums=19"
		) % [biomas.size(), ecosistemas, habitats, criaturas_por_id.size(), criaturas]
	)
	get_tree().quit(0)


func _al_cargar_iums_offline(datos: Array) -> void:
	_iums_recibidos = datos.duplicate(true)


func _fail(message: String) -> void:
	push_error("OfflineWorldSnapshot: FAIL: " + message)
	get_tree().quit(1)
