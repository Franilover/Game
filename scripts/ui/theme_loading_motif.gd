extends Control
## Icono animado del reino para la transición de carga.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ICONOS := {
	"default": preload("res://assets/art/UI/Menus/Iconos/Torres.png"),
	"torres": preload("res://assets/art/UI/Menus/Iconos/Torres.png"),
	"froslia": preload("res://assets/art/UI/Menus/Iconos/Froslia.png"),
	"omnisia": preload("res://assets/art/UI/Menus/Iconos/Omnisia.png"),
	"saltus": preload("res://assets/art/UI/Menus/Iconos/Saltus.png")
}
const ICON_MAX_SIZE := Vector2(72.0, 72.0)
const ANIMATION_SPEED := 1.35

var _icono: Texture2D
var _tema := "default"
var _phase := 0.0


func _ready() -> void:
	_tema = PIXEL_UI_THEME.current_theme().to_lower()
	_icono = ICONOS.get(_tema, ICONOS["default"]) as Texture2D
	custom_minimum_size = Vector2(104.0, 92.0)
	size = custom_minimum_size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


func _process(delta: float) -> void:
	_phase = fposmod(_phase + delta * TAU * ANIMATION_SPEED, TAU)
	queue_redraw()


func _draw() -> void:
	if _icono == null:
		return
	var tamano := _icono.get_size()
	if tamano.x <= 0.0 or tamano.y <= 0.0:
		return

	var factor := minf(ICON_MAX_SIZE.x / tamano.x, ICON_MAX_SIZE.y / tamano.y)
	var destino := tamano * factor
	var escala := 1.0
	var escala_y := 1.0
	var angulo := 0.0
	var desplazamiento_y := 0.0
	var opacidad := 1.0
	var onda := sin(_phase)

	# Cada reino tiene un movimiento propio, no solo un cambio de color.
	match _tema:
		"froslia":
			# El cristal gira suavemente y late como si acumulara escarcha.
			angulo = onda * 0.16
			escala = 1.0 + sin(_phase * 2.0) * 0.075
			desplazamiento_y = -absf(onda) * 2.5
		"omnisia":
			# El ojo abre y cierra su forma mientras emite pulsos.
			escala = 1.0 + onda * 0.055
			escala_y = 0.68 + (sin(_phase * 2.0) + 1.0) * 0.16
			opacidad = 0.76 + (sin(_phase * 2.0) + 1.0) * 0.12
		"saltus":
			# La hoja se balancea y flota como movida por el viento.
			angulo = onda * 0.23
			escala = 1.0 + sin(_phase * 2.0) * 0.045
			desplazamiento_y = onda * 4.0
		_:
			# Torres: el emblema sube y baja con un leve vaivén de pergamino.
			angulo = onda * 0.045
			escala = 1.0 + sin(_phase * 2.0) * 0.035
			desplazamiento_y = onda * 2.5

	var centro := size * 0.5 + Vector2(0.0, desplazamiento_y)
	var escala_final := Vector2(escala, escala_y * escala)
	draw_set_transform(centro, angulo, escala_final)
	draw_texture_rect(_icono, Rect2(-destino * 0.5, destino), false, Color(1.0, 1.0, 1.0, opacidad))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
