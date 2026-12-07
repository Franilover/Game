extends Node

const MissionManagerScript = preload("res://scripts/gameplay/missions/mission_manager.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var manager := MissionManagerScript.new() as MissionManagerService
	var mision := {
		"id": "mission_contract_001",
		"clave": "reparar_molino",
		"nombre": "Reparar el molino",
		"objetivos": []
	}
	manager._misiones.append(mision)
	manager._misiones_por_id["mission_contract_001"] = mision
	manager._estado["mission_contract_001"] = "disponible"

	manager.registrar_origen_mision("reparar_molino", "npc_bruna")
	if not manager.rechazar_mision("reparar_molino", "npc_bruna"):
		errores.append("Un rechazo explícito de una misión disponible debe aceptarse.")
	var estado := manager.obtener_estado_mision("mission_contract_001")
	if str(estado.get("estado", "")) != "rechazada":
		errores.append("El rechazo debe persistir como estado y evitar una nueva oferta automática.")
	if str(estado.get("npc_origen_personaje_game_id", "")) != "npc_bruna":
		errores.append("El estado rechazado debe conservar el NPC que presentó la misión.")
	if manager.rechazar_mision("reparar_molino", "npc_bruna"):
		errores.append("Un mismo rechazo no debe registrarse repetidamente.")

	var guardado := manager.serializar_estado_partida()
	var restaurado := MissionManagerScript.new() as MissionManagerService
	restaurado._misiones.append(mision)
	restaurado._misiones_por_id["mission_contract_001"] = mision
	restaurado.cargar_estado_partida(guardado)
	var estado_restaurado := restaurado.obtener_estado_mision("mission_contract_001")
	if str(estado_restaurado.get("estado", "")) != "rechazada":
		errores.append("El rechazo debe sobrevivir a guardar y cargar la partida.")
	if str(estado_restaurado.get("npc_origen_personaje_game_id", "")) != "npc_bruna":
		errores.append("El origen de la misión rechazada debe sobrevivir al guardado.")

	# Una reaceptación explícita sigue siendo posible desde contenido posterior.
	if not restaurado.aceptar_mision("reparar_molino", "npc_bruna"):
		errores.append("Una decisión posterior explícita debe permitir reaceptar la misión.")

	manager.free()
	restaurado.free()
	if not errores.is_empty():
		for error in errores:
			push_error("MissionOriginMemory: FAIL: " + error)
		get_tree().quit(1)
		return
	print("MissionOriginMemory: PASS")
	get_tree().quit(0)
