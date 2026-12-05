extends RefCounted
## Catálogo único de historias para los menús normal y administrativo.

static func obtener_historias() -> Array[Dictionary]:
	return [
		{
			"id": "reserva_carmesi",
			"nombre": "Reserva Carmesí",
			"capitulo": "CAPÍTULO 01",
			"descripcion": "Una reserva aislada guarda algo que no debería despertar.",
		},
		{
			"id": "bosque_que_escucha",
			"nombre": "El Bosque que Escucha",
			"capitulo": "CAPÍTULO 02",
			"descripcion": "Una señal perdida conduce a un bosque que parece reconocerte.",
		},
	]
