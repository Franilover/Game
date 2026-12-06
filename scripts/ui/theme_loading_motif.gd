extends Control
## Icono del reino para la transición de carga. Usa los recursos oficiales de Menus/Iconos.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ICONOS := {
	"default": preload("res://assets/art/UI/Menus/Iconos/Torres.png"),
	"torres": preload("res://assets/art/UI/Menus/Iconos/Torres.png"),
	"froslia": preload("res://assets/art/UI/Menus/Iconos/Froslia.png"),
	"omnisia": preload("res://assets/art/UI/Menus/Iconos/Omnisia.png"),
	"saltus": preload("res://assets/art/UI/Menus/Iconos/Saltus.png")
}
const FRAME_INTERVAL := 1.0 / 12.0
const ICON_MAX_SIZE := Vector2(36.0, 36.0)

var _icono: Texture2D
var _phase := 0.0
var _frame_accumulator := 0.0


func _ready() -> void:
	var tema := PIXEL_UI_THEME.current_theme().to_lower()
	_icono = ICONOS.get(tema, ICONOS["default"]) as Texture2D
	custom_minimum_size = Vector2(56.0, 48.0)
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
	if _icono == null:
		return
	var escala := 1.0 + (sin(_phase * TAU / 8.0) + 1.0) * 0.035
	var tamano := _icono.get_size()
	if tamano.x <= 0.0 or tamano.y <= 0.0:
		return
	var factor := minf(ICON_MAX_SIZE.x / tamano.x, ICON_MAX_SIZE.y / tamano.y) * escala
	var destino := tamano * factor
	var posicion := (size - destino) * 0.5
	var opacidad := 0.82 + (sin(_phase * TAU / 8.0) + 1.0) * 0.09
	draw_texture_rect(_icono, Rect2(posicion, destino), false, Color(1.0, 1.0, 1.0, opacidad))
