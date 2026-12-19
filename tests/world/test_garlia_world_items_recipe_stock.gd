extends Node

const WorldItemsScript = preload("res://scripts/infrastructure/garlia_world_items.gd")
const EconomyServiceScript = preload("res://scripts/world/npc/npc_schedule_economy_service.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var catalogo := {
		"harina": {"item_id": "harina", "max_stack": 50},
		"leña": {"item_id": "leña", "max_stack": 20},
		"pan": {"item_id": "pan", "max_stack": 20},
		"herramienta": {"item_id": "herramienta", "max_stack": 1}
	}
	var receta_valida := {
		"id": "receta_pan",
		"ingredientes": [
			{"item_id": "harina", "cantidad": 2},
			{"item_id": "leña", "cantidad": 1}
		],
		"resultado": {"item_id": "pan", "cantidad": 2}
	}
	if not WorldItemsScript.receta_compatible_con_existencias(receta_valida, catalogo):
		errores.append("Rechazó una receta cuyos ingredientes y resultado son canónicos y apilables.")

	var ingrediente_ausente := receta_valida.duplicate(true)
	ingrediente_ausente["ingredientes"].append({"item_id": "no_existe", "cantidad": 1})
	if WorldItemsScript.receta_compatible_con_existencias(ingrediente_ausente, catalogo):
		errores.append("Aceptó un ingrediente ausente del catálogo.")

	var resultado_unico := receta_valida.duplicate(true)
	resultado_unico["resultado"] = {"item_id": "herramienta", "cantidad": 1}
	if WorldItemsScript.receta_compatible_con_existencias(resultado_unico, catalogo):
		errores.append("Aceptó un resultado único sin habilitar el inventario de herramientas.")
	if not WorldItemsScript.receta_compatible_con_existencias(resultado_unico, catalogo, true):
		errores.append("El stock de un edificio debe poder contar herramientas únicas como unidades.")

	var ingrediente_unico := receta_valida.duplicate(true)
	ingrediente_unico["ingredientes"].append({"item_id": "herramienta", "cantidad": 1})
	if WorldItemsScript.receta_compatible_con_existencias(ingrediente_unico, catalogo):
		errores.append("Aceptó consumir un objeto único como si fuera material apilable.")

	var cantidad_invalida := receta_valida.duplicate(true)
	cantidad_invalida["resultado"]["cantidad"] = 0
	if WorldItemsScript.receta_compatible_con_existencias(cantidad_invalida, catalogo):
		errores.append("Aceptó una cantidad de resultado no positiva.")

	if WorldItemsScript.receta_compatible_con_existencias({}, catalogo):
		errores.append("Aceptó una receta vacía.")
	if WorldItemsScript.receta_compatible_con_existencias(receta_valida, {}):
		errores.append("Aceptó una receta sin catálogo disponible.")

	var receta_asignada := receta_valida.duplicate(true)
	receta_asignada["propiedades"] = {"edificio_id": "panaderia", "actividad_clave": "hornear"}
	var receta_sin_asignar := receta_valida.duplicate(true)
	receta_sin_asignar["propiedades"] = {"actividad_clave": "hornear"}
	var recetas_produccion: Array = [receta_asignada, receta_sin_asignar]
	var ingredientes_panaderia := WorldItemsScript.obtener_ids_ingredientes_para_edificio(
		recetas_produccion, "panaderia", catalogo
	)
	if ingredientes_panaderia.size() != 2 or not ingredientes_panaderia.has("harina") or not ingredientes_panaderia.has("leña"):
		errores.append("La panadería no reconoce exactamente los ingredientes de sus recetas asignadas.")
	var ingredientes_forja := WorldItemsScript.obtener_ids_ingredientes_para_edificio(
		recetas_produccion, "forja", catalogo
	)
	if not ingredientes_forja.is_empty():
		errores.append("La forja aceptó materiales de recetas asignadas a otro edificio.")
	var receta_no_asignada := WorldItemsScript.obtener_ids_ingredientes_para_edificio(
		[receta_sin_asignar], "panaderia", catalogo
	)
	if not receta_no_asignada.is_empty():
		errores.append("El abastecimiento infirió materiales sin metadata de edificio.")

	var receta_sin_actividad := receta_asignada.duplicate(true)
	var propiedades_sin_actividad: Dictionary = receta_sin_actividad["propiedades"].duplicate(true)
	propiedades_sin_actividad.erase("actividad_clave")
	receta_sin_actividad["propiedades"] = propiedades_sin_actividad
	var ingredientes_sin_actividad := WorldItemsScript.obtener_ids_ingredientes_para_edificio(
		[receta_sin_actividad], "panaderia", catalogo
	)
	if not ingredientes_sin_actividad.is_empty():
		errores.append("El abastecimiento aceptó ingredientes de una receta sin actividad ejecutable.")

	var stock_objetivo_saira := EconomyServiceScript.calcular_stock_objetivo_importado(
		"a515ec84-46f3-4e41-ac1c-0e56769ad705", "1:primavera:2"
	)
	if stock_objetivo_saira < 2 or stock_objetivo_saira > 5:
		errores.append("La Casa de Comercio debe recibir entre dos y cinco unidades de cada producto al día.")
	var faltante_saira := EconomyServiceScript.calcular_faltante_stock_importado(
		"a515ec84-46f3-4e41-ac1c-0e56769ad705", "1:primavera:2", 0
	)
	if faltante_saira != stock_objetivo_saira:
		errores.append("Una Casa de Comercio sin stock debe importar el lote diario completo.")
	if EconomyServiceScript.calcular_faltante_stock_importado(
		"a515ec84-46f3-4e41-ac1c-0e56769ad705", "1:primavera:2", stock_objetivo_saira
	) != 0:
		errores.append("La reposición de Saira no debe superar el objetivo diario.")

	var recetas_forja: Array[Dictionary] = [
		{"ingredientes": [{"item_id": "lingote", "cantidad": 1}], "resultado": {"item_id": "punta_hacha", "cantidad": 1}},
		{"ingredientes": [{"item_id": "lingote", "cantidad": 1}], "resultado": {"item_id": "punta_azada", "cantidad": 1}},
		{"ingredientes": [{"item_id": "lingote", "cantidad": 1}], "resultado": {"item_id": "punta_pala", "cantidad": 1}},
		{"ingredientes": [{"item_id": "lingote", "cantidad": 1}], "resultado": {"item_id": "punta_pico", "cantidad": 1}},
		{"ingredientes": [{"item_id": "punta_hacha", "cantidad": 1}, {"item_id": "madera", "cantidad": 2}], "resultado": {"item_id": "hacha_hierro", "cantidad": 1}},
		{"ingredientes": [{"item_id": "punta_azada", "cantidad": 1}, {"item_id": "madera", "cantidad": 2}], "resultado": {"item_id": "azada_hierro", "cantidad": 1}},
		{"ingredientes": [{"item_id": "punta_pala", "cantidad": 1}, {"item_id": "madera", "cantidad": 2}], "resultado": {"item_id": "pala_hierro", "cantidad": 1}},
		{"ingredientes": [{"item_id": "punta_pico", "cantidad": 1}, {"item_id": "madera", "cantidad": 2}], "resultado": {"item_id": "pico_hierro", "cantidad": 1}},
		{"ingredientes": [{"item_id": "madera", "cantidad": 3}], "resultado": {"item_id": "espada_madera", "cantidad": 1}},
		{"ingredientes": [{"item_id": "madera", "cantidad": 2}, {"item_id": "piedra", "cantidad": 3}], "resultado": {"item_id": "espada_piedra", "cantidad": 1}}
	]
	var productos_finales_forja := EconomyServiceScript.obtener_ids_productos_finales_recetas(recetas_forja)
	if productos_finales_forja.size() != 6 or productos_finales_forja.has("punta_hacha"):
		errores.append("El stock de apertura debe evaluar las seis herramientas/armas finales, no las puntas intermedias.")

	var requerimientos_forja := EconomyServiceScript.obtener_requerimientos_insumos_recetas(recetas_forja)
	if int(requerimientos_forja.get("lingote", 0)) != 4:
		errores.append("El abastecimiento de Forja debe cubrir los cuatro lingotes requeridos.")
	if int(requerimientos_forja.get("madera", 0)) != 13:
		errores.append("El abastecimiento de Forja debe sumar la madera de herramientas y espadas.")
	if int(requerimientos_forja.get("piedra", 0)) != 3:
		errores.append("El abastecimiento de Forja debe incluir la piedra de la espada.")
	if requerimientos_forja.size() != 3 or requerimientos_forja.has("punta_hacha"):
		errores.append("Los componentes intermedios no deben volver a importarse desde Saira.")

	var receta_herramienta := {
		"id": "forjar_herramienta",
		"ingredientes": [{"item_id": "leña", "cantidad": 2}],
		"resultado": {"item_id": "herramienta", "cantidad": 1},
		"propiedades": {"edificio_id": "forja", "actividad_clave": "forjar"}
	}
	var ingredientes_forja_herramientas := WorldItemsScript.obtener_ids_ingredientes_para_edificio(
		[receta_herramienta], "forja", catalogo
	)
	if ingredientes_forja_herramientas.size() != 1 or not ingredientes_forja_herramientas.has("leña"):
		errores.append("La Forja debe reconocer las materias primas de recetas que entregan herramientas únicas.")


	var archivo_snapshot := FileAccess.open("res://data/offline_gameplay_catalogs.json", FileAccess.READ)
	if archivo_snapshot == null:
		errores.append("No se pudo abrir el snapshot offline para verificar las recetas de Forja.")
	else:
		var snapshot_variant: Variant = JSON.parse_string(archivo_snapshot.get_as_text())
		if snapshot_variant is Dictionary:
			var recetas_snapshot: Array = (snapshot_variant as Dictionary).get("recetas_game", [])
			var recetas_espada: Dictionary = {}
			for receta_variant in recetas_snapshot:
				if not receta_variant is Dictionary:
					continue
				var receta := receta_variant as Dictionary
				var receta_id := str(receta.get("id", ""))
				if receta_id in ["c92a5a28-3820-42f2-9f8e-31937035d55a", "d8c2d9a0-37c7-4879-86ca-a033450ea152"]:
					recetas_espada[receta_id] = receta
			for receta_id in ["c92a5a28-3820-42f2-9f8e-31937035d55a", "d8c2d9a0-37c7-4879-86ca-a033450ea152"]:
				var receta_variant: Variant = recetas_espada.get(receta_id, {})
				var propiedades_variant: Variant = (receta_variant as Dictionary).get("propiedades", {}) if receta_variant is Dictionary else {}
				var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
				if str(propiedades.get("edificio_id", "")) != "forja" or str(propiedades.get("actividad_clave", "")) != "forjar":
					errores.append("El snapshot offline debe asignar las recetas de espada a la actividad de Forja.")

			var cache_antigua: Array = [
				{
					"id": "c92a5a28-3820-42f2-9f8e-31937035d55a",
					"propiedades": {}
				},
				{"id": "receta_externa", "propiedades": {"actividad_clave": "otra"}}
			]
			var cache_fusionada := WorldItemsScript.fusionar_metadatos_forja_en_cache(cache_antigua, recetas_snapshot)
			var forja_fusionada := 0
			var espada_madera_fusionada := false
			var receta_externa_conservada := false
			for fila in cache_fusionada:
				var propiedades_variant: Variant = fila.get("propiedades", {})
				var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
				if str(propiedades.get("edificio_id", "")).to_lower() == "forja" and str(propiedades.get("actividad_clave", "")).to_lower() == "forjar":
					forja_fusionada += 1
					if str(fila.get("id", "")) == "c92a5a28-3820-42f2-9f8e-31937035d55a":
						espada_madera_fusionada = true
				if str(fila.get("id", "")) == "receta_externa" and str(propiedades.get("actividad_clave", "")) == "otra":
					receta_externa_conservada = true
			if forja_fusionada != 10 or not espada_madera_fusionada:
				errores.append("Una caché antigua debe recuperar las diez recetas y metadatos canónicos de Forja.")
			if not receta_externa_conservada:
				errores.append("La corrección de caché no debe alterar recetas ajenas a la Forja.")

			var recetas_forja_snapshot: Array[Dictionary] = []
			for receta_variant in recetas_snapshot:
				if not receta_variant is Dictionary:
					continue
				var receta := receta_variant as Dictionary
				var propiedades_variant: Variant = receta.get("propiedades", {})
				if not propiedades_variant is Dictionary:
					continue
				var propiedades := propiedades_variant as Dictionary
				if str(propiedades.get("edificio_id", "").to_lower()) == "forja" and str(propiedades.get("actividad_clave", "").to_lower()) == "forjar":
					recetas_forja_snapshot.append(receta)
			if recetas_forja_snapshot.size() != 10:
				errores.append("El snapshot offline debe incluir las diez recetas asignadas a la Forja.")
			var insumos_snapshot := EconomyServiceScript.obtener_requerimientos_insumos_recetas(recetas_forja_snapshot)
			if int(insumos_snapshot.get("c1000000-0000-4000-8000-000000000004", 0)) != 4:
				errores.append("El snapshot offline debe pedir cuatro lingotes para completar el lote de Forja.")
			if int(insumos_snapshot.get("768a51e5-e34b-4f11-92e7-a6e7dd3bf55c", 0)) != 13:
				errores.append("El snapshot offline debe pedir trece maderas para completar el lote de Forja.")
			if int(insumos_snapshot.get("0117d138-51ff-4b1b-a317-f8318bf161fa", 0)) != 3:
				errores.append("El snapshot offline debe pedir tres piedras para completar el lote de Forja.")
			if EconomyServiceScript.obtener_ids_productos_finales_recetas(recetas_forja_snapshot).size() != 6:
				errores.append("La Forja debe reconocer seis productos finales en el snapshot offline.")
		else:
			errores.append("El snapshot offline de recetas no contiene un objeto válido.")

	if not errores.is_empty():
		for error in errores:
			push_error("WorldItemsRecipeStock: FAIL: " + error)
		get_tree().quit(1)
		return
	print("WorldItemsRecipeStock: PASS")
	get_tree().quit(0)
