extends CharacterBody3D
class_name FirstPerson3DController

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")

## Controlador FPS para escenas 2.5D: escenario 3D y arte pixel art 2D.

@export_category("Movimiento")
@export_range(0.5, 12.0, 0.1) var velocidad: float = 4.0
@export_range(0.0005, 0.01, 0.0005) var sensibilidad: float = 0.002
@export_range(40.0, 100.0, 1.0) var limite_vertical: float = 85.0
@export var capturar_raton_al_iniciar: bool = true
@export_range(3.0, 8.0, 0.1) var fuerza_salto: float = 5.8
@export_range(1.0, 2.5, 0.05) var multiplicador_gravedad: float = 1.7
@export_range(1.0, 1.8, 0.05) var multiplicador_caida: float = 1.25
@export_range(0.2, 1.0, 0.05) var multiplicador_gravedad_apice: float = 0.75
@export_range(0.3, 2.5, 0.1) var velocidad_apice_salto: float = 1.2
@export_range(10.0, 40.0, 1.0) var velocidad_caida_maxima: float = 22.0
@export_range(0.0, 0.2, 0.01) var tolerancia_borde: float = 0.1
@export_range(0.0, 0.2, 0.01) var buffer_salto: float = 0.12
@export_range(0.2, 1.0, 0.05) var factor_salto_corto: float = 0.48
@export_range(8.0, 60.0, 1.0) var aceleracion_suelo: float = 32.0
@export_range(3.0, 30.0, 1.0) var aceleracion_aire: float = 10.0
@export_range(8.0, 60.0, 1.0) var frenado_suelo: float = 36.0
@export_range(0.0, 12.0, 0.5) var frenado_aire: float = 3.0
@export_range(1.0, 5.0, 0.1) var velocidad_escalada: float = 2.6
@export_range(-30.0, -5.0, 0.5) var altura_reaparicion: float = -12.0

@export_category("Modo 3D Terror")
@export_range(1.0, 3.0, 0.05) var multiplicador_correr_terror: float = 1.5
@export_range(1.0, 60.0, 1.0) var gasto_energia_correr: float = 24.0
@export_range(1.0, 60.0, 1.0) var recuperacion_energia: float = 20.0
@export_range(10.0, 200.0, 5.0) var energia_maxima: float = 100.0

@export_category("Dash")
@export_range(0.05, 0.5, 0.01) var dash_duracion: float = 0.16
@export_range(0.2, 2.0, 0.05) var dash_cooldown: float = 0.8
@export_range(1.2, 4.0, 0.1) var dash_multiplicador: float = 2.8
@export_range(0.0, 12.0, 0.5) var impulso_fov_dash: float = 4.0

@export_category("Aterrizaje")
@export_range(2.0, 12.0, 0.5) var umbral_impacto_aterrizaje: float = 5.0
@export_range(0.02, 0.2, 0.01) var desplazamiento_camara_aterrizaje: float = 0.09

@onready var camara: Camera3D = $Camera3D

var _rotacion_vertical: float = 0.0
var _controlador_objetos: FirstPerson3DItemController = null
var _hud: FirstPerson3DHUD = null
var _temporizador_modal_ui: float = 0.0
var _modal_ui_abierto_cache: bool = false
var _dash_tiempo: float = 0.0
var dash_cooldown_restante: float = 0.0
var _direccion_dash: Vector3 = Vector3.ZERO
var _tiempo_salto_buffer: float = 0.0
var _tiempo_desde_suelo: float = 0.0
var _gravedad: float = 9.8
var _escalando: bool = false
var _posicion_reaparicion: Vector3 = Vector3.ZERO
var energia_actual: float = 100.0
var _modo_terror: bool = false
var _corriendo: bool = false
var _fov_base: float = 75.0
var _posicion_camara_base: Vector3 = Vector3.ZERO
var _intensidad_aterrizaje: float = 0.0


func _ready() -> void:
	add_to_group("first_person_player")
	add_to_group("ui_base_runtime")
	energia_actual = energia_maxima
	aplicar_base_ui()
	_posicion_reaparicion = global_position
	_gravedad = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * multiplicador_gravedad
	if camara == null:
		push_error("FirstPerson3DController: falta Camera3D como hija directa.")
		return
	_fov_base = camara.fov
	_posicion_camara_base = camara.position
	if capturar_raton_al_iniciar:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_controlador_objetos = FirstPerson3DItemController.new()
	_controlador_objetos.name = "FirstPersonItemController"
	camara.add_child(_controlador_objetos)
	_hud = FirstPerson3DHUD.new()
	_hud.name = "FirstPerson3DHUD"
	_hud.configurar(camara, self)
	add_child(_hud)


func configurar_contexto_objetos(inventario: Node, jugador: Node, resolvedor_visual: Object, world_items: Node = null) -> void:
	if is_instance_valid(_controlador_objetos):
		_controlador_objetos.configurar_contexto(inventario, jugador, resolvedor_visual, world_items)


func _unhandled_input(event: InputEvent) -> void:
	if _hay_interfaz_abierta(true):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("primary_action"):
		if is_instance_valid(_controlador_objetos):
			_controlador_objetos.usar_mano("derecha")
		get_viewport().set_input_as_handled()
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("secondary_action"):
		if is_instance_valid(_controlador_objetos):
			_controlador_objetos.usar_mano("izquierda")
		get_viewport().set_input_as_handled()
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("interact"):
		_interactuar_objetivo_3d()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * sensibilidad)
		_rotacion_vertical = clampf(
			_rotacion_vertical - event.relative.y * sensibilidad,
			deg_to_rad(-limite_vertical),
			deg_to_rad(limite_vertical)
		)
		camara.rotation.x = _rotacion_vertical


func _hay_interfaz_abierta(refrescar_modales: bool = false) -> bool:
	if get_tree().paused:
		return true
	var escena_principal := get_tree().current_scene
	if is_instance_valid(escena_principal):
		var inventario := escena_principal.get_node_or_null("UI/Inventory")
		if is_instance_valid(inventario) and bool(inventario.get("_abierto")):
			return true
		var pausa := escena_principal.get_node_or_null("UI/PauseMenu")
		if is_instance_valid(pausa) and bool(pausa.get("abierto")):
			return true
	if refrescar_modales or _temporizador_modal_ui <= 0.0:
		_temporizador_modal_ui = 0.05
		_modal_ui_abierto_cache = false
		for modal in get_tree().get_nodes_in_group("modal_ui"):
			if is_instance_valid(modal) and (not modal is CanvasItem or (modal as CanvasItem).is_visible_in_tree()):
				_modal_ui_abierto_cache = true
				break
	return _modal_ui_abierto_cache


static func puede_consumir_salto_buffer(tiempo_buffer: float, tiempo_desde_suelo: float) -> bool:
	return tiempo_buffer > 0.0 and tiempo_desde_suelo > 0.0


static func calcular_multiplicador_gravedad_salto(velocidad_vertical: float, velocidad_apice: float, factor: float) -> float:
	if velocidad_vertical > 0.0 and velocidad_vertical < maxf(velocidad_apice, 0.0):
		return clampf(factor, 0.2, 1.0)
	return 1.0


static func calcular_fov_objetivo(fov_base: float, dash_activo: bool, incremento: float) -> float:
	return clampf(fov_base + (maxf(incremento, 0.0) if dash_activo else 0.0), 1.0, 179.0)


static func calcular_impulso_salto_al_soltar(velocidad_vertical: float, factor: float) -> float:
	if velocidad_vertical <= 0.0:
		return velocidad_vertical
	return velocidad_vertical * clampf(factor, 0.2, 1.0)


static func calcular_intensidad_impacto_aterrizaje(velocidad_caida: float, umbral: float, maximo: float) -> float:
	var limite_inferior := maxf(umbral, 0.0)
	var limite_superior := maxf(maximo, limite_inferior + 0.01)
	return clampf((maxf(velocidad_caida, 0.0) - limite_inferior) / (limite_superior - limite_inferior), 0.0, 1.0)


static func calcular_velocidad_horizontal(actual: Vector2, objetivo: Vector2, aceleracion: float, delta: float) -> Vector2:
	return actual.move_toward(objetivo, maxf(aceleracion, 0.0) * maxf(delta, 0.0))


func _iniciar_dash(entrada: Vector2) -> void:
	if _modo_terror or dash_cooldown_restante > 0.0:
		return
	if entrada.length_squared() > 0.0001:
		_direccion_dash = (global_basis * Vector3(entrada.x, 0.0, entrada.y)).normalized()
	else:
		_direccion_dash = -global_basis.z
		_direccion_dash.y = 0.0
		_direccion_dash = _direccion_dash.normalized()
	_dash_tiempo = dash_duracion
	dash_cooldown_restante = dash_cooldown


func _physics_process(delta: float) -> void:
	_temporizador_modal_ui = maxf(_temporizador_modal_ui - delta, 0.0)
	if _modo_terror:
		dash_cooldown_restante = 0.0
		_dash_tiempo = 0.0
	else:
		dash_cooldown_restante = maxf(dash_cooldown_restante - delta, 0.0)
		_dash_tiempo = maxf(_dash_tiempo - delta, 0.0)
	_actualizar_fov_camara(delta)
	_actualizar_feedback_aterrizaje(delta)

	if global_position.y < altura_reaparicion:
		global_position = _posicion_reaparicion
		velocity = Vector3.ZERO
		_dash_tiempo = 0.0
		_escalando = false

	if _hay_interfaz_abierta():
		_escalando = false
		velocity.x = move_toward(velocity.x, 0.0, velocidad * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, velocidad * 8.0 * delta)
		if not is_on_floor():
			velocity.y -= _gravedad * delta
		move_and_slide()
		return

	var superficie_escalable := _consultar_superficie_escalable()
	# CTRL conserva la escalada si hay una superficie válida; en suelo libre se usa para correr.
	_escalando = Input.is_key_pressed(KEY_CTRL) and is_instance_valid(superficie_escalable)

	if _escalando:
		if Input.is_action_just_pressed("jump"):
			_escalando = false
			velocity = Vector3.ZERO
			velocity.y = fuerza_salto
		else:
			_actualizar_energia(delta, false)
			var vertical_escalada := Input.get_action_strength("move_up") - Input.get_action_strength("move_down")
			velocity = Vector3(0.0, vertical_escalada * velocidad_escalada, 0.0)
			move_and_slide()
			return

	if Input.is_action_just_pressed("jump"):
		_tiempo_salto_buffer = buffer_salto
	else:
		_tiempo_salto_buffer = maxf(_tiempo_salto_buffer - delta, 0.0)

	if is_on_floor():
		_tiempo_desde_suelo = tolerancia_borde
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		_tiempo_desde_suelo = maxf(_tiempo_desde_suelo - delta, 0.0)
		var aceleracion_vertical := _gravedad
		if velocity.y < 0.0:
			aceleracion_vertical *= multiplicador_caida
		else:
			aceleracion_vertical *= calcular_multiplicador_gravedad_salto(
				velocity.y,
				velocidad_apice_salto,
				multiplicador_gravedad_apice
			)
		velocity.y = maxf(velocity.y - aceleracion_vertical * delta, -velocidad_caida_maxima)

	var entrada := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var solicitar_carrera := _modo_terror and Input.is_key_pressed(KEY_CTRL) and entrada.length_squared() > 0.0001
	_corriendo = solicitar_carrera and energia_actual > 0.0
	# Si la energía se agota, mantener CTRL no la recarga: hay que soltarlo.
	_actualizar_energia(delta, solicitar_carrera)
	if not _modo_terror and Input.is_action_just_pressed("dash"):
		_iniciar_dash(entrada)

	if puede_consumir_salto_buffer(_tiempo_salto_buffer, _tiempo_desde_suelo):
		velocity.y = fuerza_salto
		_tiempo_salto_buffer = 0.0
		_tiempo_desde_suelo = 0.0

	# Soltar el botón durante el ascenso recorta el impulso; mantenerlo conserva
	# la altura completa. La regla es independiente de teclado o mando.
	if Input.is_action_just_released("jump"):
		velocity.y = calcular_impulso_salto_al_soltar(velocity.y, factor_salto_corto)

	if _dash_tiempo > 0.0:
		velocity.x = _direccion_dash.x * velocidad * dash_multiplicador
		velocity.z = _direccion_dash.z * velocidad * dash_multiplicador
	else:
		var direccion := (global_basis * Vector3(entrada.x, 0.0, entrada.y)).normalized()
		var multiplicador_velocidad := multiplicador_correr_terror if _corriendo else 1.0
		var objetivo_horizontal := Vector2(direccion.x, direccion.z) * velocidad * multiplicador_velocidad
		var horizontal_actual := Vector2(velocity.x, velocity.z)
		var aceleracion_horizontal := aceleracion_suelo if is_on_floor() else aceleracion_aire
		if entrada.length_squared() > 0.0001:
			horizontal_actual = calcular_velocidad_horizontal(horizontal_actual, objetivo_horizontal, aceleracion_horizontal, delta)
		else:
			var frenado := frenado_suelo if is_on_floor() else frenado_aire
			horizontal_actual = calcular_velocidad_horizontal(horizontal_actual, Vector2.ZERO, frenado, delta)
		velocity.x = horizontal_actual.x
		velocity.z = horizontal_actual.y

	var estaba_en_suelo := is_on_floor()
	var velocidad_caida_antes := maxf(-velocity.y, 0.0)
	move_and_slide()
	if not estaba_en_suelo and is_on_floor():
		_intensidad_aterrizaje = calcular_intensidad_impacto_aterrizaje(
			velocidad_caida_antes,
			umbral_impacto_aterrizaje,
			velocidad_caida_maxima
		)


func aplicar_base_ui() -> void:
	var modo_anterior := _modo_terror
	_modo_terror = UI_BASE_SETTINGS.obtener_modo_experiencia() == UI_BASE_SETTINGS.EXPERIENCIA_TERROR
	if _modo_terror:
		_dash_tiempo = 0.0
		dash_cooldown_restante = 0.0
		energia_actual = clampf(energia_actual, 0.0, energia_maxima)
	elif modo_anterior:
		_corriendo = false


func _actualizar_fov_camara(delta: float) -> void:
	if not is_instance_valid(camara):
		return
	var objetivo := calcular_fov_objetivo(_fov_base, _dash_tiempo > 0.0, impulso_fov_dash)
	# Interpolación exponencial independiente del framerate: breve impulso al
	# acelerar y retorno suave al campo de visión original.
	var suavizado := 1.0 - exp(-12.0 * maxf(delta, 0.0))
	camara.fov = lerpf(camara.fov, objetivo, suavizado)


func _actualizar_feedback_aterrizaje(delta: float) -> void:
	if not is_instance_valid(camara):
		return
	_intensidad_aterrizaje = move_toward(_intensidad_aterrizaje, 0.0, 5.5 * maxf(delta, 0.0))
	var desplazamiento := _intensidad_aterrizaje * desplazamiento_camara_aterrizaje
	var objetivo_y := _posicion_camara_base.y - desplazamiento
	var suavizado := 1.0 - exp(-24.0 * maxf(delta, 0.0))
	camara.position.y = lerpf(camara.position.y, objetivo_y, suavizado)


func _actualizar_energia(delta: float, consumiendo: bool) -> void:
	if not _modo_terror:
		return
	var anterior := energia_actual
	if consumiendo:
		energia_actual = maxf(0.0, energia_actual - gasto_energia_correr * delta)
	else:
		energia_actual = minf(energia_maxima, energia_actual + recuperacion_energia * delta)
	if not is_equal_approx(anterior, energia_actual) and is_instance_valid(_hud) and _hud.has_method("actualizar_energia"):
		_hud.call("actualizar_energia", energia_actual, energia_maxima)


func _consultar_superficie_escalable() -> Node3D:
	if not is_instance_valid(camara) or not is_inside_tree():
		return null
	var inicio := camara.global_position
	var fin := inicio + (-camara.global_basis.z) * 1.6
	var consulta := PhysicsRayQueryParameters3D.create(inicio, fin)
	consulta.collide_with_areas = false
	consulta.collide_with_bodies = true
	consulta.exclude = [get_rid()]
	var impacto := get_world_3d().direct_space_state.intersect_ray(consulta)
	var collider: Variant = impacto.get("collider")
	if collider is Node3D and (collider as Node3D).is_in_group("escalable_3d"):
		return collider as Node3D
	return null


func _interactuar_objetivo_3d() -> void:
	if not is_instance_valid(camara):
		return
	var inicio := camara.global_position
	var fin := inicio + (-camara.global_basis.z) * 2.8
	var consulta := PhysicsRayQueryParameters3D.create(inicio, fin)
	consulta.collide_with_areas = true
	consulta.collide_with_bodies = true
	consulta.exclude = [get_rid()]
	var impacto := get_world_3d().direct_space_state.intersect_ray(consulta)
	var objetivo: Variant = impacto.get("collider")
	if is_instance_valid(objetivo) and objetivo is Node and (objetivo as Node).has_method("interactuar_3d"):
		(objetivo as Node).call("interactuar_3d", self)
