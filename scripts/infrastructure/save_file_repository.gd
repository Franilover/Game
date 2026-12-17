extends RefCounted
class_name SaveFileRepository

## Persistencia local de archivos de partida.
## No interpreta reglas de gameplay ni modifica el estado activo.
##
## Las escrituras se preparan en un temporal y se reemplaza el archivo final
## conservando un respaldo recuperable. JSON.stringify genera el documento JSON.

var directorio: String = "user://partidas"


func configurar(ruta_directorio: String) -> void:
	directorio = ruta_directorio.strip_edges()
	if directorio.is_empty():
		directorio = "user://partidas"


func asegurar_directorio() -> bool:
	var error := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(directorio)
	)
	if error != OK and error != ERR_ALREADY_EXISTS:
		push_error(
			"SaveFileRepository: no se pudo crear el directorio de partidas: "
			+ directorio
		)
		return false
	return true


func ruta_partida(id: String) -> String:
	if not _id_valido(id):
		return ""
	return directorio + "/" + id + ".json"


func leer_partida(id: String) -> Dictionary:
	var ruta := ruta_partida(id)
	if ruta.is_empty():
		return {}

	var datos := _leer_json_dictionary(ruta)
	if not datos.is_empty():
		return datos

	var ruta_respaldo := _ruta_respaldo(ruta)
	var respaldo := _leer_json_dictionary(ruta_respaldo)
	if respaldo.is_empty():
		return {}

	# Recupera el último save confirmado si el archivo final quedó truncado
	# o si el proceso se interrumpió durante el reemplazo.
	if FileAccess.file_exists(ruta):
		_eliminar_archivo(ruta)
	if _renombrar_archivo(ruta_respaldo, ruta):
		push_warning(
			"SaveFileRepository: partida recuperada desde respaldo → " + id
		)
	return respaldo


## Lectura de sólo lectura para el índice del selector. Evita duplicar
## recursivamente el contenido completo de cada mundo guardado.
func leer_metadata_partida(id: String) -> Dictionary:
	var ruta := ruta_partida(id)
	if ruta.is_empty():
		return {}
	var datos := _leer_json_dictionary_sin_copia(ruta)
	if not datos.is_empty():
		return datos
	var ruta_respaldo := _ruta_respaldo(ruta)
	var respaldo := _leer_json_dictionary_sin_copia(ruta_respaldo)
	if respaldo.is_empty():
		return {}
	if FileAccess.file_exists(ruta):
		_eliminar_archivo(ruta)
	if _renombrar_archivo(ruta_respaldo, ruta):
		push_warning("SaveFileRepository: partida recuperada desde respaldo durante lectura de metadatos → " + id)
	return respaldo


func escribir_partida(id: String, datos: Dictionary) -> bool:
	var ruta := ruta_partida(id)
	if ruta.is_empty() or datos.is_empty():
		return false

	if not asegurar_directorio():
		return false

	var ruta_temporal := _ruta_temporal(ruta)
	var ruta_respaldo := _ruta_respaldo(ruta)
	# No intentar sustituir un directorio con un archivo ni destruir el único
	# respaldo recuperable si el destino está bloqueado.
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ruta)):
		push_error("SaveFileRepository: la ruta de destino está ocupada por un directorio.")
		return false
	# La partida activa ya fue leída, parseada y validada al abrirla.
	# No releer el archivo final ni el respaldo en cada guardado.
	var habia_partida_previa := FileAccess.file_exists(ruta)
	_eliminar_archivo(ruta_temporal)

	var archivo := FileAccess.open(ruta_temporal, FileAccess.WRITE)
	if archivo == null:
		push_error(
			"SaveFileRepository: no se pudo abrir el temporal de partida: "
			+ ruta_temporal
		)
		return false

	var inicio_json_usec := Time.get_ticks_usec()
	var contenido_json := JSON.stringify(datos)
	var json_ms := float(Time.get_ticks_usec() - inicio_json_usec) / 1000.0
	var inicio_escritura_usec := Time.get_ticks_usec()
	archivo.store_string(contenido_json)
	archivo.flush()
	var escritura_flush_ms := float(Time.get_ticks_usec() - inicio_escritura_usec) / 1000.0
	# get_error() puede devolver ERR_FILE_EOF cuando el cursor termina justo
	# al final del archivo; eso no significa que la escritura haya fallado.
	# Comprobamos los bytes persistidos frente al tamaño UTF-8 esperado.
	var bytes_esperados := contenido_json.to_utf8_buffer().size()
	var bytes_escritos := archivo.get_length()
	archivo.close()

	if bytes_escritos != bytes_esperados:
		_eliminar_archivo(ruta_temporal)
		push_error(
			"SaveFileRepository: escritura incompleta del temporal ("
			+ str(bytes_escritos)
			+ "/"
			+ str(bytes_esperados)
			+ " bytes)."
		)
		return false

	# No volver a leer y parsear el archivo completo: JSON.stringify ya produjo
	# el JSON y la comprobación de bytes confirma que el temporal se escribió
	# íntegramente. Reparsearlo aquí duplicaba cientos de ms en mundos grandes.

	if habia_partida_previa:
		# El archivo final confirmado es más reciente que cualquier respaldo
		# anterior; sólo ahora es seguro sustituir ese respaldo.
		if not _eliminar_archivo(ruta_respaldo):
			_eliminar_archivo(ruta_temporal)
			return false
		if not _renombrar_archivo(ruta, ruta_respaldo):
			_eliminar_archivo(ruta_temporal)
			push_error(
				"SaveFileRepository: no se pudo proteger la partida anterior."
			)
			return false

	if not _renombrar_archivo(ruta_temporal, ruta):
		if habia_partida_previa and FileAccess.file_exists(ruta_respaldo):
			_renombrar_archivo(ruta_respaldo, ruta)
		_eliminar_archivo(ruta_temporal)
		push_error(
			"SaveFileRepository: no se pudo promover el temporal al archivo final."
		)
		return false

	# El rename conserva exactamente los bytes del temporal ya escrito.
	# Si sólo había un .bak recuperable, se conserva hasta confirmar el nuevo final.
	_eliminar_archivo(ruta_respaldo)
	var total_repo_ms := float(Time.get_ticks_usec() - inicio_json_usec) / 1000.0
	print(
		"PERF_SAVE_DISK: json=%.3f s | escribir_flush=%.3f s | total_repositorio=%.3f s | bytes=%d"
		% [json_ms / 1000.0, escritura_flush_ms / 1000.0, total_repo_ms / 1000.0, bytes_escritos]
	)
	return true


func listar_ids_partidas() -> Array[String]:
	var resultado: Array[String] = []
	var entrada := DirAccess.open(directorio)
	if entrada == null:
		return resultado

	entrada.list_dir_begin()
	while true:
		var nombre_archivo := entrada.get_next()
		if nombre_archivo.is_empty():
			break
		if entrada.current_is_dir():
			continue

		if nombre_archivo.ends_with(".json"):
			var id_final := nombre_archivo.trim_suffix(".json")
			if _id_valido(id_final) and not resultado.has(id_final):
				resultado.append(id_final)
			continue

		# Un .bak válido también representa una partida confirmada recuperable.
		# Los .tmp nunca se listan: pueden ser escrituras que no llegaron a commit.
		if nombre_archivo.ends_with(".json.bak"):
			var id_respaldo := nombre_archivo.trim_suffix(".json.bak")
			if (
				_id_valido(id_respaldo)
				and not resultado.has(id_respaldo)
				and not _leer_json_dictionary(
					_ruta_respaldo(ruta_partida(id_respaldo))
				).is_empty()
			):
				resultado.append(id_respaldo)
	entrada.list_dir_end()
	return resultado


func eliminar_partida(id: String) -> bool:
	var ruta := ruta_partida(id)
	if ruta.is_empty():
		return false

	var existia_archivo := FileAccess.file_exists(ruta)
	var existia_respaldo := FileAccess.file_exists(_ruta_respaldo(ruta))
	var existia_temporal := FileAccess.file_exists(_ruta_temporal(ruta))
	if not existia_archivo and not existia_respaldo and not existia_temporal:
		return false

	var correcto := true
	if existia_archivo:
		correcto = _eliminar_archivo(ruta) and correcto
	if existia_respaldo:
		correcto = _eliminar_archivo(_ruta_respaldo(ruta)) and correcto
	if existia_temporal:
		correcto = _eliminar_archivo(_ruta_temporal(ruta)) and correcto
	return correcto


func _id_valido(id: String) -> bool:
	if id.is_empty():
		return false
	var regex := RegEx.new()
	regex.compile("^[A-Za-z0-9_-]+$")
	return regex.search(id) != null


func _ruta_temporal(ruta: String) -> String:
	return ruta + ".tmp"


func _ruta_respaldo(ruta: String) -> String:
	return ruta + ".bak"


func _leer_json_dictionary_sin_copia(ruta: String) -> Dictionary:
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return {}
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return {}
	var texto := archivo.get_as_text()
	archivo.close()
	var parser := JSON.new()
	if parser.parse(texto) != OK:
		return {}
	var datos: Variant = parser.data
	if not datos is Dictionary or (datos as Dictionary).is_empty():
		return {}
	return datos as Dictionary


func _leer_json_dictionary(ruta: String) -> Dictionary:
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return {}

	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return {}

	var texto := archivo.get_as_text()
	archivo.close()
	# parse() devuelve el error sin escribir un ERROR global en consola.
	# Un save corrupto es una condición recuperable cuando existe .bak.
	var parser := JSON.new()
	if parser.parse(texto) != OK:
		return {}
	var datos: Variant = parser.data
	if not datos is Dictionary:
		return {}
	var resultado := (datos as Dictionary).duplicate(true)
	if resultado.is_empty():
		return {}
	return resultado


func _renombrar_archivo(origen: String, destino: String) -> bool:
	var error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(origen),
		ProjectSettings.globalize_path(destino)
	)
	return error == OK


func _eliminar_archivo(ruta: String) -> bool:
	if not FileAccess.file_exists(ruta):
		return true
	var error := DirAccess.remove_absolute(
		ProjectSettings.globalize_path(ruta)
	)
	if error != OK:
		push_error(
			"SaveFileRepository: no se pudo eliminar archivo ("
			+ str(error)
			+ "): "
			+ ruta
		)
		return false
	return true
