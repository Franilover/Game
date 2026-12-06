extends Node

const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = STORY_CATALOG.validar_catalogo()
	if not errores.is_empty():
		for mensaje in errores:
			push_error("StoryCatalogContract: " + mensaje)
		_fallar()
		return

	var historias := STORY_CATALOG.obtener_historias()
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

	var reserva := STORY_CATALOG.obtener_historia("reserva_carmesi")
	if str(reserva.get("metodo_tiene_progreso", "")) != "historia_reserva_tiene_progreso":
		_fallar("Reserva Carmesí perdió su comprobación de progreso independiente.")
		return
	if str(reserva.get("metodo_preparar_reanudacion", "")) != "preparar_historia_reserva_carmesi":
		_fallar("Reserva Carmesí perdió su preparación de reanudación.")
		return

	var bosque := STORY_CATALOG.obtener_historia("bosque_que_escucha")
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
