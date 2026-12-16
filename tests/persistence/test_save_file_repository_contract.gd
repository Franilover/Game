extends Node

const RepositoryScript = preload("res://scripts/infrastructure/save_file_repository.gd")
const DiscoveryStateScript = preload("res://scripts/state/discovery_state.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	_comprobar_mapa_explorado_compacto(errores)
	var directorio := "user://save_repository_contract"
	var repository := RepositoryScript.new() as SaveFileRepository
	repository.configurar(directorio)

	if not repository.asegurar_directorio():
		errores.append("No se pudo preparar el directorio aislado de prueba.")
		_finalizar(errores)
		return

	var id := "contract_save"
	var estado_inicial := {"id": id, "version": 1, "estado": {"vida": 80}}
	var estado_nuevo := {"id": id, "version": 2, "estado": {"vida": 45}}

	if not repository.escribir_partida(id, estado_inicial):
		errores.append("No se pudo escribir el primer guardado.")
	elif not _estado_coincide(repository.leer_partida(id), estado_inicial):
		errores.append("El primer guardado no se pudo leer de forma idéntica.")

	if not repository.escribir_partida(id, estado_nuevo):
		errores.append("No se pudo reemplazar un guardado existente.")
	elif not _estado_coincide(repository.leer_partida(id), estado_nuevo):
		errores.append("El reemplazo no dejó el estado nuevo como archivo final.")

	var ruta := repository.ruta_partida(id)
	if FileAccess.file_exists(ruta + ".bak"):
		errores.append("Quedó un respaldo temporal después de una escritura correcta.")
	if FileAccess.file_exists(ruta + ".tmp"):
		errores.append("Quedó un temporal después de una escritura correcta.")

	# Simula una interrupción después de dejar un archivo final corrupto,
	# pero conservando el último JSON válido en el respaldo.
	_escribir_texto(ruta + ".bak", JSON.stringify(estado_inicial))
	_escribir_texto(ruta, "{ JSON interrumpido")
	var recuperado := repository.leer_partida(id)
	if not _estado_coincide(recuperado, estado_inicial):
		errores.append("No se recuperó el último guardado válido desde .bak.")
	if not _estado_coincide(repository.leer_partida(id), estado_inicial):
		errores.append("La recuperación no restauró un archivo final legible.")

	# Un respaldo sin .json principal debe seguir apareciendo en el selector.
	# Un temporal o un respaldo corrupto no representan una partida confirmada.
	var ruta_backup_only := repository.ruta_partida("backup_only")
	_escribir_texto(ruta_backup_only + ".bak", JSON.stringify({
		"id": "backup_only",
		"version": 11,
		"estado": {"vida": 33}
	}))
	_escribir_texto(repository.ruta_partida("uncommitted") + ".tmp", JSON.stringify({
		"id": "uncommitted",
		"version": 99
	}))
	_escribir_texto(repository.ruta_partida("corrupt_backup") + ".bak", "{ JSON roto")
	var ids_listados := repository.listar_ids_partidas()
	if not ids_listados.has("backup_only"):
		errores.append("El selector ocultó una partida recuperable que sólo tenía .bak.")
	if ids_listados.has("uncommitted"):
		errores.append("El selector mostró un temporal que nunca se confirmó.")
	if ids_listados.has("corrupt_backup"):
		errores.append("El selector mostró un respaldo corrupto como partida recuperable.")
	var estado_backup_only := repository.leer_partida("backup_only")
	if int(estado_backup_only.get("version", 0)) != 11:
		errores.append("No se pudo recuperar la partida descubierta sólo mediante .bak.")
	if not FileAccess.file_exists(ruta_backup_only):
		errores.append("La recuperación del respaldo no restauró el archivo principal.")
	repository.eliminar_partida("backup_only")
	repository.eliminar_partida("uncommitted")
	repository.eliminar_partida("corrupt_backup")

	if not repository.ruta_partida("../fuera").is_empty():
		errores.append("Se aceptó un ID de partida con traversal de rutas.")
	if repository.escribir_partida("", estado_nuevo):
		errores.append("Se aceptó un ID vacío.")
	if repository.escribir_partida("empty_payload", {}):
		errores.append("Se aceptó un payload vacío.")

	# Simula un destino bloqueado: aunque la recuperación no pueda renombrar
	# el respaldo, una nueva escritura no debe destruir el único save válido.
	var ruta_bloqueada := repository.ruta_partida("blocked_save")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ruta_bloqueada))
	var ruta_respaldo_bloqueado := ruta_bloqueada + ".bak"
	_escribir_texto(ruta_respaldo_bloqueado, JSON.stringify({
		"id": "blocked_save",
		"version": 7
	}))
	var recuperacion_bloqueada := repository.leer_partida("blocked_save")
	if int(recuperacion_bloqueada.get("version", 0)) != 7:
		errores.append("No se pudo leer el respaldo válido cuando el destino estaba bloqueado.")
	if repository.escribir_partida("blocked_save", {"id": "blocked_save", "version": 8}):
		errores.append("Se aceptó sobrescribir cuando no se podía restaurar el respaldo válido.")
	if not FileAccess.file_exists(ruta_respaldo_bloqueado):
		errores.append("La escritura fallida eliminó el único respaldo válido.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_respaldo_bloqueado))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_bloqueada))

	# El borrado también limpia restos de una transacción interrumpida.
	_escribir_texto(ruta + ".tmp", "temporal")
	_escribir_texto(ruta + ".bak", JSON.stringify(estado_inicial))
	if not repository.eliminar_partida(id):
		errores.append("No se pudo eliminar la partida de prueba.")
	if (
		FileAccess.file_exists(ruta)
		or FileAccess.file_exists(ruta + ".tmp")
		or FileAccess.file_exists(ruta + ".bak")
	):
		errores.append("Eliminar la partida dejó archivos de transacción.")

	_eliminar_directorio(directorio)
	_finalizar(errores)



func _comprobar_mapa_explorado_compacto(errores: Array[String]) -> void:
	var mapa_original: Dictionary = {
		"12,34": true,
		"-20,9": true,
		"45000,-32000": true
	}
	var estado = DiscoveryStateScript.new()
	estado.set("explored_tiles", mapa_original.duplicate(true))

	var snapshot_variant: Variant = estado.call("to_dictionary")
	if not snapshot_variant is Dictionary:
		errores.append("DiscoveryState no produjo un snapshot de diccionario.")
		return
	var snapshot := snapshot_variant as Dictionary
	var mapa_compacto_variant: Variant = snapshot.get("mapa_terreno_explorado", null)
	if not mapa_compacto_variant is PackedInt32Array:
		errores.append("El mapa explorado no se serializó como PackedInt32Array.")
		return

	var texto := JSON.stringify(snapshot)
	var parser := JSON.new()
	if parser.parse(texto) != OK or not parser.data is Dictionary:
		errores.append("El mapa compacto no sobrevivió al ciclo JSON.")
		return

	var restaurado = DiscoveryStateScript.new()
	restaurado.call("from_dictionary", parser.data as Dictionary)
	var mapa_restaurado_variant: Variant = restaurado.get("explored_tiles")
	if not mapa_restaurado_variant is Dictionary:
		errores.append("El mapa compacto no se reconstruyó como diccionario runtime.")
		return
	var mapa_restaurado := mapa_restaurado_variant as Dictionary
	for clave in mapa_original:
		if not mapa_restaurado.has(clave):
			errores.append("El mapa compacto perdió la coordenada " + str(clave) + ".")
			return

	var estado_antiguo = DiscoveryStateScript.new()
	estado_antiguo.call("from_dictionary", {"mapa_terreno_explorado": mapa_original})
	var mapa_antiguo_variant: Variant = estado_antiguo.get("explored_tiles")
	if not mapa_antiguo_variant is Dictionary or (mapa_antiguo_variant as Dictionary) != mapa_original:
		errores.append("No se conservaron las partidas antiguas con mapa en diccionario.")


func _estado_coincide(actual: Dictionary, esperado: Dictionary) -> bool:
	if actual.is_empty():
		return false
	if str(actual.get("id", "")) != str(esperado.get("id", "")):
		return false
	if int(actual.get("version", -1)) != int(esperado.get("version", -2)):
		return false
	var estado_actual_variant: Variant = actual.get("estado", {})
	var estado_esperado_variant: Variant = esperado.get("estado", {})
	if estado_esperado_variant is Dictionary:
		if not estado_actual_variant is Dictionary:
			return false
		var estado_actual := estado_actual_variant as Dictionary
		for clave in (estado_esperado_variant as Dictionary).keys():
			if estado_actual.get(clave) != (estado_esperado_variant as Dictionary).get(clave):
				return false
	return true


func _escribir_texto(ruta: String, contenido: String) -> void:
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if archivo == null:
		push_error("SaveFileRepositoryContract: no se pudo crear " + ruta)
		return
	archivo.store_string(contenido)
	archivo.flush()
	archivo.close()


func _eliminar_directorio(ruta: String) -> void:
	var directorio_absoluto := ProjectSettings.globalize_path(ruta)
	if not DirAccess.dir_exists_absolute(directorio_absoluto):
		return
	DirAccess.remove_absolute(directorio_absoluto)


func _finalizar(errores: Array[String]) -> void:
	if not errores.is_empty():
		for error in errores:
			push_error("SaveFileRepositoryContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("SaveFileRepositoryContract: PASS")
	get_tree().quit(0)
