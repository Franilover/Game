extends Node

const StoreScript = preload("res://scripts/gameplay/dialogue/dialogue_research_memory_store.gd")


class FakeGameState:
	extends RefCounted
	var progreso: Dictionary = {"misiones": {"activas": ["mision_1"]}}
	var guardados := 0

	func obtener_conversaciones_npc() -> Dictionary:
		return progreso.duplicate(true)

	func guardar_conversaciones_npc(nuevo_progreso: Dictionary) -> void:
		progreso = nuevo_progreso.duplicate(true)
		guardados += 1


func _ready() -> void:
	var store := StoreScript.new()
	var game_state := FakeGameState.new()
	var errores: Array[String] = []
	var contexto := {"rutina": {"actividad": "forjar", "ubicacion": "forja"}}

	if not store.registrar_consulta(
		game_state, "npc_bruna", "mineral_cobre", "Mineral de cobre",
		"Es un mineral resistente.", contexto
	):
		errores.append("Debe guardar una consulta válida.")
	contexto["rutina"]["ubicacion"] = "plaza"
	if not store.tiene_consulta(game_state, "npc_bruna", "mineral_cobre"):
		errores.append("Debe reconocer una consulta previamente registrada.")
	if store.tiene_consulta(game_state, "npc_bruna", "objeto_inexistente"):
		errores.append("No debe reconocer objetos que nunca se consultaron.")
	var consulta_completa := store.obtener_consulta(game_state, "npc_bruna", "mineral_cobre")
	if str(consulta_completa.get("contexto_conversacion", {}).get("rutina", {}).get("ubicacion", "")) != "forja":
		errores.append("La consulta recuperada debe incluir el contexto original del encuentro.")
	var respuesta := store.obtener_respuesta_previa(game_state, "npc_bruna", "mineral_cobre")
	if respuesta != "Es un mineral resistente.":
		errores.append("Debe recuperar la respuesta previamente registrada.")
	var consultas: Dictionary = game_state.progreso.get("consultas_investigacion", {})
	var por_bruna: Dictionary = consultas.get("npc_bruna", {})
	var memoria: Dictionary = por_bruna.get("mineral_cobre", {})
	var contexto_guardado: Dictionary = memoria.get("contexto_conversacion", {})
	if str(contexto_guardado.get("rutina", {}).get("ubicacion", "")) != "forja":
		errores.append("La memoria debe aislar el contexto del encuentro de cambios posteriores.")

	for indice in range(StoreScript.MAX_CONSULTAS_POR_PERSONAJE - 1):
		var id := "objeto_%02d" % indice
		if not store.registrar_consulta(
			game_state, "npc_bruna", id, id, "Respuesta " + id, {}
		):
			errores.append("Debe aceptar consultas sucesivas dentro del límite.")
			break

	if not store.registrar_consulta(
		game_state, "npc_bruna", "mineral_cobre", "Mineral de cobre",
		"Respuesta revisada.", {"rutina": {"ubicacion": "plaza"}}
	):
		errores.append("Actualizar una consulta debe refrescar su antigüedad.")

	for indice in range(StoreScript.MAX_CONSULTAS_POR_PERSONAJE - 1, StoreScript.MAX_CONSULTAS_POR_PERSONAJE + 4):
		var id := "objeto_%02d" % indice
		if not store.registrar_consulta(
			game_state, "npc_bruna", id, id, "Respuesta " + id, {}
		):
			errores.append("Debe aceptar consultas sucesivas dentro del límite.")
			break
	consultas = game_state.progreso.get("consultas_investigacion", {})
	por_bruna = consultas.get("npc_bruna", {})
	if por_bruna.size() != StoreScript.MAX_CONSULTAS_POR_PERSONAJE:
		errores.append("El historial por personaje debe permanecer acotado a 40 objetos.")
	if not por_bruna.has("mineral_cobre") or por_bruna.has("objeto_00"):
		errores.append("Actualizar una consulta debe conservarla y expulsar la más antigua.")
	if not por_bruna.has("objeto_43"):
		errores.append("La consulta más reciente debe conservarse.")

	if store.obtener_respuesta_previa(game_state, "npc_bruna", "no_existe") != "":
		errores.append("Una consulta inexistente no debe producir una respuesta previa.")
	if store.registrar_consulta(game_state, "", "item", "Item", "Respuesta", {}):
		errores.append("No debe guardar consultas sin personaje.")
	if store.registrar_consulta(game_state, "npc_bruna", "", "Item", "Respuesta", {}):
		errores.append("No debe guardar consultas sin objeto.")
	if game_state.guardados != StoreScript.MAX_CONSULTAS_POR_PERSONAJE + 6:
		errores.append("Solo deben persistirse las escrituras válidas.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueResearchMemoryStore: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueResearchMemoryStore: PASS")
	get_tree().quit(0)
