extends Node

const SESSION_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_exploration_session.gd")
const ZONE_MANAGER_SCRIPT: Script = preload("res://scripts/world/zone_manager.gd")
const EXPLORATION_SCENE: PackedScene = preload("res://scenes/world/first_person/exploracion_3d.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var valido := true
	var escena := EXPLORATION_SCENE.instantiate() as Node3D
	valido = _comprobar(
		is_instance_valid(escena) and SESSION_SCRIPT.validar_escena_exploracion(escena),
		"La escena 3D principal debe cumplir el contrato de jugador compartido y cámara."
	) and valido
	if is_instance_valid(escena):
		var jugador_real := escena.get_node_or_null("Jugador")
		valido = _comprobar(
			jugador_real is FirstPerson3DController,
			"Las experiencias deben reutilizar FirstPerson3DController."
		) and valido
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

	var controlador_ajeno := Node3D.new()
	var jugador_ajeno := CharacterBody3D.new()
	jugador_ajeno.name = "Jugador"
	jugador_ajeno.add_child(Camera3D.new())
	controlador_ajeno.add_child(jugador_ajeno)
	valido = _comprobar(
		not SESSION_SCRIPT.validar_escena_exploracion(controlador_ajeno),
		"Una escena no debe sustituir el controlador compartido por otro CharacterBody3D."
	) and valido
	controlador_ajeno.free()

	var sin_jugador := Node3D.new()
	valido = _comprobar(
		not SESSION_SCRIPT.validar_escena_exploracion(sin_jugador),
		"Una escena sin Jugador debe rechazarse."
	) and valido
	sin_jugador.free()

	var sesion: Node = SESSION_SCRIPT.new()
	valido = _comprobar(
		sesion.has_signal("sesion_finalizada"),
		"La sesión debe notificar a ZoneManager cuando libera la experiencia."
	) and valido
	add_child(sesion)
	var escena_temporal := Node3D.new()
	add_child(escena_temporal)
	sesion.set("_activa", true)
	sesion.set("_escena_3d", escena_temporal)
	var notificacion := {"recibida": false}
	sesion.connect(
		"sesion_finalizada",
		func(nodo: Node, vuelve_a_historias: bool) -> void:
			notificacion["recibida"] = nodo == sesion and not vuelve_a_historias
	)
	await sesion.call("salir")
	valido = _comprobar(
		bool(notificacion["recibida"]),
		"Al salir, la sesión debe notificar que terminó y no vuelve al hub."
	) and valido
	await get_tree().process_frame
	await get_tree().process_frame
	valido = _comprobar(
		not is_instance_valid(sesion),
		"Una sesión 3D normal debe liberar su nodo al regresar."
	) and valido

	var gestor: Node = ZONE_MANAGER_SCRIPT.new()
	add_child(gestor)
	var sesion_falsa := Node.new()
	add_child(sesion_falsa)
	gestor.set("_sesion_exploracion_3d", sesion_falsa)
	gestor.call("_al_finalizar_sesion_exploracion", sesion_falsa, false)
	valido = _comprobar(
		gestor.get("_sesion_exploracion_3d") == null,
		"ZoneManager debe liberar su referencia cuando finaliza una sesión."
	) and valido
	gestor.free()
	sesion_falsa.free()

	var sesion_estado: Node = SESSION_SCRIPT.new()
	add_child(sesion_estado)
	var raiz_estado := Node.new()
	var hijo_estado := Node.new()
	add_child(raiz_estado)
	raiz_estado.add_child(hijo_estado)
	raiz_estado.set_process(true)
	raiz_estado.set_physics_process(false)
	raiz_estado.set_process_input(true)
	raiz_estado.set_process_unhandled_input(false)
	hijo_estado.set_process(false)
	hijo_estado.set_physics_process(true)
	hijo_estado.set_process_input(false)
	hijo_estado.set_process_unhandled_input(true)
	var snapshot: Array = sesion_estado.call("_suspender_subarbol", raiz_estado)
	valido = _comprobar(
		not raiz_estado.is_processing() and not raiz_estado.is_physics_processing()
		and not hijo_estado.is_processing() and not hijo_estado.is_physics_processing(),
		"La sesión debe suspender todos los nodos del jugador mientras usa la cámara 3D."
	) and valido
	sesion_estado.call("_restaurar_subarbol", snapshot)
	valido = _comprobar(
		raiz_estado.is_processing() and not raiz_estado.is_physics_processing()
		and raiz_estado.is_processing_input() and not raiz_estado.is_processing_unhandled_input()
		and not hijo_estado.is_processing() and hijo_estado.is_physics_processing()
		and not hijo_estado.is_processing_input() and hijo_estado.is_processing_unhandled_input(),
		"La sesión debe restaurar cada estado de procesamiento original sin asumir valores por defecto."
	) and valido
	sesion_estado.free()
	raiz_estado.free()

	if valido:
		print("FirstPersonExperienceContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("FirstPersonExperienceContract: FAIL: " + mensaje)
	return condicion
