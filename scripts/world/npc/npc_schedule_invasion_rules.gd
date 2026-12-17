extends RefCounted
class_name NPCScheduleInvasionRules

## Orden de refugios para un habitante amenazado.
## La selección espacial es independiente del movimiento y del estado del NPC.

static func ordenar_refugios(
	posicion_npc_local: Vector2,
	candidatos_refugio: Array[Dictionary],
	clave_hogar: String,
	distancia_castillo_maxima: float = 420.0
) -> Array[Dictionary]:
	var ordenados: Array[Dictionary] = []
	var claves_agregadas: Dictionary = {}

	# El castillo es el primer refugio público mientras esté dentro del radio.
	for candidato in candidatos_refugio:
		if str(candidato.get("tipo", "")) != "castillo":
			continue
		var posicion_variant: Variant = candidato.get("posicion", null)
		if not posicion_variant is Vector2:
			continue
		if posicion_npc_local.distance_to(posicion_variant) > maxf(distancia_castillo_maxima, 0.0):
			continue
		ordenados.append(candidato)
		claves_agregadas[str(candidato.get("clave", ""))] = true

	# Después se prioriza la vivienda propia.
	for candidato in candidatos_refugio:
		var clave := str(candidato.get("clave", ""))
		if clave == clave_hogar and not claves_agregadas.has(clave):
			ordenados.append(candidato)
			claves_agregadas[clave] = true

	# Si el hogar no está disponible, se prefiere el comercio más cercano.
	var comercio_mas_cercano: Dictionary = {}
	var distancia_comercio := INF
	for candidato in candidatos_refugio:
		if str(candidato.get("tipo", "")) not in ["comercio", "tienda"]:
			continue
		var posicion_variant: Variant = candidato.get("posicion", null)
		if not posicion_variant is Vector2:
			continue
		var distancia := posicion_npc_local.distance_to(posicion_variant)
		if distancia < distancia_comercio:
			distancia_comercio = distancia
			comercio_mas_cercano = candidato
	if not comercio_mas_cercano.is_empty():
		var clave_comercio := str(comercio_mas_cercano.get("clave", ""))
		if not claves_agregadas.has(clave_comercio):
			ordenados.append(comercio_mas_cercano)
			claves_agregadas[clave_comercio] = true

	# El resto conserva una ruta de escape por cercanía, sin repetir destinos.
	# Un refugio sin Vector2 no es navegable y no debe salir como candidato.
	var resto: Array[Dictionary] = []
	for candidato in candidatos_refugio:
		if candidato.get("posicion", null) is Vector2:
			resto.append(candidato)
	resto.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var posicion_a: Variant = a.get("posicion", null)
		var posicion_b: Variant = b.get("posicion", null)
		var distancia_a := posicion_npc_local.distance_to(posicion_a) if posicion_a is Vector2 else INF
		var distancia_b := posicion_npc_local.distance_to(posicion_b) if posicion_b is Vector2 else INF
		return distancia_a < distancia_b
	)
	for candidato in resto:
		var clave := str(candidato.get("clave", ""))
		if not claves_agregadas.has(clave):
			ordenados.append(candidato)
			claves_agregadas[clave] = true
	return ordenados
