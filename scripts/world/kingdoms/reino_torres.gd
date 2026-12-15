extends Node2D

signal salida_solicitada
signal destino_viaje_solicitado(destino_id: String)

const TORRES_ART_ROOT := "res://assets/art/kingdom/torres"
const TORRES_PIXEL_ART := preload("res://scripts/world/kingdoms/torres_pixel_art.gd")
const NPC_SCHEDULE_SYSTEM_SCRIPT = preload("res://scripts/world/npc/npc_schedule_system.gd")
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
const POSADA_FURNITURE_CATALOG = preload("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
const RESEARCH_LAB_UI_SCENE: PackedScene = preload("res://scenes/ui/research_lab/research_lab.tscn")
const ROYAL_ARCHIVE_UI_SCRIPT: Script = preload("res://scripts/ui/services/royal_archive.gd")
const BUILDING_SERVICE_UI_SCRIPT: Script = preload("res://scripts/ui/services/building_service_ui.gd")
const TAMANO_PIXEL_MUNDO := 8.0
const TORRES_TILEMAP_LAYOUT = preload("res://scripts/world/kingdoms/torres_tilemap_layout.gd")
const BUILDING_INTERIOR_STYLE_SCRIPT: Script = preload("res://scripts/world/interiors/building_interior_style.gd")
const TORRES_VIVERO_BUILDER: Script = preload("res://scripts/world/kingdoms/torres_vivero_builder.gd")
const POSICIONES_NPC_CASTILLO_INTERIOR: Array[Vector2] = [
	Vector2(-210.0, -140.0), Vector2(-150.0, -140.0),
	Vector2(-90.0, -140.0), Vector2(90.0, -140.0),
	Vector2(150.0, -140.0), Vector2(210.0, -140.0),
	Vector2(-225.0, -70.0), Vector2(-165.0, -70.0),
	Vector2(165.0, -70.0), Vector2(225.0, -70.0),
	Vector2(-225.0, 5.0), Vector2(-165.0, 5.0),
	Vector2(165.0, 5.0), Vector2(225.0, 5.0),
	Vector2(-225.0, 80.0), Vector2(-165.0, 80.0),
	Vector2(165.0, 80.0), Vector2(225.0, 80.0),
	Vector2(-180.0, 135.0), Vector2(-120.0, 135.0),
	Vector2(120.0, 135.0), Vector2(180.0, 135.0)
]
const POSICIONES_NPC_INTERIOR: Array[Vector2] = [
	Vector2(-90.0, 20.0), Vector2(85.0, 20.0),
	Vector2(-10.0, -5.0), Vector2(135.0, 70.0)
]

# Dimensión base. Los edificios grandes usan perfiles ampliados en _obtener_dimensiones_interior().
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
var _posicion_exterior: Vector2 = Vector2.ZERO
var _visibilidad_exterior: Dictionary = {}
var _visibilidad_npcs_exterior: Dictionary = {}
var _contenedor_npcs_exterior: Node = null
var _estados_colision_exterior: Dictionary = {}
var _capa_interior: Node2D
var _objetivos_entrada: Array[Node2D] = []
var _terreno_dual_listo: bool = false
var _atmosfera_mundo: Node = null
var _luces_faroles: Array[PointLight2D] = []
var _brillos_faroles: Array[Sprite2D] = []
var _capa_brillos_faroles: CanvasLayer = null
var _textura_luz_farol: GradientTexture2D = null
var _ventanas_hogares: Array[Sprite2D] = []
var _luces_hogares_exterior: Dictionary = {}
var _brillos_hogares_exterior: Dictionary = {}
var _charcos_torres: Array[Polygon2D] = []
var _brillos_charcos_torres: Array[Polygon2D] = []
var _sistema_clima_torres: Node = null
var _nivel_charcos_torres: float = 0.0
var _tiempo_ambiente_torres: float = 0.0
var _menu_posada_layer: CanvasLayer = null
var _menu_posada_panel: PanelContainer = null
var _menu_posada_contenido: VBoxContainer = null
var _menu_posada_estado: Label = null
var _menu_posada_vista := "principal"
var _posada_mueble_seleccionado := "mesa"
var _posada_editor_layer: CanvasLayer = null
var _posada_editor_boton: Button = null
var _posada_editor_panel: PanelContainer = null
var _posada_editor_lista: VBoxContainer = null
var _posada_editor_activo := false
var _posada_editor_mueble: Sprite2D = null
var _posada_editor_arrastrando := false
var _posada_editor_posicion_original := Vector2.ZERO
var _posada_editor_offset_cursor := Vector2.ZERO
var _posada_editor_z_original := 0
var _posada_editor_camera: Camera2D = null
var _posada_editor_camera_pos_original := Vector2.ZERO
var _posada_editor_zoom_original := Vector2.ONE
var _posada_editor_fisica_original := true
var _posada_editor_input_original := true
var _posada_editor_unhandled_original := true
var _atmosfera_posada: WorldAtmosphere = null
const POSADA_COSTE_HABITACION := 100
const POSADA_MAX_NIVEL_AMPLIACION := 2
const POSADA_COSTES_AMPLIACION: Array[int] = [250, 500]
const POSADA_ALTO_EXTRA_POR_NIVEL := 80.0
const POSADA_FLAG := "posada_estado"
# Precios iniciales de la tienda; se mantienen centralizados para poder ajustar la economía.
const POSADA_CATALOGO_MUEBLES: Array[Dictionary] = [
	{"id": "mesa", "nombre": "Mesa", "precio": 35},
	{"id": "silla", "nombre": "Silla", "precio": 20},
	{"id": "armario", "nombre": "Armario", "precio": 60},
	{"id": "cofre", "nombre": "Cofre", "precio": 100},
	{"id": "escritorio", "nombre": "Escritorio", "precio": 80},
	{"id": POSADA_FURNITURE_CATALOG.COCINA_ID, "nombre": POSADA_FURNITURE_CATALOG.COCINA_NOMBRE, "precio": POSADA_FURNITURE_CATALOG.COCINA_PRECIO}
]
const POSADA_SEPARACION_MUEBLES := 4.0
const POSADA_MARGEN_PARED := 12.0
const POSADA_PASO_COLOCACION := 24.0

# La cámara se limita a la habitación activa y recupera exactamente sus límites
# anteriores al salir, sin alterar el encuadre del exterior de Torres.
var _camara_interior: Camera2D = null
var _selector_viajes_layer: CanvasLayer
var _selector_viajes_root: Control
var _selector_viajes_center: CenterContainer
var _selector_viajes_panel: PanelContainer
var _limites_camara_anteriores: Dictionary = {}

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
	_salir_modo_edicion_posada()
	# La interfaz de la posada vive en SceneTree.root, fuera de esta escena.
	# Ocultarla y liberarla evita conservar botones con Callables a este nodo.
	_cerrar_menu_posada()
	if is_instance_valid(_menu_posada_layer):
		_menu_posada_layer.queue_free()
	_menu_posada_layer = null
	_menu_posada_panel = null
	_menu_posada_contenido = null
	_menu_posada_estado = null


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
	call_deferred("_conectar_calendario_posada")
	_capa_interior = Node2D.new()
	_capa_interior.name = "InteriorActivo"
	_capa_interior.visible = false
	add_child(_capa_interior)
	_validar_edificios_en_escena()
	_crear_objetivos_entrada()
	# Los edificios y sus entradas ya están definidos en la escena y no se
	# reconstruyen ni recolocan durante el inicio de la zona.
	_texturizar_mapa_pixelart()
	_cargar_arboles_pixelart()
	_cargar_puestos_pixelart()
	_crear_sistema_occlusion_sprites()
	_registrar_pozos_agua()
	_crear_luces_faroles()
	_crear_ventanas_hogares()
	_crear_charcos_torres()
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


func _registrar_sprite_en_occlusion(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	for sistema in get_tree().get_nodes_in_group("world_sprite_occlusion_manager"):
		if is_instance_valid(sistema) and sistema.has_method("registrar_sprite"):
			sistema.call("registrar_sprite", sprite)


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
	_actualizar_luces_faroles()
	_actualizar_ambiente_torres(_delta)
	# Mientras el diálogo de viaje está abierto, ocultamos el aviso contextual
	# para que no quede superpuesto el botón «Solicitar».
	if get_tree().get_first_node_in_group("travel_ticket_dialog") != null:
		var hud := get_tree().get_first_node_in_group("hud")
		if is_instance_valid(hud) and hud.has_method("ocultar_interaccion"):
			hud.call("ocultar_interaccion")
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	_actualizar_viento_vegetacion()
	if not is_instance_valid(_jugador) or not _interior_activo:
		return
	if _posada_editor_activo:
		_actualizar_vista_editor_posada()
		return
	var posicion_local := to_local(_jugador.global_position)
	if _entrada_interior_id == "posada" and is_instance_valid(_posada_editor_boton):
		var cuarto_posada := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
		if is_instance_valid(cuarto_posada):
			var jugador_en_cuarto := cuarto_posada.to_local(_jugador.global_position)
			_posada_editor_boton.visible = _obtener_limites_habitacion_posada().has_point(jugador_en_cuarto)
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


func _actualizar_viento_vegetacion() -> void:
	var material_viento := VEGETACION_VIENTO_MATERIAL as ShaderMaterial
	if not is_instance_valid(material_viento):
		return
	if not is_instance_valid(_jugador):
		material_viento.set_shader_parameter("player_world_position", Vector2(-100000.0, -100000.0))
		material_viento.set_shader_parameter("player_velocity", Vector2.ZERO)
		return
	var velocidad := Vector2.ZERO
	if _jugador is CharacterBody2D:
		velocidad = (_jugador as CharacterBody2D).velocity
	material_viento.set_shader_parameter("player_world_position", _jugador.global_position)
	material_viento.set_shader_parameter("player_velocity", velocidad)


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

	print(
		"ReinoTorres: datos de terreno válidos: %d celdas distribuidas en %d posiciones únicas."
		% [celdas_totales, posiciones_unicas.size()]
	)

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
	print(
		"ReinoTorres: terreno TileMapDual de escena reconstruido y visible (%d celdas en %d posiciones)."
		% [celdas_totales, posiciones_unicas.size()]
	)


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
	print("ReinoTorres: muralla procedural de montaña creada con TileMapDual.")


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
func _crear_ventanas_hogares() -> void:
	if _textura_luz_farol == null or not is_instance_valid(_capa_brillos_faroles):
		return
	var imagen := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	var marco := Color("#563b2a")
	var luz_ventana := Color("#ffd58a")
	for y in range(5):
		for x in range(5):
			if x == 0 or x == 4 or y == 0 or y == 4:
				imagen.set_pixel(x, y, marco)
			else:
				imagen.set_pixel(x, y, luz_ventana)
	var textura_ventana := ImageTexture.create_from_image(imagen)

	for hogar_id_variant in SPRITES_HOGARES:
		var hogar_id := str(hogar_id_variant)
		var nombre_casa := str(SPRITES_HOGARES[hogar_id_variant])
		var casa := find_child(nombre_casa, true, false) as Sprite2D
		if not is_instance_valid(casa):
			push_warning("ReinoTorres: no se encontró la vivienda para iluminar: " + nombre_casa)
			continue

		for posicion_ventana: Vector2 in [Vector2(-10.0, -5.0), Vector2(10.0, -5.0)]:
			var ventana := Sprite2D.new()
			ventana.name = "VentanaIluminada"
			ventana.texture = textura_ventana
			ventana.position = posicion_ventana
			ventana.z_index = 1
			ventana.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ventana.visible = false
			ventana.set_meta("hogar_id", hogar_id)
			casa.add_child(ventana)
			_ventanas_hogares.append(ventana)

		var luz_exterior := PointLight2D.new()
		luz_exterior.name = "LuzHogarExterior"
		luz_exterior.add_to_group("world_shadow_lights")
		luz_exterior.position = Vector2(0.0, -7.0)
		luz_exterior.texture = _textura_luz_farol
		luz_exterior.texture_scale = 1.8
		luz_exterior.color = Color("#ffd9a6")
		luz_exterior.energy = 0.58
		luz_exterior.range_item_cull_mask = 1
		luz_exterior.blend_mode = Light2D.BLEND_MODE_ADD
		luz_exterior.shadow_enabled = false
		luz_exterior.enabled = false
		casa.add_child(luz_exterior)
		_luces_hogares_exterior[hogar_id] = luz_exterior

		# El brillo visual permanece fuera de CanvasModulate, igual que el de
		# los postes, mientras PointLight2D ilumina el terreno alrededor.
		var brillo := Sprite2D.new()
		brillo.name = "BrilloHogar_" + hogar_id
		brillo.texture = _textura_luz_farol
		brillo.position = casa.to_global(Vector2(0.0, -7.0))
		brillo.scale = Vector2(0.48, 0.48)
		brillo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		brillo.visible = false
		var material_brillo := CanvasItemMaterial.new()
		material_brillo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		brillo.material = material_brillo
		_capa_brillos_faroles.add_child(brillo)
		_brillos_hogares_exterior[hogar_id] = brillo


func _obtener_hogares_ocupados() -> Dictionary:
	var ocupados: Dictionary = {}
	for npc in get_tree().get_nodes_in_group("torres_game_npc"):
		if not is_instance_valid(npc) or not npc is Creature:
			continue
		if not npc.is_alive or npc.get_meta("rutina_en_edificio", false) != true:
			continue
		var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
		if SPRITES_HOGARES.has(edificio_id):
			ocupados[edificio_id] = true
	return ocupados


func _obtener_intensidad_luz_hogares() -> float:
	if not is_instance_valid(_atmosfera_mundo):
		_atmosfera_mundo = get_tree().root.find_child("WorldAtmosphere", true, false)
	if not is_instance_valid(_atmosfera_mundo) or not _atmosfera_mundo.has_method("obtener_tiempo"):
		return _obtener_intensidad_desde_modulacion()
	var tiempo: Dictionary = _atmosfera_mundo.call("obtener_tiempo")
	if not bool(tiempo.get("calendario_cargado", false)):
		return _obtener_intensidad_desde_modulacion()
	var horas_por_dia := maxf(float(tiempo.get("horas_por_dia", 24.0)), 1.0)
	var hora_normalizada := fposmod(float(tiempo.get("hora_del_dia", 0.0)) / horas_por_dia, 1.0)
	if hora_normalizada >= 0.82 or hora_normalizada < 0.20:
		return 1.0
	if hora_normalizada >= 0.72:
		return _suavizar_luz((hora_normalizada - 0.72) / 0.10)
	if hora_normalizada < 0.30:
		return 1.0 - _suavizar_luz((hora_normalizada - 0.20) / 0.10)
	return 0.0


func _actualizar_ventanas_hogares() -> void:
	if _ventanas_hogares.is_empty() and _luces_hogares_exterior.is_empty():
		return
	var intensidad := _obtener_intensidad_luz_hogares()
	var hogares_ocupados := _obtener_hogares_ocupados()
	var mostrar_exterior := intensidad > 0.02 and not _interior_activo

	for ventana in _ventanas_hogares:
		if not is_instance_valid(ventana):
			continue
		var hogar_id := str(ventana.get_meta("hogar_id", ""))
		var ocupado := bool(hogares_ocupados.get(hogar_id, false))
		ventana.visible = mostrar_exterior and ocupado
		ventana.modulate = Color(1.0, 0.91, 0.72, intensidad)

	for hogar_id_variant in _luces_hogares_exterior:
		var hogar_id := str(hogar_id_variant)
		var ocupado := bool(hogares_ocupados.get(hogar_id, false))
		var luz_exterior := _luces_hogares_exterior[hogar_id_variant] as PointLight2D
		if is_instance_valid(luz_exterior):
			luz_exterior.enabled = mostrar_exterior and ocupado
			luz_exterior.energy = 0.58 * intensidad
		var brillo := _brillos_hogares_exterior.get(hogar_id_variant) as Sprite2D
		if is_instance_valid(brillo):
			brillo.visible = mostrar_exterior and ocupado
			brillo.modulate = Color(1.0, 0.86, 0.68, intensidad * 0.55)

	# El interior usa una luz real sólo si hay un habitante en esa vivienda.
	if _interior_activo and SPRITES_HOGARES.has(_entrada_interior_id):
		var cuarto := _capa_interior.get_node_or_null("Habitacion_" + _entrada_interior_id)
		if is_instance_valid(cuarto):
			var luz_interior := cuarto.get_node_or_null("LuzInteriorHogar") as PointLight2D
			if is_instance_valid(luz_interior):
				var ocupado := bool(hogares_ocupados.get(_entrada_interior_id, false))
				luz_interior.enabled = intensidad > 0.02 and ocupado
				luz_interior.energy = 0.62 * intensidad


## Los charcos se forman lentamente con la lluvia y desaparecen después,
## dejando reflejos discretos sobre los caminos y sus bordes.
func _crear_charcos_torres() -> void:
	var ubicaciones: Array[Dictionary] = [
		{"pos": Vector2(-300.0, 86.0), "rx": 17.0, "ry": 5.0},
		{"pos": Vector2(-238.0, 188.0), "rx": 13.0, "ry": 4.0},
		{"pos": Vector2(242.0, 182.0), "rx": 18.0, "ry": 5.0},
		{"pos": Vector2(326.0, 82.0), "rx": 14.0, "ry": 4.0},
		{"pos": Vector2(-520.0, -86.0), "rx": 16.0, "ry": 5.0},
		{"pos": Vector2(520.0, -86.0), "rx": 15.0, "ry": 4.0},
		{"pos": Vector2(-520.0, 390.0), "rx": 18.0, "ry": 5.0},
		{"pos": Vector2(520.0, 390.0), "rx": 16.0, "ry": 5.0}
	]
	for indice in range(ubicaciones.size()):
		var ubicacion: Dictionary = ubicaciones[indice]
		var radio_x := float(ubicacion.get("rx", 14.0))
		var radio_y := float(ubicacion.get("ry", 4.0))
		var charco := Polygon2D.new()
		charco.name = "CharcoLluvia_%02d" % indice
		var posicion_charco: Vector2 = ubicacion.get("pos", Vector2.ZERO)
		charco.position = posicion_charco
		charco.polygon = _crear_poligono_elipse(radio_x, radio_y)
		charco.color = Color("#58798a")
		charco.z_index = -5
		charco.z_as_relative = false
		charco.modulate.a = 0.0
		add_child(charco)
		_charcos_torres.append(charco)

		var brillo := Polygon2D.new()
		brillo.name = "ReflejoCharco_%02d" % indice
		brillo.position = charco.position + Vector2(-radio_x * 0.22, -0.8)
		brillo.polygon = _crear_poligono_elipse(radio_x * 0.42, maxf(radio_y * 0.20, 1.0))
		brillo.color = Color("#c5d9df")
		brillo.z_index = -4
		brillo.z_as_relative = false
		brillo.modulate.a = 0.0
		add_child(brillo)
		_brillos_charcos_torres.append(brillo)


func _crear_poligono_elipse(radio_x: float, radio_y: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for indice in range(12):
		var angulo := TAU * float(indice) / 12.0
		puntos.append(Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y))
	return puntos


func _actualizar_ambiente_torres(delta: float) -> void:
	_tiempo_ambiente_torres += delta
	if _tiempo_ambiente_torres < 0.20:
		return
	var paso := _tiempo_ambiente_torres
	_tiempo_ambiente_torres = 0.0
	_actualizar_ventanas_hogares()
	if _charcos_torres.is_empty():
		return
	if not is_instance_valid(_sistema_clima_torres):
		_sistema_clima_torres = get_tree().root.find_child("ClimateSystem", true, false)
	var precipitacion := 0.0
	if is_instance_valid(_sistema_clima_torres) and _sistema_clima_torres.has_method("obtener_estado"):
		var estado: Dictionary = _sistema_clima_torres.call("obtener_estado")
		var clima_variant: Variant = estado.get("clima", {})
		if clima_variant is Dictionary:
			precipitacion = clampf(float((clima_variant as Dictionary).get("precipitacion", 0.0)), 0.0, 1.0)
	if precipitacion > 0.02:
		_nivel_charcos_torres = move_toward(_nivel_charcos_torres, precipitacion, paso * 0.22)
	else:
		_nivel_charcos_torres = move_toward(_nivel_charcos_torres, 0.0, paso * 0.018)
	for indice in range(_charcos_torres.size()):
		var charco := _charcos_torres[indice]
		if is_instance_valid(charco):
			charco.modulate.a = _nivel_charcos_torres * 0.78
		if indice < _brillos_charcos_torres.size():
			var brillo := _brillos_charcos_torres[indice]
			if is_instance_valid(brillo):
				brillo.modulate.a = _nivel_charcos_torres * 0.48



func _crear_luces_faroles() -> void:
	# Los dos postes originales se conservan y se añaden otros a intervalos
	# regulares sobre el camino principal de Torres.
	# La luz 2D ilumina el suelo; el brillo tenue queda sobre una CanvasLayer
	# para que CanvasModulate no lo apague.
	var gradiente: Gradient = Gradient.new()
	gradiente.set_color(0, Color(1.0, 0.76, 0.43, 0.34))
	gradiente.set_color(1, Color(1.0, 0.48, 0.12, 0.0))
	gradiente.add_point(0.28, Color(1.0, 0.68, 0.34, 0.22))
	gradiente.add_point(0.62, Color(1.0, 0.55, 0.22, 0.07))
	gradiente.add_point(0.84, Color(1.0, 0.48, 0.12, 0.015))

	_textura_luz_farol = GradientTexture2D.new()
	_textura_luz_farol.gradient = gradiente
	_textura_luz_farol.width = 256
	_textura_luz_farol.height = 256
	_textura_luz_farol.fill = GradientTexture2D.FILL_RADIAL
	_textura_luz_farol.fill_from = Vector2(0.5, 0.5)
	_textura_luz_farol.fill_to = Vector2(0.5, 0.0)

	_capa_brillos_faroles = CanvasLayer.new()
	_capa_brillos_faroles.name = "CapaBrillosFaroles"
	_capa_brillos_faroles.layer = 1
	_capa_brillos_faroles.follow_viewport_enabled = true
	add_child(_capa_brillos_faroles)

	# Los postes siguen las calles longitudinales de los barrios y los accesos
	# norte/sur del centro; quedan sobre caminos y no en los extremos del mapa.
	var faroles: Array[Dictionary] = [
		{"nombre": "OesteNorte", "nodo": "Sprite_poste_oeste"},
		{"nombre": "OesteCentroNorte", "nodo": "Sprite_poste_OesteCentroNorte"},
		{"nombre": "OesteCentro", "nodo": "Sprite_poste_OesteCentro"},
		{"nombre": "OesteCentroSur", "nodo": "Sprite_poste_OesteCentroSur"},
		{"nombre": "OesteSur", "nodo": "Sprite_poste_OesteSur"},
		{"nombre": "EsteNorte", "nodo": "Sprite_poste_este"},
		{"nombre": "EsteCentroNorte", "nodo": "Sprite_poste_EsteCentroNorte"},
		{"nombre": "EsteCentro", "nodo": "Sprite_poste_EsteCentro"},
		{"nombre": "EsteCentroSur", "nodo": "Sprite_poste_EsteCentroSur"},
		{"nombre": "EsteSur", "nodo": "Sprite_poste_EsteSur"},
		{"nombre": "AccesoNorte", "nodo": "Sprite_poste_AccesoNorte"},
		{"nombre": "AccesoSur", "nodo": "Sprite_poste_AccesoSur"}
	]

	for farol_datos: Dictionary in faroles:
		var farol := find_child(str(farol_datos["nodo"]), true, false) as Sprite2D
		if not is_instance_valid(farol):
			push_warning("ReinoTorres: falta el poste editable en la escena: " + str(farol_datos["nodo"]))
			continue
		farol.add_to_group("world_sprite_occluders")
		_registrar_sprite_en_occlusion(farol)
		var posicion_global := farol.to_global(Vector2(0.0, -8.0))

		var nombre_farol := str(farol_datos["nombre"])
		var posicion_local: Vector2 = to_local(posicion_global)
		var luz: PointLight2D = PointLight2D.new()
		luz.name = "LuzFarol" + nombre_farol
		luz.add_to_group("world_shadow_lights")
		luz.position = posicion_local
		luz.texture = _textura_luz_farol
		luz.texture_scale = 2.8
		luz.color = Color("#ffd9a6")
		luz.energy = 0.72
		luz.range_item_cull_mask = 1
		luz.blend_mode = Light2D.BLEND_MODE_ADD
		luz.shadow_enabled = false
		luz.enabled = false
		add_child(luz)
		_luces_faroles.append(luz)

		var brillo: Sprite2D = Sprite2D.new()
		brillo.name = "Brillo" + nombre_farol
		brillo.texture = _textura_luz_farol
		brillo.position = posicion_global
		brillo.scale = Vector2(0.9, 0.9)
		brillo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		brillo.visible = false
		var material_brillo: CanvasItemMaterial = CanvasItemMaterial.new()
		material_brillo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		brillo.material = material_brillo
		_capa_brillos_faroles.add_child(brillo)
		_brillos_faroles.append(brillo)

	print("ReinoTorres: %d postes con iluminación tenue preparados." % _luces_faroles.size())
	_actualizar_luces_faroles()


func _actualizar_luces_faroles() -> void:
	if _luces_faroles.is_empty() and _brillos_faroles.is_empty():
		return

	# WorldAtmosphere pertenece a la escena principal, no a la zona.
	# Buscar desde SceneTree.root evita depender de cuál sea current_scene.
	if not is_instance_valid(_atmosfera_mundo):
		_atmosfera_mundo = get_tree().root.find_child("WorldAtmosphere", true, false)

	var intensidad := 0.0
	if is_instance_valid(_atmosfera_mundo) and _atmosfera_mundo.has_method("obtener_tiempo"):
		var tiempo: Dictionary = _atmosfera_mundo.call("obtener_tiempo")
		if bool(tiempo.get("calendario_cargado", false)):
			var horas_por_dia := maxf(float(tiempo.get("horas_por_dia", 24.0)), 1.0)
			var hora_normalizada := fposmod(
				float(tiempo.get("hora_del_dia", 0.0)) / horas_por_dia,
				1.0
			)
			# Encendido progresivo al atardecer y apagado gradual al amanecer.
			if hora_normalizada >= 0.82 or hora_normalizada < 0.20:
				intensidad = 1.0
			elif hora_normalizada >= 0.72:
				intensidad = _suavizar_luz(clampf((hora_normalizada - 0.72) / 0.10, 0.0, 1.0))
			elif hora_normalizada < 0.30:
				intensidad = 1.0 - _suavizar_luz(clampf((hora_normalizada - 0.20) / 0.10, 0.0, 1.0))
		else:
			intensidad = _obtener_intensidad_desde_modulacion()
	else:
		intensidad = _obtener_intensidad_desde_modulacion()

	# Los faroles pertenecen al exterior. Su CanvasLayer no se oculta junto
	# con los CanvasItem hijos de la zona al entrar a una habitación.
	var mostrar_faroles := intensidad > 0.01 and not _interior_activo
	if is_instance_valid(_capa_brillos_faroles):
		_capa_brillos_faroles.visible = not _interior_activo

	for luz: PointLight2D in _luces_faroles:
		if is_instance_valid(luz):
			luz.enabled = mostrar_faroles
			luz.energy = 0.72 * intensidad

	for brillo: Sprite2D in _brillos_faroles:
		if is_instance_valid(brillo):
			brillo.visible = mostrar_faroles
			brillo.modulate = Color(1.0, 0.86, 0.68, intensidad * 0.55)


func _obtener_intensidad_desde_modulacion() -> float:
	# Respaldo para escenas donde el calendario todavía no esté disponible:
	# el color de CanvasModulate ya refleja si el mundo está de día o de noche.
	var modulacion := get_tree().root.find_child("DayNightModulation", true, false) as CanvasModulate
	if not is_instance_valid(modulacion):
		return 0.0
	var color := modulacion.color
	var luminancia := color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
	return _suavizar_luz(1.0 - clampf((luminancia - 0.08) / 0.62, 0.0, 1.0))


func _suavizar_luz(valor: float) -> float:
	var t := clampf(valor, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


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
	if _interior_activo:
		return _posicion_exterior
	if is_instance_valid(_jugador):
		return _jugador.global_position
	return Vector2.ZERO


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
			call_deferred("_mostrar_menu_posada", "principal")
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


func _entrar_al_interior(entrada: Dictionary) -> void:
	if _interior_activo or not is_instance_valid(_jugador):
		return
	_ocultar_npcs_exteriores(get_tree().get_nodes_in_group("torres_game_npc"))
	_posicion_exterior = _jugador.global_position
	_entrada_interior_id = str(entrada.get("id", ""))
	_visibilidad_exterior.clear()
	_estados_colision_exterior.clear()
	for child: Node in get_children():
		if child == _capa_interior:
			continue
		if child is CanvasItem:
			_visibilidad_exterior[child.get_instance_id()] = (child as CanvasItem).visible
			(child as CanvasItem).visible = false
	_guardar_y_desactivar_colisiones(self)
	_capa_interior.visible = true
	_capa_interior.process_mode = Node.PROCESS_MODE_INHERIT
	_construir_habitacion(entrada)
	if _entrada_interior_id == "posada":
		_crear_control_editor_posada()
	_ubicar_npcs_del_edificio_en_interior(entrada)
	_jugador.global_position = to_global(Vector2(0, 70))
	_limitar_camara_a_interior()
	_interterior_colisiones(true)
	_interior_activo = true
	print("ReinoTorres: entrando a ", entrada["id"])


## Registra NPCs creados después de entrar a un edificio. La entidad sigue
## perteneciendo al contenedor exterior y debe permanecer oculta/no interactuable
## hasta que el jugador vuelva a salir del interior.
func desactivar_colision_npc_exterior(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CollisionObject2D:
		return
	var cuerpo := npc as CollisionObject2D
	if not npc.has_meta("rutina_colision_original"):
		npc.set_meta("rutina_colision_original", {
			"layer": cuerpo.collision_layer,
			"mask": cuerpo.collision_mask
		})
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 0


func restaurar_colision_npc(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CollisionObject2D:
		return
	var estado_variant: Variant = npc.get_meta("rutina_colision_original", {})
	if not estado_variant is Dictionary:
		return
	var estado := estado_variant as Dictionary
	var cuerpo := npc as CollisionObject2D
	cuerpo.collision_layer = int(estado.get("layer", cuerpo.collision_layer))
	cuerpo.collision_mask = int(estado.get("mask", cuerpo.collision_mask))
	npc.remove_meta("rutina_colision_original")


func _restaurar_formas_colision_npc(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	for forma_variant in npc.find_children("*", "CollisionShape2D", true, false):
		if not forma_variant is CollisionShape2D:
			continue
		var forma := forma_variant as CollisionShape2D
		var deshabilitada := bool(_estados_colision_exterior.get(forma.get_instance_id(), forma.disabled))
		forma.set_deferred("disabled", deshabilitada)
	for poligono_variant in npc.find_children("*", "CollisionPolygon2D", true, false):
		if not poligono_variant is CollisionPolygon2D:
			continue
		var poligono := poligono_variant as CollisionPolygon2D
		var deshabilitado := bool(_estados_colision_exterior.get(poligono.get_instance_id(), poligono.disabled))
		poligono.set_deferred("disabled", deshabilitado)


func _guardar_estado_visibilidad_npc(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CanvasItem:
		return
	var visual := npc as CanvasItem
	var instance_id := visual.get_instance_id()
	if _visibilidad_npcs_exterior.has(instance_id):
		return
	_visibilidad_npcs_exterior[instance_id] = {
		"visible": visual.visible,
		"interactable": npc.is_in_group("interactable")
	}


func registrar_npc_materializado(npc: Node) -> void:
	if not _interior_activo or not is_instance_valid(npc):
		return
	_guardar_estado_visibilidad_npc(npc)
	if _contenedor_npcs_exterior == null:
		_contenedor_npcs_exterior = npc.get_parent()
	if is_instance_valid(_contenedor_npcs_exterior) and npc.get_parent() != _contenedor_npcs_exterior:
		npc.reparent(_contenedor_npcs_exterior, true)
	desactivar_colision_npc_exterior(npc)
	if npc is CanvasItem:
		(npc as CanvasItem).visible = false
	npc.remove_from_group("interactable")
	# Si el habitante aparece mientras el jugador está dentro del mismo
	# edificio al que ya llegó como refugio, incorporarlo a esa habitación.
	# En cualquier otro caso permanece oculto en el exterior hasta que el
	# jugador salga, como el resto de entidades exteriores.
	if npc_ha_llegado_a_entrada(npc, _entrada_interior_id):
		var entrada_refugio := _obtener_entrada_por_id(_entrada_interior_id)
		if not entrada_refugio.is_empty():
			_ubicar_npcs_del_edificio_en_interior(entrada_refugio)


func _ocultar_npcs_exteriores(npcs: Array) -> void:
	_visibilidad_npcs_exterior.clear()
	for npc in npcs:
		if not is_instance_valid(npc) or not npc is CanvasItem:
			continue
		if _contenedor_npcs_exterior == null:
			_contenedor_npcs_exterior = npc.get_parent()
		_guardar_estado_visibilidad_npc(npc)
		(npc as CanvasItem).visible = false
		# Ocultarlo no basta: el sistema de clics sigue encontrándolo
		# mientras pertenezca al grupo interactable.
		npc.remove_from_group("interactable")


func _restaurar_npcs_exteriores(npcs: Array) -> void:
	for npc in npcs:
		if not is_instance_valid(npc) or not npc is CanvasItem:
			continue
		var visual := npc as CanvasItem
		var sigue_dentro := bool(npc.get_meta("rutina_en_edificio", false))
		var estado_variant: Variant = _visibilidad_npcs_exterior.get(visual.get_instance_id(), {})
		var visible_antes := not sigue_dentro
		var interactuable_antes := npc is Creature
		if estado_variant is Dictionary:
			var estado := estado_variant as Dictionary
			visible_antes = bool(estado.get("visible", visible_antes))
			interactuable_antes = bool(estado.get("interactable", interactuable_antes))
		if sigue_dentro:
			desactivar_colision_npc_exterior(npc)
		else:
			restaurar_colision_npc(npc)
		visual.visible = not sigue_dentro and visible_antes
		if visual.visible and interactuable_antes:
			npc.add_to_group("interactable")
		else:
			npc.remove_from_group("interactable")
	_visibilidad_npcs_exterior.clear()


func _obtener_entrada_por_id(entrada_id: String) -> Dictionary:
	for entrada: Dictionary in ENTRADAS:
		if str(entrada.get("id", "")) == entrada_id:
			return entrada
	return {}


## Oculta a un habitante al llegar físicamente a un refugio durante una invasión.
## Si el jugador entra después en ese edificio, el flujo interior existente lo materializa allí.
func refugiar_npc_en_edificio(npc: Node, entrada_id: String) -> bool:
	if not is_instance_valid(npc) or not npc is Creature or not npc.is_in_group("torres_game_npc"):
		return false
	var entrada := _obtener_entrada_por_id(entrada_id)
	if entrada.is_empty():
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_edificio_id", entrada_id)
	npc.set_meta("rutina_en_transito", false)
	npc.remove_meta("viajando")
	if _interior_activo and _entrada_interior_id == entrada_id:
		_ubicar_npcs_del_edificio_en_interior(entrada)
	else:
		desactivar_colision_npc_exterior(npc)
		npc.visible = false
		npc.remove_from_group("interactable")
	return true


## Al terminar la emergencia, devuelve al habitante al exterior y permite que
## su horario normal se calcule desde su posición real.
func liberar_npc_de_refugio(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is Creature:
		return
	var entrada_id := str(npc.get_meta("rutina_edificio_id", ""))
	var entrada := _obtener_entrada_por_id(entrada_id)
	if is_instance_valid(_capa_interior) and _capa_interior.is_ancestor_of(npc):
		_devolver_npc_al_exterior(npc)
	elif not entrada.is_empty():
		npc.global_position = _obtener_posicion_entrada_global(entrada) + Vector2(0.0, 28.0)
		restaurar_colision_npc(npc)
		_restaurar_formas_colision_npc(npc)
		npc.visible = not _interior_activo
		if npc.visible:
			npc.add_to_group("interactable")
	npc.remove_meta("rutina_en_edificio")
	npc.remove_meta("rutina_edificio_id")
	npc.set_meta("rutina_en_transito", false)


func sincronizar_npcs_del_interior() -> void:
	if not _interior_activo:
		return
	var entrada := _obtener_entrada_por_id(_entrada_interior_id)
	if not entrada.is_empty():
		_ubicar_npcs_del_edificio_en_interior(entrada)


static func npc_ha_llegado_a_entrada(npc: Node, entrada_id: String) -> bool:
	return (
		is_instance_valid(npc)
		and bool(npc.get_meta("rutina_en_edificio", false))
		and str(npc.get_meta("rutina_edificio_id", "")) == entrada_id
	)


## Distribuye habitantes adicionales sin reutilizar las cuatro plazas base.
## Las filas extra se mantienen dentro del área útil de las habitaciones normales.
static func obtener_posicion_npc_interior(indice: int, posiciones_base: Array[Vector2]) -> Vector2:
	var indice_seguro := maxi(indice, 0)
	if indice_seguro < posiciones_base.size():
		return posiciones_base[indice_seguro]
	var extra := indice_seguro - posiciones_base.size()
	var columnas: Array[float] = [-180.0, -60.0, 60.0, 180.0]
	var columna := posmod(extra, columnas.size())
	var fila := int(extra / columnas.size())
	return Vector2(columnas[columna], 112.0 + fila * 34.0)


func _ubicar_npcs_del_edificio_en_interior(entrada: Dictionary) -> void:
	var entrada_id := str(entrada.get("id", ""))
	var cuarto := _capa_interior.get_node_or_null("Habitacion_" + entrada_id) as Node2D
	if not is_instance_valid(cuarto):
		return
	# El castillo reúne a muchos más habitantes que una vivienda normal.
	# Los distribuimos alrededor del perímetro, dejando libre el centro y las
	# dos mesas para que puedan circular y conversar sin formar una pila.
	# Sólo los NPC que ya alcanzaron el umbral pueden materializarse aquí.
	var indice := 0
	for npc in get_tree().get_nodes_in_group("torres_game_npc"):
		if not is_instance_valid(npc) or not npc is Node2D:
			continue
		var ya_asignado_a_esta_puerta := npc_ha_llegado_a_entrada(npc, entrada_id)
		# Tener este edificio como destino no significa haber llegado. Si el
		# jugador entra mientras el NPC sigue caminando, permanece en el mundo
		# exterior (oculto junto al resto del exterior) y conserva su ruta y
		# posición. Sólo entra en la habitación tras alcanzar físicamente el
		# umbral y quedar marcado por NPCScheduleSystem.
		if not ya_asignado_a_esta_puerta:
			continue
		# La sincronización puede ejecutarse cada ciclo de horarios. No reiniciar
		# la posición ni interrumpir paseos de NPCs que ya están en esta sala.
		if ya_asignado_a_esta_puerta and npc.get_parent() == cuarto:
			# El NPC ya ocupa una plaza de la habitación. Contarlo evita que
			# otro habitante que acaba de llegar reciba la misma coordenada.
			indice += 1
			continue
		if npc.get_parent() != cuarto:
			npc.reparent(cuarto, true)
		restaurar_colision_npc(npc)
		_restaurar_formas_colision_npc(npc)
		NPC_SCHEDULE_SYSTEM_SCRIPT.normalizar_npc_tras_reubicacion_interior(npc)
		npc.set_meta("rutina_en_edificio", true)
		npc.set_meta("rutina_edificio_id", entrada_id)
		npc.set_meta("rutina_en_transito", false)
		npc.remove_meta("viajando")
		if entrada_id == "castillo":
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
		var actor := npc as Node2D
		if entrada_id == "castillo":
			if indice < POSICIONES_NPC_CASTILLO_INTERIOR.size():
				actor.position = POSICIONES_NPC_CASTILLO_INTERIOR[indice]
			else:
				# Respaldo para reuniones con más asistentes que plazas
				# predefinidas: añade filas laterales sin reutilizar coordenadas.
				var extra := indice - POSICIONES_NPC_CASTILLO_INTERIOR.size()
				var columna := posmod(extra, 6)
				var fila := int(extra / 6)
				var lado := -1.0 if columna < 3 else 1.0
				var desplazamiento := posmod(columna, 3) * 52.0
				actor.position = Vector2(lado * (105.0 + desplazamiento), -20.0 + fila * 42.0)
		elif entrada_id == "panaderia":
			var nombre_panaderia := (npc as Creature).get_nombre_visual().strip_edges().to_lower()
			match nombre_panaderia:
				"elian":
					actor.position = Vector2(-42.0, 34.0)
				"ivo":
					actor.position = Vector2(42.0, 34.0)
				_:
					actor.position = obtener_posicion_npc_interior(indice, POSICIONES_NPC_INTERIOR)
		else:
			actor.position = obtener_posicion_npc_interior(indice, POSICIONES_NPC_INTERIOR)
		actor.visible = true
		# Los NPC trasladados al cuarto sí pueden recibir interacciones.
		npc.add_to_group("interactable")
		indice += 1


func teletransportar_jugador_a_npc(npc: Node) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(_jugador):
		return false
	if not npc.is_in_group("torres_game_npc"):
		return false

	var esta_en_edificio := bool(npc.get_meta("rutina_en_edificio", false))
	var edificio_destino := str(npc.get_meta("rutina_edificio_id", ""))
	if _interior_activo and esta_en_edificio and _entrada_interior_id == edificio_destino:
		_jugador.global_position = (npc as Node2D).global_position + Vector2(42.0, 28.0)
		return true

	# Salir del interior actual antes de cambiar de edificio o ir al exterior.
	if _interior_activo:
		_salir_del_interior()

	if esta_en_edificio:
		var entrada := _obtener_entrada_por_id(edificio_destino)
		if entrada.is_empty():
			return false
		_entrar_al_interior(entrada)
		if not _interior_activo or not is_instance_valid(npc):
			return false
		_jugador.global_position = (npc as Node2D).global_position + Vector2(42.0, 28.0)
		return true

	if not npc is Node2D:
		return false
	_jugador.global_position = (npc as Node2D).global_position + Vector2(36.0, 24.0)
	return true


func sacar_npc_del_interior(npc: Node) -> void:
	if not is_instance_valid(npc) or _contenedor_npcs_exterior == null:
		return
	if not is_instance_valid(_capa_interior) or not _capa_interior.is_ancestor_of(npc):
		return
	_devolver_npc_al_exterior(npc)


func _devolver_npc_al_exterior(npc: Node, desplazamiento_lateral: float = 0.0) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_contenedor_npcs_exterior):
		return
	var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
	var entrada := _obtener_entrada_por_id(edificio_id)
	npc.reparent(_contenedor_npcs_exterior, true)
	desactivar_colision_npc_exterior(npc)
	if not entrada.is_empty() and npc is Node2D:
		(npc as Node2D).global_position = (
			_obtener_posicion_entrada_global(entrada)
			+ Vector2(desplazamiento_lateral, 28.0)
		)
	if npc is CanvasItem:
		(npc as CanvasItem).visible = false
	npc.remove_from_group("interactable")


func _devolver_npcs_del_interior_al_exterior(npcs: Array) -> void:
	if not is_instance_valid(_contenedor_npcs_exterior) or not is_instance_valid(_capa_interior):
		return
	# Agrupar por puerta y repartir en una fila lateral. Sin esto, los
	# habitantes de una misma habitación reaparecen en una sola coordenada.
	var grupos_por_entrada: Dictionary = {}
	for npc in npcs:
		if not is_instance_valid(npc) or not _capa_interior.is_ancestor_of(npc):
			continue
		var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
		if not grupos_por_entrada.has(edificio_id):
			grupos_por_entrada[edificio_id] = []
		grupos_por_entrada[edificio_id].append(npc)
	for edificio_id in grupos_por_entrada:
		var grupo: Array = grupos_por_entrada[edificio_id]
		grupo.sort_custom(func(a: Node, b: Node) -> bool:
			return a.get_instance_id() < b.get_instance_id()
		)
		for indice in range(grupo.size()):
			var desplazamiento := (float(indice) - float(grupo.size() - 1) * 0.5) * 40.0
			_devolver_npc_al_exterior(grupo[indice], desplazamiento)


func _salir_del_interior() -> void:
	if not _interior_activo or not is_instance_valid(_jugador):
		return
	_salir_modo_edicion_posada()
	if is_instance_valid(_posada_editor_layer):
		_posada_editor_layer.queue_free()
	_posada_editor_layer = null
	_posada_editor_boton = null
	_cerrar_menu_posada()
	var npcs_actuales := get_tree().get_nodes_in_group("torres_game_npc")
	_devolver_npcs_del_interior_al_exterior(npcs_actuales)
	_restaurar_npcs_exteriores(npcs_actuales)
	_capa_interior.visible = false
	_capa_interior.process_mode = Node.PROCESS_MODE_DISABLED
	for child: Node in get_children():
		if child == _capa_interior:
			continue
		if child is CanvasItem and _visibilidad_exterior.has(child.get_instance_id()):
			(child as CanvasItem).visible = bool(_visibilidad_exterior[child.get_instance_id()])
	_restaurar_colisiones(self)
	_restaurar_limites_camara()
	_jugador.global_position = _posicion_exterior
	for hijo: Node in _capa_interior.get_children():
		hijo.free()
	_interterior_colisiones(false)
	_interior_activo = false
	_entrada_interior_id = ""
	print("ReinoTorres: regreso al exterior.")


func obtener_estado_guardado() -> Dictionary:
	var posicion_interior := _jugador.global_position if _interior_activo and is_instance_valid(_jugador) else Vector2.ZERO
	return {
		"interior_activo": _interior_activo,
		"entrada_id": _entrada_interior_id,
		"posicion_interior": {
			"x": posicion_interior.x,
			"y": posicion_interior.y
		},
		"posicion_exterior": {
			"x": _posicion_exterior.x,
			"y": _posicion_exterior.y
		}
	}


func restaurar_estado_guardado(estado: Dictionary) -> void:
	if not bool(estado.get("interior_activo", false)):
		return
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return

	var entrada_id := str(estado.get("entrada_id", "")).strip_edges()
	var entrada_guardada: Dictionary = {}
	for entrada: Dictionary in ENTRADAS:
		if str(entrada.get("id", "")) == entrada_id:
			entrada_guardada = entrada
			break
	if entrada_id == "posada_habitacion":
		# Saves antiguos que apuntaban a la habitación separada vuelven al vestíbulo.
		entrada_guardada = {"id": "posada", "nombre": "Posada", "tipo": "posada", "pos": Vector2(360, -53)}
	if entrada_guardada.is_empty():
		push_warning("ReinoTorres: no se pudo restaurar el interior; entrada desconocida: " + entrada_id)
		return

	# El estado de la zona guarda por separado las coordenadas interiores.
	# Al reconstruir Torres, Main puede haber aplicado temporalmente el spawn
	# exterior; nunca debemos confundirlo con la posición dentro del edificio.
	var posicion_interior := _jugador.global_position
	var interior_variant: Variant = estado.get("posicion_interior", {})
	if interior_variant is Dictionary:
		var interior := interior_variant as Dictionary
		if interior.has("x") and interior.has("y"):
			posicion_interior = Vector2(
				float(interior.get("x", posicion_interior.x)),
				float(interior.get("y", posicion_interior.y))
			)
	var posicion_exterior_guardada := Vector2.ZERO
	var tiene_posicion_exterior := false
	var exterior_variant: Variant = estado.get("posicion_exterior", {})
	if exterior_variant is Dictionary:
		var exterior := exterior_variant as Dictionary
		if exterior.has("x") and exterior.has("y"):
			posicion_exterior_guardada = Vector2(
				float(exterior.get("x", 0.0)),
				float(exterior.get("y", 0.0))
			)
			tiene_posicion_exterior = true

	_entrar_al_interior(entrada_guardada)
	if tiene_posicion_exterior:
		# _entrar_al_interior captura la posición actual como salida; sustituirla
		# por la posición exterior original guardada, no por la interior.
		_posicion_exterior = posicion_exterior_guardada
	else:
		# Compatibilidad con saves antiguos sin coordenadas exteriores:
		# volver a la puerta del edificio en vez de quedar en el interior.
		_posicion_exterior = _obtener_posicion_entrada_global(entrada_guardada)
	_jugador.global_position = posicion_interior
	print("ReinoTorres: interior restaurado → ", entrada_id)


func _limitar_camara_a_interior() -> void:
	_camara_interior = get_viewport().get_camera_2d()
	if not is_instance_valid(_camara_interior):
		push_warning("ReinoTorres: no se encontró Camera2D para limitar el interior.")
		return

	_limites_camara_anteriores = {
		"left": _camara_interior.limit_left,
		"top": _camara_interior.limit_top,
		"right": _camara_interior.limit_right,
		"bottom": _camara_interior.limit_bottom,
		"enabled": _camara_interior.limit_enabled,
	}
	_aplicar_limites_camara_interior()
	print("ReinoTorres: cámara limitada al interior.")


func _aplicar_limites_camara_interior() -> void:
	if not is_instance_valid(_camara_interior):
		return
	# Actualizar los límites no debe reemplazar el respaldo exterior que se
	# capturó al entrar. Así una ampliación no convierte los límites viejos del
	# cuarto en el nuevo "exterior" al salir.
	var centro_interior := Vector2(0.0, _interior_centro_y_actual)
	var esquina_superior_izquierda := to_global(centro_interior + Vector2(-_interior_ancho_actual / 2.0, -_interior_alto_actual / 2.0))
	var esquina_inferior_derecha := to_global(centro_interior + Vector2(_interior_ancho_actual / 2.0, _interior_alto_actual / 2.0))
	_camara_interior.limit_left = floori(esquina_superior_izquierda.x)
	_camara_interior.limit_top = floori(esquina_superior_izquierda.y)
	_camara_interior.limit_right = ceili(esquina_inferior_derecha.x)
	_camara_interior.limit_bottom = ceili(esquina_inferior_derecha.y)
	_camara_interior.limit_enabled = true
	_camara_interior.reset_smoothing()


func _restaurar_limites_camara() -> void:
	if not is_instance_valid(_camara_interior) or _limites_camara_anteriores.is_empty():
		_camara_interior = null
		_limites_camara_anteriores.clear()
		return

	_camara_interior.limit_left = int(_limites_camara_anteriores.get("left", -10000000))
	_camara_interior.limit_top = int(_limites_camara_anteriores.get("top", -10000000))
	_camara_interior.limit_right = int(_limites_camara_anteriores.get("right", 10000000))
	_camara_interior.limit_bottom = int(_limites_camara_anteriores.get("bottom", 10000000))
	_camara_interior.limit_enabled = bool(_limites_camara_anteriores.get("enabled", false))
	_camara_interior.reset_smoothing()
	_camara_interior = null
	_limites_camara_anteriores.clear()
	print("ReinoTorres: límites de cámara exteriores restaurados.")


func _guardar_y_desactivar_colisiones(nodo: Node) -> void:
	for hijo: Node in nodo.get_children():
		if hijo == _capa_interior:
			continue
		if hijo is CollisionShape2D:
			var forma := hijo as CollisionShape2D
			_estados_colision_exterior[forma.get_instance_id()] = forma.disabled
			forma.set_deferred("disabled", true)
		elif hijo is CollisionPolygon2D:
			var poligono := hijo as CollisionPolygon2D
			_estados_colision_exterior[poligono.get_instance_id()] = poligono.disabled
			poligono.set_deferred("disabled", true)
		_guardar_y_desactivar_colisiones(hijo)


func _restaurar_colisiones(nodo: Node) -> void:
	for hijo: Node in nodo.get_children():
		if hijo == _capa_interior:
			continue
		if hijo is CollisionShape2D:
			var forma := hijo as CollisionShape2D
			if _estados_colision_exterior.has(forma.get_instance_id()):
				forma.set_deferred("disabled", bool(_estados_colision_exterior[forma.get_instance_id()]))
		elif hijo is CollisionPolygon2D:
			var poligono := hijo as CollisionPolygon2D
			if _estados_colision_exterior.has(poligono.get_instance_id()):
				poligono.set_deferred("disabled", bool(_estados_colision_exterior[poligono.get_instance_id()]))
		_restaurar_colisiones(hijo)


func _interterior_colisiones(_activar: bool) -> void:
	# Los interiores se dibujan con geometría visual; las paredes se añaden
	# como obstáculos simples en el propio cuarto.
	return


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


func _construir_habitacion(entrada: Dictionary) -> void:
	for hijo: Node in _capa_interior.get_children():
		hijo.free()
	var cuarto := Node2D.new()
	cuarto.name = "Habitacion_" + str(entrada["id"])
	_capa_interior.add_child(cuarto)

	var tipo := str(entrada["tipo"])
	if tipo == "vivienda" and _textura_luz_farol != null:
		var luz_interior := PointLight2D.new()
		luz_interior.name = "LuzInteriorHogar"
		luz_interior.position = Vector2(0.0, -58.0)
		luz_interior.texture = _textura_luz_farol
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
	if tipo == "posada" and _textura_luz_farol != null:
		var luz_posada := PointLight2D.new()
		luz_posada.name = "LuzCalidaPosada"
		luz_posada.position = Vector2(205.0, -145.0)
		luz_posada.texture = _textura_luz_farol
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

	match tipo:
		"castillo":
			_agregar_sprite_mueble(cuarto, "MesaDelTrono", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -78), Vector2(1.5, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaAudiencias", MUEBLE_MESA, Vector2(0, 28), Vector2(2.0, 1), 1)
			for i in range(4):
				var x := -150.0 + float(i) * 100.0
				_agregar_sprite_mueble(cuarto, "AsientoAudiencia%d" % i, MUEBLE_ASIENTO, Vector2(x, 88), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "ArmarioCastilloOeste", MUEBLE_ARMARIO, Vector2(-205, -125), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioCastilloEste", MUEBLE_ARMARIO, Vector2(205, -125), Vector2(0.9, 0.9), 1)
		"panaderia":
			# Zona de producción a la izquierda y exhibición continua al fondo.
			_agregar_sprite_mueble(cuarto, "Horno", MUEBLE_HORNO, Vector2(-190, -78), Vector2(1.8, 1.8), 1)
			for i in range(4):
				_agregar_sprite_mueble(cuarto, "EstanteriaPan%d" % i, MUEBLE_ESTANTERIA_PAN, Vector2(-35 + i * 66, -122), Vector2(1.35, 1.35), 1)
			_agregar_sprite_mueble(cuarto, "Mostrador", MUEBLE_MESA_PLATOS, Vector2(65, -12), Vector2(1.25, 1.05), 1)
			_agregar_sprite_mueble(cuarto, "MesaAmasado", MUEBLE_MESA, Vector2(-35, 78), Vector2(1.2, 1), 1)
			_agregar_sprite_mueble(cuarto, "SillaPanadero", MUEBLE_SILLA_DERECHA, Vector2(55, 105), Vector2.ONE, 1, true)
			_agregar_sprite_mueble(cuarto, "AlmacenHarina", MUEBLE_ARMARIO, Vector2(-205, 65), Vector2(0.9, 0.9), 1)
		"posada":
			# Vestíbulo compacto a la izquierda, sin invadir el corredor.
			_agregar_sprite_mueble(cuarto, "MostradorRecepcion", MUEBLE_MESA, Vector2(-150, -112), Vector2(1.5, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioPosada", MUEBLE_ARMARIO, Vector2(-230, -108), Vector2(0.85, 0.85), 1)
			_agregar_estacion_posada(cuarto, Vector2(-150, -78))
			_agregar_sprite_mueble(cuarto, "Mesa0", MUEBLE_MESA_PLATOS, Vector2(-224, 18), Vector2(0.85, 0.82), 1)
			_agregar_sprite_mueble(cuarto, "SillaMesa0", MUEBLE_SILLA_FRENTE, Vector2(-224, 52), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "SillaExtra0", MUEBLE_SILLA_FRENTE, Vector2(-224, 84), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "Mesa1", MUEBLE_MESA_PLATOS, Vector2(-122, 18), Vector2(0.85, 0.82), 1)
			_agregar_sprite_mueble(cuarto, "SillaMesa1", MUEBLE_SILLA_FRENTE, Vector2(-122, 52), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "SillaExtra1", MUEBLE_SILLA_FRENTE, Vector2(-122, 84), Vector2(0.9, 0.9), 1)
			_construir_pasillo_posada(cuarto)
		"vivero":
			var tilemap_tierra: TileMapDual = TORRES_VIVERO_BUILDER.crear_tilemap_tierra(cuarto)
			var capa_humedad: TileMapLayer = TORRES_VIVERO_BUILDER.crear_capa_tierra_mojada(cuarto)
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalOeste", Vector2(-155, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalCentro", Vector2(0, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalEste", Vector2(155, -5), Vector2i(3, 2))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalSurOeste", Vector2(-155, 92), Vector2i(3, 1))
			TORRES_VIVERO_BUILDER.agregar_parcela(cuarto, tilemap_tierra, capa_humedad, "BancalSurCentro", Vector2(0, 92), Vector2i(3, 1))
			if is_instance_valid(tilemap_tierra):
				tilemap_tierra.call_deferred("reconstruir_renderer_dual")
			_agregar_sprite_mueble(cuarto, "MesaPreparacionCultivo", MUEBLE_MESA, Vector2(115, -125), Vector2(1.1, 0.95), 1)
			_agregar_estacion_edificio(cuarto, "vivero", "Revisar vivero", Vector2(115, -98))
			_agregar_sprite_mueble(cuarto, "CofreSemillasVivero", MUEBLE_COFRE, Vector2(210, 105), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioHerramientasVivero", MUEBLE_ARMARIO, Vector2(-220, 105), Vector2(0.85, 0.85), 1)
		"herbolario":
			_agregar_sprite_mueble(cuarto, "MesaElaboracionHerbolario", MUEBLE_MESA_DOCUMENTOS, Vector2(-105, -78), Vector2(1.35, 1.05), 1)
			_agregar_estacion_edificio(cuarto, "herbolario_elaboracion", "Elaborar infusiones y remedios", Vector2(-105, -48))
			_agregar_sprite_mueble(cuarto, "MesaSecadoTrituracionHerbolario", MUEBLE_MESA_PLATOS, Vector2(90, -78), Vector2(1.25, 1.05), 1)
			_agregar_estacion_edificio(cuarto, "herbolario_procesamiento", "Secar y triturar materiales", Vector2(90, -48))
			_agregar_sprite_mueble(cuarto, "ArmarioMuestrasHerbolario", MUEBLE_ARMARIO, Vector2(-205, 82), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "EstanteHerbolario", MUEBLE_ARMARIO, Vector2(205, 82), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "CofreMuestrasHerbolario", MUEBLE_COFRE, Vector2(0, 115), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "SillaInvestigacionHerbolario", MUEBLE_SILLA_FRENTE, Vector2(-105, -25), Vector2.ONE, 1)
		"taberna":
			# Barra al fondo y cinco mesas en dos zonas para que los grupos
			# puedan reunirse sin bloquear el acceso ni la circulación central.
			_agregar_sprite_mueble(cuarto, "BarraTaberna", MUEBLE_MESA_PLATOS, Vector2(0, -135), Vector2(2.0, 1.1), 1)
			_agregar_sprite_mueble(cuarto, "EstanteTaberna", MUEBLE_ARMARIO, Vector2(-255, -125), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "HogarTaberna", MUEBLE_HORNO, Vector2(255, -125), Vector2(1.25, 1.25), 1)
			for i in range(5):
				var x := -250.0 + float(i) * 125.0
				var y := 12.0 if i % 2 == 0 else 82.0
				_agregar_sprite_mueble(cuarto, "MesaTaberna%d" % i, MUEBLE_MESA_PLATOS, Vector2(x, y), Vector2(0.95, 0.9), 1)
				_agregar_sprite_mueble(cuarto, "SillaTaberna%dA" % i, MUEBLE_SILLA_FRENTE, Vector2(x - 24, y + 34), Vector2.ONE, 1)
				_agregar_sprite_mueble(cuarto, "SillaTaberna%dB" % i, MUEBLE_SILLA_FRENTE, Vector2(x + 24, y - 34), Vector2.ONE, 1)
			# Menú de sala común desactivado temporalmente.
		"escuela":
			# Aula ampliada: cuatro columnas de pupitres y un corredor central.
			_agregar_sprite_mueble(cuarto, "PizarraEscuela", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -145), Vector2(1.8, 0.8), 1)
			_agregar_sprite_mueble(cuarto, "MesaDocenteEscuela", MUEBLE_MESA, Vector2(0, -98), Vector2(1.4, 0.9), 1)
			for fila in range(2):
				for columna in range(4):
					var x := -225.0 + float(columna) * 150.0
					var y := -12.0 + float(fila) * 100.0
					_agregar_sprite_mueble(cuarto, "PupitreEscuela_%d_%d" % [fila, columna], MUEBLE_MESA_DOCUMENTOS, Vector2(x, y), Vector2(0.8, 0.7), 1)
					_agregar_sprite_mueble(cuarto, "AsientoEscuela_%d_%d" % [fila, columna], MUEBLE_SILLA_FRENTE, Vector2(x, y + 28), Vector2(0.8, 0.8), 1)
			_agregar_sprite_mueble(cuarto, "EstanteEscuelaOeste", MUEBLE_ARMARIO, Vector2(-275, 112), Vector2(0.85, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "EstanteEscuelaEste", MUEBLE_ARMARIO, Vector2(275, 112), Vector2(0.85, 0.85), 1)
			# Consulta de lecciones desactivada temporalmente.
		"habitacion_posada":
			_agregar_sprite_mueble(cuarto, "CamaHabitacion", MUEBLE_CAMA, Vector2(-130, -75), Vector2(1.1, 1.1), 1)
			_agregar_sprite_mueble(cuarto, "CofreHabitacion", MUEBLE_COFRE, Vector2(155, 78), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "MesaHabitacion", MUEBLE_MESA, Vector2(125, -85), Vector2(1.0, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "SillaHabitacion", MUEBLE_SILLA_FRENTE, Vector2(125, -38), Vector2.ONE, 1)
		"forja":
			_agregar_sprite_mueble(cuarto, "Hogar", MUEBLE_HORNO, Vector2(-175, -82), Vector2(1.8, 1.8), 1)
			_agregar_estacion_edificio(cuarto, "horno", "Fundir minerales", Vector2(-175, -25))
			_agregar_sprite_mueble(cuarto, "Yunque", MUEBLE_YUNQUE, Vector2(65, -20), Vector2(1.3, 1.3), 1)
			_agregar_sprite_mueble(cuarto, "BancoHerramientas", MUEBLE_MESA_DOCUMENTOS, Vector2(105, 92), Vector2(1.2, 1), 1)
			_agregar_sprite_mueble(cuarto, "MesaInspeccionEquipo", MUEBLE_MESA_DOCUMENTOS, Vector2(180, -75), Vector2(1.25, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "AsientoInspeccionEquipo", MUEBLE_SILLA_FRENTE, Vector2(180, -20), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "AlmacenForja", MUEBLE_ARMARIO, Vector2(-190, 95), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "MaterialesForja", MUEBLE_COFRE, Vector2(195, 95), Vector2(0.85, 0.85), 1)
			_agregar_estacion_edificio(cuarto, "forja", "Reparar herramientas", Vector2(65, 20))
			# Mesa de análisis desactivada temporalmente; se conserva el mobiliario.
		"archivo":
			_agregar_sprite_mueble(cuarto, "EstanteArchivoOeste", MUEBLE_ARMARIO, Vector2(-195, -105), Vector2(1.0, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "EstanteArchivoCentro", MUEBLE_ARMARIO, Vector2(-95, -105), Vector2(1.0, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "EstanteArchivoEste", MUEBLE_ARMARIO, Vector2(195, -105), Vector2(1.0, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaDocumentosPersonajes", MUEBLE_MESA_DOCUMENTOS, Vector2(-105, 38), Vector2(1.35, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "AsientoPersonajes", MUEBLE_SILLA_FRENTE, Vector2(-105, 88), Vector2.ONE, 1)
			# Consulta de documentos de personajes desactivada temporalmente.
			_agregar_sprite_mueble(cuarto, "MesaHistoriaTorres", MUEBLE_MESA_DOCUMENTOS, Vector2(105, 38), Vector2(1.35, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "AsientoHistoria", MUEBLE_SILLA_FRENTE, Vector2(105, 88), Vector2.ONE, 1)
			# Consulta de historia de Torres desactivada temporalmente.
		"biblioteca":
			# Estanterías perimetrales, consulta central y dos puestos laterales
			# que aprovechan el ancho extra sin cerrar el corredor de entrada.
			for x in [-280.0, -140.0, 0.0, 140.0, 280.0]:
				_agregar_sprite_mueble(cuarto, "EstanteriaBiblioteca_%d" % int(x), MUEBLE_ARMARIO, Vector2(x, -122), Vector2(0.95, 0.95), 1)
			_agregar_sprite_mueble(cuarto, "MesaConsultaBiblioteca", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -28), Vector2(1.45, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MostradorBiblioteca", MUEBLE_MESA, Vector2(0, 105), Vector2(1.5, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaLecturaOeste", MUEBLE_MESA_DOCUMENTOS, Vector2(-230, 30), Vector2(0.9, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "MesaLecturaEste", MUEBLE_MESA_DOCUMENTOS, Vector2(230, 30), Vector2(0.9, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "SillaBibliotecaOeste", MUEBLE_SILLA_FRENTE, Vector2(-105, 55), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "SillaBibliotecaEste", MUEBLE_SILLA_FRENTE, Vector2(105, 55), Vector2.ONE, 1)
		"centro_expediciones":
			# La mesa central organiza las rutas; las mesas laterales sirven para
			# revisar mapas y preparar el equipo antes de salir.
			_agregar_sprite_mueble(cuarto, "MesaPlanificacionGremio", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -28), Vector2(1.8, 1.25), 1)
			_agregar_sprite_mueble(cuarto, "MesaRegistroGarumis", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -145), Vector2(1.25, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "AsientoRegistroGarumis", MUEBLE_SILLA_FRENTE, Vector2(0, -102), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "ArmarioEquipoExpedicionesOeste", MUEBLE_ARMARIO, Vector2(-270, -112), Vector2(0.95, 0.95), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioEquipoExpedicionesEste", MUEBLE_ARMARIO, Vector2(270, -112), Vector2(0.95, 0.95), 1)
			_agregar_sprite_mueble(cuarto, "MesaMapasOeste", MUEBLE_MESA_DOCUMENTOS, Vector2(-225, 8), Vector2(0.9, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "MesaMapasEste", MUEBLE_MESA_DOCUMENTOS, Vector2(225, 8), Vector2(0.9, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "CajaProvisionesExpedicionesOeste", MUEBLE_COFRE, Vector2(-185, 112), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "CajaProvisionesExpedicionesEste", MUEBLE_COFRE, Vector2(185, 112), Vector2(0.9, 0.9), 1)
			_agregar_estacion_edificio(cuarto, "centro_expediciones", "Mesa de expediciones", Vector2(0, 12))
			_agregar_estacion_edificio(cuarto, "viaje_reinos", "Viajar entre reinos", Vector2(0, 145))
		"clinica":
			# La recepción queda al fondo; las camas se mantienen como decoración
			# clínica y no heredan la acción de dormir de las camas domésticas.
			_agregar_sprite_mueble(cuarto, "MostradorClinica", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -118), Vector2(1.45, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioMedicinasClinicaOeste", MUEBLE_ARMARIO, Vector2(-205, -112), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioMedicinasClinicaEste", MUEBLE_ARMARIO, Vector2(205, -112), Vector2(0.9, 0.9), 1)
			_agregar_sprite_decorativo(cuarto, "CamaAtencionClinicaOeste", MUEBLE_CAMA, Vector2(-125, 8), Vector2(1.05, 1.05), 1)
			_agregar_sprite_decorativo(cuarto, "CamaAtencionClinicaEste", MUEBLE_CAMA, Vector2(125, 8), Vector2(1.05, 1.05), 1)
			_agregar_sprite_mueble(cuarto, "AsientoClinicaOeste", MUEBLE_SILLA_FRENTE, Vector2(-125, 72), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "AsientoClinicaEste", MUEBLE_SILLA_FRENTE, Vector2(125, 72), Vector2.ONE, 1)
		"consejo":
			_agregar_sprite_mueble(cuarto, "MesaConsejo", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -5), Vector2(2.0, 1.25), 1)
			# Punto de consulta delante de la mesa: el mobiliario por sí solo
			# no recibe interacciones contextuales.
			_agregar_estacion_edificio(cuarto, "consejo", "Consultar registro del Consejo", Vector2(0, 48))
			for i in range(8):
				var x := -240.0 + float(i % 4) * 160.0
				var y := -105.0 if i < 4 else 92.0
				_agregar_sprite_mueble(cuarto, "SillaConsejo%d" % i, MUEBLE_SILLA_DERECHA, Vector2(x, y), Vector2.ONE, 1, x > 0.0)
			_agregar_sprite_mueble(cuarto, "ArmarioConsejo", MUEBLE_ARMARIO, Vector2(275, -125), Vector2(0.85, 0.85), 1)
		"oris":
			_agregar_sprite_mueble(cuarto, "ArmarioOrisOeste", MUEBLE_ARMARIO, Vector2(-195, -105), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioOrisEste", MUEBLE_ARMARIO, Vector2(195, -105), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "MesaMuestras", MUEBLE_MESA_PLATOS, Vector2(-105, 5), Vector2(1.0, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaEstudio", MUEBLE_MESA_DOCUMENTOS, Vector2(65, 28), Vector2(1.5, 1.1), 1)
			_agregar_sprite_mueble(cuarto, "SillaEstudio", MUEBLE_SILLA_FRENTE, Vector2(65, 82), Vector2.ONE, 1)
		"laboratorio":
			# Una única mesa de análisis: el resto de procedimientos se integrará
			# aquí cuando existan mecánicas reales que los justifiquen.
			_agregar_sprite_mueble(cuarto, "MesaAnalisis", MUEBLE_MESA_DOCUMENTOS, Vector2(0, -42), Vector2(1.45, 1.15), 1)
			_agregar_sprite_mueble(cuarto, "AsientoAnalisis", MUEBLE_SILLA_DERECHA, Vector2(-55, 18), Vector2.ONE, 1)
		"comercio":
			# Casa de Comercio: almacén y sala de venta de Saira. El pasillo
			# central queda despejado desde la entrada hasta el mostrador.
			_agregar_sprite_mueble(cuarto, "EstanteriaMercanciaOeste", MUEBLE_ARMARIO, Vector2(-238, -112), Vector2(1.05, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "EstanteriaMercanciaEste", MUEBLE_ARMARIO, Vector2(238, -112), Vector2(1.05, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaRecepcionImportaciones", MUEBLE_MESA_DOCUMENTOS, Vector2(-190, 58), Vector2(1.2, 1.0), 1)
			_agregar_sprite_mueble(cuarto, "MesaClasificacionMercancia", MUEBLE_MESA, Vector2(190, 58), Vector2(1.15, 1.0), 1)
			_agregar_puesto_comercio(cuarto, "Saira", Vector2(0, 34))
		"registro", "almacen":
			_agregar_sprite_mueble(cuarto, "Mostrador", MUEBLE_MESA, Vector2(0, -95), Vector2(1.9, 1), 1)
			_agregar_sprite_mueble(cuarto, "EstanteComercioOeste", MUEBLE_ARMARIO, Vector2(-190, -95), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "EstanteComercioEste", MUEBLE_ARMARIO, Vector2(190, -95), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "MesaInventario", MUEBLE_MESA_DOCUMENTOS, Vector2(0, 55), Vector2(1.35, 1), 2)
			_agregar_sprite_mueble(cuarto, "SillaInventario", MUEBLE_SILLA_FRENTE, Vector2(0, 103), Vector2.ONE, 1)
		"cuartel":
			_agregar_sprite_mueble(cuarto, "ArmarioCuartelOeste", MUEBLE_ARMARIO, Vector2(-205, -118), Vector2(0.85, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioCuartelEste", MUEBLE_ARMARIO, Vector2(205, -118), Vector2(0.85, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "MesaLicencias", MUEBLE_MESA_DOCUMENTOS, Vector2(-105, 65), Vector2(1.2, 1), 1)
			_agregar_estacion_edificio(cuarto, "cuartel", "Licencias y entrenamiento", Vector2(-105, 65))
			_agregar_sprite_mueble(cuarto, "MesaArsenal", MUEBLE_MESA, Vector2(105, 65), Vector2(1.2, 1), 1)
			_agregar_sprite_mueble(cuarto, "MesaEntrenamiento", MUEBLE_MESA, Vector2(0, -5), Vector2(1.45, 1.15), 1)
		"taller", "carpinteria":
			_agregar_sprite_mueble(cuarto, "BancoTrabajo", MUEBLE_MESA_DOCUMENTOS, Vector2(-25, 5), Vector2(1.6, 1.1), 1)
			_agregar_sprite_mueble(cuarto, "Materiales", MUEBLE_COFRE, Vector2(180, 72), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioHerramientas", MUEBLE_ARMARIO, Vector2(-190, -105), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioMateriales", MUEBLE_ARMARIO, Vector2(190, -105), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "AsientoTrabajo", MUEBLE_ASIENTO, Vector2(-25, 65), Vector2.ONE, 1)
			if tipo == "carpinteria":
				_agregar_estacion_edificio(cuarto, "carpinteria", "Encargar muebles", Vector2(-25, 5))
		"granero", "molino", "semillas":
			_agregar_sprite_mueble(cuarto, "AlmacenOeste", MUEBLE_ARMARIO, Vector2(-190, -100), Vector2(0.95, 0.95), 1)
			_agregar_sprite_mueble(cuarto, "AlmacenEste", MUEBLE_ARMARIO, Vector2(190, -100), Vector2(0.95, 0.95), 1)
			_agregar_sprite_mueble(cuarto, "MesaPesaje", MUEBLE_MESA, Vector2(0, 45), Vector2(1.5, 1), 1)
			_agregar_sprite_mueble(cuarto, "SacoAlmacen", MUEBLE_COFRE, Vector2(-145, 88), Vector2(0.85, 0.85), 1)
		"corrales":
			_agregar_sprite_mueble(cuarto, "AlmacenForraje", MUEBLE_COFRE, Vector2(-175, -90), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "MesaPreparacion", MUEBLE_MESA, Vector2(100, 65), Vector2(1.2, 1), 1)
			_agregar_sprite_mueble(cuarto, "ArmarioCorrales", MUEBLE_ARMARIO, Vector2(195, -105), Vector2(0.85, 0.85), 1)
		"alfareria":
			_agregar_sprite_mueble(cuarto, "HornoCeramica", MUEBLE_HORNO, Vector2(-130, -65), Vector2(1.8, 1.8), 1)
			_agregar_sprite_mueble(cuarto, "MesaCeramica", MUEBLE_MESA, Vector2(65, 50), Vector2(1.3, 1), 1)
			_agregar_sprite_mueble(cuarto, "AlmacenCeramica", MUEBLE_ARMARIO, Vector2(190, -100), Vector2(0.9, 0.9), 1)
		"vivienda":
			_agregar_sprite_mueble(cuarto, "Cama", MUEBLE_CAMA, Vector2(-145, -55), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "Armario", MUEBLE_ARMARIO, Vector2(-205, -112), Vector2(0.85, 0.85), 1)
			_agregar_sprite_mueble(cuarto, "Mesa", MUEBLE_MESA_PLATOS, Vector2(65, 20), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "Silla", MUEBLE_SILLA_FRENTE, Vector2(65, 65), Vector2.ONE, 1)
			_agregar_sprite_mueble(cuarto, "Fogon", MUEBLE_HORNO, Vector2(165, -75), Vector2(0.9, 0.9), 1)
			_agregar_sprite_mueble(cuarto, "Arcon", MUEBLE_COFRE, Vector2(-55, 78), Vector2(0.9, 0.9), 1)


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
	if _entrada_interior_id == "posada":
		_registrar_huella_mueble_posada(sprite, textura)
		sprite.set_meta("posada_mueble_ocupa_espacio", true)
	if _entrada_interior_id == "posada" and nombre in ["CamaHabitacionPropia", "ArmarioHabitacionPropia", "CofreHabitacionPropia", "EscritorioHabitacionPropia", "SillaHabitacionPropia"]:
		var ids_mueble := {"CamaHabitacionPropia": "cama", "ArmarioHabitacionPropia": "armario", "CofreHabitacionPropia": "cofre", "EscritorioHabitacionPropia": "escritorio", "SillaHabitacionPropia": "silla"}
		sprite.set_meta("posada_mueble_editable", true)
		sprite.set_meta("posada_mueble_id", str(ids_mueble[nombre]))
		sprite.set_meta("posada_posicion_base", posicion)

	# El tipo de mueble determina automáticamente su interacción compartida.
	# La cama y el cofre del cuarto propio ya tienen objetivos dedicados para
	# conservar el punto de descanso y el identificador persistente del cofre.
	var es_mueble_habitacion_propia := _entrada_interior_id == "posada" and nombre in ["CamaHabitacionPropia", "CofreHabitacionPropia"]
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


func _registrar_huella_mueble_posada(sprite: Sprite2D, textura: Texture2D) -> void:
	if not is_instance_valid(sprite) or textura == null:
		return
	var huella := Rect2(Vector2.ZERO, textura.get_size())
	var imagen := textura.get_image()
	if imagen != null:
		var opacos := imagen.get_used_rect()
		if opacos.size.x > 0 and opacos.size.y > 0:
			huella = Rect2(Vector2(float(opacos.position.x), float(opacos.position.y)), Vector2(float(opacos.size.x), float(opacos.size.y)))
	if sprite.centered:
		huella.position -= textura.get_size() * 0.5
	sprite.set_meta("posada_hitbox_rect", huella)


static func obtener_rectangulo_huella_mueble(sprite: Sprite2D, cuarto: Node2D) -> Rect2:
	if not is_instance_valid(sprite) or not is_instance_valid(cuarto):
		return Rect2()
	var huella := sprite.get_rect()
	var huella_guardada: Variant = sprite.get_meta("posada_hitbox_rect", huella)
	if typeof(huella_guardada) == TYPE_RECT2:
		huella = huella_guardada
	if sprite.flip_h:
		huella.position.x = -huella.end.x
	var transformacion: Transform2D = cuarto.global_transform.affine_inverse() * sprite.global_transform
	var p0 := transformacion * huella.position
	var p1 := transformacion * Vector2(huella.end.x, huella.position.y)
	var p2 := transformacion * huella.end
	var p3 := transformacion * Vector2(huella.position.x, huella.end.y)
	var minimo := Vector2(minf(minf(p0.x, p1.x), minf(p2.x, p3.x)), minf(minf(p0.y, p1.y), minf(p2.y, p3.y)))
	var maximo := Vector2(maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x)), maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y)))
	return Rect2(minimo, maximo - minimo)


static func validar_rectangulo_mueble_posada(candidato: Rect2, limites: Rect2, obstaculos: Array[Rect2], zona_paso: Rect2, margen: float = 12.0, separacion: float = 4.0) -> bool:
	if candidato.size.x <= 0.0 or candidato.size.y <= 0.0:
		return false
	var area_util := Rect2(limites.position + Vector2(margen, margen), limites.size - Vector2(margen * 2.0, margen * 2.0))
	if area_util.size.x <= 0.0 or area_util.size.y <= 0.0:
		return false
	if candidato.position.x < area_util.position.x or candidato.position.y < area_util.position.y:
		return false
	if candidato.end.x > area_util.end.x or candidato.end.y > area_util.end.y:
		return false
	if zona_paso.size.x > 0.0 and zona_paso.size.y > 0.0 and candidato.intersects(zona_paso):
		return false
	var candidato_ampliado := candidato.grow(separacion * 0.5)
	for obstaculo in obstaculos:
		if obstaculo.size.x <= 0.0 or obstaculo.size.y <= 0.0:
			continue
		if candidato_ampliado.intersects(obstaculo.grow(separacion * 0.5)):
			return false
	return true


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
func _obtener_estado_posada() -> Dictionary:
	var estado_variant: Variant = GameState.world_state.flags.get(POSADA_FLAG, {})
	if estado_variant is Dictionary:
		return (estado_variant as Dictionary).duplicate(true)
	return {}


func _obtener_nivel_ampliacion_posada() -> int:
	var estado := _obtener_estado_posada()
	return clampi(int(estado.get("nivel_ampliacion", 0)), 0, POSADA_MAX_NIVEL_AMPLIACION)


static func calcular_geometria_expansion_posada(dimensiones_base: Vector2, nivel: int) -> Dictionary:
	var nivel_validado := clampi(nivel, 0, POSADA_MAX_NIVEL_AMPLIACION)
	var extra := float(nivel_validado) * POSADA_ALTO_EXTRA_POR_NIVEL
	var dimensiones := Vector2(maxf(16.0, dimensiones_base.x), maxf(16.0, dimensiones_base.y) + extra)
	var desplazamiento := Vector2(0.0, -extra * 0.5)
	return {
		"dimensiones": dimensiones,
		"desplazamiento": desplazamiento,
		"limites": Rect2(desplazamiento - dimensiones * 0.5, dimensiones)
	}


static func resolver_posicion_arrastre_mueble_posada(
	posicion_original: Vector2,
	posicion_propuesta: Vector2,
	posicion_valida: bool
) -> Vector2:
	return posicion_propuesta if posicion_valida else posicion_original


func _obtener_limites_habitacion_posada() -> Rect2:
	var nivel := _obtener_nivel_ampliacion_posada()
	var extra := float(nivel) * POSADA_ALTO_EXTRA_POR_NIVEL
	return Rect2(Vector2(75.0, -245.0 - extra), Vector2(260.0, 200.0 + extra))


func _actualizar_geometria_exterior_posada(cuarto: Node2D) -> void:
	var geometria := calcular_geometria_expansion_posada(
		_obtener_dimensiones_interior("posada"),
		_obtener_nivel_ampliacion_posada()
	)
	var dimensiones: Vector2 = geometria["dimensiones"]
	var desplazamiento: Vector2 = geometria["desplazamiento"]
	_interior_ancho_actual = dimensiones.x
	_interior_alto_actual = dimensiones.y
	_interior_centro_y_actual = desplazamiento.y

	var acabado := cuarto.get_node_or_null("AcabadoInterior")
	if is_instance_valid(acabado):
		acabado.call("configurar", "posada", dimensiones, "posada")
		acabado.position = desplazamiento

	var mitad := dimensiones * 0.5
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionNorte",
		Vector2(0.0, desplazamiento.y - mitad.y - 4.0),
		Vector2(dimensiones.x + 16.0, 16.0)
	)
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionOeste",
		Vector2(-mitad.x - 4.0, desplazamiento.y),
		Vector2(16.0, dimensiones.y + 16.0)
	)
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionEste",
		Vector2(mitad.x + 4.0, desplazamiento.y),
		Vector2(16.0, dimensiones.y + 16.0)
	)
	if is_instance_valid(_camara_interior) and _camara_interior.is_current():
		_aplicar_limites_camara_interior()


func _actualizar_colision_perimetro_posada(
	cuarto: Node2D,
	nombre: String,
	posicion: Vector2,
	dimensiones: Vector2
) -> void:
	var cuerpo := cuarto.get_node_or_null(NodePath(nombre)) as StaticBody2D
	if not is_instance_valid(cuerpo):
		return
	var forma := cuerpo.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not is_instance_valid(forma):
		return
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = dimensiones
	cuerpo.position = posicion
	forma.shape = rectangulo


func _comprar_ampliacion_posada() -> void:
	var nivel := _obtener_nivel_ampliacion_posada()
	if nivel >= POSADA_MAX_NIVEL_AMPLIACION:
		return
	var coste := POSADA_COSTES_AMPLIACION[nivel]
	if not GameState.modificar_dinero(-coste):
		Events.notification_pushed.emit("No tienes suficientes monedas para ampliar la habitación.")
		return
	var estado := _obtener_estado_posada()
	estado["nivel_ampliacion"] = nivel + 1
	_guardar_estado_posada(estado)
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if is_instance_valid(cuarto):
		_reconstruir_muros_habitacion_posada(cuarto)
		_actualizar_geometria_exterior_posada(cuarto)
	Events.notification_pushed.emit("Tu habitación ahora tiene más espacio.")
	_mostrar_menu_posada("ampliar")


func _reconstruir_muros_habitacion_posada(cuarto: Node2D) -> void:
	for nombre in [
		"HabitacionMuroFondo_205", "HabitacionMuroFondo_205Visual",
		"HabitacionMuroLateralO_205", "HabitacionMuroLateralO_205Visual",
		"HabitacionMuroLateralE_205", "HabitacionMuroLateralE_205Visual"
	]:
		var muro := cuarto.get_node_or_null(NodePath(nombre))
		if is_instance_valid(muro):
			cuarto.remove_child(muro)
			muro.queue_free()
	var limites := _obtener_limites_habitacion_posada()
	var puerta_y := -45.0
	var fondo_y := limites.position.y
	var alto := limites.size.y
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroFondo_205", Vector2(205.0, fondo_y), Vector2(260.0, 20.0))
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralO_205", Vector2(75.0, (fondo_y + puerta_y) * 0.5), Vector2(20.0, alto))
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralE_205", Vector2(335.0, (fondo_y + puerta_y) * 0.5), Vector2(20.0, alto))


func _posada_habitacion_comprada() -> bool:
	var estado := _obtener_estado_posada()
	# La habitación del jugador forma parte de su inicio de partida.
	return bool(estado.get("habitacion_propia", false)) or bool(estado.get("habitacion_alquilada", false))


func _asegurar_habitacion_posada_gratuita() -> void:
	var estado := _obtener_estado_posada()
	if bool(estado.get("habitacion_propia", false)) or bool(estado.get("habitacion_alquilada", false)):
		return

	# Toda partida recibe automáticamente la habitación. El primer periodo
	# completo de 30 días no genera deuda ni requiere una compra en recepción.
	estado["habitacion_alquilada"] = true
	estado["primer_mes_gratis"] = true
	estado["alquiler_deuda"] = 0
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual >= 0:
		estado["inicio_alquiler_dia"] = dia_actual
		estado["proximo_cobro_dia"] = dia_actual + 30
		estado.erase("proximo_cobro_pendiente")
	else:
		# El reloj puede terminar de restaurarse después de crear la zona.
		# El primer cambio de día fijará el inicio sin cobrar días inexistentes.
		estado["proximo_cobro_pendiente"] = true
	_guardar_estado_posada(estado)


func iniciar_en_habitacion_jugador() -> bool:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return false

	_asegurar_habitacion_posada_gratuita()
	if _interior_activo and _entrada_interior_id != "posada":
		_salir_del_interior()
	if not _interior_activo:
		_entrar_al_interior({
			"id": "posada",
			"nombre": "Posada",
			"tipo": "posada",
			"pos": Vector2(360, -53)
		})
	if not _interior_activo:
		return false

	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	_jugador.global_position = cuarto.to_global(_obtener_posicion_cama_posada(cuarto))
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO
	return true


func _obtener_posicion_cama_posada(cuarto: Node2D) -> Vector2:
	var cama := cuarto.get_node_or_null("CamaHabitacionPropia") as Sprite2D
	return cama.position if is_instance_valid(cama) else Vector2(180.0, -190.0)


func reaparecer_jugador_en_habitacion(jugador: Node = null) -> bool:
	if is_instance_valid(jugador) and jugador is Node2D:
		_jugador = jugador as Node2D
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return false

	if not iniciar_en_habitacion_jugador():
		return false
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	var punto_cama := cuarto.to_global(_obtener_posicion_cama_posada(cuarto))
	if _jugador.has_method("reaparecer_en_red"):
		_jugador.call("reaparecer_en_red", punto_cama)
	else:
		_jugador.global_position = punto_cama
		if _jugador is CharacterBody2D:
			(_jugador as CharacterBody2D).velocity = Vector2.ZERO
	GameState.world_state.flags["zona_actual_tipo"] = "reino_torres"
	GameState.player_state.position = punto_cama
	GameState.player_state.position_valida = true
	return true


func _conectar_calendario_posada() -> void:
	var main := get_tree().root.find_child("Main", true, false)
	if not is_instance_valid(main):
		return
	_atmosfera_posada = main.get_node_or_null("Systems/WorldAtmosphere") as WorldAtmosphere
	if not is_instance_valid(_atmosfera_posada):
		return
	if not _atmosfera_posada.dia_cambiado.is_connected(_al_cambiar_dia_posada):
		_atmosfera_posada.dia_cambiado.connect(_al_cambiar_dia_posada)
	_asegurar_habitacion_posada_gratuita()
	_procesar_cobro_posada()


func _obtener_dia_mundo_absoluto() -> int:
	if not is_instance_valid(_atmosfera_posada):
		return -1
	var tiempo: Dictionary = _atmosfera_posada.obtener_tiempo()
	var dias_por_anio := int(_atmosfera_posada.dias_por_anio)
	if not bool(tiempo.get("calendario_cargado", false)) or dias_por_anio <= 0:
		return -1
	return int(_atmosfera_posada.anio) * dias_por_anio + int(_atmosfera_posada.dia_del_anio)


func _al_cambiar_dia_posada(_dia_del_anio: int, _anio: int) -> void:
	_procesar_cobro_posada()


func _procesar_cobro_posada() -> void:
	var estado := _obtener_estado_posada()
	if not bool(estado.get("habitacion_alquilada", false)):
		return
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual < 0:
		return

	if bool(estado.get("proximo_cobro_pendiente", false)):
		estado["inicio_alquiler_dia"] = dia_actual
		estado["proximo_cobro_dia"] = dia_actual + 30
		estado["proximo_cobro_pendiente"] = false
		_guardar_estado_posada(estado)
		return

	var proximo_cobro := int(estado.get("proximo_cobro_dia", dia_actual + 30))
	var deuda := maxi(0, int(estado.get("alquiler_deuda", 0)))
	var nuevo_cobro := false
	while proximo_cobro <= dia_actual:
		deuda += POSADA_COSTE_HABITACION
		proximo_cobro += 30
		nuevo_cobro = true

	if nuevo_cobro:
		estado["proximo_cobro_dia"] = proximo_cobro
		estado["alquiler_deuda"] = deuda

	var pago_realizado := false
	if deuda > 0 and GameState.obtener_dinero() >= deuda:
		if GameState.modificar_dinero(-deuda):
			Events.notification_pushed.emit("Alquiler de la Posada pagado: %d monedas." % deuda)
			deuda = 0
			pago_realizado = true
			estado["alquiler_deuda"] = 0
	elif nuevo_cobro:
		Events.notification_pushed.emit(
			"El alquiler de %d monedas quedó pendiente. Se cobrará cuando tengas fondos."
			% deuda
		)

	if nuevo_cobro or pago_realizado:
		_guardar_estado_posada(estado)


func _guardar_estado_posada(estado: Dictionary) -> void:
	GameState.world_state.flags[POSADA_FLAG] = estado.duplicate(true)
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _crear_interfaz_posada() -> void:
	if is_instance_valid(_menu_posada_layer):
		return
	_menu_posada_layer = CanvasLayer.new()
	_menu_posada_layer.name = "InterfazPosada"
	_menu_posada_layer.layer = 45
	get_tree().root.add_child(_menu_posada_layer)

	var raiz := Control.new()
	raiz.name = "Raiz"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_posada_layer.add_child(raiz)

	var centrador := CenterContainer.new()
	centrador.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centrador)

	_menu_posada_panel = PanelContainer.new()
	_menu_posada_panel.name = "PanelPosada"
	_menu_posada_panel.custom_minimum_size = Vector2(310, 0)
	_menu_posada_panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(_menu_posada_panel, false)
	centrador.add_child(_menu_posada_panel)

	var margen_posada := MarginContainer.new()
	margen_posada.add_theme_constant_override("margin_left", 14)
	margen_posada.add_theme_constant_override("margin_top", 12)
	margen_posada.add_theme_constant_override("margin_right", 14)
	margen_posada.add_theme_constant_override("margin_bottom", 12)
	_menu_posada_panel.add_child(margen_posada)

	_menu_posada_contenido = VBoxContainer.new()
	_menu_posada_contenido.add_theme_constant_override("separation", 8)
	_menu_posada_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen_posada.add_child(_menu_posada_contenido)


func _crear_boton_posada(texto: String, accion: Callable, deshabilitado: bool = false) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(270, 38)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = deshabilitado
	boton.pressed.connect(accion)
	PIXEL_UI_THEME.apply(boton, false)
	_menu_posada_contenido.add_child(boton)
	return boton


func _mostrar_menu_posada(vista: String = "principal") -> void:
	_crear_interfaz_posada()
	if not is_instance_valid(_menu_posada_contenido):
		return
	_menu_posada_vista = vista
	for hijo in _menu_posada_contenido.get_children():
		hijo.queue_free()

	var panel_estado := PanelContainer.new()
	panel_estado.name = "EstadoPosada"
	panel_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fondo_estado: StyleBoxTexture = PIXEL_UI_THEME.button_surface_style()
	if fondo_estado != null:
		panel_estado.add_theme_stylebox_override("panel", fondo_estado)
	_menu_posada_contenido.add_child(panel_estado)

	_menu_posada_estado = Label.new()
	_menu_posada_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_posada_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_posada_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_estado.add_child(_menu_posada_estado)

	var estado := _obtener_estado_posada()
	var es_propietario_permanente := bool(estado.get("habitacion_propia", false))
	var tiene_habitacion := es_propietario_permanente or bool(estado.get("habitacion_alquilada", false))

	match vista:
		"principal":
			if es_propietario_permanente:
				_menu_posada_estado.text = "Tu habitación es propia y permanente. Está al final del pasillo, a la derecha.\nCama: descanso nocturno · Cofre: almacenamiento · Escritorio: calendario."
				_crear_boton_posada("Tienda de muebles", Callable(self, "_mostrar_menu_posada").bind("muebles"))
				_crear_boton_posada("Ampliar habitación", Callable(self, "_mostrar_menu_posada").bind("ampliar"))
			elif tiene_habitacion:
				var dia_actual := _obtener_dia_mundo_absoluto()
				var dias_restantes := maxi(0, int(estado.get("proximo_cobro_dia", dia_actual + 30)) - dia_actual) if dia_actual >= 0 else 30
				var deuda := maxi(0, int(estado.get("alquiler_deuda", 0)))
				_menu_posada_estado.text = "Tu habitación está disponible. El primer mes fue gratuito; después cuesta 100 monedas cada 30 días. Próximo cobro en %d días.\nCama: descanso nocturno · Cofre: almacenamiento · Escritorio: calendario." % dias_restantes
				if deuda > 0:
					_menu_posada_estado.text += "\nAlquiler pendiente: %d monedas." % deuda
				_crear_boton_posada("Tienda de muebles", Callable(self, "_mostrar_menu_posada").bind("muebles"))
				_crear_boton_posada("Ampliar habitación", Callable(self, "_mostrar_menu_posada").bind("ampliar"))
			else:
				_menu_posada_estado.text = "La habitación central está disponible. El primer mes es gratis; después el alquiler cuesta 100 monedas cada 30 días."
		"comprar":
			_menu_posada_estado.text = "Recorre el pasillo de la derecha y alquila la habitación central. El primer mes es gratuito."
		"muebles":
			if not tiene_habitacion:
				_menu_posada_estado.text = "Primero debes alquilar tu habitación en el pasillo."
			else:
				_menu_posada_estado.text = "Muebles para tu habitación."
				_menu_posada_panel.custom_minimum_size = Vector2(660, 0)
				_construir_tienda_muebles_posada()
		"ampliar":
			var nivel_ampliacion := _obtener_nivel_ampliacion_posada()
			if nivel_ampliacion >= POSADA_MAX_NIVEL_AMPLIACION:
				_menu_posada_estado.text = "Tu habitación ya alcanzó su tamaño máximo."
			else:
				var coste := POSADA_COSTES_AMPLIACION[nivel_ampliacion]
				_menu_posada_estado.text = "Nivel actual: %d/%d. La ampliación añade 80 píxeles de profundidad y conserva tus muebles. Coste: %d monedas." % [nivel_ampliacion, POSADA_MAX_NIVEL_AMPLIACION, coste]
				_crear_boton_posada("Ampliar por %d monedas" % coste, Callable(self, "_comprar_ampliacion_posada"), GameState.obtener_dinero() < coste)

	if vista != "muebles":
		_menu_posada_panel.custom_minimum_size = Vector2(310, 0)
	var barra_posada := HBoxContainer.new()
	barra_posada.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_posada.alignment = BoxContainer.ALIGNMENT_END
	var cerrar_posada := Button.new()
	cerrar_posada.text = "×"
	cerrar_posada.custom_minimum_size = Vector2(32, 32)
	cerrar_posada.pressed.connect(_cerrar_menu_posada)
	barra_posada.add_child(cerrar_posada)
	PIXEL_UI_THEME.apply(cerrar_posada, false)
	_menu_posada_contenido.add_child(barra_posada)
	_menu_posada_contenido.move_child(barra_posada, 0)
	_menu_posada_layer.visible = true
	call_deferred("_ajustar_panel_posada")


func _ajustar_panel_posada() -> void:
	if is_instance_valid(_menu_posada_panel) and _menu_posada_panel.is_inside_tree():
		MENU_LAYOUT.vigilar_panel_centrado(_menu_posada_panel, 18.0)


func _obtener_textura_mueble_posada(mueble_id: String) -> Texture2D:
	match mueble_id:
		"mesa": return MUEBLE_MESA
		"silla": return MUEBLE_SILLA_FRENTE
		"armario": return MUEBLE_ARMARIO
		"cofre": return MUEBLE_COFRE
		"escritorio": return MUEBLE_MESA_DOCUMENTOS
		"cocina": return MUEBLE_COCINA
	return null


func _construir_tienda_muebles_posada() -> void:
	var layout: Dictionary = MENU_LAYOUT.crear_selector_dos_paneles(_menu_posada_contenido, 176.0, 270.0, 8)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer
	var grupo := ButtonGroup.new()
	var seleccion_valida := false
	for mueble: Dictionary in POSADA_CATALOGO_MUEBLES:
		var id := str(mueble.get("id", ""))
		if id == "cocina":
			continue # La cocina se compra exclusivamente en la Forja.
		var seleccionado := id == _posada_mueble_seleccionado
		seleccion_valida = seleccion_valida or seleccionado
		var boton: Button = MENU_LAYOUT.crear_boton_sprite(_obtener_textura_mueble_posada(id), seleccionado, Vector2(58, 58))
		boton.button_group = grupo
		boton.pressed.connect(_seleccionar_mueble_posada.bind(id))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
	var fondo_seccion: StyleBoxTexture = PIXEL_UI_THEME.floating_surface_style()
	if fondo_seccion != null:
		(layout["list_panel"] as PanelContainer).add_theme_stylebox_override("panel", fondo_seccion.duplicate())
		(layout["detail_panel"] as PanelContainer).add_theme_stylebox_override("panel", fondo_seccion.duplicate())
	if not seleccion_valida and not POSADA_CATALOGO_MUEBLES.is_empty():
		_posada_mueble_seleccionado = str(POSADA_CATALOGO_MUEBLES[0].get("id", "mesa"))
	_mostrar_detalle_mueble_posada(detalle)


func _seleccionar_mueble_posada(mueble_id: String) -> void:
	_posada_mueble_seleccionado = mueble_id
	_mostrar_menu_posada("muebles")


func _mostrar_detalle_mueble_posada(detalle: VBoxContainer) -> void:
	for hijo in detalle.get_children():
		hijo.queue_free()
	var definicion: Dictionary = {}
	for mueble: Dictionary in POSADA_CATALOGO_MUEBLES:
		if str(mueble.get("id", "")) == _posada_mueble_seleccionado:
			definicion = mueble
			break
	if definicion.is_empty():
		return
	var imagen := TextureRect.new()
	imagen.texture = _obtener_textura_mueble_posada(_posada_mueble_seleccionado)
	imagen.custom_minimum_size = Vector2(0, 148)
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detalle.add_child(imagen)
	var nombre := Label.new()
	nombre.text = str(definicion.get("nombre", "Mueble"))
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(nombre)
	var estado := _obtener_estado_posada()
	var info := Label.new()
	info.text = "%d monedas\nEn propiedad: %d" % [int(definicion.get("precio", 0)), _obtener_stock_mueble_posada(_posada_mueble_seleccionado)]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(info)
	var comprar := Button.new()
	comprar.text = "Comprar"
	comprar.custom_minimum_size = Vector2(0, 36)
	comprar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comprar.disabled = GameState.obtener_dinero() < int(definicion.get("precio", 0))
	comprar.pressed.connect(_comprar_mueble_posada.bind(_posada_mueble_seleccionado))
	detalle.add_child(comprar)
	PIXEL_UI_THEME.apply(comprar, false)


func _cerrar_menu_posada() -> void:
	if is_instance_valid(_menu_posada_layer):
		_menu_posada_layer.visible = false


func _comprar_mueble_posada(mueble_id: String) -> void:
	var precio := -1
	for mueble: Dictionary in POSADA_CATALOGO_MUEBLES:
		if str(mueble.get("id", "")) == mueble_id:
			precio = int(mueble.get("precio", -1))
			break
	if precio < 0:
		push_warning("Posada: intento de compra con un mueble desconocido: " + mueble_id)
		return
	if not GameState.modificar_dinero(-precio):
		if is_instance_valid(_menu_posada_estado):
			_menu_posada_estado.text = "No tienes suficientes monedas."
		return
	var estado := _obtener_estado_posada()
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	_guardar_estado_posada(estado)
	if is_instance_valid(_menu_posada_estado):
		_menu_posada_estado.text = "Compraste: " + mueble_id.capitalize() + ". Ya está disponible para colocar."
	_mostrar_menu_posada("muebles")


func _agregar_muro_pasillo_posada(padre: Node, nombre: String, posicion: Vector2, dimensiones: Vector2) -> void:
	var textura := load("res://assets/tilesets/Muro Madera Oscuro.png") as Texture2D
	if textura != null:
		var sprite := Sprite2D.new()
		sprite.name = nombre + "Visual"
		sprite.texture = textura
		sprite.centered = true
		sprite.position = posicion
		sprite.region_enabled = true
		sprite.region_rect = Rect2(Vector2.ZERO, dimensiones + Vector2(2.0, 2.0))
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = -8
		padre.add_child(sprite)
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	cuerpo.position = posicion
	var forma := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = dimensiones
	forma.shape = rectangulo
	cuerpo.add_child(forma)
	padre.add_child(cuerpo)


func _construir_pasillo_posada(cuarto: Node2D) -> void:
	# Distribución compacta: recepción al oeste, tres cuartos al norte y
	# corredor corto frente a las puertas.
	# Se conserva libre el tramo x=-12..132 para llegar a la salida del vestíbulo.
	_agregar_muro_pasillo_posada(cuarto, "PasilloMuroSur", Vector2(322.0, 55.0), Vector2(380.0, 20.0))
	_agregar_muro_pasillo_posada(cuarto, "PasilloMuroEste", Vector2(502.0, 5.0), Vector2(20.0, 110.0))
	var nivel_ampliacion := _obtener_nivel_ampliacion_posada()
	for centro_x: float in [0.0, 205.0, 410.0]:
		var es_habitacion_propia := centro_x == 205.0
		var ancho_habitacion := 190.0
		var alto_habitacion := 200.0
		var y_puerta := -45.0
		if es_habitacion_propia:
			ancho_habitacion = 260.0
			alto_habitacion += float(nivel_ampliacion) * POSADA_ALTO_EXTRA_POR_NIVEL
		var y_fondo := y_puerta - alto_habitacion
		var y_centro := (y_fondo + y_puerta) * 0.5
		var mitad_ancho := ancho_habitacion / 2.0
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroFondo_%d" % int(centro_x), Vector2(centro_x, y_fondo), Vector2(ancho_habitacion, 20.0))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralO_%d" % int(centro_x), Vector2(centro_x - mitad_ancho, y_centro), Vector2(20.0, alto_habitacion))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralE_%d" % int(centro_x), Vector2(centro_x + mitad_ancho, y_centro), Vector2(20.0, alto_habitacion))
		var ancho_muro_inferior := 70.0
		var desplazamiento_muro_inferior := 60.0
		if es_habitacion_propia:
			desplazamiento_muro_inferior = 95.0
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroInferiorO_%d" % int(centro_x), Vector2(centro_x - desplazamiento_muro_inferior, y_puerta), Vector2(ancho_muro_inferior, 20.0))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroInferiorE_%d" % int(centro_x), Vector2(centro_x + desplazamiento_muro_inferior, y_puerta), Vector2(ancho_muro_inferior, 20.0))
		var puerta := StaticBody2D.new()
		puerta.name = "PuertaHabitacionPropia" if es_habitacion_propia else "PuertaHabitacion_%d" % int(centro_x)
		puerta.position = Vector2(centro_x, y_puerta)
		var forma_puerta := CollisionShape2D.new()
		forma_puerta.name = "CollisionShape2D"
		var rect_puerta := RectangleShape2D.new()
		rect_puerta.size = Vector2(110.0, 20.0)
		forma_puerta.shape = rect_puerta
		puerta.add_child(forma_puerta)
		var visual_puerta := Sprite2D.new()
		visual_puerta.name = "PuertaVisual"
		visual_puerta.texture = MUEBLE_PUERTA
		visual_puerta.centered = true
		visual_puerta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visual_puerta.z_index = -7
		puerta.add_child(visual_puerta)
		cuarto.add_child(puerta)

	# Cuartos de huéspedes: mobiliario agrupado sin invadir el corredor.
	_agregar_sprite_mueble(cuarto, "CamaHuespedOeste", MUEBLE_CAMA, Vector2(-28.0, -200.0), Vector2(1.2, 1.2), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHuespedOeste", MUEBLE_ARMARIO, Vector2(43.0, -200.0), Vector2(0.85, 0.85), 1)
	_agregar_sprite_mueble(cuarto, "CofreHuespedOeste", MUEBLE_COFRE, Vector2(-28.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "MesaHuespedOeste", MUEBLE_MESA, Vector2(43.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "SillaHuespedOeste", MUEBLE_SILLA_FRENTE, Vector2(43.0, -80.0), Vector2(0.75, 0.75), 1)
	# Habitación del jugador, centrada en x=240.
	_agregar_sprite_mueble(cuarto, "CamaHabitacionPropia", MUEBLE_CAMA, Vector2(132.0, -185.0), Vector2(1.25, 1.25), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHabitacionPropia", MUEBLE_ARMARIO, Vector2(280.0, -185.0), Vector2(1.0, 1.0), 1)
	_agregar_sprite_mueble(cuarto, "CofreHabitacionPropia", MUEBLE_COFRE, Vector2(130.0, -110.0), Vector2(0.95, 0.95), 1)
	_agregar_sprite_mueble(cuarto, "EscritorioHabitacionPropia", MUEBLE_MESA_DOCUMENTOS, Vector2(280.0, -110.0), Vector2(0.88, 0.88), 1)
	_agregar_sprite_mueble(cuarto, "SillaHabitacionPropia", MUEBLE_SILLA_FRENTE, Vector2(280.0, -76.0), Vector2(0.82, 0.82), 1)
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionCamaJugador", Vector2(132.0, -155.0), "cama")
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionCofreJugador", Vector2(130.0, -110.0), "cofre")
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionEscritorioJugador", Vector2(280.0, -110.0), "calendario")
	(cuarto.get_node("CofreHabitacionPropia") as Sprite2D).set_meta("posada_interaccion_node", "InteraccionCofreJugador")
	(cuarto.get_node("EscritorioHabitacionPropia") as Sprite2D).set_meta("posada_interaccion_node", "InteraccionEscritorioJugador")
	_agregar_objetivo_habitacion_posada(
		cuarto,
		"ObjetivoAbrirPuertaHabitacion",
		Vector2(205.0, -45.0),
		"Abrir puerta",
		Callable(self, "_puede_abrir_puerta_habitacion_posada"),
		Callable(self, "_interactuar_abrir_puerta_habitacion_posada")
	)
	if bool(_obtener_estado_posada().get("puerta_habitacion_abierta", false)):
		_abrir_puerta_habitacion_jugador(cuarto, false)
	_agregar_sprite_mueble(cuarto, "CamaHuespedEste", MUEBLE_CAMA, Vector2(382.0, -200.0), Vector2(1.2, 1.2), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHuespedEste", MUEBLE_ARMARIO, Vector2(453.0, -200.0), Vector2(0.85, 0.85), 1)
	_agregar_sprite_mueble(cuarto, "CofreHuespedEste", MUEBLE_COFRE, Vector2(382.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "MesaHuespedEste", MUEBLE_MESA, Vector2(453.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "SillaHuespedEste", MUEBLE_SILLA_FRENTE, Vector2(453.0, -80.0), Vector2(0.75, 0.75), 1)
	_aplicar_muebles_retirados_posada(cuarto)
	_reconstruir_muebles_adicionales_posada(cuarto)
	_aplicar_posiciones_muebles_posada(cuarto)
	# Al volver a cargar una partida ampliada, el suelo, el perímetro
	# exterior y sus colisiones deben recuperar el mismo volumen que el cuarto.
	if _obtener_nivel_ampliacion_posada() > 0:
		_actualizar_geometria_exterior_posada(cuarto)


func _crear_control_editor_posada() -> void:
	if is_instance_valid(_posada_editor_layer):
		_posada_editor_layer.queue_free()
	_posada_editor_layer = CanvasLayer.new()
	_posada_editor_layer.name = "EditorHabitacionPosada"
	_posada_editor_layer.layer = 90
	add_child(_posada_editor_layer)
	var raiz := Control.new()
	raiz.name = "Controles"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_posada_editor_layer.add_child(raiz)
	_posada_editor_boton = Button.new()
	_posada_editor_boton.name = "EditarHabitacion"
	_posada_editor_boton.text = "Editar habitación"
	_posada_editor_boton.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_posada_editor_boton.offset_left = 18.0
	_posada_editor_boton.offset_top = 18.0
	_posada_editor_boton.offset_right = 190.0
	_posada_editor_boton.offset_bottom = 58.0
	_posada_editor_boton.mouse_filter = Control.MOUSE_FILTER_STOP
	_posada_editor_boton.pressed.connect(_alternar_modo_edicion_posada)
	raiz.add_child(_posada_editor_boton)
	PIXEL_UI_THEME.apply(_posada_editor_boton, false)
	_crear_panel_inventario_muebles_posada(raiz)


func _crear_panel_inventario_muebles_posada(raiz: Control) -> void:
	_posada_editor_panel = PanelContainer.new()
	_posada_editor_panel.name = "InventarioMueblesPosada"
	_posada_editor_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_posada_editor_panel.offset_left = 18.0
	_posada_editor_panel.offset_right = 218.0
	_posada_editor_panel.offset_top = -190.0
	_posada_editor_panel.offset_bottom = 190.0
	_posada_editor_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_posada_editor_panel.visible = false
	_posada_editor_panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(_posada_editor_panel, false)
	raiz.add_child(_posada_editor_panel)
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 8)
	margen.add_theme_constant_override("margin_top", 8)
	margen.add_theme_constant_override("margin_right", 8)
	margen.add_theme_constant_override("margin_bottom", 8)
	_posada_editor_panel.add_child(margen)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	margen.add_child(columna)
	var titulo := Label.new()
	titulo.text = "Muebles guardados"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(titulo)
	var ayuda := Label.new()
	ayuda.text = "Clic para colocar · clic derecho para guardar"
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda.add_theme_font_size_override("font_size", 10)
	columna.add_child(ayuda)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columna.add_child(scroll)
	_posada_editor_lista = VBoxContainer.new()
	_posada_editor_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_posada_editor_lista.add_theme_constant_override("separation", 5)
	scroll.add_child(_posada_editor_lista)
	_actualizar_panel_muebles_posada()


func _alternar_modo_edicion_posada() -> void:
	if _posada_editor_activo:
		_salir_modo_edicion_posada()
	else:
		_entrar_modo_edicion_posada()


func _entrar_modo_edicion_posada() -> void:
	if _posada_editor_activo or not _interior_activo or _entrada_interior_id != "posada":
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto) or not is_instance_valid(_jugador):
		return
	var posicion_jugador_local := cuarto.to_local(_jugador.global_position)
	if not _obtener_limites_habitacion_posada().has_point(posicion_jugador_local):
		return
	_posada_editor_activo = true
	_posada_editor_fisica_original = _jugador.is_physics_processing()
	_posada_editor_input_original = _jugador.is_processing_input()
	_posada_editor_unhandled_original = _jugador.is_processing_unhandled_input()
	_jugador.set_physics_process(false)
	_jugador.set_process_input(false)
	_jugador.set_process_unhandled_input(false)
	_jugador.visible = false
	_posada_editor_camera = get_viewport().get_camera_2d()
	if is_instance_valid(_posada_editor_camera):
		_posada_editor_camera_pos_original = _posada_editor_camera.global_position
		_posada_editor_zoom_original = _posada_editor_camera.zoom
		var limites_habitacion := _obtener_limites_habitacion_posada()
		_posada_editor_camera.global_position = cuarto.to_global(limites_habitacion.position + limites_habitacion.size * 0.5)
		_posada_editor_camera.zoom = Vector2(1.15, 1.15)
		_posada_editor_camera.reset_smoothing()
	if is_instance_valid(_posada_editor_boton):
		_posada_editor_boton.text = "Guardar habitación"
	if is_instance_valid(_posada_editor_panel):
		_posada_editor_panel.visible = true
	_actualizar_panel_muebles_posada()
	Events.notification_pushed.emit("Arrastra los muebles para moverlos. Clic derecho sobre uno para guardarlo en el panel izquierdo.")


func _salir_modo_edicion_posada() -> void:
	if not _posada_editor_activo:
		return
	_cancelar_seleccion_mueble_posada()
	_guardar_posiciones_muebles_posada()
	_posada_editor_activo = false
	if is_instance_valid(_jugador):
		_jugador.visible = true
		_jugador.set_physics_process(_posada_editor_fisica_original)
		_jugador.set_process_input(_posada_editor_input_original)
		_jugador.set_process_unhandled_input(_posada_editor_unhandled_original)
	if is_instance_valid(_posada_editor_camera):
		_posada_editor_camera.global_position = _posada_editor_camera_pos_original
		_posada_editor_camera.zoom = _posada_editor_zoom_original
		_posada_editor_camera.reset_smoothing()
	_posada_editor_camera = null
	if is_instance_valid(_posada_editor_boton):
		_posada_editor_boton.text = "Editar habitación"
	if is_instance_valid(_posada_editor_panel):
		_posada_editor_panel.visible = false
	if not GameState.active_save_id.is_empty():
		GameState.call_deferred("guardar_partida")
	Events.notification_pushed.emit("Distribución de la habitación guardada.")


func _input(event: InputEvent) -> void:
	if not _posada_editor_activo:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_salir_modo_edicion_posada()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton:
		return
	var raton := event as InputEventMouseButton
	# El botón de guardar debe seguir recibiendo su propio clic; el resto de
	# los eventos se capturan aquí antes de que otros controles de la HUD
	# puedan consumirlos y bloquear el arrastre de los sprites del mundo.
	if is_instance_valid(_posada_editor_boton) and _posada_editor_boton.visible:
		if _posada_editor_boton.get_global_rect().has_point(raton.position):
			return
	if is_instance_valid(_posada_editor_panel) and _posada_editor_panel.visible:
		if _posada_editor_panel.get_global_rect().has_point(raton.position):
			return
	if raton.button_index == MOUSE_BUTTON_RIGHT and raton.pressed:
		if is_instance_valid(_posada_editor_mueble):
			_cancelar_seleccion_mueble_posada()
		else:
			var mueble_bajo_cursor := _buscar_mueble_posada_bajo_cursor()
			if is_instance_valid(mueble_bajo_cursor):
				_retirar_mueble_posada(mueble_bajo_cursor)
		get_viewport().set_input_as_handled()
		return
	if raton.button_index != MOUSE_BUTTON_LEFT:
		return
	if raton.pressed:
		if not is_instance_valid(_posada_editor_mueble):
			var encontrado := _buscar_mueble_posada_bajo_cursor()
			if is_instance_valid(encontrado):
				_seleccionar_mueble_posada_editor(encontrado)
	else:
		if is_instance_valid(_posada_editor_mueble) and _posada_editor_arrastrando:
			_posada_editor_arrastrando = false
			if _validar_posicion_mueble_posada(_posada_editor_mueble):
				_guardar_posiciones_muebles_posada()
				_cancelar_seleccion_mueble_posada(false)
			else:
				# Rechazar la posición deja el mueble exactamente donde estaba y
				# libera la selección para poder volver a arrastrarlo enseguida.
				_posada_editor_mueble.position = resolver_posicion_arrastre_mueble_posada(
					_posada_editor_posicion_original,
					_posada_editor_mueble.position,
					false
				)
				_cancelar_seleccion_mueble_posada(false)
				Events.notification_pushed.emit("Ese lugar está ocupado o fuera de tu habitación.")
	get_viewport().set_input_as_handled()


func _actualizar_vista_editor_posada() -> void:
	if not is_instance_valid(_posada_editor_mueble):
		return
	if _posada_editor_arrastrando:
		_posada_editor_mueble.global_position = get_global_mouse_position() + _posada_editor_offset_cursor
	var valido := _validar_posicion_mueble_posada(_posada_editor_mueble)
	var material := _posada_editor_mueble.material as ShaderMaterial
	if is_instance_valid(material):
		material.set_shader_parameter("outline_color", Color(1.0, 0.82, 0.12, 1.0) if valido else Color(1.0, 0.12, 0.08, 1.0))


func _buscar_mueble_posada_bajo_cursor() -> Sprite2D:
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return null
	var raton := get_global_mouse_position()
	var muebles := _obtener_muebles_editables_posada(cuarto)
	var mejor_mueble: Sprite2D = null
	var mejor_z := -2147483648
	# Los huecos transparentes del sprite no interceptan el clic.
	# Se prioriza el elemento que realmente queda encima en el dibujo.
	for i in range(muebles.size() - 1, -1, -1):
		var sprite := muebles[i]
		if sprite.z_index < mejor_z:
			continue
		var punto_local := sprite.to_local(raton)
		if not sprite.get_rect().has_point(punto_local):
			continue
		if not sprite.is_pixel_opaque(punto_local):
			continue
		if sprite.z_index > mejor_z or mejor_mueble == null:
			mejor_mueble = sprite
			mejor_z = sprite.z_index
	return mejor_mueble


func _obtener_muebles_editables_posada(cuarto: Node2D) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	for hijo in cuarto.get_children():
		if hijo is Sprite2D and hijo.has_meta("posada_mueble_editable") and bool(hijo.get_meta("posada_mueble_editable")):
			resultado.append(hijo as Sprite2D)
	return resultado


func _seleccionar_mueble_posada_editor(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	_posada_editor_mueble = sprite
	_posada_editor_arrastrando = true
	_posada_editor_posicion_original = sprite.position
	_posada_editor_offset_cursor = sprite.global_position - get_global_mouse_position()
	_posada_editor_z_original = sprite.z_index
	sprite.z_index = 20
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 outline_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
void fragment() {
	vec4 tint = COLOR;
	vec4 base = texture(TEXTURE, UV) * tint;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float borde = 0.0;
	borde = max(borde, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	borde = max(borde, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	borde = max(borde, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	borde = max(borde, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	if (base.a < 0.1 && borde > 0.1) {
		COLOR = outline_color * tint.a;
	} else {
		COLOR = base;
	}
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("outline_color", Color(1.0, 0.82, 0.12, 1.0))
	sprite.material = material
	sprite.modulate.a = 0.72


func _cancelar_seleccion_mueble_posada(restaurar: bool = true) -> void:
	if not is_instance_valid(_posada_editor_mueble):
		_posada_editor_mueble = null
		return
	if restaurar:
		_posada_editor_mueble.position = _posada_editor_posicion_original
	_posada_editor_mueble.material = null
	_posada_editor_mueble.modulate = Color.WHITE
	_posada_editor_mueble.z_index = _posada_editor_z_original
	_posada_editor_mueble = null
	_posada_editor_arrastrando = false


func _obtener_muebles_posada_que_ocupan_espacio(cuarto: Node2D) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	for nodo in cuarto.find_children("*", "Sprite2D", true, false):
		if not nodo is Sprite2D:
			continue
		var sprite := nodo as Sprite2D
		if bool(sprite.get_meta("posada_mueble_ocupa_espacio", false)):
			resultado.append(sprite)
	return resultado


func _validar_posicion_mueble_posada(sprite: Sprite2D) -> bool:
	if not is_instance_valid(sprite):
		return false
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	var limites := _obtener_limites_habitacion_posada()
	var candidato := obtener_rectangulo_huella_mueble(sprite, cuarto)
	var obstaculos: Array[Rect2] = []
	for otro in _obtener_muebles_posada_que_ocupan_espacio(cuarto):
		if otro == sprite:
			continue
		obstaculos.append(obtener_rectangulo_huella_mueble(otro, cuarto))
	var zona_paso := Rect2(Vector2(182.0, limites.position.y), Vector2(46.0, limites.size.y))
	return validar_rectangulo_mueble_posada(candidato, limites, obstaculos, zona_paso, POSADA_MARGEN_PARED, POSADA_SEPARACION_MUEBLES)


func _buscar_posicion_libre_mueble_posada(sprite: Sprite2D, preferencia: Vector2) -> bool:
	if not is_instance_valid(sprite):
		return false
	var limites := _obtener_limites_habitacion_posada()
	var candidatos: Array[Vector2] = []
	var y := limites.position.y + POSADA_MARGEN_PARED + 18.0
	while y <= limites.end.y - POSADA_MARGEN_PARED - 18.0:
		var x := limites.position.x + POSADA_MARGEN_PARED + 18.0
		while x <= limites.end.x - POSADA_MARGEN_PARED - 18.0:
			candidatos.append(Vector2(x, y))
			x += POSADA_PASO_COLOCACION
		y += POSADA_PASO_COLOCACION
	candidatos.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(preferencia) < b.distance_squared_to(preferencia)
	)
	var posicion_original := sprite.position
	for candidato in candidatos:
		sprite.position = candidato
		if _validar_posicion_mueble_posada(sprite):
			return true
	sprite.position = posicion_original
	return false


func _aplicar_posiciones_muebles_posada(cuarto: Node2D) -> void:
	var guardadas_variant: Variant = GameState.world_state.flags.get("posada_muebles_posiciones", {})
	if guardadas_variant is Dictionary:
		var guardadas := guardadas_variant as Dictionary
		for nombre in guardadas.keys():
			var sprite := cuarto.get_node_or_null(NodePath(str(nombre))) as Sprite2D
			var posicion_variant: Variant = guardadas[nombre]
			if not is_instance_valid(sprite) or not posicion_variant is Dictionary:
				continue
			var posicion := posicion_variant as Dictionary
			sprite.position = Vector2(float(posicion.get("x", sprite.position.x)), float(posicion.get("y", sprite.position.y)))
	for sprite in _obtener_muebles_editables_posada(cuarto):
		if _validar_posicion_mueble_posada(sprite):
			continue
		var preferencia := sprite.position
		var base_variant: Variant = sprite.get_meta("posada_posicion_base", preferencia)
		var base: Vector2 = preferencia
		if typeof(base_variant) == TYPE_VECTOR2:
			base = base_variant
		sprite.position = base
		if not _validar_posicion_mueble_posada(sprite) and not _buscar_posicion_libre_mueble_posada(sprite, preferencia):
			push_warning("Posada: no se encontró una posición libre para " + sprite.name + "; se conservó su ubicación base.")
	_sincronizar_interacciones_muebles_posada(cuarto)


func _obtener_stock_mueble_posada(mueble_id: String) -> int:
	var estado := _obtener_estado_posada()
	var total := 0
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		if variante is Dictionary:
			total += maxi(0, int((variante as Dictionary).get(mueble_id, 0)))
	return total


func _obtener_stock_muebles_posada() -> Dictionary:
	var resultado: Dictionary = {}
	var estado := _obtener_estado_posada()
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		if variante is Dictionary:
			for id in (variante as Dictionary).keys():
				resultado[str(id)] = maxi(0, int(resultado.get(str(id), 0))) + maxi(0, int((variante as Dictionary).get(id, 0)))
	return resultado


func _actualizar_panel_muebles_posada() -> void:
	if not is_instance_valid(_posada_editor_lista):
		return
	for hijo in _posada_editor_lista.get_children():
		_posada_editor_lista.remove_child(hijo)
		hijo.queue_free()
	var stock := _obtener_stock_muebles_posada()
	var orden := ["mesa", "silla", "cofre", "armario", "escritorio", "cocina"]
	var cantidad_total := 0
	for id in orden:
		var cantidad := maxi(0, int(stock.get(id, 0)))
		if cantidad <= 0:
			continue
		cantidad_total += cantidad
		var boton := Button.new()
		boton.text = "%s  ×%d" % [id.capitalize(), cantidad]
		boton.icon = _obtener_textura_mueble_posada(id)
		boton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.expand_icon = true
		boton.custom_minimum_size = Vector2(176.0, 44.0)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_colocar_mueble_desde_panel.bind(id))
		_posada_editor_lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
	if cantidad_total == 0:
		var vacio := Label.new()
		vacio.text = "No tienes muebles guardados."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_posada_editor_lista.add_child(vacio)


func _escala_mueble_posada(mueble_id: String) -> Vector2:
	match mueble_id:
		"silla": return Vector2(0.82, 0.82)
		"cofre": return Vector2(0.95, 0.95)
		"armario": return Vector2(0.9, 0.9)
		"escritorio": return Vector2(0.88, 0.88)
		_: return Vector2(0.9, 0.9)


func _crear_mueble_dinamico_posada(cuarto: Node2D, mueble_id: String, nombre: String, posicion: Vector2, escala: Vector2) -> Sprite2D:
	var textura := _obtener_textura_mueble_posada(mueble_id)
	if textura == null:
		return null
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = escala
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 1
	sprite.set_meta("posada_mueble_editable", true)
	sprite.set_meta("posada_mueble_dinamico", true)
	sprite.set_meta("posada_mueble_id", mueble_id)
	sprite.set_meta("posada_mueble_ocupa_espacio", true)
	_registrar_huella_mueble_posada(sprite, textura)
	cuarto.add_child(sprite)
	if mueble_id in ["cofre", "escritorio", "cocina"]:
		var tipo_interaccion := "cofre" if mueble_id == "cofre" else ("calendario" if mueble_id == "escritorio" else "cocina")
		var nombre_objetivo := "Interaccion_" + nombre
		_agregar_interaccion_mueble_posada(cuarto, nombre_objetivo, posicion, tipo_interaccion)
		sprite.set_meta("posada_interaccion_node", nombre_objetivo)
	return sprite


func _reconstruir_muebles_adicionales_posada(cuarto: Node2D) -> void:
	var variante: Variant = GameState.world_state.flags.get("posada_muebles_colocados", [])
	if not variante is Array:
		return
	for registro_variant in variante:
		if not registro_variant is Dictionary:
			continue
		var registro := registro_variant as Dictionary
		var id := str(registro.get("id", ""))
		var nombre := str(registro.get("nombre", ""))
		if id.is_empty() or nombre.is_empty() or cuarto.has_node(NodePath(nombre)):
			continue
		var posicion := Vector2(float(registro.get("x", 205.0)), float(registro.get("y", -145.0)))
		var escala := Vector2(float(registro.get("sx", 0.9)), float(registro.get("sy", 0.9)))
		_crear_mueble_dinamico_posada(cuarto, id, nombre, posicion, escala)


func _aplicar_muebles_retirados_posada(cuarto: Node2D) -> void:
	var estado := _obtener_estado_posada()
	var retirados_variant: Variant = estado.get("muebles_retirados", {})
	if not retirados_variant is Dictionary:
		return
	for nombre_variant in (retirados_variant as Dictionary).keys():
		var nombre := str(nombre_variant)
		var sprite := cuarto.get_node_or_null(NodePath(nombre)) as Sprite2D
		if not is_instance_valid(sprite):
			continue
		var interaccion := str(sprite.get_meta("posada_interaccion_node", ""))
		if not interaccion.is_empty():
			var objetivo := cuarto.get_node_or_null(NodePath(interaccion))
			if is_instance_valid(objetivo):
				cuarto.remove_child(objetivo)
				objetivo.queue_free()
		cuarto.remove_child(sprite)
		sprite.queue_free()


func _colocar_mueble_desde_panel(mueble_id: String) -> void:
	if not _posada_editor_activo or _obtener_stock_mueble_posada(mueble_id) <= 0:
		_actualizar_panel_muebles_posada()
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return
	var nombre := "MueblePosada_%s_%d" % [mueble_id, Time.get_ticks_usec()]
	var sprite := _crear_mueble_dinamico_posada(cuarto, mueble_id, nombre, Vector2(205.0, -145.0), _escala_mueble_posada(mueble_id))
	if not is_instance_valid(sprite):
		return
	var encontrado := _buscar_posicion_libre_mueble_posada(sprite, Vector2(205.0, -145.0))
	if not encontrado:
		var nombre_objetivo := str(sprite.get_meta("posada_interaccion_node", ""))
		if not nombre_objetivo.is_empty():
			var objetivo := cuarto.get_node_or_null(NodePath(nombre_objetivo))
			if is_instance_valid(objetivo):
				cuarto.remove_child(objetivo)
				objetivo.queue_free()
		cuarto.remove_child(sprite)
		sprite.queue_free()
		Events.notification_pushed.emit("No hay espacio libre para colocar ese mueble.")
		return
	var estado := _obtener_estado_posada()
	var restante := 1
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		var existencias: Dictionary = variante.duplicate(true) if variante is Dictionary else {}
		var disponible := maxi(0, int(existencias.get(mueble_id, 0)))
		var retirar := mini(restante, disponible)
		existencias[mueble_id] = disponible - retirar
		estado[clave] = existencias
		restante -= retirar
		if restante <= 0:
			break
	_guardar_estado_posada(estado)
	_guardar_posiciones_muebles_posada()
	_actualizar_panel_muebles_posada()
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _retirar_mueble_posada(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	var mueble_id := str(sprite.get_meta("posada_mueble_id", ""))
	if mueble_id.is_empty() or mueble_id == "cama":
		Events.notification_pushed.emit("La cama debe permanecer en la habitación para permitir el descanso y la recuperación.")
		return
	var estado := _obtener_estado_posada()
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	if not bool(sprite.get_meta("posada_mueble_dinamico", false)):
		var retirados_variant: Variant = estado.get("muebles_retirados", {})
		var retirados: Dictionary = retirados_variant.duplicate(true) if retirados_variant is Dictionary else {}
		retirados[sprite.name] = true
		estado["muebles_retirados"] = retirados
	var nombre_interaccion := str(sprite.get_meta("posada_interaccion_node", ""))
	if not nombre_interaccion.is_empty():
		var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
		var objetivo := cuarto.get_node_or_null(NodePath(nombre_interaccion)) if is_instance_valid(cuarto) else null
		if is_instance_valid(objetivo):
			objetivo.get_parent().remove_child(objetivo)
			objetivo.queue_free()
	var padre_sprite := sprite.get_parent()
	if is_instance_valid(padre_sprite):
		padre_sprite.remove_child(sprite)
	sprite.queue_free()
	_guardar_estado_posada(estado)
	_guardar_posiciones_muebles_posada()
	_actualizar_panel_muebles_posada()
	GameState.call_deferred("_ejecutar_guardado_rapido")
	Events.notification_pushed.emit("Mueble guardado en el panel de la izquierda.")


func _sincronizar_interacciones_muebles_posada(cuarto: Node2D) -> void:
	var vinculos := {
		"CamaHabitacionPropia": ["InteraccionCamaJugador", "Interaccion_CamaHabitacionPropia"],
		"CofreHabitacionPropia": ["InteraccionCofreJugador", "Interaccion_CofreHabitacionPropia"],
		"EscritorioHabitacionPropia": ["InteraccionEscritorioJugador"]
	}
	for nombre_mueble in vinculos.keys():
		var sprite := cuarto.get_node_or_null(nombre_mueble) as Sprite2D
		if not is_instance_valid(sprite):
			continue
		for indice in range(vinculos[nombre_mueble].size()):
			var objetivo := cuarto.get_node_or_null(str(vinculos[nombre_mueble][indice])) as Node2D
			if not is_instance_valid(objetivo):
				continue
			var desplazamiento := Vector2.ZERO
			if nombre_mueble == "CamaHabitacionPropia" and indice == 0:
				desplazamiento = Vector2(0.0, 30.0)
			objetivo.position = sprite.position + desplazamiento
	for sprite in _obtener_muebles_editables_posada(cuarto):
		var nombre_objetivo := str(sprite.get_meta("posada_interaccion_node", ""))
		if nombre_objetivo.is_empty():
			continue
		var objetivo := cuarto.get_node_or_null(NodePath(nombre_objetivo)) as Node2D
		if is_instance_valid(objetivo):
			objetivo.position = sprite.position


func _guardar_posiciones_muebles_posada() -> void:
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return
	var posiciones: Dictionary = {}
	var colocados: Array[Dictionary] = []
	for sprite in _obtener_muebles_editables_posada(cuarto):
		if bool(sprite.get_meta("posada_mueble_dinamico", false)):
			colocados.append({"id": str(sprite.get_meta("posada_mueble_id", "")), "nombre": sprite.name, "x": sprite.position.x, "y": sprite.position.y, "sx": sprite.scale.x, "sy": sprite.scale.y})
		else:
			posiciones[sprite.name] = {"x": sprite.position.x, "y": sprite.position.y}
	GameState.world_state.flags["posada_muebles_posiciones"] = posiciones
	GameState.world_state.flags["posada_muebles_colocados"] = colocados
	_sincronizar_interacciones_muebles_posada(cuarto)



func _agregar_interaccion_mueble_posada(
	padre: Node,
	nombre: String,
	posicion: Vector2,
	tipo: String
) -> void:
	var objetivo := WORLD_INTERACTABLE_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = nombre
	objetivo.position = posicion
	match tipo:
		"cama":
			objetivo.call("configurar_cama")
		"cofre":
			objetivo.call("configurar_cofre", "posada_habitacion_principal")
		"calendario":
			objetivo.call("configurar_calendario")
		"cocina":
			objetivo.call("configurar_cocina")
		_:
			objetivo.free()
			return
	padre.add_child(objetivo)


func _abrir_puerta_habitacion_jugador(cuarto: Node, guardar_estado: bool = true) -> void:
	if not aplicar_apertura_puerta_habitacion(cuarto):
		return
	if guardar_estado:
		var estado := _obtener_estado_posada()
		estado["puerta_habitacion_abierta"] = true
		_guardar_estado_posada(estado)


static func aplicar_apertura_puerta_habitacion(cuarto: Node) -> bool:
	if not is_instance_valid(cuarto):
		return false
	var puerta := cuarto.get_node_or_null("PuertaHabitacionPropia") as StaticBody2D
	if not is_instance_valid(puerta):
		return false
	# Sólo se retira la colisión de la hoja; los dos tramos laterales del muro
	# permanecen sólidos y evitan que se atraviese toda la pared.
	puerta.collision_layer = 0
	puerta.collision_mask = 0
	var colision := puerta.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if is_instance_valid(colision):
		colision.set_deferred("disabled", true)
	var visual := puerta.get_node_or_null("PuertaVisual") as Sprite2D
	if is_instance_valid(visual):
		visual.texture = MUEBLE_PUERTA_ABIERTA
		visual.rotation = 0.0
		visual.position = Vector2.ZERO
	var objetivo := cuarto.get_node_or_null("ObjetivoAbrirPuertaHabitacion")
	if is_instance_valid(objetivo):
		objetivo.queue_free()
	return true

func _puede_salir_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada"


func _salir_habitacion_posada(jugador_objetivo: Node) -> void:
	if not _puede_salir_habitacion_posada(jugador_objetivo):
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto) or not is_instance_valid(_jugador):
		return
	# El destino queda en el pasillo, delante del vano y fuera de las colisiones.
	_jugador.global_position = cuarto.to_global(Vector2(205.0, -20.0))
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO


func _agregar_objetivo_habitacion_posada(
	padre: Node,
	nombre: String,
	posicion: Vector2,
	texto: String,
	condicion: Callable,
	accion: Callable
) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = nombre
	objetivo.position = posicion
	objetivo.call("configurar", texto, 58.0, condicion, accion)
	padre.add_child(objetivo)


func _puede_alquilar_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada" and not _posada_habitacion_comprada()


func _interactuar_alquilar_habitacion_posada(jugador_objetivo: Node) -> void:
	if _puede_alquilar_habitacion_posada(jugador_objetivo):
		_comprar_habitacion_posada()


func _puede_abrir_puerta_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada" and _posada_habitacion_comprada()


func _interactuar_abrir_puerta_habitacion_posada(jugador_objetivo: Node) -> void:
	if not _puede_abrir_puerta_habitacion_posada(jugador_objetivo):
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada")
	if not is_instance_valid(cuarto):
		return
	_abrir_puerta_habitacion_jugador(cuarto)
	Events.notification_pushed.emit("La puerta de tu habitación está abierta.")


func _comprar_habitacion_posada() -> void:
	if _posada_habitacion_comprada():
		return
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual < 0:
		Events.notification_pushed.emit("El calendario todavía no está listo. Inténtalo de nuevo en un momento.")
		return
	var estado := _obtener_estado_posada()
	estado["habitacion_alquilada"] = true
	estado["inicio_alquiler_dia"] = dia_actual
	estado["proximo_cobro_dia"] = dia_actual + 30
	estado["alquiler_deuda"] = 0
	_guardar_estado_posada(estado)
	Events.notification_pushed.emit("Habitación alquilada. Tienes el primer mes gratis; después pagarás 100 monedas al mes. Haz clic en la puerta para abrirla.")


func _agregar_estacion_posada(padre: Node, posicion: Vector2) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "RecepcionPosada"
	objetivo.position = posicion
	objetivo.call("configurar", "Gestionar habitación", 56.0, Callable(self, "_puede_interactuar_recepcion_posada"), Callable(self, "_interactuar_recepcion_posada"))
	padre.add_child(objetivo)


func _puede_interactuar_recepcion_posada(_jugador: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada"


func _interactuar_recepcion_posada(_jugador: Node) -> void:
	if _puede_interactuar_recepcion_posada(_jugador):
		_mostrar_menu_posada("principal")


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

	var estaciones := Label.new()
	estaciones.name = "StationsHeading"
	estaciones.text = "Estaciones"
	estaciones.add_theme_font_size_override("font_size", 12)
	contenido.add_child(estaciones)
	_agregar_boton_destino(contenido, "Torres", "torres")
	_agregar_boton_destino(contenido, "Froslia", "froslia")
	_agregar_boton_destino(contenido, "Mundo Abierto", "mundo_abierto")

	var expediciones := Label.new()
	expediciones.name = "ExpeditionsHeading"
	expediciones.text = "Expediciones"
	expediciones.add_theme_font_size_override("font_size", 12)
	contenido.add_child(expediciones)

	var lista_dinamica := VBoxContainer.new()
	lista_dinamica.name = "DynamicDestinations"
	lista_dinamica.add_theme_constant_override("separation", 6)
	contenido.add_child(lista_dinamica)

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
	var lista := _selector_viajes_panel.get_node_or_null("Contenido/DynamicDestinations") as VBoxContainer
	if lista == null:
		return
	for hijo in lista.get_children():
		lista.remove_child(hijo)
		hijo.queue_free()

	var expediciones := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionsHeading") as Label
	var hay_primera_expedicion := not _primera_expedicion_finalizada()
	if is_instance_valid(expediciones):
		expediciones.visible = hay_primera_expedicion
	lista.visible = hay_primera_expedicion
	if hay_primera_expedicion:
		_agregar_boton_destino(lista, "Primera expedición", "expedicion_bosque")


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
