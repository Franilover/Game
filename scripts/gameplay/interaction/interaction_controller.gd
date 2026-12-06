extends RefCounted
class_name InteractionController

## Selecciona y ejecuta interacciones contextuales.
## No conoce HUD, inventario ni Supabase.

signal objetivo_cambiado(objetivo: Node)

var objetivo_actual: Node = null
var entity_manager: WorldEntityManager = null

func configurar_entidades(nuevo_entity_manager: WorldEntityManager) -> void:
	entity_manager = nuevo_entity_manager

func buscar_objetivo(player: Node, distancia_base: float) -> Node:
	if player == null or not is_instance_valid(player):
		establecer_objetivo(null)
		return null

	var mejor_objetivo: Node = null
	var mejor_prioridad: int = -2147483648
	var mejor_distancia_sq: float = INF
	var mejor_orientacion: float = -1.0
	var direccion_jugador := Vector2.DOWN
	var facing_variant: Variant = player.get("facing")
	if facing_variant is Vector2 and (facing_variant as Vector2).length_squared() > 0.01:
		direccion_jugador = (facing_variant as Vector2).normalized()

	var candidatos: Array = []
	var vistos: Dictionary = {}

	# Fuente canónica principal: el EntityManager de la zona activa.
	# Tras una transición de zona puede existir un pequeño intervalo en el que
	# una entidad ya está en el SceneTree pero todavía no está registrada.
	if entity_manager != null and is_instance_valid(entity_manager):
		for candidato_variant in entity_manager.obtener_entidades_activas():
			if not candidato_variant is Node:
				continue
			var candidato_registrado := candidato_variant as Node
			if is_instance_valid(candidato_registrado):
				candidatos.append(candidato_registrado)
				vistos[candidato_registrado.get_instance_id()] = true

	# Fallback de runtime: las entidades interactuables siguen marcadas con
	# "interactable". Esto evita perder la interacción durante cambios de zona
	# si el registro del EntityManager todavía no se ha sincronizado.
	var candidatos_grupo := player.get_tree().get_nodes_in_group("interactable")
	# Los NPC de Torres tienen un grupo de ciclo de vida propio. No dependemos
	# de que una transición de interior ya haya añadido "interactable":
	# al iniciar la partida también deben poder seleccionarse desde el exterior.
	var npc_torres := player.get_tree().get_nodes_in_group("torres_game_npc")
	candidatos_grupo.append_array(npc_torres)
	for candidato_variant in candidatos_grupo:
		if not candidato_variant is Node:
			continue
		var candidato_grupo := candidato_variant as Node
		if not is_instance_valid(candidato_grupo):
			continue
		var instance_id := candidato_grupo.get_instance_id()
		if vistos.has(instance_id):
			continue
		vistos[instance_id] = true
		candidatos.append(candidato_grupo)

	for candidato_variant in candidatos:
		if not candidato_variant is Node:
			continue
		var candidato := candidato_variant as Node
		if not is_instance_valid(candidato):
			continue
		if candidato == player:
			continue
		if not candidato is Node2D:
			continue
		if not candidato.is_inside_tree():
			continue
		# Los NPC exteriores pueden seguir registrados en EntityManager aunque
		# estén ocultos al entrar a una casa. Nunca deben ganar la selección.
		if candidato is CanvasItem and not (candidato as CanvasItem).is_visible_in_tree():
			continue
		if not es_objetivo_contextual(candidato):
			continue

		var puede := true
		if candidato.has_method("can_interact"):
			puede = bool(candidato.call("can_interact", player))
		if not puede:
			continue

		var candidato_2d := candidato as Node2D
		var distancia_maxima := maxf(distancia_base, 0.0)
		if candidato.has_method("get_interaction_distance"):
			distancia_maxima = maxf(
				float(candidato.call("get_interaction_distance")),
				0.0
			)

		var distancia_sq: float = player.global_position.distance_squared_to(
			candidato_2d.global_position
		)
		if distancia_sq > distancia_maxima * distancia_maxima:
			continue

		var prioridad := 0
		if candidato.has_method("get_interaction_priority"):
			prioridad = int(candidato.call("get_interaction_priority"))

		# Entre NPC de igual prioridad, favorece al que queda delante del
		# jugador. La distancia resuelve empates y no altera la prioridad de
		# cofres, camas ni objetos recolectables.
		var orientacion := 0.0
		if candidato is Creature and (candidato as Creature).es_dialogable():
			var hacia_objetivo: Vector2 = player.global_position.direction_to(candidato_2d.global_position)
			if hacia_objetivo.length_squared() > 0.01:
				orientacion = maxf(direccion_jugador.dot(hacia_objetivo), 0.0)

		var misma_prioridad := prioridad == mejor_prioridad
		var mejor_orientado := orientacion > mejor_orientacion + 0.15
		var orientacion_equivalente := absf(orientacion - mejor_orientacion) <= 0.15
		if prioridad > mejor_prioridad or (
			misma_prioridad
			and (mejor_orientado or (orientacion_equivalente and distancia_sq < mejor_distancia_sq))
		):
			mejor_prioridad = prioridad
			mejor_distancia_sq = distancia_sq
			mejor_orientacion = orientacion
			mejor_objetivo = candidato

	# Mantiene el objetivo actual cuando dos interacciones de igual prioridad
	# están prácticamente a la misma distancia. Evita que el aviso del HUD
	# parpadee entre objetos/NPC al moverse unos pocos píxeles.
	if _debe_conservar_objetivo_actual(player, mejor_objetivo, mejor_prioridad, mejor_distancia_sq):
		mejor_objetivo = objetivo_actual

	establecer_objetivo(mejor_objetivo)
	return objetivo_actual


func _debe_conservar_objetivo_actual(
	player: Node,
	mejor_objetivo: Node,
	mejor_prioridad: int,
	mejor_distancia_sq: float
) -> bool:
	if mejor_objetivo == null or not is_instance_valid(mejor_objetivo):
		return false
	if objetivo_actual == null or not is_instance_valid(objetivo_actual):
		return false
	if objetivo_actual == mejor_objetivo or not objetivo_actual is Node2D:
		return false
	if not objetivo_actual.is_inside_tree() or objetivo_actual.is_queued_for_deletion():
		return false
	if objetivo_actual is CanvasItem and not (objetivo_actual as CanvasItem).is_visible_in_tree():
		return false
	if not es_objetivo_contextual(objetivo_actual):
		return false
	if objetivo_actual.has_method("can_interact") and not bool(objetivo_actual.call("can_interact", player)):
		return false
	var prioridad_actual := 0
	if objetivo_actual.has_method("get_interaction_priority"):
		prioridad_actual = int(objetivo_actual.call("get_interaction_priority"))
	if prioridad_actual != mejor_prioridad:
		return false
	var distancia_actual_sq := (player as Node2D).global_position.distance_squared_to(
		(objetivo_actual as Node2D).global_position
	)
	var distancia_maxima := 48.0
	if objetivo_actual.has_method("get_interaction_distance"):
		distancia_maxima = maxf(float(objetivo_actual.call("get_interaction_distance")), 0.0)
	if distancia_actual_sq > distancia_maxima * distancia_maxima:
		return false
	return debe_conservar_objetivo(
		prioridad_actual,
		mejor_prioridad,
		distancia_actual_sq,
		mejor_distancia_sq
	)


static func debe_conservar_objetivo(
	prioridad_actual: int,
	prioridad_mejor: int,
	distancia_actual_sq: float,
	distancia_mejor_sq: float,
	margen_px: float = 12.0
) -> bool:
	if prioridad_actual != prioridad_mejor:
		return false
	if not is_finite(distancia_actual_sq) or not is_finite(distancia_mejor_sq):
		return false
	if distancia_actual_sq < 0.0 or distancia_mejor_sq < 0.0:
		return false
	var margen_seguro := maxf(margen_px, 0.0)
	return distancia_actual_sq <= distancia_mejor_sq + margen_seguro * margen_seguro

func es_objetivo_contextual(candidato: Node) -> bool:
	if candidato == null:
		return false
	if candidato.has_method("es_recolectable") and bool(candidato.call("es_recolectable")):
		return true
	if candidato.has_method("es_dialogable") and bool(candidato.call("es_dialogable")):
		return true
	return false

func interactuar(player: Node, mano: String = "derecha") -> bool:
	if objetivo_actual == null or not is_instance_valid(objetivo_actual):
		return false
	if objetivo_actual.has_method("interactuar_con_herramienta"):
		return bool(objetivo_actual.call("interactuar_con_herramienta", player, mano))
	if not objetivo_actual.has_method("interact"):
		return false
	objetivo_actual.call("interact", player)
	return true

func obtener_texto() -> String:
	if objetivo_actual == null or not is_instance_valid(objetivo_actual):
		return ""
	if objetivo_actual.has_method("get_interaction_text"):
		return str(objetivo_actual.call("get_interaction_text"))
	return "Recoger"

func establecer_objetivo(nuevo_objetivo: Node) -> void:
	if objetivo_actual == nuevo_objetivo:
		return
	objetivo_actual = nuevo_objetivo
	objetivo_cambiado.emit(objetivo_actual)
