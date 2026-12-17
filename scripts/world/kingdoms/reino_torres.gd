extends Node2D

signal salida_solicitada
signal destino_viaje_solicitado(destino_id: String)

const TORRES_PIXEL_ART := preload("res://scripts/world/kingdoms/torres_pixel_art.gd")
const WORLD_SPRITE_OCCLUSION_SCRIPT := preload("res://scripts/world/render/world_sprite_occlusion.gd")
const VEGETACION_VIENTO_MATERIAL: Material = preload("res://assets/materials/vegetacion_viento.tres")
const ARBOL_PROP_TEXTURE: Texture2D = preload("res://assets/art/props/Árbol.png")
const MUEBLE_CAMA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cama.png")
const MUEBLE_MESA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa.png")
const MUEBLE_HORNO: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/horno.png")
const MUEBLE_COFRE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cofre.png")
const MUEBLE_SILLA_DERECHA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Silla Derecha.png")
const MUEBLE_SILLA_FRENTE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Silla Frente.png")
const MUEBLE_ASIENTO: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/asiento.png")
const MUEBLE_YUNQUE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Yunque.png")
const MUEBLE_ESTANTERIA_PAN: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/estanteria con pan.png")
const MUEBLE_ARMARIO: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/armario.png")
const MUEBLE_PUERTA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta.png")
const MUEBLE_PUERTA_ABIERTA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta Abierta.png")
const MUEBLE_MESA_DOCUMENTOS: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa documentos.png")
const MUEBLE_MESA_PLATOS: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa platos.png")
const MUEBLE_COCINA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Cocina.png")
const MERCADO_PUESTO: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Mercado Puesto.png")
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const CONTEXTUAL_ACTION_TARGET_SCRIPT = preload("res://scripts/gameplay/interaction/contextual_action_target.gd")
const WATERING_INTERACTABLE_SCRIPT: Script = preload("res://scripts/gameplay/interaction/watering_interactable.gd")
const WORLD_INTERACTABLE_SCRIPT = preload("res://scripts/gameplay/interaction/world_interactable.gd")
const POSADA_SYSTEM_SCRIPT: Script = preload("res://scripts/world/kingdoms/posada_system.gd")
const TORRES_INTERIOR_CONTROLLER_SCRIPT: Script = preload("res://scripts/world/kingdoms/torres_interior_controller.gd")
const TORRES_EXTERIOR_AMBIENCE_SCRIPT: Script = preload("res://scripts/world/kingdoms/torres_exterior_ambience.gd")
const POSICIONES_NPC_CASTILLO_INTERIOR: Array[Vector2] = TORRES_INTERIOR_CONTROLLER_SCRIPT.POSICIONES_NPC_CASTILLO_INTERIOR
const POSICIONES_NPC_INTERIOR: Array[Vector2] = TORRES_INTERIOR_CONTROLLER_SCRIPT.POSICIONES_NPC_INTERIOR
const RESEARCH_LAB_UI_SCENE: PackedScene = preload("res://scenes/ui/research_lab/research_lab.tscn")
const ROYAL_ARCHIVE_UI_SCRIPT: Script = preload("res://scripts/ui/services/royal_archive.gd")
const BUILDING_SERVICE_UI_SCRIPT: Script = preload("res://scripts/ui/services/building_service_ui.gd")
const TAMANO_PIXEL_MUNDO := 8.0
const BUILDING_INTERIOR_STYLE_SCRIPT: Script = preload("res://scripts/world/interiors/building_interior_style.gd")
const TORRES_ROOM_FURNITURE_BUILDER: Script = preload("res://scripts/world/kingdoms/torres_room_furniture_builder.gd")
const ROOM_FURNITURE_TEXTURES: Dictionary = {
	"mesa_documentos": MUEBLE_MESA_DOCUMENTOS,
	"mesa": MUEBLE_MESA,
	"asiento": MUEBLE_ASIENTO,
	"armario": MUEBLE_ARMARIO,
	"horno": MUEBLE_HORNO,
	"estanteria_pan": MUEBLE_ESTANTERIA_PAN,
	"mesa_platos": MUEBLE_MESA_PLATOS,
	"silla_derecha": MUEBLE_SILLA_DERECHA,
	"silla_frente": MUEBLE_SILLA_FRENTE,
	"cofre": MUEBLE_COFRE,
	"cama": MUEBLE_CAMA,
	"yunque": MUEBLE_YUNQUE
}
const INTERIOR_ANCHO := 512.0
const INTERIOR_ALTO := 320.0
var _interior_ancho_actual: float = INTERIOR_ANCHO
var _interior_alto_actual: float = INTERIOR_ALTO
var _interior_centro_y_actual: float = 0.0

@onready var _expedition_entrance: Area2D = get_node_or_null("Infraestructura/ExpeditionEntrance") as Area2D

var _transicionando: bool = false
var _interior_activo: bool = false
var _entrada_interior_id: String = ""
var _jugador: Node2D
var _capa_interior: Node2D
var _objetivos_entrada: Array[Node2D] = []
var _terreno_dual_listo: bool = false
var _ambiente_exterior: Node = null
# La cámara se limita a la habitación activa y recupera exactamente sus límites
# anteriores al salir, sin alterar el encuadre del exterior de Torres.
var _camara_interior: Camera2D = null
var _interior_controller: Node = null
var _posada_system: Node = null

var _posicion_exterior: Vector2:
	get:
		var value: Variant = _obtener_interior_controller().get("_posicion_exterior")
		return value if typeof(value) == TYPE_VECTOR2 else Vector2.ZERO
	set(value):
		_obtener_interior_controller().set("_posicion_exterior", value)

var _visibilidad_exterior: Dictionary:
	get:
		var value: Variant = _obtener_interior_controller().get("_visibilidad_exterior")
		return value if value is Dictionary else {}
	set(value):
		_obtener_interior_controller().set("_visibilidad_exterior", value)

var _visibilidad_npcs_exterior: Dictionary:
	get:
		var value: Variant = _obtener_interior_controller().get("_visibilidad_npcs_exterior")
		return value if value is Dictionary else {}
	set(value):
		_obtener_interior_controller().set("_visibilidad_npcs_exterior", value)

var _contenedor_npcs_exterior: Node:
	get:
		return _obtener_interior_controller().get("_contenedor_npcs_exterior") as Node
	set(value):
		_obtener_interior_controller().set("_contenedor_npcs_exterior", value)

var _estados_colision_exterior: Dictionary:
	get:
		var value: Variant = _obtener_interior_controller().get("_estados_colision_exterior")
		return value if value is Dictionary else {}
	set(value):
		_obtener_interior_controller().set("_estados_colision_exterior", value)

var _limites_camara_anteriores: Dictionary:
	get:
		var value: Variant = _obtener_interior_controller().get("_limites_camara_anteriores")
		return value if value is Dictionary else {}
	set(value):
		_obtener_interior_controller().set("_limites_camara_anteriores", value)
var _selector_viajes_layer: CanvasLayer
var _selector_viajes_root: Control
var _selector_viajes_center: CenterContainer
var _selector_viajes_panel: PanelContainer

# Las entradas están cerca de la fachada de cada edificio. Cada clave tiene
# su propio nombre, función y distribución interior.
const DISTANCIA_INTERACCION_ENTRADA := 44.0

const UBICACION_RUTINA_POR_ENTRADA: Dictionary = {
	"panaderia": "panaderia",
	"posada": "posada",
	"herbolario": "herbolario",
	"vivero": "vivero",
	"forja": "forja",
	"cuartel": "cuartel",
	"registro": "registro",
	"casa_comercio": "casa_comercio",
	"archivo_real": "archivo_real",
	"sala_consejo": "sala_consejo",
	"casa_estudio": "casa_estudio",
	"biblioteca": "biblioteca",
	"centro_expediciones": "centro_expediciones",
	"taberna": "taberna",
	"escuela": "escuela",
	"clinica": "clinica",
	"reparaciones": "reparaciones",
	"carpinteria": "carpinteria",
	"granero": "granero",
	"molino": "molino",
	"corrales": "corrales",
	"casa_elian": "casa_elian",
	"casa_bruna": "casa_bruna",
	"casa_darven": "casa_darven",
	"casa_saira": "casa_saira",
	"casa_narel": "casa_narel",
	"casa_vacia_01": "vivienda_oeste_01",
	"casa_vacia_02": "vivienda_oeste_02",
	"casa_vacia_03": "vivienda_oeste_03",
	"casa_vacia_04": "vivienda_oeste_04",
	"casa_vacia_05": "vivienda_oeste_05",
	"casa_vacia_06": "vivienda_oeste_06",
	"casa_vacia_07": "vivienda_oeste_07",
	"casa_vacia_08": "vivienda_oeste_08",
	"casa_vacia_10": "vivienda_oeste_10",
	"casa_vacia_11": "vivienda_oeste_11",
	"casa_granjeros": "casa_granjeros",
	"castillo": "castillo"
}

const SPRITES_HOGARES: Dictionary = {
	"casa_bruna": "Sprite_Casa_Bruna",
	"casa_narel": "Sprite_Casa_Narel",
	"casa_elian": "Sprite_Casa_Elian",
	"casa_darven": "Sprite_Casa_Darven",
	"casa_saira": "Sprite_Casa_Saira",
	"casa_granjeros": "Sprite_casa_granjeros",
	"casa_vacia_01": "Sprite_Casa_Vacia_01",
	"casa_vacia_02": "Sprite_Casa_Vacia_02",
	"casa_vacia_03": "Sprite_Casa_Vacia_03",
	"casa_vacia_04": "Sprite_Casa_Vacia_04",
	"casa_vacia_05": "Sprite_Casa_Vacia_05",
	"casa_vacia_06": "Sprite_Casa_Vacia_06",
	"casa_vacia_07": "Sprite_Casa_Vacia_07",
	"casa_vacia_08": "Sprite_Casa_Vacia_08",
	"casa_vacia_10": "Sprite_Casa_Vacia_10",
	"casa_vacia_11": "Sprite_Casa_Vacia_11"
}

const ENTRADAS: Array[Dictionary] = [
	{"id":"castillo","nombre":"Castillo de Torres","pos":Vector2(0,-738),"tipo":"castillo"},
	{"id":"panaderia","nombre":"Panadería","pos":Vector2(-360,-58),"tipo":"panaderia"},
	{"id":"posada","nombre":"Posada","pos":Vector2(360,-53),"tipo":"posada"},
	{"id":"herbolario","nombre":"Herbolario","pos":Vector2(-150,222),"tipo":"herbolario"},
	{"id":"vivero","nombre":"Vivero","pos":Vector2(150,222),"tipo":"vivero"},
	{"id":"casa_bruna","nombre":"Casa de Bruna","pos":Vector2(-1000,-296),"tipo":"vivienda"},
	{"id":"casa_elian","nombre":"Casa de Elian","pos":Vector2(700,-296),"tipo":"vivienda"},
	{"id":"casa_darven","nombre":"Casa de Darven","pos":Vector2(850,-296),"tipo":"vivienda"},
	{"id":"casa_saira","nombre":"Casa de Saira","pos":Vector2(1000,-296),"tipo":"vivienda"},
	{"id":"forja","nombre":"Forja","pos":Vector2(-500,242),"tipo":"forja"},
	{"id":"archivo_real","nombre":"Archivo real","pos":Vector2(-170,-217),"tipo":"archivo"},
	{"id":"sala_consejo","nombre":"Sala del consejo","pos":Vector2(170,-212),"tipo":"consejo"},
	{"id":"casa_estudio","nombre":"Laboratorio de Oris","pos":Vector2(-520,-365),"tipo":"laboratorio"},
	{"id":"biblioteca","nombre":"Biblioteca","pos":Vector2(0,-478),"tipo":"biblioteca"},
	{"id":"centro_expediciones","nombre":"Gremio de Aventureros","pos":Vector2(1180,362),"tipo":"centro_expediciones"},
	{"id":"taberna","nombre":"Taberna","pos":Vector2(760,-478),"tipo":"taberna"},
	{"id":"escuela","nombre":"Escuela de Oficios","pos":Vector2(-760,-478),"tipo":"escuela"},
	{"id":"clinica","nombre":"Clínica","pos":Vector2(360,492),"tipo":"clinica"},
	{"id":"casa_comercio","nombre":"Casa de comercio","pos":Vector2(500,246),"tipo":"comercio"},
	{"id":"cuartel","nombre":"Cuartel de la guardia","pos":Vector2(520,-362),"tipo":"cuartel"},
	{"id":"registro","nombre":"Registro de la puerta","pos":Vector2(1480,61),"tipo":"registro"},
	{"id":"reparaciones","nombre":"Taller de reparaciones","pos":Vector2(-420,494),"tipo":"taller"},
	{"id":"carpinteria","nombre":"Carpintería","pos":Vector2(-160,494),"tipo":"carpinteria"},
	{"id":"granero","nombre":"Granero","pos":Vector2(-760,667),"tipo":"granero"},
	{"id":"molino","nombre":"Molino","pos":Vector2(-500,664),"tipo":"molino"},
	{"id":"corrales","nombre":"Corrales","pos":Vector2(650,716),"tipo":"corrales"},
	{"id":"casa_granjeros","nombre":"Casa de los agricultores","pos":Vector2(950,898),"tipo":"vivienda"},
	{"id":"casa_vacia_01","nombre":"Casa vacía","pos":Vector2(-700,-296),"tipo":"vivienda"},
	{"id":"casa_vacia_02","nombre":"Casa vacía","pos":Vector2(-1000,-46),"tipo":"vivienda"},
	{"id":"casa_vacia_03","nombre":"Casa vacía","pos":Vector2(-850,-46),"tipo":"vivienda"},
	{"id":"casa_vacia_04","nombre":"Casa vacía","pos":Vector2(-700,-46),"tipo":"vivienda"},
	{"id":"casa_vacia_05","nombre":"Casa vacía","pos":Vector2(-1000,204),"tipo":"vivienda"},
	{"id":"casa_vacia_06","nombre":"Casa vacía","pos":Vector2(-850,204),"tipo":"vivienda"},
	{"id":"casa_vacia_07","nombre":"Casa vacía","pos":Vector2(700,-46),"tipo":"vivienda"},
	{"id":"casa_vacia_08","nombre":"Casa vacía","pos":Vector2(850,-46),"tipo":"vivienda"},
	{"id":"casa_narel","nombre":"Casa de Narel","pos":Vector2(-850,-296),"tipo":"vivienda"},
	{"id":"casa_vacia_10","nombre":"Casa vacía","pos":Vector2(1000,-46),"tipo":"vivienda"},
	{"id":"casa_vacia_11","nombre":"Casa vacía","pos":Vector2(850,204),"tipo":"vivienda"}
]


func _exit_tree() -> void:
	if is_instance_valid(_interior_controller):
		_interior_controller.queue_free()
		_interior_controller = null
	if is_instance_valid(_posada_system):
		_posada_system.call("limpiar")


func _ready() -> void:
	add_to_group("torres_reino")
	# Los dos accesos laterales quedan cerrados: no abren selector ni cambian de zona.
	if is_instance_valid(_expedition_entrance):
		_expedition_entrance.set_deferred("monitoring", false)
		_expedition_entrance.set_deferred("monitorable", false)
		_expedition_entrance.collision_layer = 0
		_expedition_entrance.collision_mask = 0
	_crear_selector_viajes()
	_jugador = get_tree().get_first_node_in_group("player") as Node2D
	_capa_interior = Node2D.new()
	_capa_interior.name = "InteriorActivo"
	_capa_interior.visible = false
	add_child(_capa_interior)
	_obtener_interior_controller()
	_obtener_posada_system()
	_posada_system.call_deferred("_conectar_calendario_posada")
	_validar_edificios_en_escena()
	_crear_objetivos_entrada()
	# Los edificios y sus entradas ya están definidos en la escena y no se
	# reconstruyen ni recolocan durante el inicio de la zona.
	_texturizar_mapa_pixelart()
	_cargar_arboles_pixelart()
	_cargar_puestos_pixelart()
	_crear_sistema_occlusion_sprites()
	_registrar_pozos_agua()
	_ambiente_exterior = TORRES_EXTERIOR_AMBIENCE_SCRIPT.new() as Node
	_ambiente_exterior.name = "TorresExteriorAmbience"
	add_child(_ambiente_exterior)
	_ambiente_exterior.call("configurar", self, SPRITES_HOGARES)
	_ambiente_exterior.call("inicializar")
	# Las capas estáticas deben reconstruir su caché antes de añadir
	# elementos procedurales. En Godot 4.4+ TileMapDual no infiere los cambios
	# iniciales de las celdas serializadas de la escena.
	await _crear_cesped_tilemap_dual()
	await _crear_muralla_montana()




func _crear_sistema_occlusion_sprites() -> void:
	# Los edificios y árboles se desvanecen cuando el jugador cruza su franja posterior.
	# Cualquier Sprite2D del mundo puede incorporarse al grupo world_sprite_occluders.
	var sistema := WORLD_SPRITE_OCCLUSION_SCRIPT.new() as Node
	if not is_instance_valid(sistema):
		return
	sistema.name = "WorldSpriteOcclusion"
	add_child(sistema)
	if sistema.has_method("configurar"):
		sistema.call("configurar", _jugador)


func _registrar_pozos_agua() -> void:
	# El pozo de la plaza conserva su sprite de escena; añadimos un objetivo
	# independiente para no alterar su textura ni sus colisiones.
	for nodo_variant in find_children("*", "Sprite2D", true, false):
		if not nodo_variant is Sprite2D:
			continue
		var sprite := nodo_variant as Sprite2D
		if not sprite.name.to_lower().contains("pozo"):
			continue
		var objetivo := WATERING_INTERACTABLE_SCRIPT.new() as Node2D
		objetivo.name = "InteraccionPozoAgua"
		add_child(objetivo)
		objetivo.global_position = sprite.global_position
		objetivo.call("configurar_pozo")


func _process(_delta: float) -> void:
	# Mientras el diálogo de viaje está abierto, ocultamos el aviso contextual
	# para que no quede superpuesto el botón «Solicitar».
	if get_tree().get_first_node_in_group("travel_ticket_dialog") != null:
		var hud := get_tree().get_first_node_in_group("hud")
		if is_instance_valid(hud) and hud.has_method("ocultar_interaccion"):
			hud.call("ocultar_interaccion")
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_ambiente_exterior):
		_ambiente_exterior.call("actualizar_proceso", _delta, _jugador, _interior_activo, _entrada_interior_id, _capa_interior)
	if not is_instance_valid(_jugador) or not _interior_activo:
		return
	if is_instance_valid(_posada_system) and bool(_posada_system.call("actualizar_proceso")):
		return
	var posicion_local := to_local(_jugador.global_position)
	var mitad_ancho := _interior_ancho_actual / 2.0
	var mitad_alto := _interior_alto_actual / 2.0
	posicion_local.x = clampf(posicion_local.x, -mitad_ancho + 30.0, mitad_ancho - 30.0)
	posicion_local.y = clampf(posicion_local.y, -mitad_alto + 30.0, mitad_alto - 40.0)
	_jugador.global_position = to_global(posicion_local)
	var cerca_salida := posicion_local.y >= mitad_alto - 60.0 \
		and posicion_local.x >= -12.0 \
		and posicion_local.x <= 132.0
	if cerca_salida:
		_salir_del_interior()


func _obtener_grupo_entrada(entrada: Dictionary) -> Node2D:
	var grupos := {
		"casa_bruna": "Casas/Casas Oeste/Grupo_casa_bruna",
		"casa_elian": "Casas/Casas Este/Grupo_casa_elian",
		"casa_darven": "Casas/Casas Este/Grupo_casa_darven",
		"casa_saira": "Casas/Casas Este/Grupo_casa_saira",
		"casa_vacia_01": "Casas/Casas Oeste/Grupo_casa_vacia_01",
		"casa_vacia_02": "Casas/Casas Oeste/Grupo_casa_vacia_02",
		"casa_vacia_03": "Casas/Casas Oeste/Grupo_casa_vacia_03",
		"casa_vacia_04": "Casas/Casas Oeste/Grupo_casa_vacia_04",
		"casa_vacia_05": "Casas/Casas Oeste/Grupo_casa_vacia_05",
		"casa_vacia_06": "Casas/Casas Oeste/Grupo_casa_vacia_06",
		"casa_vacia_07": "Casas/Casas Este/Grupo_casa_vacia_07",
		"casa_vacia_08": "Casas/Casas Este/Grupo_casa_vacia_08",
		"casa_narel": "Casas/Casas Oeste/Grupo_casa_narel",
		"casa_vacia_10": "Casas/Casas Este/Grupo_casa_vacia_10",
		"casa_vacia_11": "Casas/Casas Este/Grupo_casa_vacia_11",
		"casa_granjeros": "Casas/Casas Este/Grupo_casa_granjeros",
		"castillo": "Edificios/Grupo_edificio_castillo",
		"panaderia": "Edificios/Grupo_edificio_panaderia",
		"posada": "Edificios/Grupo_edificio_posada",
		"herbolario": "Edificios/Grupo_edificio_herbolario",
		"vivero": "Edificios/Grupo_edificio_vivero",
		"forja": "Edificios/Grupo_edificio_forja",
		"archivo_real": "Edificios/Grupo_edificio_archivo_real",
		"sala_consejo": "Edificios/Grupo_edificio_sala_consejo",
		"casa_estudio": "Edificios/Grupo_edificio_casa_estudio",
		"biblioteca": "Edificios/Grupo_edificio_biblioteca",
		"centro_expediciones": "Edificios/Grupo_edificio_centro_expediciones",
		"taberna": "Edificios/Grupo_edificio_taberna",
		"escuela": "Edificios/Grupo_edificio_escuela",
		"clinica": "Edificios/Grupo_edificio_clinica",
		"casa_comercio": "Edificios/Grupo_edificio_casa_comercio",
		"cuartel": "Edificios/Grupo_edificio_cuartel",
		"registro": "Edificios/Grupo_edificio_registro",
		"reparaciones": "Edificios/Grupo_edificio_reparaciones",
		"carpinteria": "Edificios/Grupo_edificio_carpinteria",
		"granero": "Edificios/Grupo_edificio_granero",
		"molino": "Edificios/Grupo_edificio_molino",
		"corrales": "Edificios/Grupo_edificio_corrales",
	}
	var grupo_nombre := str(grupos.get(str(entrada.get("id", "")), ""))
	if grupo_nombre.is_empty():
		return null
	return get_node_or_null(NodePath(grupo_nombre)) as Node2D


func _validar_edificios_en_escena() -> void:
	# Las fachadas y su distribución viven en reino_torres.tscn.
	# Este método sólo comprueba que cada entrada tenga un grupo y un sprite editables.
	for entrada: Dictionary in ENTRADAS:
		var edificio_id := str(entrada.get("id", ""))
		var grupo := _obtener_grupo_entrada(entrada)
		if not is_instance_valid(grupo):
			push_error("ReinoTorres: falta el nodo de escena del edificio: " + edificio_id)
			continue
		var sprite_encontrado := false
		for nodo in grupo.find_children("*", "Sprite2D", true, false):
			var sprite := nodo as Sprite2D
			if is_instance_valid(sprite) and sprite.texture != null:
				sprite.add_to_group("world_sprite_occluders")
				sprite_encontrado = true
		if not sprite_encontrado:
			push_error("ReinoTorres: falta el Sprite2D editable del edificio: " + edificio_id)


func _obtener_marcador_entrada(entrada: Dictionary) -> Marker2D:
	var grupo := _obtener_grupo_entrada(entrada)
	if not is_instance_valid(grupo):
		return null
	return grupo.get_node_or_null("Entrada") as Marker2D


func _obtener_posicion_entrada_global(entrada: Dictionary) -> Vector2:
	var marcador := _obtener_marcador_entrada(entrada)
	if is_instance_valid(marcador):
		return marcador.global_position
	return to_global(entrada.get("pos", Vector2.ZERO))


## Punto exterior de rutina derivado del marcador editable de la escena.
## Mover una casa o su puerta actualiza así los destinos sin duplicar coordenadas.
func obtener_destino_rutina_local(ubicacion_clave: String) -> Vector2:
	var clave := ubicacion_clave.strip_edges().to_lower()
	var entrada_id := ""
	for id_entrada in UBICACION_RUTINA_POR_ENTRADA:
		if str(UBICACION_RUTINA_POR_ENTRADA[id_entrada]).strip_edges().to_lower() == clave:
			entrada_id = str(id_entrada)
			break
	if entrada_id.is_empty():
		return Vector2.ZERO
	var entrada := _obtener_entrada_por_id(entrada_id)
	if entrada.is_empty():
		return Vector2.ZERO
	return to_local(_obtener_posicion_entrada_global(entrada)) + Vector2(0.0, 28.0)


func obtener_posicion_mapa_npc(npc: Node) -> Variant:
	if not is_instance_valid(npc):
		return null

	var entrada_id := str(npc.get_meta("rutina_edificio_id", "")).strip_edges()
	if entrada_id.is_empty():
		var ubicacion := str(npc.get_meta("rutina_ubicacion", "")).strip_edges()
		for id_entrada in UBICACION_RUTINA_POR_ENTRADA:
			if str(UBICACION_RUTINA_POR_ENTRADA[id_entrada]) == ubicacion:
				entrada_id = id_entrada
				break
	if entrada_id.is_empty():
		return null

	var grupo := _obtener_grupo_entrada({"id": entrada_id})
	if not is_instance_valid(grupo):
		return null

	# El sprite real es la referencia visual del edificio. Si falta, el grupo
	# de la escena sigue proporcionando una posición estable y editable.
	for nodo in grupo.find_children("*", "Sprite2D", true, false):
		var sprite := nodo as Sprite2D
		if sprite != null and sprite.texture != null and sprite.is_visible_in_tree():
			return to_local(sprite.global_position)
	return to_local(grupo.global_position)


## Devuelve el edificio que contiene un punto local del reino.
## Usa los sprites editables de la escena como huella; no duplica coordenadas.
func obtener_id_edificio_mapa_en_posicion(posicion_local: Vector2) -> String:
	for entrada: Dictionary in ENTRADAS:
		var grupo := _obtener_grupo_entrada(entrada)
		if not is_instance_valid(grupo):
			continue
		for nodo in grupo.find_children("*", "Sprite2D", true, false):
			var sprite := nodo as Sprite2D
			if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
				continue
			# Sprite2D.get_rect() incorpora centered, offset y frame actual.
			# Transformar sus cuatro esquinas reproduce la huella visible real,
			# incluso si el sprite tiene padres escalados o rotados.
			var rect_sprite := sprite.get_rect()
			var esquinas := [
				rect_sprite.position,
				Vector2(rect_sprite.end.x, rect_sprite.position.y),
				rect_sprite.end,
				Vector2(rect_sprite.position.x, rect_sprite.end.y)
			]
			var huella := Rect2()
			for indice in range(esquinas.size()):
				var punto_reino := to_local(sprite.to_global(esquinas[indice]))
				if indice == 0:
					huella = Rect2(punto_reino, Vector2.ZERO)
				else:
					huella = huella.expand(punto_reino)
			if huella.has_point(posicion_local):
				return str(entrada.get("id", ""))
	return ""


## Resuelve la entrada propietaria de un Sprite2D usado en el mapa.
## La geometría de hover se calcula en pantalla dentro de WorldMapUI.
func obtener_id_edificio_mapa_por_sprite(sprite_objetivo: Sprite2D) -> String:
	if sprite_objetivo == null or not is_instance_valid(sprite_objetivo):
		return ""
	for entrada: Dictionary in ENTRADAS:
		var grupo := _obtener_grupo_entrada(entrada)
		if is_instance_valid(grupo) and grupo.is_ancestor_of(sprite_objetivo):
			return str(entrada.get("id", ""))
	return ""


## Información contextual de mapa. Los residentes y turnos se derivan
## de hogar_clave/rutinas de cada NPC; la ocupación actual usa metadatos
## que NPCScheduleSystem actualiza al llegar físicamente a una puerta.
func obtener_info_edificio_mapa(entrada_id: String) -> Dictionary:
	var entrada := _obtener_entrada_por_id(entrada_id)
	if entrada.is_empty():
		return {}
	var ubicacion := str(UBICACION_RUTINA_POR_ENTRADA.get(entrada_id, entrada_id))
	var es_vivienda := str(entrada.get("tipo", "")) == "vivienda" or entrada_id == "castillo"
	var residentes: Array[Dictionary] = []
	var trabajadores: Array[Dictionary] = []
	var dentro: Array[Dictionary] = []

	for npc in _obtener_npcs_para_ficha_mapa():
		if not is_instance_valid(npc) or not npc.is_alive:
			continue
		var nombre := npc.get_nombre_visual().strip_edges()
		if nombre.is_empty():
			nombre = str(npc.name)
		var datos: Dictionary = npc.datos if npc.datos is Dictionary else {}
		var nombre_clave := nombre.to_lower()
		var hogar := str(
			datos.get("hogar_clave", NPCScheduleSystem.obtener_clave_hogar(nombre_clave, "plaza"))
		).strip_edges().to_lower()
		var esta_dentro := (
			bool(npc.get_meta("rutina_en_edificio", false))
			and str(npc.get_meta("rutina_edificio_id", "")).strip_edges() == entrada_id
		)
		var ficha_npc := {
			"nombre": nombre,
			"npc": npc,
			"dentro": esta_dentro,
			"trabajando": esta_dentro and _npc_esta_trabajando_en_edificio(npc, entrada_id),
		}

		if es_vivienda and hogar == ubicacion:
			residentes.append(ficha_npc.duplicate())

		if not es_vivienda and _npc_tiene_puesto_en_edificio(npc, ubicacion):
			trabajadores.append(ficha_npc.duplicate())

		if esta_dentro:
			dentro.append(ficha_npc.duplicate())

	var ordenar_por_nombre := func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
	residentes.sort_custom(ordenar_por_nombre)
	trabajadores.sort_custom(ordenar_por_nombre)
	dentro.sort_custom(ordenar_por_nombre)

	return {
		"id": entrada_id,
		"nombre": str(entrada.get("nombre", entrada_id)),
		"tipo": str(entrada.get("tipo", "")),
		"es_vivienda": es_vivienda,
		"residentes": residentes,
		"trabajadores": trabajadores,
		"dentro": dentro,
	}


## El grupo es la vía rápida habitual. El recorrido de la escena cubre NPC
## que estén materializados en una habitación interior o que hayan perdido
## temporalmente el grupo durante una transición.
func _obtener_npcs_para_ficha_mapa() -> Array[Creature]:
	var resultado: Array[Creature] = []
	var vistos: Dictionary = {}
	for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
		_agregar_npc_ficha_mapa(nodo, resultado, vistos)
	var raiz := get_tree().root
	if is_instance_valid(raiz):
		for nodo in raiz.find_children("*", "", true, false):
			if nodo is Creature:
				_agregar_npc_ficha_mapa(nodo, resultado, vistos)
	return resultado


func _agregar_npc_ficha_mapa(nodo: Node, resultado: Array[Creature], vistos: Dictionary) -> void:
	if not is_instance_valid(nodo) or not nodo is Creature:
		return
	var npc := nodo as Creature
	if not npc.is_in_group("torres_game_npc") and npc.get_personaje_game_id().strip_edges().is_empty():
		return
	var id_instancia := npc.get_instance_id()
	if vistos.has(id_instancia):
		return
	vistos[id_instancia] = true
	resultado.append(npc)


## La asignación laboral está en cada rutina, no en la raíz de datos del NPC.
func _npc_tiene_puesto_en_edificio(npc: Creature, ubicacion: String) -> bool:
	var datos: Dictionary = npc.datos if npc.datos is Dictionary else {}
	var rutinas_variant: Variant = datos.get("rutinas", [])
	if rutinas_variant is Array:
		for rutina_variant in rutinas_variant as Array:
			if not rutina_variant is Dictionary:
				continue
			var rutina: Dictionary = rutina_variant
			if not bool(rutina.get("activo", true)):
				continue
			if str(rutina.get("ubicacion_clave", "")).strip_edges().to_lower() != ubicacion:
				continue
			var actividad := str(rutina.get("actividad_clave", rutina.get("clave", ""))).strip_edges().to_lower()
			if _actividad_corresponde_a_trabajo(actividad):
				return true
	var ubicacion_respaldo := str(datos.get("ubicacion_clave", "")).strip_edges().to_lower()
	return ubicacion_respaldo == ubicacion and (not rutinas_variant is Array or (rutinas_variant as Array).is_empty())


func _actividad_corresponde_a_trabajo(actividad: String) -> bool:
	for token in [
		"trabaj", "atender", "prepar", "hornear", "forj", "herramient",
		"vigilar", "guard", "investig", "repar", "comerci", "mercancia",
		"abrir_", "cerrar_", "registrar", "estudiar", "consultar_archivo"
	]:
		if actividad.contains(token):
			return true
	return false


func _npc_esta_trabajando_en_edificio(npc: Creature, entrada_id: String) -> bool:
	if not is_instance_valid(npc):
		return false
	if not bool(npc.get_meta("rutina_en_edificio", false)):
		return false
	if str(npc.get_meta("rutina_edificio_id", "")).strip_edges() != entrada_id:
		return false
	if bool(npc.get_meta("dialogo_rutina_pausada", false)) or bool(npc.get_meta("_conversacion_ambiental_activa", false)):
		return false
	if bool(npc.get_meta("rutina_puesto_interior_en_uso", false)):
		return true
	var datos: Dictionary = npc.datos if npc.datos is Dictionary else {}
	var actividad := str(npc.get_meta("actividad_actual", datos.get("actividad_actual", ""))).strip_edges().to_lower()
	return _actividad_corresponde_a_trabajo(actividad)


func _crear_objetivos_entrada() -> void:
	for entrada: Dictionary in ENTRADAS:
		var grupo := _obtener_grupo_entrada(entrada)
		var marcador := _obtener_marcador_entrada(entrada)
		var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
		if not is_instance_valid(objetivo):
			continue
		objetivo.name = "ObjetivoEntrada_" + str(entrada.get("id", "edificio"))
		if is_instance_valid(marcador):
			objetivo.position = grupo.to_local(marcador.global_position) if is_instance_valid(grupo) else to_local(marcador.global_position)
		else:
			objetivo.position = entrada.get("pos", Vector2.ZERO)
		var nombre_lugar := str(entrada.get("nombre", "este lugar")).strip_edges()
		objetivo.call(
			"configurar",
			"Entrar: " + nombre_lugar,
			DISTANCIA_INTERACCION_ENTRADA,
			Callable(self, "_puede_interactuar_entrada").bind(entrada),
			Callable(self, "_interactuar_entrada").bind(entrada)
		)
		if is_instance_valid(grupo):
			grupo.add_child(objetivo)
		else:
			add_child(objetivo)
		_objetivos_entrada.append(objetivo)


func _puede_interactuar_entrada(jugador: Node, entrada: Dictionary) -> bool:
	if _interior_activo or _transicionando or not is_instance_valid(jugador) or not jugador is Node2D:
		return false
	return (jugador as Node2D).global_position.distance_to(_obtener_posicion_entrada_global(entrada)) <= DISTANCIA_INTERACCION_ENTRADA


func _interactuar_entrada(jugador: Node, entrada: Dictionary) -> void:
	if not _puede_interactuar_entrada(jugador, entrada):
		return
	_entrar_al_interior(entrada.duplicate(true))


func _crear_cesped_tilemap_dual() -> void:
	# Torres usa exclusivamente las capas TileMapDual guardadas en la escena.
	# Cada capa contiene una parte del suelo y algunas posiciones se solapan
	# intencionalmente entre atlas. Por eso se valida la huella única del mapa,
	# no la suma de celdas de las tres capas.
	var capas: Array[TileMapDual] = []
	var celdas_por_capa: Dictionary = {}
	var posiciones_unicas: Dictionary = {}
	var celdas_totales := 0
	for zona in [0, 1, 8]:
		var nombre := "TerrainDual_Zone_%02d" % zona
		var capa := get_node_or_null("Tilemaps/Tierra/" + nombre) as TileMapDual
		if not is_instance_valid(capa):
			push_error("ReinoTorres: falta la capa editable %s." % nombre)
			return
		capas.append(capa)
		var celdas: Array[Vector2i] = capa.get_used_cells()
		if celdas.is_empty():
			push_error("ReinoTorres: la capa %s no contiene celdas." % nombre)
			return
		celdas_por_capa[capa] = celdas
		celdas_totales += celdas.size()
		for celda: Vector2i in celdas:
			posiciones_unicas[celda] = true

	# La distribución guardada en reino_torres.tscn es la fuente de verdad.
	# No se compara contra una cantidad fija ni se corrige el origen en runtime:
	# así puedes pintar, borrar, ampliar o desplazar las capas desde el editor
	# sin que el juego deshaga esos cambios al iniciar la zona.
	if posiciones_unicas.is_empty():
		push_error("ReinoTorres: las capas editables no contienen celdas.")
		return


	# Esperar a que el _ready diferido de cada TileMapDual cree su Display
	# y lea los atlas. En Godot 4.4+ _changed() no rellena la caché inicial
	# de las celdas serializadas, porque no recibe una lista de cambios.
	var renderers_inicializados := false
	for intento in range(60):
		renderers_inicializados = true
		for capa in capas:
			var diagnostico: Dictionary = capa.obtener_diagnostico()
			if (
				not bool(diagnostico.get("renderer_valid", false))
				or int(diagnostico.get("terrain_layers", 0)) <= 0
			):
				renderers_inicializados = false
				break
		if renderers_inicializados:
			break
		await get_tree().process_frame

	if not renderers_inicializados:
		for capa in capas:
			push_error(
				"ReinoTorres: renderer sin inicializar en %s: %s"
				% [capa.name, JSON.stringify(capa.obtener_diagnostico())]
			)
		return

	# TileMapDual inicializa TerrainDual antes de conectar su señal
	# changed. La lectura inicial del atlas ocurre demasiado pronto y no crea
	# ningún DisplayLayer. Reconstruirlo después de _ready() reproduce el mismo
	# procedimiento que utiliza WorldTerrainVisual en el terreno procedural.
	for capa in capas:
		capa.reconstruir_renderer_dual()
		var diagnostico: Dictionary = capa.obtener_diagnostico()
		if int(diagnostico.get("display_children", 0)) <= 0:
			push_error(
				"ReinoTorres: %s no creó DisplayLayer tras reconstruir: %s"
				% [capa.name, JSON.stringify(diagnostico)]
			)
			return

	# Entregar las celdas guardadas de la escena a las capas Dual.
	# No se oculta el TileMapDual padre: visible=false también oculta sus
	# DisplayLayer hijos. La reconstrucción completa ocurre sin ceder el frame.
	for capa in capas:
		var celdas: Array[Vector2i] = celdas_por_capa[capa]
		capa._update_cells(celdas, false)

	# Comprobar las celdas generadas en el siguiente frame.
	await get_tree().process_frame

	var renderers_listos := true
	for capa in capas:
		var diagnostico: Dictionary = capa.obtener_diagnostico()
		if int(diagnostico.get("display_cells", 0)) <= 0:
			renderers_listos = false
			push_error(
				"ReinoTorres: %s no compuso celdas: %s"
				% [capa.name, JSON.stringify(diagnostico)]
			)

	if not renderers_listos:
		return

	_terreno_dual_listo = true


func _crear_muralla_montana() -> void:
	# Si la muralla fue generada y guardada desde el editor, reutilizarla.
	# Sólo crearla aquí como respaldo para escenas antiguas aún no guardadas.
	if find_child("TerrenoMurallaMontana", true, false) != null:
		return
	# Reutiliza el mismo compositor procedural y el mismo atlas de Montaña
	# que utiliza Mundo Abierto. El offset coincide con el límite del mapa.
	var terreno := WorldTerrainVisual.new()
	terreno.name = "TerrenoMurallaMontana"
	terreno.position = Vector2(-1664, -1088)
	add_child(terreno)
	terreno.configurar(32)

	# TileMapDual inicializa sus Display de forma diferida.
	await get_tree().process_frame
	await get_tree().process_frame
	terreno.finalizar_preparacion_renderer()

	# Anillo de una celda (32 px) alrededor del reino. La abertura oriental
	# queda libre para conservar el acceso de la puerta y sus colisiones.
	var celdas_muralla: Dictionary = {}
	for x in range(104):
		celdas_muralla[Vector2i(x, 0)] = true
		celdas_muralla[Vector2i(x, 67)] = true
	for y in range(1, 67):
		celdas_muralla[Vector2i(0, y)] = true
	for y in range(1, 30):
		celdas_muralla[Vector2i(103, y)] = true
	for y in range(38, 67):
		celdas_muralla[Vector2i(103, y)] = true

	for celda_variant in celdas_muralla.keys():
		var celda: Vector2i = celda_variant
		terreno.set_zone(celda, 2, 2, "Montaña")

	terreno.flush()


func _texturizar_mapa_pixelart() -> void:
	# Sustituye las superficies planas por texturas rasterizadas a baja resolución.
	var superficies: Array[Dictionary] = [
		{"nombre": "Plaza", "tipo": "plaza"},
		{"nombre": "PlazaInset", "tipo": "plaza"},
		{"nombre": "RoyalGardenWalk", "tipo": "plaza"},
		{"nombre": "RoyalGardenCross", "tipo": "plaza"},
		{"nombre": "GardenSoil", "tipo": "tierra"},
		{"nombre": "EastGatePierNorth", "tipo": "muro"},
		{"nombre": "EastGatePierSouth", "tipo": "muro"},
		{"nombre": "EastGateLintel", "tipo": "muro"}
	]
	for i in range(superficies.size()):
		var superficie: Dictionary = superficies[i]
		_texturizar_poligono(str(superficie["nombre"]), str(superficie["tipo"]), i * 17)

	# Las líneas finas que remataban el camino eran vectoriales; los bordes
	# ahora forman parte de la textura pixelada del camino.
	for nombre_borde in ["RoadEdgeTop", "RoadEdgeBottom"]:
		var borde := get_node_or_null(NodePath(nombre_borde)) as Polygon2D
		if is_instance_valid(borde):
			borde.visible = false


func _texturizar_poligono(nombre: String, tipo: String, semilla: int = 0) -> void:
	var poligono := get_node_or_null(NodePath(nombre)) as Polygon2D
	if not is_instance_valid(poligono) or poligono.polygon.size() < 3:
		return
	var limites := _limites_de_poligono(poligono)
	if limites.size.x <= 0.0 or limites.size.y <= 0.0:
		return
	var ancho_textura := maxi(1, ceili(limites.size.x / TAMANO_PIXEL_MUNDO))
	var alto_textura := maxi(1, ceili(limites.size.y / TAMANO_PIXEL_MUNDO))
	var textura := TORRES_PIXEL_ART.crear_superficie(tipo, Vector2i(ancho_textura, alto_textura), semilla)
	var sprite := Sprite2D.new()
	sprite.name = "Pixel_" + nombre
	sprite.texture = textura
	sprite.position = limites.get_center()
	sprite.centered = true
	sprite.scale = Vector2(limites.size.x / float(ancho_textura), limites.size.y / float(alto_textura))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = poligono.z_index
	add_child(sprite)
	poligono.visible = false


func _cargar_arboles_pixelart() -> void:
	var grupos: Dictionary = {}
	for hijo: Node in get_children():
		if not hijo is Polygon2D:
			continue
		var nombre := String(hijo.name)
		var sufijo := ""
		if nombre.ends_with("Trunk"):
			sufijo = "tronco"
		elif nombre.ends_with("Crown"):
			sufijo = "copa"
		if sufijo.is_empty():
			continue
		var prefijo := nombre.trim_suffix("Trunk") if sufijo == "tronco" else nombre.trim_suffix("Crown")
		if not grupos.has(prefijo):
			grupos[prefijo] = {}
		var grupo: Dictionary = grupos[prefijo]
		grupo[sufijo] = hijo as Polygon2D
		grupos[prefijo] = grupo

	for prefijo in grupos.keys():
		var grupo: Dictionary = grupos[prefijo]
		if not grupo.has("tronco") or not grupo.has("copa"):
			continue
		var tronco: Polygon2D = grupo["tronco"]
		var copa: Polygon2D = grupo["copa"]
		var limites := _limites_de_poligono(tronco).merge(_limites_de_poligono(copa))
		var textura: Texture2D = ARBOL_PROP_TEXTURE
		_agregar_sprite_pixelart("Pixel_" + String(prefijo), textura, limites, maxi(tronco.z_index, copa.z_index))
		var sprite_arbol := get_node_or_null(NodePath("Pixel_" + String(prefijo))) as Sprite2D
		if is_instance_valid(sprite_arbol):
			sprite_arbol.material = VEGETACION_VIENTO_MATERIAL
			sprite_arbol.add_to_group("world_sprite_occluders")
		tronco.visible = false
		copa.visible = false


## Las viviendas sólo muestran luz cuando un habitante está dentro.
## La misma ocupación activa las ventanas y la iluminación exterior/interior.
func _cargar_puestos_pixelart() -> void:
	# Los puestos usan el sprite dibujado para Torres; no se rasterizan
	# toldos, mostradores ni franjas mediante el generador procedural.
	_agrupar_poligonos_con_textura(
		["MarketCounter", "MarketCounterTop", "MarketAwningBase", "MarketAwningStripe1", "MarketAwningStripe2", "MarketAwningStripe3"],
		MERCADO_PUESTO, false
	)
	_agrupar_poligonos_con_textura(
		["FishStall", "FishStallAwning", "FishStallStripe"],
		MERCADO_PUESTO, true
	)
	for indice in range(1, 5):
		_agrupar_poligonos_con_textura(
			["MarketExtension%d" % indice, "MarketExtensionAwning%d" % indice, "MarketExtensionLegL%d" % indice, "MarketExtensionLegR%d" % indice],
			MERCADO_PUESTO, indice % 2 == 1
		)
	# El pozo ya tiene sprite propio en la escena.
	if find_child("Sprite_pozo", true, false) != null:
		_ocultar_placeholder(["WellShadow", "WellOuter", "WellWater", "WellLipTop"])
	_ocultar_placeholder(["LampWestPost", "LampEastPost"])
	_agrupar_poligonos_pixelart(["LampWestGlow"], "lampara", 0)
	_agrupar_poligonos_pixelart(["LampEastGlow"], "lampara", 1)


func _agrupar_poligonos_con_textura(nombres: Array, textura: Texture2D, invertir: bool) -> void:
	if textura == null:
		return
	var limites := Rect2()
	var primero := true
	var z_mayor := -100
	var encontrados: Array[Polygon2D] = []
	for valor: Variant in nombres:
		var poligono := get_node_or_null(NodePath(String(valor))) as Polygon2D
		if not is_instance_valid(poligono) or poligono.polygon.size() < 3:
			continue
		var limite_poligono := _limites_de_poligono(poligono)
		if primero:
			limites = limite_poligono
			primero = false
		else:
			limites = limites.merge(limite_poligono)
		z_mayor = maxi(z_mayor, poligono.z_index)
		encontrados.append(poligono)
	if primero:
		return
	var sprite := Sprite2D.new()
	sprite.name = "PuestoSprite_" + str(nombres[0])
	sprite.texture = textura
	sprite.position = limites.get_center()
	sprite.centered = true
	sprite.flip_h = invertir
	sprite.scale = Vector2(limites.size.x / textura.get_width(), limites.size.y / textura.get_height())
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = z_mayor
	sprite.add_to_group("world_sprite_occluders")
	add_child(sprite)
	for poligono: Polygon2D in encontrados:
		poligono.visible = false


func _agrupar_poligonos_pixelart(nombres: Array, tipo: String, variante: int) -> void:
	var limites := Rect2()
	var primero := true
	var z_mayor := -100
	var encontrados: Array[Polygon2D] = []
	for valor: Variant in nombres:
		var poligono := get_node_or_null(NodePath(String(valor))) as Polygon2D
		if not is_instance_valid(poligono) or poligono.polygon.size() < 3:
			continue
		var limite_poligono := _limites_de_poligono(poligono)
		if primero:
			limites = limite_poligono
			primero = false
		else:
			limites = limites.merge(limite_poligono)
		z_mayor = maxi(z_mayor, poligono.z_index)
		encontrados.append(poligono)
	if primero:
		return
	var textura: Texture2D = TORRES_PIXEL_ART.crear_decoracion(tipo, variante)
	_agregar_sprite_pixelart("Pixel_" + tipo.capitalize() + "_" + str(variante), textura, limites, z_mayor)
	for poligono: Polygon2D in encontrados:
		poligono.visible = false


func _limites_de_poligono(poligono: Polygon2D) -> Rect2:
	var puntos := poligono.polygon
	if puntos.is_empty():
		return Rect2()
	var primer_punto: Vector2 = poligono.transform * puntos[0]
	var limites := Rect2(primer_punto, Vector2.ZERO)
	for punto: Vector2 in puntos:
		limites = limites.expand(poligono.transform * punto)
	return limites


func _agregar_sprite_pixelart(nombre: String, textura: Texture2D, limites: Rect2, z: int) -> void:
	if textura == null or limites.size.x <= 0.0 or limites.size.y <= 0.0:
		return
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = limites.get_center()
	sprite.centered = true
	sprite.scale = Vector2(limites.size.x / textura.get_width(), limites.size.y / textura.get_height())
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = z
	add_child(sprite)


func obtener_posicion_exterior_para_viaje() -> Vector2:
	var posicion: Vector2 = _obtener_interior_controller().call("obtener_posicion_exterior")
	return posicion


func teletransportar_admin_a_edificio(edificio_id: String, servicio: String = "") -> void:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		Events.notification_pushed.emit("No se encontró al jugador para el traslado.")
		return
	var entrada: Dictionary = {}
	for registro in ENTRADAS:
		if str(registro.get("id", "")) == edificio_id:
			entrada = registro.duplicate(true)
			break
	if entrada.is_empty():
		Events.notification_pushed.emit("Ese edificio no tiene una entrada registrada.")
		return
	if _interior_activo:
		_salir_del_interior()
	_entrar_al_interior(entrada)
	if not _interior_activo:
		Events.notification_pushed.emit("No se pudo acceder al interior del edificio.")
		return
	if servicio.is_empty() or servicio == "cuartel":
		return
	match servicio:
		"laboratorio_forja":
			call_deferred("_interactuar_estacion_laboratorio", _jugador, "forja_inspeccion")
		"archivo_personajes":
			call_deferred("_abrir_archivo_desde_admin", "documentos_personajes")
		"archivo_historia":
			call_deferred("_abrir_archivo_desde_admin", "historia_torres")
		"pasaje_exterior":
			call_deferred("_mostrar_confirmacion_pasaje_exterior")
		"posada":
			_obtener_posada_system().call_deferred("_mostrar_menu_posada", "principal")
		_:
			call_deferred("_abrir_menu_servicio_edificio", servicio)


func _abrir_archivo_desde_admin(vista: String = "documentos_personajes") -> void:
	if vista in ["documentos_personajes", "historia_torres"]:
		return
	if get_tree().get_first_node_in_group("royal_archive_ui") != null:
		return
	var interfaz := ROYAL_ARCHIVE_UI_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(interfaz):
		return
	interfaz.call("configurar_vista", vista)
	interfaz.add_to_group("royal_archive_ui")
	get_tree().root.add_child(interfaz)


func _obtener_entrada_por_id(entrada_id: String) -> Dictionary:
	for entrada: Dictionary in ENTRADAS:
		if str(entrada.get("id", "")) == entrada_id:
			return entrada
	return {}


## Oculta a un habitante al llegar físicamente a un refugio durante una invasión.
## Si el jugador entra después en ese edificio, el flujo interior existente lo materializa allí.

func _obtener_dimensiones_interior(tipo: String) -> Vector2:
	# Las salas grandes ganan espacio para circulación y mobiliario; las
	# viviendas y locales pequeños conservan una escala más íntima.
	match tipo:
		"castillo":
			return Vector2(704.0, 416.0)
		"posada":
			return Vector2(1024.0, 576.0)
		"biblioteca", "archivo", "centro_expediciones", "taberna", "escuela", "comercio", "consejo", "cuartel":
			return Vector2(640.0, 384.0)
		"vivero", "granero", "molino", "corrales", "clinica", "carpinteria", "taller":
			return Vector2(608.0, 368.0)
		_:
			return Vector2(INTERIOR_ANCHO, INTERIOR_ALTO)


func _obtener_textura_luz_ambiente() -> GradientTexture2D:
	if not is_instance_valid(_ambiente_exterior):
		return null
	return _ambiente_exterior.call("obtener_textura_luz") as GradientTexture2D


func _construir_habitacion(entrada: Dictionary) -> void:
	for hijo: Node in _capa_interior.get_children():
		hijo.free()
	var cuarto := Node2D.new()
	cuarto.name = "Habitacion_" + str(entrada["id"])
	_capa_interior.add_child(cuarto)

	var tipo := str(entrada["tipo"])
	var textura_luz := _obtener_textura_luz_ambiente()
	if tipo == "vivienda" and textura_luz != null:
		var luz_interior := PointLight2D.new()
		luz_interior.name = "LuzInteriorHogar"
		luz_interior.position = Vector2(0.0, -58.0)
		luz_interior.texture = textura_luz
		luz_interior.texture_scale = 2.35
		luz_interior.color = Color("#ffe0b0")
		luz_interior.energy = 0.62
		luz_interior.range_item_cull_mask = 1
		luz_interior.blend_mode = Light2D.BLEND_MODE_ADD
		luz_interior.shadow_enabled = false
		luz_interior.enabled = false
		cuarto.add_child(luz_interior)
	var dimensiones := _obtener_dimensiones_interior(tipo)
	_interior_ancho_actual = dimensiones.x
	_interior_alto_actual = dimensiones.y
	_interior_centro_y_actual = 0.0

	# Cada habitación recibe un acabado propio: suelo, zócalos, paredes y
	# molduras se dibujan con una paleta coherente con el uso del edificio.
	var acabado := Node2D.new()
	acabado.name = "AcabadoInterior"
	acabado.set_script(BUILDING_INTERIOR_STYLE_SCRIPT)
	acabado.z_index = -10
	acabado.call("configurar", tipo, dimensiones, _entrada_interior_id)
	cuarto.add_child(acabado)
	if tipo == "posada" and textura_luz != null:
		var luz_posada := PointLight2D.new()
		luz_posada.name = "LuzCalidaPosada"
		luz_posada.position = Vector2(205.0, -145.0)
		luz_posada.texture = textura_luz
		luz_posada.texture_scale = 3.0
		luz_posada.color = Color("#ffdfb2")
		luz_posada.energy = 0.38
		luz_posada.range_item_cull_mask = 1
		luz_posada.blend_mode = Light2D.BLEND_MODE_ADD
		luz_posada.shadow_enabled = false
		cuarto.add_child(luz_posada)

	# Las colisiones siguen el tamaño real de esta habitación. La abertura
	# inferior conserva la posición de la puerta usada por el jugador.
	var mitad_ancho := _interior_ancho_actual / 2.0
	var mitad_alto := _interior_alto_actual / 2.0
	_agregar_colision_muro(cuarto, "ColisionNorte", Vector2(0, -mitad_alto - 4.0), Vector2(_interior_ancho_actual + 16.0, 16))
	_agregar_colision_muro(cuarto, "ColisionOeste", Vector2(-mitad_ancho - 4.0, 0), Vector2(16, _interior_alto_actual + 16.0))
	_agregar_colision_muro(cuarto, "ColisionEste", Vector2(mitad_ancho + 4.0, 0), Vector2(16, _interior_alto_actual + 16.0))
	_agregar_colision_muro(cuarto, "ColisionSurIzq", Vector2((-mitad_ancho - 4.0 - 12.0) / 2.0, mitad_alto + 4.0), Vector2(mitad_ancho - 12.0, 16))
	_agregar_colision_muro(cuarto, "ColisionSurDer", Vector2((132.0 + mitad_ancho + 4.0) / 2.0, mitad_alto + 4.0), Vector2(mitad_ancho - 128.0, 16))

	TORRES_ROOM_FURNITURE_BUILDER.construir(cuarto, tipo, self, ROOM_FURNITURE_TEXTURES)


func _agregar_sprite_mueble(padre: Node, nombre: String, textura: Texture2D, posicion: Vector2, escala: Vector2 = Vector2.ONE, z: int = 1, flip_h: bool = false) -> void:
	if textura == null:
		push_warning("ReinoTorres: no se pudo cargar el sprite del mueble: " + nombre)
		return
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = escala
	sprite.centered = true
	sprite.flip_h = flip_h
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = z
	padre.add_child(sprite)
	# Posada mantiene sus reglas de huella, edición e interacciones especiales.
	# ReinoTorres conserva únicamente la creación visual y las interacciones comunes.
	var es_mueble_habitacion_propia := false
	if _entrada_interior_id == "posada":
		es_mueble_habitacion_propia = bool(
			_obtener_posada_system().call(
				"registrar_mueble_base_posada",
				sprite,
				nombre,
				textura,
				posicion
			)
		)

	# El tipo de mueble determina automáticamente su interacción compartida.
	# La cama y el cofre del cuarto propio ya tienen objetivos dedicados para
	# conservar el punto de descanso y el identificador persistente del cofre.
	if (textura == MUEBLE_CAMA or textura == MUEBLE_COFRE) and not es_mueble_habitacion_propia:
		var objetivo: Node2D = WORLD_INTERACTABLE_SCRIPT.new() as Node2D
		if not is_instance_valid(objetivo):
			return
		objetivo.name = "Interaccion_" + nombre
		objetivo.position = posicion
		if textura == MUEBLE_CAMA:
			objetivo.call("configurar_cama")
		else:
			objetivo.call("configurar_cofre", "torres:" + _entrada_interior_id + ":" + nombre)
		padre.add_child(objetivo)


func _agregar_sprite_decorativo(padre: Node, nombre: String, textura: Texture2D, posicion: Vector2, escala: Vector2 = Vector2.ONE, z: int = 1) -> void:
	if textura == null:
		push_warning("ReinoTorres: no se pudo cargar el sprite decorativo: " + nombre)
		return
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = escala
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = z
	padre.add_child(sprite)


# La estancia usa el calendario jugable: un mes equivale a 30 días del mundo.
# El vencimiento se guarda como día absoluto y nunca depende del reloj del dispositivo.
# ReinoTorres conserva las entradas públicas y las usadas por el constructor de interiores.
# Interfaces estables para Main, GameState, ZoneManager, NPCScheduleSystem y Posada.
func _obtener_interior_controller() -> Node:
	if not is_instance_valid(_interior_controller):
		_interior_controller = TORRES_INTERIOR_CONTROLLER_SCRIPT.new() as Node
		_interior_controller.name = "TorresInteriorController"
		_interior_controller.call("configurar", self)
		add_child(_interior_controller)
	return _interior_controller

func _entrar_al_interior(entrada: Dictionary) -> void:
	_obtener_interior_controller().call("_entrar_al_interior", entrada)

func _salir_del_interior() -> void:
	_obtener_interior_controller().call("_salir_del_interior")

func desactivar_colision_npc_exterior(npc: Node) -> void:
	_obtener_interior_controller().call("desactivar_colision_npc_exterior", npc)

func restaurar_colision_npc(npc: Node) -> void:
	_obtener_interior_controller().call("restaurar_colision_npc", npc)

func registrar_npc_materializado(npc: Node) -> void:
	_obtener_interior_controller().call("registrar_npc_materializado", npc)

func refugiar_npc_en_edificio(npc: Node, entrada_id: String) -> bool:
	return bool(_obtener_interior_controller().call("refugiar_npc_en_edificio", npc, entrada_id))

func liberar_npc_de_refugio(npc: Node) -> void:
	_obtener_interior_controller().call("liberar_npc_de_refugio", npc)

func sincronizar_npcs_del_interior() -> void:
	_obtener_interior_controller().call("sincronizar_npcs_del_interior")

func teletransportar_jugador_a_npc(npc: Node) -> bool:
	return bool(_obtener_interior_controller().call("teletransportar_jugador_a_npc", npc))

func sacar_npc_del_interior(npc: Node) -> void:
	_obtener_interior_controller().call("sacar_npc_del_interior", npc)

func obtener_estado_guardado() -> Dictionary:
	var estado: Variant = _obtener_interior_controller().call("obtener_estado_guardado")
	return estado if estado is Dictionary else {}

func restaurar_estado_guardado(estado: Dictionary) -> void:
	_obtener_interior_controller().call("restaurar_estado_guardado", estado)

func _limitar_camara_a_interior() -> void:
	_obtener_interior_controller().call("_limitar_camara_a_interior")

func _aplicar_limites_camara_interior() -> void:
	_obtener_interior_controller().call("_aplicar_limites_camara_interior")

func _guardar_estado_visibilidad_npc(npc: Node) -> void:
	_obtener_interior_controller().call("_guardar_estado_visibilidad_npc", npc)


func _ocultar_npcs_exteriores(npcs: Array) -> void:
	_obtener_interior_controller().call("_ocultar_npcs_exteriores", npcs)


func _restaurar_npcs_exteriores(npcs: Array) -> void:
	_obtener_interior_controller().call("_restaurar_npcs_exteriores", npcs)


func _restaurar_formas_colision_npc(npc: Node) -> void:
	_obtener_interior_controller().call("_restaurar_formas_colision_npc", npc)


func _devolver_npc_al_exterior(npc: Node, desplazamiento_lateral: float = 0.0) -> void:
	_obtener_interior_controller().call("_devolver_npc_al_exterior", npc, desplazamiento_lateral)


func _devolver_npcs_del_interior_al_exterior(npcs: Array) -> void:
	_obtener_interior_controller().call("_devolver_npcs_del_interior_al_exterior", npcs)


func _ubicar_npcs_del_edificio_en_interior(entrada: Dictionary) -> void:
	_obtener_interior_controller().call("_ubicar_npcs_del_edificio_en_interior", entrada)


static func npc_ha_llegado_a_entrada(npc: Node, entrada_id: String) -> bool:
	return TORRES_INTERIOR_CONTROLLER_SCRIPT.npc_ha_llegado_a_entrada(npc, entrada_id)

static func obtener_posicion_npc_interior(indice: int, posiciones_base: Array[Vector2]) -> Vector2:
	return TORRES_INTERIOR_CONTROLLER_SCRIPT.obtener_posicion_npc_interior(indice, posiciones_base)


func _obtener_posada_system() -> Node:
	if not is_instance_valid(_posada_system):
		_posada_system = POSADA_SYSTEM_SCRIPT.new() as Node
		_posada_system.name = "PosadaSystem"
		_posada_system.call("configurar", self)
		add_child(_posada_system)
	return _posada_system


func _construir_pasillo_posada(cuarto: Node2D) -> void:
	_obtener_posada_system().call("_construir_pasillo_posada", cuarto)


func _agregar_estacion_posada(padre: Node, posicion: Vector2) -> void:
	_obtener_posada_system().call("_agregar_estacion_posada", padre, posicion)


func _registrar_huella_mueble_posada(sprite: Sprite2D, textura: Texture2D) -> void:
	_obtener_posada_system().call("_registrar_huella_mueble_posada", sprite, textura)


func _crear_mueble_dinamico_posada(
	cuarto: Node2D,
	mueble_id: String,
	nombre: String,
	posicion: Vector2,
	escala: Vector2
) -> Sprite2D:
	return _obtener_posada_system().call("_crear_mueble_dinamico_posada", cuarto, mueble_id, nombre, posicion, escala) as Sprite2D


func iniciar_en_habitacion_jugador() -> bool:
	return bool(_obtener_posada_system().call("iniciar_en_habitacion_jugador"))


func reaparecer_jugador_en_habitacion(jugador: Node = null) -> bool:
	return bool(_obtener_posada_system().call("reaparecer_jugador_en_habitacion", jugador))


static func calcular_geometria_expansion_posada(dimensiones_base: Vector2, nivel: int) -> Dictionary:
	return POSADA_SYSTEM_SCRIPT.calcular_geometria_expansion_posada(dimensiones_base, nivel)


static func resolver_posicion_arrastre_mueble_posada(
	posicion_original: Vector2,
	posicion_propuesta: Vector2,
	posicion_valida: bool
) -> Vector2:
	return POSADA_SYSTEM_SCRIPT.resolver_posicion_arrastre_mueble_posada(posicion_original, posicion_propuesta, posicion_valida)


static func obtener_rectangulo_huella_mueble(sprite: Sprite2D, cuarto: Node2D) -> Rect2:
	return POSADA_SYSTEM_SCRIPT.obtener_rectangulo_huella_mueble(sprite, cuarto)


static func validar_rectangulo_mueble_posada(
	candidato: Rect2,
	limites: Rect2,
	obstaculos: Array[Rect2],
	zona_paso: Rect2,
	margen: float = 12.0,
	separacion: float = 4.0
) -> bool:
	return POSADA_SYSTEM_SCRIPT.validar_rectangulo_mueble_posada(candidato, limites, obstaculos, zona_paso, margen, separacion)


static func aplicar_apertura_puerta_habitacion(cuarto: Node) -> bool:
	return POSADA_SYSTEM_SCRIPT.aplicar_apertura_puerta_habitacion(cuarto)


func _agregar_estacion_archivo(padre: Node, estacion_id: String, texto: String, posicion: Vector2) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "EstacionArchivo_" + estacion_id
	objetivo.position = posicion
	objetivo.call(
		"configurar",
		texto,
		58.0,
		Callable(self, "_puede_interactuar_estacion_archivo").bind(estacion_id),
		Callable(self, "_interactuar_estacion_archivo").bind(estacion_id)
	)
	padre.add_child(objetivo)


func _puede_interactuar_estacion_archivo(_jugador: Node, _estacion_id: String) -> bool:
	return false


func _interactuar_estacion_archivo(_jugador: Node, estacion_id: String) -> void:
	if not _puede_interactuar_estacion_archivo(_jugador, estacion_id):
		return
	if get_tree().get_first_node_in_group("royal_archive_ui") != null:
		return
	var interfaz := ROYAL_ARCHIVE_UI_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(interfaz):
		return
	interfaz.call("configurar_vista", estacion_id)
	interfaz.add_to_group("royal_archive_ui")
	get_tree().root.add_child(interfaz)


func _agregar_estacion_laboratorio(padre: Node, estacion_id: String, texto: String, posicion: Vector2) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "EstacionLaboratorio_" + estacion_id
	objetivo.position = posicion
	objetivo.call(
		"configurar",
		texto,
		56.0,
		Callable(self, "_puede_interactuar_estacion_laboratorio").bind(estacion_id),
		Callable(self, "_interactuar_estacion_laboratorio").bind(estacion_id)
	)
	padre.add_child(objetivo)


func _puede_interactuar_estacion_laboratorio(_jugador: Node, _estacion_id: String) -> bool:
	return false


func _interactuar_estacion_laboratorio(_jugador: Node, estacion_id: String) -> void:
	if not _puede_interactuar_estacion_laboratorio(_jugador, estacion_id):
		return
	if get_tree().get_first_node_in_group("research_lab_ui") != null:
		return
	var inventario_ui := get_tree().get_first_node_in_group("inventory")
	if not is_instance_valid(inventario_ui):
		Events.notification_pushed.emit("No se pudo acceder al inventario.")
		return
	var inventario := inventario_ui.get("inventory_controller") as InventoryController
	if not is_instance_valid(inventario):
		Events.notification_pushed.emit("No se pudo acceder al inventario.")
		return
	var interfaz := RESEARCH_LAB_UI_SCENE.instantiate() as CanvasLayer
	if not is_instance_valid(interfaz):
		return
	get_tree().root.add_child(interfaz)
	interfaz.call("configurar", inventario, estacion_id)


func _agregar_puesto_comercio(padre: Node, vendedor: String, posicion: Vector2) -> void:
	_agregar_sprite_mueble(padre, "Puesto" + vendedor, MERCADO_PUESTO, posicion, Vector2(0.72, 0.72), 1)
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "InteraccionPuesto" + vendedor
	objetivo.position = posicion + Vector2(0, 20)
	objetivo.call(
		"configurar",
		"Puesto de " + vendedor,
		54.0,
		Callable(self, "_puede_interactuar_puesto_comercio").bind(vendedor),
		Callable(self, "_interactuar_puesto_comercio").bind(vendedor)
	)
	padre.add_child(objetivo)


func _puede_interactuar_puesto_comercio(_jugador_objetivo: Node, _vendedor: String) -> bool:
	return (
		_interior_activo
		and _entrada_interior_id == "casa_comercio"
		and _saira_atiende_el_mercado()
	)


func _saira_atiende_el_mercado() -> bool:
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if not candidato is Creature or not is_instance_valid(candidato):
			continue
		var npc := candidato as Creature
		if (
			npc.is_alive
			and npc.get_nombre_visual().strip_edges().to_lower() == "saira"
			and bool(npc.get_meta("rutina_en_edificio", false))
			and str(npc.get_meta("rutina_edificio_id", "")) == "casa_comercio"
		):
			return true
	return false


func _interactuar_puesto_comercio(_jugador_objetivo: Node, vendedor: String) -> void:
	if not _puede_interactuar_puesto_comercio(_jugador_objetivo, vendedor):
		return
	if get_tree().get_first_node_in_group("npc_market_modal") != null:
		return
	var sistema := get_tree().get_first_node_in_group("interaction_system")
	if not is_instance_valid(sistema):
		Events.notification_pushed.emit("No se pudo acceder al sistema de comercio.")
		return
	var inventario := sistema.get("inventory") as InventoryController
	var world_items := sistema.get("world_items") as GarliaWorldItems
	if not is_instance_valid(inventario) or not is_instance_valid(world_items):
		Events.notification_pushed.emit("No se pudo cargar el inventario o el catálogo.")
		return
	var npc_vendedor: Creature = null
	for candidato in get_tree().get_nodes_in_group("creatures"):
		if not candidato is Creature:
			continue
		var criatura := candidato as Creature
		if criatura.get_nombre_visual().strip_edges().to_lower() == vendedor.to_lower():
			npc_vendedor = criatura
			break
	if not is_instance_valid(npc_vendedor):
		Events.notification_pushed.emit("No se pudo cargar el catálogo de " + vendedor + ".")
		return
	var capa := CanvasLayer.new()
	capa.name = "MercadoNPC_" + vendedor
	capa.layer = 46
	capa.add_to_group("npc_market_modal")
	var tienda := NPCMarketShop.new()
	tienda.configurar(npc_vendedor, inventario, world_items, {
		"nombre": "Casa de Comercio",
		"vendedor": vendedor,
		"vendedor_id": npc_vendedor.get_personaje_game_id(),
		"ubicacion": "casa_comercio",
		"intermediaria_nombre": "Saira"
	})
	var fisica_previa := _jugador.is_physics_processing() if is_instance_valid(_jugador) else true
	var input_previo := _jugador.is_processing_input() if is_instance_valid(_jugador) else true
	var unhandled_previo := _jugador.is_processing_unhandled_input() if is_instance_valid(_jugador) else true
	if is_instance_valid(_jugador):
		_jugador.set_physics_process(false)
		_jugador.set_process_input(false)
		_jugador.set_process_unhandled_input(false)
	tienda.solicitar_cierre.connect(_cerrar_puesto_comercio.bind(capa, fisica_previa, input_previo, unhandled_previo))
	get_tree().root.add_child(capa)
	capa.add_child(tienda)


func _cerrar_puesto_comercio(capa: CanvasLayer, fisica_previa: bool, input_previo: bool, unhandled_previo: bool) -> void:
	if is_instance_valid(_jugador):
		_jugador.set_physics_process(fisica_previa)
		_jugador.set_process_input(input_previo)
		_jugador.set_process_unhandled_input(unhandled_previo)
	if is_instance_valid(capa):
		capa.queue_free()


func abrir_tienda_admin(
	edificio_id: String,
	inventario_ui: GarliaInventory,
	world_items_admin: GarliaWorldItems,
	jugador_admin: Node
) -> void:
	if not GarliaAuth.es_admin():
		return
	if not is_instance_valid(inventario_ui) or not is_instance_valid(world_items_admin):
		Events.notification_pushed.emit("No se pudo acceder al inventario o al catálogo de objetos.")
		return
	if edificio_id in ["panaderia", "forja"]:
		if get_tree().get_first_node_in_group("modal_ui") != null:
			return
		var tienda_normal := GarliaShopUI.new()
		tienda_normal.configurar_vista_admin(edificio_id, inventario_ui.inventory_controller, world_items_admin, jugador_admin)
		get_tree().root.add_child(tienda_normal)
		return
	if edificio_id != "casa_comercio":
		Events.notification_pushed.emit("Este edificio no tiene una tienda registrada.")
		return
	if get_tree().get_first_node_in_group("npc_market_modal") != null:
		return
	var vendedor: Creature = null
	var vendedor_id := "saira"
	for personaje in WorldData.obtener_personajes_game():
		if str(personaje.get("nombre", "")).strip_edges().to_lower() == "saira":
			vendedor_id = str(personaje.get("id", "saira")).strip_edges().to_lower()
			break
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if not candidato is Creature or not is_instance_valid(candidato):
			continue
		var npc := candidato as Creature
		if npc.get_nombre_visual().strip_edges().to_lower() == "saira":
			vendedor = npc
			if not npc.get_personaje_game_id().strip_edges().is_empty():
				vendedor_id = npc.get_personaje_game_id().strip_edges().to_lower()
			break
	var capa := CanvasLayer.new()
	capa.name = "MercadoAdminCasaComercio"
	capa.layer = 46
	capa.add_to_group("npc_market_modal")
	var tienda_mercado := NPCMarketShop.new()
	tienda_mercado.configurar(vendedor, inventario_ui.inventory_controller, world_items_admin, {
		"nombre": "Casa de Comercio",
		"vendedor": "Saira",
		"vendedor_id": vendedor_id,
		"ubicacion": "casa_comercio",
		"intermediaria_nombre": "Saira"
	})
	var jugador := jugador_admin if is_instance_valid(jugador_admin) else get_tree().get_first_node_in_group("player")
	var fisica_previa := jugador.is_physics_processing() if is_instance_valid(jugador) else true
	var input_previo := jugador.is_processing_input() if is_instance_valid(jugador) else true
	var unhandled_previo := jugador.is_processing_unhandled_input() if is_instance_valid(jugador) else true
	if is_instance_valid(jugador):
		jugador.set_physics_process(false)
		jugador.set_process_input(false)
		jugador.set_process_unhandled_input(false)
	tienda_mercado.solicitar_cierre.connect(_cerrar_puesto_comercio.bind(capa, fisica_previa, input_previo, unhandled_previo))
	get_tree().root.add_child(capa)
	capa.add_child(tienda_mercado)


func _abrir_menu_servicio_edificio(tipo: String) -> void:
	# Acepta tanto el ID de entrada usado por el panel Admin como la clave
	# canónica que consume BuildingServiceUI.
	var tipo_interfaz := "consejo" if tipo.strip_edges().to_lower() == "sala_consejo" else tipo.strip_edges().to_lower()
	if tipo_interfaz in ["biblioteca", "clinica", "taberna", "escuela"]:
		return # Menús desactivados temporalmente.
	if get_tree().get_first_node_in_group("building_service_ui") != null:
		return
	var sistema := get_tree().get_first_node_in_group("interaction_system")
	if not is_instance_valid(sistema):
		Events.notification_pushed.emit("No se pudo acceder al sistema de interacción.")
		return
	var inventario := sistema.get("inventory") as InventoryController
	var world_items := sistema.get("world_items") as GarliaWorldItems
	if not is_instance_valid(inventario):
		Events.notification_pushed.emit("No se pudo acceder al inventario.")
		return
	var interfaz := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(interfaz):
		return
	interfaz.add_to_group("building_service_ui")
	if interfaz.has_signal("solicitar_destino_viaje"):
		interfaz.connect("solicitar_destino_viaje", Callable(self, "_seleccionar_destino_viaje"))
	if interfaz.has_signal("solicitar_expedicion_saltus"):
		interfaz.connect("solicitar_expedicion_saltus", Callable(self, "_iniciar_expedicion_saltus"))
	if interfaz.has_signal("solicitar_expedicion_abismo"):
		interfaz.connect("solicitar_expedicion_abismo", Callable(self, "_iniciar_expedicion_abismo"))
	if interfaz.has_signal("solicitar_exploracion_3d"):
		interfaz.connect("solicitar_exploracion_3d", Callable(self, "_iniciar_exploracion_3d"))
	get_tree().root.add_child(interfaz)
	interfaz.call("configurar", tipo_interfaz, inventario, world_items, _jugador)


func _iniciar_expedicion_abismo() -> void:
	var gestor := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(gestor) or not gestor.has_method("iniciar_expedicion_abismo"):
		push_error("Torres: no se encontró ZoneManager o no tiene iniciar_expedicion_abismo().")
		Events.notification_pushed.emit("No se encontró el gestor de zonas.")
		return

	var iniciada: bool = await gestor.call("iniciar_expedicion_abismo")
	if not iniciada:
		push_warning("Torres: ZoneManager rechazó el inicio de la expedición al Abismo.")
		Events.notification_pushed.emit("No se pudo entrar al Abismo. Revisa la consola para ver el motivo.")


func _iniciar_exploracion_3d() -> void:
	var escena_principal := get_tree().root.find_child("Main", true, false)
	var sesion := escena_principal.get_node_or_null("FirstPersonExplorationSession") if is_instance_valid(escena_principal) else null
	if not is_instance_valid(sesion) or not sesion.has_method("iniciar") or not bool(sesion.call("iniciar")):
		Events.notification_pushed.emit("No se pudo iniciar la exploración 3D.")


func _iniciar_expedicion_saltus() -> void:
	var gestor := get_tree().get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor) and gestor.has_method("iniciar_expedicion_saltus"):
		gestor.call("iniciar_expedicion_saltus")
	else:
		Events.notification_pushed.emit("No se pudo iniciar la expedición Saltus.")


func _abrir_selector_viajes_desde_servicio() -> void:
	_actualizar_selector_viajes()
	if is_instance_valid(_selector_viajes_layer):
		_selector_viajes_layer.visible = true
		_posicionar_selector_viajes()


func _agregar_estacion_edificio(padre: Node, tipo: String, texto: String, posicion: Vector2) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "EstacionEdificio_" + tipo
	objetivo.position = posicion
	objetivo.call(
		"configurar",
		texto,
		58.0,
		Callable(self, "_puede_interactuar_estacion_edificio").bind(tipo),
		Callable(self, "_interactuar_estacion_edificio").bind(tipo)
	)
	padre.add_child(objetivo)


func _puede_interactuar_estacion_edificio(_jugador_objetivo: Node, tipo: String) -> bool:
	if not _interior_activo:
		return false
	if tipo in ["pasaje_exterior", "taberna", "escuela", "biblioteca", "clinica"]:
		return false
	if tipo == "viaje_reinos":
		return _entrada_interior_id == "centro_expediciones"
	if tipo == "horno":
		return _entrada_interior_id == "forja"
	if tipo.begins_with("cuartel_"):
		return _entrada_interior_id == "cuartel"
	if tipo.begins_with("herbolario_"):
		return _entrada_interior_id == "herbolario"
	if tipo == "consejo":
		return _entrada_interior_id == "sala_consejo"
	return _entrada_interior_id == tipo


func _interactuar_estacion_edificio(_jugador_objetivo: Node, tipo: String) -> void:
	if not _puede_interactuar_estacion_edificio(_jugador_objetivo, tipo):
		return
	if tipo == "pasaje_exterior":
		_mostrar_confirmacion_pasaje_exterior()
		return
	if tipo == "viaje_reinos":
		var main := get_tree().root.find_child("Main", true, false)
		if is_instance_valid(main) and main.has_method("_abrir_menu_viaje_reinos"):
			main.call("_abrir_menu_viaje_reinos")
		return
	_abrir_menu_servicio_edificio(tipo)


func _mostrar_confirmacion_pasaje_exterior() -> void:
	if not _pasaje_exterior_habilitado():
		return
	if get_tree().get_first_node_in_group("travel_ticket_dialog") != null:
		return
	var dialogo := ConfirmationDialog.new()
	dialogo.name = "PasajeMundoExterior"
	dialogo.add_to_group("travel_ticket_dialog")
	dialogo.title = "Viaje al mundo exterior"
	dialogo.dialog_text = "Viajar cuesta 10 monedas.\nDeberás regresar antes de las 22:00; a esa hora volverás automáticamente a Torres.\n\n¿Deseas viajar?"
	dialogo.ok_button_text = "Viajar"
	dialogo.cancel_button_text = "Cancelar"
	dialogo.confirmed.connect(_al_confirmar_pasaje_exterior)
	dialogo.confirmed.connect(dialogo.queue_free)
	dialogo.canceled.connect(dialogo.queue_free)
	get_tree().root.add_child(dialogo)
	PIXEL_UI_THEME.apply(dialogo, false)
	PIXEL_UI_THEME.apply(dialogo.get_ok_button(), false)
	PIXEL_UI_THEME.apply(dialogo.get_cancel_button(), false)
	dialogo.popup_centered()


func _pasaje_exterior_habilitado() -> bool:
	return false


func _al_confirmar_pasaje_exterior() -> void:
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("iniciar_viaje_exterior"):
		Events.notification_pushed.emit("No se pudo gestionar el pasaje.")
		return
	if not GameState.modificar_dinero(-10):
		Events.notification_pushed.emit("No tienes suficientes monedas. El pasaje cuesta 10.")
		return
	var resultado: Variant = await zone_manager.call("iniciar_viaje_exterior")
	if bool(resultado):
		Events.notification_pushed.emit("Pasaje comprado por 10 monedas. Regresarás a Torres a las 22:00.")
	else:
		GameState.modificar_dinero(10)
		Events.notification_pushed.emit("No se pudo iniciar el viaje. Se devolvieron las 10 monedas.")


func _agregar_colision_muro(padre: Node, nombre: String, posicion: Vector2, tamano: Vector2) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	cuerpo.position = posicion
	var forma := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = tamano
	forma.shape = rectangulo
	cuerpo.add_child(forma)
	padre.add_child(cuerpo)




func _ocultar_placeholder(prefixes: Array) -> void:
	for child: Node in get_children():
		for prefix: String in prefixes:
			if child.name.begins_with(String(prefix)) and child is Polygon2D:
				(child as Polygon2D).visible = false
				break




## Salida peatonal al final del camino occidental de Torres.
## Separa el acceso a la expedición (portón) del regreso directo al Hogar.
func _crear_entrada_hogar_al_final_del_camino() -> void:
	var entrada := Area2D.new()
	entrada.name = "HomeRoadExit"
	entrada.position = Vector2(-1620.0, 0.0)
	entrada.collision_layer = 0
	entrada.collision_mask = 1
	var forma := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = Vector2(24.0, 112.0)
	forma.shape = rectangulo
	entrada.add_child(forma)
	entrada.body_entered.connect(_al_llegar_al_final_del_camino)
	add_child(entrada)


func _al_llegar_al_final_del_camino(body: Node2D) -> void:
	if _transicionando or _interior_activo or body == null or not body.is_in_group("player"):
		return
	var gestor_zonas := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(gestor_zonas) or not gestor_zonas.has_method("entrar_hogar"):
		push_warning("ReinoTorres: no se encontró ZoneManager para viajar al Hogar.")
		return
	_transicionando = true
	gestor_zonas.call("entrar_hogar")
	_transicionando = false


func _al_entrar_entrada_expedicion(body: Node2D) -> void:
	if _transicionando or body == null or not body.is_in_group("player"):
		return
	_actualizar_selector_viajes()
	if is_instance_valid(_selector_viajes_layer):
		_selector_viajes_layer.visible = true
		_posicionar_selector_viajes()


func _al_salir_entrada_expedicion(body: Node2D) -> void:
	if body == null or not body.is_in_group("player"):
		return
	if is_instance_valid(_selector_viajes_layer):
		_selector_viajes_layer.visible = false


func _crear_selector_viajes() -> void:
	_selector_viajes_layer = CanvasLayer.new()
	_selector_viajes_layer.name = "SelectorViajesLayer"
	_selector_viajes_layer.layer = 80
	_selector_viajes_layer.visible = false
	add_child(_selector_viajes_layer)

	# La interfaz ocupa el viewport completo y el contenedor centra el panel
	# usando su tamaño real, sin depender de offsets calculados a mano.
	_selector_viajes_root = Control.new()
	_selector_viajes_root.name = "SelectorViajesRoot"
	_selector_viajes_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selector_viajes_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selector_viajes_layer.add_child(_selector_viajes_root)

	_selector_viajes_center = CenterContainer.new()
	_selector_viajes_center.name = "SelectorViajesCenter"
	_selector_viajes_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selector_viajes_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selector_viajes_root.add_child(_selector_viajes_center)

	_selector_viajes_panel = PanelContainer.new()
	_selector_viajes_panel.name = "SelectorViajes"
	_selector_viajes_panel.custom_minimum_size = Vector2(380.0, 0.0)
	_selector_viajes_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_selector_viajes_panel.set_meta("ui_background_role", "floating")
	_selector_viajes_center.add_child(_selector_viajes_panel)

	var contenido := VBoxContainer.new()
	contenido.name = "Contenido"
	contenido.add_theme_constant_override("separation", 8)
	_selector_viajes_panel.add_child(contenido)

	var vista_general := VBoxContainer.new()
	vista_general.name = "TravelOverview"
	vista_general.add_theme_constant_override("separation", 8)
	contenido.add_child(vista_general)

	var estaciones := Label.new()
	estaciones.name = "StationsHeading"
	estaciones.text = "Estaciones"
	estaciones.add_theme_font_size_override("font_size", 12)
	vista_general.add_child(estaciones)
	_agregar_boton_destino(vista_general, "Torres", "torres")
	_agregar_boton_destino(vista_general, "Froslia", "froslia")
	_agregar_boton_destino(vista_general, "Mundo Abierto", "mundo_abierto")

	var expediciones := Label.new()
	expediciones.name = "ExpeditionsHeading"
	expediciones.text = "Expediciones"
	expediciones.add_theme_font_size_override("font_size", 12)
	vista_general.add_child(expediciones)

	var lista_dinamica := VBoxContainer.new()
	lista_dinamica.name = "DynamicDestinations"
	lista_dinamica.add_theme_constant_override("separation", 6)
	vista_general.add_child(lista_dinamica)

	var registro_heading := Label.new()
	registro_heading.name = "ExpeditionLogHeading"
	registro_heading.text = "Registro de expediciones"
	registro_heading.add_theme_font_size_override("font_size", 12)
	vista_general.add_child(registro_heading)

	var registro_expediciones := VBoxContainer.new()
	registro_expediciones.name = "ExpeditionLog"
	registro_expediciones.add_theme_constant_override("separation", 5)
	vista_general.add_child(registro_expediciones)

	var vista_detalle := VBoxContainer.new()
	vista_detalle.name = "ExpeditionDetail"
	vista_detalle.visible = false
	vista_detalle.add_theme_constant_override("separation", 8)
	contenido.add_child(vista_detalle)

	var detalle_titulo := Label.new()
	detalle_titulo.name = "Title"
	detalle_titulo.add_theme_font_size_override("font_size", 13)
	vista_detalle.add_child(detalle_titulo)

	var detalle_scroll := ScrollContainer.new()
	detalle_scroll.name = "Scroll"
	detalle_scroll.custom_minimum_size = Vector2(0.0, 300.0)
	detalle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista_detalle.add_child(detalle_scroll)

	var detalle_texto := Label.new()
	detalle_texto.name = "Text"
	detalle_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle_texto.add_theme_font_size_override("font_size", 11)
	detalle_scroll.add_child(detalle_texto)

	var volver := Button.new()
	volver.name = "BackToExpeditionLog"
	volver.text = "Volver al registro"
	volver.custom_minimum_size = Vector2(0.0, 34.0)
	volver.pressed.connect(_volver_registro_expediciones)
	vista_detalle.add_child(volver)
	PIXEL_UI_THEME.apply(volver, false)

	var barra_superior := HBoxContainer.new()
	barra_superior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_superior.alignment = BoxContainer.ALIGNMENT_END
	contenido.add_child(barra_superior)
	contenido.move_child(barra_superior, 0)
	var cerrar := Button.new()
	cerrar.name = "CloseTravelSelector"
	cerrar.text = "×"
	cerrar.custom_minimum_size = Vector2(32, 32)
	cerrar.pressed.connect(func() -> void:
		_selector_viajes_layer.visible = false
	)
	barra_superior.add_child(cerrar)
	PIXEL_UI_THEME.apply(cerrar, false)

	PIXEL_UI_THEME.apply(_selector_viajes_panel, false)
	PIXEL_UI_THEME.apply(contenido, false)


func _agregar_boton_destino(contenedor: VBoxContainer, texto: String, destino_id: String) -> void:
	var boton := Button.new()
	boton.name = "Destino_" + destino_id
	boton.text = texto
	boton.custom_minimum_size = Vector2(0.0, 38.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_seleccionar_destino_viaje.bind(destino_id))
	contenedor.add_child(boton)


func _actualizar_selector_viajes() -> void:
	if not is_instance_valid(_selector_viajes_panel):
		return
	var vista_general := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview") as Control
	var vista_detalle := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail") as Control
	if is_instance_valid(vista_general):
		vista_general.visible = true
	if is_instance_valid(vista_detalle):
		vista_detalle.visible = false
	var lista := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview/DynamicDestinations") as VBoxContainer
	if lista == null:
		return
	for hijo in lista.get_children():
		lista.remove_child(hijo)
		hijo.queue_free()

	var expediciones := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview/ExpeditionsHeading") as Label
	var hay_primera_expedicion := not _primera_expedicion_finalizada()
	if is_instance_valid(expediciones):
		expediciones.visible = hay_primera_expedicion
	lista.visible = hay_primera_expedicion
	if hay_primera_expedicion:
		_agregar_boton_destino(lista, "Primera expedición", "expedicion_bosque")

	_actualizar_registro_expediciones()


func _actualizar_registro_expediciones() -> void:
	var encabezado := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview/ExpeditionLogHeading") as Label
	var registro := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview/ExpeditionLog") as VBoxContainer
	if not is_instance_valid(encabezado) or not is_instance_valid(registro):
		return
	for hijo in registro.get_children():
		registro.remove_child(hijo)
		hijo.queue_free()

	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("obtener_resumen_expedicion"):
		encabezado.visible = false
		registro.visible = false
		return

	var hay_registros := false
	for destino in ["bosque", "saltus", "abismo", "mar"]:
		var resumen_variant: Variant = zone_manager.call("obtener_resumen_expedicion", destino)
		if not resumen_variant is Dictionary:
			continue
		var resumen := resumen_variant as Dictionary
		if resumen.is_empty():
			continue
		_agregar_registro_expedicion(registro, destino, resumen)
		hay_registros = true

	encabezado.visible = hay_registros
	registro.visible = hay_registros


func _agregar_registro_expedicion(contenedor: VBoxContainer, destino: String, resumen: Dictionary) -> void:
	var nombre := nombre_destino_expedicion(destino)
	var estado := _texto_estado_expedicion(str(resumen.get("estado_ciclo", "")))
	var boton := Button.new()
	boton.name = "ExpeditionRecord_" + destino
	boton.text = "%s · %s  ›" % [nombre, estado]
	boton.custom_minimum_size = Vector2(0.0, 34.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_mostrar_detalle_expedicion.bind(destino, resumen.duplicate(true)))
	contenedor.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _mostrar_detalle_expedicion(destino: String, resumen: Dictionary) -> void:
	var vista_general := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview") as Control
	var vista_detalle := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail") as Control
	var titulo := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail/Title") as Label
	var texto := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail/Scroll/Text") as Label
	if not is_instance_valid(vista_general) or not is_instance_valid(vista_detalle):
		return
	if not is_instance_valid(titulo) or not is_instance_valid(texto):
		return
	titulo.text = nombre_destino_expedicion(destino)
	texto.text = formatear_detalle_expedicion(destino, resumen)
	vista_general.visible = false
	vista_detalle.visible = true
	_posicionar_selector_viajes()


func _volver_registro_expediciones() -> void:
	var vista_general := _selector_viajes_panel.get_node_or_null("Contenido/TravelOverview") as Control
	var vista_detalle := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail") as Control
	if is_instance_valid(vista_general):
		vista_general.visible = true
	if is_instance_valid(vista_detalle):
		vista_detalle.visible = false
	_posicionar_selector_viajes()


static func nombre_destino_expedicion(destino: String) -> String:
	match destino:
		"bosque": return "Bosque"
		"saltus": return "Saltus"
		"abismo": return "Abismo"
		"mar": return "Marino"
	return "Expedición"


static func _texto_estado_expedicion(estado: String) -> String:
	match estado:
		"pausada": return "En pausa"
		"completada": return "Completada"
	return "En curso"


static func formatear_detalle_expedicion(destino: String, resumen: Dictionary) -> String:
	var lineas: Array[String] = []
	lineas.append("Estado: " + _texto_estado_expedicion(str(resumen.get("estado_ciclo", ""))))

	var fecha_inicio := int(resumen.get("fecha_inicio_unix", 0))
	if fecha_inicio > 0:
		var fecha := Time.get_datetime_dict_from_unix_time(fecha_inicio)
		lineas.append("Inicio: %02d/%02d/%04d" % [
			int(fecha.get("day", 0)),
			int(fecha.get("month", 0)),
			int(fecha.get("year", 0))
		])
	lineas.append("Reanudaciones: %d" % int(resumen.get("cantidad_reanudaciones", 0)))

	var objetivo := str(resumen.get("objetivo_id", "")).strip_edges()
	if not objetivo.is_empty():
		lineas.append("Objetivo: " + objetivo)

	var carga_variant: Variant = resumen.get("carga_preparada", [])
	var carga: Array = carga_variant as Array if carga_variant is Array else []
	if not carga.is_empty():
		var elementos_carga: Array[String] = []
		for entrada_variant in carga:
			if not entrada_variant is Dictionary:
				continue
			var entrada := entrada_variant as Dictionary
			var item_id := str(entrada.get("item_id", "")).strip_edges()
			if item_id.is_empty():
				continue
			elementos_carga.append("%s ×%d" % [item_id, int(entrada.get("cantidad", 0))])
		if not elementos_carga.is_empty():
			lineas.append("Carga: " + ", ".join(elementos_carga))

	var hitos_variant: Variant = resumen.get("hitos", [])
	var hitos: Array = hitos_variant as Array if hitos_variant is Array else []
	if not hitos.is_empty():
		lineas.append("Hitos registrados: %d" % hitos.size())
	var hallazgos_variant: Variant = resumen.get("hallazgos", [])
	var hallazgos: Array = hallazgos_variant as Array if hallazgos_variant is Array else []
	if not hallazgos.is_empty():
		lineas.append("Hallazgos: %d" % hallazgos.size())

	var datos_variant: Variant = resumen.get("datos_ruta", {})
	var datos: Dictionary = datos_variant as Dictionary if datos_variant is Dictionary else {}
	match destino:
		"bosque":
			var ruta_variant: Variant = resumen.get("ruta", {})
			var ruta: Dictionary = ruta_variant as Dictionary if ruta_variant is Dictionary else {}
			if ruta.has("completada"):
				lineas.append("Ruta principal: %s" % ("completada" if bool(ruta.get("completada", false)) else "en progreso"))
			var coleccionables_variant: Variant = resumen.get("coleccionables", {})
			var coleccionables: Dictionary = coleccionables_variant as Dictionary if coleccionables_variant is Dictionary else {}
			var requeridos_variant: Variant = coleccionables.get("requeridos", [])
			var recogidos_variant: Variant = coleccionables.get("recogidos", [])
			var requeridos: Array = requeridos_variant as Array if requeridos_variant is Array else []
			var recogidos: Array = recogidos_variant as Array if recogidos_variant is Array else []
			if not requeridos.is_empty():
				lineas.append("Coleccionables: %d/%d" % [recogidos.size(), requeridos.size()])
		"saltus":
			var checkpoint_variant: Variant = datos.get("checkpoint_posicion", {})
			if checkpoint_variant is Dictionary and not (checkpoint_variant as Dictionary).is_empty():
				lineas.append("Punto de control registrado")
			lineas.append("Impulso aéreo: %s" % ("obtenido" if bool(datos.get("impulso_aereo", false)) else "no obtenido"))
		"abismo":
			var sala_actual := str(datos.get("sala_actual", "")).strip_edges()
			if not sala_actual.is_empty():
				lineas.append("Sala actual: " + sala_actual)
			var visitadas_variant: Variant = datos.get("salas_visitadas", [])
			var visitadas: Array = visitadas_variant as Array if visitadas_variant is Array else []
			lineas.append("Salas visitadas: %d" % visitadas.size())
			var total_salas := int(datos.get("salas_totales", 0))
			if total_salas > 0:
				lineas.append("Salas resueltas: %d/%d" % [int(datos.get("salas_resueltas", 0)), total_salas])
			lineas.append("Fragmentos: %d" % int(datos.get("fragmentos", 0)))
			var mejoras_variant: Variant = datos.get("mejoras", [])
			var mejoras: Array = mejoras_variant as Array if mejoras_variant is Array else []
			if not mejoras.is_empty():
				var nombres_mejoras: Array[String] = []
				var nombres_por_id := {
					"manto": "Manto", "eco": "Eco", "fortuna": "Fortuna",
					"brasa": "Brasa", "reserva": "Reserva", "vigor": "Vigor"
				}
				for mejora_variant in mejoras:
					var mejora_id := str(mejora_variant)
					nombres_mejoras.append(str(nombres_por_id.get(mejora_id, mejora_id)))
				lineas.append("Mejoras: " + ", ".join(nombres_mejoras))

	if lineas.size() == 2 and hitos.is_empty() and hallazgos.is_empty():
		lineas.append("Sin progreso adicional registrado.")
	return "\n".join(lineas)


func _primera_expedicion_finalizada() -> bool:
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("_primera_expedicion_finalizada"):
		return false
	return bool(zone_manager.call("_primera_expedicion_finalizada"))

func _seleccionar_destino_viaje(destino_id: String) -> void:
	if _transicionando:
		return
	_transicionando = destino_id != "torres"
	if is_instance_valid(_selector_viajes_layer):
		_selector_viajes_layer.visible = false
	destino_viaje_solicitado.emit(destino_id)


func _posicionar_selector_viajes() -> void:
	if not is_instance_valid(_selector_viajes_center):
		return
	_selector_viajes_center.queue_sort()
	_selector_viajes_panel.reset_size()