extends Node

const SaveSelectorScript = preload("res://scripts/ui/menus/save_selector.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var selector := SaveSelectorScript.new() as Control
	# El selector debe rechazar referencias ausentes sin ejecutar métodos sobre Nil.
	if bool(selector.call("_servicio_estado_disponible", null)):
		errores.append("Se aceptó una referencia nula como GameState.")
	var servicio_invalido := Node.new()
	if bool(selector.call("_servicio_estado_disponible", servicio_invalido)):
		errores.append("Se aceptó un nodo sin obtener_partidas como GameState.")
	servicio_invalido.free()
	var servicio_real := get_tree().root.get_node_or_null("GameState")
	if not bool(selector.call("_servicio_estado_disponible", servicio_real)):
		errores.append("El autoload GameState no está disponible en el árbol principal.")
	elif not servicio_real.has_method("precalentar_indice_metadata_partidas"):
		errores.append("GameState no publica el método opcional de precalentamiento.")
	# Se prueba el helper aislado: entrar al árbol ejecutaría _ready() y exigiría
	# toda la jerarquía visual real del selector, ajena a este contrato.
	var overlay := ColorRect.new()
	overlay.name = "LoadingTransition"
	selector.add_child(overlay)
	selector.call("_limpiar_transicion_partida")
	if not overlay.is_queued_for_deletion():
		errores.append("La transición de carga no se libera tras un fallo.")
	var casos := [
		{"segundos": 0.0, "esperado": "Menos de 1 min"},
		{"segundos": -30.0, "esperado": "Menos de 1 min"},
		{"segundos": 65.0, "esperado": "1 min"},
		{"segundos": 3660.0, "esperado": "1 h 1 min"},
		{"segundos": 90000.0, "esperado": "1 d 1 h"}
	]
	for caso in casos:
		var actual := str(selector.call("_formatear_tiempo_jugado", float(caso["segundos"])))
		if actual != str(caso["esperado"]):
			errores.append(
				"Formato incorrecto para %s segundos: %s"
				% [str(caso["segundos"]), actual]
			)
	selector.free()
	_finalizar(errores)


func _finalizar(errores: Array[String]) -> void:
	if not errores.is_empty():
		for error in errores:
			push_error("SaveSelectorPresentationContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("SaveSelectorPresentationContract: PASS")
	get_tree().quit(0)
