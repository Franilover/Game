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

	# Una iniciativa de seguimiento debe recuperar el progreso de su misión,
	# no un acontecimiento más importante pero ajeno al encargo.
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "evento_social",
		"evento": "invasion_refugio",
		"evento_id": "invasion:001",
		"importancia": 5.0,
		"contexto": {"asunto": "Tuve que refugiarme."}
	})
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "evento_social",
		"evento": "mision_avance_importante",
		"evento_id": "mision:001:avance",
		"mision_id": "mision_001",
		"importancia": 3.4,
		"contexto": {"mision_id": "mision_001", "asunto": "Has reunido mineral."}
	})
	relaciones.registrar_recuerdo("npc_bruna", {
		"tipo": "evento_social",
		"evento": "mision_objetivo_completado",
		"evento_id": "mision:002:objetivo",
		"mision_id": "mision_002",
		"importancia": 3.7,
		"contexto": {"mision_id": "mision_002", "asunto": "Has reparado el molino."}
	})
	var recuerdo_mision := relaciones.obtener_recuerdo_pendiente_mision("npc_bruna", "mision_001")
	if str(recuerdo_mision.get("evento", "")) != "mision_avance_importante":
		errores.append("El seguimiento debe recuperar el avance de la misión indicada.")
	if str(recuerdo_mision.get("mision_id", "")) != "mision_001":
		errores.append("La memoria recuperada debe pertenecer al encargo que se está siguiendo.")
	var recuerdo_otra_mision := relaciones.obtener_recuerdo_pendiente_mision("npc_bruna", "mision_002")
	if str(recuerdo_otra_mision.get("evento", "")) != "mision_objetivo_completado":
		errores.append("Los hitos de otras misiones deben permanecer separados.")
	if not relaciones.obtener_recuerdo_pendiente_mision("npc_bruna", "mision_inexistente").is_empty():
		errores.append("No debe mezclarse memoria de una misión distinta.")
	var uid_mision := str(recuerdo_mision.get("recuerdo_uid", ""))
	if not relaciones.marcar_recuerdo_mencionado(
		"npc_bruna",
		int(recuerdo_mision.get("_indice_recuerdo", -1)),
		uid_mision
	):
		errores.append("La memoria de seguimiento debe poder consumirse después de mostrarse.")
	if not relaciones.obtener_recuerdo_pendiente_mision("npc_bruna", "mision_001").is_empty():
		errores.append("Un avance ya mencionado no debe repetirse en el siguiente seguimiento.")

	# El encuentro ambiental puede recuperar el siguiente hito de misión sin
	# conocer previamente su ID, pero nunca consume recuerdos ajenos.
	var recuerdo_ambiental := relaciones.obtener_recuerdo_pendiente_mision("npc_bruna")
	if str(recuerdo_ambiental.get("mision_id", "")) != "mision_002":
		errores.append("La reacción ambiental debe encontrar un hito de misión aún pendiente.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSocialContinuity: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSocialContinuity: PASS")
	relaciones.free()
	estado.free()
	get_tree().quit(0)
