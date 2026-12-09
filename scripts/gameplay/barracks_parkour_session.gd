extends CanvasLayer
class_name BarracksParkourSession

const PARKOUR_SCENE: PackedScene = preload("res://scenes/world/interiors/barracks_parkour_course.tscn")

var _jugador_original: Player
var _padre_original: Node
var _posicion_original := Vector2.ZERO
var _process_mode_original := Node.PROCESS_MODE_INHERIT
var _visible_original := true
var _pausa_previa := false
var _curso: Node2D
var _camara_principal: Camera2D
var _camara_enabled_original := false
var _camara_limit_enabled_original := true
var _camara_limits_original := {}
var _finalizando := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("barracks_training_session")


func iniciar_parkour(jugador: Player, curso_id: String) -> bool:
	if not is_instance_valid(jugador) or get_tree().get_first_node_in_group("barracks_training_session") != self:
		return false
	_jugador_original = jugador
	_padre_original = jugador.get_parent()
	_posicion_original = jugador.global_position
	_process_mode_original = jugador.process_mode
	_visible_original = jugador.visible
	_pausa_previa = get_tree().paused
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
			# El curso tiene su propia cámara. Main no debe seguir moviendo
			# GameCamera mientras el jugador está oculto en el circuito.
			_camara_principal.enabled = false
	jugador.visible = false
	jugador.process_mode = Node.PROCESS_MODE_DISABLED
	# No pausar el SceneTree completo: GameplayInputRouter bloquea todas
	# las entradas si el árbol está pausado.

	_curso = PARKOUR_SCENE.instantiate() as Node2D
	if not is_instance_valid(_curso):
		_restaurar_jugador()
		return false
	_curso.process_mode = Node.PROCESS_MODE_ALWAYS
	# El circuito vive en una zona espacial aislada: no se dibuja sobre el
	# edificio ni comparte sus colisiones, pero el jugador original permanece
	# en su posición y el WorldStreamer no sigue al clon de parkour.
	_curso.global_position = Vector2(100000.0, 100000.0)
	get_tree().root.add_child(_curso)
	if not _curso.has_method("iniciar_curso"):
		_curso.queue_free()
		_curso = null
		_restaurar_jugador()
		return false
	_curso.call("iniciar_curso", curso_id, jugador.apariencia)
	if _curso.has_signal("solicitar_regreso"):
		_curso.connect("solicitar_regreso", finalizar, CONNECT_ONE_SHOT)
	return true


func finalizar() -> void:
	if _finalizando:
		return
	_finalizando = true
	if is_instance_valid(_curso):
		_curso.queue_free()
	_curso = null
	_restaurar_jugador()
	queue_free()


func _restaurar_jugador() -> void:
	if is_instance_valid(_jugador_original):
		_jugador_original.process_mode = _process_mode_original
		_jugador_original.visible = _visible_original
		_jugador_original.global_position = _posicion_original
		_jugador_original.velocity = Vector2.ZERO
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
			_camara_principal.global_position = _jugador_original.global_position
	if get_tree().paused != _pausa_previa:
		get_tree().paused = _pausa_previa
