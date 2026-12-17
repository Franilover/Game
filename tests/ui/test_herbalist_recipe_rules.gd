extends Node

const Rules = preload("res://scripts/ui/services/herbalist_recipe_rules.gd")


func _ready() -> void:
	var errores: Array[String] = []
	_comprobar_estacion_y_material(errores)
	_comprobar_clasificacion_botanica(errores)
	_comprobar_requisitos_agregados(errores)
	_comprobar_requisitos_invalidos(errores)

	if errores.is_empty():
		print("HerbalistRecipeRules: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("HerbalistRecipeRules: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_estacion_y_material(errores: Array[String]) -> void:
	var receta := {
		"propiedades": {"estacion": "Herbolario_Secado"},
		"ingredientes": [
			{"item_id": "flor_roja", "cantidad": 2},
			{"item_id": "hoja_verde", "cantidad": 1}
		]
	}
	if not Rules.receta_es_de_estacion(receta, "herbolario_secado"):
		errores.append("Debe reconocer la estación declarada en las propiedades de la receta.")
	if Rules.receta_es_de_estacion(receta, "herbolario_elaboracion"):
		errores.append("No debe confundir estaciones diferentes.")
	if not Rules.receta_usa_item(receta, "flor_roja"):
		errores.append("Debe detectar ingredientes de la receta.")
	if Rules.receta_usa_item(receta, "raiz_azul"):
		errores.append("No debe atribuir a la receta ingredientes que no utiliza.")


func _comprobar_clasificacion_botanica(errores: Array[String]) -> void:
	if not Rules.es_muestra_botanica({"nombre": "Flor de Bruma"}):
		errores.append("Debe reconocer una muestra por su nombre.")
	if not Rules.es_muestra_botanica({"categoria_clave": "semilla_rara"}):
		errores.append("Debe reconocer una muestra por su categoría.")
	if Rules.es_muestra_botanica({"nombre": "Lingote de hierro", "categoria_clave": "metal"}):
		errores.append("No debe clasificar materiales minerales como muestras botánicas.")
	if not Rules.receta_es_botanica({"categoria": "botanica_elaboracion"}, null):
		errores.append("Debe reconocer la categoría botánica sin depender del inventario.")


func _comprobar_requisitos_agregados(errores: Array[String]) -> void:
	var receta := {
		"ingredientes": [
			{"item_id": "flor_roja", "cantidad": 2},
			{"item_id": "hoja_verde", "cantidad": 1},
			{"item_id": "flor_roja", "cantidad": 3}
		]
	}
	var resultado := Rules.obtener_requisitos_receta_estacion(receta)
	if not bool(resultado.get("valida", false)):
		errores.append("Una receta con ingredientes válidos debe aceptarse.")
		return
	var requisitos: Array = resultado.get("requisitos", [])
	if requisitos.size() != 2:
		errores.append("Los ingredientes repetidos deben agruparse por item_id.")
		return
	if str(requisitos[0].get("item_id", "")) != "flor_roja" or int(requisitos[0].get("cantidad", 0)) != 5:
		errores.append("Debe sumar las cantidades repetidas y conservar el orden inicial.")
	if str(requisitos[1].get("item_id", "")) != "hoja_verde" or int(requisitos[1].get("cantidad", 0)) != 1:
		errores.append("Debe conservar los ingredientes distintos.")


func _comprobar_requisitos_invalidos(errores: Array[String]) -> void:
	for receta in [
		{},
		{"ingredientes": []},
		{"ingredientes": [{"item_id": "", "cantidad": 1}]},
		{"ingredientes": [{"item_id": "flor_roja", "cantidad": 0}]},
		{"ingredientes": [{"item_id": "flor_roja", "cantidad": 1}, "dato_invalido"]}
	]:
		var resultado := Rules.obtener_requisitos_receta_estacion(receta)
		if bool(resultado.get("valida", false)) or not (resultado.get("requisitos", []) as Array).is_empty():
			errores.append("Una receta con ingredientes incompletos o inválidos no debe producir requisitos.")
			return
