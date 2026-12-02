extends Node2D
class_name FrosliaSnowFootprints

## Pisadas temporales resueltas por shader sobre el TileMap de nieve existente.
## No genera Sprite2D, texturas, geometría ni nodos de partículas.

const SNOW_FOOTPRINT_SHADER: Shader = preload("res://assets/shaders/nieve_pisadas.gdshader")
const DISTANCIA_PASO: float = 22.0
const DURACION_HUELLA: float = 3.2
const MAX_HUELLAS_VISIBLES: int = 16
const TELETRANSPORTE_MAXIMO: float = 160.0

var _capa_nieve: TileMapDual
var _jugador: Node2D
var _material_huellas: ShaderMaterial
var _ultima_posicion: Vector2 = Vector2.ZERO
var _distancia_hasta_paso: float = DISTANCIA_PASO
var _pie_izquierdo: bool = true
var _huellas: Array[Vector4] = []


func configurar(capa_nieve: TileMapDual) -> void:
	_capa_nieve = capa_nieve
	if not is_instance_valid(_capa_nieve):
		return
	_material_huellas = ShaderMaterial.new()
	_material_huellas.shader = SNOW_FOOTPRINT_SHADER
	_capa_nieve.display_material = _material_huellas


func _process(delta: float) -> void:
	if not is_instance_valid(_capa_nieve) or not is_instance_valid(_material_huellas):
		return
	_actualizar_edad_huellas(delta)
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
		if not is_instance_valid(_jugador):
			return
		_ultima_posicion = _jugador.global_position
		_distancia_hasta_paso = DISTANCIA_PASO
		return

	var estado: Variant = _jugador.get("state")
	if estado is int and int(estado) in [3, 4]:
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
			_registrar_huella(posicion_pie, direccion)
		distancia_restante -= _distancia_hasta_paso
		_distancia_hasta_paso = DISTANCIA_PASO

	_distancia_hasta_paso -= distancia_restante
	_ultima_posicion = posicion_actual


func _esta_sobre_nieve(posicion_global: Vector2) -> bool:
	var posicion_local := _capa_nieve.to_local(posicion_global)
	var celda := _capa_nieve.local_to_map(posicion_local)
	return _capa_nieve.get_cell_source_id(celda) >= 0


func _registrar_huella(posicion: Vector2, direccion: Vector2) -> void:
	var lateral := Vector2(-direccion.y, direccion.x)
	var desplazamiento_lateral := 3.5 if _pie_izquierdo else -3.5
	var posicion_marca := posicion + lateral * desplazamiento_lateral
	_huellas.append(Vector4(posicion_marca.x, posicion_marca.y, 0.0, direccion.angle()))
	_pie_izquierdo = not _pie_izquierdo
	while _huellas.size() > MAX_HUELLAS_VISIBLES:
		_huellas.remove_at(0)
	_actualizar_uniformes()


func _actualizar_edad_huellas(delta: float) -> void:
	if _huellas.is_empty():
		return
	for indice in range(_huellas.size() - 1, -1, -1):
		var huella := _huellas[indice]
		huella.z += delta
		if huella.z >= DURACION_HUELLA:
			_huellas.remove_at(indice)
		else:
			_huellas[indice] = huella
	_actualizar_uniformes()


func _actualizar_uniformes() -> void:
	if not is_instance_valid(_material_huellas):
		return
	var datos := PackedVector4Array()
	for huella in _huellas:
		datos.append(huella)
	_material_huellas.set_shader_parameter("huellas", datos)
	_material_huellas.set_shader_parameter("cantidad_huellas", datos.size())
