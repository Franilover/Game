extends RefCounted
class_name HUDWorldContextInspector

## Presenta ubicación, entorno y métricas del mundo en el panel de diagnóstico.
## El HUD mantiene el control de visibilidad y el caché de la última tile.

static func actualizar(
	panel: Control,
	etiqueta: Label,
	mostrar: bool,
	jugador: Player,
	contexto_mundo: WorldContext,
	datos_mundo: WorldDataService,
	cliente_supabase: GarliaSupabaseClient,
	gestor_entidades: WorldEntityManager,
	ultima_tile: Vector2i,
	resolver_contexto: Callable,
	resolver_nombre: Callable
) -> Vector2i:
	if not mostrar:
		if is_instance_valid(panel):
			panel.visible = false
		return ultima_tile
	if is_instance_valid(panel):
		panel.visible = true
	if not is_instance_valid(etiqueta):
		return ultima_tile
	if not is_instance_valid(jugador):
		etiqueta.text = "Sin jugador"
		return ultima_tile
	if not is_instance_valid(contexto_mundo):
		etiqueta.text = "Sin WorldGenerator"
		return ultima_tile

	var tile_actual: Vector2i = contexto_mundo.get_tile_at(jugador.global_position)
	var cambio_de_tile := tile_actual != ultima_tile
	var bioma := "Desconocido"
	var ecosistema := "Desconocido"
	var habitat := "Desconocido"
	if cambio_de_tile:
		var contexto_variant: Variant = resolver_contexto.call(jugador.global_position)
		var contexto: Dictionary = contexto_variant as Dictionary if contexto_variant is Dictionary else {}
		bioma = str(resolver_nombre.call(contexto, "bioma"))
		ecosistema = str(resolver_nombre.call(contexto, "ecosistema"))
		habitat = str(resolver_nombre.call(contexto, "habitat"))
	else:
		var lineas_actuales: PackedStringArray = etiqueta.text.split("\n")
		for linea in lineas_actuales:
			if linea.begins_with("Bioma: "):
				bioma = linea.trim_prefix("Bioma: ")
			elif linea.begins_with("Ecosistema: "):
				ecosistema = linea.trim_prefix("Ecosistema: ")
			elif linea.begins_with("Hábitat: "):
				habitat = linea.trim_prefix("Hábitat: ")

	var tile := tile_actual
	var chunk_size: int = maxi(contexto_mundo.get_chunk_size_tiles(), 1)
	var chunk := Vector2i(
		floori(float(tile.x) / float(chunk_size)),
		floori(float(tile.y) / float(chunk_size))
	)
	var reinos: Array[Dictionary] = contexto_mundo.get_reinos_at_position(jugador.global_position)
	var nombres_reinos: Array[String] = []
	for reino in reinos:
		var nombre_reino := str(reino.get("nombre", "")).strip_edges()
		if nombre_reino.is_empty():
			nombre_reino = str(reino.get("clave", "")).strip_edges()
		if not nombre_reino.is_empty() and nombre_reino not in nombres_reinos:
			nombres_reinos.append(nombre_reino)
	var reino_texto := "Sin reino"
	if not nombres_reinos.is_empty():
		reino_texto = " · ".join(nombres_reinos)

	var seed := str(contexto_mundo.get_map_seed())
	var version := "—"
	if is_instance_valid(datos_mundo):
		var mundo: Dictionary = datos_mundo.mundo
		version = str(mundo.get("version", "—"))
	var supabase_estado := "Connected"
	if is_instance_valid(cliente_supabase) and not cliente_supabase.esta_conectado():
		supabase_estado = "Offline"

	var fps: int = Engine.get_frames_per_second()
	var frame_ms: float = 1000.0 / float(maxi(fps, 1))
	var process_ms: float = float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var physics_ms: float = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var total_draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var static_memory_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	var criaturas := 0
	var props := 0
	if is_instance_valid(gestor_entidades):
		for entidad in gestor_entidades.obtener_entidades_activas():
			if entidad is Node and entidad.is_in_group("creatures"):
				criaturas += 1
			elif entidad is Node and entidad.is_in_group("world_props"):
				props += 1
	var entidades := criaturas + props
	var chunks_cargados: int = contexto_mundo.get_chunks_cargados().size()

	etiqueta.text = (
		"RENDIMIENTO\n"
		+ "FPS: " + str(fps) + "    Frame: " + ("%.1f" % frame_ms) + " ms\n"
		+ "Proceso: " + ("%.2f" % process_ms) + " ms    Física: " + ("%.2f" % physics_ms) + " ms\n"
		+ "Draw total: " + str(total_draw_calls) + "    Objetos: " + str(objects) + "    Nodos: " + str(nodes) + "\n"
		+ "Memoria estática: " + ("%.1f" % static_memory_mb) + " MB\n\n"
		+ "MUNDO\n"
		+ "Reino: " + reino_texto + "\n"
		+ "Seed: " + seed + "\n"
		+ "World version: " + version + "\n"
		+ "Supabase: " + supabase_estado + "\n\n"
		+ "UBICACIÓN\n"
		+ "Posición: " + str(tile.x) + ", " + str(tile.y) + "\n"
		+ "Chunk: " + str(chunk.x) + ", " + str(chunk.y) + "\n"
		+ "Bioma: " + bioma + "\n"
		+ "Ecosistema: " + ecosistema + "\n"
		+ "Hábitat: " + habitat + "\n\n"
		+ "ENTIDADES\n"
		+ "Criaturas: " + str(criaturas) + "\n"
		+ "Props: " + str(props) + "\n"
		+ "Entidades: " + str(entidades) + "\n"
		+ "Chunks cargados: " + str(chunks_cargados)
	)
	return tile_actual
