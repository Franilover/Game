extends "res://scripts/world/kingdoms/omnisia_story_base.gd"
## Primer capítulo jugable de Omnisia: barrio urbano abandonado y ruta lineal.
## El terreno es fijo; los edificios y límites se construyen desde la base compartida.

const TILE_SIZE := 32
const LEFT := 0
const RIGHT := 88
const TOP := -18
const BOTTOM := 18
const GRASS := 0
const DIRT := 1
const FOREST := 8
const TERRAIN_VISUAL_SCRIPT: Script = preload("res://scripts/world/render/world_terrain_visual.gd")
const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")

var terrain_renderer: Node
var mapa_listo := false


func _ready() -> void:
	var capitulo_id := str(GameState.world_state.flags.get("omnisia_capitulo_seleccionado", "barrio_inerte"))
	var capitulo: Dictionary = STORY_CATALOG.obtener_historia(capitulo_id)
	if capitulo.is_empty() or str(capitulo.get("historia_padre", "")) != "omnisia":
		capitulo_id = "barrio_inerte"
		capitulo = STORY_CATALOG.obtener_historia(capitulo_id)
	var hitos_capitulo: Array[String] = [
		"entrada_barrio", "plaza_vieja", "calle_del_archivo", "continuacion"
	]
	configurar_capitulo(
		capitulo_id,
		str(capitulo.get("nombre", "El barrio inerte")),
		str(capitulo.get("descripcion", "Avanzar por la ciudad abandonada.")),
		hitos_capitulo
	)
	hito_activado.connect(_al_activar_hito)
	construir_ruta()


func _al_activar_hito(identificador: String) -> void:
	if identificador == "continuacion":
		completar_capitulo()


func construir_ruta() -> void:
	terrain_renderer = TERRAIN_VISUAL_SCRIPT.new()
	terrain_renderer.name = "TerrainRenderer"
	add_child(terrain_renderer)
	terrain_renderer.call("configurar", TILE_SIZE)
	await get_tree().process_frame
	terrain_renderer.call("finalizar_preparacion_renderer")
	terrain_renderer.call("comenzar_lote")

	# Suelo natural y límites de vegetación: la ciudad ocupa el primer tramo.
	for y in range(TOP, BOTTOM + 1):
		for x in range(LEFT, RIGHT + 1):
			var zona := GRASS
			var bioma := "Pradera"
			if y <= TOP + 2 or y >= BOTTOM - 2:
				zona = FOREST
				bioma = "Bosque"
			terrain_renderer.call("set_zone", Vector2i(x, y), zona, zona, bioma)

	# Barrio de entrada: calle principal, calles laterales y una plaza abierta.
	_pintar_rect(Vector2i(2, -5), Vector2i(30, 5), DIRT, "Ciudad abandonada")
	_pintar_rect(Vector2i(8, -10), Vector2i(27, -6), DIRT, "Calle lateral")
	_pintar_rect(Vector2i(10, 6), Vector2i(29, 10), DIRT, "Calle lateral")
	_pintar_rect(Vector2i(30, -9), Vector2i(43, 9), DIRT, "Plaza en ruinas")
	_pintar_rect(Vector2i(43, -2), Vector2i(58, 2), DIRT, "Paso entre edificios")
	_pintar_rect(Vector2i(58, -7), Vector2i(74, 7), DIRT, "Distrito interior")
	_pintar_rect(Vector2i(74, -2), Vector2i(86, 2), DIRT, "Sendero de salida")

	terrain_renderer.call("terminar_lote")
	while bool(terrain_renderer.call("tiene_flush_pendiente")):
		terrain_renderer.call("procesar_flush", 384)
		await get_tree().process_frame

	_construir_barrio_abandonado()
	_crear_limites()
	# Los pasillos posteriores siguen siendo estrechos y dirigidos.
	_crear_barrera_horizontal(43.0, 58.0, -2.5)
	_crear_barrera_horizontal(43.0, 58.0, 2.5)
	_crear_barrera_horizontal(58.0, 74.0, -7.5)
	_crear_barrera_horizontal(58.0, 74.0, 7.5)
	_crear_barrera_horizontal(74.0, 86.0, -2.5)
	_crear_barrera_horizontal(74.0, 86.0, 2.5)
	mapa_listo = true


func _construir_barrio_abandonado() -> void:
	# Fachadas reutilizadas del arte de Torres, apagadas y desgastadas.
	crear_edificio_abandonado("CasaNorte_01", Vector2(260, -220), 3.0, Color(0.57, 0.55, 0.52, 1.0))
	crear_edificio_abandonado("CasaNorte_02", Vector2(610, -225), 3.0, Color(0.52, 0.52, 0.50, 1.0))
	crear_edificio_abandonado("CasaSur_01", Vector2(390, 220), 3.1, Color(0.60, 0.56, 0.51, 1.0))
	crear_edificio_abandonado("CasaSur_02", Vector2(790, 220), 3.0, Color(0.53, 0.54, 0.52, 1.0))

	# Fachadas derruidas con el sprite específico de Omnisia.
	crear_edificio_roto("EdificioRoto_Norte_01", Vector2(900, -225), 3.2)
	crear_edificio_roto("EdificioRoto_Sur_01", Vector2(650, 235), 3.0, Color(0.62, 0.59, 0.54, 1.0))
	crear_edificio_roto("EdificioRoto_Plaza_01", Vector2(1450, 210), 3.2, Color(0.66, 0.62, 0.56, 1.0))

	# El sprite Base.png funciona como módulo de mampostería para muros rotos,
	# esquinas y restos de fachadas; los huecos dibujan derrumbes irregulares.
	crear_muro_ruina("MuroCaido_Norte", Vector2(105, -275), 4, 2, 1.0, [3, 6])
	crear_muro_ruina("EsquinaDerruida_Norte", Vector2(760, -330), 3, 2, 1.0, [2, 5])
	crear_muro_ruina("MuroCaido_Sur", Vector2(150, 285), 4, 2, 1.0, [1, 6])
	crear_muro_ruina("RestosFachada_Sur", Vector2(900, 285), 3, 2, 1.0, [0, 4])

	# Calles vacías con restos de mampostería, piedra y vegetación que recupera
	# los patios. Se usan props ya existentes, sin fabricar sprites nuevos.
	crear_escombro("Escombro_Calle_01", PIEDRA_GRANDE, Vector2(480, -70), 1.5, -0.18)
	crear_escombro("Escombro_Calle_02", PIEDRA_MEDIANA, Vector2(720, 95), 2.0, 0.32)
	crear_escombro("Escombro_Calle_03", PIEDRA_PEQUENA, Vector2(940, -120), 2.2, -0.25)
	crear_escombro("Escombro_Plaza_01", PIEDRA_GRANDE, Vector2(1120, 190), 1.8, 0.15)
	crear_escombro("Escombro_Plaza_02", PIEDRA_MEDIANA, Vector2(1260, -190), 2.1, -0.3)

	crear_arbol_reclamado("Arbol_Patio_01", Vector2(1020, -230), 2.2)
	crear_arbol_reclamado("Arbol_Patio_02", Vector2(1330, 250), 2.0)
	crear_poste_apagado("Farol_Apagado_01", Vector2(540, 45))
	crear_poste_apagado("Farol_Apagado_02", Vector2(1080, -45))
	crear_puerta_caida("PuertaDerribada_Plaza", Vector2(1180, 90), 1.8)

	# Activadores persistentes: se registran al cruzar los puntos del recorrido.
	crear_hito_area("entrada_barrio", Vector2(160, 0), Vector2(112, 144))
	crear_hito_area("plaza_vieja", Vector2(1120, 0), Vector2(160, 192))
	crear_hito_area("calle_del_archivo", Vector2(1280, 0), Vector2(128, 160))
	crear_hito_area("continuacion", Vector2(1856, 0), Vector2(112, 144))


func _pintar_rect(inicio: Vector2i, fin: Vector2i, zona: int, bioma: String) -> void:
	for y in range(inicio.y, fin.y + 1):
		for x in range(inicio.x, fin.x + 1):
			terrain_renderer.call("set_zone", Vector2i(x, y), zona, zona, bioma)


func _crear_limites() -> void:
	var ancho := float((RIGHT - LEFT + 1) * TILE_SIZE)
	var alto := float((BOTTOM - TOP + 1) * TILE_SIZE)
	var centro := Vector2((LEFT + RIGHT) * TILE_SIZE * 0.5, (TOP + BOTTOM) * TILE_SIZE * 0.5)
	crear_limite_fisico("LimiteOeste", centro + Vector2(-ancho * 0.5, 0), Vector2(48, alto))
	crear_limite_fisico("LimiteEste", centro + Vector2(ancho * 0.5, 0), Vector2(48, alto))
	crear_limite_fisico("LimiteNorte", centro + Vector2(0, -alto * 0.5), Vector2(ancho, 48))
	crear_limite_fisico("LimiteSur", centro + Vector2(0, alto * 0.5), Vector2(ancho, 48))
	# Bordes de la primera calle para evitar perderse fuera de la zona narrativa.
	crear_limite_fisico("BordeCiudadNorte", Vector2(520, -360), Vector2(820, 24))
	crear_limite_fisico("BordeCiudadSur", Vector2(520, 360), Vector2(820, 24))


func _crear_barrera_horizontal(inicio_x: float, fin_x: float, y_celda: float) -> void:
	var centro_x := (inicio_x + fin_x) * 0.5 * TILE_SIZE
	var ancho := (fin_x - inicio_x) * TILE_SIZE
	crear_limite_fisico(
		"BarreraRuta_%d" % int(y_celda * 10.0 + inicio_x),
		Vector2(centro_x, y_celda * TILE_SIZE),
		Vector2(ancho, 24.0)
	)


func obtener_limites_mapa() -> Rect2:
	return Rect2(
		Vector2(LEFT * TILE_SIZE, TOP * TILE_SIZE),
		Vector2((RIGHT - LEFT + 1) * TILE_SIZE, (BOTTOM - TOP + 1) * TILE_SIZE)
	)
