extends Node

const SESSION_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_exploration_session.gd")
const CONTROLLER_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_3d_controller.gd")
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
	var gestor: Node = ZONE_MANAGER_SCRIPT.new()
	add_child(gestor)
	gestor.set("_sesion_exploracion_3d", sesion)
	sesion.connect(
		"sesion_finalizada",
		Callable(gestor, "_al_finalizar_sesion_exploracion")
	)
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
	valido = _comprobar(
		gestor.get("_sesion_exploracion_3d") == null,
		"ZoneManager debe liberar su referencia al recibir la señal real de cierre."
	) and valido
	gestor.free()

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

	# El salto debe permitir controlar la altura soltando antes el botón,
	# sin alterar una velocidad descendente ni permitir factores fuera de rango.
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_impulso_salto_al_soltar(5.0, 0.45), 2.25),
		"Soltar el salto durante el ascenso debe reducir su impulso."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_impulso_salto_al_soltar(-3.0, 0.45), -3.0),
		"Soltar el salto al caer no debe modificar la velocidad descendente."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_impulso_salto_al_soltar(5.0, 2.0), 5.0),
		"El factor de salto debe limitarse a un máximo seguro."
	) and valido

	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_fov_objetivo(75.0, true, 4.0), 79.0),
		"El dash debe añadir un impulso de cámara sutil."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_fov_objetivo(75.0, false, 4.0), 75.0),
		"La cámara debe regresar al FOV base al terminar el dash."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_fov_objetivo(178.0, true, 12.0), 179.0),
		"El impulso de cámara no debe superar el límite de FOV."
	) and valido

	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_intensidad_impacto_aterrizaje(3.0, 5.0, 22.0), 0.0),
		"Los aterrizajes suaves no deben sacudir la cámara."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_intensidad_impacto_aterrizaje(13.5, 5.0, 22.0), 0.5),
		"La respuesta de aterrizaje debe escalar con la velocidad de caída."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_intensidad_impacto_aterrizaje(30.0, 5.0, 22.0), 1.0),
		"Los impactos fuertes deben limitarse a una intensidad segura."
	) and valido

	valido = _comprobar(
		CONTROLLER_SCRIPT.calcular_velocidad_horizontal(Vector2.ZERO, Vector2(4.0, 0.0), 10.0, 0.1).is_equal_approx(Vector2(1.0, 0.0)),
		"La aceleración debe construir velocidad gradualmente."
	) and valido
	valido = _comprobar(
		CONTROLLER_SCRIPT.calcular_velocidad_horizontal(Vector2(3.0, 0.0), Vector2.ZERO, 3.0, 0.1).is_equal_approx(Vector2(2.7, 0.0)),
		"El frenado en el aire debe conservar parte del impulso."
	) and valido
	valido = _comprobar(
		CONTROLLER_SCRIPT.calcular_velocidad_horizontal(Vector2(3.0, 0.0), Vector2.ZERO, 36.0, 0.1).is_equal_approx(Vector2.ZERO),
		"El frenado en suelo debe detenerse con rapidez."
	) and valido

	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_multiplicador_gravedad_salto(0.6, 1.2, 0.75), 0.75),
		"El salto debe suavizar la gravedad cerca del ápice."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_multiplicador_gravedad_salto(2.0, 1.2, 0.75), 1.0),
		"El impulso inicial del salto debe conservar su gravedad normal."
	) and valido
	valido = _comprobar(
		is_equal_approx(CONTROLLER_SCRIPT.calcular_multiplicador_gravedad_salto(-0.5, 1.2, 0.75), 1.0),
		"La caída debe usar su propia gravedad y no el efecto del ápice."
	) and valido

	valido = _comprobar(
		CONTROLLER_SCRIPT.puede_consumir_salto_buffer(0.08, 0.05),
		"El coyote time y el jump buffer deben permitir el salto en sus ventanas."
	) and valido
	valido = _comprobar(
		not CONTROLLER_SCRIPT.puede_consumir_salto_buffer(0.0, 0.05),
		"El salto no debe ejecutarse cuando ya expiró el buffer."
	) and valido
	valido = _comprobar(
		not CONTROLLER_SCRIPT.puede_consumir_salto_buffer(0.08, 0.0),
		"El salto no debe ejecutarse cuando expiró el coyote time."
	) and valido

	# El controlador consulta el grupo de modales con una caché breve, pero
	# debe poder forzar una actualización inmediata al recibir entrada.
	var controlador := CONTROLLER_SCRIPT.new() as CharacterBody3D
	controlador.set("capturar_raton_al_iniciar", false)
	var camara_controlador := Camera3D.new()
	camara_controlador.name = "Camera3D"
	controlador.add_child(camara_controlador)
	add_child(controlador)
	var modal := Control.new()
	modal.add_to_group("modal_ui")
	add_child(modal)
	valido = _comprobar(
		bool(controlador.call("_hay_interfaz_abierta", true)),
		"El controlador debe detectar inmediatamente un modal visible."
	) and valido
	modal.hide()
	valido = _comprobar(
		bool(controlador.call("_hay_interfaz_abierta")),
		"La caché debe mantener el bloqueo durante el breve intervalo de consulta."
	) and valido
	valido = _comprobar(
		not bool(controlador.call("_hay_interfaz_abierta", true)),
		"El controlador debe actualizar inmediatamente la caché al cerrar un modal."
	) and valido
	modal.free()
	controlador.free()

	if valido:
		print("FirstPersonExperienceContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("FirstPersonExperienceContract: FAIL: " + mensaje)
	return condicion
