extends Node

const NPCConversationSystemScript = preload("res://scripts/world/npc/npc_conversation_system.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var avance := NPCConversationSystemScript.crear_texto_recuerdo_mision_ambiental({
		"evento": "mision_avance_importante",
		"mision_nombre": "Reunir materiales",
		"contexto": {"mision_nombre": "Reunir materiales", "progreso": 2, "requerido": 4}
	})
	if not avance.contains("Reunir materiales") or not avance.contains("avanzado"):
		errores.append("El avance importante debe producir una frase ambiental clara.")

	var objetivo := NPCConversationSystemScript.crear_texto_recuerdo_mision_ambiental({
		"evento": "mision_objetivo_completado",
		"contexto": {"objetivo_nombre": "Reparar el molino"}
	})
	if not objetivo.contains("Reparar el molino") or not objetivo.contains("resolviste"):
		errores.append("El objetivo completado debe mencionar el hito concreto.")

	var desconocido := NPCConversationSystemScript.crear_texto_recuerdo_mision_ambiental({
		"evento": "invasion_refugio",
		"contexto": {"asunto": "Tuve que refugiarme."}
	})
	if not desconocido.is_empty():
		errores.append("Los recuerdos que no son de progreso de misión no deben convertirse en saludos ambientales.")

	var sin_nombre := NPCConversationSystemScript.crear_texto_recuerdo_mision_ambiental({
		"evento": "mision_objetivo_completado",
		"contexto": {}
	})
	if not sin_nombre.is_empty():
		errores.append("No debe inventarse el nombre de un objetivo ausente.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueMissionAmbientReaction: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueMissionAmbientReaction: PASS")
	get_tree().quit(0)
