extends RefCounted
class_name MenuMotion

# Transiciones breves y discretas para las superficies principales de la interfaz.
const DURACION_ENTRADA := 0.19
const DURACION_SALIDA := 0.13
const ESCALA_ENTRADA := 0.965
const ESCALA_SALIDA := 0.985
const DESPLAZAMIENTO_Y := 7.0
const DURACION_RESPIRACION := 2.4
const OPACIDAD_REPOSO := 0.97


static func mostrar(panel: Control, fondo: CanvasItem = null) -> void:
	if not is_instance_valid(panel):
		return
	panel.show()
	if is_instance_valid(fondo):
		fondo.show()
	_guardar_estado_base(panel)
	if is_instance_valid(fondo):
		_guardar_estado_base(fondo)
	var escala: Vector2 = panel.get_meta("menu_motion_scale", Vector2.ONE)
	var posicion: Vector2 = panel.get_meta("menu_motion_position", panel.position)
	var opacidad: float = float(panel.get_meta("menu_motion_alpha", 1.0))
	panel.pivot_offset = panel.size * 0.5
	panel.scale = escala * ESCALA_ENTRADA
	var puede_desplazar := not (panel.get_parent() is Container)
	if puede_desplazar:
		panel.position = posicion + Vector2(0.0, DESPLAZAMIENTO_Y)
	panel.modulate.a = 0.0
	var tween := _nuevo_tween(panel)
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", escala, DURACION_ENTRADA)
	if puede_desplazar:
		tween.tween_property(panel, "position", posicion, DURACION_ENTRADA)
	tween.tween_property(panel, "modulate:a", opacidad, DURACION_ENTRADA)
	if is_instance_valid(fondo):
		var alpha_fondo := float(fondo.get_meta("menu_motion_alpha", fondo.modulate.a))
		fondo.modulate.a = 0.0
		tween.tween_property(fondo, "modulate:a", alpha_fondo, DURACION_ENTRADA)
	tween.set_parallel(false)
	tween.tween_callback(_iniciar_vida_estatica.bind(panel))


static func ocultar(panel: Control, fondo: CanvasItem = null, raiz: Control = null, al_finalizar: Callable = Callable()) -> void:
	if not is_instance_valid(panel):
		if is_instance_valid(raiz):
			raiz.hide()
		# El callback puede liberar el bloqueo modal o completar la limpieza
		# del propietario. No debe quedar omitido por una referencia ya inválida.
		if al_finalizar.is_valid():
			al_finalizar.call()
		return
	_guardar_estado_base(panel)
	if is_instance_valid(fondo):
		_guardar_estado_base(fondo)
	_detener_vida_estatica(panel)
	var escala: Vector2 = panel.get_meta("menu_motion_scale", Vector2.ONE)
	var posicion: Vector2 = panel.get_meta("menu_motion_position", panel.position)
	var tween := _nuevo_tween(panel)
	var puede_desplazar := not (panel.get_parent() is Container)
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "scale", escala * ESCALA_SALIDA, DURACION_SALIDA)
	if puede_desplazar:
		tween.tween_property(panel, "position", posicion + Vector2(0.0, 4.0), DURACION_SALIDA)
	tween.tween_property(panel, "modulate:a", 0.0, DURACION_SALIDA)
	if is_instance_valid(fondo):
		tween.tween_property(fondo, "modulate:a", 0.0, DURACION_SALIDA)
	tween.set_parallel(false)
	tween.tween_callback(_finalizar_ocultacion.bind(panel, fondo, raiz, al_finalizar))


static func _guardar_estado_base(nodo: CanvasItem) -> void:
	if nodo.has_meta("menu_motion_alpha"):
		return
	nodo.set_meta("menu_motion_alpha", nodo.modulate.a)
	nodo.set_meta("menu_motion_self_modulate", nodo.self_modulate)
	if nodo is Control:
		var control := nodo as Control
		nodo.set_meta("menu_motion_scale", control.scale)
		nodo.set_meta("menu_motion_position", control.position)


static func _nuevo_tween(nodo: Node) -> Tween:
	if nodo.has_meta("menu_motion_tween"):
		var anterior: Variant = nodo.get_meta("menu_motion_tween")
		if anterior is Tween and (anterior as Tween).is_running():
			(anterior as Tween).kill()
	var tween := nodo.create_tween()
	nodo.set_meta("menu_motion_tween", tween)
	return tween


static func _iniciar_vida_estatica(panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.visible:
		return
	_detener_vida_estatica(panel)
	var base: Color = panel.get_meta("menu_motion_self_modulate", Color.WHITE)
	var tenue := base
	tenue.a *= OPACIDAD_REPOSO
	var tween := panel.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(panel, "self_modulate", tenue, DURACION_RESPIRACION)
	tween.tween_property(panel, "self_modulate", base, DURACION_RESPIRACION)
	panel.set_meta("menu_motion_idle_tween", tween)


static func _detener_vida_estatica(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	if panel.has_meta("menu_motion_idle_tween"):
		var anterior: Variant = panel.get_meta("menu_motion_idle_tween")
		if anterior is Tween and (anterior as Tween).is_running():
			(anterior as Tween).kill()
			panel.remove_meta("menu_motion_idle_tween")
	panel.self_modulate = panel.get_meta("menu_motion_self_modulate", Color.WHITE)


static func _finalizar_ocultacion(panel: Control, fondo: CanvasItem, raiz: Control, al_finalizar: Callable) -> void:
	if is_instance_valid(panel):
		panel.hide()
		panel.scale = panel.get_meta("menu_motion_scale", Vector2.ONE)
		panel.position = panel.get_meta("menu_motion_position", panel.position)
		panel.modulate.a = float(panel.get_meta("menu_motion_alpha", 1.0))
		panel.self_modulate = panel.get_meta("menu_motion_self_modulate", Color.WHITE)
	if is_instance_valid(fondo):
		fondo.hide()
		fondo.modulate.a = float(fondo.get_meta("menu_motion_alpha", 1.0))
	if is_instance_valid(raiz):
		raiz.hide()
	if al_finalizar.is_valid():
		al_finalizar.call()
