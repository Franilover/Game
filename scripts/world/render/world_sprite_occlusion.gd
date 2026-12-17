extends Node
class_name WorldSpriteOcclusion

## Desvanece sprites grandes del entorno cuando el jugador camina por detrás.
## El área de oclusión se calcula desde los límites reales del Sprite2D.

const INTERVALO_PROCESO := 1.0 / 30.0

@export_range(0.1, 1.0, 0.05) var opacidad_oculta: float = 0.38
@export_range(1.0, 16.0, 0.5) var velocidad_transicion: float = 8.0
@export_range(0.0, 0.5, 0.01) var inicio_zona_trasera: float = 0.08
@export_range(0.5, 1.0, 0.01) var fin_zona_trasera: float = 0.72

var _jugador: Node2D = null
var _sprites: Array[Sprite2D] = []
var _sprite_ids: Array[int] = []
var _opacidad_original: Dictionary = {}
var _limites_globales_cache: Dictionary = {}
var _transformaciones_cache: Dictionary = {}
var _texturas_cache: Dictionary = {}
var _tiempo_proceso_acumulado: float = 0.0

func configurar(jugador: Node2D = null) -> void:
	add_to_group("world_sprite_occlusion_manager")
	_jugador = jugador
	for nodo in get_tree().get_nodes_in_group("world_sprite_occluders"):
		registrar_sprite(nodo as Sprite2D)

func registrar_sprite(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or _sprites.has(sprite):
		return
	_sprites.append(sprite)
	var id := sprite.get_instance_id()
	_sprite_ids.append(id)
	var transformacion := sprite.get_global_transform()
	_opacidad_original[id] = sprite.modulate.a
	_transformaciones_cache[id] = transformacion
	_texturas_cache[id] = sprite.texture
	_limites_globales_cache[id] = transformacion * sprite.get_rect()

func _process(delta: float) -> void:
	# La oclusión es visual; 30 Hz mantienen fluida la transición y reducen
	# a la mitad el coste de revisar árboles y edificios cada frame.
	_tiempo_proceso_acumulado += maxf(delta, 0.0)
	if _tiempo_proceso_acumulado < INTERVALO_PROCESO:
		return
	var paso := _tiempo_proceso_acumulado
	_tiempo_proceso_acumulado = 0.0

	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return
	for indice in range(_sprites.size() - 1, -1, -1):
		var sprite := _sprites[indice]
		if not is_instance_valid(sprite):
			var sprite_id := _sprite_ids[indice]
			_sprites.remove_at(indice)
			_sprite_ids.remove_at(indice)
			_opacidad_original.erase(sprite_id)
			_limites_globales_cache.erase(sprite_id)
			_transformaciones_cache.erase(sprite_id)
			_texturas_cache.erase(sprite_id)
			continue
		var destino := _opacidad_objetivo(sprite)
		var nueva := move_toward(sprite.modulate.a, destino, paso * velocidad_transicion)
		if not is_equal_approx(sprite.modulate.a, nueva):
			var color := sprite.modulate
			color.a = nueva
			sprite.modulate = color

func _opacidad_objetivo(sprite: Sprite2D) -> float:
	var opacidad_base := float(_opacidad_original.get(sprite.get_instance_id(), 1.0))
	if not sprite.visible or not sprite.is_visible_in_tree():
		return opacidad_base
	var id := sprite.get_instance_id()
	var transformacion := sprite.get_global_transform()
	var textura_cambio: bool = _texturas_cache.get(id, null) != sprite.texture
	if textura_cambio or _transformaciones_cache.get(id, null) != transformacion:
		_transformaciones_cache[id] = transformacion
		_texturas_cache[id] = sprite.texture
		_limites_globales_cache[id] = transformacion * sprite.get_rect()
	var limites_variant: Variant = _limites_globales_cache.get(id, Rect2())
	if not limites_variant is Rect2:
		return opacidad_base
	var limites_globales: Rect2 = limites_variant
	if limites_globales.size.x <= 0.0 or limites_globales.size.y <= 0.0:
		return opacidad_base
	var inicio_y := limites_globales.position.y + limites_globales.size.y * inicio_zona_trasera
	var fin_y := limites_globales.position.y + limites_globales.size.y * fin_zona_trasera
	var alto_zona := maxf(fin_y - inicio_y, 0.0)
	var zona_trasera := Rect2(
		Vector2(limites_globales.position.x + limites_globales.size.x * 0.04, inicio_y),
		Vector2(limites_globales.size.x * 0.92, alto_zona)
	)
	if zona_trasera.has_point(_jugador.global_position):
		return opacidad_base * opacidad_oculta
	return opacidad_base

func limpiar() -> void:
	for sprite in _sprites:
		if is_instance_valid(sprite):
			var color := sprite.modulate
			color.a = float(_opacidad_original.get(sprite.get_instance_id(), 1.0))
			sprite.modulate = color
	_sprites.clear()
	_sprite_ids.clear()
	_opacidad_original.clear()
	_limites_globales_cache.clear()
	_transformaciones_cache.clear()
	_texturas_cache.clear()
	_tiempo_proceso_acumulado = 0.0
