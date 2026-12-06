extends Node

const CREATURE_SCRIPT = preload("res://scripts/creatures/creature.gd")
const TAMANO_FRAME := Vector2i(32, 48)


func _ready() -> void:
	var errores: Array[String] = []
	for personaje in ["Bruna", "Darven", "Elian", "Ivo", "Liam", "Mara", "Narel", "Saira"]:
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

	# Prueba de ejecución real del animador: no basta con que el PNG exista.
	var npc: Creature = CREATURE_SCRIPT.new() as Creature
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	npc.add_child(sprite)
	var imagen_base := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	var textura_base := ImageTexture.create_from_image(imagen_base)
	sprite.texture = textura_base
	npc.set("_sprite_npc_base", textura_base)
	npc.call("_cargar_spritesheets_caminata_npc", "Bruna")
	npc.velocity = Vector2.LEFT * 20.0
	npc.call("_actualizar_animacion_caminando_npc", 0.2)
	var hoja_izquierda := load(CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna", "left")) as Texture2D
	if sprite.texture != hoja_izquierda:
		errores.append("El NPC debe cambiar al spritesheet al comenzar a caminar.")
	if sprite.hframes * sprite.vframes < 2:
		errores.append("El NPC debe configurar varios cuadros de animación.")
	if sprite.frame == 0:
		errores.append("El cuadro de caminata debe avanzar con el tiempo.")

	npc.velocity = Vector2.RIGHT * 20.0
	npc.call("_actualizar_animacion_caminando_npc", 0.2)
	if sprite.texture != hoja_izquierda or not sprite.flip_h:
		errores.append("La caminata derecha debe reutilizar y espejar la hoja izquierda.")

	npc.velocity = Vector2.ZERO
	npc.call("_actualizar_animacion_caminando_npc", 0.1)
	if sprite.hframes != 1 or sprite.vframes != 1 or sprite.texture != textura_base:
		errores.append("Al detenerse debe restaurar la textura estática y sus cuadros.")

	npc.free()

	if errores.is_empty():
		print("NPCWalkSpritesheets: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("NPCWalkSpritesheets: FAIL: " + error)
	get_tree().quit(1)
