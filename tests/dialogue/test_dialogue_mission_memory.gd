extends Node

const MissionMemoryServiceScript = preload("res://scripts/gameplay/dialogue/dialogue_mission_memory_service.gd")


class FakeMissionManager:
	extends Node
	signal mision_aceptada(mision: Dictionary)
	signal mision_rechazada(mision: Dictionary)
	signal mision_completada(mision: Dictionary)
	signal progreso_actualizado(mision_id: String, objetivo_id: String, progreso: int, requerido: int)
	var estados: Dictionary = {}

	func obtener_estado_mision(mision_id: String) -> Dictionary:
		var estado: Variant = estados.get(mision_id, {})
		return (estado as Dictionary).duplicate(true) if estado is Dictionary else {}


class FakeRelationshipSystem:
	extends RefCounted
	var recuerdos: Dictionary = {}

	func obtener_recuerdos(personaje_id: String) -> Array:
		var valor: Variant = recuerdos.get(personaje_id, [])
		return (valor as Array).duplicate(true) if valor is Array else []

	func registrar_recuerdo(personaje_id: String, recuerdo: Dictionary) -> void:
		var lista := obtener_recuerdos(personaje_id)
		lista.append(recuerdo.duplicate(true))
		recuerdos[personaje_id] = lista

	func marcar_recuerdo_mencionado(personaje_id: String, indice: int, uid: String = "") -> bool:
		var lista := obtener_recuerdos(personaje_id)
		if indice < 0 or indice >= lista.size() or not lista[indice] is Dictionary:
			return false
		var recuerdo := lista[indice] as Dictionary
		if not uid.is_empty() and str(recuerdo.get("recuerdo_uid", "")) != uid:
			return false
		recuerdo["mencionado_en_dialogo"] = true
		lista[indice] = recuerdo
		recuerdos[personaje_id] = lista
		return true


func _ready() -> void:
	var errores: Array[String] = []
	var manager := FakeMissionManager.new()
	var relaciones := FakeRelationshipSystem.new()
	var servicio := MissionMemoryServiceScript.new() as DialogueMissionMemoryService
	servicio.configurar(manager, relaciones)

	var mision := {
		"id": "mission_001",
		"nombre": "Reparar el molino",
		"npc_origen_personaje_game_id": "npc_bruna"
	}
	manager.mision_aceptada.emit(mision)
	var recuerdos := relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 1:
		errores.append("Aceptar una misión debe crear un recuerdo en el NPC que la encargó.")
	else:
		var recuerdo: Dictionary = recuerdos[0]
		if str(recuerdo.get("evento", "")) != "mision_aceptada":
			errores.append("El recuerdo debe identificar la aceptación.")
		if not str((recuerdo.get("contexto", {}) as Dictionary).get("asunto", "")).contains("Reparar el molino"):
			errores.append("El recuerdo debe conservar el nombre del encargo.")

	# Una señal repetida no debe duplicar el mismo acontecimiento.
	manager.mision_aceptada.emit(mision)
	if relaciones.obtener_recuerdos("npc_bruna").size() != 1:
		errores.append("La aceptación repetida debe ser idempotente.")

	var rechazada := mision.duplicate(true)
	manager.mision_rechazada.emit(rechazada)
	var completada := mision.duplicate(true)
	manager.mision_completada.emit(completada)
	recuerdos = relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 3:
		errores.append("Aceptar, rechazar y completar deben quedar como tres hitos distintos.")
	else:
		var eventos: Array[String] = []
		for recuerdo_variant in recuerdos:
			if recuerdo_variant is Dictionary:
				eventos.append(str((recuerdo_variant as Dictionary).get("evento", "")))
		for esperado in ["mision_aceptada", "mision_rechazada", "mision_completada"]:
			if esperado not in eventos:
				errores.append("Falta registrar el hito de misión: " + esperado)

	# El progreso solo genera recuerdos en hitos significativos, no en cada unidad.
	manager.estados["mission_002"] = {
		"id": "mission_002",
		"nombre": "Reunir materiales",
		"estado": "activa",
		"npc_origen_personaje_game_id": "npc_bruna",
		"objetivos": [
			{"id": "obj_materiales", "descripcion": "Reunir mineral", "cantidad_requerida": 4, "progreso": 2},
			{"id": "obj_entrega", "descripcion": "Entregar el material", "cantidad_requerida": 1, "progreso": 0}
		]
	}
	manager.progreso_actualizado.emit("mission_002", "obj_materiales", 1, 4)
	if relaciones.obtener_recuerdos("npc_bruna").size() != 3:
		errores.append("El progreso ordinario no debe generar un recuerdo prematuro.")

	manager.progreso_actualizado.emit("mission_002", "obj_materiales", 2, 4)
	recuerdos = relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 4:
		errores.append("Al alcanzar la mitad del objetivo debe registrarse un avance significativo.")
	else:
		var avance: Dictionary = recuerdos[3]
		if str(avance.get("evento", "")) != "mision_avance_importante":
			errores.append("El hito intermedio debe identificarse como avance importante.")
		if not str((avance.get("contexto", {}) as Dictionary).get("asunto", "")).contains("Reunir mineral"):
			errores.append("El recuerdo de avance debe describir el objetivo concreto.")

	manager.progreso_actualizado.emit("mission_002", "obj_materiales", 2, 4)
	if relaciones.obtener_recuerdos("npc_bruna").size() != 4:
		errores.append("El mismo umbral de progreso no debe generar recuerdos duplicados.")

	manager.estados["mission_002"]["objetivos"][0]["progreso"] = 4
	manager.progreso_actualizado.emit("mission_002", "obj_materiales", 4, 4)
	recuerdos = relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 5:
		errores.append("Completar un objetivo intermedio debe crear un recuerdo distinto del avance parcial.")
	else:
		if str(recuerdos[4].get("evento", "")) != "mision_objetivo_completado":
			errores.append("El cierre de un objetivo debe quedar identificado.")
		if not bool(recuerdos[3].get("mencionado_en_dialogo", false)):
			errores.append("El recuerdo de avance parcial debe quedar cerrado al completar ese objetivo.")

	# El último objetivo completa la misión: no debe crear un recuerdo de objetivo
	# además del recuerdo de misión completada.
	manager.estados["mission_002"]["objetivos"][1]["progreso"] = 1
	manager.progreso_actualizado.emit("mission_002", "obj_entrega", 1, 1)
	if relaciones.obtener_recuerdos("npc_bruna").size() != 5:
		errores.append("El último objetivo no debe duplicar el recuerdo de finalización de misión.")

	manager.mision_completada.emit({
		"id": "mission_002",
		"nombre": "Reunir materiales",
		"npc_origen_personaje_game_id": "npc_bruna"
	})
	recuerdos = relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 6:
		errores.append("La finalización global debe quedar registrada después del progreso.")
	elif not bool(recuerdos[4].get("mencionado_en_dialogo", false)):
		errores.append("La finalización global debe cerrar los recuerdos de objetivos anteriores.")

	# Sin NPC de origen no se debe adjudicar el recuerdo a ningún personaje.
	var sin_origen := {"id": "mission_002", "nombre": "Otro encargo"}
	if servicio.registrar_resultado(relaciones, sin_origen, "mision_aceptada"):
		errores.append("Una misión sin NPC de origen no debe crear recuerdos.")

	var otro_npc := relaciones.obtener_recuerdos("npc_elian")
	if not otro_npc.is_empty():
		errores.append("Los NPC ajenos al encargo no deben recibir recuerdos.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueMissionMemory: FAIL: " + error)
		manager.free()
		get_tree().quit(1)
		return
	print("DialogueMissionMemory: PASS")
	manager.free()
	get_tree().quit(0)
