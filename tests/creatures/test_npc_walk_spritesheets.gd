extends Node

const CREATURE_SCRIPT = preload("res://scripts/creatures/creature.gd")
const TAMANO_FRAME := Vector2i(32, 48)


func _ready() -> void:
	var errores: Array[String] = []
	for personaje in ["Bruna", "Elian", "Ivo", "Saira"]:
		var ruta := CREATURE_SCRIPT.obtener_ruta_spritesheet_npc(personaje, "left")
		if ruta.is_empty():
			errores.append("%s debe encontrar su spritesheet de caminata izquierda." % personaje)
			continue
		var textura := load(ruta) as Texture2D
		if textura == null:
			errores.append("%s tiene una ruta de animación que no se puede cargar." % personaje)
			continue
		if textura.get_width() < TAMANO_FRAME.x * 2 or textura.get_height() < TAMANO_FRAME.y:
			errores.append("%s no contiene al menos dos cuadros completos de 32x48." % personaje)
		if posmod(textura.get_width(), TAMANO_FRAME.x) != 0 or posmod(textura.get_height(), TAMANO_FRAME.y) != 0:
			errores.append("%s tiene dimensiones que no respetan la celda de 32x48." % personaje)

	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("PersonajeSinAnimacion", "left") != "":
		errores.append("Un personaje sin spritesheet debe conservar la ruta vacía para usar su sprite fijo.")
	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna", "right") != "":
		errores.append("La derecha debe reutilizar el sheet izquierdo mediante espejo, no exigir arte duplicado.")

	if errores.is_empty():
		print("NPCWalkSpritesheets: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("NPCWalkSpritesheets: FAIL: " + error)
	get_tree().quit(1)
