extends RefCounted
## Catálogo declarativo de historias.
## Añadir una historia requiere una entrada aquí y sus recursos, no una rama nueva
## en StoryHub. Los métodos opcionales de GameState se declaran por nombre.

const HISTORIAS: Array[Dictionary] = [
	{
		"id": "reserva_carmesi",
		"nombre": "Reserva Carmesí",
		"capitulo": "CAPÍTULO 01",
		"descripcion": "Una reserva aislada guarda algo que no debería despertar.",
		"escena_inicio": "res://scenes/story/reserva_carmesi_intro.tscn",
		"escena_reanudar": "res://scenes/world/main.tscn",
		"metodo_tiene_progreso": "historia_reserva_tiene_progreso",
		"metodo_preparar_reanudacion": "preparar_historia_reserva_carmesi",
		"flag_completada": "",
		"flag_inicio": "",
	},
	{
		"id": "omnisia",
		"nombre": "Omnisia",
		"tipo": "coleccion_capitulos",
		"capitulos": [
			{
				"id": "barrio_inerte",
				"nombre": "El barrio inerte",
				"capitulo": "CAPÍTULO 01",
				"descripcion": "Recorre las calles vacías de una ciudad que la naturaleza comienza a recuperar.",
				"escena_inicio": "res://scenes/world/main.tscn",
				"flag_inicio": "historia_iniciar_omnisia",
				"destino_admin": "omnisia"
			}
		]
	},
	{
		"id": "bosque_que_escucha",
		"nombre": "El Bosque que Escucha",
		"capitulo": "CAPÍTULO 02",
		"descripcion": "Una señal perdida conduce a un bosque que parece reconocerte.",
		"escena_inicio": "res://scenes/world/main.tscn",
		"escena_reanudar": "res://scenes/world/main.tscn",
		"metodo_tiene_progreso": "",
		"metodo_preparar_reanudacion": "",
		"flag_completada": "historia_bosque_completada",
		"flag_inicio": "historia_bosque_iniciar",
	},
]


static func obtener_historias() -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for historia in HISTORIAS:
		resultado.append(historia.duplicate(true))
	return resultado


static func obtener_historia(id: String) -> Dictionary:
	for historia in HISTORIAS:
		if str(historia.get("id", "")) == id:
			return historia.duplicate(true)
		for capitulo in historia.get("capitulos", []):
			if capitulo is Dictionary and str(capitulo.get("id", "")) == id:
				var resultado: Dictionary = capitulo.duplicate(true)
				resultado["historia_padre"] = str(historia.get("id", ""))
				return resultado
	return {}


static func obtener_capitulos(historia_id: String) -> Array[Dictionary]:
	var historia := obtener_historia(historia_id)
	var resultado: Array[Dictionary] = []
	for capitulo in historia.get("capitulos", []):
		if capitulo is Dictionary:
			resultado.append((capitulo as Dictionary).duplicate(true))
	return resultado


static func es_coleccion_capitulos(historia: Dictionary) -> bool:
	return str(historia.get("tipo", "")) == "coleccion_capitulos"


static func tiene_progreso(historia: Dictionary, estado_juego: Object) -> bool:
	var metodo := str(historia.get("metodo_tiene_progreso", ""))
	if not metodo.is_empty() and estado_juego.has_method(metodo):
		return bool(estado_juego.call(metodo))
	var flag := str(historia.get("flag_completada", ""))
	if flag.is_empty():
		return false
	var mundo: Variant = estado_juego.get("world_state")
	if mundo == null:
		return false
	var flags: Variant = mundo.get("flags")
	return flags is Dictionary and bool(flags.get(flag, false))


static func validar_catalogo(estado_juego: Object = null) -> Array[String]:
	var errores: Array[String] = []
	var ids: Dictionary = {}
	for historia in HISTORIAS:
		var id := str(historia.get("id", "")).strip_edges()
		if id.is_empty():
			errores.append("Hay una historia sin id.")
		elif ids.has(id):
			errores.append("El id de historia está duplicado: " + id)
		else:
			ids[id] = true
		if es_coleccion_capitulos(historia):
			var capitulos: Array = historia.get("capitulos", [])
			if capitulos.is_empty():
				errores.append("%s no contiene capítulos." % id)
			for capitulo_variant in capitulos:
				if not capitulo_variant is Dictionary:
					errores.append("%s contiene una entrada de capítulo inválida." % id)
					continue
				var capitulo := capitulo_variant as Dictionary
				var capitulo_id := str(capitulo.get("id", "")).strip_edges()
				if capitulo_id.is_empty() or ids.has(capitulo_id):
					errores.append("%s contiene un id de capítulo vacío o duplicado: %s" % [id, capitulo_id])
				else:
					ids[capitulo_id] = true
				for campo in ["nombre", "escena_inicio"]:
					if str(capitulo.get(campo, "")).strip_edges().is_empty():
						errores.append("%s no define %s." % [capitulo_id, campo])
				var ruta_capitulo := str(capitulo.get("escena_inicio", "")).strip_edges()
				if not ruta_capitulo.is_empty() and not ResourceLoader.exists(ruta_capitulo):
					errores.append("%s apunta a una escena inexistente: %s" % [capitulo_id, ruta_capitulo])
		else:
			for campo in ["nombre", "escena_inicio"]:
				if str(historia.get(campo, "")).strip_edges().is_empty():
					errores.append("%s no define %s." % [id, campo])
			for campo_escena in ["escena_inicio", "escena_reanudar"]:
				var ruta := str(historia.get(campo_escena, "")).strip_edges()
				if not ruta.is_empty() and not ResourceLoader.exists(ruta):
					errores.append("%s apunta a una escena inexistente: %s" % [id, ruta])
		if is_instance_valid(estado_juego):
			for campo_metodo in ["metodo_tiene_progreso", "metodo_preparar_reanudacion"]:
				var metodo := str(historia.get(campo_metodo, "")).strip_edges()
				if not metodo.is_empty() and not estado_juego.has_method(metodo):
					errores.append("%s declara un método inexistente en GameState: %s" % [id, metodo])
	return errores
