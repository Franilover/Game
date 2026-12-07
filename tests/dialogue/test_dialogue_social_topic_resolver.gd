extends Node

const ResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_social_topic_resolver.gd")


class FakeRelationships:
	extends RefCounted
	var preparar_llamadas: int = 0
	var desbloqueado: bool = true
	var consultas_hito: int = 0

	func obtener_relacion(_personaje_id: String) -> Dictionary:
		return {"amistad": 42.0, "confianza": 38.0}

	func obtener_recuerdos(_personaje_id: String) -> Array:
		return [{"tipo": "tema_conversacion", "clave": "familia", "veces_conversado": 2}]

	func preparar_hitos_preguntas(_personaje_id: String, _temas: Array) -> void:
		preparar_llamadas += 1

	func esta_hito_pregunta_desbloqueado(_personaje_id: String, _tema: Dictionary) -> bool:
		consultas_hito += 1
		return desbloqueado


func _ready() -> void:
	var errores: Array[String] = []
	var resolver := ResolverScript.new()
	var relaciones := FakeRelationships.new()
	var nuevo_tema := {
		"clave": "trabajo_forja",
		"texto": "Su trabajo",
		"jugador": "¿Cómo va la forja?",
		"respuesta": "Bien, gracias.",
		"evento": "interesarse",
		"importancia": 2.0,
		"acciones": [{"tipo": "evento_social", "evento": "apoyar"}]
	}
	var datos_nuevos := {
		"contenido_narrativo": {"temas": {"preguntas": [nuevo_tema], "hablar": []}},
		"temas_conversacion": [{"tipo": "preguntar", "clave": "legacy", "texto": "No usar", "jugador": "¿?", "respuesta": "No."}]
	}
	var nuevas := resolver.construir_opciones(
		"preguntar", "npc_bruna", datos_nuevos, relaciones,
		Callable(self, "_cumple"), Callable(self, "_respuesta"), Callable(self, "_importancia")
	)
	if nuevas.size() != 1 or str(nuevas[0].get("clave", "")) != "trabajo_forja":
		errores.append("La estructura narrativa nueva debe prevalecer sobre el formato antiguo.")
	elif (nuevas[0].get("acciones", []) as Array).size() != 1:
		errores.append("Las acciones del tema deben copiarse a la opción.")
	if relaciones.preparar_llamadas != 1:
		errores.append("Las preguntas deben preparar sus hitos antes de resolverse.")

	var legado := [
		{"tipo": "preguntar", "hito": 1, "clave": "familia", "texto": "Familia", "jugador": "¿Tu familia?", "respuesta": "Sí."},
		{"tipo": "preguntas", "hito": 1, "clave": "pasado", "texto": "Pasado", "jugador": "¿Tu pasado?", "respuesta": "Luego."}
	]
	var opciones_legacy := resolver.construir_opciones(
		"preguntar", "npc_bruna", {"temas_conversacion": legado}, relaciones,
		Callable(self, "_cumple"), Callable(self, "_respuesta"), Callable(self, "_importancia")
	)
	if opciones_legacy.size() != 1 or str(opciones_legacy[0].get("clave", "")) != "familia":
		errores.append("El formato antiguo debe filtrar tipos e impedir duplicar hitos. Opciones: %d, consultas: %d, desbloqueado: %s, preparar: %d" % [opciones_legacy.size(), relaciones.consultas_hito, str(relaciones.desbloqueado), relaciones.preparar_llamadas])
	relaciones.desbloqueado = false
	var bloqueadas := resolver.construir_opciones(
		"preguntar", "npc_bruna", {"temas_conversacion": legado}, relaciones,
		Callable(self, "_cumple"), Callable(self, "_respuesta"), Callable(self, "_importancia")
	)
	if not bloqueadas.is_empty():
		errores.append("Las preguntas antiguas deben respetar el desbloqueo de hitos.")

	var vacias := resolver.construir_opciones(
		"hablar", "npc_bruna",
		{"contenido_narrativo": {"temas": {"hablar": []}}, "temas_conversacion": legado},
		relaciones,
		Callable(self, "_cumple"), Callable(self, "_respuesta"), Callable(self, "_importancia")
	)
	if not vacias.is_empty():
		errores.append("Una categoría nueva vacía no debe recuperar temas del formato antiguo.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueSocialTopicResolver: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueSocialTopicResolver: PASS")
	get_tree().quit(0)


func _cumple(_tema: Dictionary, _relacion: Dictionary, _recuerdos: Array) -> bool:
	return true


func _respuesta(tema: Dictionary, _clave: String, _recuerdos: Array, _relacion: Dictionary) -> String:
	return str(tema.get("respuesta", ""))


func _importancia(tema: Dictionary) -> float:
	return float(tema.get("importancia", 1.0))
