extends Node

const RelationshipSystemScript = preload("res://scripts/gameplay/social/relationship_system.gd")


class FakeGameState:
	extends Node
	var recuerdos: Dictionary = {}

	func obtener_recuerdos_sociales_npc(personaje_id: String) -> Array:
		var valor: Variant = recuerdos.get(personaje_id, [])
		return (valor as Array).duplicate(true) if valor is Array else []

	func guardar_recuerdos_sociales_npc(personaje_id: String, nuevos: Array) -> void:
		recuerdos[personaje_id] = nuevos.duplicate(true)


func _ready() -> void:
	var errores: Array[String] = []
	var estado := FakeGameState.new()
	var relaciones := RelationshipSystemScript.new() as RelationshipSystemService
	relaciones._game_state = estado

	# Una conversación cotidiana (importancia 1) debe poder retomarse.
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "tema_conversacion",
		"clave": "trabajo_forja",
		"titulo": "Su trabajo",
		"frase_jugador": "¿Cómo va el trabajo?",
		"respuesta_npc": "Estoy terminando una herramienta.",
		"importancia": 1.0,
		"momento": "2026-12-06T20:00:00"
	})
	var pendiente := relaciones.obtener_recuerdo_pendiente_mencionar("npc_bruna")
	if str(pendiente.get("clave", "")) != "trabajo_forja":
		errores.append("Un tema cotidiano debe quedar disponible para retomarse.")

	var uid := str(pendiente.get("recuerdo_uid", ""))
	var indice := int(pendiente.get("_indice_recuerdo", -1))
	if uid.is_empty() or not relaciones.marcar_recuerdo_mencionado("npc_bruna", indice, uid):
		errores.append("El recuerdo recuperado debe poder marcarse como mencionado.")
	if not relaciones.obtener_recuerdo_pendiente_mencionar("npc_bruna").is_empty():
		errores.append("Un recuerdo ya mencionado no debe repetirse en el siguiente encuentro.")

	# Volver a conversar sobre el mismo asunto actualiza la memoria estable y
	# vuelve a habilitar una mención futura, sin crear un duplicado.
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "tema_conversacion",
		"clave": "trabajo_forja",
		"titulo": "Su trabajo",
		"frase_jugador": "¿Pudiste terminar la herramienta?",
		"respuesta_npc": "Sí, ya quedó lista.",
		"importancia": 1.0,
		"momento": "2026-12-07T09:00:00"
	})
	var recuerdos: Array = relaciones.obtener_recuerdos("npc_bruna")
	if recuerdos.size() != 1:
		errores.append("Un tema recurrente debe actualizar el recuerdo existente, no duplicarlo.")
	else:
		var actualizado: Dictionary = recuerdos[0]
		if int(actualizado.get("veces_conversado", 0)) != 2:
			errores.append("El tema debe incrementar su contador de conversaciones.")
		if bool(actualizado.get("mencionado_en_dialogo", true)):
			errores.append("Una nueva conversación debe volver a habilitar el recuerdo.")
		if str(actualizado.get("respuesta_npc", "")) != "Sí, ya quedó lista.":
			errores.append("El recuerdo debe conservar la respuesta más reciente.")
	var siguiente := relaciones.obtener_recuerdo_pendiente_mencionar("npc_bruna")
	if str(siguiente.get("clave", "")) != "trabajo_forja":
		errores.append("El tema actualizado debe poder retomarse en otro encuentro.")

	# Los acontecimientos de mayor importancia siguen teniendo prioridad
	# sobre un tema cotidiano.
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "evento_social",
		"evento": "promesa_cumplida",
		"evento_id": "promesa:001",
		"importancia": 4.0,
		"momento": "2026-12-07T10:00:00"
	})
	var prioritario := relaciones.obtener_recuerdo_pendiente_mencionar("npc_bruna")
	if str(prioritario.get("evento", "")) != "promesa_cumplida":
		errores.append("Los acontecimientos importantes deben conservar prioridad sobre temas cotidianos.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSocialContinuity: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSocialContinuity: PASS")
	relaciones.free()
	estado.free()
	get_tree().quit(0)
