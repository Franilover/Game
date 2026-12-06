extends Node

const Controller = preload("res://scripts/gameplay/interaction/interaction_controller.gd")


func _ready() -> void:
	var errores: Array[String] = []
	_comprobar_misma_prioridad_y_margen(errores)
	_comprobar_prioridad_superior(errores)
	_comprobar_valores_invalidos(errores)
	if errores.is_empty():
		print("InteractionController: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("InteractionController: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_misma_prioridad_y_margen(errores: Array[String]) -> void:
	if not Controller.debe_conservar_objetivo(130, 130, 400.0, 324.0):
		errores.append("Debe conservar el objetivo actual dentro de 12 px de diferencia.")
	if Controller.debe_conservar_objetivo(130, 130, 625.0, 324.0):
		errores.append("No debe conservar un objetivo claramente más lejano.")
	if not Controller.debe_conservar_objetivo(130, 130, 324.0, 324.0):
		errores.append("Debe conservar el objetivo cuando las distancias son iguales.")


func _comprobar_prioridad_superior(errores: Array[String]) -> void:
	if Controller.debe_conservar_objetivo(120, 130, 100.0, 121.0):
		errores.append("La estabilidad no debe bloquear un objetivo de mayor prioridad.")
	if Controller.debe_conservar_objetivo(130, 120, 100.0, 100.0):
		errores.append("No debe conservarse un objetivo de menor prioridad.")


func _comprobar_valores_invalidos(errores: Array[String]) -> void:
	if Controller.debe_conservar_objetivo(130, 130, -1.0, 100.0):
		errores.append("Una distancia negativa debe rechazarse.")
	if Controller.debe_conservar_objetivo(130, 130, INF, 100.0):
		errores.append("Una distancia infinita debe rechazarse.")
	if not Controller.debe_conservar_objetivo(130, 130, 100.0, 100.0, -4.0):
		errores.append("Un margen negativo debe tratarse como cero.")
