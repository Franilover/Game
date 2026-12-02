extends Node2D
class_name PlayerDynamicShadow

## Sombra proyectada sencilla para el jugador. La dirección y longitud responden
## a las fuentes de luz registradas en el grupo world_shadow_lights.

const COLOR_SOMBRA := Color(0.035, 0.025, 0.02, 0.30)
const OPACIDAD_SOL := 0.105
const DIRECCION_SOL: Vector2 = Vector2(0.863, 0.505)
const INTERVALO_BUSQUEDA := 0.35
const DISTANCIA_MAXIMA_LUZ := 360.0

var _luces: Array[Light2D] = []
var _temporizador_busqueda := 0.0
var _desplazamiento: Vector2 = DIRECCION_SOL * 4.0
var _longitud := 12.0
var _ancho := 8.0
var _opacidad := OPACIDAD_SOL


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actualizar_lista_luces()


func _process(delta: float) -> void:
	_temporizador_busqueda += delta
	if _temporizador_busqueda >= INTERVALO_BUSQUEDA:
		_temporizador_busqueda = 0.0
		_actualizar_lista_luces()
	_actualizar_proyeccion(delta)


func _actualizar_lista_luces() -> void:
	_luces.clear()
	for nodo in get_tree().get_nodes_in_group("world_shadow_lights"):
		if nodo is Light2D and is_instance_valid(nodo):
			_luces.append(nodo as Light2D)


func _actualizar_proyeccion(delta: float) -> void:
	var origen := get_parent() as Node2D
	if not is_instance_valid(origen):
		return

	var mejor_peso := 0.0
	var mejor_direccion := DIRECCION_SOL
	var mejor_longitud := 12.0
	var mejor_ancho := 8.0

	for luz in _luces:
		if not is_instance_valid(luz) or not luz.is_visible_in_tree() or not luz.enabled:
			continue
		var distancia_vector := origen.global_position - luz.global_position
		var distancia := distancia_vector.length()
		if distancia < 1.0 or distancia > DISTANCIA_MAXIMA_LUZ:
			continue

		var energia := maxf(luz.energy, 0.0)
		if energia <= 0.02:
			continue
		var alcance := 190.0
		if luz is PointLight2D:
			alcance = clampf((luz as PointLight2D).texture_scale * 95.0, 80.0, DISTANCIA_MAXIMA_LUZ)
		var cercania := 1.0 - clampf(distancia / alcance, 0.0, 1.0)
		var peso := energia * cercania * cercania
		if peso > mejor_peso:
			mejor_peso = peso
			mejor_direccion = distancia_vector.normalized()
			mejor_longitud = lerpf(8.0, 24.0, cercania)
			mejor_ancho = lerpf(5.0, 8.0, cercania)

	var opacidad_objetivo := OPACIDAD_SOL + clampf(mejor_peso * 0.25, 0.0, 0.24)
	var longitud_objetivo := mejor_longitud + (clampf(mejor_peso, 0.0, 1.0) * 8.0)
	var ancho_objetivo := mejor_ancho + (clampf(mejor_peso, 0.0, 1.0) * 2.0)
	var desplazamiento_objetivo := mejor_direccion * (longitud_objetivo * 0.48)
	_desplazamiento = _desplazamiento.lerp(desplazamiento_objetivo, clampf(delta * 7.0, 0.0, 1.0))
	_longitud = lerpf(_longitud, longitud_objetivo, clampf(delta * 6.0, 0.0, 1.0))
	_ancho = lerpf(_ancho, ancho_objetivo, clampf(delta * 6.0, 0.0, 1.0))
	_opacidad = lerpf(_opacidad, opacidad_objetivo, clampf(delta * 5.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	if _opacidad <= 0.005:
		return
	var eje: Vector2 = _desplazamiento.normalized()
	if eje.length_squared() < 0.001:
		eje = DIRECCION_SOL
	var lateral := Vector2(-eje.y, eje.x)
	var centro := _desplazamiento
	var medio_largo: Vector2 = eje * (_longitud * 0.5)
	var medio_ancho: Vector2 = lateral * (_ancho * 0.5)
	var puntos := PackedVector2Array([
		centro - medio_largo - medio_ancho,
		centro + medio_largo - medio_ancho,
		centro + medio_largo + medio_ancho,
		centro - medio_largo + medio_ancho
	])
	var color := COLOR_SOMBRA
	color.a = _opacidad
	draw_colored_polygon(puntos, color)
