extends Node

const ServiceScript = preload("res://scripts/gameplay/dialogue/dialogue_social_service.gd")


class FakeRelationships:
	extends RefCounted
	var recuerdos: Array[Dictionary] = []
	var eventos: Array[Dictionary] = []
	var orden: Array[String] = []

	func registrar_recuerdo(personaje_id: String, recuerdo: Dictionary) -> void:
		recuerdos.append({"personaje_id": personaje_id, "recuerdo": recuerdo.duplicate(true)})
		orden.append("recuerdo")

	func registrar_evento_social(
		personaje_id: String, evento: String, evento_id: String, contexto: Dictionary
	) -> Dictionary:
		eventos.append({
			"personaje_id": personaje_id,
			"evento": evento,
			"evento_id": evento_id,
			"contexto": contexto.duplicate(true)
		})
		orden.append("evento")
		return {"registrado": true}

	func obtener_contexto_temporal() -> Dictionary:
		return {"calendario_cargado": true, "anio": 3, "dia": 12}


func _ready() -> void:
	var errores: Array[String] = []
	var servicio := ServiceScript.new()
	var relaciones := FakeRelationships.new()

	var evento_id := servicio.registrar_interaccion(
		relaciones,
		"npc_bruna",
		{
			"origen": "menu_social",
			"evento": "apoyar",
			"clave": "apoyo_forja",
			"titulo": "Su trabajo",
			"frase_jugador": "Me alegra verte trabajar.",
			"respuesta_npc": "Gracias por interesarte.",
			"importancia": 2.0,
			"contexto": {
				"continuidad_dialogo": {
					"personaje_id": "npc_bruna",
					"resumen": {
						"cantidad_total": 2,
						"interacciones": [{"turno": 2, "clave": "apoyo_forja"}]
					},
					"rutina": {"actividad": "forjar", "ubicacion": "forja"}
				}
			}
		}
	)
	if relaciones.recuerdos.size() != 1:
		errores.append("Una conversación con clave debe registrar un recuerdo.")
	else:
		var recuerdo: Dictionary = relaciones.recuerdos[0].get("recuerdo", {})
		if str(recuerdo.get("clave", "")) != "apoyo_forja":
			errores.append("El recuerdo debe conservar la clave narrativa.")
		if str(recuerdo.get("respuesta_npc", "")) != "Gracias por interesarte.":
			errores.append("El recuerdo debe conservar la respuesta del NPC.")
		var continuidad_variant: Variant = recuerdo.get("contexto_conversacion", {})
		if not continuidad_variant is Dictionary:
			errores.append("El recuerdo debe persistir el resumen de la conversación.")
		else:
			var resumen_variant: Variant = (continuidad_variant as Dictionary).get("resumen", {})
			if not resumen_variant is Dictionary or int((resumen_variant as Dictionary).get("cantidad_total", 0)) != 2:
				errores.append("La memoria debe conservar el total de turnos de la conversación.")
	if relaciones.eventos.size() != 1:
		errores.append("Una acción social debe registrar un evento.")
	else:
		var evento: Dictionary = relaciones.eventos[0]
		if str(evento.get("evento_id", "")) != evento_id or not evento_id.contains("mundo:3:12"):
			errores.append("El identificador debe usar el calendario del mundo.")
		var contexto: Dictionary = evento.get("contexto", {})
		if str(contexto.get("origen", "")) != "menu_social":
			errores.append("El contexto debe conservar el origen del menú social.")
		var continuidad_evento: Variant = contexto.get("continuidad_dialogo", {})
		if not continuidad_evento is Dictionary or not (continuidad_evento as Dictionary).has("rutina"):
			errores.append("El evento debe conservar el contexto de rutina del encuentro.")

	if relaciones.orden != ["recuerdo", "evento"]:
		errores.append("El menú social debe mantener primero el recuerdo y luego el evento.")

	servicio.registrar_interaccion(
		relaciones,
		"npc_bruna",
		{
			"origen": "respuesta_dialogo",
			"evento": "mentir",
			"clave": "respuesta_mentira",
			"titulo": "Una respuesta",
			"frase_jugador": "No fue así.",
			"respuesta_npc": "Me has mentido.",
			"importancia": 1.0,
			"contexto": {
				"continuidad_dialogo": {
					"resumen": {"cantidad_total": 1, "interacciones": [{"turno": 1}]}
				}
			}
		}
	)
	if relaciones.orden.slice(2) != ["evento", "recuerdo"]:
		errores.append("Las respuestas normales deben mantener primero el evento y luego el recuerdo.")

	servicio.registrar_interaccion(
		relaciones,
		"npc_bruna",
		{
			"origen": "respuesta_dialogo",
			"clave": "despedida",
			"titulo": "Despedirse",
			"frase_jugador": "Hasta luego.",
			"respuesta_npc": "Nos vemos.",
			"importancia": 1.0,
			"despedida": true
		}
	)
	if relaciones.recuerdos.size() != 2:
		errores.append("Una despedida no debe crear un recuerdo temático.")
	if relaciones.eventos.size() != 2:
		errores.append("Una respuesta sin evento no debe registrar un acontecimiento.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSocialService: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSocialService: PASS")
	get_tree().quit(0)
