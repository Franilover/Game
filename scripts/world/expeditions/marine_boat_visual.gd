extends Node2D
class_name MarineBoatVisual
## Barco pixel-art construido con bloques discretos; acompaña al jugador.

var _tiempo: float = 0.0
var _velocidad: Vector2 = Vector2.ZERO
var _intensidad_movimiento: float = 0.0
var _rumbo: float = 0.0


func _ready() -> void:
	z_index = -1
	z_as_relative = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_tiempo += delta
	var jugador := get_parent() as CharacterBody2D
	if is_instance_valid(jugador):
		_velocidad = jugador.velocity
	else:
		_velocidad = Vector2.ZERO
	_intensidad_movimiento = clampf(_velocidad.length() / 100.0, 0.0, 1.0)
	if _velocidad.length_squared() > 36.0:
		_rumbo = _velocidad.angle() + PI * 0.5
	var balanceo := sin(_tiempo * 1.15) * 0.012
	var inclinacion := clampf(_velocidad.x / 180.0, -1.0, 1.0) * 0.035
	rotation = lerp_angle(rotation, _rumbo + balanceo + inclinacion, 1.0 - exp(-delta * 4.0))
	position.y = sin(_tiempo * 2.1) * 1.6 + sin(_tiempo * 3.7) * 0.55
	queue_redraw()


func _draw() -> void:
	_dibujar_ondas()
	_dibujar_casco()


func _dibujar_ondas() -> void:
	var pulso := 0.5 + 0.5 * sin(_tiempo * 3.0)
	var opacidad := 0.22 + _intensidad_movimiento * 0.24
	var agua_clara := Color(0.54, 0.82, 0.84, opacidad)
	var agua_sombra := Color(0.08, 0.32, 0.40, opacidad * 0.8)
	var extension := 4.0 + _intensidad_movimiento * 9.0
	var desfase := sin(_tiempo * 4.2) * 3.0
	# Estelas laterales y ondas de proa; se desplazan con la velocidad del barco.
	for lado in [-1.0, 1.0]:
		var x: float = lado * (25.0 + extension + pulso * 2.0)
		draw_rect(Rect2(x - 7.0, -17.0 + desfase, 8.0, 2.0), agua_clara)
		draw_rect(Rect2(x - 11.0, 3.0 - desfase, 10.0, 2.0), agua_sombra)
		draw_rect(Rect2(x - 5.0, 22.0 + desfase, 7.0, 2.0), agua_clara)
	var proa := -35.0 - extension
	draw_rect(Rect2(-7.0, proa, 14.0, 2.0), agua_clara)
	draw_rect(Rect2(-12.0, proa - 4.0, 5.0, 2.0), agua_sombra)
	draw_rect(Rect2(7.0, proa - 4.0, 5.0, 2.0), agua_sombra)
	if _intensidad_movimiento > 0.08:
		var estela := 30.0 + _intensidad_movimiento * 16.0
		for i in range(3):
			var ancho := 8.0 + _intensidad_movimiento * 5.0 - float(i) * 1.5
			var desplazamiento_estela := estela * 0.05
			draw_rect(Rect2(-ancho * 0.5, 32.0 + float(i) * 5.0 + desfase + desplazamiento_estela, ancho, 2.0), agua_clara)
			draw_rect(Rect2(-ancho * 0.5, 40.0 + float(i) * 5.0 + desplazamiento_estela, ancho * 0.65, 2.0), agua_sombra)


func _dibujar_casco() -> void:
	# Casco de madera con silueta escalonada, sin polígonos suavizados.
	var sombra := Color("#102F38")
	var borde := Color("#3A2118")
	var madera_oscura := Color("#75452A")
	var madera := Color("#A96A3B")
	var madera_clara := Color("#D49A58")
	var cubierta := Color("#C58A4E")
	# Sombra inferior del casco.
	draw_rect(Rect2(-19.0, -30.0, 38.0, 62.0), sombra)
	# Silueta de proa y popa.
	draw_rect(Rect2(-15.0, -38.0, 30.0, 8.0), borde)
	draw_rect(Rect2(-19.0, -30.0, 38.0, 48.0), borde)
	draw_rect(Rect2(-15.0, 18.0, 30.0, 8.0), borde)
	draw_rect(Rect2(-11.0, 26.0, 22.0, 5.0), borde)
	# Interior de madera.
	draw_rect(Rect2(-15.0, -34.0, 30.0, 8.0), madera_oscura)
	draw_rect(Rect2(-15.0, -26.0, 30.0, 40.0), madera)
	draw_rect(Rect2(-11.0, 14.0, 22.0, 8.0), madera_oscura)
	draw_rect(Rect2(-7.0, 22.0, 14.0, 4.0), madera_oscura)
	# Listones y borda.
	for y in [-18.0, -6.0, 6.0]:
		draw_rect(Rect2(-14.0, y, 28.0, 2.0), madera_clara)
	draw_rect(Rect2(-11.0, -28.0, 22.0, 4.0), cubierta)
	draw_rect(Rect2(-11.0, -2.0, 22.0, 7.0), cubierta)
	draw_rect(Rect2(-11.0, 10.0, 22.0, 4.0), cubierta)
	draw_rect(Rect2(-15.0, -30.0, 3.0, 42.0), madera_clara)
	draw_rect(Rect2(12.0, -30.0, 3.0, 42.0), madera_oscura)
	# Banco y mástil bajo.
	draw_rect(Rect2(-10.0, -13.0, 20.0, 4.0), madera_clara)
	draw_rect(Rect2(-2.0, -25.0, 4.0, 11.0), borde)
	# Remos cortos a ambos lados de la borda.
	draw_rect(Rect2(-29.0, -8.0, 14.0, 3.0), madera_clara)
	draw_rect(Rect2(15.0, -8.0, 14.0, 3.0), madera_oscura)
