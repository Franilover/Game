extends Control
class_name AnvilForgingMinigame

signal resuelto(calidad: String, precision: int, temperatura: float)
signal cancelado

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const YUNQUE_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Yunque.png")
const MARTILLO_TEXTURE: Texture2D = preload("res://assets/art/items/Herramientas/Martillo Forja.png")

const SECUENCIA_ZONAS := [1, 0, 2, 1]
const SECUENCIA_FUERZAS := [2, 1, 2, 0]
const INDICACIONES := [
	"El centro conserva demasiado metal. Arrastra el martillo por el centro.",
	"El borde izquierdo está desigual. Trabaja ese extremo.",
	"El extremo derecho necesita reducirse. Moldea el borde derecho.",
	"La pieza ya tiene forma. Da una pasada suave por el centro."
]

class PiezaForja extends Control:
	var etapa := 0
	var marcas: Array[Vector2] = []
	var deformacion := [0.0, 0.0, 0.0]
	var caliente := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func aplicar_golpe(zona: int, fuerza: int, recorrido: PackedVector2Array) -> void:
		etapa += 1
		deformacion[zona] = minf(1.0, float(deformacion[zona]) + 0.22 * float(fuerza + 1))
		for punto in recorrido:
			marcas.append(punto)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var centro_y := h * 0.57
		var ancho := w * 0.68
		var alto := h * 0.20
		var izquierda := (w - ancho) * 0.5
		var d_izq: float = deformacion[0]
		var d_centro: float = deformacion[1]
		var d_der: float = deformacion[2]
		var punta := 0.0 if etapa == 0 else minf(0.12 + float(etapa) * 0.055, 0.34)
		var puntos := PackedVector2Array([
			Vector2(izquierda, centro_y),
			Vector2(izquierda + ancho * 0.13, centro_y - alto * (0.72 - d_izq * 0.20)),
			Vector2(izquierda + ancho * 0.40, centro_y - alto * (1.0 - d_centro * 0.20)),
			Vector2(izquierda + ancho * 0.72, centro_y - alto * (0.94 - d_der * 0.18)),
			Vector2(izquierda + ancho * (1.0 - punta), centro_y - alto * 0.42),
			Vector2(izquierda + ancho, centro_y),
			Vector2(izquierda + ancho * (1.0 - punta), centro_y + alto * 0.42),
			Vector2(izquierda + ancho * 0.72, centro_y + alto * (0.94 - d_der * 0.18)),
			Vector2(izquierda + ancho * 0.40, centro_y + alto * (1.0 - d_centro * 0.20)),
			Vector2(izquierda + ancho * 0.13, centro_y + alto * (0.72 - d_izq * 0.20))
		])
		draw_colored_polygon(puntos, Color("#8E5130") if caliente else Color("#62504A"))
		draw_polyline(puntos + PackedVector2Array([puntos[0]]), Color("#E9A45B"), 3.0, false)
		var brillo := PackedVector2Array([
			Vector2(izquierda + ancho * 0.12, centro_y - alto * 0.30),
			Vector2(izquierda + ancho * 0.39, centro_y - alto * 0.48),
			Vector2(izquierda + ancho * 0.70, centro_y - alto * 0.43)
		])
		draw_polyline(brillo, Color("#F7C47A"), 3.0, false)
		for marca in marcas:
			draw_circle(marca, 3.0, Color("#F4D18B", 0.75))


var _nombre_pieza := "Punta de hacha de hierro"
var _paso := 0
var _puntos := 0
var _temperatura := 88.0
var _terminado := false
var _arrastrando := false
var _inicio_golpe := Vector2.ZERO
var _posicion_cursor := Vector2.ZERO
var _recorrido := PackedVector2Array()
var _longitud_arrastre := 0.0
var _suma_x_arrastre := 0.0
var _muestras_arrastre := 0
var _barra_temperatura: ProgressBar
var _texto_temperatura: Label
var _texto_paso: Label
var _texto_objetivo: Label
var _texto_estado: Label
var _zona_interaccion: Control
var _pieza_view: PiezaForja
var _imagen_martillo: TextureRect
var _indicadores_paso: Array[ColorRect] = []


func configurar(nombre_pieza: String = "Punta de hacha de hierro") -> void:
	_nombre_pieza = nombre_pieza


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_construir_interfaz()
	_actualizar_interfaz()


func _process(delta: float) -> void:
	if _terminado:
		return
	_temperatura = maxf(0.0, _temperatura - delta * 1.1)
	_actualizar_temperatura()
	if _temperatura <= 10.0:
		_finalizar()


func _construir_interfaz() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.015, 0.012, 0.009, 0.96)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(760.0, get_viewport_rect().size.x - 28.0), minf(490.0, get_viewport_rect().size.y - 20.0))
	panel.set_meta("ui_background_role", "floating")
	centro.add_child(panel)
	PIXEL_UI_THEME.apply(panel, false)

	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)

	var titulo := Label.new()
	titulo.text = "FORJA · " + _nombre_pieza.to_upper()
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
	columna.add_child(titulo)

	var subtitulo := Label.new()
	subtitulo.text = "Mantén el clic y arrastra el martillo sobre el hierro para darle forma."
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitulo.add_theme_font_size_override("font_size", 11)
	columna.add_child(subtitulo)

	var fila_progreso := HBoxContainer.new()
	fila_progreso.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_progreso.add_theme_constant_override("separation", 7)
	columna.add_child(fila_progreso)
	for i in range(SECUENCIA_ZONAS.size()):
		var indicador := ColorRect.new()
		indicador.custom_minimum_size = Vector2(42, 5)
		indicador.color = Color("#78664C") if i > 0 else Color("#D5A45B")
		fila_progreso.add_child(indicador)
		_indicadores_paso.append(indicador)

	var fila_principal := HBoxContainer.new()
	fila_principal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fila_principal.add_theme_constant_override("separation", 14)
	columna.add_child(fila_principal)

	var escenario := PanelContainer.new()
	escenario.custom_minimum_size = Vector2(390, 0)
	escenario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	escenario.size_flags_vertical = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(escenario, false)
	fila_principal.add_child(escenario)

	var escenario_columna := VBoxContainer.new()
	escenario_columna.alignment = BoxContainer.ALIGNMENT_CENTER
	escenario.add_child(escenario_columna)

	var etiqueta := Label.new()
	etiqueta.text = "YUNQUE · ARRASTRA SOBRE EL METAL"
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 10)
	etiqueta.add_theme_color_override("font_color", Color("#BBA27B"))
	escenario_columna.add_child(etiqueta)

	_zona_interaccion = Control.new()
	_zona_interaccion.custom_minimum_size = Vector2(350, 250)
	_zona_interaccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zona_interaccion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_zona_interaccion.mouse_filter = Control.MOUSE_FILTER_STOP
	_zona_interaccion.gui_input.connect(_al_interactuar_con_pieza)
	escenario_columna.add_child(_zona_interaccion)

	var yunque := TextureRect.new()
	yunque.texture = YUNQUE_TEXTURE
	yunque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	yunque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	yunque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	yunque.anchor_left = 0.04
	yunque.anchor_top = 0.40
	yunque.anchor_right = 0.96
	yunque.anchor_bottom = 0.98
	yunque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_interaccion.add_child(yunque)

	_pieza_view = PiezaForja.new()
	_pieza_view.anchor_left = 0.04
	_pieza_view.anchor_top = 0.05
	_pieza_view.anchor_right = 0.96
	_pieza_view.anchor_bottom = 0.95
	_pieza_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_interaccion.add_child(_pieza_view)

	_imagen_martillo = TextureRect.new()
	_imagen_martillo.texture = MARTILLO_TEXTURE
	_imagen_martillo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen_martillo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagen_martillo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagen_martillo.size = Vector2(62, 62)
	_imagen_martillo.pivot_offset = Vector2(31, 48)
	_imagen_martillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagen_martillo.visible = false
	_zona_interaccion.add_child(_imagen_martillo)

	var pie := Label.new()
	pie.text = "El hierro pierde calor con el tiempo. Cada pasada cuenta."
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie.add_theme_font_size_override("font_size", 10)
	pie.add_theme_color_override("font_color", Color("#BBA27B"))
	escenario_columna.add_child(pie)

	var controles := VBoxContainer.new()
	controles.custom_minimum_size = Vector2(260, 0)
	controles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controles.add_theme_constant_override("separation", 9)
	fila_principal.add_child(controles)

	_texto_temperatura = Label.new()
	_texto_temperatura.add_theme_font_size_override("font_size", 11)
	_texto_temperatura.add_theme_color_override("font_color", Color("#E6D0A6"))
	controles.add_child(_texto_temperatura)

	_barra_temperatura = ProgressBar.new()
	_barra_temperatura.min_value = 0.0
	_barra_temperatura.max_value = 100.0
	_barra_temperatura.show_percentage = false
	_barra_temperatura.custom_minimum_size = Vector2(0, 13)
	controles.add_child(_barra_temperatura)

	_texto_paso = Label.new()
	_texto_paso.add_theme_color_override("font_color", Color("#E6D0A6"))
	_texto_paso.add_theme_font_size_override("font_size", 13)
	controles.add_child(_texto_paso)

	_texto_objetivo = Label.new()
	_texto_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_objetivo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_texto_objetivo.add_theme_font_size_override("font_size", 12)
	controles.add_child(_texto_objetivo)

	_texto_estado = Label.new()
	_texto_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_estado.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_texto_estado.add_theme_font_size_override("font_size", 11)
	_texto_estado.add_theme_color_override("font_color", Color("#D8C5A5"))
	controles.add_child(_texto_estado)

	var fila_acciones := HBoxContainer.new()
	fila_acciones.add_theme_constant_override("separation", 8)
	columna.add_child(fila_acciones)
	var volver := Button.new()
	volver.text = "Volver"
	volver.custom_minimum_size = Vector2(110, 34)
	PIXEL_UI_THEME.apply(volver, false)
	volver.pressed.connect(_cancelar)
	fila_acciones.add_child(volver)


func _al_interactuar_con_pieza(evento: InputEvent) -> void:
	if _terminado or _paso >= SECUENCIA_ZONAS.size():
		return
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		var boton := evento as InputEventMouseButton
		if boton.pressed:
			_arrastrando = true
			_inicio_golpe = boton.position
			_posicion_cursor = boton.position
			_recorrido = PackedVector2Array([boton.position])
			_longitud_arrastre = 0.0
			_suma_x_arrastre = boton.position.x
			_muestras_arrastre = 1
			_imagen_martillo.visible = true
			_actualizar_martillo()
		elif _arrastrando:
			_arrastrando = false
			_posicion_cursor = boton.position
			_recorrido.append(boton.position)
			_actualizar_martillo()
			_registrar_pasada()
	elif evento is InputEventMouseMotion:
		var movimiento := evento as InputEventMouseMotion
		_posicion_cursor = movimiento.position
		if _arrastrando:
			if not _recorrido.is_empty():
				_longitud_arrastre += _recorrido[_recorrido.size() - 1].distance_to(movimiento.position)
			_suma_x_arrastre += movimiento.position.x
			_muestras_arrastre += 1
			_recorrido.append(movimiento.position)
		_actualizar_martillo()


func _actualizar_martillo() -> void:
	if not is_instance_valid(_imagen_martillo):
		return
	_imagen_martillo.position = _posicion_cursor - Vector2(24, 50)
	_imagen_martillo.rotation_degrees = -22.0 if _arrastrando else 0.0


func _registrar_pasada() -> void:
	var distancia := _longitud_arrastre
	if distancia < 12.0:
		_texto_estado.text = "Arrastra un poco el martillo sobre el hierro; un clic quieto no lo moldea."
		return
	var x_medio := _suma_x_arrastre / float(maxi(1, _muestras_arrastre))
	var zona := clampi(int((x_medio / maxf(1.0, _zona_interaccion.size.x)) * 3.0), 0, 2)
	var fuerza := 0 if distancia < 42.0 else (1 if distancia < 92.0 else 2)
	var zona_correcta := zona == int(SECUENCIA_ZONAS[_paso])
	var fuerza_correcta := fuerza == int(SECUENCIA_FUERZAS[_paso])
	if zona_correcta:
		_puntos += 1
	if fuerza_correcta:
		_puntos += 1
	if _temperatura < 42.0 or _temperatura > 96.0:
		_puntos = maxi(0, _puntos - 1)
	_pieza_view.aplicar_golpe(zona, fuerza, _recorrido)
	_animar_martillo()
	_temperatura = maxf(0.0, _temperatura - 8.0)
	_paso += 1
	_imagen_martillo.visible = false
	if zona_correcta and fuerza_correcta:
		_texto_estado.text = "Buen trabajo. El metal cedió y la forma va tomando cuerpo."
	elif not zona_correcta and not fuerza_correcta:
		_texto_estado.text = "El golpe quedó fuera de la zona y la fuerza no fue adecuada."
	elif not zona_correcta:
		_texto_estado.text = "La fuerza estuvo bien, pero trabaja otra parte de la pieza."
	else:
		_texto_estado.text = "Acertaste la zona. Ajusta la longitud de tu arrastre para cambiar la fuerza."
	if _paso >= SECUENCIA_ZONAS.size():
		_finalizar()
	else:
		_actualizar_interfaz()


func _animar_martillo() -> void:
	_imagen_martillo.rotation_degrees = 18.0
	var tween := create_tween()
	tween.tween_property(_imagen_martillo, "rotation_degrees", 0.0, 0.12)


func _actualizar_interfaz() -> void:
	_actualizar_temperatura()
	if _paso >= SECUENCIA_ZONAS.size():
		return
	_texto_paso.text = "PASADA %d DE %d" % [_paso + 1, SECUENCIA_ZONAS.size()]
	_texto_objetivo.text = INDICACIONES[_paso]
	for i in range(_indicadores_paso.size()):
		_indicadores_paso[i].color = Color("#D5A45B") if i < _paso else Color("#78664C")
	if _paso == 0:
		_texto_estado.text = "Arrastra poco para un toque suave; más distancia aplica más fuerza."


func _actualizar_temperatura() -> void:
	if not is_instance_valid(_barra_temperatura):
		return
	_barra_temperatura.value = _temperatura
	_texto_temperatura.text = "CALOR DEL METAL · %d%%" % roundi(_temperatura)


func _finalizar() -> void:
	if _terminado:
		return
	_terminado = true
	resuelto.emit(calcular_calidad(_puntos, _temperatura), _puntos, _temperatura)
	queue_free()


func _cancelar() -> void:
	if _terminado:
		return
	_terminado = true
	cancelado.emit()
	queue_free()


static func calcular_calidad(puntos: int, temperatura: float) -> String:
	if temperatura <= 10.0 or puntos <= 2:
		return "fallida"
	if puntos >= 7 and temperatura >= 35.0:
		return "excelente"
	if puntos >= 5:
		return "buena"
	return "defectuosa"
