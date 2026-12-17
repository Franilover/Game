extends RefCounted
class_name NPCScheduleCastleGatheringService

## Agrupa asistentes de la reunión nocturna por vínculos y distribuye sus
## posiciones de conversación. La agenda conserva la orquestación horaria.

const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")
const DISTANCIA_LLEGADA: float = NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA

var _obtener_relacion: Callable
var _obtener_npcs: Callable
var _navegacion_lista: Callable
var _crear_ruta: Callable
var _obtener_tiempo_actual: Callable
var _hay_zona_activa: Callable


func configurar(callbacks: Dictionary) -> void:
	_obtener_relacion = callbacks.get("obtener_relacion", Callable())
	_obtener_npcs = callbacks.get("obtener_npcs", Callable())
	_navegacion_lista = callbacks.get("navegacion_lista", Callable())
	_crear_ruta = callbacks.get("crear_ruta", Callable())
	_obtener_tiempo_actual = callbacks.get("obtener_tiempo_actual", Callable())
	_hay_zona_activa = callbacks.get("hay_zona_activa", Callable())


func actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	if (
		not is_instance_valid(npc)
		or not _hay_zona_activa.is_valid()
		or not bool(_hay_zona_activa.call())
		or not _navegacion_lista.is_valid()
		or not bool(_navegacion_lista.call())
	):
		return
	var fase := maxi(0, int((minutos - 1260) / 45))
	var inicio_fase := 1260 + fase * 45
	var id_npc := npc.get_personaje_game_id().strip_edges()
	var retraso := posmod(hash(id_npc if not id_npc.is_empty() else npc.get_nombre_visual()), 9)
	if minutos < inicio_fase + retraso:
		return

	if not _obtener_npcs.is_valid():
		return
	var nodos_variant: Variant = _obtener_npcs.call()
	if not nodos_variant is Array:
		return
	var habitantes: Array[Creature] = []
	for nodo in nodos_variant as Array:
		if nodo is Creature and is_instance_valid(nodo) and not nodo.is_queued_for_deletion():
			var asistente := nodo as Creature
			var asiste_reunion := (
				asistente.is_alive
				and (
					asistente == npc
					or str(asistente.get_meta("rutina_actual", "")) == "reunion_nocturna_castillo"
				)
			)
			if asiste_reunion:
				habitantes.append(asistente)
	habitantes.sort_custom(func(a: Creature, b: Creature) -> bool:
		var id_a := a.get_personaje_game_id().strip_edges()
		var id_b := b.get_personaje_game_id().strip_edges()
		return id_a < id_b if id_a != id_b else a.get_nombre_visual() < b.get_nombre_visual()
	)
	var ids_asistentes: Array[String] = []
	for asistente in habitantes:
		var id_asistente := asistente.get_personaje_game_id().strip_edges()
		ids_asistentes.append(id_asistente if not id_asistente.is_empty() else asistente.get_nombre_visual().to_lower())
	var firma_asistentes := "|".join(ids_asistentes)
	if (
		int(npc.get_meta("reunion_castillo_fase", -1)) == fase
		and str(npc.get_meta("reunion_castillo_firma_asistentes", "")) == firma_asistentes
	):
		return
	var grupos := formar_grupos_sociales(habitantes)
	var grupo_npc := -1
	var puesto_npc := -1
	for indice_grupo in range(grupos.size()):
		var grupo: Array = grupos[indice_grupo]
		var indice_puesto := grupo.find(npc)
		if indice_puesto >= 0:
			grupo_npc = indice_grupo
			puesto_npc = indice_puesto
			break
	if grupo_npc < 0:
		return

	# Doce sectores separados para hasta 36 asistentes en grupos de tres.
	# Si el elenco crece, las filas adicionales se calculan sin reutilizar plazas.
	var centros: Array[Vector2] = []
	for fila in range(3):
		for columna in range(4):
			centros.append(Vector2(-165.0 + columna * 110.0, -100.0 + fila * 100.0))
	var centro_grupo: Vector2
	if grupo_npc < centros.size():
		centro_grupo = centros[grupo_npc]
	else:
		var fila_extra := int(grupo_npc / 4)
		var columna_extra := posmod(grupo_npc, 4)
		centro_grupo = Vector2(-165.0 + columna_extra * 110.0, -100.0 + fila_extra * 100.0)
	var offsets: Array[Vector2] = [
		Vector2(-24.0, 0.0), Vector2(24.0, 0.0), Vector2(0.0, 22.0)
	]
	var contenedor_npc := npc.get_parent() as Node2D
	if not is_instance_valid(contenedor_npc):
		return
	var integrantes_variant: Variant = grupos[grupo_npc]
	var integrantes: Array = integrantes_variant as Array
	var cantidad_integrantes := maxi(1, integrantes.size())
	var puesto_destino := posmod(puesto_npc + fase, cantidad_integrantes)
	puesto_destino = mini(puesto_destino, offsets.size() - 1)
	var destino_global := contenedor_npc.to_global(centro_grupo + offsets[puesto_destino])
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		if not _crear_ruta.is_valid():
			return
		var ruta_variant: Variant = _crear_ruta.call(npc.global_position, destino_global)
		var ruta: PackedVector2Array = ruta_variant if ruta_variant is PackedVector2Array else PackedVector2Array()
		if not ruta.is_empty():
			movimiento.establecer_ruta(ruta)
			npc.set_meta("rutina_en_transito", not ruta.is_empty())
		else:
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_en_transito", false)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)

	var tiempo_actual: Dictionary = {}
	if _obtener_tiempo_actual.is_valid():
		var tiempo_variant: Variant = _obtener_tiempo_actual.call()
		if tiempo_variant is Dictionary:
			tiempo_actual = tiempo_variant
	var fecha_reunion := "%s:%s" % [str(tiempo_actual.get("anio", 0)), str(tiempo_actual.get("dia", 1))]
	var nombres_grupo: Array[String] = []
	for integrante_variant in integrantes:
		if integrante_variant is Creature and is_instance_valid(integrante_variant):
			nombres_grupo.append((integrante_variant as Creature).get_nombre_visual())
	for integrante_variant in integrantes:
		if integrante_variant is Creature and is_instance_valid(integrante_variant):
			var integrante := integrante_variant as Creature
			integrante.set_meta("grupo_social_castillo_id", grupo_npc)
			integrante.set_meta("grupo_social_castillo_nombres", nombres_grupo.duplicate())
			integrante.set_meta("puesto_social_castillo", integrantes.find(integrante))
			integrante.set_meta("reunion_castillo_dia", fecha_reunion)
	npc.set_meta("reunion_castillo_fase", fase)
	npc.set_meta("reunion_castillo_firma_asistentes", firma_asistentes)


## Prioriza amistades y vínculos positivos; los vínculos neutros no se inventan.
func formar_grupos_sociales(habitantes: Array[Creature]) -> Array:
	var grupos: Array = []
	var disponibles: Array[Creature] = habitantes.duplicate()
	while not disponibles.is_empty():
		var primero: Creature = disponibles.pop_front()
		var grupo: Array[Creature] = [primero]
		var mejor_indice := -1
		var mejor_puntuacion := 8.0
		for indice in range(disponibles.size()):
			var puntuacion := puntuacion_vinculo(primero, disponibles[indice])
			if puntuacion > mejor_puntuacion:
				mejor_puntuacion = puntuacion
				mejor_indice = indice
		if mejor_indice >= 0:
			grupo.append(disponibles.pop_at(mejor_indice))
			var mejor_tercero := -1
			var mejor_media := 6.0
			for indice in range(disponibles.size()):
				var candidato: Creature = disponibles[indice]
				var media := (
					puntuacion_vinculo(grupo[0], candidato)
					+ puntuacion_vinculo(grupo[1], candidato)
				) * 0.5
				if media > mejor_media:
					mejor_media = media
					mejor_tercero = indice
			if mejor_tercero >= 0:
				grupo.append(disponibles.pop_at(mejor_tercero))
		grupos.append(grupo)
	return grupos


func puntuacion_vinculo(a: Creature, b: Creature) -> float:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return -100.0
	var id_a := a.get_personaje_game_id().strip_edges()
	var id_b := b.get_personaje_game_id().strip_edges()
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return -100.0
	if not _obtener_relacion.is_valid():
		return 0.0
	var relacion_variant: Variant = _obtener_relacion.call(id_a, id_b)
	var relacion: Dictionary = relacion_variant if relacion_variant is Dictionary else {}
	if relacion.is_empty():
		return 0.0
	return (
		float(relacion.get("amistad", 0.0)) * 0.35
		+ float(relacion.get("confianza", 0.0)) * 0.20
		+ float(relacion.get("afecto", 0.0)) * 0.20
		+ float(relacion.get("colaboracion", 0.0)) * 0.15
		+ float(relacion.get("respeto", 0.0)) * 0.10
		- float(relacion.get("tension", 0.0)) * 0.35
	)
