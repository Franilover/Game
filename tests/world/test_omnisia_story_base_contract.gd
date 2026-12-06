extends Node

const BASE_SCRIPT: Script = preload("res://scripts/world/kingdoms/omnisia_story_base.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	var base := BASE_SCRIPT.new() as Node2D
	add_child(base)

	var hitos_capitulo: Array[String] = ["entrada", "plaza"]
	base.call(
		"configurar_capitulo",
		"contrato_prueba",
		"Capítulo de prueba",
		"Objetivo de prueba",
		hitos_capitulo
	)
	var estado: Dictionary = base.call("obtener_estado_capitulo")
	if str(estado.get("estado", "")) != "iniciado":
		_fail("El capítulo no se inicializó en el estado persistente.", base, flags_originales)
		return

	if not bool(base.call("registrar_hito", "entrada")):
		_fail("El primer hito no se pudo registrar.", base, flags_originales)
		return
	if not bool(base.call("hito_esta_completado", "entrada")):
		_fail("El hito registrado no quedó persistido.", base, flags_originales)
		return
	if bool(base.call("registrar_hito", "entrada")):
		_fail("Un hito no debe emitir progreso duplicado.", base, flags_originales)
		return
	if not bool(base.call("completar_capitulo")):
		_fail("El capítulo no pudo completarse.", base, flags_originales)
		return
	estado = base.call("obtener_estado_capitulo")
	if str(estado.get("estado", "")) != "completado":
		_fail("El estado final del capítulo no se guardó.", base, flags_originales)
		return

	var huecos: Array[int] = [3]
	var muro: Node2D = base.call("crear_muro_ruina", "MuroPrueba", Vector2.ZERO, 2, 2, 1.0, huecos)
	var sprites := 0
	var colisiones := 0
	for hijo in muro.get_children():
		if hijo is Sprite2D:
			sprites += 1
		elif hijo is StaticBody2D:
			colisiones += 1
	if sprites != 3 or colisiones != 3:
		_fail("El módulo de ruina debe omitir huecos y crear colisión por bloque.", base, flags_originales)
		return

	var edificio: Node2D = base.call("crear_edificio_abandonado", "CasaPrueba", Vector2(200, 0))
	if edificio.get_node_or_null("FachadaReutilizada") == null or edificio.get_node_or_null("ColisionEdificio") == null:
		_fail("Los edificios reutilizados deben incluir fachada y colisión.", base, flags_originales)
		return

	base.queue_free()
	GameState.world_state.flags = flags_originales
	print("OmnisiaStoryBaseContract: PASS")
	get_tree().quit(0)


func _fail(mensaje: String, base: Node, flags_originales: Dictionary) -> void:
	if is_instance_valid(base):
		base.free()
	GameState.world_state.flags = flags_originales
	push_error("OmnisiaStoryBaseContract: FAIL: " + mensaje)
	get_tree().quit(1)
