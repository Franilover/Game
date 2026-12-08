extends Control
class_name AnvilForgingMinigame

signal resuelto(calidad: String, precision: int, temperatura: float)
signal cancelado

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const YUNQUE_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Yunque.png")
const MARTILLO_TEXTURE: Texture2D = preload("res://assets/art/items/Herramientas/Martillo Forja.png")
const PIEZA_TEXTURE: Texture2D = preload("res://assets/art/items/Herramientas/Punta Hacha de Hierro.png")

const ZONAS := ["Izquierda", "Centro", "Derecha"]
const FUERZAS := ["Suave", "Media", "Fuerte"]
const DESCRIPCIONES_FUERZA := [
	"Para alisar y terminar",
	"Para corregir la forma",
	"Para dar forma al metal"
]
const SECUENCIA_ZONAS := [1, 0, 2, 1]
const SECUENCIA_FUERZAS := [2, 1, 2, 0]
const INDICACIONES := [
	"El centro conserva demasiado metal. Dale forma con un golpe firme.",
	"El borde izquierdo está desigual. Corrígelo con fuerza media.",
	"El extremo derecho necesita reducirse. Usa un golpe firme.",
	"La pieza ya tiene forma. Suaviza el centro para terminar."
]

var _nombre_pieza := "Punta de hacha de hierro"
var _paso := 0
var _puntos := 0
var _temperatura := 88.0
var _zona_elegida := 1
var _fuerza_elegida := 1
var _terminado := false
var _barra_temperatura: ProgressBar
var _texto_temperatura: Label
var _texto_paso: Label
var _texto_objetivo: Label
var _texto_estado: Label
var _texto_fuerza: Label
var _imagen_martillo: TextureRect
var _imagen_pieza: TextureRect
var _botones_zona: Array[Button] = []
var _botones_fuerza: Array[Button] = []
var _indicadores_paso: Array[ColorRect] = []
var _boton_golpear: Button
var _animacion_golpe: Tween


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
	panel.custom_minimum_size = Vector2(
		minf(760.0, get_viewport_rect().size.x - 28.0),
		minf(490.0, get_viewport_rect().size.y - 20.0)
	)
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
	subtitulo.text = "Observa la pieza, elige dónde golpear y ajusta la fuerza."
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
	fila_principal.add_theme_constant_override("separation", 16)
	columna.add_child(fila_principal)

	# Escena ilustrada con los sprites reales de la forja del reino.
	var escenario := PanelContainer.new()
	escenario.custom_minimum_size = Vector2(310, 0)
	escenario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	escenario.size_flags_vertical = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(escenario, false)
	fila_principal.add_child(escenario)

	var escenario_columna := VBoxContainer.new()
	escenario_columna.alignment = BoxContainer.ALIGNMENT_CENTER
	escenario_columna.add_theme_constant_override("separation", 3)
	escenario.add_child(escenario_columna)

	var etiqueta_escenario := Label.new()
	etiqueta_escenario.text = "PIEZA SOBRE EL YUNQUE"
	etiqueta_escenario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta_escenario.add_theme_font_size_override("font_size", 10)
	etiqueta_escenario.add_theme_color_override("font_color", Color("#BBA27B"))
	escenario_columna.add_child(etiqueta_escenario)

	var zona_ilustracion := Control.new()
	zona_ilustracion.custom_minimum_size = Vector2(280, 205)
	zona_ilustracion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	escenario_columna.add_child(zona_ilustracion)

	var yunque := TextureRect.new()
	yunque.texture = YUNQUE_TEXTURE
	yunque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	yunque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	yunque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	yunque.anchor_left = 0.08
	yunque.anchor_top = 0.40
	yunque.anchor_right = 0.92
	yunque.anchor_bottom = 0.98
	zona_ilustracion.add_child(yunque)

	_imagen_pieza = TextureRect.new()
	_imagen_pieza.texture = PIEZA_TEXTURE
	_imagen_pieza.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen_pieza.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagen_pieza.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagen_pieza.custom_minimum_size = Vector2(82, 82)
	_imagen_pieza.anchor_left = 0.35
	_imagen_pieza.anchor_top = 0.30
	_imagen_pieza.anchor_right = 0.65
	_imagen_pieza.anchor_bottom = 0.72
	zona_ilustracion.add_child(_imagen_pieza)

	_imagen_martillo = TextureRect.new()
	_imagen_martillo.texture = MARTILLO_TEXTURE
	_imagen_martillo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen_martillo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagen_martillo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagen_martillo.custom_minimum_size = Vector2(74, 74)
	_imagen_martillo.anchor_left = 0.66
	_imagen_martillo.anchor_top = 0.02
	_imagen_martillo.anchor_right = 0.94
	_imagen_martillo.anchor_bottom = 0.40
	_imagen_martillo.pivot_offset = Vector2(37, 62)
	zona_ilustracion.add_child(_imagen_martillo)

	var pie_escenario := Label.new()
	pie_escenario.text = "El metal se enfría mientras trabajas."
	pie_escenario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie_escenario.add_theme_font_size_override("font_size", 10)
	pie_escenario.add_theme_color_override("font_color", Color("#BBA27B"))
	escenario_columna.add_child(pie_escenario)

	var controles := VBoxContainer.new()
	controles.custom_minimum_size = Vector2(330, 0)
	controles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controles.add_theme_constant_override("separation", 7)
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
	_texto_objetivo.custom_minimum_size = Vector2(0, 52)
	_texto_objetivo.add_theme_font_size_override("font_size", 11)
	controles.add_child(_texto_objetivo)

	var titulo_zona := Label.new()
	titulo_zona.text = "1 · ELIGE LA ZONA"
	titulo_zona.add_theme_font_size_override("font_size", 10)
	titulo_zona.add_theme_color_override("font_color", Color("#BBA27B"))
	controles.add_child(titulo_zona)

	var fila_zonas := HBoxContainer.new()
	fila_zonas.add_theme_constant_override("separation", 5)
	controles.add_child(fila_zonas)
	for indice in range(ZONAS.size()):
		var boton := _crear_boton(["BORDE IZQ.", "CENTRO", "BORDE DER."][indice])
		boton.toggle_mode = true
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.custom_minimum_size = Vector2(0, 38)
		boton.pressed.connect(_seleccionar_zona.bind(indice))
		fila_zonas.add_child(boton)
		_botones_zona.append(boton)

	var titulo_fuerza := Label.new()
	titulo_fuerza.text = "2 · AJUSTA LA FUERZA"
	titulo_fuerza.add_theme_font_size_override("font_size", 10)
	titulo_fuerza.add_theme_color_override("font_color", Color("#BBA27B"))
	controles.add_child(titulo_fuerza)

	for indice in range(FUERZAS.size()):
		var boton := _crear_boton(FUERZAS[indice].to_upper() + "  ·  " + DESCRIPCIONES_FUERZA[indice])
		boton.toggle_mode = true
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.custom_minimum_size = Vector2(0, 34)
		boton.pressed.connect(_seleccionar_fuerza.bind(indice))
		controles.add_child(boton)
		_botones_fuerza.append(boton)

	_texto_fuerza = Label.new()
	_texto_fuerza.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_fuerza.custom_minimum_size = Vector2(0, 26)
	_texto_fuerza.add_theme_font_size_override("font_size", 10)
	_texto_fuerza.add_theme_color_override("font_color", Color("#D8C5A5"))
	controles.add_child(_texto_fuerza)

	_texto_estado = Label.new()
	_texto_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_estado.custom_minimum_size = Vector2(0, 30)
	_texto_estado.add_theme_font_size_override("font_size", 10)
	_texto_estado.add_theme_color_override("font_color", Color("#E6D0A6"))
	controles.add_child(_texto_estado)

	var fila_acciones := HBoxContainer.new()
	fila_acciones.add_theme_constant_override("separation", 8)
	columna.add_child(fila_acciones)

	var volver := _crear_boton("Volver")
	volver.custom_minimum_size = Vector2(110, 34)
	volver.pressed.connect(_cancelar)
	fila_acciones.add_child(volver)

	_boton_golpear = _crear_boton("GOLPEAR")
	_boton_golpear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_golpear.custom_minimum_size = Vector2(0, 38)
	_boton_golpear.pressed.connect(_golpear)
	fila_acciones.add_child(_boton_golpear)


func _crear_boton(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 30)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _seleccionar_zona(indice: int) -> void:
	_zona_elegida = indice
	for i in range(_botones_zona.size()):
		_botones_zona[i].set_pressed_no_signal(i == indice)


func _seleccionar_fuerza(indice: int) -> void:
	_fuerza_elegida = indice
	for i in range(_botones_fuerza.size()):
		_botones_fuerza[i].set_pressed_no_signal(i == indice)
	if is_instance_valid(_texto_fuerza):
		_texto_fuerza.text = "Elegiste fuerza %s: %s." % [FUERZAS[indice].to_lower(), DESCRIPCIONES_FUERZA[indice].to_lower()]


func _actualizar_interfaz() -> void:
	_actualizar_temperatura()
	if _paso >= SECUENCIA_ZONAS.size():
		return
	_texto_paso.text = "GOLPE %d DE %d" % [_paso + 1, SECUENCIA_ZONAS.size()]
	_texto_objetivo.text = INDICACIONES[_paso]
	for i in range(_indicadores_paso.size()):
		_indicadores_paso[i].color = Color("#D5A45B") if i < _paso else Color("#78664C")
	_seleccionar_zona(int(SECUENCIA_ZONAS[_paso]))
	_seleccionar_fuerza(int(SECUENCIA_FUERZAS[_paso]))
	_texto_estado.text = "La zona y la fuerza recomendadas están marcadas. Puedes cambiarlas."
	# La demostración inicial enseña la acción correcta, sin ocultar los controles.


func _actualizar_temperatura() -> void:
	if not is_instance_valid(_barra_temperatura):
		return
	_barra_temperatura.value = _temperatura
	_texto_temperatura.text = "CALOR DEL METAL · %d%%" % roundi(_temperatura)


func _animar_golpe() -> void:
	if not is_instance_valid(_imagen_martillo):
		return
	if _animacion_golpe and _animacion_golpe.is_running():
		_animacion_golpe.kill()
	_imagen_martillo.rotation_degrees = -28.0
	_animacion_golpe = create_tween()
	_animacion_golpe.tween_property(_imagen_martillo, "rotation_degrees", 18.0, 0.09)
	_animacion_golpe.tween_property(_imagen_martillo, "rotation_degrees", -5.0, 0.12)
	_animacion_golpe.tween_property(_imagen_martillo, "rotation_degrees", 0.0, 0.08)


func _golpear() -> void:
	if _terminado or _paso >= SECUENCIA_ZONAS.size():
		return
	var zona_correcta: bool = _zona_elegida == int(SECUENCIA_ZONAS[_paso])
	var fuerza_correcta: bool = _fuerza_elegida == int(SECUENCIA_FUERZAS[_paso])
	_animar_golpe()
	if zona_correcta:
		_puntos += 1
	if fuerza_correcta:
		_puntos += 1
	if _temperatura < 42.0 or _temperatura > 96.0:
		_puntos = maxi(0, _puntos - 1)
	_temperatura = maxf(0.0, _temperatura - 8.0)
	_paso += 1
	if not zona_correcta and not fuerza_correcta:
		_texto_estado.text = "El golpe no dio en la zona ni tuvo la fuerza adecuada. Observa la siguiente indicación."
	elif not zona_correcta:
		_texto_estado.text = "La fuerza estuvo bien, pero golpeaste otra zona."
	elif not fuerza_correcta:
		_texto_estado.text = "Acertaste la zona. La fuerza no era la adecuada."
	else:
		_texto_estado.text = "¡Buen golpe! La pieza tomó la forma esperada."
	if _paso >= SECUENCIA_ZONAS.size():
		_finalizar()
	else:
		_actualizar_interfaz()


func _finalizar() -> void:
	if _terminado:
		return
	_terminado = true
	var calidad := calcular_calidad(_puntos, _temperatura)
	resuelto.emit(calidad, _puntos, _temperatura)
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
