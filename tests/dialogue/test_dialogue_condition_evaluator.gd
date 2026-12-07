extends Node

const EvaluatorScript = preload("res://scripts/gameplay/dialogue/dialogue_condition_evaluator.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var evaluador := EvaluatorScript.new() as DialogueConditionEvaluator
	evaluador.configurar(null, null, null, "", {
		"estacion_id": "primavera",
		"hora_del_dia": 15.5,
		"dia_de_estacion": 3,
		"dia": 18,
		"periodo": "tarde"
	})

	if not evaluador.evaluar_condicion({"tipo": "estacion", "campo": "Primavera"}):
		errores.append("La condición de estación debe ignorar diferencias de mayúsculas.")
	if evaluador.evaluar_condicion({"tipo": "estacion", "campo": "invierno"}):
		errores.append("Una estación distinta no debe cumplir la condición.")
	if not evaluador.evaluar_condicion({"tipo": "hora", "campo": "tarde"}):
		errores.append("La franja horaria debe derivarse de la hora actual.")
	if evaluador.evaluar_condicion({"tipo": "hora", "campo": "mañana"}):
		errores.append("Una franja horaria distinta no debe cumplir la condición.")
	if evaluador.evaluar_condicion({"tipo": "hora", "campo": "tarde", "valor": "15"}):
		errores.append("La condición horaria conserva el formato por franja, no debe comparar horas numéricas.")

	var condiciones_and: Array = [
		{"tipo": "estacion", "campo": "primavera"},
		{"tipo": "hora", "campo": "tarde"}
	]
	if not evaluador.evaluar_lista(condiciones_and, "AND"):
		errores.append("AND debe exigir que todas las condiciones se cumplan.")
	var condiciones_or: Array = [
		{"tipo": "estacion", "campo": "invierno"},
		{"tipo": "hora", "campo": "tarde"}
	]
	if not evaluador.evaluar_lista(condiciones_or, "OR"):
		errores.append("OR debe aceptar una condición verdadera.")
	if evaluador.evaluar_lista(condiciones_or, "AND"):
		errores.append("AND no debe aceptar una condición falsa.")
	if evaluador.evaluar_lista([], "AND") != true:
		errores.append("Una lista vacía conserva el comportamiento neutral de AND.")
	if evaluador.evaluar_lista([{"tipo": "no_existe"}], "OR"):
		errores.append("Una condición desconocida debe evaluarse como falsa.")

	var requisito_valido := {
		"estaciones": ["primavera", "verano"],
		"dias_de_estacion": [3, 4],
		"dia_de_estacion_min": 2,
		"dia_de_estacion_max": 5,
		"dias_del_anio": [18, 19],
		"periodos": ["tarde"]
	}
	if not evaluador.cumple_requisito_contextual(requisito_valido):
		errores.append("Los requisitos contextuales combinados deben aceptar el contexto compatible.")
	if evaluador.cumple_requisito_contextual({"estaciones": ["invierno"]}):
		errores.append("Un requisito contextual incompatible debe rechazarse.")
	if evaluador.cumple_requisito_contextual({}):
		errores.append("Un requisito contextual vacío debe seguir considerándose inválido.")
	if not evaluador.cumple_requisito_social({}, {}):
		errores.append("Un requisito social vacío conserva el comportamiento neutral.")
	if evaluador.evaluar_condicion({"tipo": "social", "campo": "amistad", "valor": "20"}):
		errores.append("Una condición social sin servicio de relaciones no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "mision", "campo": "mision_prueba"}):
		errores.append("Una condición de misión sin gestor no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "tema_conversado", "campo": "tema_prueba"}):
		errores.append("Una condición de memoria sin servicio social no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "objeto", "campo": "item_prueba"}):
		errores.append("Una condición de inventario sin inventario no debe cumplirse.")

	evaluador = null
	if not errores.is_empty():
		for error in errores:
			push_error("DialogueConditionEvaluator: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueConditionEvaluator: PASS")
	get_tree().quit(0)
