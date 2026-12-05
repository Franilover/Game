extends Node
class_name WorldSpriteOcclusion

## Desvanece sprites grandes del entorno cuando el jugador camina por detrás.
## El área de oclusión se calcula desde los límites reales del Sprite2D.

@export_range(0.1, 1.0, 0.05) var opacidad_oculta: float = 0.38
@export_range(1.0, 16.0, 0.5) var velocidad_transicion: float = 8.0
@export_range(0.0, 0.5, 0.01) var inicio_zona_trasera: float = 0.08
@export_range(0.5, 1.0, 0.01) var fin_zona_trasera: float = 0.72

var _jugador: Node2D = null
var _sprites: Array[Sprite2D] = []
var _opacidad_original: Dictionary = {}

func configurar(jugador: Node2D = null) -> void:
	add_to_group("world_sprite_occlusion_manager")
	_jugador = jugador
	for nodo in get_tree().get_nodes_in_group("world_sprite_occluders"):
		registrar_sprite(nodo as Sprite2D)

func registrar_sprite(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or _sprites.has(sprite):
		return
	_sprites.append(sprite)
	_opacidad_original[sprite.get_instance_id()] = sprite.modulate.a

func _process(delta: float) -> void:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return
	for indice in range(_sprites.size() - 1, -1, -1):
		var sprite := _sprites[indice]
		if not is_instance_valid(sprite):
			_sprites.remove_at(indice)
			continue
		var destino := _opacidad_objetivo(sprite)
		var nueva := move_toward(sprite.modulate.a, destino, delta * velocidad_transicion)
		if not is_equal_approx(sprite.modulate.a, nueva):
			var color := sprite.modulate
			color.a = nueva
			sprite.modulate = color

func _opacidad_objetivo(sprite: Sprite2D) -> float:
	var opacidad_base := float(_opacidad_original.get(sprite.get_instance_id(), 1.0))
	if not sprite.visible or not sprite.is_visible_in_tree():
		return opacidad_base
	var rect_local := sprite.get_rect()
	if rect_local.size.x <= 0.0 or rect_local.size.y <= 0.0:
		return opacidad_base
	var limites_globales: Rect2 = sprite.get_global_transform() * rect_local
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
	_opacidad_original.clear()
