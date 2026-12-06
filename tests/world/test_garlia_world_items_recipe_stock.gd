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
		errores.append("Aceptó un resultado único que el stock por cantidades no puede representar.")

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

	if not errores.is_empty():
		for error in errores:
			push_error("WorldItemsRecipeStock: FAIL: " + error)
		get_tree().quit(1)
		return
	print("WorldItemsRecipeStock: PASS")
	get_tree().quit(0)
