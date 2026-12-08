extends Control
class_name AnvilForgingMinigame

signal resuelto(calidad: String, precision: int, temperatura: float)
signal cancelado

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

const ZONAS := ["Izquierda", "Centro", "Derecha"]
const FUERZAS := ["Suave", "Media", "Fuerte"]
const SECUENCIA_ZONAS := [1, 0, 2, 1]
const SECUENCIA_FUERZAS := [2, 1, 2, 0]
const INDICACIONES := [
	"El metal está grueso: necesita un golpe firme.",
	"Corrige el borde con una fuerza equilibrada.",
	"El extremo aún está grueso: golpe firme.",
	"La forma está casi lista: termina con suavidad."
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
var _botones_zona: Array[Button] = []
var _botones_fuerza: Array[Button] = []
var _boton_golpear: Button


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
	_temperatura = maxf(0.0, _temperatura - delta * 1.35)
	_actualizar_temperatura()
	if _temperatura <= 10.0:
		_finalizar()


func _construir_interfaz() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.015, 0.012, 0.009, 0.94)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(
		minf(540.0, get_viewport_rect().size.x - 32.0),
		minf(410.0, get_viewport_rect().size.y - 24.0)
	)
	panel.set_meta("ui_background_role", "floating")
	centro.add_child(panel)
	PIXEL_UI_THEME.apply(panel, false)

	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 9)
	margen.add_child(columna)

	var titulo := Label.new()
	titulo.text = "YUNQUE · " + _nombre_pieza.to_upper()
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
	columna.add_child(titulo)

	var instrucciones := Label.new()
	instrucciones.text = "Moldea la pieza antes de que pierda el calor."
	instrucciones.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instrucciones.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instrucciones.add_theme_font_size_override("font_size", 11)
	columna.add_child(instrucciones)

	_texto_temperatura = Label.new()
	_texto_temperatura.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_temperatura.add_theme_font_size_override("font_size", 11)
	columna.add_child(_texto_temperatura)

	_barra_temperatura = ProgressBar.new()
	_barra_temperatura.min_value = 0.0
	_barra_temperatura.max_value = 100.0
	_barra_temperatura.show_percentage = false
	_barra_temperatura.custom_minimum_size = Vector2(0, 14)
	columna.add_child(_barra_temperatura)

	_texto_paso = Label.new()
	_texto_paso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_paso.add_theme_color_override("font_color", Color("#E6D0A6"))
	columna.add_child(_texto_paso)

	_texto_objetivo = Label.new()
	_texto_objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_objetivo.custom_minimum_size = Vector2(0, 34)
	_texto_objetivo.add_theme_font_size_override("font_size", 13)
	columna.add_child(_texto_objetivo)

	var titulo_zona := Label.new()
	titulo_zona.text = "¿DÓNDE GOLPEAR?"
	titulo_zona.add_theme_font_size_override("font_size", 10)
	titulo_zona.add_theme_color_override("font_color", Color("#BBA27B"))
	columna.add_child(titulo_zona)

	var fila_zonas := HBoxContainer.new()
	fila_zonas.add_theme_constant_override("separation", 6)
	columna.add_child(fila_zonas)
	for indice in range(ZONAS.size()):
		var boton := _crear_boton(ZONAS[indice])
		boton.toggle_mode = true
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_seleccionar_zona.bind(indice))
		fila_zonas.add_child(boton)
		_botones_zona.append(boton)

	var titulo_fuerza := Label.new()
	titulo_fuerza.text = "FUERZA DEL GOLPE"
	titulo_fuerza.add_theme_font_size_override("font_size", 10)
	titulo_fuerza.add_theme_color_override("font_color", Color("#BBA27B"))
	columna.add_child(titulo_fuerza)

	var fila_fuerzas := HBoxContainer.new()
	fila_fuerzas.add_theme_constant_override("separation", 6)
	columna.add_child(fila_fuerzas)
	for indice in range(FUERZAS.size()):
		var boton := _crear_boton(FUERZAS[indice])
		boton.toggle_mode = true
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_seleccionar_fuerza.bind(indice))
		fila_fuerzas.add_child(boton)
		_botones_fuerza.append(boton)

	_texto_estado = Label.new()
	_texto_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_estado.add_theme_font_size_override("font_size", 10)
	_texto_estado.add_theme_color_override("font_color", Color("#D8C5A5"))
	columna.add_child(_texto_estado)

	var fila_acciones := HBoxContainer.new()
	fila_acciones.add_theme_constant_override("separation", 8)
	columna.add_child(fila_acciones)

	var volver := _crear_boton("Volver")
	volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volver.pressed.connect(_cancelar)
	fila_acciones.add_child(volver)

	_boton_golpear = _crear_boton("Golpear")
	_boton_golpear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_golpear.pressed.connect(_golpear)
	fila_acciones.add_child(_boton_golpear)


func _crear_boton(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 32)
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


func _actualizar_interfaz() -> void:
	_actualizar_temperatura()
	if _paso >= SECUENCIA_ZONAS.size():
		return
	_texto_paso.text = "Golpe %d de %d" % [_paso + 1, SECUENCIA_ZONAS.size()]
	_texto_objetivo.text = "Zona: %s. %s" % [ZONAS[SECUENCIA_ZONAS[_paso]], INDICACIONES[_paso]]
	_texto_estado.text = "Observa la pieza y ajusta la fuerza."


func _actualizar_temperatura() -> void:
	if not is_instance_valid(_barra_temperatura):
		return
	_barra_temperatura.value = _temperatura
	_texto_temperatura.text = "Temperatura: %d%%" % roundi(_temperatura)


func _golpear() -> void:
	if _terminado or _paso >= SECUENCIA_ZONAS.size():
		return
	var zona_correcta: bool = _zona_elegida == int(SECUENCIA_ZONAS[_paso])
	var fuerza_correcta: bool = _fuerza_elegida == int(SECUENCIA_FUERZAS[_paso])
	if zona_correcta:
		_puntos += 1
	if fuerza_correcta:
		_puntos += 1
	if _temperatura < 42.0 or _temperatura > 96.0:
		_puntos = maxi(0, _puntos - 1)
	_temperatura = maxf(0.0, _temperatura - 8.0)
	_paso += 1
	if not zona_correcta:
		_texto_estado.text = "El golpe quedó fuera de la zona."
	elif not fuerza_correcta:
		_texto_estado.text = "La fuerza no fue la adecuada."
	else:
		_texto_estado.text = "Buen golpe. La pieza tomó forma."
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
