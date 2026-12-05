extends Node
## SceneManager — autoridad única para cambios de escena.
## La escena de destino se carga en segundo plano mientras la escena actual
## permanece visible; la sustitución sólo ocurre cuando el recurso está listo.

var _current: Node = null
var _cambio_en_curso: bool = false


func go_to(path: String) -> void:
	if _cambio_en_curso:
		push_warning("SceneManager: se ignoró un cambio duplicado → " + path)
		return
	_cambio_en_curso = true
	var tiempo_inicio_ms := Time.get_ticks_msec()
	var estado := ResourceLoader.load_threaded_get_status(path)
	if estado == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var solicitud := ResourceLoader.load_threaded_request(path, "PackedScene", true)
		if solicitud != OK:
			push_error("SceneManager: no se pudo iniciar la carga de '%s' (error %d)." % [path, solicitud])
			_cambio_en_curso = false
			return
	elif estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		print("SceneManager: reutilizando carga en curso → ", path)
	else:
		print("SceneManager: recurso ya preparado → ", path)

	var progreso: Array = []
	while true:
		estado = ResourceLoader.load_threaded_get_status(path, progreso)
		if estado == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if estado == ResourceLoader.THREAD_LOAD_FAILED or estado == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("SceneManager: falló la carga en segundo plano de '%s'." % path)
			_cambio_en_curso = false
			return
		await get_tree().process_frame

	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	print("SceneManager: recurso preparado → ", path, " | ", Time.get_ticks_msec() - tiempo_inicio_ms, " ms")
	if packed == null:
		push_error("SceneManager: el recurso cargado no es una PackedScene → " + path)
		_cambio_en_curso = false
		return

	var escena_anterior: Node = get_tree().current_scene
	if is_instance_valid(_current) and _current != escena_anterior:
		_current.queue_free()
		await _current.tree_exited
	if is_instance_valid(escena_anterior):
		escena_anterior.queue_free()
		await escena_anterior.tree_exited

	var tiempo_instancia_ms := Time.get_ticks_msec()
	_current = packed.instantiate()
	print("SceneManager: instancia creada → ", path, " | ", Time.get_ticks_msec() - tiempo_instancia_ms, " ms")
	var inicio_ready_ms := Time.get_ticks_msec()
	get_tree().root.add_child(_current)
	get_tree().current_scene = _current
	print("SceneManager: _ready y arranque de escena completados → ", path, " | ", Time.get_ticks_msec() - inicio_ready_ms, " ms")
	_cambio_en_curso = false
	Events.scene_changed.emit(path)
