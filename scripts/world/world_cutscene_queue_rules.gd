extends RefCounted
class_name WorldCutsceneQueueRules

## Política determinista de prioridad, caducidad y capacidad de la cola.
## No consulta nodos ni ejecuta cinemáticas; la orquestación queda en Main.

const LIMITE_PENDIENTES := 16


static func obtener_prioridad(tipo: String) -> int:
	match tipo:
		"narrativa":
			return 3
		"reunion":
			return 2
		"acontecimiento":
			return 1
	return 0


static func obtener_caducidad_ms(tipo: String) -> int:
	match tipo:
		"narrativa", "reunion":
			return 180000
		"acontecimiento":
			return 90000
	return 0


static func crear_id_pendiente(
	tipo: String,
	clave: String,
	nombre_a: String,
	nombre_b: String,
	etapa: int
) -> String:
	return "%s|%s|%s|%s|%d" % [
		tipo, clave, nombre_a.to_lower(), nombre_b.to_lower(), etapa
	]


static func contiene_id(pendientes: Array[Dictionary], id: String) -> bool:
	for pendiente in pendientes:
		if str(pendiente.get("id", "")) == id:
			return true
	return false


static func crear_pendiente(
	id: String,
	tipo: String,
	clave: String,
	nombre_a: String,
	nombre_b: String,
	posicion_global: Vector2,
	etapa: int,
	duracion: float,
	creada_ms: int
) -> Dictionary:
	return {
		"id": id,
		"tipo": tipo,
		"clave": clave,
		"npc_a": nombre_a,
		"npc_b": nombre_b,
		"posicion": posicion_global,
		"etapa": etapa,
		"duracion": maxf(1.0, duracion),
		"prioridad": obtener_prioridad(tipo),
		"creada_ms": creada_ms
	}


## Descarta primero el tipo de menor prioridad y, entre iguales,
## la petición más antigua. Las escenas narrativas nunca se eliminan.
static func obtener_indice_descartar(pendientes: Array[Dictionary]) -> int:
	var indice_descartar := -1
	var prioridad_menor := 2147483647
	var mas_antigua := 2147483647
	for indice in range(pendientes.size()):
		var candidata: Dictionary = pendientes[indice]
		if str(candidata.get("tipo", "")) == "narrativa":
			continue
		var prioridad := int(candidata.get("prioridad", 0))
		var momento := int(candidata.get("creada_ms", 0))
		if prioridad < prioridad_menor or (
			prioridad == prioridad_menor and momento < mas_antigua
		):
			prioridad_menor = prioridad
			mas_antigua = momento
			indice_descartar = indice
	return indice_descartar


static func calcular_puntuacion(pendiente: Dictionary, distancia_jugador: float) -> float:
	var prioridad := int(pendiente.get("prioridad", obtener_prioridad(str(pendiente.get("tipo", "")))))
	return float(prioridad) * 10000.0 - distancia_jugador
