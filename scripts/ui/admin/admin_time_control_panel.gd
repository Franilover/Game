extends RefCounted
class_name AdminTimeControlPanel

## Panel de control del calendario y el avance temporal para cuentas admin.
## Mantiene controles, acciones y actualización visual fuera de AdminInventory.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

var _atmosfera: WorldAtmosphere
var _crear_separador: Callable
var _panel_tiempo: ScrollContainer
var _estado_tiempo: Label
var _estado_tiempo_accion: Label
var _boton_bloqueo_tiempo: Button
var _botones_velocidad_tiempo: Dictionary = {}
var _hora_spin: SpinBox
var _minuto_spin: SpinBox
var _dias_spin: SpinBox
var _estacion_selector: OptionButton
var _anio_spin: SpinBox


func configurar(atmosfera: WorldAtmosphere, crear_separador: Callable) -> void:
	_atmosfera = atmosfera
	_crear_separador = crear_separador


func _obtener_separador_tiempo(texto: String) -> Control:
	var separador: Control = _crear_separador.call(texto)
	return separador


func construir(contenedor: VBoxContainer) -> ScrollContainer:
	_panel_tiempo = ScrollContainer.new()
	_panel_tiempo.name = "TimeControls"
	_panel_tiempo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_tiempo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_tiempo.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_panel_tiempo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_tiempo.visible = false
	contenedor.add_child(_panel_tiempo)

	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 7)
	_panel_tiempo.add_child(columna)

	_estado_tiempo = Label.new()
	_estado_tiempo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_tiempo.add_theme_font_size_override("font_size", 13)
	columna.add_child(_estado_tiempo)

	_boton_bloqueo_tiempo = _crear_boton_tiempo("Bloquear avance del tiempo")
	_boton_bloqueo_tiempo.pressed.connect(_alternar_bloqueo_tiempo)
	columna.add_child(_boton_bloqueo_tiempo)

	columna.add_child(_obtener_separador_tiempo("Velocidad del reloj"))
	var fila_velocidad := HBoxContainer.new()
	fila_velocidad.add_theme_constant_override("separation", 5)
	columna.add_child(fila_velocidad)
	for multiplicador in [1, 10, 60]:
		var boton_velocidad := _crear_boton_tiempo("×%d" % multiplicador)
		boton_velocidad.toggle_mode = true
		boton_velocidad.pressed.connect(_establecer_velocidad_tiempo.bind(multiplicador))
		fila_velocidad.add_child(boton_velocidad)
		_botones_velocidad_tiempo[multiplicador] = boton_velocidad

	columna.add_child(_obtener_separador_tiempo("Hora del día"))
	var fila_hora := HBoxContainer.new()
	fila_hora.add_theme_constant_override("separation", 5)
	columna.add_child(fila_hora)
	_hora_spin = _crear_spin_tiempo(0, 23, 1)
	_minuto_spin = _crear_spin_tiempo(0, 59, 1)
	fila_hora.add_child(_campo_tiempo("Hora", _hora_spin))
	fila_hora.add_child(_campo_tiempo("Minuto", _minuto_spin))
	var aplicar_hora := _crear_boton_tiempo("Aplicar hora")
	aplicar_hora.pressed.connect(_aplicar_hora_tiempo)
	fila_hora.add_child(aplicar_hora)

	var fila_periodo := HBoxContainer.new()
	fila_periodo.add_theme_constant_override("separation", 5)
	columna.add_child(fila_periodo)
	var boton_dia := _crear_boton_tiempo("Mediodía")
	boton_dia.pressed.connect(_establecer_dia_tiempo)
	fila_periodo.add_child(boton_dia)
	var boton_noche := _crear_boton_tiempo("Medianoche")
	boton_noche.pressed.connect(_establecer_noche_tiempo)
	fila_periodo.add_child(boton_noche)

	columna.add_child(_obtener_separador_tiempo("Días"))
	var fila_dias := HBoxContainer.new()
	fila_dias.add_theme_constant_override("separation", 5)
	columna.add_child(fila_dias)
	_dias_spin = _crear_spin_tiempo(1, 36500, 1)
	fila_dias.add_child(_campo_tiempo("Cantidad", _dias_spin))
	var retroceder := _crear_boton_tiempo("Retroceder")
	retroceder.pressed.connect(_desplazar_tiempo.bind(-1))
	fila_dias.add_child(retroceder)
	var avanzar := _crear_boton_tiempo("Avanzar")
	avanzar.pressed.connect(_desplazar_tiempo.bind(1))
	fila_dias.add_child(avanzar)

	columna.add_child(_obtener_separador_tiempo("Estación"))
	var fila_estacion := HBoxContainer.new()
	fila_estacion.add_theme_constant_override("separation", 5)
	columna.add_child(fila_estacion)
	_estacion_selector = OptionButton.new()
	_estacion_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_estacion.add_child(_estacion_selector)
	var aplicar_estacion := _crear_boton_tiempo("Cambiar")
	aplicar_estacion.pressed.connect(_aplicar_estacion_tiempo)
	fila_estacion.add_child(aplicar_estacion)

	columna.add_child(_obtener_separador_tiempo("Año"))
	var fila_anio := HBoxContainer.new()
	fila_anio.add_theme_constant_override("separation", 5)
	columna.add_child(fila_anio)
	_anio_spin = _crear_spin_tiempo(-100000, 100000, 1)
	fila_anio.add_child(_campo_tiempo("Año", _anio_spin))
	var aplicar_anio := _crear_boton_tiempo("Cambiar año")
	aplicar_anio.pressed.connect(_aplicar_anio_tiempo)
	fila_anio.add_child(aplicar_anio)

	_estado_tiempo_accion = Label.new()
	_estado_tiempo_accion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_estado_tiempo_accion)
	return _panel_tiempo


func _crear_spin_tiempo(minimo: float, maximo: float, paso: float) -> SpinBox:
	var control := SpinBox.new()
	control.min_value = minimo
	control.max_value = maximo
	control.step = paso
	control.custom_minimum_size = Vector2(75, 26)
	return control


func _crear_boton_tiempo(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 26)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _campo_tiempo(texto: String, control: Control) -> Control:
	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 10)
	columna.add_child(etiqueta)
	columna.add_child(control)
	return columna


func actualizar() -> void:
	if not is_instance_valid(_estado_tiempo):
		return
	if _atmosfera == null or not is_instance_valid(_atmosfera):
		_estado_tiempo.text = "No se encontró el calendario del mundo."
		_boton_bloqueo_tiempo.disabled = true
		return

	var datos := _atmosfera.obtener_tiempo()
	if not bool(datos.get("calendario_cargado", false)):
		_estado_tiempo.text = "Cargando calendario del mundo..."
		_boton_bloqueo_tiempo.disabled = true
		return

	_estado_tiempo.text = "Día %d · %s · Año %d · %s" % [int(datos.get("dia", 1)), str(datos.get("estacion", "—")), int(datos.get("anio", 0)), str(datos.get("hora", "00:00"))]
	_boton_bloqueo_tiempo.disabled = false
	_boton_bloqueo_tiempo.text = "Reanudar avance del tiempo" if _atmosfera.esta_bloqueado() else "Bloquear avance del tiempo"
	var velocidad_actual := _atmosfera.obtener_multiplicador_tiempo()
	for multiplicador in _botones_velocidad_tiempo:
		var boton_velocidad: Button = _botones_velocidad_tiempo[multiplicador]
		boton_velocidad.button_pressed = int(multiplicador) == velocidad_actual
		boton_velocidad.disabled = false
	var minutos_totales := int(floor(float(datos.get("hora_del_dia", 0.0)) * 60.0))
	_hora_spin.max_value = maxi(0, int(ceil(float(datos.get("horas_por_dia", 24.0)))) - 1)
	_hora_spin.value = int(floor(float(minutos_totales) / 60.0))
	_minuto_spin.value = minutos_totales % 60
	_anio_spin.value = int(datos.get("anio", 0))

	var estacion_actual := str(datos.get("estacion_id", ""))
	_estacion_selector.clear()
	for estacion_variant in _atmosfera.estaciones:
		if not estacion_variant is Dictionary:
			continue
		var estacion := estacion_variant as Dictionary
		var id := str(estacion.get("id", ""))
		var nombre := str(estacion.get("nombre", id))
		if id.is_empty():
			continue
		_estacion_selector.add_item(nombre)
		_estacion_selector.set_item_metadata(_estacion_selector.item_count - 1, id)
		if id == estacion_actual:
			_estacion_selector.select(_estacion_selector.item_count - 1)


func _registrar_accion_tiempo(ok: bool, mensaje: String) -> void:
	_estado_tiempo_accion.text = mensaje if ok else "No se pudo aplicar: " + mensaje
	_actualizar_panel_tiempo()


func _establecer_velocidad_tiempo(multiplicador: int) -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_multiplicador_tiempo(multiplicador)
	var mensaje := "Velocidad del reloj: ×%d." % multiplicador
	_registrar_accion_tiempo(ok, mensaje if ok else "Velocidad no admitida.")


func _alternar_bloqueo_tiempo() -> void:
	if _atmosfera == null:
		return
	if _atmosfera.esta_bloqueado():
		_atmosfera.desbloquear_tiempo()
		_registrar_accion_tiempo(true, "El tiempo vuelve a avanzar.")
	else:
		_atmosfera.bloquear_tiempo()
		_registrar_accion_tiempo(true, "El tiempo quedó bloqueado.")


func _aplicar_hora_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_hora_del_dia(int(_hora_spin.value), int(_minuto_spin.value))
	_registrar_accion_tiempo(ok, "Hora actualizada." if ok else "El calendario aún no está cargado.")


func _establecer_dia_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_dia()
	_registrar_accion_tiempo(ok, "Hora establecida al mediodía." if ok else "El calendario aún no está cargado.")


func _establecer_noche_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_noche()
	_registrar_accion_tiempo(ok, "Hora establecida a medianoche." if ok else "El calendario aún no está cargado.")


func _desplazar_tiempo(direccion: int) -> void:
	if _atmosfera == null:
		return
	var cantidad := maxi(1, int(_dias_spin.value)) * direccion
	var ok := _atmosfera.desplazar_dias(cantidad)
	var mensaje := "Se avanzaron %d días." % cantidad if cantidad > 0 else "Se retrocedieron %d días." % absi(cantidad)
	_registrar_accion_tiempo(ok, mensaje if ok else "El calendario aún no está cargado.")


func _aplicar_estacion_tiempo() -> void:
	if _atmosfera == null or _estacion_selector.selected < 0:
		return
	var id := str(_estacion_selector.get_item_metadata(_estacion_selector.selected))
	var ok := _atmosfera.establecer_estacion(id)
	_registrar_accion_tiempo(ok, "Estación actualizada." if ok else "No se pudo cambiar la estación.")


func _aplicar_anio_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_anio(int(_anio_spin.value))
	_registrar_accion_tiempo(ok, "Año actualizado." if ok else "El calendario aún no está cargado.")