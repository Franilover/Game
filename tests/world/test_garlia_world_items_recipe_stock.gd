extends Node

const WorldItemsScript = preload("res://scripts/infrastructure/garlia_world_items.gd")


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

	if not errores.is_empty():
		for error in errores:
			push_error("WorldItemsRecipeStock: FAIL: " + error)
		get_tree().quit(1)
		return
	print("WorldItemsRecipeStock: PASS")
	get_tree().quit(0)
