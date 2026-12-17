extends Node

const Rules = preload("res://scripts/world/world_cutscene_queue_rules.gd")


func _ready() -> void:
	var errores: Array[String] = []
	_comprobar_prioridades_y_caducidad(errores)
	_comprobar_identidad_y_duplicados(errores)
	_comprobar_datos_pendientes(errores)
	_comprobar_descartes_y_puntuacion(errores)

	if errores.is_empty():
		print("WorldCutsceneQueueRules: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("WorldCutsceneQueueRules: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_prioridades_y_caducidad(errores: Array[String]) -> void:
	var prioridades := {
		"narrativa": 3,
		"reunion": 2,
		"acontecimiento": 1,
		"desconocida": 0
	}
	for tipo in prioridades:
		var esperado := int(prioridades[tipo])
		if Rules.obtener_prioridad(tipo) != esperado:
			errores.append("Prioridad incorrecta para %s." % tipo)

	if Rules.obtener_caducidad_ms("narrativa") != 180000:
		errores.append("Las escenas narrativas deben conservar su ventana de tres minutos.")
	if Rules.obtener_caducidad_ms("reunion") != 180000:
		errores.append("Las reuniones deben conservar su ventana de tres minutos.")
	if Rules.obtener_caducidad_ms("acontecimiento") != 90000:
		errores.append("Los acontecimientos deben conservar su ventana de noventa segundos.")
	if Rules.obtener_caducidad_ms("desconocida") != 0:
		errores.append("Un tipo desconocido no debe recibir una caducidad inventada.")


func _comprobar_identidad_y_duplicados(errores: Array[String]) -> void:
	var id := Rules.crear_id_pendiente("narrativa", "mara_ivo", " Mara ", "IVO", 2)
	var esperado := "narrativa|mara_ivo| mara |ivo|2"
	if id != esperado:
		errores.append("El ID debe conservar la normalización de nombres usada por la cola.")

	var pendientes: Array[Dictionary] = [
		{"id": id, "tipo": "narrativa"}
	]
	if not Rules.contiene_id(pendientes, id):
		errores.append("La cola debe detectar una petición duplicada.")
	if Rules.contiene_id(pendientes, "otro|id"):
		errores.append("La cola no debe confundir IDs diferentes.")


func _comprobar_datos_pendientes(errores: Array[String]) -> void:
	var pendiente := Rules.crear_pendiente(
		"id", "acontecimiento", "reunion", "Elian", "Saira",
		Vector2(120.0, 80.0), 1, 0.0, 12345
	)
	if str(pendiente.get("id", "")) != "id":
		errores.append("La entrada debe conservar su ID.")
	if str(pendiente.get("npc_a", "")) != "Elian" or str(pendiente.get("npc_b", "")) != "Saira":
		errores.append("La entrada debe conservar los nombres visibles.")
	if pendiente.get("posicion", Vector2.ZERO) != Vector2(120.0, 80.0):
		errores.append("La entrada debe conservar la posición global.")
	if int(pendiente.get("etapa", -1)) != 1 or int(pendiente.get("creada_ms", -1)) != 12345:
		errores.append("La entrada debe conservar etapa y momento de creación.")
	if not is_equal_approx(float(pendiente.get("duracion", 0.0)), 1.0):
		errores.append("La duración mínima de una escena debe seguir siendo un segundo.")
	if int(pendiente.get("prioridad", -1)) != 1:
		errores.append("La prioridad debe corresponder al tipo de escena.")


func _comprobar_descartes_y_puntuacion(errores: Array[String]) -> void:
	var pendientes: Array[Dictionary] = [
		{"tipo": "narrativa", "prioridad": 3, "creada_ms": 1},
		{"tipo": "reunion", "prioridad": 2, "creada_ms": 200},
		{"tipo": "acontecimiento", "prioridad": 1, "creada_ms": 100},
		{"tipo": "acontecimiento", "prioridad": 1, "creada_ms": 50}
	]
	if Rules.obtener_indice_descartar(pendientes) != 3:
		errores.append("Debe descartar primero la petición opcional menos prioritaria y más antigua.")

	var solo_narrativas: Array[Dictionary] = [
		{"tipo": "narrativa", "prioridad": 3, "creada_ms": 1},
		{"tipo": "narrativa", "prioridad": 3, "creada_ms": 2}
	]
	if Rules.obtener_indice_descartar(solo_narrativas) != -1:
		errores.append("La cola nunca debe descartar automáticamente escenas narrativas.")

	var puntuacion_narrativa := Rules.calcular_puntuacion(
		{"tipo": "narrativa", "prioridad": 3}, 500.0
	)
	var puntuacion_reunion := Rules.calcular_puntuacion(
		{"tipo": "reunion", "prioridad": 2}, 100.0
	)
	if puntuacion_narrativa <= puntuacion_reunion:
		errores.append("La prioridad narrativa debe superar la cercanía de una escena secundaria.")
	if not is_equal_approx(Rules.calcular_puntuacion({"tipo": "acontecimiento"}, 25.0), 9975.0):
		errores.append("La puntuación debe resolver su prioridad por tipo cuando no hay prioridad guardada.")
