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

	# Las nuevas hojas de caminata frontal deben cargarse para cada personaje
	# que ya tiene arte frontal. Todas usan ocho celdas de 32x48.
	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna.png", "down") != CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna", "down"):
		errores.append("Las claves con extensión PNG deben resolver la misma hoja frontal.")
	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Ellan.png", "down") != CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Elian", "down"):
		errores.append("El alias Ellan debe resolver la hoja frontal de Elian.")
	for personaje in ["Bruna", "Darven", "Elian", "Ivo", "Liam", "Narel", "Saira"]:
		var ruta_frente := CREATURE_SCRIPT.obtener_ruta_spritesheet_npc(personaje, "down")
		if ruta_frente.is_empty():
			errores.append("%s debe encontrar su nueva hoja de caminata frontal." % personaje)
			continue
		if not FileAccess.file_exists(ruta_frente + ".import"):
			errores.append("%s necesita un registro .import para su hoja frontal." % personaje)
			continue
		var hoja_frente := load(ruta_frente) as Texture2D
		if hoja_frente == null:
			errores.append("%s tiene una hoja frontal que no se puede cargar." % personaje)
			continue
		if hoja_frente.get_width() != TAMANO_FRAME.x * 8 or hoja_frente.get_height() != TAMANO_FRAME.y:
			errores.append("%s debe conservar ocho cuadros frontales de 32x48." % personaje)

	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Mara", "down") != "":
		errores.append("Mara no debe anunciar una hoja frontal que no existe.")

	if CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("PersonajeSinAnimacion", "left") != "":
		errores.append("Un personaje sin spritesheet debe conservar la ruta vacía para usar su sprite fijo.")

	# Las hojas traseras recién añadidas deben descubrirse sin configuración
	# individual; Elian conserva el alias artístico Ellan.
	for personaje in ["Bruna", "Darven", "Elian", "Ivo", "Liam", "Narel", "Saira"]:
		var ruta_atras := CREATURE_SCRIPT.obtener_ruta_spritesheet_npc(personaje, "up")
		if ruta_atras.is_empty():
			errores.append("%s debe encontrar su nueva hoja de caminata trasera." % personaje)
			continue
		if not FileAccess.file_exists(ruta_atras + ".import"):
			errores.append("%s necesita un registro .import para su hoja trasera." % personaje)
			continue
		var hoja_atras := load(ruta_atras) as Texture2D
		if hoja_atras == null:
			errores.append("%s tiene una hoja trasera que no se puede cargar." % personaje)
			continue
		if hoja_atras.get_width() < TAMANO_FRAME.x * 2 or hoja_atras.get_height() < TAMANO_FRAME.y:
			errores.append("%s no contiene al menos dos cuadros traseros completos." % personaje)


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

	var hoja_frontal_bruna := load(CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna", "down")) as Texture2D
	npc.velocity = Vector2.DOWN * 20.0
	npc.call("_actualizar_animacion_caminando_npc", 0.2)
	if sprite.texture != hoja_frontal_bruna:
		errores.append("Al caminar hacia abajo debe usar la nueva hoja frontal de Bruna.")
	if sprite.flip_h:
		errores.append("La caminata frontal no debe espejarse horizontalmente.")
	if sprite.frame == 0:
		errores.append("La hoja frontal debe avanzar sus cuadros mientras el NPC camina.")

	# Las rutas reales tienen pequeñas correcciones diagonales al acercarse
	# a puertas y puntos de rutina; deben seguir mostrando la vista frontal.
	npc.velocity = Vector2(5.0, 20.0)
	npc.call("_actualizar_animacion_caminando_npc", 0.2)
	if sprite.texture != hoja_frontal_bruna:
		errores.append("Una trayectoria diagonal predominantemente descendente debe mantener la hoja frontal.")

	var hoja_atras_bruna := load(CREATURE_SCRIPT.obtener_ruta_spritesheet_npc("Bruna", "up")) as Texture2D
	npc.velocity = Vector2.UP * 20.0
	npc.call("_actualizar_animacion_caminando_npc", 0.2)
	if sprite.texture != hoja_atras_bruna:
		errores.append("Al caminar hacia arriba debe usar la nueva hoja trasera de Bruna.")
	if sprite.flip_h:
		errores.append("La caminata trasera no debe espejarse horizontalmente.")
	if sprite.frame == 0:
		errores.append("La hoja trasera debe avanzar sus cuadros mientras el NPC camina.")

	# Si el personaje no tiene hoja trasera, el comportamiento anterior se
	# conserva: usar su sprite fijo en vez de inventar una animación.
	var npc_sin_atras: Creature = CREATURE_SCRIPT.new() as Creature
	var sprite_sin_atras := Sprite2D.new()
	sprite_sin_atras.name = "Sprite2D"
	npc_sin_atras.add_child(sprite_sin_atras)
	sprite_sin_atras.texture = textura_base
	npc_sin_atras.set("_sprite_npc_base", textura_base)
	npc_sin_atras.call("_cargar_spritesheets_caminata_npc", "Mara")
	npc_sin_atras.velocity = Vector2.UP * 20.0
	npc_sin_atras.call("_actualizar_animacion_caminando_npc", 0.2)
	if sprite_sin_atras.texture != textura_base:
		errores.append("Si falta la hoja trasera, el NPC debe conservar su sprite fijo.")
	npc_sin_atras.free()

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
