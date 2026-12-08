extends Node

const ValidatorScript = preload("res://scripts/state/world_snapshot_validator.gd")
const WorldDataScript = preload("res://scripts/world/world_data.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var valido := {
		"biomas": [{
			"id": "bioma-1",
			"ecosistemas": [{
				"id": "ecosistema-1",
				"habitats": [{
					"id": "habitat-1",
					"criaturas": [{
						"id": "criatura-1",
						"nombre": "Criatura de prueba"
					}]
				}]
			}]
		}],
		"misiones_game": [],
		"garumis_game": []
	}
	_comprobar(errores, "snapshot anidado válido", valido, true)

	var archivo_snapshot := FileAccess.open("res://data/world_initial.json", FileAccess.READ)
	if archivo_snapshot == null:
		errores.append("No se pudo abrir el snapshot incluido para validar compatibilidad.")
	else:
		var snapshot_variant: Variant = JSON.parse_string(archivo_snapshot.get_as_text())
		archivo_snapshot.close()
		if not snapshot_variant is Dictionary:
			errores.append("El snapshot incluido no se pudo interpretar como Dictionary.")
		elif not ValidatorScript.es_valido(snapshot_variant as Dictionary):
			errores.append("El snapshot incluido no cumple la estructura mínima del validador.")

	var sin_biomas := valido.duplicate(true)
	sin_biomas.erase("biomas")
	_comprobar(errores, "biomas ausentes", sin_biomas, false)

	var biomas_vacios := valido.duplicate(true)
	biomas_vacios["biomas"] = []
	_comprobar(errores, "biomas vacíos", biomas_vacios, false)

	var bioma_sin_id := valido.duplicate(true)
	bioma_sin_id["biomas"][0].erase("id")
	_comprobar(errores, "bioma sin ID", bioma_sin_id, false)

	var ecosistemas_incorrectos := valido.duplicate(true)
	ecosistemas_incorrectos["biomas"][0]["ecosistemas"] = {}
	_comprobar(errores, "ecosistemas con tipo incorrecto", ecosistemas_incorrectos, false)

	var habitat_sin_id := valido.duplicate(true)
	habitat_sin_id["biomas"][0]["ecosistemas"][0]["habitats"][0].erase("id")
	_comprobar(errores, "habitat sin ID", habitat_sin_id, false)

	var criatura_sin_nombre := valido.duplicate(true)
	criatura_sin_nombre["biomas"][0]["ecosistemas"][0]["habitats"][0]["criaturas"][0].erase("nombre")
	_comprobar(errores, "criatura sin nombre", criatura_sin_nombre, false)

	var opcional_incorrecto := valido.duplicate(true)
	opcional_incorrecto["misiones_game"] = {}
	_comprobar(errores, "catálogo opcional con tipo incorrecto", opcional_incorrecto, false)

	var habilidades_tipo_incorrecto := valido.duplicate(true)
	habilidades_tipo_incorrecto["habilidades_dominios_game"] = {}
	_comprobar(errores, "catálogo de habilidades con tipo incorrecto", habilidades_tipo_incorrecto, false)

	var catalogo_habilidades := WorldDataScript.new() as WorldDataService
	catalogo_habilidades.mundo = valido.duplicate(true)
	catalogo_habilidades._construir_indices()
	if not catalogo_habilidades.obtener_habilidades_dominios_game().is_empty():
		errores.append("Un snapshot legado sin catálogo no debería inventar habilidades.")
	catalogo_habilidades.mundo["habilidades_dominios_game"] = [
		{"id": "cartografia_base", "dominio_id": "exploracion", "visible": true},
		{"id": "cartografia_base", "dominio_id": "exploracion", "visible": false},
		{"id": "", "dominio_id": "exploracion", "visible": true},
		{"id": "investigacion_base", "dominio_id": "investigacion", "visible": true},
		{"id": "sin_dominio", "visible": true}
	]
	if not catalogo_habilidades._mundo_valido(catalogo_habilidades.mundo):
		errores.append("El validador rechazó un snapshot con catálogo de habilidades válido.")
	catalogo_habilidades._construir_indices()
	var habilidades_cargadas := catalogo_habilidades.obtener_habilidades_dominios_game()
	if (catalogo_habilidades.mundo.get("habilidades_dominios_game", []) as Array).size() != 5:
		errores.append("El indexador alteró el snapshot original al filtrar el catálogo.")
	if habilidades_cargadas.size() != 2:
		errores.append("WorldData no filtró IDs vacíos/duplicados del catálogo de habilidades.")
	elif str(habilidades_cargadas[0].get("id", "")) != "cartografia_base" or str(habilidades_cargadas[1].get("id", "")) != "investigacion_base":
		errores.append("WorldData alteró el orden del catálogo de habilidades.")
	if not habilidades_cargadas.is_empty():
		habilidades_cargadas[0]["visible"] = false
		if not bool(catalogo_habilidades.obtener_habilidades_dominios_game()[0].get("visible", true)):
			errores.append("El getter del catálogo expuso referencias mutables internas.")
	catalogo_habilidades.free()

	var jerarquia_vacia := {
		"biomas": [{
			"id": "bioma-sin-ecosistemas",
			"ecosistemas": []
		}]
	}

	_comprobar(errores, "jerarquía válida sin hijos", jerarquia_vacia, true)

	# Verifica la lectura offline de ambos formatos de caché soportados:
	# envoltorio actual {"mundo": ...} y snapshot directo legado.
	var world_data := WorldDataScript.new() as WorldDataService
	var ruta_cache_prueba := "user://world_data_cache_contract.json"
	var archivo_cache := FileAccess.open(ruta_cache_prueba, FileAccess.WRITE)
	if archivo_cache == null:
		errores.append("No pudo crear el archivo temporal de caché offline.")
	else:
		archivo_cache.store_string(JSON.stringify({"mundo": valido}))
		archivo_cache.close()
		var cache_actual := world_data._leer_mundo_local(ruta_cache_prueba, true)
		if cache_actual != valido:
			errores.append("No pudo leer el caché offline con envoltorio actual.")
			
		archivo_cache = FileAccess.open(ruta_cache_prueba, FileAccess.WRITE)
		if archivo_cache == null:
			errores.append("No pudo reescribir el archivo temporal de caché offline.")
		else:
			archivo_cache.store_string(JSON.stringify(valido))
			archivo_cache.close()
			var cache_legacy := world_data._leer_mundo_local(ruta_cache_prueba, true)
			if cache_legacy != valido:
				errores.append("No conservó compatibilidad con el caché offline legado.")
			
		archivo_cache = FileAccess.open(ruta_cache_prueba, FileAccess.WRITE)
		if archivo_cache == null:
			errores.append("No pudo preparar el caché corrupto de prueba.")
		else:
			archivo_cache.store_string(JSON.stringify({"mundo": sin_biomas}))
			archivo_cache.close()
			if not world_data._leer_mundo_local(ruta_cache_prueba, true).is_empty():
				errores.append("Aceptó un caché offline con jerarquía inválida.")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_cache_prueba))
	world_data.free()

	if not errores.is_empty():
		for error in errores:
			push_error("WorldSnapshotValidatorContract: FAIL: " + error)
		get_tree().quit(1)
		return

	print("WorldSnapshotValidatorContract: PASS")
	get_tree().quit(0)


func _comprobar(
	errores: Array[String],
	caso: String,
	datos: Dictionary,
	esperado: bool
) -> void:
	var resultado := ValidatorScript.es_valido(datos)
	if resultado != esperado:
		errores.append("%s: esperado %s y se obtuvo %s." % [
			caso,
			str(esperado),
			str(resultado)
		])
