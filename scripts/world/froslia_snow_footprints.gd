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
	var posicion_marca := posicion + lateral * (3.5 if _pie_izquierdo else -3.5)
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
		particulas.amount = 2
		particulas.lifetime = 0.28
		particulas.one_shot = true
		particulas.explosiveness = 1.0
		particulas.direction = direccion_lateral
		particulas.spread = 24.0
		particulas.initial_velocity_min = 6.0
		particulas.initial_velocity_max = 11.0
		particulas.gravity = Vector2(0.0, 24.0)
		particulas.scale_amount_min = 0.3
		particulas.scale_amount_max = 0.5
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
	var imagen := Image.create(6, 8, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	# Silueta pixelada compacta: punta ancha, empeine y talón escalonado.
	var filas: Array[String] = [
		".####.",
		"######",
		"######",
		".####.",
		".####.",
		".####.",
		"..##..",
		"..##..",
	]
	for y in range(filas.size()):
		for x in range(filas[y].length()):
			if filas[y][x] == "#":
				var borde := x == 0 or x == 5 or y == 0 or y == 7
				var tono := Color(0.86, 0.94, 1.0, 0.66) if borde else Color(0.48, 0.64, 0.77, 0.52)
				imagen.set_pixel(x, y, tono)
	return ImageTexture.create_from_image(imagen)


func _crear_textura_nieve() -> Texture2D:
	var imagen := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	imagen.set_pixel(0, 0, Color.WHITE)
	imagen.set_pixel(1, 1, Color.WHITE)
	return ImageTexture.create_from_image(imagen)
