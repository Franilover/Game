extends Node

const NPCConversationSystemScript = preload("res://scripts/world/npc/npc_conversation_system.gd")
const RelationshipSystemScript = preload("res://scripts/gameplay/social/relationship_system.gd")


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

	var conversacion_compartida := NPCConversationSystemScript.crear_texto_recuerdo_conversacion_ambiental({
		"evento": "tema_conversacion_npc",
		"nombre_otro": "Bruna",
		"tema": "las reparaciones del puente"
	})
	if not conversacion_compartida.contains("Bruna") or not conversacion_compartida.contains("las reparaciones del puente"):
		errores.append("El recuerdo compartido debe identificar a la persona y el tema real.")
	var conversacion_incompleta := NPCConversationSystemScript.crear_texto_recuerdo_conversacion_ambiental({
		"evento": "tema_conversacion_npc",
		"nombre_otro": "Bruna"
	})
	if not conversacion_incompleta.is_empty():
		errores.append("No debe inventarse el tema de una conversación sin datos.")

	var recuerdos := [
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "tema antiguo", "momento": "2026-12-01T10:00:00Z"},
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "tema reciente", "momento": "2026-12-02T10:00:00Z"}
	]
	var tema_reciente := RelationshipSystemScript.seleccionar_ultimo_tema_conversacion(recuerdos, "npc_b")
	if str(tema_reciente.get("tema", "")) != "tema reciente" or int(tema_reciente.get("_indice_recuerdo", -1)) != 1:
		errores.append("La memoria compartida debe conservar el índice del recuerdo más reciente.")

	var rumor_publico := {
		"clave": "evento:feria",
		"tema": "feria",
		"tipo": "noticia",
		"titulo": "La feria",
		"detalle": "La feria llegará a Torres.",
		"compartible": true,
		"privacidad": "publico"
	}
	var rumor_seleccionado := RelationshipSystemScript.seleccionar_conocimiento_contextual(
		[rumor_publico],
		[],
		"feria"
	)
	if str(rumor_seleccionado.get("clave", "")) != "evento:feria":
		errores.append("Debe seleccionar un dato público relacionado con el tema exacto.")
	var tema_distinto := RelationshipSystemScript.seleccionar_conocimiento_contextual(
		[rumor_publico],
		[],
		"forja"
	)
	if not tema_distinto.is_empty():
		errores.append("No debe transmitir información ajena al tema de la conversación.")
	var ya_conocido := RelationshipSystemScript.seleccionar_conocimiento_contextual(
		[rumor_publico],
		[{"clave": "evento:feria"}],
		"feria"
	)
	if not ya_conocido.is_empty():
		errores.append("No debe retransmitir un dato que el destinatario ya conoce.")
	var confidencial := rumor_publico.duplicate(true)
	confidencial["privacidad"] = "confidencial"
	if not RelationshipSystemScript.seleccionar_conocimiento_contextual([confidencial], [], "feria").is_empty():
		errores.append("La información confidencial no debe propagarse como rumor.")
	var no_compartible := rumor_publico.duplicate(true)
	no_compartible["compartible"] = false
	if not RelationshipSystemScript.seleccionar_conocimiento_contextual([no_compartible], [], "feria").is_empty():
		errores.append("La información marcada como no compartible debe permanecer privada.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueMissionAmbientReaction: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueMissionAmbientReaction: PASS")
	get_tree().quit(0)
