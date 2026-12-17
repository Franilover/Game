extends Node

const OcclusionScript = preload("res://scripts/world/render/world_sprite_occlusion.gd")


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var errores: Array[String] = []
	var jugador := Node2D.new()
	jugador.position = Vector2.ZERO
	root.add_child(jugador)

	var imagen := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	var textura := ImageTexture.create_from_image(imagen)
	var sprite := Sprite2D.new()
	sprite.texture = textura
	sprite.position = Vector2.ZERO
	root.add_child(sprite)

	var sistema := OcclusionScript.new() as WorldSpriteOcclusion
	root.add_child(sistema)
	sistema.configurar(jugador)
	sistema.registrar_sprite(sprite)

	var sprite_id := sprite.get_instance_id()
	if sistema._sprites.size() != 1 or not sistema._limites_globales_cache.has(sprite_id):
		errores.append("El sprite no se registró con su cache de límites.")

	var opacidad_objetivo := sistema._opacidad_objetivo(sprite)
	if not is_equal_approx(opacidad_objetivo, sistema.opacidad_oculta):
		errores.append("El sprite no se ocultó al pasar el jugador por detrás.")

	var limites_anteriores: Rect2 = sistema._limites_globales_cache[sprite_id]
	sprite.position.x += 48.0
	sistema._opacidad_objetivo(sprite)
	var limites_actuales: Rect2 = sistema._limites_globales_cache[sprite_id]
	if is_equal_approx(limites_anteriores.position.x, limites_actuales.position.x):
		errores.append("Mover el sprite no invalidó su rectángulo global cacheado.")

	# El proceso sólo debe actualizar la oclusión al alcanzar el intervalo de 30 Hz.
	sprite.modulate.a = 1.0
	jugador.global_position = sprite.global_position
	sistema._process(0.01)
	if not is_equal_approx(sprite.modulate.a, 1.0):
		errores.append("La oclusión procesó antes de completar el intervalo de 30 Hz.")
	sistema._process(0.02)
	if not is_equal_approx(sprite.modulate.a, 1.0):
		errores.append("La oclusión procesó antes del intervalo configurado.")
	sistema._process(0.02)
	if sprite.modulate.a >= 1.0:
		errores.append("La oclusión no se actualizó al completar el intervalo.")

	# Un Sprite2D eliminado debe liberar también sus entradas de caché.
	sprite.queue_free()
	await get_tree().process_frame
	sistema._process(0.04)
	if (
		not sistema._sprites.is_empty()
		or not sistema._sprite_ids.is_empty()
		or sistema._opacidad_original.has(sprite_id)
		or sistema._limites_globales_cache.has(sprite_id)
		or sistema._transformaciones_cache.has(sprite_id)
		or sistema._texturas_cache.has(sprite_id)
	):
		errores.append("La eliminación del sprite dejó referencias en las caches de oclusión.")

	sistema.limpiar()
	if (
		not sistema._sprite_ids.is_empty()
		or not sistema._limites_globales_cache.is_empty()
		or not sistema._transformaciones_cache.is_empty()
		or not sistema._texturas_cache.is_empty()
	):
		errores.append("Limpiar no liberó todas las caches de oclusión.")

	if errores.is_empty():
		print("WorldSpriteOcclusion: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("WorldSpriteOcclusion: FAIL: " + error)
	get_tree().quit(1)
