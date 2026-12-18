extends Node

const HUD_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_3d_hud.gd")
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var valido := true
	var mundo := Node3D.new()
	mundo.name = "MundoPrueba"
	add_child(mundo)

	var jugador := Node3D.new()
	jugador.name = "JugadorPrueba"
	mundo.add_child(jugador)

	var camara := Camera3D.new()
	camara.name = "Camera3D"
	camara.current = true
	mundo.add_child(camara)

	var sprite := Sprite3D.new()
	sprite.name = "PistaPrueba"
	sprite.position = Vector3(0.0, 0.0, -10.0)
	sprite.add_to_group("marcador_hud")
	mundo.add_child(sprite)

	var sprite_animado := AnimatedSprite3D.new()
	sprite_animado.name = "PistaAnimadaPrueba"
	sprite_animado.position = Vector3(1.0, 0.0, -5.0)
	sprite_animado.add_to_group("marcador_hud")
	mundo.add_child(sprite_animado)

	var hud: Node = HUD_SCRIPT.new()
	add_child(hud)
	hud.set_process(false)
	hud.call("configurar", camara, jugador)
	valido = _verificar_texturas_tema(hud, "tema inicial") and valido

	# Cambiar el tema debe refrescar las dos barras sin reconstruir el HUD.
	var tema_original: String = str(PIXEL_UI_THEME.current_theme())
	var tema_alternativo := "Omnisia" if tema_original != "Omnisia" else "Default"
	var cambio_tema_aplicado: bool = bool(PIXEL_UI_THEME.set_theme(tema_alternativo))
	valido = _comprobar(cambio_tema_aplicado, "Debe existir un tema alternativo para probar la actualización visual.") and valido
	if cambio_tema_aplicado:
		hud.call("refresh_ui_theme")
		valido = _verificar_texturas_tema(hud, "tema alternativo") and valido
	# La prueba no debe dejar alterada la preferencia guardada del jugador.
	PIXEL_UI_THEME.set_theme(tema_original)
	hud.call("refresh_ui_theme")
	valido = _verificar_texturas_tema(hud, "tema restaurado") and valido

	hud.call("_actualizar_lista_marcadores")
	var marcadores: Dictionary = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.size() == 2,
		"El HUD debe descubrir Sprite3D y AnimatedSprite3D registrados en el grupo."
	) and valido

	hud.call("_actualizar_marcadores")
	var etiqueta_distante: Label = marcadores[sprite.get_instance_id()]
	valido = _comprobar(
		not etiqueta_distante.visible,
		"Los marcadores fuera del radio configurado deben permanecer ocultos."
	) and valido
	sprite.position = Vector3(0.0, 0.0, -5.0)
	hud.call("_actualizar_marcadores")
	valido = _comprobar(
		etiqueta_distante.visible,
		"Los marcadores dentro del radio configurado deben mostrarse."
	) and valido

	var etiqueta: Label = marcadores[sprite.get_instance_id()]
	etiqueta.free()
	hud.call("_actualizar_marcadores")
	marcadores = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.size() == 1 and marcadores.has(sprite_animado.get_instance_id()),
		"El HUD debe descartar etiquetas liberadas sin perder los otros marcadores."
	) and valido

	sprite.free()
	hud.call("_actualizar_lista_marcadores")
	marcadores = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.size() == 1 and marcadores.has(sprite_animado.get_instance_id()),
		"El HUD debe retirar el marcador de un sprite eliminado y conservar los demás."
	) and valido
	sprite_animado.free()
	hud.call("_actualizar_lista_marcadores")
	marcadores = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.is_empty(),
		"El HUD debe limpiar todos los marcadores cuando desaparecen sus sprites."
	) and valido

	if valido:
		print("FirstPersonHUDMarkerContract: PASS")
	get_tree().quit(0 if valido else 1)




func _verificar_texturas_tema(hud: Node, contexto: String) -> bool:
	var valido := true
	var relleno_esperado: Texture2D = PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png")
	var marco_esperado: Texture2D = PIXEL_UI_THEME.theme_texture("bar_frame.png")
	for nombre_barra in ["_dash_barra", "_stamina_barra"]:
		var barra: Control = hud.get(nombre_barra) as Control
		var relleno: TextureRect = null
		var marco: TextureRect = null
		if is_instance_valid(barra):
			relleno = barra.get_node_or_null("Relleno") as TextureRect
			marco = barra.get_node_or_null("Marco") as TextureRect
		valido = _comprobar(
			is_instance_valid(relleno)
			and is_instance_valid(marco)
			and relleno.texture == relleno_esperado
			and marco.texture == marco_esperado,
			"Las texturas de " + nombre_barra + " deben seguir el tema activo (" + contexto + ")."
		) and valido
	return valido


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("FirstPersonHUDMarkerContract: FAIL: " + mensaje)
	return condicion
