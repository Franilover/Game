extends Node

const SESSION_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_exploration_session.gd")
const EXPLORATION_SCENE: PackedScene = preload("res://scenes/world/first_person/exploracion_3d.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var valido := true
	var escena := EXPLORATION_SCENE.instantiate() as Node3D
	valido = _comprobar(
		is_instance_valid(escena) and SESSION_SCRIPT.validar_escena_exploracion(escena),
		"La escena 3D principal debe cumplir el contrato de jugador y cámara."
	) and valido
	if is_instance_valid(escena):
		escena.free()

	var incompleta := Node3D.new()
	var jugador := CharacterBody3D.new()
	jugador.name = "Jugador"
	incompleta.add_child(jugador)
	valido = _comprobar(
		not SESSION_SCRIPT.validar_escena_exploracion(incompleta),
		"Una escena sin Camera3D debe rechazarse."
	) and valido
	incompleta.free()

	var sin_jugador := Node3D.new()
	valido = _comprobar(
		not SESSION_SCRIPT.validar_escena_exploracion(sin_jugador),
		"Una escena sin Jugador debe rechazarse."
	) and valido
	sin_jugador.free()

	if valido:
		print("FirstPersonExperienceContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("FirstPersonExperienceContract: FAIL: " + mensaje)
	return condicion
