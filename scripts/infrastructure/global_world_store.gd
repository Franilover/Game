extends Node
## Persistencia exclusiva del mundo compartido.
## Nunca guarda vida, inventario, personaje ni progreso individual de jugadores.

const DEFAULT_SAVE_PATH := "user://garlia_global_world.json"
var _save_path: String = DEFAULT_SAVE_PATH
const SAVE_INTERVAL := 15.0
const GLOBAL_FLAGS := [
	# Datos que describen el mundo compartido, no un personaje.
	"zona_actual_tipo",
	"estado_zona_actual",
	"tiempo_mundo",
	"reino_torres_visitado",
	"reinos_desbloqueados",
	"existencias_edificios"
]

var _elapsed_save: float = 0.0
var _pause_after_save_pending: bool = false
var _main: Node = null
var _entidades_por_zona: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configurar_ruta_guardado_desde_argumentos()


func _configurar_ruta_guardado_desde_argumentos() -> void:
	for argumento in OS.get_cmdline_user_args():
		if not argumento.begins_with("--world-data="):
			continue
		var ruta := argumento.trim_prefix("--world-data=").strip_edges()
		if ruta.is_empty():
			push_error("GlobalWorldStore: --world-data necesita una ruta.")
			return
		_save_path = ProjectSettings.globalize_path(ruta) if ruta.begins_with("user://") else ruta
		var directorio := _save_path.get_base_dir()
		var error := DirAccess.make_dir_recursive_absolute(directorio)
		if error != OK and error != ERR_ALREADY_EXISTS:
			push_error("GlobalWorldStore: no se pudo crear el directorio de datos: " + directorio)
			return
		print("GlobalWorldStore: archivo de mundo configurado en ", _save_path)
		return


func configurar_runtime(main: Node) -> void:
	_main = main


func restaurar_en_game_state(game_state: Node) -> bool:
	if game_state == null or not is_instance_valid(game_state):
		return false
	if not FileAccess.file_exists(_save_path) and not FileAccess.file_exists(_save_path + ".bak"):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		game_state.world_state.world_seed = rng.randi()
		game_state.world_state.world_seed_valida = true
		print("GlobalWorldStore: se creó la semilla inicial del mundo global.")
		return false

	var data := _leer_guardado_global()
	if data.is_empty():
		push_error("GlobalWorldStore: el archivo global no es válido y no hay respaldo recuperable.")
		return false
	game_state.world_state.world_seed = int(data.get("world_seed", 0))
	game_state.world_state.world_seed_valida = bool(data.get("world_seed_valida", false))
	game_state.world_state.elapsed_time = float(data.get("elapsed_time", 0.0))
	var flags: Variant = _decodificar_variante(data.get("flags", {}))
	if flags is Dictionary:
		game_state.world_state.flags = (flags as Dictionary).duplicate(true)
	else:
		game_state.world_state.flags = {}
	var entidades_variant: Variant = _decodificar_variante(data.get("entidades_por_zona", {}))
	_entidades_por_zona = (entidades_variant as Dictionary).duplicate(true) if entidades_variant is Dictionary else {}
	print("GlobalWorldStore: mundo global restaurado. Semilla: ", game_state.world_state.world_seed)
	return true


func restaurar_estado_entidades(entity_manager: Node, zona: String) -> bool:
	if not is_instance_valid(entity_manager) or not entity_manager.has_method("restaurar_estado_persistente_mundo"):
		return false
	var estado_variant: Variant = _entidades_por_zona.get(zona, {})
	if not estado_variant is Dictionary or (estado_variant as Dictionary).is_empty():
		return false
	entity_manager.call("restaurar_estado_persistente_mundo", (estado_variant as Dictionary).duplicate(true))
	print("GlobalWorldStore: runtime de entidades restaurado para ", zona)
	return true


func _serializar_variante(valor: Variant) -> Variant:
	if valor is Vector2:
		var vector := valor as Vector2
		return {"__garlia_type": "Vector2", "x": vector.x, "y": vector.y}
	if valor is Vector2i:
		var vector_i := valor as Vector2i
		return {"__garlia_type": "Vector2i", "x": vector_i.x, "y": vector_i.y}
	if valor is Rect2:
		var rect: Rect2 = valor
		return {
			"__garlia_type": "Rect2",
			"x": rect.position.x,
			"y": rect.position.y,
			"w": rect.size.x,
			"h": rect.size.y
		}
	if valor is Color:
		var color := valor as Color
		return {"__garlia_type": "Color", "r": color.r, "g": color.g, "b": color.b, "a": color.a}
	if valor is Array:
		var resultado_array: Array = []
		for elemento in valor as Array:
			resultado_array.append(_serializar_variante(elemento))
		return resultado_array
	if valor is Dictionary:
		var resultado_diccionario: Dictionary = {}
		for clave_variant in (valor as Dictionary).keys():
			resultado_diccionario[str(clave_variant)] = _serializar_variante((valor as Dictionary)[clave_variant])
		return resultado_diccionario
	return valor


func _decodificar_variante(valor: Variant) -> Variant:
	if valor is Array:
		var resultado_array: Array = []
		for elemento in valor as Array:
			resultado_array.append(_decodificar_variante(elemento))
		return resultado_array
	if valor is Dictionary:
		var diccionario := valor as Dictionary
		var tipo := str(diccionario.get("__garlia_type", ""))
		match tipo:
			"Vector2":
				return Vector2(float(diccionario.get("x", 0.0)), float(diccionario.get("y", 0.0)))
			"Vector2i":
				return Vector2i(int(diccionario.get("x", 0)), int(diccionario.get("y", 0)))
			"Rect2":
				return Rect2(
					Vector2(float(diccionario.get("x", 0.0)), float(diccionario.get("y", 0.0))),
					Vector2(float(diccionario.get("w", 0.0)), float(diccionario.get("h", 0.0)))
				)
			"Color":
				return Color(float(diccionario.get("r", 1.0)), float(diccionario.get("g", 1.0)), float(diccionario.get("b", 1.0)), float(diccionario.get("a", 1.0)))
		var resultado_diccionario: Dictionary = {}
		for clave_variant in diccionario.keys():
			resultado_diccionario[str(clave_variant)] = _decodificar_variante(diccionario[clave_variant])
		return resultado_diccionario
	return valor


func guardar_desde_runtime() -> bool:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null:
		return false

	if is_instance_valid(_main):
		var zone_manager := _main.get_node_or_null("World/ZoneManager")
		if is_instance_valid(zone_manager):
			var zona_tipo := str(zone_manager.call("obtener_tipo_actual"))
			game_state.world_state.flags["zona_actual_tipo"] = zona_tipo
			var zone: Node = zone_manager.call("obtener_zona_actual") as Node
			if is_instance_valid(zone) and zone.has_method("obtener_estado_guardado"):
				game_state.world_state.flags["estado_zona_actual"] = zone.call("obtener_estado_guardado").duplicate(true)
			var atmosphere: Node = _main.get_node_or_null("Systems/WorldAtmosphere")
			if is_instance_valid(atmosphere) and atmosphere.has_method("obtener_estado_guardado"):
				game_state.world_state.flags["tiempo_mundo"] = atmosphere.call("obtener_estado_guardado").duplicate(true)
			var world_generator: WorldGenerator = zone_manager.call("obtener_world_generator") as WorldGenerator
			if is_instance_valid(world_generator) and is_instance_valid(world_generator.entity_manager):
				if world_generator.entity_manager.has_method("capturar_estado_persistente_mundo"):
					_entidades_por_zona[zona_tipo] = world_generator.entity_manager.call("capturar_estado_persistente_mundo")

	var flags: Dictionary = {}
	for key in GLOBAL_FLAGS:
		if game_state.world_state.flags.has(key):
			flags[key] = game_state.world_state.flags[key].duplicate(true) if game_state.world_state.flags[key] is Dictionary or game_state.world_state.flags[key] is Array else game_state.world_state.flags[key]

	var data := {
		"version": 1,
		"world_seed": int(game_state.world_state.world_seed),
		"world_seed_valida": bool(game_state.world_state.world_seed_valida),
		"elapsed_time": float(game_state.world_state.elapsed_time),
		"flags": _serializar_variante(flags),
		"entidades_por_zona": _serializar_variante(_entidades_por_zona),
		"saved_at": Time.get_datetime_string_from_system(true)
	}
	return _escribir_guardado_global(data)


func _leer_guardado_global() -> Dictionary:
	var datos := _leer_json_dictionary(_save_path)
	if not datos.is_empty():
		return datos

	var ruta_respaldo := _save_path + ".bak"
	var respaldo := _leer_json_dictionary(ruta_respaldo)
	if respaldo.is_empty():
		return {}

	# Si el archivo principal está dañado, intenta restaurar el último
	# guardado confirmado. Si el rename falla, conserva y devuelve el backup.
	if FileAccess.file_exists(_save_path):
		var error_borrado := DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
		if error_borrado != OK:
			push_warning("GlobalWorldStore: no se pudo retirar el archivo global dañado; se conserva el respaldo.")
			return respaldo
	var error_restauracion := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(ruta_respaldo),
		ProjectSettings.globalize_path(_save_path)
	)
	if error_restauracion != OK:
		push_warning("GlobalWorldStore: no se pudo restaurar el respaldo global; se usará en memoria.")
	return respaldo


func _escribir_guardado_global(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var temporary_path := _save_path + ".tmp"
	var backup_path := _save_path + ".bak"
	var contenido := JSON.stringify(data)
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_error("GlobalWorldStore: no se pudo escribir el guardado temporal.")
		return false
	file.store_string(contenido)
	file.flush()
	var bytes_esperados := contenido.to_utf8_buffer().size()
	var bytes_escritos := file.get_length()
	file.close()
	if bytes_escritos != bytes_esperados or _leer_json_dictionary(temporary_path).is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		push_error("GlobalWorldStore: el temporal quedó incompleto o no superó la validación JSON.")
		return false

	var habia_archivo_previo := FileAccess.file_exists(_save_path)
	if habia_archivo_previo:
		# No se toca el archivo final si no se puede proteger primero.
		if FileAccess.file_exists(backup_path):
			var error_backup_anterior := DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
			if error_backup_anterior != OK:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
				push_error("GlobalWorldStore: no se pudo limpiar el respaldo anterior.")
				return false
		var error_proteger := DirAccess.rename_absolute(
				ProjectSettings.globalize_path(_save_path),
				ProjectSettings.globalize_path(backup_path)
			)
		if error_proteger != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
			push_error("GlobalWorldStore: no se pudo proteger el mundo anterior.")
			return false

	var error_publicar := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary_path),
		ProjectSettings.globalize_path(_save_path)
	)
	if error_publicar != OK:
		if habia_archivo_previo and FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(
				ProjectSettings.globalize_path(backup_path),
				ProjectSettings.globalize_path(_save_path)
			)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		push_error("GlobalWorldStore: no se pudo publicar el temporal. Error: " + str(error_publicar))
		return false

	if _leer_json_dictionary(_save_path).is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
		if habia_archivo_previo and FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(
				ProjectSettings.globalize_path(backup_path),
				ProjectSettings.globalize_path(_save_path)
			)
		push_error("GlobalWorldStore: el archivo publicado no superó la validación.")
		return false

	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
	return true


func _leer_json_dictionary(ruta: String) -> Dictionary:
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return {}
	var file := FileAccess.open(ruta, FileAccess.READ)
	if file == null:
		return {}
	var contenido := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(contenido) != OK or not parser.data is Dictionary:
		return {}
	var resultado := (parser.data as Dictionary).duplicate(true)
	return resultado

func _process(delta: float) -> void:
	if not GarliaMultiplayer.es_servidor_dedicado() or get_tree().paused:
		return
	var sin_jugadores: bool = GarliaMultiplayer.obtener_cantidad_jugadores_remotos() <= 0
	if sin_jugadores and not _pause_after_save_pending:
		return
	if not sin_jugadores:
		_pause_after_save_pending = false
	_elapsed_save += delta
	if _elapsed_save < SAVE_INTERVAL:
		return
	_elapsed_save = 0.0
	if sin_jugadores:
		guardar_y_pausar()
	else:
		guardar_desde_runtime()


func guardar_y_pausar() -> void:
	if not guardar_desde_runtime():
		_pause_after_save_pending = true
		push_error("GlobalWorldStore: no se pausó el mundo porque el guardado no pudo confirmarse; se reintentará.")
		return
	_pause_after_save_pending = false
	get_tree().paused = true
	print("GlobalWorldStore: no quedan jugadores; mundo guardado y pausado.")
