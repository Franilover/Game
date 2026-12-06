extends Node

const HUD_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_3d_hud.gd")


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

	var hud: Node = HUD_SCRIPT.new()
	add_child(hud)
	hud.set_process(false)
	hud.call("configurar", camara, jugador)
	hud.call("_actualizar_lista_marcadores")
	var marcadores: Dictionary = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.size() == 1,
		"El HUD debe descubrir marcadores registrados en el grupo, sin recorrer manualmente la escena."
	) and valido

	hud.call("_actualizar_marcadores")
	var etiqueta_distante: Label = marcadores.values()[0]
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

	if not marcadores.is_empty():
		var etiqueta: Label = marcadores.values()[0]
		etiqueta.free()
		hud.call("_actualizar_marcadores")
		marcadores = hud.get("_marcadores")
		valido = _comprobar(
			marcadores.is_empty(),
			"El HUD debe descartar etiquetas que ya fueron liberadas."
		) and valido

	sprite.free()
	hud.call("_actualizar_lista_marcadores")
	marcadores = hud.get("_marcadores")
	valido = _comprobar(
		marcadores.is_empty(),
		"El HUD debe retirar marcadores cuando desaparece su sprite."
	) and valido

	if valido:
		print("FirstPersonHUDMarkerContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("FirstPersonHUDMarkerContract: FAIL: " + mensaje)
	return condicion
