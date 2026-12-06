extends Node

const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")


class MockGameState:
	extends RefCounted
	var world_state: Dictionary = {"flags": {"historia_lista": true}}

	func progreso_disponible() -> bool:
		return true


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = STORY_CATALOG.validar_catalogo(GameState)
	if not errores.is_empty():
		for mensaje in errores:
			push_error("StoryCatalogContract: " + mensaje)
		_fallar()
		return

	var historias: Array[Dictionary] = STORY_CATALOG.obtener_historias()
	if historias.size() < 2:
		_fallar("El catálogo debe conservar las historias existentes.")
		return

	for historia in historias:
		var id := str(historia.get("id", ""))
		var escena_inicio := str(historia.get("escena_inicio", ""))
		if STORY_CATALOG.obtener_historia(id).is_empty():
			_fallar("No se puede recuperar la definición de " + id)
			return
		if escena_inicio.is_empty() or not ResourceLoader.exists(escena_inicio):
			_fallar("La historia %s no tiene una escena inicial válida." % id)
			return


	var estado_simulado := MockGameState.new()
	var errores_mock: Array[String] = STORY_CATALOG.validar_catalogo(estado_simulado)
	if errores_mock.is_empty():
		_fallar("El validador no detectó métodos de GameState inexistentes.")
		return
	if not STORY_CATALOG.tiene_progreso({"metodo_tiene_progreso": "progreso_disponible"}, estado_simulado):
		_fallar("No se respeta el método de progreso declarado.")
		return
	if not STORY_CATALOG.tiene_progreso({"flag_completada": "historia_lista"}, estado_simulado):
		_fallar("No se respeta el flag de finalización declarado.")
		return
	if STORY_CATALOG.tiene_progreso({"flag_completada": "flag_inexistente"}, estado_simulado):
		_fallar("Un flag inexistente no debe marcar una historia como completada.")
		return

	var copia: Dictionary = STORY_CATALOG.obtener_historia("reserva_carmesi")
	copia["nombre"] = "Nombre alterado"
	if str(STORY_CATALOG.obtener_historia("reserva_carmesi").get("nombre", "")) == "Nombre alterado":
		_fallar("Modificar una definición obtenida alteró el catálogo original.")
		return

	var reserva: Dictionary = STORY_CATALOG.obtener_historia("reserva_carmesi")
	if str(reserva.get("metodo_tiene_progreso", "")) != "historia_reserva_tiene_progreso":
		_fallar("Reserva Carmesí perdió su comprobación de progreso independiente.")
		return
	if str(reserva.get("metodo_preparar_reanudacion", "")) != "preparar_historia_reserva_carmesi":
		_fallar("Reserva Carmesí perdió su preparación de reanudación.")
		return

	var bosque: Dictionary = STORY_CATALOG.obtener_historia("bosque_que_escucha")
	if str(bosque.get("flag_inicio", "")) != "historia_bosque_iniciar":
		_fallar("El Bosque que Escucha perdió su flag de inicio.")
		return
	if str(bosque.get("flag_completada", "")) != "historia_bosque_completada":
		_fallar("El Bosque que Escucha perdió su flag de finalización.")
		return

	var hub_code := FileAccess.get_file_as_string("res://scripts/ui/story/story_hub.gd")
	if hub_code.contains('match id:') or hub_code.contains('"reserva_carmesi":') or hub_code.contains('"bosque_que_escucha":'):
		_fallar("StoryHub volvió a incorporar rutas específicas por historia.")
		return

	print("StoryCatalogContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String = "Falló el contrato del catálogo de historias.") -> void:
	push_error("StoryCatalogContract: FAIL: " + mensaje)
	get_tree().quit(1)
