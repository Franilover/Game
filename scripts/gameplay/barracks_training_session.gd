extends CanvasLayer
class_name BarracksTrainingSession

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const ZLISH_SCENE: PackedScene = preload("res://scenes/creatures/zlish.tscn")
const FLAXIS_SCENE: PackedScene = preload("res://scenes/creatures/flaxis.tscn")
const DRAMARIAS_SCENE: PackedScene = preload("res://scenes/creatures/dramarias.tscn")
const ARENA_SCENE: PackedScene = preload("res://scenes/world/interiors/barracks_training_arena.tscn")
const DUMMY_SCENE: PackedScene = preload("res://scenes/world/interiors/training_dummy.tscn")

const ARENA_HALF_SIZE := Vector2(150.0, 96.0)
const ARENA_WALL_THICKNESS := 14.0
const ZLISH_VIDA_ENTRENAMIENTO := 42
const ZLISH_DANO_EMBESTIDA := 7
const ZLISH_DANO_SACUDIDA := 5

var _jugador: Node2D
var _contrincante: Entity
var _contrincante_padre_original: Node
var _contrincante_process_mode_original := Node.PROCESS_MODE_INHERIT
var _contrincante_ai_process_original := false
var _contrincante_ai_physics_original := false
var _jugador_padre_original: Node
var _jugador_indice_original := -1
var _jugador_process_mode_original := Node.PROCESS_MODE_INHERIT
var _pausa_previa := false
var _modo_manqui := false
var _modo_oleadas := false
var _oleada_actual := 0
var _enemigo_oleada_actual := 0
var _enemigos_oleada_total := 1
var _espera_siguiente_oleada := 0.0
var _posicion_original := Vector2.ZERO
var _posicion_inicio_jugador := Vector2.ZERO
var _vida_original := 1
var _velocidad_original := Vector2.ZERO
var _finalizando := false
var _barra_vida_zlish: ProgressBar
var _nombre_zlish: Label
var _arena_root: Node2D
var _camara_principal: Camera2D
var _camara_enabled_original := false
var _camara_limit_enabled_original := true
var _camara_limits_original := {}
var _world_generator: Node
var _world_generator_process_original := true
var _world_generator_physics_original := true
var _world_generator_mode_original := Node.PROCESS_MODE_INHERIT
var _zlish_temporal := false
var _criatura_ia_temporal := false
var _nombre_contrincante_actual := "Zlish"
var _vida_jugador_original := 1
var _mana_jugador_original := 0
var _velocidad_jugador_original := 90.0
var _stamina_jugador_original := 0.0
var _velocidad_jugador_original_vector := Vector2.ZERO
var _vida_jugador_label: ProgressBar
var _velocidad_zlish := 34.0
var _enfriamiento_zlish := 1.1
var _preparacion_ataque_zlish := 0.0
var _ataque_zlish_actual := 0
var _ataque_zlish_siguiente := 0
var _mensaje_resultado := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	add_to_group("barracks_training_session")


func iniciar(jugador: Node2D, contrincante: Creature) -> bool:
	# Validar ambos participantes antes de suspender el mundo o mover al jugador.
	if not is_instance_valid(jugador) or not is_instance_valid(contrincante):
		return false
	if not contrincante.is_alive or contrincante == jugador:
		return false
	if not _preparar_jugador(jugador):
		return false

	# La criatura original pertenece a la zona de origen y será descargada.
	# Se practica con una copia independiente para no reparentar ni mutar el
	# registro de entidades del mundo.
	var rival_entrenamiento := contrincante.duplicate() as Entity
	if not is_instance_valid(rival_entrenamiento):
		return false
	_contrincante = rival_entrenamiento
	_contrincante_process_mode_original = rival_entrenamiento.process_mode
	_posicion_original = contrincante.global_position
	_velocidad_original = contrincante.velocity
	_vida_original = contrincante.health
	if not await _crear_arena():
		rival_entrenamiento.free()
		finalizar()
		return false
	_arena_root.add_child(rival_entrenamiento)
	rival_entrenamiento.set_meta("barracks_training_target", true)
	rival_entrenamiento.process_mode = Node.PROCESS_MODE_ALWAYS
	rival_entrenamiento.global_position = _arena_root.to_global(Vector2(76.0, 0.0))
	rival_entrenamiento.velocity = Vector2.ZERO
	var ai_previo := rival_entrenamiento.get_node_or_null("AIController")
	if is_instance_valid(ai_previo):
		ai_previo.set_process(false)
		ai_previo.set_physics_process(false)
	_crear_interfaz()
	return true


func iniciar_zlish(jugador: Node2D) -> bool:
	if not _preparar_jugador(jugador):
		return false
	if not await _crear_arena():
		finalizar()
		return false
	if not _crear_zlish_entrenamiento(ZLISH_VIDA_ENTRENAMIENTO, ZLISH_DANO_EMBESTIDA):
		finalizar()
		return false
	_zlish_temporal = true
	_crear_interfaz()
	return true


func iniciar_criatura(jugador: Node2D, especie_id: String) -> bool:
	if not _preparar_jugador(jugador):
		return false
	if not await _crear_arena():
		finalizar()
		return false
	if not _crear_criatura_entrenamiento(especie_id):
		finalizar()
		return false
	_criatura_ia_temporal = true
	_crear_interfaz()
	return true


func _crear_criatura_entrenamiento(especie_id: String) -> bool:
	var escena: PackedScene
	var nombre: String
	var vida: int
	var ataque: int
	match especie_id:
		"flaxis":
			escena = FLAXIS_SCENE
			nombre = "Flaxis"
			vida = 58
			ataque = 8
		"dramarias":
			escena = DRAMARIAS_SCENE
			nombre = "Dramarias"
			vida = 52
			ataque = 6
		_:
			push_warning("BarracksTrainingSession: criatura de entrenamiento no reconocida: %s" % especie_id)
			return false
	var criatura := escena.instantiate() as Creature
	if not is_instance_valid(criatura):
		push_error("BarracksTrainingSession: no se pudo instanciar %s." % nombre)
		return false
	criatura.configurar({
		"id": "entrenamiento_%s" % especie_id,
		"nombre": nombre,
		"comportamiento": especie_id,
		"stats_dnd": {"hp_max": vida, "defensa": 0, "ataque": ataque}
	})
	criatura.set_meta("barracks_training_target", true)
	criatura.set_meta("barracks_training_temporary", true)
	criatura.collision_layer = 2
	criatura.collision_mask = 1
	var ai := criatura.get_node_or_null("AIController") as CreatureAI
	if is_instance_valid(ai):
		# La IA conserva el perfil nativo de la especie y recibe al jugador
		# de esta sesión como referencia explícita de percepción.
		ai.jugador = _jugador
		ai.set_process(true)
		ai.set_physics_process(true)
	_arena_root.add_child(criatura)
	criatura.global_position = _arena_root.to_global(Vector2(76.0, 0.0))
	criatura.velocity = Vector2.ZERO
	criatura.tomar_control_movimiento()
	_contrincante = criatura
	_nombre_contrincante_actual = nombre
	return true


func iniciar_manqui(jugador: Node2D) -> bool:
	if not _preparar_jugador(jugador):
		return false
	if not await _crear_arena():
		finalizar()
		return false
	var maniqui := DUMMY_SCENE.instantiate() as Entity
	if not is_instance_valid(maniqui):
		finalizar()
		return false
	maniqui.name = "ManiquiEntrenamiento"
	maniqui.set_meta("barracks_training_temporary", true)
	_arena_root.add_child(maniqui)
	maniqui.global_position = _arena_root.to_global(Vector2(72.0, 0.0))
	_modo_manqui = true
	_contrincante = maniqui
	if maniqui.has_signal("damage_received"):
		maniqui.connect("damage_received", _al_recibir_danio_maniqui)
	_crear_interfaz()
	return true


func _al_recibir_danio_maniqui(cantidad: int) -> void:
	if cantidad <= 0 or not is_instance_valid(_contrincante):
		return
	var tarjeta := Button.new()
	tarjeta.text = str(cantidad)
	tarjeta.custom_minimum_size = Vector2(48.0, 30.0)
	tarjeta.size = tarjeta.custom_minimum_size
	tarjeta.position = get_viewport().get_canvas_transform() * _contrincante.global_position
	tarjeta.position -= Vector2(24.0, 38.0)
	tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta.focus_mode = Control.FOCUS_NONE
	tarjeta.disabled = true
	tarjeta.z_index = 200
	tarjeta.modulate = Color.WHITE
	add_child(tarjeta)
	PIXEL_UI_THEME.apply(tarjeta, false)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(tarjeta, "position:y", tarjeta.position.y - 38.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(tarjeta, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(tarjeta.queue_free)


func iniciar_oleadas(jugador: Node2D) -> bool:
	if not _preparar_jugador(jugador):
		return false
	if not await _crear_arena():
		finalizar()
		return false
	_modo_oleadas = true
	_oleada_actual = 1
	_enemigo_oleada_actual = 0
	_enemigos_oleada_total = 1
	_zlish_temporal = true
	if not _crear_siguiente_enemigo_oleadas():
		finalizar()
		return false
	_crear_interfaz()
	return true


func _crear_zlish_entrenamiento(vida: int, ataque: int) -> bool:
	var zlish := ZLISH_SCENE.instantiate() as Creature
	if not is_instance_valid(zlish):
		push_error("BarracksTrainingSession: no se pudo crear la escena base de Zlish.")
		return false
	zlish.configurar({
		"id": "entrenamiento_zlish",
		"nombre": "Zlish",
		"stats_dnd": {"hp_max": vida, "defensa": 0, "ataque": ataque}
	})
	zlish.set_meta("barracks_training_target", true)
	zlish.set_meta("barracks_training_temporary", true)
	_arena_root.add_child(zlish)
	zlish.global_position = _arena_root.to_global(Vector2(76.0, 0.0))
	zlish.velocity = Vector2.ZERO
	zlish.collision_layer = 2
	zlish.collision_mask = 1
	zlish.tomar_control_movimiento()
	zlish.detener_movimiento()
	var ai := zlish.get_node_or_null("AIController")
	if is_instance_valid(ai):
		ai.set_process(false)
		ai.set_physics_process(false)
	_contrincante = zlish
	if is_instance_valid(_barra_vida_zlish):
		_barra_vida_zlish.max_value = zlish.max_health
		_barra_vida_zlish.value = zlish.health
	return true


func _crear_siguiente_enemigo_oleadas() -> bool:
	if _oleada_actual > 3:
		_finalizar_con_resultado("¡Entrenamiento completado! Superaste las tres oleadas.")
		return false
	_enemigo_oleada_actual += 1
	var vida := ZLISH_VIDA_ENTRENAMIENTO + (_oleada_actual - 1) * 12
	var ataque := ZLISH_DANO_EMBESTIDA + (_oleada_actual - 1) * 2
	if not _crear_zlish_entrenamiento(vida, ataque):
		return false
	return true


func _preparar_jugador(jugador: Node2D) -> bool:
	if not is_instance_valid(jugador) or not jugador is Player:
		return false
	_jugador = jugador
	_jugador_padre_original = jugador.get_parent()
	_jugador_indice_original = jugador.get_index()
	_jugador_process_mode_original = jugador.process_mode
	_pausa_previa = get_tree().paused
	_posicion_inicio_jugador = jugador.global_position
	_vida_jugador_original = int(jugador.get("health"))
	_mana_jugador_original = int(jugador.get("mana"))
	_velocidad_jugador_original = float(jugador.get("move_speed"))
	_stamina_jugador_original = float(jugador.get("stamina"))
	if jugador is CharacterBody2D:
		_velocidad_jugador_original_vector = (jugador as CharacterBody2D).velocity

	# La cámara y el streamer pertenecen a Main, no al Player. Guardar ambos
	# evita que sus límites/zona procedural sigan persiguiendo el bolsillo de práctica.
	var escena_principal := get_tree().current_scene
	if is_instance_valid(escena_principal):
		_camara_principal = escena_principal.get_node_or_null("GameCamera") as Camera2D
		if is_instance_valid(_camara_principal):
			_camara_enabled_original = _camara_principal.enabled
			_camara_limit_enabled_original = _camara_principal.limit_enabled
			_camara_limits_original = {
				"left": _camara_principal.limit_left,
				"top": _camara_principal.limit_top,
				"right": _camara_principal.limit_right,
				"bottom": _camara_principal.limit_bottom
			}
	var gestor_zonas := get_tree().get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor_zonas) and gestor_zonas.has_method("obtener_world_generator"):
		_world_generator = gestor_zonas.call("obtener_world_generator")
		if is_instance_valid(_world_generator):
			_world_generator_process_original = _world_generator.is_processing()
			_world_generator_physics_original = _world_generator.is_physics_processing()
			_world_generator_mode_original = _world_generator.process_mode
			# Desactivar el modo del nodo suspende también los hijos heredados:
			# el streamer/entidades no deben perseguir al jugador en el área aislada.
			_world_generator.process_mode = Node.PROCESS_MODE_DISABLED
			_world_generator.set_process(false)
			_world_generator.set_physics_process(false)
	return true


func _crear_arena() -> bool:
	var gestor_zonas := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(gestor_zonas) or not gestor_zonas.has_method("entrar_zona_entrenamiento"):
		push_error("BarracksTrainingSession: ZoneManager no ofrece el viaje a la zona de entrenamiento.")
		return false
	var entrada: Variant = await gestor_zonas.call(
		"entrar_zona_entrenamiento",
		"res://scenes/world/interiors/barracks_training_arena.tscn",
		"entrenamiento:combate"
	)
	if not bool(entrada):
		push_warning("BarracksTrainingSession: ZoneManager no pudo abrir la arena.")
		return false
	_arena_root = gestor_zonas.call("obtener_zona_actual") as Node2D
	if not is_instance_valid(_arena_root):
		push_error("BarracksTrainingSession: la zona de entrenamiento no quedó activa.")
		return false
	_arena_root.process_mode = Node.PROCESS_MODE_ALWAYS
	var spawn := _arena_root.get_node_or_null("PlayerSpawn") as Node2D
	if not is_instance_valid(spawn):
		push_error("BarracksTrainingSession: falta PlayerSpawn en la escena de arena.")
		return false
	_jugador.global_position = spawn.global_position
	_jugador.process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(_camara_principal):
		_camara_principal.enabled = true
		_camara_principal.limit_enabled = false
		_camara_principal.make_current()
		_camara_principal.reset_smoothing()
		_camara_principal.global_position = _jugador.global_position
	return true

func _crear_muro_arena(posicion: Vector2, tamano: Vector2) -> void:
	var muro := StaticBody2D.new()
	muro.position = posicion
	muro.collision_layer = 1
	muro.collision_mask = 0
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = tamano
	colision.shape = forma
	muro.add_child(colision)
	_arena_root.add_child(muro)


func _crear_interfaz() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -220.0
	panel.offset_right = 220.0
	panel.offset_top = 12.0
	panel.offset_bottom = 54.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.z_index = 100
	add_child(panel)
	PIXEL_UI_THEME.apply(panel, false)
	var fondo_flotante: StyleBoxTexture = PIXEL_UI_THEME.floating_surface_style()
	if fondo_flotante != null:
		panel.add_theme_stylebox_override("panel", fondo_flotante)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	panel.add_child(fila)

	_vida_jugador_label = ProgressBar.new()
	_vida_jugador_label.name = "PlayerHealthBar"
	_vida_jugador_label.custom_minimum_size = Vector2(112.0, 14.0)
	_vida_jugador_label.size = Vector2(112.0, 14.0)
	_vida_jugador_label.min_value = 0.0
	_vida_jugador_label.max_value = maxf(1.0, float(_jugador.get("max_health")))
	_vida_jugador_label.value = float(_jugador.get("health"))
	fila.add_child(_vida_jugador_label)
	PIXEL_UI_THEME.apply(_vida_jugador_label, false)
	_actualizar_vida_jugador()

	if _zlish_temporal or _criatura_ia_temporal:
		_nombre_zlish = Label.new()
		_nombre_zlish.text = _nombre_contrincante_actual.to_upper()
		_nombre_zlish.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_nombre_zlish.add_theme_font_size_override("font_size", 10)
		fila.add_child(_nombre_zlish)

		_barra_vida_zlish = ProgressBar.new()
		_barra_vida_zlish.name = "OpponentHealthBar"
		_barra_vida_zlish.custom_minimum_size = Vector2(112.0, 14.0)
		_barra_vida_zlish.size = Vector2(112.0, 14.0)
		_barra_vida_zlish.min_value = 0.0
		_barra_vida_zlish.max_value = maxf(1.0, float(_contrincante.max_health))
		_barra_vida_zlish.value = clampf(float(_contrincante.health), 0.0, _barra_vida_zlish.max_value)
		fila.add_child(_barra_vida_zlish)
		PIXEL_UI_THEME.apply(_barra_vida_zlish, false)
		if not _contrincante.health_changed.is_connected(_al_cambiar_vida_contrincante):
			_contrincante.health_changed.connect(_al_cambiar_vida_contrincante)

	var terminar := Button.new()
	terminar.text = "Salir"
	terminar.custom_minimum_size = Vector2(76.0, 26.0)
	terminar.pressed.connect(finalizar)
	fila.add_child(terminar)
	PIXEL_UI_THEME.apply(terminar, false)
	_actualizar_barra_vida_zlish()


func _process(delta: float) -> void:
	if _finalizando:
		return
	if not is_instance_valid(_jugador):
		finalizar()
		return
	if _modo_oleadas and is_instance_valid(_contrincante) and not _contrincante.is_alive:
		_contrincante.queue_free()
		_contrincante = null
		_espera_siguiente_oleada = 1.25
		return
	if _modo_oleadas and not is_instance_valid(_contrincante):
		if int(_jugador.get("health")) <= 1:
			_finalizar_con_resultado("Entrenamiento terminado. Puedes volver a intentarlo.")
			return
		_espera_siguiente_oleada -= delta
		if _espera_siguiente_oleada <= 0.0:
			if _enemigo_oleada_actual >= _enemigos_oleada_total:
				_oleada_actual += 1
				_enemigo_oleada_actual = 0
				_enemigos_oleada_total = _oleada_actual
			_espera_siguiente_oleada = 1.25
			if not _crear_siguiente_enemigo_oleadas() and not _finalizando:
				_finalizar_con_resultado("No se pudo continuar la siguiente oleada.")
		return
	if not is_instance_valid(_contrincante):
		finalizar()
		return
	# Sincronizar antes de evaluar la muerte para que la barra llegue a cero
	# incluso en el último frame del combate.
	_actualizar_barra_vida_zlish()
	if not _jugador.get("is_alive") or (not _modo_manqui and not _contrincante.is_alive):
		_finalizar_con_resultado("Entrenamiento finalizado.")
		return

	_actualizar_vida_jugador()
	if _zlish_temporal:
		_procesar_combate_zlish(delta)
		_actualizar_barra_vida_zlish()
	elif _criatura_ia_temporal:
		_actualizar_barra_vida_zlish()
		if not _modo_oleadas and _contrincante.health <= 1:
			_finalizar_con_resultado("¡Entrenamiento completado! Has superado al Zlish.")
			return
		if int(_jugador.get("health")) <= 1:
			_finalizar_con_resultado("Entrenamiento terminado. Puedes volver a intentarlo.")
			return
	elif _jugador.global_position.distance_to(_posicion_inicio_jugador) > 1200.0:
		finalizar()


func _actualizar_vida_jugador() -> void:
	if not is_instance_valid(_vida_jugador_label) or not is_instance_valid(_jugador):
		return
	var vida_maxima := maxf(1.0, float(_jugador.get("max_health")))
	_vida_jugador_label.max_value = vida_maxima
	_vida_jugador_label.value = clampf(float(_jugador.get("health")), 0.0, vida_maxima)


func _procesar_combate_zlish(delta: float) -> void:
	var distancia := _contrincante.global_position.distance_to(_jugador.global_position)
	if _preparacion_ataque_zlish > 0.0:
		_preparacion_ataque_zlish = maxf(0.0, _preparacion_ataque_zlish - delta)
		if _preparacion_ataque_zlish <= 0.0:
			_resolver_ataque_zlish()
		return

	if distancia > 58.0:
		var destino := _jugador.global_position
		var nueva_posicion := _contrincante.global_position.move_toward(destino, _velocidad_zlish * delta)
		_contrincante.global_position = _limitar_a_arena(nueva_posicion)
		_contrincante.modulate = Color.WHITE
		return

	_enfriamiento_zlish = maxf(0.0, _enfriamiento_zlish - delta)
	if _enfriamiento_zlish <= 0.0:
		_iniciar_ataque_zlish()


func _iniciar_ataque_zlish() -> void:
	_ataque_zlish_actual = _ataque_zlish_siguiente
	_ataque_zlish_siguiente = 1 - _ataque_zlish_siguiente
	_preparacion_ataque_zlish = 0.72
	# La anticipación se comunica con la postura y el cambio visual del Zlish.
	_contrincante.modulate = Color("#F0C18D")


func _resolver_ataque_zlish() -> void:
	_contrincante.modulate = Color.WHITE
	var distancia := _contrincante.global_position.distance_to(_jugador.global_position)
	if _ataque_zlish_actual == 0:
		var direccion := _contrincante.global_position.direction_to(_jugador.global_position)
		var avance := _contrincante.global_position + direccion * 28.0
		_contrincante.global_position = _limitar_a_arena(avance)
		distancia = _contrincante.global_position.distance_to(_jugador.global_position)
		if distancia <= 62.0:
			_aplicar_danio_entrenamiento(ZLISH_DANO_EMBESTIDA)
	else:
		if distancia <= 82.0:
			_aplicar_danio_entrenamiento(ZLISH_DANO_SACUDIDA)
	_enfriamiento_zlish = 1.65


func _aplicar_danio_entrenamiento(cantidad: int) -> void:
	if not is_instance_valid(_jugador) or not _jugador.has_method("take_damage"):
		return
	# El entrenamiento no puede dejar al jugador muerto; su estado se restaura al salir.
	var vida_actual := int(_jugador.get("health"))
	var dano_seguro := mini(cantidad, maxi(vida_actual - 1, 0))
	if dano_seguro > 0:
		_jugador.call("take_damage", dano_seguro, "Entrenamiento/Zlish")


func _limitar_a_arena(posicion_global: Vector2) -> Vector2:
	if not is_instance_valid(_arena_root):
		return posicion_global
	var local := _arena_root.to_local(posicion_global)
	local.x = clampf(local.x, -ARENA_HALF_SIZE.x + 22.0, ARENA_HALF_SIZE.x - 22.0)
	local.y = clampf(local.y, -ARENA_HALF_SIZE.y + 22.0, ARENA_HALF_SIZE.y - 22.0)
	return _arena_root.to_global(local)


func _al_cambiar_vida_contrincante(vida_actual: int, vida_maxima: int) -> void:
	if not is_instance_valid(_barra_vida_zlish):
		return
	_barra_vida_zlish.max_value = maxf(1.0, float(vida_maxima))
	_barra_vida_zlish.value = clampf(float(vida_actual), 0.0, _barra_vida_zlish.max_value)


func _actualizar_barra_vida_zlish() -> void:
	if not (_zlish_temporal or _criatura_ia_temporal) or not is_instance_valid(_contrincante):
		return
	if not is_instance_valid(_barra_vida_zlish):
		return
	# El polling cubre cambios de vida externos; la señal actualiza al instante.
	_al_cambiar_vida_contrincante(_contrincante.health, _contrincante.max_health)


func _finalizar_con_resultado(mensaje: String) -> void:
	if _finalizando:
		return
	_mensaje_resultado = mensaje
	if not mensaje.is_empty():
		Events.notification_pushed.emit(mensaje)
	finalizar()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		finalizar()
		get_viewport().set_input_as_handled()


func finalizar() -> void:
	if _finalizando:
		return
	_finalizando = true

	if is_instance_valid(_jugador):
		# El jugador nunca abandona Entities/Player durante la sesión.
		# Mantener al jugador inmóvil mientras ZoneManager reconstruye la zona
		# original; su posición y velocidad se restauran al terminar el viaje.
		_jugador.process_mode = Node.PROCESS_MODE_DISABLED
		if _jugador is Player:
			var jugador := _jugador as Player
			jugador.move_speed = _velocidad_jugador_original
			jugador.stamina = _stamina_jugador_original
			if jugador.eterium.vida_eterium_compartidos():
				jugador.eterium.establecer_mana(_mana_jugador_original)
			else:
				jugador.restaurar_estado_vital(_vida_jugador_original, true, _mana_jugador_original)

	if is_instance_valid(_contrincante):
		# Tanto los rivales temporales como las copias de criaturas del mundo
		# pertenecen a la arena; ZoneManager descargará esta escena al regresar.
		_contrincante.queue_free()

	if get_tree().paused != _pausa_previa:
		get_tree().paused = _pausa_previa
	if is_instance_valid(_world_generator):
		_world_generator.process_mode = _world_generator_mode_original
		_world_generator.set_process(_world_generator_process_original)
		_world_generator.set_physics_process(_world_generator_physics_original)
	if is_instance_valid(_camara_principal):
		_camara_principal.limit_left = int(_camara_limits_original.get("left", _camara_principal.limit_left))
		_camara_principal.limit_top = int(_camara_limits_original.get("top", _camara_principal.limit_top))
		_camara_principal.limit_right = int(_camara_limits_original.get("right", _camara_principal.limit_right))
		_camara_principal.limit_bottom = int(_camara_limits_original.get("bottom", _camara_principal.limit_bottom))
		_camara_principal.limit_enabled = _camara_limit_enabled_original
		_camara_principal.enabled = _camara_enabled_original
		if _camara_enabled_original:
			_camara_principal.make_current()
			_camara_principal.reset_smoothing()
			_camara_principal.global_position = _jugador.global_position if is_instance_valid(_jugador) else _posicion_inicio_jugador
	# ZoneManager descarga la arena y reconstruye la zona de origen. No
	# eliminar la escena activa desde la sesión ni conservar nodos de esa zona.
	var gestor_zonas := get_tree().get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor_zonas) and gestor_zonas.has_method("salir_zona_entrenamiento"):
		var regreso: Variant = await gestor_zonas.call("salir_zona_entrenamiento")
		if not bool(regreso):
			push_warning("BarracksTrainingSession: no se pudo completar el regreso a la zona de origen.")
	# La transición puede reconstruir el nodo Player. Usar la referencia activa
	# del grupo evita dejar el personaje nuevo en el spawn de Torres.
	var jugador_restaurado := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador_restaurado):
		_jugador = jugador_restaurado
		_jugador.global_position = _posicion_inicio_jugador
		if _jugador is CharacterBody2D:
			(_jugador as CharacterBody2D).velocity = _velocidad_jugador_original_vector
		_jugador.process_mode = _jugador_process_mode_original
	_limpiar_arena()
	queue_free()


func _limpiar_arena() -> void:
	_arena_root = null
