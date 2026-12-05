extends RefCounted
class_name DialoguePortraitResolver

## Resuelve qué NPC corresponde al hablante y localiza su retrato.
## No crea nodos ni modifica la interfaz: devuelve datos visuales al controlador.

static func buscar_npc_hablante(
	arbol: SceneTree,
	fuente: Creature,
	nombre_hablante: String
) -> Creature:
	var buscado := nombre_hablante.strip_edges().to_lower()
	if buscado.is_empty():
		return fuente if is_instance_valid(fuente) else null

	if is_instance_valid(fuente):
		if buscado in [
			fuente.get_nombre().strip_edges().to_lower(),
			fuente.get_nombre_visual().strip_edges().to_lower()
		]:
			return fuente

	if arbol == null or not is_instance_valid(arbol):
		return null

	for grupo_npc in ["torres_game_npc", "froslia_game_npc"]:
		for nodo in arbol.get_nodes_in_group(grupo_npc):
			if not nodo is Creature or not is_instance_valid(nodo):
				continue
			var npc := nodo as Creature
			if buscado in [
				npc.get_nombre().strip_edges().to_lower(),
				npc.get_nombre_visual().strip_edges().to_lower()
			]:
				return npc
	return null


static func resolver_textura(
	arbol: SceneTree,
	fuente: Creature,
	hablante: String
) -> Texture2D:
	var nombre := hablante.strip_edges()
	var npc_retrato := buscar_npc_hablante(arbol, fuente, nombre)
	var nombres_retrato: Array[String] = []

	if is_instance_valid(npc_retrato):
		var nombre_individual := npc_retrato.get_nombre_visual().strip_edges()
		var nombre_registro := npc_retrato.get_nombre().strip_edges()
		var hablante_es_fuente := (
			nombre.is_empty()
			or nombre.to_lower() == nombre_individual.to_lower()
			or nombre.to_lower() == nombre_registro.to_lower()
		)
		if hablante_es_fuente:
			var sprite_key := str(npc_retrato.datos.get("sprite_key", "")).strip_edges()
			if not sprite_key.is_empty():
				nombres_retrato.append(sprite_key)
			if not nombre_individual.is_empty():
				nombres_retrato.append(nombre_individual)
			if not nombre_registro.is_empty():
				nombres_retrato.append(nombre_registro)

	if not nombre.is_empty() and not nombres_retrato.has(nombre):
		nombres_retrato.append(nombre)

	var textura: Texture2D = null
	if is_instance_valid(npc_retrato):
		var ruta_personalizada := str(npc_retrato.datos.get("portrait_path", "")).strip_edges()
		# Los retratos pueden pertenecer al paquete artístico de cualquier reino.
		# Se valida el recurso sin asumir una única carpeta ni capitalización.
		if (
			ruta_personalizada.begins_with("res://assets/art/kingdom/")
			and ruta_personalizada.contains("/Personajes/")
			and ResourceLoader.exists(ruta_personalizada)
		):
			textura = ResourceLoader.load(ruta_personalizada) as Texture2D

	var carpetas_retratos := [
		"res://assets/art/kingdom/Torres/Personajes/heads/",
		"res://assets/art/kingdom/Froslia/Personajes/Heads/"
	]
	for nombre_retrato in nombres_retrato:
		if textura != null:
			break
		if nombre_retrato.is_empty() or nombre_retrato.contains("/") or nombre_retrato.contains("\\"):
			continue
		for carpeta in carpetas_retratos:
			for extension in [".png", ".PNG"]:
				var ruta: String = carpeta + nombre_retrato + str(extension)
				if not FileAccess.file_exists(ruta) and not ResourceLoader.exists(ruta):
					continue
				var recurso_retrato: Resource = ResourceLoader.load(ruta)
				textura = recurso_retrato as Texture2D
				if textura != null:
					break
			if textura != null:
				break
		if textura != null:
			break

	return textura
