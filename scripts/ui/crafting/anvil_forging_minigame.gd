extends Control
class_name AnvilForgingMinigame

signal resuelto(calidad: String, precision: int, temperatura: float)
signal cancelado

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const UI_HEADER_LAYOUT = preload("res://scripts/ui/ui_header_layout.gd")
const YUNQUE_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Yunque.png")
const MARTILLO_TEXTURE: Texture2D = preload("res://assets/art/items/Herramientas/Martillo Forja.png")

const SECUENCIA_ZONAS := [1, 0, 2, 1]
const SECUENCIA_FUERZAS := [2, 1, 2, 0]
const INDICACIONES := [
	"CENTRO: arrastra horizontalmente casi todo el ancho de la franja.",
	"IZQUIERDA: arrastra horizontalmente cerca de la mitad de la franja.",
	"DERECHA: arrastra horizontalmente casi todo el ancho de la franja.",
	"CENTRO: haz un recorrido horizontal corto."
]

const NOMBRES_ZONAS := ["IZQUIERDA", "CENTRO", "DERECHA"]
const NOMBRES_FUERZA := ["SUAVE", "NORMAL", "FUERTE"]

class PiezaForja extends Control:
	var etapa := 0
	var marcas: Array[Vector2] = []
	var deformacion := [0.0, 0.0, 0.0]
	var caliente := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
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


class GuiaGolpe extends Control:
	var zona_objetivo := 1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ancho_zona := size.x * 0.68 / 3.0
		var rect := Rect2(
			Vector2(size.x * 0.16 + ancho_zona * float(zona_objetivo), size.y * 0.41),
			Vector2(ancho_zona, size.y * 0.24)
		)
		draw_rect(rect, Color(1.0, 0.69, 0.25, 0.15), true)
		draw_rect(rect, Color(1.0, 0.78, 0.38, 0.95), false, 2.0)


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
var _desplazamiento_horizontal := 0.0
var _suma_x_arrastre := 0.0
var _muestras_arrastre := 0
var _barra_temperatura: ProgressBar
var _texto_temperatura: Label
var _texto_paso: Label
var _texto_objetivo: Label
var _texto_estado: Label
var _texto_golpe: Label
var _guia_golpe: GuiaGolpe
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
	fondo.color = Color(0.015, 0.012, 0.009, 0.97)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(920.0, get_viewport_rect().size.x - 18.0), minf(540.0, get_viewport_rect().size.y - 12.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	MENU_LAYOUT.aplicar_superficie(panel, "floating")
	centro.add_child(panel)

	var margen := MENU_LAYOUT.crear_margen_interior(panel, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "AnvilPanelMargin")

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	margen.add_child(columna)

	var encabezado := HBoxContainer.new()
	encabezado.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	columna.add_child(encabezado)
	var titulo := Label.new()
	titulo.text = "FORJA · " + _nombre_pieza.to_upper()
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 15)
	titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
	encabezado.add_child(titulo)
	var boton_cerrar := Button.new()
	boton_cerrar.name = "CloseButton"
	MENU_LAYOUT.configurar_boton_cerrar(boton_cerrar, Callable(self, "_cancelar"))
	encabezado.add_child(boton_cerrar)

	var subtitulo := Label.new()
	subtitulo.text = "1. MIRA LA ZONA MARCADA   ·   2. MANTÉN CLIC Y ARRASTRA SOBRE EL METAL"
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.add_theme_font_size_override("font_size", 10)
	subtitulo.add_theme_color_override("font_color", Color("#BBA27B"))
	columna.add_child(subtitulo)

	var fila_progreso := HBoxContainer.new()
	fila_progreso.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_progreso.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	columna.add_child(fila_progreso)
	for i in range(SECUENCIA_ZONAS.size()):
		var indicador := ColorRect.new()
		indicador.custom_minimum_size = Vector2(54, 4)
		indicador.color = Color("#78664C") if i > 0 else Color("#D5A45B")
		fila_progreso.add_child(indicador)
		_indicadores_paso.append(indicador)

	var escenario := PanelContainer.new()
	escenario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	escenario.size_flags_vertical = Control.SIZE_EXPAND_FILL
	escenario.custom_minimum_size = Vector2(0, 300)
	MENU_LAYOUT.aplicar_superficie(escenario, "button")
	columna.add_child(escenario)

	var escenario_columna := VBoxContainer.new()
	escenario_columna.alignment = BoxContainer.ALIGNMENT_CENTER
	escenario.add_child(escenario_columna)

	_zona_interaccion = Control.new()
	_zona_interaccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zona_interaccion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_zona_interaccion.custom_minimum_size = Vector2(0, 300)
	_zona_interaccion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	escenario_columna.add_child(_zona_interaccion)

	var yunque := TextureRect.new()
	yunque.texture = YUNQUE_TEXTURE
	yunque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	yunque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	yunque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	yunque.anchor_left = 0.02
	yunque.anchor_top = 0.28
	yunque.anchor_right = 0.98
	yunque.anchor_bottom = 1.0
	yunque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_interaccion.add_child(yunque)

	_pieza_view = PiezaForja.new()
	_pieza_view.anchor_left = 0.04
	_pieza_view.anchor_top = 0.02
	_pieza_view.anchor_right = 0.96
	_pieza_view.anchor_bottom = 0.91
	_pieza_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_interaccion.add_child(_pieza_view)

	_guia_golpe = GuiaGolpe.new()
	_guia_golpe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guia_golpe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_interaccion.add_child(_guia_golpe)

	_imagen_martillo = TextureRect.new()
	_imagen_martillo.texture = MARTILLO_TEXTURE
	_imagen_martillo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen_martillo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagen_martillo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagen_martillo.size = Vector2(72, 72)
	_imagen_martillo.pivot_offset = Vector2(36, 56)
	_imagen_martillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagen_martillo.visible = false
	_zona_interaccion.add_child(_imagen_martillo)

	var fila_inferior := HBoxContainer.new()
	fila_inferior.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COLUMNAS)
	fila_inferior.custom_minimum_size = Vector2(0, 58)
	columna.add_child(fila_inferior)

	var bloque_info := VBoxContainer.new()
	bloque_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloque_info.add_theme_constant_override("separation", 3)
	fila_inferior.add_child(bloque_info)

	_texto_paso = Label.new()
	_texto_paso.add_theme_font_size_override("font_size", 12)
	_texto_paso.add_theme_color_override("font_color", Color("#E6D0A6"))
	bloque_info.add_child(_texto_paso)

	_texto_objetivo = Label.new()
	_texto_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_objetivo.add_theme_font_size_override("font_size", 10)
	_texto_objetivo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloque_info.add_child(_texto_objetivo)

	_texto_golpe = Label.new()
	_texto_golpe.add_theme_font_size_override("font_size", 10)
	_texto_golpe.add_theme_color_override("font_color", Color("#E6D0A6"))
	bloque_info.add_child(_texto_golpe)

	_texto_estado = Label.new()
	_texto_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_estado.add_theme_font_size_override("font_size", 10)
	_texto_estado.add_theme_color_override("font_color", Color("#D8C5A5"))
	bloque_info.add_child(_texto_estado)

	var bloque_calor := VBoxContainer.new()
	bloque_calor.custom_minimum_size = Vector2(150, 0)
	bloque_calor.add_theme_constant_override("separation", 4)
	fila_inferior.add_child(bloque_calor)

	_texto_temperatura = Label.new()
	_texto_temperatura.add_theme_font_size_override("font_size", 10)
	_texto_temperatura.add_theme_color_override("font_color", Color("#E6D0A6"))
	bloque_calor.add_child(_texto_temperatura)

	_barra_temperatura = ProgressBar.new()
	_barra_temperatura.min_value = 0.0
	_barra_temperatura.max_value = 100.0
	_barra_temperatura.show_percentage = false
	_barra_temperatura.custom_minimum_size = Vector2(145, 12)
	bloque_calor.add_child(_barra_temperatura)



func _input(evento: InputEvent) -> void:
	if _terminado or not is_instance_valid(_zona_interaccion):
		return
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		var boton := evento as InputEventMouseButton
		var local := _zona_interaccion.make_canvas_position_local(boton.position)
		if boton.pressed:
			var area_metal := Rect2(
				Vector2(_zona_interaccion.size.x * 0.16, _zona_interaccion.size.y * 0.41),
				Vector2(_zona_interaccion.size.x * 0.68, _zona_interaccion.size.y * 0.24)
			)
			if not area_metal.has_point(local):
				_texto_estado.text = "Empieza sobre el hierro resaltado, no sobre el yunque."
				return
			_arrastrando = true
			_inicio_golpe = local
			_posicion_cursor = local
			_recorrido = PackedVector2Array([local])
			_longitud_arrastre = 0.0
			_desplazamiento_horizontal = 0.0
			_suma_x_arrastre = local.x
			_muestras_arrastre = 1
			_imagen_martillo.visible = true
			_actualizar_martillo()
			get_viewport().set_input_as_handled()
		elif _arrastrando:
			_arrastrando = false
			_posicion_cursor = local
			_recorrido.append(local)
			_actualizar_martillo()
			_registrar_pasada()
			get_viewport().set_input_as_handled()
	elif evento is InputEventMouseMotion:
		var movimiento := evento as InputEventMouseMotion
		_posicion_cursor = _zona_interaccion.make_canvas_position_local(movimiento.position)
		if _arrastrando:
			if not _recorrido.is_empty():
				_longitud_arrastre += _recorrido[_recorrido.size() - 1].distance_to(_posicion_cursor)
			_suma_x_arrastre += _posicion_cursor.x
			_desplazamiento_horizontal = absf(_posicion_cursor.x - _inicio_golpe.x)
			_muestras_arrastre += 1
			_recorrido.append(_posicion_cursor)
			_actualizar_texto_fuerza()
			get_viewport().set_input_as_handled()
		_actualizar_martillo()


func _actualizar_texto_fuerza() -> void:
	if not is_instance_valid(_texto_golpe):
		return
	var ancho_zona := _zona_interaccion.size.x * 0.68 / 3.0
	var proporcion := _desplazamiento_horizontal / maxf(1.0, ancho_zona)
	var fuerza := 0 if proporcion < 0.30 else (1 if proporcion < 0.58 else 2)
	var medida := "corta" if fuerza == 0 else ("media" if fuerza == 1 else "larga")
	_texto_golpe.text = "PASADA %s  ·  FUERZA %s" % [medida, NOMBRES_FUERZA[fuerza]]


func _actualizar_martillo() -> void:
	if not is_instance_valid(_imagen_martillo):
		return
	_imagen_martillo.position = _posicion_cursor - Vector2(24, 50)
	_imagen_martillo.rotation_degrees = -22.0 if _arrastrando else 0.0


func _registrar_pasada() -> void:
	var distancia := _longitud_arrastre
	if distancia < 12.0:
		_imagen_martillo.visible = false
		_texto_estado.text = "Haz una pasada más larga sobre la franja dorada. Un clic no moldea el hierro."
		return
	var x_medio := _suma_x_arrastre / float(maxi(1, _muestras_arrastre))
	var inicio_zonas := _zona_interaccion.size.x * 0.16
	var ancho_trabajo := _zona_interaccion.size.x * 0.68
	var zona := clampi(int(((x_medio - inicio_zonas) / maxf(1.0, ancho_trabajo)) * 3.0), 0, 2)
	var ancho_zona := _zona_interaccion.size.x * 0.68 / 3.0
	var proporcion := _desplazamiento_horizontal / maxf(1.0, ancho_zona)
	var fuerza := 0 if proporcion < 0.30 else (1 if proporcion < 0.58 else 2)
	var zona_correcta := zona == int(SECUENCIA_ZONAS[_paso])
	var fuerza_correcta := fuerza == int(SECUENCIA_FUERZAS[_paso])
	if zona_correcta:
		_puntos += 1
	if fuerza_correcta:
		_puntos += 1
	if _temperatura < 42.0 or _temperatura > 96.0:
		_puntos = maxi(0, _puntos - 1)
	var recorrido_pieza := PackedVector2Array()
	for punto in _recorrido:
		var punto_canvas: Vector2 = _zona_interaccion.get_global_transform_with_canvas() * punto
		var punto_pieza: Vector2 = _pieza_view.get_global_transform_with_canvas().affine_inverse() * punto_canvas
		recorrido_pieza.append(punto_pieza)
	_pieza_view.aplicar_golpe(zona, fuerza, recorrido_pieza)
	_animar_martillo()
	_temperatura = maxf(0.0, _temperatura - 8.0)
	_paso += 1
	_imagen_martillo.visible = false
	if zona_correcta and fuerza_correcta:
		_texto_estado.text = "Buen trabajo. El metal cedió y la forma va tomando cuerpo."
	elif not zona_correcta and not fuerza_correcta:
		_texto_estado.text = "El golpe quedó fuera de la zona y la fuerza no fue adecuada."
	elif not zona_correcta:
		_texto_estado.text = "La pasada tuvo la longitud adecuada, pero empieza en la franja resaltada."
	else:
		_texto_estado.text = "Zona correcta. Ajusta cuánto te desplazas horizontalmente para cambiar la fuerza."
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
	_guia_golpe.zona_objetivo = int(SECUENCIA_ZONAS[_paso])
	_guia_golpe.queue_redraw()
	_texto_golpe.text = "RECORRIDO: %s  ·  %s" % [
		"corta" if int(SECUENCIA_FUERZAS[_paso]) == 0 else ("media" if int(SECUENCIA_FUERZAS[_paso]) == 1 else "larga"),
		NOMBRES_FUERZA[int(SECUENCIA_FUERZAS[_paso])]
	]
	for i in range(_indicadores_paso.size()):
		_indicadores_paso[i].color = Color("#D5A45B") if i < _paso else Color("#78664C")
	if _paso == 0:
		_texto_estado.text = "Empieza y termina dentro de la franja. Arrastra de lado a lado, sin soltar el clic."


func _actualizar_temperatura() -> void:
	if not is_instance_valid(_barra_temperatura):
		return
	_barra_temperatura.value = _temperatura
	_texto_temperatura.text = "CALOR · %d%%  (trabaja antes de que se enfríe)" % roundi(_temperatura)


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
