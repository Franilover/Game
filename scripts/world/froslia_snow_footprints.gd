extends Node2D
class_name FrosliaSnowFootprints

## Efectos locales de pisadas para la nieve de Froslia.
## No modifica el TileMapDual: cada huella es una marca temporal independiente.

const DISTANCIA_PASO: float = 22.0
const DURACION_HUELLA: float = 3.2
const MAX_HUELLAS_VISIBLES: int = 48
const TELETRANSPORTE_MAXIMO: float = 160.0

var _capa_nieve: TileMapDual
var _jugador: Node2D
var _ultima_posicion: Vector2 = Vector2.ZERO
var _distancia_hasta_paso: float = DISTANCIA_PASO
var _pie_izquierdo: bool = true
var _huellas: Array[Sprite2D] = []
var _textura_huella: Texture2D
var _textura_nieve: Texture2D


func configurar(capa_nieve: TileMapDual) -> void:
	_capa_nieve = capa_nieve
	_textura_huella = _crear_textura_huella()
	_textura_nieve = _crear_textura_nieve()


func _process(_delta: float) -> void:
	if not is_instance_valid(_capa_nieve):
		return
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
		if not is_instance_valid(_jugador):
			return
		_ultima_posicion = _jugador.global_position
		_distancia_hasta_paso = DISTANCIA_PASO
		return

	var posicion_actual := _jugador.global_position
	var desplazamiento := posicion_actual - _ultima_posicion
	var distancia := desplazamiento.length()
	if distancia > TELETRANSPORTE_MAXIMO:
		_ultima_posicion = posicion_actual
		_distancia_hasta_paso = DISTANCIA_PASO
		return
	if distancia < 0.01:
		return

	var direccion := desplazamiento / distancia
	var cursor := _ultima_posicion
	var distancia_restante := distancia
	while distancia_restante >= _distancia_hasta_paso:
		cursor += direccion * _distancia_hasta_paso
		var posicion_pie := cursor + Vector2(0.0, 8.0)
		if _esta_sobre_nieve(posicion_pie):
			_crear_huella(posicion_pie, direccion)
		distancia_restante -= _distancia_hasta_paso
		_distancia_hasta_paso = DISTANCIA_PASO

	_distancia_hasta_paso -= distancia_restante
	_ultima_posicion = posicion_actual


func _esta_sobre_nieve(posicion_global: Vector2) -> bool:
	var posicion_local := _capa_nieve.to_local(posicion_global)
	var celda := _capa_nieve.local_to_map(posicion_local)
	return _capa_nieve.get_cell_source_id(celda) >= 0


func _crear_huella(posicion: Vector2, direccion: Vector2) -> void:
	var marca := Sprite2D.new()
	marca.name = "HuellaNieve"
	marca.texture = _textura_huella
	marca.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marca.centered = true
	var lateral := Vector2(-direccion.y, direccion.x)
	var posicion_marca := posicion + lateral * (2.0 if _pie_izquierdo else -2.0)
	marca.rotation = direccion.angle() + PI * 0.5
	marca.flip_h = not _pie_izquierdo
	marca.modulate = Color(1.0, 1.0, 1.0, 0.78)
	marca.z_as_relative = false
	marca.z_index = 1000 + int(posicion.y - 8.0 + 2.0) - 1
	add_child(marca)
	marca.global_position = posicion_marca
	_huellas.append(marca)
	_pie_izquierdo = not _pie_izquierdo

	if _huellas.size() > MAX_HUELLAS_VISIBLES:
		var anterior: Sprite2D = _huellas.pop_front()
		if is_instance_valid(anterior):
			anterior.queue_free()

	var desvanecer := create_tween()
	desvanecer.tween_property(marca, "modulate:a", 0.0, DURACION_HUELLA)
	desvanecer.tween_callback(marca.queue_free)

	_emitir_nieve_desplazada(posicion, lateral, marca.z_index + 1)


func _emitir_nieve_desplazada(posicion: Vector2, lateral: Vector2, profundidad: int) -> void:
	for direccion_lateral: Vector2 in [lateral, -lateral]:
		var particulas := CPUParticles2D.new()
		particulas.name = "NieveDesplazada"
		particulas.texture = _textura_nieve
		particulas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		particulas.amount = 3
		particulas.lifetime = 0.28
		particulas.one_shot = true
		particulas.explosiveness = 1.0
		particulas.direction = direccion_lateral
		particulas.spread = 32.0
		particulas.initial_velocity_min = 9.0
		particulas.initial_velocity_max = 19.0
		particulas.gravity = Vector2(0.0, 24.0)
		particulas.scale_amount_min = 0.55
		particulas.scale_amount_max = 0.9
		particulas.color = Color(0.91, 0.96, 1.0, 0.9)
		particulas.local_coords = true
		particulas.z_as_relative = false
		particulas.z_index = profundidad
		add_child(particulas)
		particulas.global_position = posicion
		particulas.emitting = true

		var liberar := create_tween()
		liberar.tween_interval(0.65)
		liberar.tween_callback(particulas.queue_free)


func _crear_textura_huella() -> Texture2D:
	var imagen := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(2, 20):
		var progreso := float(y - 2) / 17.0
		var ancho := 2.3 + 3.0 * sin(progreso * PI * 0.88)
		for x in range(16):
			var distancia := absf(float(x) - 7.5)
			if distancia > ancho:
				continue
			if distancia >= ancho - 1.0:
				imagen.set_pixel(x, y, Color(0.86, 0.94, 1.0, 0.62))
			else:
				imagen.set_pixel(x, y, Color(0.48, 0.64, 0.77, 0.48))
	# Talón: una pequeña depresión que hace reconocible la forma de la pisada.
	for x in range(6, 10):
		imagen.set_pixel(x, 19, Color(0.57, 0.71, 0.83, 0.42))
	return ImageTexture.create_from_image(imagen)


func _crear_textura_nieve() -> Texture2D:
	var imagen := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	for punto: Vector2i in [Vector2i(1, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 3)]:
		imagen.set_pixel(punto.x, punto.y, Color.WHITE)
	return ImageTexture.create_from_image(imagen)
