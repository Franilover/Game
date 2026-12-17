extends RefCounted
class_name NPCConversationNightMeetingSelector

## Selecciona candidatos para las reuniones nocturnas del castillo.
## La comprobación del calendario y el registro de efectos permanecen en
## NPCConversationSystem; este componente sólo organiza candidatos válidos.


static func obtener_candidatos_escritos(
	conversaciones: Array,
	npc_por_nombre: Dictionary,
	recientes: Array,
	parejas_hoy: Array,
	anio: int,
	dia: int,
	posicion_jugador: Vector2,
	distancia_maxima: float,
	puede_participar: Callable,
	obtener_clave_pareja: Callable
) -> Array[Dictionary]:
	var candidatos: Array[Dictionary] = []
	if conversaciones.is_empty() or not puede_participar.is_valid() or not obtener_clave_pareja.is_valid():
		return candidatos

	var base := posmod(anio * 367 + dia, conversaciones.size())
	for desplazamiento in range(conversaciones.size()):
		var indice := posmod(base + desplazamiento, conversaciones.size())
		var conversacion_variant: Variant = conversaciones[indice]
		if not conversacion_variant is Dictionary:
			continue
		var conversacion := conversacion_variant as Dictionary
		var clave := str(conversacion.get("clave", ""))
		if clave.is_empty() or clave in recientes:
			continue

		var npc_a := npc_por_nombre.get(str(conversacion.get("npc_a", ""))) as Creature
		var npc_b := npc_por_nombre.get(str(conversacion.get("npc_b", ""))) as Creature
		if not bool(puede_participar.call(npc_a)) or not bool(puede_participar.call(npc_b)):
			continue
		if int(npc_a.get_meta("grupo_social_castillo_id", -1)) != int(npc_b.get_meta("grupo_social_castillo_id", -2)):
			continue
		var clave_pareja := str(obtener_clave_pareja.call(npc_a, npc_b))
		if clave_pareja in parejas_hoy:
			continue
		var centro := (npc_a.global_position + npc_b.global_position) * 0.5
		if posicion_jugador.distance_to(centro) > distancia_maxima:
			continue

		candidatos.append({
			"conversacion": conversacion.duplicate(true),
			"npc_a": npc_a,
			"npc_b": npc_b,
			"clave": clave
		})
	return candidatos


static func obtener_candidatos_diarios(
	npcs: Array,
	parejas_hoy: Array,
	recientes: Array,
	posicion_jugador: Vector2,
	distancia_maxima: float,
	puede_participar: Callable,
	obtener_clave_pareja: Callable,
	obtener_puntuacion_pareja: Callable
) -> Array[Dictionary]:
	var candidatos: Array[Dictionary] = []
	if (
		not puede_participar.is_valid()
		or not obtener_clave_pareja.is_valid()
		or not obtener_puntuacion_pareja.is_valid()
	):
		return candidatos

	var grupos: Dictionary = {}
	for npc_variant in npcs:
		if not npc_variant is Creature:
			continue
		var npc := npc_variant as Creature
		if not bool(puede_participar.call(npc)):
			continue
		var grupo_id := int(npc.get_meta("grupo_social_castillo_id", -1))
		if grupo_id < 0:
			continue
		if not grupos.has(grupo_id):
			grupos[grupo_id] = []
		(grupos[grupo_id] as Array).append(npc)

	var grupos_ordenados: Array = grupos.keys()
	grupos_ordenados.sort()
	for grupo_id in grupos_ordenados:
		var integrantes: Array = grupos[grupo_id]
		if integrantes.size() < 2:
			continue
		integrantes.sort_custom(func(a: Creature, b: Creature) -> bool:
			return a.get_nombre_visual() < b.get_nombre_visual()
		)

		var mejor_a: Creature = null
		var mejor_b: Creature = null
		var mejor_puntuacion := -INF
		for i in range(integrantes.size()):
			for j in range(i + 1, integrantes.size()):
				var candidato_a := integrantes[i] as Creature
				var candidato_b := integrantes[j] as Creature
				var id_a := candidato_a.get_personaje_game_id().strip_edges()
				var id_b := candidato_b.get_personaje_game_id().strip_edges()
				var clave_pareja := str(obtener_clave_pareja.call(candidato_a, candidato_b))
				if clave_pareja in parejas_hoy:
					continue
				if ("charla_diaria_%s_%s" % [id_a, id_b]) in recientes:
					continue
				var puntuacion: float = float(obtener_puntuacion_pareja.call(candidato_a, candidato_b))
				if puntuacion > mejor_puntuacion:
					mejor_puntuacion = puntuacion
					mejor_a = candidato_a
					mejor_b = candidato_b
		if not is_instance_valid(mejor_a) or not is_instance_valid(mejor_b):
			continue

		var mejor_c: Creature = null
		var mejor_puntuacion_tercero := -INF
		for candidato_variant in integrantes:
			if not candidato_variant is Creature:
				continue
			var candidato_c := candidato_variant as Creature
			if candidato_c == mejor_a or candidato_c == mejor_b:
				continue
			var pareja_a_c := str(obtener_clave_pareja.call(mejor_a, candidato_c))
			var pareja_b_c := str(obtener_clave_pareja.call(mejor_b, candidato_c))
			if pareja_a_c in parejas_hoy or pareja_b_c in parejas_hoy:
				continue
			var puntuacion_tercero := (
				float(obtener_puntuacion_pareja.call(mejor_a, candidato_c))
				+ float(obtener_puntuacion_pareja.call(mejor_b, candidato_c))
			) * 0.5
			if puntuacion_tercero > mejor_puntuacion_tercero:
				mejor_puntuacion_tercero = puntuacion_tercero
				mejor_c = candidato_c

		var centro_grupo := (mejor_a.global_position + mejor_b.global_position) * 0.5
		if is_instance_valid(mejor_c):
			centro_grupo = (mejor_a.global_position + mejor_b.global_position + mejor_c.global_position) / 3.0
		if posicion_jugador.distance_to(centro_grupo) > distancia_maxima:
			continue

		var id_mejor_a := mejor_a.get_personaje_game_id().strip_edges()
		var id_mejor_b := mejor_b.get_personaje_game_id().strip_edges()
		if id_mejor_a.is_empty():
			id_mejor_a = mejor_a.get_nombre_visual().strip_edges().to_lower()
		if id_mejor_b.is_empty():
			id_mejor_b = mejor_b.get_nombre_visual().strip_edges().to_lower()
		var clave_diaria := "charla_diaria_%s_%s" % [id_mejor_a, id_mejor_b]
		candidatos.append({
			"npc_a": mejor_a,
			"npc_b": mejor_b,
			"npc_c": mejor_c,
			"clave": clave_diaria
		})
	return candidatos
