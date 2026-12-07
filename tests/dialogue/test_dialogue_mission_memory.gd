extends Node

const MissionMemoryServiceScript = preload("res://scripts/gameplay/dialogue/dialogue_mission_memory_service.gd")


class FakeMissionManager:
	extends Node
	signal mision_aceptada(mision: Dictionary)
	signal mision_rechazada(mision: Dictionary)
	signal mision_completada(mision: Dictionary)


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
