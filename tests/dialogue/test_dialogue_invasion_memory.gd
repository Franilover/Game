extends Node

const DialogueSystemScript = preload("res://scripts/gameplay/dialogue/dialogue_system.gd")
const CreatureScript = preload("res://scripts/creatures/creature.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var npc := CreatureScript.new() as Creature
	npc.criatura_nombre = "Bruna"
	var dialogos := DialogueSystemScript.new() as DialogueSystem
	dialogos._fuente = npc

	var recuerdo := {
		"tipo": "evento_social",
		"evento": "invasion_refugio",
		"evento_id": "flaxis:1200",
		"importancia": 3.0,
		"contexto": {
			"asunto": "Durante la incursión de Flaxis tuve que refugiarme. Me resguardé en forja.",
			"especie": "Flaxis",
			"refugio": "forja",
			"experiencia": "evacuacion"
		}
	}
	var dialogo: Dictionary = dialogos._crear_dialogo_recuerdo_social(recuerdo)
	var lineas_variant: Variant = dialogo.get("lineas", [])
	if not lineas_variant is Array or (lineas_variant as Array).is_empty():
		errores.append("La experiencia de invasión debe producir una línea de diálogo.")
	else:
		var linea: Dictionary = (lineas_variant as Array)[0]
		var texto := str(linea.get("texto", ""))
		if not texto.contains("incursión"):
			errores.append("El NPC debe recordar la incursión.")
		if not texto.contains("forja"):
			errores.append("El NPC debe recordar el refugio donde se resguardó.")
		if texto.count("Durante la incursión") != 1:
			errores.append("El contexto de la invasión no debe repetirse.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueInvasionMemory: FAIL: " + error)
		dialogos.free()
		npc.free()
		get_tree().quit(1)
		return
	print("DialogueInvasionMemory: PASS")
	dialogos.free()
	npc.free()
	get_tree().quit(0)
