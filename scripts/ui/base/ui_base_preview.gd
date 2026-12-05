extends Control
class_name UIBasePreview

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")

var _modo: String = UI_BASE_SETTINGS.MODO_2D_DIRECCIONES
var _base: String = UI_BASE_SETTINGS.BASE_ORIGINAL


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, 112.0)


func configurar(modo: String, base: String) -> void:
	_modo = modo
	_base = base
	queue_redraw()


func _draw() -> void:
	var tamano := size
	if tamano.x < 8.0 or tamano.y < 8.0:
		return
	var escala := minf(tamano.x / 320.0, tamano.y / 180.0)
	var origen := (tamano - Vector2(320.0, 180.0) * escala) * 0.5
	draw_set_transform(origen, 0.0, Vector2(escala, escala))
	draw_rect(Rect2(0.0, 0.0, 320.0, 180.0), Color("#26302c"), true)
	draw_rect(Rect2(0.0, 0.0, 320.0, 180.0), Color("#111713"), false, 3.0)
	# Fondo de escena neutro: el recuadro representa el área de juego.
	draw_rect(Rect2(12.0, 12.0, 296.0, 156.0), Color("#34443a"), true)
	draw_rect(Rect2(12.0, 12.0, 296.0, 156.0), Color("#52604a"), false, 1.0)
	var perfil: Dictionary = UI_BASE_SETTINGS.obtener_perfil(_modo, _base)
	var lateral := _modo == UI_BASE_SETTINGS.MODO_2D_LATERAL
	var tercera_persona_3d := _modo == UI_BASE_SETTINGS.MODO_3D_NORMAL
	if bool(perfil.get("mostrar_hora", true)) and not lateral:
		_panel(Rect2(18.0, 18.0, 56.0, 25.0))
		_texto(Vector2(24.0, 29.0), "08:30", 8)
		_texto(Vector2(24.0, 39.0), "DIA 2", 6)
	if bool(perfil.get("mostrar_dinero", true)) and not lateral:
		_panel(Rect2(260.0, 18.0, 42.0, 17.0))
		_texto(Vector2(267.0, 30.0), "125", 8)
	if bool(perfil.get("mostrar_vida", true)):
		_panel(Rect2(18.0, 140.0, 78.0, 22.0))
		draw_rect(Rect2(24.0, 149.0, 64.0, 5.0), Color("#211b17"), true)
		draw_rect(Rect2(24.0, 149.0, 48.0, 5.0), Color("#a64d42"), true)
		_texto(Vector2(24.0, 147.0), "VIDA", 6)
	if bool(perfil.get("mostrar_eterium", true)):
		_panel(Rect2(114.0, 151.0, 92.0, 12.0))
		draw_rect(Rect2(119.0, 155.0, 82.0, 4.0), Color("#1c1b25"), true)
		draw_rect(Rect2(119.0, 155.0, 59.0, 4.0), Color("#899fc7"), true)
	if tercera_persona_3d:
		_texto(Vector2(152.0, 82.0), "+", 12)
		if bool(perfil.get("mostrar_marcadores", true)):
			_texto(Vector2(196.0, 65.0), "RASTRO", 7)
		if bool(perfil.get("mostrar_dash", true)):
			_panel(Rect2(248.0, 140.0, 54.0, 18.0))
			_texto(Vector2(258.0, 152.0), "DASH", 7)
	else:
		_panel(Rect2(116.0, 128.0, 88.0, 18.0))
		_texto(Vector2(132.0, 140.0), "V  EXAMINAR", 7)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _panel(rectangulo: Rect2) -> void:
	draw_rect(rectangulo, Color("#171a17"), true)
	draw_rect(rectangulo, Color("#8a7758"), false, 1.0)


func _texto(posicion: Vector2, contenido: String, tamano: int) -> void:
	draw_string(ThemeDB.fallback_font, posicion, contenido, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tamano, Color("#e7ddc5"))
