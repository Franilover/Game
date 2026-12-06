extends Control
## Indicador de carga procedural. Dibuja motivos pixelados ligeros según el tema activo.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const FRAME_INTERVAL := 1.0 / 12.0

var _theme_name := ""
var _phase := 0.0
var _frame_accumulator := 0.0


func _ready() -> void:
	_theme_name = PIXEL_UI_THEME.current_theme().to_lower()
	custom_minimum_size = Vector2(72.0, 56.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


func _process(delta: float) -> void:
	_frame_accumulator += delta
	if _frame_accumulator < FRAME_INTERVAL:
		return
	_frame_accumulator = 0.0
	_phase = fposmod(_phase + 1.0, 8.0)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(round(size.x * 0.5), round(size.y * 0.5))
	if _theme_name.contains("omnisia"):
		_dibujar_omnisia(center)
	elif _theme_name.contains("froslia"):
		_dibujar_froslia(center)
	else:
		_dibujar_default(center)


func _dibujar_default(center: Vector2) -> void:
	# Hojas de pergamino que se desplazan y se ordenan.
	var parchment := Color("#D8B982")
	var shadow := Color("#5A3B25")
	var highlight := Color("#F5E2B9")
	var offset := int(_phase) % 4
	draw_rect(Rect2(center + Vector2(-13 + offset, -15), Vector2(22, 29)), shadow)
	draw_rect(Rect2(center + Vector2(-15 + offset, -17), Vector2(22, 29)), parchment)
	draw_rect(Rect2(center + Vector2(-11 + offset, -12), Vector2(14, 2)), highlight)
	draw_rect(Rect2(center + Vector2(-11 + offset, -6), Vector2(13, 1)), shadow)
	draw_rect(Rect2(center + Vector2(-11 + offset, -1), Vector2(10, 1)), shadow)
	draw_rect(Rect2(center + Vector2(-11 + offset, 4), Vector2(12, 1)), shadow)
	draw_rect(Rect2(center + Vector2(-11 + offset, 9), Vector2(7, 1)), shadow)


func _dibujar_omnisia(center: Vector2) -> void:
	# Ocho pulsos de Eterium conectados alrededor de un núcleo.
	var cyan := Color("#72D6D0")
	var pale := Color("#D0FFF2")
	var deep := Color("#286D83")
	var angles := [0.0, PI * 0.25, PI * 0.5, PI * 0.75, PI, PI * 1.25, PI * 1.5, PI * 1.75]
	var active := int(_phase)
	for i in range(angles.size()):
		var angle: float = angles[i]
		var point := center + Vector2(round(cos(angle) * 19.0), round(sin(angle) * 15.0))
		draw_line(center, point, deep, 2.0, false)
		var color := pale if i == active else cyan
		draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6)), color)
	draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), deep)
	draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), pale)


func _dibujar_froslia(center: Vector2) -> void:
	# Cristales que crecen en secuencia como escarcha.
	var ice := Color("#A9E7F2")
	var bright := Color("#F0FFFF")
	var shade := Color("#548EA8")
	var active := int(_phase)
	for i in range(6):
		var angle := TAU * float(i) / 6.0
		var distance := 10.0 if i == active else 15.0
		var point := center + Vector2(round(cos(angle) * distance), round(sin(angle) * distance * 0.72))
		var crystal_color := bright if i == active else ice
		draw_rect(Rect2(point - Vector2(2, 5), Vector2(4, 10)), shade)
		draw_rect(Rect2(point - Vector2(1, 4), Vector2(2, 8)), crystal_color)
	draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), shade)
	draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), bright)
