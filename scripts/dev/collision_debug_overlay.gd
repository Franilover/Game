extends Node2D
class_name CollisionDebugOverlay

const COLOR_CUERPO := Color(0.25, 0.92, 0.42, 0.95)
const COLOR_HURTBOX := Color(1.0, 0.72, 0.18, 0.98)
const COLOR_ATAQUE := Color(1.0, 0.24, 0.22, 0.98)
const COLOR_AREA := Color(0.34, 0.72, 1.0, 0.95)

var _activo: bool = false
var _tiempo_actualizacion: float = 0.0


func _ready() -> void:
	set_process(false)
	visible = false


func establecer_activo(activo: bool) -> void:
	_activo = activo
	visible = activo
	_tiempo_actualizacion = 0.0
	set_process(activo)
	queue_redraw()


func _process(delta: float) -> void:
	if not _activo:
		return
	_tiempo_actualizacion += delta
	if _tiempo_actualizacion < 0.10:
		return
	_tiempo_actualizacion = 0.0
	queue_redraw()


func _draw() -> void:
	if not _activo or not is_inside_tree():
		return
	var raiz := get_tree().root
	var formas := raiz.find_children("*", "CollisionShape2D", true, false)
	for nodo in formas:
		var colision := nodo as CollisionShape2D
		if not is_instance_valid(colision) or colision.disabled or colision.shape == null:
			continue
		var color := _obtener_color(colision)
		var transformacion := global_transform.affine_inverse() * colision.global_transform
		draw_set_transform_matrix(transformacion)
		_dibujar_forma(colision.shape, color)
	var poligonos := raiz.find_children("*", "CollisionPolygon2D", true, false)
	for nodo in poligonos:
		var poligono := nodo as CollisionPolygon2D
		if not is_instance_valid(poligono) or poligono.disabled or poligono.polygon.size() < 2:
			continue
		draw_set_transform_matrix(global_transform.affine_inverse() * poligono.global_transform)
		var puntos := poligono.polygon.duplicate()
		puntos.append(puntos[0])
		draw_polyline(puntos, _obtener_color(poligono), 1.0, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _obtener_color(colision: Node) -> Color:
	var padre := colision.get_parent()
	if padre is Area2D:
		var nombre := str(padre.name).to_lower()
		if nombre.contains("hurtbox"):
			return COLOR_HURTBOX
		if nombre.contains("hitbox"):
			return COLOR_ATAQUE
		if padre.get_parent() is CombatProjectile:
			return COLOR_ATAQUE
		return COLOR_AREA
	return COLOR_CUERPO


func _dibujar_forma(forma: Shape2D, color: Color) -> void:
	if forma is RectangleShape2D:
		var rectangulo := forma as RectangleShape2D
		draw_rect(Rect2(-rectangulo.size * 0.5, rectangulo.size), color, false, 1.0)
	elif forma is CircleShape2D:
		draw_arc(Vector2.ZERO, (forma as CircleShape2D).radius, 0.0, TAU, 32, color, 1.0, true)
	elif forma is CapsuleShape2D:
		var capsula := forma as CapsuleShape2D
		var centro := maxf(capsula.height * 0.5 - capsula.radius, 0.0)
		draw_arc(Vector2(0.0, -centro), capsula.radius, PI, TAU, 16, color, 1.0, true)
		draw_arc(Vector2(0.0, centro), capsula.radius, 0.0, PI, 16, color, 1.0, true)
		draw_line(Vector2(-capsula.radius, -centro), Vector2(-capsula.radius, centro), color, 1.0)
		draw_line(Vector2(capsula.radius, -centro), Vector2(capsula.radius, centro), color, 1.0)
	elif forma is SegmentShape2D:
		var segmento := forma as SegmentShape2D
		draw_line(segmento.a, segmento.b, color, 2.0)
	elif forma is ConvexPolygonShape2D:
		var puntos := (forma as ConvexPolygonShape2D).points
		if puntos.size() >= 2:
			var contorno := puntos.duplicate()
			contorno.append(contorno[0])
			draw_polyline(contorno, color, 1.0, false)
	elif forma is SeparationRayShape2D:
		var rayo := forma as SeparationRayShape2D
		draw_line(Vector2.ZERO, Vector2(0.0, rayo.length), color, 1.0)
