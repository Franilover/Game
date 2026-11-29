extends Node
class_name CutsceneDirector

## Reproduce secuencias declarativas usando los sistemas existentes.
## Cada paso es un Dictionary; las secuencias pueden venir de archivos,
## misiones o datos remotos sin acoplar el director a Supabase.

signal cinematica_iniciada(clave: String)
signal cinematica_finalizada(clave: String)
signal evento_solicitado(evento: String, datos: Dictionary)

var _player: Player = null
var _dialogue: DialogueSystem = null
var _camera: Camera2D = null
var _ocupado: bool = false
var _generacion: int = 0
var _clave_actual: String = ""
var _tween_camara: Tween = null
var _zoom_original := Vector2.ONE
var _offset_original := Vector2.ZERO
var _estado_ui_cinematica: Array[Dictionary] = []
var _estado_npcs_cinematica: Dictionary = {}
var _estado_sprites_cinematica: Dictionary = {}
var _tween_fundido: Tween = null
var _capa_fundido: CanvasLayer = null
var _panel_fundido: ColorRect = null
var _cancelando: bool = false
var _tweens_actores: Array[Tween] = []
var _posicion_jugador_inicio := Vector2.ZERO
var _velocidad_jugador_inicio := Vector2.ZERO
var _jugador_movido_cinematica: bool = false
var _estado_rutas_npc: Dictionary = {}
var _modo_cinematica: String = "planeada"
var _pausa_previa: bool = false
var _process_mode_dialogo_previo: int = Node.PROCESS_MODE_INHERIT
var _process_mode_panel_dialogo_previo: int = Node.PROCESS_MODE_INHERIT
var _seguimiento_camara_npcs: Array[String] = []
var _zoom_seguimiento_base: float = 1.0
var _margen_encuadre_seguimiento: float = 76.0


func configurar(player: Player, dialogue: DialogueSystem, camera: Camera2D = null) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = player
	_dialogue = dialogue
	_camera = camera
	if is_instance_valid(_camera):
		_zoom_original = _camera.zoom
		_offset_original = _camera.offset


func _input(event: InputEvent) -> void:
	if not _ocupado or not event is InputEventKey:
		return
	var tecla := event as InputEventKey
	if not tecla.pressed or tecla.echo or (tecla.keycode != KEY_ESCAPE and tecla.physical_keycode != KEY_ESCAPE):
		return
	get_viewport().set_input_as_handled()
	cancelar()


func _process(delta: float) -> void:
	if _modo_cinematica != "en_vivo" or _seguimiento_camara_npcs.is_empty() or not is_instance_valid(_camera):
		return
	var posiciones: Array[Vector2] = []
	for nombre in _seguimiento_camara_npcs:
		var npc := _buscar_npc(nombre)
		if is_instance_valid(npc) and npc.is_visible_in_tree() and npc.is_alive:
			posiciones.append(npc.global_position)
	if posiciones.is_empty():
		return

	var limites := Rect2(posiciones[0], Vector2.ZERO)
	for indice in range(1, posiciones.size()):
		limites = limites.expand(posiciones[indice])
	var centro := limites.get_center()
	var tamano_necesario := limites.size + Vector2.ONE * _margen_encuadre_seguimiento * 2.0
	var tamano_viewport := get_viewport().get_visible_rect().size
	var zoom_ajustado := _zoom_seguimiento_base
	if tamano_necesario.x > 0.0 and tamano_necesario.y > 0.0 and tamano_viewport.x > 0.0 and tamano_viewport.y > 0.0:
		var zoom_horizontal := tamano_viewport.x / tamano_necesario.x
		var zoom_vertical := tamano_viewport.y / tamano_necesario.y
		zoom_ajustado = minf(_zoom_seguimiento_base, minf(zoom_horizontal, zoom_vertical))
	zoom_ajustado = clampf(zoom_ajustado, 0.5, maxf(0.5, _zoom_seguimiento_base))

	var factor := clampf(delta * 4.5, 0.0, 1.0)
	_camera.global_position = _camera.global_position.lerp(centro, factor)
	_camera.zoom = _camera.zoom.lerp(Vector2.ONE * zoom_ajustado, clampf(delta * 2.8, 0.0, 1.0))


func _normalizar_modo_cinematica(_tipo: String) -> String:
	# El mundo se congela y la secuencia se reproduce sobre una instantánea.
	return "planeada"


func esta_activo() -> bool:
	return _ocupado


func obtener_clave_actual() -> String:
	return _clave_actual


func _resolver_parametros_cinematica(valor: Variant, parametros: Dictionary) -> Variant:
	if valor is String:
		var texto := str(valor)
		for nombre in parametros:
			texto = texto.replace("{{%s}}" % str(nombre), str(parametros[nombre]))
		return texto
	if valor is Dictionary:
		var diccionario: Dictionary = {}
		for clave in valor:
			diccionario[clave] = _resolver_parametros_cinematica(valor[clave], parametros)
		return diccionario
	if valor is Array:
		var lista: Array = []
		for elemento in valor:
			lista.append(_resolver_parametros_cinematica(elemento, parametros))
		return lista
	return valor


## Ejecuta una secuencia .tres/.res, valida sus pasos y resuelve marcadores {{parametro}}.
func ejecutar_recurso(
	secuencia: CutsceneSequence,
	parametros: Dictionary = {},
	tipo_override: String = "",
	dialogo_extra: Dictionary = {}
) -> bool:
	if not is_instance_valid(secuencia):
		push_warning("CutsceneDirector: el recurso de secuencia no es válido.")
		return false
	var errores := secuencia.validar()
	if not errores.is_empty():
		for error in errores:
			push_warning("CutsceneDirector [%s]: %s" % [secuencia.clave, error])
		return false
	for nombre_requerido in secuencia.parametros_requeridos:
		if not parametros.has(nombre_requerido):
			push_warning("CutsceneDirector [%s]: falta el parámetro '%s'." % [secuencia.clave, nombre_requerido])
			return false
	var modo_ejecucion := tipo_override.strip_edges()
	if modo_ejecucion.is_empty():
		modo_ejecucion = secuencia.modo
	var pasos_variant: Variant = _resolver_parametros_cinematica(secuencia.pasos, parametros)
	if not pasos_variant is Array:
		push_warning("CutsceneDirector [%s]: los pasos resueltos no forman una lista." % secuencia.clave)
		return false
	var pasos_resueltos: Array = pasos_variant
	if not dialogo_extra.is_empty():
		var datos_dialogo_variant: Variant = dialogo_extra.get("datos", {})
		if datos_dialogo_variant is Dictionary and not (datos_dialogo_variant as Dictionary).is_empty():
			pasos_resueltos.append({
				"tipo": "dialogo",
				"npc": str(dialogo_extra.get("npc", "")),
				"datos": (datos_dialogo_variant as Dictionary).duplicate(true)
			})
	var clave_resuelta := str(_resolver_parametros_cinematica(secuencia.clave, parametros))
	return await ejecutar(clave_resuelta, pasos_resueltos, modo_ejecucion)


func ejecutar(clave: String, pasos: Array, tipo: String = "planeada") -> bool:
	var clave_limpia := clave.strip_edges()
	if _ocupado or clave_limpia.is_empty() or pasos.is_empty():
		return false
	if not is_instance_valid(_player) or not is_instance_valid(_dialogue):
		push_warning("CutsceneDirector: faltan Player o DialogueSystem.")
		return false

	_generacion += 1
	var generacion_actual := _generacion
	_ocupado = true
	_cancelando = false
	_tweens_actores.clear()
	_jugador_movido_cinematica = false
	_estado_rutas_npc.clear()
	# El zoom y offset originales se capturan en configurar(). No volver a
	# capturarlos aquí: una escena anterior no debe contaminar el siguiente retorno.
	_clave_actual = clave_limpia
	_modo_cinematica = _normalizar_modo_cinematica(tipo)
	if _modo_cinematica == "planeada":
		_pausa_previa = get_tree().paused
		_process_mode_dialogo_previo = _dialogue.process_mode
		_dialogue.process_mode = Node.PROCESS_MODE_ALWAYS
		if is_instance_valid(_dialogue.dialogue_panel):
			_process_mode_panel_dialogo_previo = _dialogue.dialogue_panel.process_mode
			_dialogue.dialogue_panel.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
	if not is_in_group("modal_ui"):
		add_to_group("modal_ui")
	_capturar_y_ocultar_ui()
	if _modo_cinematica == "planeada":
		_congelar_npcs_del_mundo()
	cinematica_iniciada.emit(_clave_actual)

	for indice_paso in range(pasos.size()):
		if generacion_actual != _generacion:
			return false
		var paso_variant: Variant = pasos[indice_paso]
		if not paso_variant is Dictionary:
			continue
		var paso := paso_variant as Dictionary
		var tipo_paso := str(paso.get("tipo", "")).strip_edges().to_lower()

		match tipo_paso:
			"dialogo":
				var datos_variant: Variant = paso.get("datos", paso)
				if not datos_variant is Dictionary:
					continue
				var dialogo_abierto := false
				_dialogue.configurar_estilo_cinematica(true)
				if paso.has("npc"):
					var fuente_dialogo := _buscar_npc(str(paso.get("npc", "")))
					if _modo_cinematica == "planeada" and is_instance_valid(fuente_dialogo):
						_guardar_estado_npc(fuente_dialogo)
						fuente_dialogo.show()
					dialogo_abierto = _dialogue.abrir(datos_variant as Dictionary, fuente_dialogo, true)
				else:
					dialogo_abierto = _dialogue.abrir(datos_variant as Dictionary)
				if dialogo_abierto:
					await _dialogue.dialogue_finished
					if generacion_actual != _generacion:
						return false
			"esperar":
				var duracion := clampf(float(paso.get("segundos", 0.5)), 0.0, 60.0)
				var variacion := clampf(float(paso.get("variacion", 0.0)), 0.0, 2.0)
				if variacion > 0.0:
					duracion = clampf(duracion + randf_range(-variacion, variacion), 0.0, 60.0)
				if duracion > 0.0:
					await get_tree().create_timer(duracion).timeout
					if generacion_actual != _generacion:
						return false
			"camara":
				# El encuadre puede seguir avanzando mientras se prepara el diálogo.
				var dialogo_pendiente := _hay_dialogo_pendiente(pasos, indice_paso + 1)
				var tween_camara: Tween = _ejecutar_movimiento_camara(paso)
				if (not dialogo_pendiente or bool(paso.get("esperar", false))) and is_instance_valid(tween_camara):
					await tween_camara.finished
				if generacion_actual != _generacion:
					return false
			"gesto_npc":
				if _hay_dialogo_pendiente(pasos, indice_paso + 1):
					var tween_gesto := _crear_tween_gesto_npc(paso)
					if tween_gesto != null:
						_tweens_actores.append(tween_gesto)
				else:
					await _ejecutar_gesto_npc(paso)
				if generacion_actual != _generacion:
					return false
			"acciones_simultaneas":
				if _hay_dialogo_pendiente(pasos, indice_paso + 1):
					_iniciar_acciones_simultaneas(paso)
				else:
					await _ejecutar_acciones_simultaneas(paso)
				if generacion_actual != _generacion:
					return false
			"mirar_npc":
				_ejecutar_mirar_npc(paso)
			"orientar_grupo":
				_ejecutar_orientar_grupo(paso)
			"gesto_grupo":
				if _hay_dialogo_pendiente(pasos, indice_paso + 1):
					_iniciar_gesto_grupo(paso)
				else:
					await _ejecutar_gesto_grupo(paso)
				if generacion_actual != _generacion:
					return false
			"interrupcion":
				if _hay_dialogo_pendiente(pasos, indice_paso + 1):
					_iniciar_interrupcion(paso)
				else:
					await _ejecutar_interrupcion(paso)
				if generacion_actual != _generacion:
					return false
			"incorporar_npc":
				await _ejecutar_entrada_social(paso, generacion_actual)
				if generacion_actual != _generacion:
					return false
			"retirar_npc":
				await _ejecutar_salida_social(paso, generacion_actual)
				if generacion_actual != _generacion:
					return false
			"fundido":
				await _ejecutar_fundido(paso)
				if generacion_actual != _generacion:
					return false
			"temblor_camara":
				await _ejecutar_temblor_camara(paso)
				if generacion_actual != _generacion:
					return false
			"preparar_npc":
				if _modo_cinematica == "planeada":
					_preparar_npc_cinematica(paso)
			"fijar_npc":
				if _modo_cinematica == "planeada":
					_fijar_npc_cinematica(str(paso.get("npc", "")))
			"ruta_npc":
				await _ejecutar_ruta_npc(paso, generacion_actual)
				if generacion_actual != _generacion:
					return false
			"mover_jugador":
				await _ejecutar_ruta_jugador(paso, generacion_actual)
				if generacion_actual != _generacion:
					return false
			"mover_npc":
				await _ejecutar_ruta_npc(paso, generacion_actual)
				if generacion_actual != _generacion:
					return false
			"evento":
				var evento := str(paso.get("clave", "")).strip_edges()
				if not evento.is_empty():
					var datos_evento: Variant = paso.get("datos", {})
					evento_solicitado.emit(evento, datos_evento.duplicate(true) if datos_evento is Dictionary else {})
			"notificacion":
				var mensaje := str(paso.get("texto", "")).strip_edges()
				if not mensaje.is_empty():
					Events.notification_pushed.emit(mensaje)
			_:
				push_warning("CutsceneDirector: tipo de paso desconocido: " + tipo_paso)

	await _restaurar_camara()
	if generacion_actual != _generacion:
		return false
	await _restaurar_fundido()
	if generacion_actual != _generacion:
		return false
	_finalizar()
	return true


func cancelar() -> void:
	if not _ocupado or _cancelando:
		return
	_cancelando = true
	_generacion += 1
	if is_instance_valid(_dialogue) and _dialogue.esta_abierto():
		_dialogue.cerrar()

	# Acelera los tweens hasta completarlos en vez de matarlos: así sus
	# coroutines reciben finished y pueden salir limpiamente por generación.
	var tweens_pendientes: Array[Tween] = []
	for tween in [_tween_camara, _tween_fundido]:
		if is_instance_valid(tween) and tween.is_running():
			tween.set_speed_scale(1000.0)
			tweens_pendientes.append(tween)
	for tween in _tweens_actores:
		if is_instance_valid(tween) and tween.is_running():
			tween.set_speed_scale(1000.0)
			if not tweens_pendientes.has(tween):
				tweens_pendientes.append(tween)
	for tween in tweens_pendientes:
		if is_instance_valid(tween) and tween.is_running():
			await tween.finished

	if _jugador_movido_cinematica and is_instance_valid(_player):
		_player.global_position = _posicion_jugador_inicio
		if _player is CharacterBody2D:
			(_player as CharacterBody2D).velocity = _velocidad_jugador_inicio
	for estado_ruta in _estado_rutas_npc.values():
		var npc_ruta: Creature = estado_ruta.get("nodo") as Creature
		if is_instance_valid(npc_ruta):
			npc_ruta.global_position = estado_ruta.get("posicion", npc_ruta.global_position)
			npc_ruta.velocity = estado_ruta.get("velocity", npc_ruta.velocity)
	_estado_rutas_npc.clear()
	await _restaurar_camara()
	await _restaurar_fundido()
	_finalizar()
	_cancelando = false



func _buscar_npc(clave: String) -> Creature:
	var buscada := clave.strip_edges().to_lower()
	if buscada.is_empty():
		return null
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if not nodo is Creature:
			continue
		var npc := nodo as Creature
		if not is_instance_valid(npc):
			continue
		var nombre := npc.get_nombre().strip_edges().to_lower()
		var nombre_visual := npc.get_nombre_visual().strip_edges().to_lower()
		var id := npc.get_id().strip_edges().to_lower()
		var personaje_id := npc.get_personaje_game_id().strip_edges().to_lower()
		if nombre == buscada or nombre_visual == buscada or id == buscada or personaje_id == buscada:
			return npc
	return null


func _guardar_estado_sprite_cinematica(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	var id := str(sprite.get_instance_id())
	if _estado_sprites_cinematica.has(id):
		return
	_estado_sprites_cinematica[id] = {
		"nodo": sprite,
		"position": sprite.position,
		"scale": sprite.scale,
		"rotation": sprite.rotation,
		"flip_h": sprite.flip_h,
		"flip_v": sprite.flip_v
	}


func _ejecutar_mirar_npc(paso: Dictionary) -> void:
	var npc := _buscar_npc(str(paso.get("npc", "")))
	if not is_instance_valid(npc):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	_guardar_estado_sprite_cinematica(sprite)
	var objetivo := _buscar_npc(str(paso.get("hacia_npc", "")))
	if is_instance_valid(objetivo):
		sprite.flip_h = objetivo.global_position.x < npc.global_position.x
	elif paso.has("izquierda"):
		sprite.flip_h = bool(paso.get("izquierda", false))


func _ejecutar_orientar_grupo(paso: Dictionary) -> void:
	var objetivo := _buscar_npc(str(paso.get("hacia_npc", "")))
	if not is_instance_valid(objetivo):
		return
	var participantes_variant: Variant = paso.get("npcs", [])
	if not participantes_variant is Array:
		return
	for nombre_variant in participantes_variant:
		var npc := _buscar_npc(str(nombre_variant))
		if not is_instance_valid(npc) or npc == objetivo:
			continue
		var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
		if not is_instance_valid(sprite):
			continue
		_guardar_estado_sprite_cinematica(sprite)
		sprite.flip_h = objetivo.global_position.x < npc.global_position.x


## Entrada y salida gradual de un tercer participante en una conversación.
## Se congela su rutina durante la escena y se conserva su punto de salida al restaurar.
func _mover_participante_social(paso: Dictionary, generacion: int, es_salida: bool) -> void:
	var npc := _buscar_npc(str(paso.get("npc", "")))
	if not is_instance_valid(npc):
		return
	_guardar_estado_npc(npc)
	npc.show()
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("actividad_social_activa", false)
	npc.set_meta("acercamiento_social_activo", false)
	var destino := Vector2(
		float(paso.get("x", npc.global_position.x)),
		float(paso.get("y", npc.global_position.y))
	)
	var distancia := npc.global_position.distance_to(destino)
	var duracion := clampf(float(paso.get("duracion", maxf(0.3, distancia / 58.0))), 0.25, 8.0)
	if distancia > 2.0:
		var tween := create_tween()
		_tweens_actores.append(tween)
		tween.set_trans(Tween.TRANS_SINE)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(npc, "global_position", destino, duracion)
		var tween_pasos: Tween = null
		var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
		if is_instance_valid(sprite):
			_guardar_estado_sprite_cinematica(sprite)
			var altura_base := sprite.position.y
			var cantidad_pasos := maxi(1, int(ceil(duracion * 4.0)))
			tween_pasos = create_tween()
			_tweens_actores.append(tween_pasos)
			tween_pasos.set_trans(Tween.TRANS_SINE)
			tween_pasos.set_ease(Tween.EASE_IN_OUT)
			for _paso in range(cantidad_pasos):
				tween_pasos.tween_property(sprite, "position:y", altura_base - 1.2, duracion / float(cantidad_pasos * 2))
				tween_pasos.tween_property(sprite, "position:y", altura_base, duracion / float(cantidad_pasos * 2))
		await tween.finished
		if is_instance_valid(tween_pasos):
			await tween_pasos.finished
	if generacion != _generacion or not is_instance_valid(npc):
		return
	if es_salida:
		var id_estado := str(npc.get_instance_id())
		var estado: Dictionary = _estado_npcs_cinematica.get(id_estado, {})
		if not estado.is_empty():
			estado["posicion"] = destino
			_estado_npcs_cinematica[id_estado] = estado


func _ejecutar_entrada_social(paso: Dictionary, generacion: int) -> void:
	await _mover_participante_social(paso, generacion, false)


func _ejecutar_salida_social(paso: Dictionary, generacion: int) -> void:
	await _mover_participante_social(paso, generacion, true)


## Una interrupción breve: quien escucha toma el turno y los demás cambian
## su atención hacia esa persona. No modifica diálogos ni relaciones.
func _ejecutar_interrupcion(paso: Dictionary) -> void:
	var interrumpe := str(paso.get("interrumpe", "")).strip_edges()
	var interrumpido := str(paso.get("interrumpido", "")).strip_edges()
	var npc_que_interrumpe := _buscar_npc(interrumpe)
	var npc_interrumpido := _buscar_npc(interrumpido)
	if not is_instance_valid(npc_que_interrumpe) or not is_instance_valid(npc_interrumpido):
		return
	if npc_que_interrumpe == npc_interrumpido:
		return

	var oyentes_variant: Variant = paso.get("oyentes", [])
	if oyentes_variant is Array:
		for nombre_variant in oyentes_variant:
			var oyente := _buscar_npc(str(nombre_variant))
			if is_instance_valid(oyente) and oyente != npc_que_interrumpe:
				var sprite_oyente := oyente.get_node_or_null("Sprite2D") as Sprite2D
				if is_instance_valid(sprite_oyente):
					_guardar_estado_sprite_cinematica(sprite_oyente)
					sprite_oyente.flip_h = npc_que_interrumpe.global_position.x < oyente.global_position.x

	var tween_interrumpe := _crear_tween_gesto_npc({
		"npc": interrumpe,
		"gesto": str(paso.get("gesto_interrumpe", "saludar")),
		"duracion": float(paso.get("duracion", 0.5))
	})
	var tween_interrumpido := _crear_tween_gesto_npc({
		"npc": interrumpido,
		"gesto": str(paso.get("gesto_interrumpido", "sorpresa")),
		"duracion": float(paso.get("duracion_reaccion", 0.42))
	})
	for tween in [tween_interrumpe, tween_interrumpido]:
		if is_instance_valid(tween):
			await tween.finished


func _ejecutar_gesto_grupo(paso: Dictionary) -> void:
	var participantes_variant: Variant = paso.get("npcs", [])
	if not participantes_variant is Array:
		return
	var tweens: Array[Tween] = []
	for nombre_variant in participantes_variant:
		var accion := {
			"npc": str(nombre_variant),
			"gesto": str(paso.get("gesto", "asentir")),
			"duracion": float(paso.get("duracion", 0.5))
		}
		var tween := _crear_tween_gesto_npc(accion)
		if tween != null:
			tweens.append(tween)
	for tween in tweens:
		if is_instance_valid(tween):
			await tween.finished


func _crear_tween_gesto_npc(paso: Dictionary) -> Tween:
	var npc := _buscar_npc(str(paso.get("npc", "")))
	if not is_instance_valid(npc):
		return null
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return null
	_guardar_estado_sprite_cinematica(sprite)
	var gesto := str(paso.get("gesto", "asentir")).strip_edges().to_lower()
	var duracion := clampf(float(paso.get("duracion", 0.55)), 0.15, 2.5)
	var posicion_base := sprite.position
	var escala_base := sprite.scale
	var rotacion_base := sprite.rotation
	var tween := create_tween()
	_tweens_actores.append(tween)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	match gesto:
		"asentir":
			tween.tween_property(sprite, "position:y", posicion_base.y - 3.0, duracion * 0.35)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.65)
		"saludar":
			tween.tween_property(sprite, "rotation", rotacion_base - 0.10, duracion * 0.25)
			tween.tween_property(sprite, "rotation", rotacion_base + 0.10, duracion * 0.25)
			tween.tween_property(sprite, "rotation", rotacion_base, duracion * 0.5)
		"trabajar":
			tween.tween_property(sprite, "rotation", rotacion_base - 0.07, duracion * 0.25)
			tween.tween_property(sprite, "rotation", rotacion_base + 0.07, duracion * 0.25)
			tween.tween_property(sprite, "rotation", rotacion_base, duracion * 0.5)
		"sorpresa":
			tween.tween_property(sprite, "scale", escala_base * 1.08, duracion * 0.3)
			tween.tween_property(sprite, "scale", escala_base, duracion * 0.7)
		"negar":
			tween.tween_property(sprite, "rotation", rotacion_base + 0.09, duracion * 0.2)
			tween.tween_property(sprite, "rotation", rotacion_base - 0.09, duracion * 0.2)
			tween.tween_property(sprite, "rotation", rotacion_base, duracion * 0.6)
		"reir":
			tween.tween_property(sprite, "position:y", posicion_base.y - 2.5, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y - 2.0, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.4)
		"triste":
			tween.tween_property(sprite, "position:y", posicion_base.y + 1.5, duracion * 0.35)
			tween.tween_property(sprite, "rotation", rotacion_base + 0.035, duracion * 0.25)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.4)
		"inquieto":
			tween.tween_property(sprite, "rotation", rotacion_base - 0.045, duracion * 0.2)
			tween.tween_property(sprite, "rotation", rotacion_base + 0.045, duracion * 0.2)
			tween.tween_property(sprite, "rotation", rotacion_base, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y - 1.5, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.2)
		"aplaudir":
			tween.tween_property(sprite, "position:y", posicion_base.y - 2.0, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y - 2.0, duracion * 0.2)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.4)
		"encogerse":
			tween.tween_property(sprite, "scale", escala_base * 0.94, duracion * 0.35)
			tween.tween_property(sprite, "scale", escala_base, duracion * 0.65)
		"acomodarse":
			tween.tween_property(sprite, "position:x", posicion_base.x - 1.4, duracion * 0.28)
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.8, duracion * 0.18)
			tween.tween_property(sprite, "position:x", posicion_base.x + 1.1, duracion * 0.28)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.12)
			tween.tween_property(sprite, "position:x", posicion_base.x, duracion * 0.14)
		_:
			tween.tween_property(sprite, "position:y", posicion_base.y - 2.0, duracion * 0.5)
			tween.tween_property(sprite, "position:y", posicion_base.y, duracion * 0.5)
	return tween


func _hay_dialogo_pendiente(pasos: Array, desde: int) -> bool:
	# Los movimientos visuales no deben retrasar el cuadro de diálogo.
	# Sólo una espera explícita o una acción narrativa de transición lo bloquea.
	for indice in range(desde, pasos.size()):
		var paso_variant: Variant = pasos[indice]
		if not paso_variant is Dictionary:
			continue
		var tipo_paso := str((paso_variant as Dictionary).get("tipo", "")).strip_edges().to_lower()
		if tipo_paso == "dialogo":
			return true
		if tipo_paso in ["esperar", "fundido", "ruta_npc", "mover_npc", "mover_jugador", "retirar_npc", "incorporar_npc"]:
			return false
	return false


func _iniciar_acciones_simultaneas(paso: Dictionary) -> void:
	var acciones_variant: Variant = paso.get("acciones", [])
	if not acciones_variant is Array:
		return
	for accion_variant in acciones_variant:
		if not accion_variant is Dictionary:
			continue
		var accion := accion_variant as Dictionary
		match str(accion.get("tipo", "")).strip_edges().to_lower():
			"gesto_npc":
				var tween := _crear_tween_gesto_npc(accion)
				if tween != null:
					_tweens_actores.append(tween)
			"mirar_npc":
				_ejecutar_mirar_npc(accion)


func _iniciar_gesto_grupo(paso: Dictionary) -> void:
	var participantes_variant: Variant = paso.get("npcs", [])
	if not participantes_variant is Array:
		return
	for nombre_variant in participantes_variant:
		var tween := _crear_tween_gesto_npc({
			"npc": str(nombre_variant),
			"gesto": str(paso.get("gesto", "asentir")),
			"duracion": float(paso.get("duracion", 0.5))
		})
		if tween != null:
			_tweens_actores.append(tween)


func _iniciar_interrupcion(paso: Dictionary) -> void:
	var interrumpe := str(paso.get("interrumpe", "")).strip_edges()
	var interrumpido := str(paso.get("interrumpido", "")).strip_edges()
	var npc_que_interrumpe := _buscar_npc(interrumpe)
	var npc_interrumpido := _buscar_npc(interrumpido)
	if not is_instance_valid(npc_que_interrumpe) or not is_instance_valid(npc_interrumpido) or npc_que_interrumpe == npc_interrumpido:
		return
	var oyentes_variant: Variant = paso.get("oyentes", [])
	if oyentes_variant is Array:
		for nombre_variant in oyentes_variant:
			var oyente := _buscar_npc(str(nombre_variant))
			if is_instance_valid(oyente) and oyente != npc_que_interrumpe:
				var sprite_oyente := oyente.get_node_or_null("Sprite2D") as Sprite2D
				if is_instance_valid(sprite_oyente):
					_guardar_estado_sprite_cinematica(sprite_oyente)
					sprite_oyente.flip_h = npc_que_interrumpe.global_position.x < oyente.global_position.x
	for accion in [
		{"npc": interrumpe, "gesto": str(paso.get("gesto_interrumpe", "saludar")), "duracion": float(paso.get("duracion", 0.5))},
		{"npc": interrumpido, "gesto": str(paso.get("gesto_interrumpido", "sorpresa")), "duracion": float(paso.get("duracion_reaccion", 0.42))}
	]:
		var tween := _crear_tween_gesto_npc(accion)
		if tween != null:
			_tweens_actores.append(tween)


func _ejecutar_gesto_npc(paso: Dictionary) -> void:
	var tween := _crear_tween_gesto_npc(paso)
	if tween != null:
		await tween.finished


func _ejecutar_acciones_simultaneas(paso: Dictionary) -> void:
	var acciones_variant: Variant = paso.get("acciones", [])
	if not acciones_variant is Array:
		return
	var tweens: Array[Tween] = []
	for accion_variant in acciones_variant:
		if not accion_variant is Dictionary:
			continue
		var accion := accion_variant as Dictionary
		match str(accion.get("tipo", "")).strip_edges().to_lower():
			"gesto_npc":
				var tween := _crear_tween_gesto_npc(accion)
				if tween != null:
					tweens.append(tween)
			"mirar_npc":
				_ejecutar_mirar_npc(accion)
	for tween in tweens:
		if is_instance_valid(tween):
			await tween.finished


func _crear_panel_fundido() -> void:
	if is_instance_valid(_panel_fundido):
		return
	_capa_fundido = CanvasLayer.new()
	_capa_fundido.name = "CinematicFadeLayer"
	_capa_fundido.layer = 100
	add_child(_capa_fundido)
	_panel_fundido = ColorRect.new()
	_panel_fundido.name = "FadeOverlay"
	_panel_fundido.color = Color(0.0, 0.0, 0.0, 0.0)
	_panel_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_fundido.hide()
	_capa_fundido.add_child(_panel_fundido)


func _ejecutar_fundido(paso: Dictionary) -> void:
	_crear_panel_fundido()
	if not is_instance_valid(_panel_fundido):
		return
	if is_instance_valid(_tween_fundido) and _tween_fundido.is_running():
		_tween_fundido.kill()
	var modo := str(paso.get("modo", "entrada")).strip_edges().to_lower()
	var alpha_objetivo := 1.0 if modo in ["salida", "oscurecer", "cerrar"] else 0.0
	var duracion := clampf(float(paso.get("duracion", 0.55)), 0.0, 4.0)
	if alpha_objetivo > 0.0:
		_panel_fundido.show()
	_tween_fundido = create_tween()
	_tween_fundido.set_trans(Tween.TRANS_SINE)
	_tween_fundido.set_ease(Tween.EASE_IN_OUT)
	_tween_fundido.tween_property(_panel_fundido, "color:a", alpha_objetivo, duracion)
	await _tween_fundido.finished
	if alpha_objetivo <= 0.0 and is_instance_valid(_panel_fundido):
		_panel_fundido.hide()


func _restaurar_fundido() -> void:
	if not is_instance_valid(_panel_fundido):
		return
	if is_instance_valid(_tween_fundido) and _tween_fundido.is_running():
		_tween_fundido.kill()
	if _panel_fundido.color.a <= 0.001:
		_panel_fundido.hide()
		return
	_panel_fundido.show()
	_tween_fundido = create_tween()
	_tween_fundido.set_trans(Tween.TRANS_SINE)
	_tween_fundido.set_ease(Tween.EASE_IN_OUT)
	_tween_fundido.tween_property(_panel_fundido, "color:a", 0.0, 0.35)
	await _tween_fundido.finished
	if is_instance_valid(_panel_fundido):
		_panel_fundido.hide()


func _ejecutar_temblor_camara(paso: Dictionary) -> void:
	if not is_instance_valid(_camera):
		return
	var intensidad := clampf(float(paso.get("intensidad", 2.0)), 0.0, 12.0)
	var duracion := clampf(float(paso.get("duracion", 0.35)), 0.05, 2.0)
	var ciclos := clampi(int(paso.get("ciclos", 3)), 1, 8)
	if is_instance_valid(_tween_camara) and _tween_camara.is_running():
		_tween_camara.kill()
	_tween_camara = create_tween()
	_tween_camara.set_trans(Tween.TRANS_SINE)
	_tween_camara.set_ease(Tween.EASE_IN_OUT)
	for indice in range(ciclos):
		var signo := 1.0 if indice % 2 == 0 else -1.0
		_tween_camara.tween_property(_camera, "offset", _offset_original + Vector2(intensidad * signo, -intensidad * 0.35 * signo), duracion / float(ciclos * 2))
		_tween_camara.tween_property(_camera, "offset", _offset_original + Vector2(-intensidad * signo, intensidad * 0.35 * signo), duracion / float(ciclos * 2))
	_tween_camara.tween_property(_camera, "offset", _offset_original, 0.08)
	await _tween_camara.finished


func _capturar_y_ocultar_ui() -> void:
	_estado_ui_cinematica.clear()
	var ui_root := get_parent().get_node_or_null("UI") if is_instance_valid(get_parent()) else null
	if not is_instance_valid(ui_root):
		for grupo in ["hud", "inventory"]:
			for nodo in get_tree().get_nodes_in_group(grupo):
				_ocultar_elemento_ui(nodo)
		return

	var hud := ui_root.get_node_or_null("HUD")
	for nodo in ui_root.get_children():
		if nodo == hud:
			for elemento_hud in hud.get_children():
				_ocultar_elemento_ui(elemento_hud)
		else:
			_ocultar_elemento_ui(nodo)


func _ocultar_elemento_ui(nodo: Node) -> void:
	if not is_instance_valid(nodo):
		return
	var panel_dialogo: Node = _dialogue.dialogue_panel if is_instance_valid(_dialogue) else null
	var fondo_dialogo: Node = _dialogue._dialogue_background if is_instance_valid(_dialogue) else null
	if nodo == panel_dialogo or nodo == fondo_dialogo:
		return
	if is_instance_valid(panel_dialogo) and nodo.is_ancestor_of(panel_dialogo):
		for hijo in nodo.get_children():
			_ocultar_elemento_ui(hijo)
		return
	if nodo is CanvasItem:
		var item := nodo as CanvasItem
		_estado_ui_cinematica.append({"nodo": item, "visible": item.visible})
		item.hide()


func _congelar_npcs_del_mundo() -> void:
	# Mantiene a cada NPC visible en su posición capturada y detiene sus rutinas.
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		if nodo is Creature and is_instance_valid(nodo):
			_guardar_estado_npc(nodo as Creature)


func _detener_animaciones_rutina_temporales(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	var animaciones: Array[Dictionary] = [
		{
			"tween": "animacion_ocio_exterior_tween",
			"posicion": "animacion_ocio_exterior_posicion",
			"rotacion": "animacion_ocio_exterior_rotacion",
			"claves": ["animacion_ocio_exterior_activa", "animacion_ocio_exterior_posicion", "animacion_ocio_exterior_rotacion", "animacion_ocio_exterior_tween"]
		},
		{
			"tween": "animacion_actividad_interior_tween",
			"posicion": "animacion_actividad_interior_posicion",
			"rotacion": "animacion_actividad_interior_rotacion",
			"escala": "animacion_actividad_interior_escala",
			"claves": ["animacion_actividad_interior_activa", "animacion_actividad_interior_clave", "animacion_actividad_interior_posicion", "animacion_actividad_interior_rotacion", "animacion_actividad_interior_escala", "animacion_actividad_interior_tween"]
		},
		{
			"tween": "animacion_panaderia_tween",
			"posicion": "animacion_panaderia_posicion",
			"rotacion": "animacion_panaderia_rotacion",
			"claves": ["animacion_panaderia_activa", "animacion_panaderia_rol", "animacion_panaderia_posicion", "animacion_panaderia_rotacion", "animacion_panaderia_tween"]
		}
	]
	for animacion in animaciones:
		var clave_tween := str(animacion.get("tween", ""))
		var tween_variant: Variant = npc.get_meta(clave_tween) if npc.has_meta(clave_tween) else null
		if tween_variant is Tween and is_instance_valid(tween_variant):
			(tween_variant as Tween).kill()
		if is_instance_valid(sprite):
			var posicion_clave := str(animacion.get("posicion", ""))
			if npc.has_meta(posicion_clave):
				var posicion: Variant = npc.get_meta(posicion_clave)
				if posicion is Vector2:
					sprite.position = posicion
			var rotacion_clave := str(animacion.get("rotacion", ""))
			if npc.has_meta(rotacion_clave):
				sprite.rotation = float(npc.get_meta(rotacion_clave))
			var escala_clave := str(animacion.get("escala", ""))
			if not escala_clave.is_empty() and npc.has_meta(escala_clave):
				var escala: Variant = npc.get_meta(escala_clave)
				if escala is Vector2:
					sprite.scale = escala
		for clave in animacion.get("claves", []):
			npc.remove_meta(str(clave))


func _guardar_estado_npc(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var id := str(npc.get_instance_id())
	if _estado_npcs_cinematica.has(id):
		return
	_detener_animaciones_rutina_temporales(npc)
	var metas := {}
	for clave in ["rutina_en_edificio", "rutina_en_transito", "actividad_social_activa", "acercamiento_social_activo", "conversacion_npc_bloqueada", "cinematica_npc_activa"]:
		var tenia_meta := npc.has_meta(clave)
		# No llamar get_meta() para claves inexistentes: algunos NPC no inicializan
		# metadatos opcionales y Godot reporta un error si se leen sin existir.
		var valor_meta: Variant = npc.get_meta(clave) if tenia_meta else null
		metas[clave] = {"tenia": tenia_meta, "valor": valor_meta}
	_estado_npcs_cinematica[id] = {
		"nodo": npc, "posicion": npc.global_position, "visible": npc.visible,
		"velocity": npc.velocity, "process_mode": npc.process_mode, "metas": metas
	}
	npc.set_meta("cinematica_npc_activa", true)
	npc.velocity = Vector2.ZERO
	npc.process_mode = Node.PROCESS_MODE_DISABLED


func _preparar_npc_cinematica(paso: Dictionary) -> void:
	var npc := _buscar_npc(str(paso.get("npc", "")))
	if not is_instance_valid(npc):
		return
	_guardar_estado_npc(npc)
	npc.global_position = Vector2(float(paso.get("x", npc.global_position.x)), float(paso.get("y", npc.global_position.y)))
	npc.show()
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("actividad_social_activa", false)
	npc.set_meta("acercamiento_social_activo", false)


func _fijar_npc_cinematica(nombre: String) -> void:
	var npc := _buscar_npc(nombre)
	if is_instance_valid(npc):
		_guardar_estado_npc(npc)


func _ejecutar_ruta_npc(paso: Dictionary, generacion: int) -> void:
	var npc := _buscar_npc(str(paso.get("npc", "")))
	if not is_instance_valid(npc):
		return
	if _modo_cinematica == "planeada":
		_guardar_estado_npc(npc)
		npc.show()
	elif _modo_cinematica == "en_vivo":
		var id_ruta := str(npc.get_instance_id())
		if not _estado_rutas_npc.has(id_ruta):
			_estado_rutas_npc[id_ruta] = {
				"nodo": npc,
				"posicion": npc.global_position,
				"velocity": npc.velocity
			}
	var puntos_variant: Variant = paso.get("puntos", [])
	var puntos: Array = puntos_variant if puntos_variant is Array else []
	if puntos.is_empty() and paso.has("x") and paso.has("y"):
		puntos = [Vector2(float(paso.get("x", 0.0)), float(paso.get("y", 0.0)))]
	for punto_variant in puntos:
		if generacion != _generacion or not is_instance_valid(npc):
			return
		var destino := Vector2.ZERO
		if punto_variant is Vector2:
			destino = punto_variant
		elif punto_variant is Dictionary:
			destino = Vector2(float(punto_variant.get("x", npc.global_position.x)), float(punto_variant.get("y", npc.global_position.y)))
		else:
			continue
		var distancia := npc.global_position.distance_to(destino)
		var duracion := clampf(float(paso.get("duracion_por_tramo", maxf(0.25, distancia / 65.0))), 0.15, 20.0)
		var tween := create_tween()
		_tweens_actores.append(tween)
		tween.set_trans(Tween.TRANS_SINE)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(npc, "global_position", destino, duracion)
		await tween.finished
		if generacion != _generacion:
			return
	var pausa := clampf(float(paso.get("pausa", 0.0)), 0.0, 15.0)
	if pausa > 0.0:
		await get_tree().create_timer(pausa).timeout


func _ejecutar_ruta_jugador(paso: Dictionary, generacion: int) -> void:
	if not is_instance_valid(_player):
		return
	if not _jugador_movido_cinematica:
		_posicion_jugador_inicio = _player.global_position
		_velocidad_jugador_inicio = (_player as CharacterBody2D).velocity if _player is CharacterBody2D else Vector2.ZERO
		_jugador_movido_cinematica = true
	var destino := Vector2(
		float(paso.get("x", _player.global_position.x)),
		float(paso.get("y", _player.global_position.y))
	)
	var distancia := _player.global_position.distance_to(destino)
	var duracion := clampf(float(paso.get("duracion", maxf(0.25, distancia / 90.0))), 0.15, 20.0)
	if _player is CharacterBody2D:
		(_player as CharacterBody2D).velocity = Vector2.ZERO
	var tween := create_tween()
	_tweens_actores.append(tween)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_player, "global_position", destino, duracion)
	await tween.finished
	if generacion == _generacion and is_instance_valid(_player) and _player is CharacterBody2D:
		(_player as CharacterBody2D).velocity = Vector2.ZERO


func _detener_tweens_actores() -> void:
	for tween in _tweens_actores:
		if is_instance_valid(tween) and tween.is_running():
			tween.kill()
	_tweens_actores.clear()


func _restaurar_estado_temporal() -> void:
	_detener_tweens_actores()
	for estado in _estado_npcs_cinematica.values():
		var npc: Creature = estado.get("nodo") as Creature
		if not is_instance_valid(npc):
			continue
		npc.process_mode = int(estado.get("process_mode", Node.PROCESS_MODE_INHERIT))
		npc.global_position = estado.get("posicion", npc.global_position)
		npc.visible = bool(estado.get("visible", true))
		npc.velocity = estado.get("velocity", Vector2.ZERO)
		var metas: Dictionary = estado.get("metas", {})
		for clave in metas:
			var dato: Dictionary = metas[clave]
			if bool(dato.get("tenia", false)):
				npc.set_meta(clave, dato.get("valor"))
			else:
				npc.remove_meta(clave)
	_estado_npcs_cinematica.clear()
	for estado_sprite in _estado_sprites_cinematica.values():
		var sprite: Sprite2D = estado_sprite.get("nodo") as Sprite2D
		if not is_instance_valid(sprite):
			continue
		sprite.position = estado_sprite.get("position", sprite.position)
		sprite.scale = estado_sprite.get("scale", sprite.scale)
		sprite.rotation = float(estado_sprite.get("rotation", sprite.rotation))
		sprite.flip_h = bool(estado_sprite.get("flip_h", sprite.flip_h))
		sprite.flip_v = bool(estado_sprite.get("flip_v", sprite.flip_v))
	_estado_sprites_cinematica.clear()
	for estado_ui in _estado_ui_cinematica:
		var nodo: CanvasItem = estado_ui.get("nodo") as CanvasItem
		if is_instance_valid(nodo):
			nodo.visible = bool(estado_ui.get("visible", true))
	_estado_ui_cinematica.clear()


func _ejecutar_movimiento_camara(paso: Dictionary) -> Tween:
	if not is_instance_valid(_camera):
		return null
	var destino := Vector2(
		float(paso.get("x", _camera.global_position.x)),
		float(paso.get("y", _camera.global_position.y))
	)
	_seguimiento_camara_npcs.clear()
	if _modo_cinematica == "en_vivo":
		var seguimiento_variant: Variant = paso.get("seguir_npcs", [])
		if seguimiento_variant is Array:
			for nombre_variant in seguimiento_variant:
				var nombre := str(nombre_variant).strip_edges()
				if not nombre.is_empty() and not _seguimiento_camara_npcs.has(nombre):
					_seguimiento_camara_npcs.append(nombre)
	var objetivo_path := str(paso.get("objetivo", "")).strip_edges()
	if not objetivo_path.is_empty():
		var objetivo := get_tree().root.get_node_or_null(objetivo_path) as Node2D
		if is_instance_valid(objetivo):
			destino = objetivo.global_position
	var duracion := clampf(float(paso.get("duracion", 0.8)), 0.0, 15.0)
	var zoom_objetivo := float(paso.get("zoom", _camera.zoom.x))
	zoom_objetivo = clampf(zoom_objetivo, 0.5, 5.0)
	_zoom_seguimiento_base = zoom_objetivo
	_margen_encuadre_seguimiento = clampf(float(paso.get("margen_encuadre", 76.0)), 24.0, 220.0)
	if is_instance_valid(_tween_camara) and _tween_camara.is_running():
		_tween_camara.kill()
	_tween_camara = create_tween()
	_tween_camara.set_trans(Tween.TRANS_SINE)
	_tween_camara.set_ease(Tween.EASE_IN_OUT)
	_tween_camara.set_parallel(true)
	if _seguimiento_camara_npcs.is_empty():
		_tween_camara.tween_property(_camera, "global_position", destino, duracion)
	if _seguimiento_camara_npcs.is_empty():
		_tween_camara.tween_property(_camera, "zoom", Vector2.ONE * zoom_objetivo, duracion)
	var offset_objetivo := Vector2(
		float(paso.get("offset_x", _offset_original.x)),
		float(paso.get("offset_y", _offset_original.y))
	)
	_tween_camara.tween_property(_camera, "offset", offset_objetivo, duracion)
	return _tween_camara


func _restaurar_camara() -> void:
	_seguimiento_camara_npcs.clear()
	if not is_instance_valid(_camera) or not is_instance_valid(_player):
		return
	_camera.enabled = true
	_camera.make_current()
	if is_instance_valid(_tween_camara) and _tween_camara.is_running():
		_tween_camara.kill()
	_tween_camara = create_tween()
	_tween_camara.set_trans(Tween.TRANS_SINE)
	_tween_camara.set_ease(Tween.EASE_IN_OUT)
	_tween_camara.set_parallel(true)
	_tween_camara.tween_property(_camera, "global_position", _player.global_position, 0.65)
	_tween_camara.tween_property(_camera, "zoom", _zoom_original, 0.65)
	_tween_camara.tween_property(_camera, "offset", _offset_original, 0.65)
	await _tween_camara.finished
	if is_instance_valid(_camera) and is_instance_valid(_player):
		_camera.global_position = _player.global_position
		_camera.zoom = _zoom_original
		_camera.offset = _offset_original
		_camera.enabled = true
		_camera.make_current()
		_camera.reset_smoothing()


func _finalizar() -> void:
	if not _ocupado:
		return
	_restaurar_estado_temporal()
	if is_instance_valid(_dialogue):
		_dialogue.configurar_estilo_cinematica(false)
	if is_instance_valid(_player):
		# Restablecer también el estado lógico de locomoción, no sólo velocity.
		# Así una acción interrumpida no deja al jugador en RUN/JUMP/DASH.
		_player.locomotion.reiniciar()
		_player._movement_input_direction = Vector2.ZERO
		_player.state = Player.State.IDLE
		if _player is CharacterBody2D:
			(_player as CharacterBody2D).velocity = Vector2.ZERO
	if is_instance_valid(_camera):
		if is_instance_valid(_player):
			_camera.global_position = _player.global_position
		_camera.zoom = _zoom_original
		_camera.offset = _offset_original
		_camera.enabled = true
		_camera.make_current()
		_camera.reset_smoothing()
	if is_instance_valid(_panel_fundido):
		_panel_fundido.color = Color(0.0, 0.0, 0.0, 0.0)
		_panel_fundido.hide()
	if _modo_cinematica == "planeada":
		if is_instance_valid(_dialogue):
			_dialogue.process_mode = _process_mode_dialogo_previo
			if is_instance_valid(_dialogue.dialogue_panel):
				_dialogue.dialogue_panel.process_mode = _process_mode_panel_dialogo_previo
		get_tree().paused = _pausa_previa
	var clave_finalizada := _clave_actual
	_ocupado = false
	_clave_actual = ""
	_modo_cinematica = "planeada"
	_seguimiento_camara_npcs.clear()
	_estado_rutas_npc.clear()
	# El router de gameplay bloquea el movimiento mientras este nodo está
	# en modal_ui. Liberarlo siempre evita dejar la entrada atrapada.
	remove_from_group("modal_ui")
	cinematica_finalizada.emit(clave_finalizada)
