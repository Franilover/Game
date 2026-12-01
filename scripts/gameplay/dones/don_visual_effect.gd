extends Node2D
class_name DonVisualEffect

## Efectos de Dones dibujados con bloques enteros para conservar el pixel art.
## No utiliza texturas, shaders ni partículas costosas.

var tipo: String = ""
var duracion: float = 1.0
var tiempo: float = 0.0


func configurar(tipo_efecto: String, duracion_efecto: float) -> void:
	tipo = tipo_efecto
	duracion = maxf(duracion_efecto, 0.08)
	tiempo = 0.0
	queue_redraw()


func reiniciar(duracion_efecto: float) -> void:
	duracion = maxf(duracion_efecto, 0.08)
	tiempo = 0.0
	queue_redraw()


func _ready() -> void:
	z_index = 30
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	tiempo += maxf(delta, 0.0)
	if tiempo >= duracion:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progreso := clampf(tiempo / duracion, 0.0, 1.0)
	var pulso := sin(tiempo * 12.0)
	match tipo:
		"brasa":
			_dibujar_brasa(progreso, pulso)
		"manantial":
			_dibujar_manantial(progreso, pulso)
		"velo":
			_dibujar_velo(progreso, pulso)


func _dibujar_brasa(progreso: float, pulso: float) -> void:
	var alpha := 0.92 * (1.0 - progreso * 0.45)
	var llama := Color(1.0, 0.28, 0.055, alpha)
	var luz := Color(1.0, 0.72, 0.18, alpha)
	var centro := Color(1.0, 0.91, 0.48, alpha)
	var salto := 2.0 if pulso > 0.0 else 0.0
	# Lenguas de fuego en los laterales y parte inferior de la criatura.
	for lado in [-1.0, 1.0]:
		draw_rect(Rect2(Vector2(lado * 11.0, -8.0 - salto), Vector2(3, 9)), llama)
		draw_rect(Rect2(Vector2(lado * 8.0, 2.0 + salto), Vector2(3, 7)), luz)
		draw_rect(Rect2(Vector2(lado * 12.0, 4.0), Vector2(2, 4)), centro)
	draw_rect(Rect2(Vector2(-7, 11 + salto), Vector2(4, 3)), llama)
	draw_rect(Rect2(Vector2(3, 12 - salto), Vector2(4, 3)), luz)
	draw_rect(Rect2(Vector2(-2, 15), Vector2(4, 2)), centro)
	# Chispas cuadradas que ascienden mientras dura la quemadura.
	var chispa_y := -17.0 - fposmod(tiempo * 13.0, 8.0)
	draw_rect(Rect2(Vector2(-13, chispa_y), Vector2(2, 2)), luz)
	draw_rect(Rect2(Vector2(10, chispa_y - 5.0), Vector2(2, 2)), centro)


func _dibujar_manantial(progreso: float, pulso: float) -> void:
	var alpha := 0.9 * (1.0 - progreso)
	var agua := Color(0.22, 0.72, 1.0, alpha)
	var claro := Color(0.72, 0.94, 1.0, alpha)
	var brillo := Color(1.0, 1.0, 1.0, alpha)
	var subida := fposmod(tiempo * 9.0, 9.0)
	# Dos arcos de agua segmentados y gotas ascendentes.
	for lado in [-1.0, 1.0]:
		draw_rect(Rect2(Vector2(lado * 13.0, -5.0), Vector2(3, 10)), agua)
		draw_rect(Rect2(Vector2(lado * 10.0, -11.0), Vector2(3, 3)), claro)
		draw_rect(Rect2(Vector2(lado * 8.0, 7.0), Vector2(3, 3)), claro)
	draw_rect(Rect2(Vector2(-5, -17.0 + subida), Vector2(3, 3)), claro)
	draw_rect(Rect2(Vector2(4, -20.0 + subida), Vector2(2, 2)), brillo)
	draw_rect(Rect2(Vector2(-2, -1 + pulso), Vector2(4, 4)), brillo)
	draw_rect(Rect2(Vector2(-1, 0 + pulso), Vector2(2, 2)), agua)


func _dibujar_velo(progreso: float, pulso: float) -> void:
	var alpha := 0.82 * (1.0 - progreso * 0.35)
	var borde := Color(0.35, 0.82, 1.0, alpha)
	var luz := Color(0.78, 0.96, 1.0, alpha)
	var acento := Color(0.42, 0.62, 1.0, alpha)
	var expansion := 1.0 if pulso > 0.0 else 0.0
	# Aro protector octogonal, formado por segmentos cuadrados separados.
	draw_rect(Rect2(Vector2(-5, -25 - expansion), Vector2(10, 3)), luz)
	draw_rect(Rect2(Vector2(-5, 22 + expansion), Vector2(10, 3)), borde)
	draw_rect(Rect2(Vector2(-18 - expansion, -13), Vector2(3, 10)), borde)
	draw_rect(Rect2(Vector2(15 + expansion, -13), Vector2(3, 10)), borde)
	draw_rect(Rect2(Vector2(-13, -21), Vector2(5, 3)), acento)
	draw_rect(Rect2(Vector2(8, -21), Vector2(5, 3)), acento)
	draw_rect(Rect2(Vector2(-13, 18), Vector2(5, 3)), acento)
	draw_rect(Rect2(Vector2(8, 18), Vector2(5, 3)), acento)
	# Destellos en los cuatro puntos cardinales.
	draw_rect(Rect2(Vector2(-1, -29), Vector2(2, 3)), luz)
	draw_rect(Rect2(Vector2(-1, 26), Vector2(2, 3)), luz)
	draw_rect(Rect2(Vector2(-22, -1), Vector2(3, 2)), luz)
	draw_rect(Rect2(Vector2(19, -1), Vector2(3, 2)), luz)
