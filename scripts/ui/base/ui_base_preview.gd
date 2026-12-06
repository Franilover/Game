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
	# El recuadro central representa el área de juego.
	draw_rect(Rect2(12.0, 12.0, 296.0, 156.0), Color("#34443a"), true)
	draw_rect(Rect2(12.0, 12.0, 296.0, 156.0), Color("#52604a"), false, 1.0)

	var perfil: Dictionary = UI_BASE_SETTINGS.obtener_perfil(_modo, _base)
	var lateral := _modo == UI_BASE_SETTINGS.MODO_2D_LATERAL
	var modo_terror := _modo == UI_BASE_SETTINGS.MODO_3D_TERROR
	var tercera_persona_3d := _modo in [UI_BASE_SETTINGS.MODO_3D_NORMAL, UI_BASE_SETTINGS.MODO_3D_TERROR]

	# La interfaz temporalmente no muestra el acceso ni el cuadro de Dones.

	# Calendario y dinero comparten la esquina superior derecha.
	if bool(perfil.get("mostrar_hora", true)) and not lateral:
		_panel(Rect2(246.0, 17.0, 56.0, 25.0))
		_texto(Vector2(252.0, 28.0), "08:30", 8)
		_texto(Vector2(252.0, 37.0), "DIA 2", 6)

	# Las dos barras nuevas ocupan únicamente el hueco central entre Q y E.
	# No se representan los antiguos valores numéricos ni el icono de Eterium.
	if bool(perfil.get("mostrar_vida", true)):
		_panel(Rect2(100.0, 135.0, 120.0, 9.0))
		draw_rect(Rect2(103.0, 138.0, 114.0, 3.0), Color("#211b17"), true)
		draw_rect(Rect2(103.0, 138.0, 86.0, 3.0), Color("#a64d42"), true)
	if modo_terror and bool(perfil.get("mostrar_stamina", false)):
		# En Terror, la energía ocupa el lugar de la antigua barra de Eterium.
		_panel(Rect2(100.0, 147.0, 120.0, 9.0))
		draw_rect(Rect2(103.0, 150.0, 114.0, 3.0), Color("#211b17"), true)
		draw_rect(Rect2(103.0, 150.0, 82.0, 3.0), Color("#c6a66b"), true)
	elif bool(perfil.get("mostrar_eterium", true)):
		_panel(Rect2(100.0, 147.0, 120.0, 9.0))
		draw_rect(Rect2(103.0, 150.0, 114.0, 3.0), Color("#1c1b25"), true)
		draw_rect(Rect2(103.0, 150.0, 82.0, 3.0), Color("#899fc7"), true)

	# Ranuras de mano a ambos lados de las barras.
	_panel(Rect2(64.0, 132.0, 34.0, 34.0))
	_panel(Rect2(222.0, 132.0, 34.0, 34.0))
	_texto(Vector2(77.0, 153.0), "Q", 9)
	_texto(Vector2(235.0, 153.0), "E", 9)

	if tercera_persona_3d:
		_texto(Vector2(157.0, 86.0), "+", 12)
		if bool(perfil.get("mostrar_marcadores", true)):
			_texto(Vector2(196.0, 65.0), "RASTRO", 7)
		# Estado de ejemplo durante la recarga, en la franja superior.
		# En juego se oculta por completo cuando el dash vuelve a estar disponible.
		if bool(perfil.get("mostrar_dash", true)):
			_panel(Rect2(133.0, 20.0, 54.0, 12.0))
			draw_rect(Rect2(136.0, 23.0, 48.0, 6.0), Color("#211b17"), true)
			draw_rect(Rect2(136.0, 23.0, 29.0, 6.0), Color("#c6a66b"), true)
	else:
		_panel(Rect2(116.0, 111.0, 88.0, 16.0))
		_texto(Vector2(132.0, 122.0), "V  EXAMINAR", 7)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _panel(rectangulo: Rect2) -> void:
	draw_rect(rectangulo, Color("#171a17"), true)
	draw_rect(rectangulo, Color("#8a7758"), false, 1.0)


func _texto(posicion: Vector2, contenido: String, tamano: int) -> void:
	draw_string(ThemeDB.fallback_font, posicion, contenido, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tamano, Color("#e7ddc5"))
