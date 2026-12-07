extends Node

const ResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_social_policy_resolver.gd")


func _ready() -> void:
	var resolver := ResolverScript.new()
	var recuerdos := [
		{"tipo": "tema_conversacion", "clave": "familia", "veces_conversado": 2}
	]
	var relacion := {"amistad": 40.0, "confianza": 30.0, "respeto": 20.0, "afecto": 10.0}
	var errores: Array[String] = []

	var tema_base := {"clave": "trabajo", "amistad_min": 30.0, "confianza_max": 40.0}
	if not resolver.cumple_requisitos_tema(tema_base, relacion, recuerdos, "bruna"):
		errores.append("Los límites sociales generales deben permitir una relación dentro del rango.")

	var tema_bloqueado := {"clave": "amistad", "amistad_min": 50.0}
	if resolver.cumple_requisitos_tema(tema_bloqueado, relacion, recuerdos, "bruna"):
		errores.append("Un mínimo social no cumplido debe bloquear el tema.")

	var tema_mara := {"clave": "historia_personal"}
	if resolver.cumple_requisitos_tema(tema_mara, relacion, recuerdos, "mara"):
		errores.append("Mara debe reservar su pasado hasta alcanzar 35 de confianza.")
	var tema_ivo := {"clave": "cansancio"}
	var relacion_ivo := relacion.duplicate(true)
	relacion_ivo["confianza"] = 20.0
	if resolver.cumple_requisitos_tema(tema_ivo, relacion_ivo, recuerdos, "ivo"):
		errores.append("Ivo debe reservar su cansancio hasta alcanzar 25 de confianza.")

	var tema_recuerdo := {"clave": "confidencia", "requiere_tema": "familia"}
	if not resolver.cumple_requisitos_tema(tema_recuerdo, relacion, recuerdos, "bruna"):
		errores.append("Un tema previo recordado debe satisfacer requiere_tema.")
	var tema_sin_recuerdo := {"clave": "confidencia", "requiere_tema": "pasado"}
	if resolver.cumple_requisitos_tema(tema_sin_recuerdo, relacion, recuerdos, "bruna"):
		errores.append("Un tema no conversado no debe satisfacer requiere_tema.")

	var tema_variantes := {
		"respuesta": "Respuesta inicial",
		"respuestas_repetidas": ["Repetición A", "Repetición B"],
		"variantes_actitud": [
			{"prioridad": 1, "requisito_social": {"confianza_min": 20.0}, "respuesta": "Respuesta cercana", "respuestas_repetidas": ["Cercana A", "Cercana B"]},
			{"prioridad": 3, "requisito_social": {"confianza_min": 25.0}, "respuesta": "Respuesta de confianza", "respuestas_repetidas": ["Confianza A", "Confianza B"]}
		]
	}
	if resolver.obtener_respuesta(tema_variantes, "nuevo", [], relacion) != "Respuesta de confianza":
		errores.append("Debe elegirse la variante social válida de mayor prioridad en la primera conversación.")
	if resolver.obtener_respuesta(tema_variantes, "familia", recuerdos, relacion) != "Confianza B":
		errores.append("Las respuestas repetidas deben rotar desde la variante social seleccionada.")
	if resolver.obtener_respuesta({"respuesta": "Base", "respuesta_repetida": "Otra"}, "familia", recuerdos, relacion) != "Otra":
		errores.append("Debe conservarse el formato singular respuesta_repetida.")

	if resolver.obtener_importancia({"importancia": 8.0}) != 5.0:
		errores.append("La importancia explícita debe limitarse al rango 1–5.")
	if resolver.obtener_importancia({"requisito_social": {"amistad_min": 20.0}}) != 3.0:
		errores.append("Los temas con requisitos sociales deben recibir importancia media.")
	if resolver.obtener_importancia({"clave": "cotidiano"}) != 1.0:
		errores.append("Los temas sin requisitos deben conservar importancia baja.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSocialPolicyResolver: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSocialPolicyResolver: PASS")
	get_tree().quit(0)
