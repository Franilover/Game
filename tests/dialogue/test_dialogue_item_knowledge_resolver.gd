extends Node

const ResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_item_knowledge_resolver.gd")


func _ready() -> void:
	var resolver := ResolverScript.new()
	var errores: Array[String] = []

	var regalo_bruna := resolver.crear_reaccion_regalo(
		"Martillo de hierro", {"reaccion": "encanta"}, "Bruna"
	)
	if not regalo_bruna.contains("Martillo de hierro") or not regalo_bruna.contains("buen uso"):
		errores.append("La reacción de Bruna debe conservar su voz y el nombre del objeto.")

	var regalo_desconocido := resolver.crear_reaccion_regalo(
		"Fruta silvestre", {"reaccion": "gusta"}, "Personaje nuevo"
	)
	if not regalo_desconocido.contains("Fruta silvestre") or not regalo_desconocido.contains("aprecio"):
		errores.append("Un personaje sin plantilla debe recibir una respuesta genérica válida.")

	var consulta_previa := resolver.crear_respuesta_pregunta_item(
		{"nombre": "Mineral de cobre"}, "npc_bruna", "Bruna", "Es un mineral resistente."
	)
	if consulta_previa != "Ya habíamos hablado de Mineral de cobre. Es un mineral resistente.":
		errores.append("Una consulta repetida debe recuperar la respuesta guardada.")

	var consulta_bruna := resolver.crear_respuesta_pregunta_item(
		{"nombre": "Espada", "categoria": {"nombre": "Herramienta"}}, "npc_bruna", "Bruna"
	)
	if not consulta_bruna.contains("materiales") or not consulta_bruna.contains("revisar"):
		errores.append("Bruna debe reconocer armas y herramientas desde los metadatos del objeto.")

	var consulta_nima := resolver.crear_respuesta_pregunta_item(
		{"nombre": "Fragmento", "tags": ["Fenómeno Oris"]}, "npc_nima", "Nima"
	)
	if not consulta_nima.contains("fenómenos Oris"):
		errores.append("Nima debe reconocer etiquetas Oris normalizadas con acentos.")

	var consulta_saira := resolver.crear_respuesta_pregunta_item(
		{"nombre": "Hierba", "propiedades_game": {"tags": ["material vegetal"]}},
		"npc_saira",
		"Saira"
	)
	if not consulta_saira.contains("mercancías"):
		errores.append("Saira debe interpretar los materiales como mercancía y procedencia.")

	var consulta_sin_datos := resolver.crear_respuesta_pregunta_item(
		{"nombre": "Objeto extraño"}, "npc_personaje_nuevo", ""
	)
	if not consulta_sin_datos.contains("No tengo experiencia suficiente"):
		errores.append("Un NPC sin especialidad declarada debe reconocer sus límites.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueItemKnowledgeResolver: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueItemKnowledgeResolver: PASS")
	get_tree().quit(0)
