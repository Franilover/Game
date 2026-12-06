extends Node

const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")
const STORY_HUB: Script = preload("res://scripts/ui/story/story_hub.gd")


class MockGameState:
	extends RefCounted
	var world_state: Dictionary = {"flags": {"historia_lista": true}}

	func progreso_disponible() -> bool:
		return true


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var valido := true
	var errores: Array[String] = STORY_CATALOG.validar_catalogo(GameState)
	for mensaje in errores:
		push_error("StoryCatalogContract: " + mensaje)
	valido = _comprobar(errores.is_empty(), "El catálogo debe validar escenas y métodos.") and valido

	var historias: Array[Dictionary] = STORY_CATALOG.obtener_historias()
	valido = _comprobar(
		historias.size() >= 2,
		"El catálogo debe conservar las historias existentes."
	) and valido
	for historia in historias:
		var id := str(historia.get("id", ""))
		valido = _comprobar(
			not STORY_CATALOG.obtener_historia(id).is_empty(),
			"No se puede recuperar la definición de " + id
		) and valido
		if STORY_CATALOG.es_coleccion_capitulos(historia):
			var capitulos: Array[Dictionary] = STORY_CATALOG.obtener_capitulos(id)
			valido = _comprobar(
				not capitulos.is_empty(),
				"La colección %s debe contener capítulos." % id
			) and valido
			continue
		var escena_inicio := str(historia.get("escena_inicio", ""))
		valido = _comprobar(
			not escena_inicio.is_empty() and ResourceLoader.exists(escena_inicio),
			"La historia %s no tiene una escena inicial válida." % id
		) and valido

	var estado_simulado := MockGameState.new()
	var errores_mock: Array[String] = STORY_CATALOG.validar_catalogo(estado_simulado)
	valido = _comprobar(
		not errores_mock.is_empty(),
		"El validador no detectó métodos de GameState inexistentes."
	) and valido
	valido = _comprobar(
		STORY_CATALOG.tiene_progreso({"metodo_tiene_progreso": "progreso_disponible"}, estado_simulado),
		"No se respeta el método de progreso declarado."
	) and valido
	valido = _comprobar(
		STORY_CATALOG.tiene_progreso({"flag_completada": "historia_lista"}, estado_simulado),
		"No se respeta el flag de finalización declarado."
	) and valido
	valido = _comprobar(
		not STORY_CATALOG.tiene_progreso({"flag_completada": "flag_inexistente"}, estado_simulado),
		"Un flag inexistente no debe marcar una historia como completada."
	) and valido

	var copia: Dictionary = STORY_CATALOG.obtener_historia("reserva_carmesi")
	copia["nombre"] = "Nombre alterado"
	valido = _comprobar(
		str(STORY_CATALOG.obtener_historia("reserva_carmesi").get("nombre", "")) != "Nombre alterado",
		"Modificar una definición obtenida alteró el catálogo original."
	) and valido

	var omnisia: Dictionary = STORY_CATALOG.obtener_historia("omnisia")
	valido = _comprobar(
		STORY_CATALOG.es_coleccion_capitulos(omnisia),
		"Omnisia debe existir como una colección dentro del catálogo compartido."
	) and valido
	var capitulos_omnisia: Array[Dictionary] = STORY_CATALOG.obtener_capitulos("omnisia")
	valido = _comprobar(
		capitulos_omnisia.size() == 1 and str(capitulos_omnisia[0].get("id", "")) == "barrio_inerte",
		"El primer capítulo de Omnisia debe estar definido una sola vez en el catálogo."
	) and valido
	var capitulo_omnisia: Dictionary = STORY_CATALOG.obtener_historia("barrio_inerte")
	valido = _comprobar(
		str(capitulo_omnisia.get("historia_padre", "")) == "omnisia"
		and str(capitulo_omnisia.get("escena_inicio", "")) == "res://scenes/world/main.tscn"
		and str(capitulo_omnisia.get("flag_inicio", "")) == "historia_iniciar_omnisia",
		"El capítulo debe iniciar Main con el jugador compartido y activar la entrada a Omnisia."
	) and valido

	var reserva: Dictionary = STORY_CATALOG.obtener_historia("reserva_carmesi")
	valido = _comprobar(
		str(reserva.get("metodo_tiene_progreso", "")) == "historia_reserva_tiene_progreso",
		"Reserva Carmesí perdió su comprobación de progreso independiente."
	) and valido
	valido = _comprobar(
		str(reserva.get("metodo_preparar_reanudacion", "")) == "preparar_historia_reserva_carmesi",
		"Reserva Carmesí perdió su preparación de reanudación."
	) and valido

	var flags_rollback := {"historia_bosque_iniciar": false, "otro_flag": "conservar"}
	STORY_HUB._restaurar_flag_inicio(flags_rollback, "historia_bosque_iniciar", true, false)
	valido = _comprobar(
		flags_rollback.get("historia_bosque_iniciar", true) == false,
		"Un fallo al abrir una historia debe restaurar el valor previo del flag."
	) and valido
	STORY_HUB._restaurar_flag_inicio(flags_rollback, "flag_temporal", false, null)
	valido = _comprobar(
		not flags_rollback.has("flag_temporal") and flags_rollback.get("otro_flag") == "conservar",
		"El rollback debe borrar solo el flag temporal creado por el intento fallido."
	) and valido

	var bosque: Dictionary = STORY_CATALOG.obtener_historia("bosque_que_escucha")
	valido = _comprobar(
		str(bosque.get("flag_inicio", "")) == "historia_bosque_iniciar",
		"El Bosque que Escucha perdió su flag de inicio."
	) and valido
	valido = _comprobar(
		str(bosque.get("flag_completada", "")) == "historia_bosque_completada",
		"El Bosque que Escucha perdió su flag de finalización."
	) and valido

	var hub_code := FileAccess.get_file_as_string("res://scripts/ui/story/story_hub.gd")
	var contiene_rutas_especificas := (
		hub_code.contains("match id:")
		or hub_code.contains('"reserva_carmesi":')
		or hub_code.contains('"bosque_que_escucha":')
	)
	valido = _comprobar(
		not contiene_rutas_especificas,
		"StoryHub volvió a incorporar rutas específicas por historia."
	) and valido

	if valido:
		print("StoryCatalogContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("StoryCatalogContract: FAIL: " + mensaje)
	return condicion
