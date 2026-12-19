extends Control
class_name AdminInventory

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")
const DIALOGUE_INSPECTOR: Script = preload("res://scripts/ui/admin/admin_dialogue_inspector.gd")
const NARRATIVE_INSPECTOR_SCRIPT: Script = preload("res://scripts/ui/admin/admin_narrative_inspector.gd")
const ADMIN_TIME_CONTROL_PANEL_SCRIPT: Script = preload("res://scripts/ui/admin/admin_time_control_panel.gd")
const ADMIN_ADVENTURE_TRAVEL_SCRIPT: Script = preload("res://scripts/ui/admin/admin_adventure_travel_controller.gd")
const ADMIN_VILLAGER_DETAIL_INSPECTOR: Script = preload("res://scripts/ui/admin/admin_villager_detail_inspector.gd")
const COMMERCE_SERVICE: Script = preload("res://scripts/ui/commerce/commerce_service.gd")
const NPC_SHOP_CATALOG: Script = preload("res://scripts/ui/commerce/npc_shop_catalog.gd")
const ITEM_ICON_RESOLVER: Script = preload("res://scripts/ui/item_icon_resolver.gd")
const STOCK_MINIMO_TIENDA := 2
const STOCK_MAXIMO_TIENDA := 5

const TIENDAS_ECONOMIA_ADMIN: Array[Dictionary] = [
	{"id": "panaderia", "nombre": "Panadería", "fuente": "edificio"},
	{"id": "forja", "nombre": "Forja", "fuente": "edificio"},
	{"id": "taberna", "nombre": "Taberna", "fuente": "mercado_diario"},
	{"id": "clinica", "nombre": "Clínica", "fuente": "mercado_diario"},
	{"id": "casa_comercio", "nombre": "Casa de Comercio", "fuente": "edificio"}
]

var _jugador: Player = null
var _world_entity_spawner: WorldEntitySpawner = null
var _inventario: GarliaInventory = null
var _world_items: GarliaWorldItems = null
var _modo: String = "criaturas"
var _seleccion: Dictionary = {}
var _lista: VBoxContainer
var _detalle: VBoxContainer
var _estado: Label
var _cantidad: SpinBox
var _boton_accion: Button
var _menu_secciones_admin: PopupMenu = null
var _boton_selector_secciones: TextureButton = null
var _boton_cerrar_admin: TextureButton = null
var _zona_accesos_superiores: Control = null
var _panel_economia_admin: VBoxContainer = null
var _contenido_catalogo: HBoxContainer
var _panel_tiempo: ScrollContainer
var _time_control_panel_service: RefCounted = null
var _adventure_travel_controller: RefCounted = null
var _atmosfera: WorldAtmosphere = null
var _relationship_system: Node = null
var _zone_manager: Node = null
var _campos_relacion: Dictionary = {}
var _boton_guardar_relacion: Button = null
var _dialogue_system: DialogueSystem = null
var _cutscene_director: CutsceneDirector = null
var _npc_conversation_system: Node = null
var _narrative_inspector: RefCounted = null
var _dialogos_admin: Array[Dictionary] = []
var _dialogo_seleccionado_admin: int = -1
var _filas_dialogos_admin: Array[Button] = []
var _etiqueta_cantidad_dialogos_admin: Label = null
var _retrato_dialogo_admin: TextureRect = null
var _nombre_retrato_dialogo_admin: Label = null
var _edificio_seleccionado: String = "forja"
var _reino_edificio_seleccionado: String = "Torres"
var _edificios_admin: Array[Dictionary] = []
var _columna_lista_admin: Control = null
var _panel_detalle_admin: Control = null
var _filtros_edificios: HBoxContainer = null
var _filtro_menu_selector: OptionButton = null
var _filtro_reino_selector: OptionButton = null
var _filtro_menu_edificios: String = "todos"
var _filtro_reino_edificios: String = "Torres"
var _panel_dones_admin: Control = null
var _panel_aventuras_admin: VBoxContainer = null
var _estado_aventuras_admin: Label = null
var _invasion_manager: Node = null
var _panel_eventos_invasion: VBoxContainer = null
var _selector_especie_invasion: OptionButton = null
var _cantidad_invasion: SpinBox = null
var _estado_eventos_invasion: Label = null
var _boton_iniciar_invasion: Button = null
var _boton_finalizar_invasion: Button = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_crear_ui()
	PIXEL_UI_THEME.apply(self, false)
	visible = false
	if not WorldData.mundo_listo.is_connected(_al_catalogo_personajes_actualizado):
		WorldData.mundo_listo.connect(_al_catalogo_personajes_actualizado)
	if not WorldData.mundo_actualizado.is_connected(_al_catalogo_personajes_actualizado):
		WorldData.mundo_actualizado.connect(_al_catalogo_personajes_actualizado)
	if is_instance_valid(GameState) and GameState.has_signal("existencias_edificio_cambiadas"):
		var callback_stock := Callable(self, "_al_existencias_edificio_cambiadas")
		if not GameState.is_connected("existencias_edificio_cambiadas", callback_stock):
			GameState.connect("existencias_edificio_cambiadas", callback_stock)
	if is_instance_valid(GameState) and GameState.has_signal("mercado_stock_cambiado"):
		var callback_mercado := Callable(self, "_al_mercado_stock_cambiado")
		if not GameState.is_connected("mercado_stock_cambiado", callback_mercado):
			GameState.connect("mercado_stock_cambiado", callback_mercado)


func _al_existencias_edificio_cambiadas(_edificio_id: String) -> void:
	if not visible or _modo != "economia":
		return
	if not is_instance_valid(_panel_economia_admin) or not _panel_economia_admin.visible:
		return
	_actualizar_panel_economia_admin()


func _al_mercado_stock_cambiado() -> void:
	if not visible or _modo != "economia":
		return
	if not is_instance_valid(_panel_economia_admin) or not _panel_economia_admin.visible:
		return
	_actualizar_panel_economia_admin()


func _process(_delta: float) -> void:
	if not visible or not _es_admin() or not is_instance_valid(_zona_accesos_superiores):
		return
	var dentro := _zona_accesos_superiores.get_global_rect().grow(3.0).has_point(get_global_mouse_position())
	if dentro:
		_mostrar_accesos_superiores()
	else:
		_ocultar_accesos_superiores()


func configurar(jugador: Player, spawner: WorldEntitySpawner, inventario: GarliaInventory, world_items: GarliaWorldItems = null) -> void:
	_jugador = jugador
	_world_entity_spawner = spawner
	_inventario = inventario
	_world_items = world_items
	if is_instance_valid(_world_items):
		if not _world_items.catalogo_cargado.is_connected(_al_catalogo_objetos_disponible):
			_world_items.catalogo_cargado.connect(_al_catalogo_objetos_disponible)
		if _world_items.catalogo_disponible:
			call_deferred("_al_catalogo_objetos_disponible", _world_items.obtener_catalogo())


func configurar_aldeanos(relationship_system: Node, zone_manager: Node) -> void:
	_relationship_system = relationship_system
	_zone_manager = zone_manager


func configurar_narrativa(dialogue_system: DialogueSystem, cutscene_director: CutsceneDirector, npc_conversation_system: Node) -> void:
	_dialogue_system = dialogue_system
	_cutscene_director = cutscene_director
	_npc_conversation_system = npc_conversation_system


func configurar_eventos_invasion(manager: Node) -> void:
	_invasion_manager = manager
	if is_instance_valid(_invasion_manager) and _invasion_manager.has_signal("estado_actualizado"):
		var callback := Callable(self, "_actualizar_estado_eventos")
		if not _invasion_manager.is_connected("estado_actualizado", callback):
			_invasion_manager.connect("estado_actualizado", callback)
	_actualizar_estado_eventos()


func configurar_tiempo(atmosfera: WorldAtmosphere) -> void:
	_atmosfera = atmosfera
	if is_instance_valid(_atmosfera):
		if not _atmosfera.dia_cambiado.is_connected(_al_cambio_calendario):
			_atmosfera.dia_cambiado.connect(_al_cambio_calendario)
		if not _atmosfera.estacion_cambiada.is_connected(_al_cambio_estacion):
			_atmosfera.estacion_cambiada.connect(_al_cambio_estacion)
	if WorldData.has_signal("mundo_listo") and not WorldData.mundo_listo.is_connected(_al_calendario_disponible):
		WorldData.mundo_listo.connect(_al_calendario_disponible)
	_actualizar_panel_tiempo()


func abrir(jugador: Node = null) -> void:
	if jugador != null:
		_jugador = jugador
	_actualizar_visibilidad()


func _es_admin() -> bool:
	# El permiso administrativo procede del perfil de cuenta en Supabase,
	# no de datos locales del personaje.
	return GarliaAuth.es_admin()


func _actualizar_visibilidad() -> void:
	var admin := _es_admin()
	if not admin:
		_modo = "dones"

	# El contenedor completo y todos sus modos son exclusivos de cuentas admin.
	visible = admin
	if not admin:
		return

	if is_instance_valid(_menu_secciones_admin):
		for indice in range(_menu_secciones_admin.item_count):
			if str(_menu_secciones_admin.get_item_metadata(indice)) == "tiempo":
				_menu_secciones_admin.set_item_disabled(indice, not _puede_controlar_tiempo())
	if _modo == "dialogos":
		_al_mundo_actualizado_dialogos()
	elif _modo == "aventuras":
		_actualizar_estado_aventuras()
	elif _modo == "eventos":
		_actualizar_estado_eventos()
	elif _modo == "economia":
		_actualizar_panel_economia_admin()
	elif _modo != "tiempo":
		_cargar_lista()
		if _modo == "edificios":
			_mostrar_detalle()
	_actualizar_panel_tiempo()


func _crear_ui() -> void:
	var titulo_columna := VBoxContainer.new()
	titulo_columna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titulo_columna.add_theme_constant_override("separation", 4)
	add_child(titulo_columna)

	# Accesos flotantes: la zona permanece invisible visualmente y revela
	# ambos botones únicamente cuando el cursor entra en la esquina superior derecha.
	_zona_accesos_superiores = Control.new()
	_zona_accesos_superiores.name = "AdminFloatingCornerHotspot"
	_zona_accesos_superiores.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_zona_accesos_superiores.offset_left = -72.0
	_zona_accesos_superiores.offset_top = 0.0
	_zona_accesos_superiores.offset_right = 0.0
	_zona_accesos_superiores.offset_bottom = 38.0
	_zona_accesos_superiores.custom_minimum_size = Vector2(72.0, 38.0)
	_zona_accesos_superiores.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_zona_accesos_superiores)

	_boton_cerrar_admin = TextureButton.new()
	_boton_cerrar_admin.name = "AdminCloseButton"
	_boton_cerrar_admin.custom_minimum_size = Vector2(32, 32)
	_boton_cerrar_admin.ignore_texture_size = true
	_boton_cerrar_admin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_boton_cerrar_admin.texture_normal = preload("res://assets/art/UI/Menus/Default/X Button.png")
	_boton_cerrar_admin.texture_hover = _boton_cerrar_admin.texture_normal
	_boton_cerrar_admin.texture_pressed = _boton_cerrar_admin.texture_normal
	_boton_cerrar_admin.focus_mode = Control.FOCUS_NONE
	_boton_cerrar_admin.set_meta("ui_disable_hover_animation", true)
	_boton_cerrar_admin.visible = false
	_boton_cerrar_admin.position = Vector2(0, 3)
	_boton_cerrar_admin.size = Vector2(32, 32)
	_boton_cerrar_admin.pressed.connect(_cerrar_panel_admin)
	_zona_accesos_superiores.add_child(_boton_cerrar_admin)

	_boton_selector_secciones = TextureButton.new()
	_boton_selector_secciones.name = "AdminSectionsDropdownButton"
	_boton_selector_secciones.custom_minimum_size = Vector2(32, 32)
	_boton_selector_secciones.ignore_texture_size = true
	_boton_selector_secciones.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_boton_selector_secciones.texture_normal = preload("res://assets/art/UI/Menus/Default/Boton de Dropdown.png")
	_boton_selector_secciones.focus_mode = Control.FOCUS_NONE
	_boton_selector_secciones.set_meta("ui_disable_hover_animation", true)
	_boton_selector_secciones.visible = false
	_boton_selector_secciones.position = Vector2(38, 4)
	_boton_selector_secciones.size = Vector2(32, 32)
	_boton_selector_secciones.pressed.connect(_abrir_menu_desde_boton_admin)
	_zona_accesos_superiores.add_child(_boton_selector_secciones)

	_menu_secciones_admin = PopupMenu.new()
	_menu_secciones_admin.name = "AdminSectionsPopup"
	for entrada in [["criaturas", "Criaturas"], ["objetos", "Objetos"], ["aldeanos", "Aldeanos"], ["dialogos", "Diálogos"], ["economia", "Economía"], ["eventos", "Eventos"], ["dones", "Dones"], ["edificios", "Edificios"], ["aventuras", "Aventuras"], ["tiempo", "Tiempo"]]:
		_menu_secciones_admin.add_item(str(entrada[1]))
		_menu_secciones_admin.set_item_metadata(_menu_secciones_admin.item_count - 1, str(entrada[0]))
	_menu_secciones_admin.id_pressed.connect(_al_seleccionar_seccion_menu)
	add_child(_menu_secciones_admin)

	_filtros_edificios = HBoxContainer.new()
	_filtros_edificios.name = "FiltrosEdificios"
	_filtros_edificios.add_theme_constant_override("separation", 8)
	_filtros_edificios.visible = false
	titulo_columna.add_child(_filtros_edificios)

	var etiqueta_menu := Label.new()
	etiqueta_menu.text = "Plantilla"
	etiqueta_menu.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_filtros_edificios.add_child(etiqueta_menu)
	_filtro_menu_selector = OptionButton.new()
	_filtro_menu_selector.custom_minimum_size = Vector2(150, 26)
	for opcion in [
		["Todos", "todos"],
		["Con menú", "con_menu"],
		["Tiendas", "tienda"],
		["Dos paneles", "dos_paneles"],
		["Personalizadas", "personalizada"],
		["Sin menú", "sin_menu"]
	]:
		_filtro_menu_selector.add_item(str(opcion[0]))
		_filtro_menu_selector.set_item_metadata(_filtro_menu_selector.item_count - 1, str(opcion[1]))
	_filtro_menu_selector.item_selected.connect(_al_cambiar_filtro_menu)
	PIXEL_UI_THEME.apply(_filtro_menu_selector, false)
	_filtros_edificios.add_child(_filtro_menu_selector)

	var etiqueta_reino := Label.new()
	etiqueta_reino.text = "Reino"
	etiqueta_reino.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_filtros_edificios.add_child(etiqueta_reino)
	_filtro_reino_selector = OptionButton.new()
	_filtro_reino_selector.custom_minimum_size = Vector2(120, 26)
	for opcion in [["Torres", "Torres"], ["Froslia", "Froslia"], ["Todos", "todos"]]:
		_filtro_reino_selector.add_item(str(opcion[0]))
		_filtro_reino_selector.set_item_metadata(_filtro_reino_selector.item_count - 1, str(opcion[1]))
	_filtro_reino_selector.select(0)
	_filtro_reino_selector.item_selected.connect(_al_cambiar_filtro_reino)
	PIXEL_UI_THEME.apply(_filtro_reino_selector, false)
	_filtros_edificios.add_child(_filtro_reino_selector)

	var contenido := HBoxContainer.new()
	_contenido_catalogo = contenido
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 8)
	titulo_columna.add_child(contenido)

	var izquierda := VBoxContainer.new()
	_columna_lista_admin = izquierda
	izquierda.custom_minimum_size = Vector2(112, 0)
	izquierda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izquierda.size_flags_vertical = Control.SIZE_EXPAND_FILL
	izquierda.size_flags_stretch_ratio = 0.44
	contenido.add_child(izquierda)

	_retrato_dialogo_admin = TextureRect.new()
	_retrato_dialogo_admin.custom_minimum_size = Vector2(0, 84)
	_retrato_dialogo_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retrato_dialogo_admin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_retrato_dialogo_admin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_retrato_dialogo_admin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_retrato_dialogo_admin.visible = false
	izquierda.add_child(_retrato_dialogo_admin)
	_nombre_retrato_dialogo_admin = Label.new()
	_nombre_retrato_dialogo_admin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nombre_retrato_dialogo_admin.add_theme_font_size_override("font_size", 9)
	_nombre_retrato_dialogo_admin.visible = false
	izquierda.add_child(_nombre_retrato_dialogo_admin)

	var scroll := ScrollContainer.new()
	scroll.name = "CreatureObjectListScroll"
	MENU_LAYOUT.aplicar_scroll(scroll)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	izquierda.add_child(scroll)

	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.custom_minimum_size = Vector2(0, 300)
	_lista.add_theme_constant_override("separation", 2)
	scroll.add_child(_lista)

	var scroll_detalle := ScrollContainer.new()
	_panel_detalle_admin = scroll_detalle
	scroll_detalle.name = "CreatureObjectDetailScroll"
	MENU_LAYOUT.aplicar_scroll(scroll_detalle)
	scroll_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_detalle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_detalle.size_flags_stretch_ratio = 0.56
	scroll_detalle.follow_focus = false
	contenido.add_child(scroll_detalle)

	_detalle = VBoxContainer.new()
	_detalle.custom_minimum_size = Vector2(90, 0)
	_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_theme_constant_override("separation", 4)
	scroll_detalle.add_child(_detalle)

	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(_estado)

	_boton_accion = Button.new()
	_boton_accion.custom_minimum_size = Vector2(0, 26)
	_boton_accion.pressed.connect(_ejecutar_accion)
	_detalle.add_child(_boton_accion)

	_cantidad = SpinBox.new()
	_cantidad.min_value = 1
	_cantidad.max_value = 999
	_cantidad.step = 1
	_cantidad.value = 1
	_cantidad.custom_minimum_size = Vector2(0, 24)
	_cantidad.visible = false
	_detalle.add_child(_cantidad)

	_crear_panel_tiempo(titulo_columna)

	var dones_panel_script: Script = preload("res://scripts/ui/dones/dones_admin_panel.gd")
	_panel_dones_admin = dones_panel_script.new() as Control
	_panel_dones_admin.name = "DonesAdminPanel"
	_panel_dones_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_dones_admin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_dones_admin.visible = false
	_contenido_catalogo.add_child(_panel_dones_admin)
	_crear_panel_aventuras()
	_crear_panel_eventos_invasion()
	_crear_panel_economia_admin()

	_cambiar_modo("criaturas")


func _mostrar_accesos_superiores() -> void:
	if not _es_admin():
		return
	if is_instance_valid(_boton_cerrar_admin):
		_boton_cerrar_admin.visible = true
	if is_instance_valid(_boton_selector_secciones):
		_boton_selector_secciones.visible = true


func _ocultar_accesos_superiores() -> void:
	if is_instance_valid(_boton_cerrar_admin):
		_boton_cerrar_admin.visible = false
	if is_instance_valid(_boton_selector_secciones):
		_boton_selector_secciones.visible = false


func _cerrar_panel_admin() -> void:
	if is_instance_valid(_menu_secciones_admin):
		_menu_secciones_admin.hide()
	if is_instance_valid(_inventario):
		_inventario.cerrar()


func _al_seleccionar_seccion_menu(id: int) -> void:
	if not is_instance_valid(_menu_secciones_admin) or id < 0 or id >= _menu_secciones_admin.item_count:
		return
	_cambiar_modo(str(_menu_secciones_admin.get_item_metadata(id)))


func _abrir_menu_desde_boton_admin() -> void:
	if not _es_admin() or not is_instance_valid(_menu_secciones_admin) or not is_instance_valid(_boton_selector_secciones):
		return
	var rect := _boton_selector_secciones.get_global_rect()
	var posicion := Vector2i(roundi(rect.position.x), roundi(rect.position.y + rect.size.y))
	_menu_secciones_admin.position = posicion
	_menu_secciones_admin.reset_size()
	_menu_secciones_admin.popup()


func _cambiar_modo(modo: String) -> void:
	if modo == "tiempo" and not _puede_controlar_tiempo():
		return

	_modo = modo
	if is_instance_valid(_retrato_dialogo_admin):
		_retrato_dialogo_admin.visible = modo == "dialogos" and _retrato_dialogo_admin.texture != null
		_retrato_dialogo_admin.custom_minimum_size = Vector2(0, 84) if modo == "dialogos" else Vector2.ZERO
	if is_instance_valid(_nombre_retrato_dialogo_admin):
		_nombre_retrato_dialogo_admin.visible = false
	if is_instance_valid(_menu_secciones_admin):
		for indice in range(_menu_secciones_admin.item_count):
			_menu_secciones_admin.set_item_checked(indice, str(_menu_secciones_admin.get_item_metadata(indice)) == _modo)

	var es_tiempo := _modo == "tiempo"
	var es_economia := _modo == "economia"
	_contenido_catalogo.visible = not es_tiempo and not es_economia
	_filtros_edificios.visible = _modo == "edificios"
	_panel_tiempo.visible = es_tiempo
	if is_instance_valid(_panel_economia_admin):
		_panel_economia_admin.visible = es_economia
	if es_economia:
		_actualizar_panel_economia_admin()
		return
	if es_tiempo:
		_actualizar_panel_tiempo()
		return

	var es_dones := _modo == "dones"
	var es_aventuras := _modo == "aventuras"
	var es_eventos := _modo == "eventos"
	if is_instance_valid(_columna_lista_admin):
		_columna_lista_admin.visible = not es_dones and not es_aventuras and not es_eventos
		_columna_lista_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_columna_lista_admin.size_flags_stretch_ratio = 0.44 if _modo == "edificios" else 0.22
	if is_instance_valid(_panel_detalle_admin):
		_panel_detalle_admin.visible = not es_dones and not es_aventuras and not es_eventos
		_panel_detalle_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_panel_detalle_admin.size_flags_stretch_ratio = 0.56 if _modo == "edificios" else 0.78
	if is_instance_valid(_panel_dones_admin):
		_panel_dones_admin.visible = es_dones
	if is_instance_valid(_panel_aventuras_admin):
		_panel_aventuras_admin.visible = es_aventuras
	if is_instance_valid(_panel_eventos_invasion):
		_panel_eventos_invasion.visible = es_eventos
	if es_dones:
		_panel_dones_admin.call("abrir", _jugador)
		return
	if es_aventuras:
		_actualizar_estado_aventuras()
		return
	if es_eventos:
		_actualizar_estado_eventos()
		return

	_seleccion.clear()
	_cargar_lista()
	_mostrar_detalle()


func _crear_panel_economia_admin() -> void:
	_panel_economia_admin = VBoxContainer.new()
	_panel_economia_admin.name = "EconomiaAdminPanel"
	_panel_economia_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_economia_admin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_economia_admin.visible = false
	_panel_economia_admin.add_theme_constant_override("separation", 8)
	_contenido_catalogo.get_parent().add_child(_panel_economia_admin)


func _actualizar_panel_economia_admin() -> void:
	if not is_instance_valid(_panel_economia_admin) or not is_instance_valid(GameState):
		return
	for hijo in _panel_economia_admin.get_children():
		hijo.queue_free()
	var titulo := Label.new()
	titulo.text = "ECONOMÍA DE LA PARTIDA"
	titulo.add_theme_font_size_override("font_size", 12)
	_panel_economia_admin.add_child(titulo)
	var cuentas: Dictionary = {}
	var flags: Dictionary = GameState.world_state.flags
	var economia_hogares: Variant = flags.get("economia_hogares_v1", {})
	if economia_hogares is Dictionary:
		var hogares: Variant = (economia_hogares as Dictionary).get("hogares", {})
		if hogares is Dictionary:
			cuentas = hogares as Dictionary
	var total := 0
	var lista := ScrollContainer.new()
	lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_economia_admin.add_child(lista)
	var contenido := VBoxContainer.new()
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_child(contenido)
	var personajes: Array[Dictionary] = WorldData.obtener_personajes_game()
	personajes.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return str(x.get("nombre", "")).to_lower() < str(y.get("nombre", "")).to_lower())
	for personaje in personajes:
		var id := str(personaje.get("id", ""))
		var saldo := _obtener_saldo_personaje(id)
		total += saldo
		var fila := Label.new()
		fila.text = "%s  ·  %s monedas" % [str(personaje.get("nombre", "Personaje")), _formatear_monedas(saldo)]
		contenido.add_child(fila)
	var resumen := Label.new()
	resumen.text = "Personajes: %d   ·   Dinero registrado: %s monedas" % [personajes.size(), _formatear_monedas(total)]
	_panel_economia_admin.add_child(resumen)
	var pagadores_variant: Variant = flags.get("economia_pagadores_v1", {})
	if pagadores_variant is Dictionary:
		var pagadores: Variant = (pagadores_variant as Dictionary).get("pagadores", {})
		if pagadores is Dictionary and not (pagadores as Dictionary).is_empty():
			var subtitulo := Label.new()
			subtitulo.text = "Cuentas de pagadores y negocios"
			_panel_economia_admin.add_child(subtitulo)
			for clave_variant in (pagadores as Dictionary).keys():
				var cuenta_variant: Variant = (pagadores as Dictionary)[clave_variant]
				if not cuenta_variant is Dictionary:
					continue
				var cuenta_pagador: Dictionary = cuenta_variant
				var saldo_pagador := maxi(0, int(cuenta_pagador.get("saldo", 0)))
				var deuda_nomina := maxi(0, int(cuenta_pagador.get("deuda_nomina", 0)))
				# Compatibilidad visual con partidas anteriores: los saldos negativos
				# heredados se muestran como deuda, nunca como efectivo.
				deuda_nomina += maxi(0, -int(cuenta_pagador.get("saldo", 0)))
				var fila_pagador := Label.new()
				fila_pagador.text = "%s  ·  Caja: %s  ·  Deuda salarial: %s" % [
					str(clave_variant), _formatear_monedas(saldo_pagador),
					_formatear_monedas(deuda_nomina)
				]
				contenido.add_child(fila_pagador)
	_agregar_seccion_existencias_tiendas_admin(contenido)


func _obtener_clave_dia_stock_admin() -> String:
	var atmosfera: Node = _atmosfera
	if not is_instance_valid(atmosfera) and is_inside_tree():
		atmosfera = get_tree().root.find_child("WorldAtmosphere", true, false)
	if is_instance_valid(atmosfera) and atmosfera.has_method("obtener_tiempo"):
		var tiempo: Dictionary = atmosfera.call("obtener_tiempo")
		return COMMERCE_SERVICE.clave_dia_mundo(tiempo)
	return COMMERCE_SERVICE.clave_dia_mundo({})


static func completar_stock_diario_tienda(
	stock_guardado: Dictionary,
	item_ids: Array,
	dia_clave: String
) -> Dictionary:
	# Sólo conserva las existencias de los productos que la tienda ofrece ahora.
	# Así no reaparecen panes/manzanas antiguos tras sustituir el catálogo.
	var resultado: Dictionary = {}
	var semilla := absi(dia_clave.hash())
	for item_id_variant in item_ids:
		var item_id := str(item_id_variant).strip_edges()
		if item_id.is_empty():
			continue
		if stock_guardado.has(item_id):
			resultado[item_id] = maxi(0, int(stock_guardado.get(item_id, 0)))
			continue
		resultado[item_id] = COMMERCE_SERVICE.stock_inicial(
			item_id, semilla, STOCK_MINIMO_TIENDA, STOCK_MAXIMO_TIENDA
		)
	return resultado


func _obtener_stock_tienda_admin(tienda: Dictionary) -> Dictionary:
	var tienda_id := str(tienda.get("id", "")).strip_edges().to_lower()
	if str(tienda.get("fuente", "edificio")) != "mercado_diario":
		return GameState.obtener_existencias_edificio(tienda_id)
	if not is_instance_valid(_world_items):
		return {}

	var definicion_variant: Variant = NPC_SHOP_CATALOG.TIENDAS.get(tienda_id, {})
	if not definicion_variant is Dictionary:
		return {}
	var nombres_producto_variant: Variant = (definicion_variant as Dictionary).get("productos", [])
	if not nombres_producto_variant is Array:
		return {}
	var nombres_producto: Array = nombres_producto_variant
	var item_ids: Array[String] = []
	for item in _world_items.obtener_catalogo():
		var nombre := str(item.get("nombre", "")).strip_edges().to_lower()
		if nombre not in nombres_producto:
			continue
		# El inventario comercial depende del catálogo, no de que exista un PNG.
		var item_id := str(item.get("item_id", item.get("id", ""))).strip_edges()
		if not item_id.is_empty() and not item_ids.has(item_id):
			item_ids.append(item_id)

	var flags: Dictionary = GameState.world_state.flags
	var mercado_variant: Variant = flags.get("mercado_stock", {})
	var mercado: Dictionary = mercado_variant as Dictionary if mercado_variant is Dictionary else {}
	var dia_clave := _obtener_clave_dia_stock_admin()
	var clave_stock := "tienda_normal_v2:%s:%s" % [tienda_id, dia_clave]
	var stock_variant: Variant = mercado.get(clave_stock, {})
	var stock_guardado: Dictionary = stock_variant as Dictionary if stock_variant is Dictionary else {}
	return completar_stock_diario_tienda(stock_guardado, item_ids, dia_clave)


static func resumir_existencias_tienda(stock: Dictionary, nombres_items: Dictionary) -> Dictionary:
	var productos: Array[Dictionary] = []
	var total_unidades := 0
	for item_id_variant in stock.keys():
		var item_id := str(item_id_variant).strip_edges()
		var cantidad := maxi(0, int(stock.get(item_id_variant, 0)))
		if item_id.is_empty() or cantidad <= 0:
			continue
		total_unidades += cantidad
		var nombre := str(nombres_items.get(item_id, item_id)).strip_edges()
		if nombre.is_empty():
			nombre = item_id
		productos.append({
			"item_id": item_id,
			"nombre": nombre,
			"cantidad": cantidad
		})
	productos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
	)
	return {
		"total_unidades": total_unidades,
		"productos": productos
	}


func _agregar_seccion_existencias_tiendas_admin(contenido: VBoxContainer) -> void:
	var subtitulo := Label.new()
	subtitulo.name = "AdminStoreStockSectionTitle"
	subtitulo.text = "PRODUCTOS EN TIENDAS"
	subtitulo.add_theme_font_size_override("font_size", 10)
	contenido.add_child(subtitulo)

	var nombres_items: Dictionary = {}
	if is_instance_valid(_world_items):
		for item in _world_items.obtener_catalogo():
			var item_id := str(item.get("item_id", item.get("id", ""))).strip_edges()
			if item_id.is_empty():
				continue
			nombres_items[item_id] = str(item.get("nombre", item_id))

	for tienda in TIENDAS_ECONOMIA_ADMIN:
		var tienda_id := str(tienda.get("id", ""))
		var nombre_tienda := str(tienda.get("nombre", tienda_id))
		var stock: Dictionary = _obtener_stock_tienda_admin(tienda)
		var resumen := resumir_existencias_tienda(stock, nombres_items)
		var productos: Array = resumen.get("productos", [])
		var total_unidades := int(resumen.get("total_unidades", 0))

		var tarjeta := PanelContainer.new()
		tarjeta.name = "AdminStoreStock_" + tienda_id
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tarjeta.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
		var margen: MarginContainer = MENU_LAYOUT.crear_margen_interior(
			tarjeta, 7, "AdminStoreStockMargin", 4, 7, 4
		)
		var contenido_tienda := VBoxContainer.new()
		contenido_tienda.add_theme_constant_override("separation", 3)
		margen.add_child(contenido_tienda)

		var encabezado := Label.new()
		encabezado.text = "%s  ·  %s unidades  ·  %d tipos" % [
			nombre_tienda, _formatear_monedas(total_unidades), productos.size()
		]
		encabezado.add_theme_font_size_override("font_size", 9)
		encabezado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		contenido_tienda.add_child(encabezado)

		if productos.is_empty():
			var vacio := Label.new()
			vacio.text = "Sin existencias"
			vacio.add_theme_font_size_override("font_size", 8)
			contenido_tienda.add_child(vacio)
		else:
			for producto in productos:
				var fila := HBoxContainer.new()
				fila.add_theme_constant_override("separation", 8)
				var nombre_producto := Label.new()
				nombre_producto.text = str(producto.get("nombre", "Producto"))
				nombre_producto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				nombre_producto.add_theme_font_size_override("font_size", 8)
				fila.add_child(nombre_producto)
				var cantidad_producto := Label.new()
				cantidad_producto.text = str(int(producto.get("cantidad", 0)))
				cantidad_producto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				cantidad_producto.add_theme_font_size_override("font_size", 8)
				fila.add_child(cantidad_producto)
				contenido_tienda.add_child(fila)

		contenido.add_child(tarjeta)


func _crear_panel_aventuras() -> void:
	_panel_aventuras_admin = VBoxContainer.new()
	_panel_aventuras_admin.name = "AventurasAdminPanel"
	_panel_aventuras_admin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_aventuras_admin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_aventuras_admin.add_theme_constant_override("separation", 6)
	_panel_aventuras_admin.visible = false
	_contenido_catalogo.add_child(_panel_aventuras_admin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_aventuras_admin.add_child(scroll)

	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 5)
	scroll.add_child(lista)

	_agregar_seccion_aventuras(lista, "EXPLORACIÓN")
	_agregar_boton_aventura(lista, "Desconocido 3D", "desconocido_3d")
	_agregar_boton_aventura(lista, "Expedición del Bosque", "bosque")
	_agregar_boton_aventura(lista, "Saltus", "saltus")
	_agregar_boton_aventura(lista, "Expedición del Mar", "mar", true)

	_agregar_seccion_aventuras(lista, "HISTORIA")
	for historia in STORY_CATALOG.obtener_historias():
		if STORY_CATALOG.es_coleccion_capitulos(historia):
			_agregar_seccion_aventuras(lista, str(historia.get("nombre", "Historia")).to_upper())
			for capitulo in STORY_CATALOG.obtener_capitulos(str(historia.get("id", ""))):
				_agregar_boton_aventura(
					lista,
					str(capitulo.get("capitulo", "")) + " · " + str(capitulo.get("nombre", "Capítulo")),
					"omnisia:" + str(capitulo.get("id", ""))
				)
		else:
			_agregar_boton_aventura(lista, str(historia.get("nombre", "Historia")), str(historia.get("id", "")))

	_agregar_seccion_aventuras(lista, "MUNDOS Y REINOS")
	_agregar_boton_aventura(lista, "Mundo Abierto", "mundo_abierto")
	_agregar_boton_aventura(lista, "Torres", "torres")
	_agregar_boton_aventura(lista, "Froslia", "froslia")

	_estado_aventuras_admin = Label.new()
	_estado_aventuras_admin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_aventuras_admin.text = "Selecciona un destino para iniciar la prueba."
	_panel_aventuras_admin.add_child(_estado_aventuras_admin)


func _crear_panel_eventos_invasion() -> void:
	_panel_eventos_invasion = VBoxContainer.new()
	_panel_eventos_invasion.name = "InvasionEventsAdminPanel"
	_panel_eventos_invasion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_eventos_invasion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_eventos_invasion.add_theme_constant_override("separation", 7)
	_panel_eventos_invasion.visible = false
	_contenido_catalogo.add_child(_panel_eventos_invasion)

	var titulo := Label.new()
	titulo.text = "EVENTOS DEL REINO"
	_panel_eventos_invasion.add_child(titulo)
	var descripcion := Label.new()
	descripcion.text = "Las invasiones también pueden comenzar automáticamente según el calendario del mundo."
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_eventos_invasion.add_child(descripcion)

	var especie_label := Label.new()
	especie_label.text = "Especie"
	_panel_eventos_invasion.add_child(especie_label)
	_selector_especie_invasion = OptionButton.new()
	_selector_especie_invasion.add_item("Zlish")
	_selector_especie_invasion.add_item("Flaxis")
	PIXEL_UI_THEME.apply(_selector_especie_invasion, false)
	_panel_eventos_invasion.add_child(_selector_especie_invasion)

	var cantidad_label := Label.new()
	cantidad_label.text = "Cantidad"
	_panel_eventos_invasion.add_child(cantidad_label)
	_cantidad_invasion = SpinBox.new()
	_cantidad_invasion.min_value = 1
	_cantidad_invasion.max_value = 12
	_cantidad_invasion.value = 3
	_cantidad_invasion.step = 1
	_cantidad_invasion.custom_minimum_size = Vector2(0, 24)
	_panel_eventos_invasion.add_child(_cantidad_invasion)

	_boton_iniciar_invasion = Button.new()
	_boton_iniciar_invasion.text = "Iniciar invasión"
	_boton_iniciar_invasion.pressed.connect(_iniciar_invasion_admin)
	PIXEL_UI_THEME.apply(_boton_iniciar_invasion, false)
	_panel_eventos_invasion.add_child(_boton_iniciar_invasion)
	_boton_finalizar_invasion = Button.new()
	_boton_finalizar_invasion.text = "Finalizar invasión"
	_boton_finalizar_invasion.pressed.connect(_finalizar_invasion_admin)
	PIXEL_UI_THEME.apply(_boton_finalizar_invasion, false)
	_panel_eventos_invasion.add_child(_boton_finalizar_invasion)
	_estado_eventos_invasion = Label.new()
	_estado_eventos_invasion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_eventos_invasion.text = "Preparando el sistema de eventos…"
	_panel_eventos_invasion.add_child(_estado_eventos_invasion)
	_actualizar_estado_eventos()


func _iniciar_invasion_admin() -> void:
	if not _es_admin() or not is_instance_valid(_invasion_manager):
		return
	var especie := "Zlish" if _selector_especie_invasion.selected == 0 else "Flaxis"
	var resultado: Variant = _invasion_manager.call("iniciar_invasion", especie, int(_cantidad_invasion.value), false)
	if resultado is Dictionary:
		_estado_eventos_invasion.text = str(resultado.get("mensaje", "No se pudo iniciar el evento."))
	_actualizar_estado_eventos()


func _finalizar_invasion_admin() -> void:
	if not _es_admin() or not is_instance_valid(_invasion_manager):
		return
	_invasion_manager.call("finalizar_invasion", "Finalizada desde el panel de administración.")
	_actualizar_estado_eventos()


func _actualizar_estado_eventos(_estado_recibido: Dictionary = {}) -> void:
	if not is_instance_valid(_estado_eventos_invasion):
		return
	if not is_instance_valid(_invasion_manager) or not _invasion_manager.has_method("obtener_estado"):
		_estado_eventos_invasion.text = "El gestor de invasiones todavía no está disponible."
		if is_instance_valid(_boton_iniciar_invasion):
			_boton_iniciar_invasion.disabled = true
		if is_instance_valid(_boton_finalizar_invasion):
			_boton_finalizar_invasion.disabled = true
		return
	var estado: Variant = _invasion_manager.call("obtener_estado")
	if not estado is Dictionary:
		return
	var activa := bool(estado.get("activa", false))
	if activa:
		_estado_eventos_invasion.text = "Invasión activa · %s · %d criaturas" % [str(estado.get("especie", "")), int(estado.get("criaturas_activas", 0))]
	else:
		_estado_eventos_invasion.text = "Sin invasiones activas. Las incursiones automáticas siguen habilitadas."
	if is_instance_valid(_boton_iniciar_invasion):
		_boton_iniciar_invasion.disabled = activa
	if is_instance_valid(_boton_finalizar_invasion):
		_boton_finalizar_invasion.disabled = not activa


func _agregar_seccion_aventuras(contenedor: VBoxContainer, texto: String) -> void:
	var separador := HSeparator.new()
	contenedor.add_child(separador)
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 11)
	contenedor.add_child(etiqueta)


func _agregar_boton_aventura(contenedor: VBoxContainer, nombre: String, destino: String, deshabilitado: bool = false) -> void:
	var boton := Button.new()
	boton.text = nombre
	boton.custom_minimum_size = Vector2(0, 26)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = deshabilitado
	boton.pressed.connect(_iniciar_aventura.bind(destino))
	PIXEL_UI_THEME.apply(boton, false)
	contenedor.add_child(boton)

func _actualizar_estado_aventuras() -> void:
	if not is_instance_valid(_estado_aventuras_admin):
		return
	if not is_instance_valid(_zone_manager):
		_estado_aventuras_admin.text = "ZoneManager todavía no está disponible."
		return
	_estado_aventuras_admin.text = ""


func _cerrar_inventario_para_viajar() -> void:
	var nodo: Node = self
	while is_instance_valid(nodo):
		if nodo.has_method("esta_abierto") and nodo.has_method("cerrar") and bool(nodo.call("esta_abierto")):
			nodo.call("cerrar")
			return
		nodo = nodo.get_parent()


func _controlador_viajes_admin() -> RefCounted:
	if not is_instance_valid(_adventure_travel_controller):
		_adventure_travel_controller = ADMIN_ADVENTURE_TRAVEL_SCRIPT.new()
	_adventure_travel_controller.call(
		"configurar",
		_zone_manager,
		_estado_aventuras_admin,
		Callable(self, "_cerrar_inventario_para_viajar"),
		Callable(self, "_mostrar_error_viaje_admin")
	)
	return _adventure_travel_controller


func _iniciar_aventura(destino: String) -> void:
	var controlador := _controlador_viajes_admin()
	if is_instance_valid(controlador):
		await controlador.call("iniciar_aventura", destino)


func _mostrar_error_viaje_admin(mensaje: String) -> void:
	if is_instance_valid(_inventario):
		if _inventario.has_method("abrir"):
			_inventario.call("abrir")
		var tabs := _inventario.get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
		if is_instance_valid(tabs):
			var indice := tabs.get_tab_idx_from_control(self)
			if indice >= 0:
				tabs.current_tab = indice
	if is_instance_valid(_estado_aventuras_admin):
		_estado_aventuras_admin.text = mensaje


func _limpiar_lista() -> void:
	_filas_dialogos_admin.clear()
	_etiqueta_cantidad_dialogos_admin = null
	# Desmontar inmediatamente los nodos viejos evita que una actualización
	# rápida de filtros deje dos cuadrículas visibles durante el mismo frame.
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()


func _cargar_lista() -> void:
	if _lista == null:
		return

	_limpiar_lista()

	if _modo == "criaturas":
		_cargar_criaturas()
	elif _modo == "objetos":
		_cargar_objetos()
	elif _modo == "dialogos":
		_cargar_dialogos()
	elif _modo == "edificios":
		_cargar_edificios()
	elif _modo == "aventuras":
		return
	else:
		_cargar_aldeanos()


func _cargar_edificios() -> void:
	_edificios_admin = [
		{"reino":"Torres","id":"castillo","nombre":"Castillo de Torres","sprite":"Castillo.png","acciones":[]},
		{"reino":"Torres","id":"panaderia","nombre":"Panadería","sprite":"Panaderia.png","acciones":[]},
		{"reino":"Torres","id":"posada","nombre":"Posada","sprite":"Posada.png","acciones":[{"nombre":"Recepción","servicio":"posada"},{"nombre":"Cocina","servicio":"cocina"}]},
		{"reino":"Torres","id":"forja","nombre":"Forja","sprite":"Forja.png","acciones":[{"nombre":"Reparar y fabricar","servicio":"forja"},{"nombre":"Fundir minerales","servicio":"horno"},{"nombre":"Yunque","servicio":"yunque"}]},
		{"reino":"Torres","id":"casa_estudio","nombre":"Estudio Oris","sprite":"Casa_de_Estudio_Oris.png","acciones":[]},
		{"reino":"Torres","id":"carpinteria","nombre":"Carpintería","sprite":"Carpinteria.png","acciones":[{"nombre":"Carpintería","servicio":"carpinteria"}]},
		{"reino":"Torres","id":"herbolario","nombre":"Herbolario","sprite":"Herbolario.png","acciones":[{"nombre":"Elaboración","servicio":"herbolario_elaboracion"},{"nombre":"Procesamiento","servicio":"herbolario_procesamiento"}]},
		{"reino":"Torres","id":"vivero","nombre":"Vivero","sprite":"Vivero.png","acciones":[]},
		{"reino":"Torres","id":"biblioteca","nombre":"Biblioteca","sprite":"Biblioteca.png","acciones":[]},
		{"reino":"Torres","id":"archivo_real","nombre":"Archivo Real","sprite":"Archivo_Real.png","acciones":[]},
		{"reino":"Torres","id":"centro_expediciones","nombre":"Centro de Expediciones","sprite":"Centro de Expediciones.png","acciones":[{"nombre":"Expediciones","servicio":"centro_expediciones"}]},
		{"reino":"Torres","id":"clinica","nombre":"Clínica","sprite":"Clinica.png","acciones":[{"nombre":"Tienda","servicio":"clinica"}]},
		{"reino":"Torres","id":"cuartel","nombre":"Cuartel de la Guardia","sprite":"Cuartel_de_la_Guardia.png","acciones":[{"nombre":"Arsenal","servicio":"cuartel_armas"},{"nombre":"Entrenamiento","servicio":"cuartel_entrenamiento"}]},
		{"reino":"Torres","id":"casa_comercio","nombre":"Casa de Comercio","sprite":"Casa_de_Comercio.png","acciones":[]},
		{"reino":"Torres","id":"taberna","nombre":"Taberna","sprite":"Taberna.png","acciones":[{"nombre":"Tienda","servicio":"taberna"}]},
		{"reino":"Torres","id":"escuela","nombre":"Escuela de Oficios","sprite":"Escuela.png","acciones":[]},
		{"reino":"Torres","id":"registro","nombre":"Registro de la Puerta","sprite":"Registro_de_la_Puerta.png","acciones":[{"nombre":"Pasaje exterior","servicio":"pasaje_exterior"}]},
		{"reino":"Torres","id":"sala_consejo","nombre":"Sala del Consejo","sprite":"Sala_del_Consejo.png","acciones":[{"nombre":"Registro del Consejo","servicio":"consejo"}]},
		{"reino":"Torres","id":"reparaciones","nombre":"Taller de Reparaciones","sprite":"Taller_de_Reparaciones.png","acciones":[]},
		{"reino":"Torres","id":"granero","nombre":"Granero","sprite":"Granero.png","acciones":[]},
		{"reino":"Torres","id":"molino","nombre":"Molino","sprite":"Molino.png","acciones":[]},
		{"reino":"Torres","id":"corrales","nombre":"Corrales","sprite":"Corrales.png","acciones":[]},
		{"reino":"Torres","id":"casa_bruna","nombre":"Casa de Bruna","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_elian","nombre":"Casa de Elian","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_darven","nombre":"Casa de Darven","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_saira","nombre":"Casa de Saira","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_narel","nombre":"Casa de Narel","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_granjeros","nombre":"Casa de los Agricultores","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_01","nombre":"Casa vacía 01","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_02","nombre":"Casa vacía 02","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_03","nombre":"Casa vacía 03","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_04","nombre":"Casa vacía 04","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_05","nombre":"Casa vacía 05","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_06","nombre":"Casa vacía 06","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_07","nombre":"Casa vacía 07","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_08","nombre":"Casa vacía 08","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_10","nombre":"Casa vacía 10","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Torres","id":"casa_vacia_11","nombre":"Casa vacía 11","sprite":"Casa_Comun.png","acciones":[]},
		{"reino":"Froslia","id":"centro_expediciones","nombre":"Centro de Expediciones","sprite":"Centro de Expediciones.png","acciones":[{"nombre":"Expediciones","servicio":"centro_expediciones"}]},
		{"reino":"Froslia","id":"escuela","nombre":"Escuela","sprite":"Escuela.png","acciones":[]},
		{"reino":"Froslia","id":"cuartel","nombre":"Cuartel de la Guardia","sprite":"Cuartel_de_la_Guardia.png","acciones":[{"nombre":"Arsenal","servicio":"cuartel_armas"},{"nombre":"Entrenamiento","servicio":"cuartel_entrenamiento"}]}
	]
	var edificios_visibles: Array[Dictionary] = []
	for edificio in _edificios_admin:
		var coincide_reino := _filtro_reino_edificios == "todos" or str(edificio.get("reino", "")) == _filtro_reino_edificios
		var plantilla := _obtener_plantilla_edificio(edificio)
		var coincide_menu := (
			_filtro_menu_edificios == "todos"
			or (_filtro_menu_edificios == "con_menu" and plantilla != "sin_menu")
			or _filtro_menu_edificios == plantilla
		)
		if coincide_reino and coincide_menu:
			var edificio_ordenado := edificio.duplicate(true)
			edificio_ordenado["plantilla_ui"] = plantilla
			edificios_visibles.append(edificio_ordenado)
	if _filtro_menu_edificios == "con_menu":
		edificios_visibles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var orden := ["tienda", "dos_paneles", "personalizada"]
			return orden.find(str(a.get("plantilla_ui", ""))) < orden.find(str(b.get("plantilla_ui", "")))
		)
	var seleccion_valida := false
	for edificio in edificios_visibles:
		if str(edificio.get("id", "")) == _edificio_seleccionado and str(edificio.get("reino", "")) == _reino_edificio_seleccionado:
			seleccion_valida = true
			break
	if not seleccion_valida and not edificios_visibles.is_empty():
		_edificio_seleccionado = str(edificios_visibles[0].get("id", ""))
		_reino_edificio_seleccionado = str(edificios_visibles[0].get("reino", "Torres"))
	var grupo_edificios := ButtonGroup.new()
	var cuadricula: GridContainer = null
	var plantilla_actual := ""
	for edificio in edificios_visibles:
		var plantilla := str(edificio.get("plantilla_ui", _obtener_plantilla_edificio(edificio)))
		if _filtro_menu_edificios == "con_menu" and plantilla != plantilla_actual:
			plantilla_actual = plantilla
			var titulo_grupo := Label.new()
			titulo_grupo.name = "AdminBuildingSectionTitle"
			titulo_grupo.text = _nombre_plantilla_ui(plantilla)
			titulo_grupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			titulo_grupo.custom_minimum_size = Vector2(0.0, 22.0)
			titulo_grupo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			titulo_grupo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			titulo_grupo.add_theme_font_size_override("font_size", 10)
			titulo_grupo.add_theme_color_override("font_color", Color("#E8C98F"))
			_lista.add_child(titulo_grupo)
			cuadricula = _crear_cuadricula_edificios()
			_lista.add_child(cuadricula)
		elif cuadricula == null:
			cuadricula = _crear_cuadricula_edificios()
			_lista.add_child(cuadricula)
		var id := str(edificio.get("id", ""))
		var reino := str(edificio.get("reino", "Torres"))
		var sprite_ruta := _ruta_sprite_edificio(edificio)
		var textura := load(sprite_ruta) as Texture2D if ResourceLoader.exists(sprite_ruta) else null
		var boton := Button.new()
		boton.name = "Edificio_%s_%s" % [reino, id]
		boton.text = ""
		boton.custom_minimum_size = Vector2(64.0, 64.0)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		boton.toggle_mode = true
		boton.button_group = grupo_edificios
		boton.button_pressed = id == _edificio_seleccionado and reino == _reino_edificio_seleccionado
		boton.pressed.connect(_seleccionar_edificio_admin.bind(id, reino))
		PIXEL_UI_THEME.apply(boton, false)
		cuadricula.add_child(boton)
		if textura != null:
			var imagen := TextureRect.new()
			imagen.name = "Sprite"
			imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			imagen.offset_left = 5.0
			imagen.offset_top = 5.0
			imagen.offset_right = -5.0
			imagen.offset_bottom = -5.0
			imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			imagen.texture = textura
			boton.add_child(imagen)
		seleccion_valida = seleccion_valida or (id == _edificio_seleccionado and reino == _reino_edificio_seleccionado)
	if edificios_visibles.is_empty():
		var aviso := Label.new()
		aviso.text = "No hay edificios que coincidan con estos filtros."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(aviso)


func _crear_cuadricula_edificios() -> GridContainer:
	var cuadricula := GridContainer.new()
	cuadricula.name = "AdminBuildingsGrid"
	cuadricula.columns = 4
	cuadricula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuadricula.add_theme_constant_override("h_separation", 6)
	cuadricula.add_theme_constant_override("v_separation", 6)
	return cuadricula


func _seleccionar_edificio_admin(edificio_id: String, reino: String) -> void:
	_edificio_seleccionado = edificio_id
	_reino_edificio_seleccionado = reino
	_mostrar_detalle()


func _al_cambiar_filtro_menu(indice: int) -> void:
	if not is_instance_valid(_filtro_menu_selector):
		return
	_filtro_menu_edificios = str(_filtro_menu_selector.get_item_metadata(indice))
	_cargar_lista()
	_mostrar_detalle()


func _al_cambiar_filtro_reino(indice: int) -> void:
	if not is_instance_valid(_filtro_reino_selector):
		return
	_filtro_reino_edificios = str(_filtro_reino_selector.get_item_metadata(indice))
	_cargar_lista()
	_mostrar_detalle()


func _nombre_plantilla_ui(plantilla: String) -> String:
	match plantilla:
		"tienda": return "TIENDAS"
		"dos_paneles": return "DOS PANELES"
		"personalizada": return "PERSONALIZADAS"
		_: return "SIN MENÚ"


func _detectar_menu_edificio(edificio: Dictionary) -> bool:
	return _obtener_plantilla_edificio(edificio) != "sin_menu"


func _obtener_plantilla_edificio(edificio: Dictionary) -> String:
	var id := str(edificio.get("id", "")).strip_edges().to_lower()
	if _edificio_tiene_tienda(id) or id in ["panaderia", "carpinteria", "herbolario"]:
		return "tienda"
	var acciones_variant: Variant = edificio.get("acciones", [])
	var tiene_interfaz := false
	if acciones_variant is Array:
		for accion_variant in acciones_variant as Array:
			if not accion_variant is Dictionary:
				continue
			var servicio := str((accion_variant as Dictionary).get("servicio", ""))
			if _servicio_tiene_interfaz_registrada(servicio):
				tiene_interfaz = true
				break
	if not tiene_interfaz:
		return "sin_menu"
	if id in [
		"forja", "horno", "centro_expediciones",
		"cuartel"
	]:
		return "dos_paneles"
	return "personalizada"


func _servicio_tiene_interfaz_registrada(servicio: String) -> bool:
	return servicio in [
		"posada", "cocina", "forja", "horno", "yunque", "panaderia",
		"carpinteria", "herbolario", "herbolario_elaboracion", "herbolario_procesamiento",
		"centro_expediciones", "viaje_reinos", "cuartel", "cuartel_licencia",
		"cuartel_armas", "cuartel_entrenamiento", "consejo", "taberna",
		"pasaje_exterior"
	]


func _ruta_sprite_edificio(edificio: Dictionary) -> String:
	var reino := str(edificio.get("reino", "Torres"))
	return "res://assets/art/kingdom/%s/Edificios/%s" % [reino, str(edificio.get("sprite", ""))]


func _mostrar_detalle_edificio() -> void:
	_limpiar_detalle()
	_boton_accion.visible = false
	_cantidad.visible = false
	var edificio: Dictionary = {}
	for entrada in _edificios_admin:
		if str(entrada.get("id", "")) == _edificio_seleccionado and str(entrada.get("reino", "Torres")) == _reino_edificio_seleccionado:
			edificio = entrada
			break
	if edificio.is_empty():
		_estado.visible = true
		_estado.text = "Selecciona un edificio."
		return
	_estado.visible = false
	var ruta := _ruta_sprite_edificio(edificio)
	var textura := load(ruta) as Texture2D
	var imagen := TextureRect.new()
	imagen.custom_minimum_size = Vector2(0, 96)
	imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	imagen.texture = textura
	_detalle.add_child(imagen)
	var titulo := Label.new()
	titulo.text = str(edificio.get("nombre", "Edificio"))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	_detalle.add_child(titulo)
	var estado_menu := Label.new()
	estado_menu.text = "Interfaz disponible" if _detectar_menu_edificio(edificio) else "Sin interfaz registrada"
	estado_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	estado_menu.add_theme_font_size_override("font_size", 9)
	_detalle.add_child(estado_menu)
	var subtitulo := Label.new()
	subtitulo.text = "Accesos"
	subtitulo.add_theme_font_size_override("font_size", 10)
	_detalle.add_child(subtitulo)
	var acciones_grid := GridContainer.new()
	acciones_grid.name = "AdminBuildingActionsGrid"
	acciones_grid.columns = 2
	acciones_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acciones_grid.add_theme_constant_override("h_separation", 5)
	acciones_grid.add_theme_constant_override("v_separation", 5)
	_detalle.add_child(acciones_grid)
	var teletransporte := Button.new()
	teletransporte.name = "TeletransportarEdificioAdmin"
	teletransporte.text = "Teletransporte"
	# Evitar que las etiquetas largas desborden los botones del panel.
	
	teletransporte.custom_minimum_size = Vector2(0, 26)
	teletransporte.clip_text = true
	teletransporte.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	teletransporte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teletransporte.pressed.connect(_teletransportar_a_edificio_admin.bind(_edificio_seleccionado, ""))
	PIXEL_UI_THEME.apply(teletransporte, false)
	acciones_grid.add_child(teletransporte)
	if _edificio_tiene_tienda(_edificio_seleccionado):
		var ver_tienda := Button.new()
		ver_tienda.name = "VerTiendaAdmin"
		ver_tienda.text = "Tienda"
		# Evitar que las etiquetas largas desborden los botones del panel.
		
		ver_tienda.custom_minimum_size = Vector2(0, 26)
		ver_tienda.clip_text = true
		ver_tienda.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ver_tienda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ver_tienda.pressed.connect(_abrir_tienda_edificio_admin.bind(_edificio_seleccionado))
		PIXEL_UI_THEME.apply(ver_tienda, false)
		acciones_grid.add_child(ver_tienda)
	var acciones_variant: Variant = edificio.get("acciones", [])
	if acciones_variant is Array:
		for accion_variant in acciones_variant as Array:
			if not accion_variant is Dictionary:
				continue
			var accion := accion_variant as Dictionary
			var servicio_accion := str(accion.get("servicio", "")).strip_edges().to_lower()
			# Si la acción solo abre la tienda del mismo edificio, el botón
			# "Ver tienda" ya cubre esa función. Evitar mostrarla dos veces.
			if _edificio_tiene_tienda(_edificio_seleccionado) and servicio_accion == _edificio_seleccionado and servicio_accion in ["taberna", "clinica"]:
				continue
			var boton := Button.new()
			boton.text = str(accion.get("nombre", "Abrir"))
			# Evitar que las etiquetas largas desborden los botones del panel.
			
			boton.custom_minimum_size = Vector2(0, 26)
			boton.clip_text = true
			boton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			boton.pressed.connect(_teletransportar_a_edificio_admin.bind(_edificio_seleccionado, str(accion.get("servicio", ""))))
			PIXEL_UI_THEME.apply(boton, false)
			acciones_grid.add_child(boton)
	if (acciones_variant as Array).is_empty() and not _edificio_tiene_tienda(_edificio_seleccionado):
		var vacio := Label.new()
		vacio.text = "Sin funciones adicionales."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detalle.add_child(vacio)


func _edificio_tiene_tienda(edificio_id: String) -> bool:
	return edificio_id in ["panaderia", "forja", "casa_comercio", "taberna", "clinica"]


func _abrir_tienda_edificio_admin(edificio_id: String) -> void:
	if not _es_admin():
		return
	var grupo_reino := "froslia_reino" if _reino_edificio_seleccionado == "Froslia" else "torres_reino"
	var reino := get_tree().get_first_node_in_group(grupo_reino)
	if not is_instance_valid(reino) or not reino.has_method("abrir_tienda_admin"):
		Events.notification_pushed.emit("No se encontró el sistema de tiendas de " + _reino_edificio_seleccionado + ".")
		return
	reino.call("abrir_tienda_admin", edificio_id, _inventario, _world_items, _jugador)


func _teletransportar_a_edificio_admin(edificio_id: String, servicio: String) -> void:
	var grupo_reino := "froslia_reino" if _reino_edificio_seleccionado == "Froslia" else "torres_reino"
	var reino := get_tree().get_first_node_in_group(grupo_reino)
	if not is_instance_valid(reino) or not reino.has_method("teletransportar_admin_a_edificio"):
		Events.notification_pushed.emit("No se encontró el reino activo de " + _reino_edificio_seleccionado + ".")
		return
	# La Posada abre su propia ventana; cerrar el inventario/Admin evita que
	# ambas interfaces queden apiladas una dentro de la otra.
	if edificio_id == "posada" and servicio in ["posada", "cocina"] and is_instance_valid(_inventario):
		_inventario.cerrar()
	reino.call("teletransportar_admin_a_edificio", edificio_id, servicio)
	if servicio.is_empty():
		Events.notification_pushed.emit("Te has trasladado a " + edificio_id.replace("_", " ") + ".")


func _cargar_criaturas() -> void:
	var criaturas: Array[Dictionary] = WorldData.obtener_criaturas()
	criaturas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
	)

	var cuadricula := _crear_cuadricula()
	for criatura in criaturas:
		var nombre := str(criatura.get("nombre", "Criatura"))
		_crear_celda_sprite(cuadricula, nombre, _obtener_sprite_criatura(nombre), criatura)


func _cargar_objetos() -> void:
	if _world_items == null or not is_instance_valid(_world_items):
		var aviso := Label.new()
		aviso.text = "No se encontró el catálogo de objetos."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(aviso)
		return

	var catalogo: Array[Dictionary] = _world_items.obtener_catalogo()
	var grupos: Dictionary = {}
	var ordenes_grupos: Dictionary = {}

	if catalogo.is_empty():
		var aviso := Label.new()
		aviso.text = "Cargando objetos desde Supabase..." if not _world_items.catalogo_disponible else "El catálogo no contiene objetos."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(aviso)
		return

	for item in catalogo:
		var categoria_variant: Variant = item.get("categoria", {})
		var categoria: Dictionary = categoria_variant as Dictionary if categoria_variant is Dictionary else {}
		var grupo := str(categoria.get("nombre", "Sin categoría")).strip_edges()
		if grupo.is_empty():
			grupo = "Sin categoría"
		if not grupos.has(grupo):
			grupos[grupo] = []
			ordenes_grupos[grupo] = int(categoria.get("orden", 999))
		grupos[grupo].append(item)

	var claves: Array = grupos.keys()
	claves.sort_custom(func(a: Variant, b: Variant) -> bool:
		var orden_a := int(ordenes_grupos.get(str(a), 999))
		var orden_b := int(ordenes_grupos.get(str(b), 999))
		if orden_a == orden_b:
			return str(a).to_lower() < str(b).to_lower()
		return orden_a < orden_b
	)

	for grupo in claves:
		var separador := Label.new()
		separador.text = str(grupo)
		separador.add_theme_font_size_override("font_size", 12)
		_lista.add_child(separador)

		var objetos: Array = grupos[grupo]
		objetos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
		)

		var cuadricula := _crear_cuadricula()
		for item in objetos:
			var nombre := str(item.get("nombre", "Objeto"))
			var icono := ItemIconResolver.obtener_icono(item)
			if icono != null:
				_crear_celda_sprite(cuadricula, nombre, icono, item)
			else:
				_crear_fila(nombre, item)


func _al_catalogo_objetos_disponible(_items: Array) -> void:
	if _modo == "objetos" and visible:
		_cargar_objetos()
	elif _modo == "economia" and visible:
		_actualizar_panel_economia_admin()


func _cargar_aldeanos() -> void:
	var personajes: Array[Dictionary] = WorldData.obtener_personajes_game()
	if personajes.is_empty():
		var aviso := Label.new()
		aviso.text = "No hay aldeanos disponibles."
		_lista.add_child(aviso)
		return
	var grupos: Dictionary = {}
	for personaje in personajes:
		var clave_reino := _clave_reino_aldeano(personaje)
		if not grupos.has(clave_reino):
			grupos[clave_reino] = []
		(grupos[clave_reino] as Array).append(personaje)
	var claves_reinos: Array = grupos.keys()
	claves_reinos.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _nombre_reino_aldeano(str(a)).to_lower() < _nombre_reino_aldeano(str(b)).to_lower()
	)
	for clave_reino_variant in claves_reinos:
		var clave_reino := str(clave_reino_variant)
		var seccion := PanelContainer.new()
		seccion.name = "Kingdom_" + clave_reino
		seccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seccion.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
		var margen: MarginContainer = MENU_LAYOUT.crear_margen_interior(
			seccion,
			8,
			"KingdomMargin",
			6,
			8,
			7
		)
		margen.size_flags_horizontal = Control.SIZE_FILL
		margen.size_flags_vertical = Control.SIZE_FILL
		var contenido := VBoxContainer.new()
		contenido.add_theme_constant_override("separation", 6)
		margen.add_child(contenido)
		var titulo := Label.new()
		titulo.name = "KingdomHeading"
		titulo.text = _nombre_reino_aldeano(clave_reino).to_upper()
		titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
		titulo.add_theme_font_size_override("font_size", 12)
		contenido.add_child(titulo)
		var cuadricula := GridContainer.new()
		cuadricula.name = "KingdomCharacterGrid"
		cuadricula.columns = 4
		cuadricula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cuadricula.add_theme_constant_override("h_separation", 5)
		cuadricula.add_theme_constant_override("v_separation", 5)
		contenido.add_child(cuadricula)
		var habitantes: Array = grupos[clave_reino]
		habitantes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
		)
		for personaje in habitantes:
			var nombre := str(personaje.get("nombre", "Personaje"))
			var saldo := _obtener_saldo_personaje(str(personaje.get("id", "")))
			var datos_fila: Dictionary = personaje.duplicate(true)
			datos_fila["_saldo_economico_actual"] = saldo
			_crear_celda_sprite(cuadricula, nombre + "\n" + _formatear_monedas(saldo), _obtener_retrato_cara_aldeano(personaje), datos_fila)
		_lista.add_child(seccion)


func _clave_reino_aldeano(personaje: Dictionary) -> String:
	# El ID del reino es la relación estable del catálogo; no depender de que
	# reinos_game ya haya terminado de indexarse para reconocer Omnisia.
	if str(personaje.get("reino_game_id", "")).strip_edges() == "c32fb9f8-a9bf-4fbf-ad91-3aa851c96c5a":
		return "omnisia"
	for campo in ["reino_clave", "reino", "reino_nombre", "nacionalidad"]:
		var valor := str(personaje.get(campo, "")).strip_edges().to_lower()
		if valor.contains("omnisia"):
			return "omnisia"
		if valor.contains("frosl"):
			return "froslia"
		if valor.contains("torres"):
			return "torres"
	var reino_id := str(personaje.get("reino_game_id", personaje.get("reino_id", ""))).strip_edges()
	if not reino_id.is_empty():
		for reino in WorldData.obtener_reinos_game():
			if str(reino.get("id", "")).strip_edges() == reino_id:
				var clave := str(reino.get("clave", reino.get("nombre", ""))).strip_edges().to_lower()
				if clave.contains("omnisia"):
					return "omnisia"
				if clave.contains("frosl"):
					return "froslia"
				if clave.contains("torres"):
					return "torres"
	return "sin_reino"


func _nombre_reino_aldeano(clave: String) -> String:
	if clave == "omnisia":
		return "Omnisia"
	if clave == "froslia":
		return "Froslia"
	if clave == "torres":
		return "Torres"
	for reino in WorldData.obtener_reinos_game():
		if str(reino.get("clave", "")).strip_edges().to_lower() == clave.to_lower() or str(reino.get("id", "")).strip_edges().to_lower() == clave.to_lower():
			return str(reino.get("nombre", clave.capitalize()))
	return clave.replace("_", " ").capitalize()


func _al_catalogo_personajes_actualizado() -> void:
	if not visible or _modo not in ["aldeanos", "dialogos"]:
		return
	if _modo == "dialogos":
		_al_mundo_actualizado_dialogos()
		return
	var personaje_id := str(_seleccion.get("id", "")).strip_edges()
	_cargar_lista()
	if not personaje_id.is_empty():
		var personaje: Dictionary = WorldData.obtener_personaje_game_por_id(personaje_id)
		if not personaje.is_empty():
			_seleccionar(personaje)
			return
	_seleccion.clear()
	_mostrar_detalle()


func _al_mundo_actualizado_dialogos() -> void:
	if _modo != "dialogos" or not visible:
		return
	var personaje_id := str(_seleccion.get("id", "")).strip_edges()
	_cargar_lista()
	if not personaje_id.is_empty():
		var personaje: Dictionary = WorldData.obtener_personaje_game_por_id(personaje_id)
		if not personaje.is_empty():
			_seleccionar_personaje_dialogos(personaje)
			return
	_seleccion.clear()
	_dialogos_admin.clear()
	_dialogo_seleccionado_admin = -1
	_mostrar_detalle()


func _cargar_dialogos() -> void:
	if not WorldData.cargado:
		var aviso := Label.new()
		aviso.text = "Esperando los datos del mundo..."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(aviso)
		return

	var personajes: Array[Dictionary] = WorldData.obtener_personajes_game()
	personajes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")).to_lower() < str(b.get("nombre", "")).to_lower()
	)
	if personajes.is_empty():
		var aviso := Label.new()
		aviso.text = "No hay personajes disponibles."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista.add_child(aviso)
		return

	var busqueda := LineEdit.new()
	busqueda.placeholder_text = "Buscar personaje..."
	busqueda.clear_button_enabled = true
	busqueda.custom_minimum_size = Vector2(0, 30)
	busqueda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_child(busqueda)

	_etiqueta_cantidad_dialogos_admin = Label.new()
	_etiqueta_cantidad_dialogos_admin.add_theme_font_size_override("font_size", 10)
	_lista.add_child(_etiqueta_cantidad_dialogos_admin)

	for personaje in personajes:
		var personaje_id := str(personaje.get("id", "")).strip_edges()
		if personaje_id.is_empty():
			continue
		var registros: Array[Dictionary] = WorldData.obtener_dialogos_game_de_personaje(personaje_id)
		var resumen := _resumen_contenido_dialogos(registros)
		var nombre := str(personaje.get("nombre", "Personaje"))
		var boton := Button.new()
		boton.text = nombre + "\n" + resumen
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.custom_minimum_size = Vector2(0, 36)
		boton.add_theme_font_size_override("font_size", 9)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.set_meta("nombre_dialogo", nombre.to_lower())
		boton.pressed.connect(_seleccionar_personaje_dialogos.bind(personaje))
		PIXEL_UI_THEME.apply(boton, false)
		_lista.add_child(boton)
		_filas_dialogos_admin.append(boton)

	busqueda.text_changed.connect(_filtrar_personajes_dialogos_admin)
	_filtrar_personajes_dialogos_admin(busqueda.text)


func _filtrar_personajes_dialogos_admin(texto: String) -> void:
	var filtro := texto.strip_edges().to_lower()
	var visibles := 0
	for boton in _filas_dialogos_admin:
		if not is_instance_valid(boton):
			continue
		var coincide := filtro.is_empty() or str(boton.get_meta("nombre_dialogo", "")).contains(filtro)
		boton.visible = coincide
		if coincide:
			visibles += 1
	if is_instance_valid(_etiqueta_cantidad_dialogos_admin):
		_etiqueta_cantidad_dialogos_admin.text = "%d de %d personajes" % [visibles, _filas_dialogos_admin.size()]


func _resumen_contenido_dialogos(registros: Array[Dictionary]) -> String:
	var variantes_total := 0
	var temas_total := 0
	for registro in registros:
		var contenido_variant: Variant = registro.get("dialogo", {})
		if not contenido_variant is Dictionary:
			continue
		var contenido := contenido_variant as Dictionary
		var variantes_variant: Variant = contenido.get("variantes", [])
		if variantes_variant is Array:
			variantes_total += (variantes_variant as Array).size()
		elif contenido.has("lineas"):
			variantes_total += 1
		var temas_variant: Variant = contenido.get("temas_conversacion", [])
		if temas_variant is Array:
			temas_total += (temas_variant as Array).size()
	return "%d variantes · %d temas" % [variantes_total, temas_total]


func _seleccionar_personaje_dialogos(personaje: Dictionary) -> void:
	_seleccion = personaje.duplicate(true)
	if is_instance_valid(_retrato_dialogo_admin):
		_retrato_dialogo_admin.texture = _obtener_retrato_cara_aldeano(_seleccion)
		_retrato_dialogo_admin.visible = _retrato_dialogo_admin.texture != null
		_retrato_dialogo_admin.custom_minimum_size = Vector2(0, 84)
	if is_instance_valid(_nombre_retrato_dialogo_admin):
		_nombre_retrato_dialogo_admin.text = str(_seleccion.get("nombre", ""))
		_nombre_retrato_dialogo_admin.visible = not _nombre_retrato_dialogo_admin.text.is_empty()
	_dialogos_admin = WorldData.obtener_dialogos_game_de_personaje(str(personaje.get("id", "")))
	_dialogos_admin.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("clave", "")).to_lower() < str(b.get("clave", "")).to_lower()
	)
	_dialogo_seleccionado_admin = 0 if not _dialogos_admin.is_empty() else -1
	_mostrar_detalle()


func _obtener_retrato_cara_aldeano(personaje: Dictionary) -> Texture2D:
	var reino := _clave_reino_aldeano(personaje)
	if reino == "sin_reino":
		return _obtener_sprite_aldeano(personaje)
	var claves: Array[String] = []
	for campo in ["asset_key", "sprite_key", "nombre_individual", "nombre_personaje", "nombre_npc", "nombre"]:
		var clave := str(personaje.get(campo, "")).strip_edges()
		if not clave.is_empty() and not claves.has(clave):
			claves.append(clave)
	var directorio := "Omnisia/Personajes/heads/" if reino == "omnisia" else ("Froslia/Personajes/Heads/" if reino == "froslia" else "Torres/Personajes/heads/")
	for clave in claves:
		var ruta := "res://assets/art/kingdom/" + directorio + clave + ".png"
		if ResourceLoader.exists(ruta):
			var textura := ResourceLoader.load(ruta) as Texture2D
			if textura != null:
				return textura
	return _obtener_sprite_aldeano(personaje)


func _obtener_sprite_aldeano(personaje: Dictionary) -> Texture2D:
	var personaje_id := str(personaje.get("id", "")).strip_edges()
	var reino := _clave_reino_aldeano(personaje)
	var directorio_reino := "Omnisia" if reino == "omnisia" else ("Froslia" if reino == "froslia" else "Torres")
	if not personaje_id.is_empty():
		var visual: Dictionary = WorldData.obtener_configuracion_visual_personaje_game(personaje_id)
		for campo in ["sprite_path", "portrait_path"]:
			var ruta := str(visual.get(campo, "")).strip_edges()
			if not ruta.is_empty():
				# Algunas configuraciones visuales conservan rutas anteriores a la
				# reorganización de assets. Primero intentamos la ruta registrada.
				if ruta.begins_with("res://") and ResourceLoader.exists(ruta):
					var textura_visual := ResourceLoader.load(ruta) as Texture2D
					if textura_visual != null:
						return textura_visual
				# Si la ruta anterior ya no existe, recuperamos el nombre del archivo
				# y buscamos el sprite equivalente en la carpeta vigente de Torres.
				var nombre_archivo := ruta.get_file()
				if not nombre_archivo.is_empty():
					var textura_legacy := _cargar_sprite_personaje_reino(directorio_reino, nombre_archivo.get_basename())
					if textura_legacy != null:
						return textura_legacy

	var claves: Array[String] = []
	for campo in ["sprite_key", "nombre_individual", "nombre_personaje", "nombre_npc", "nombre"]:
		var clave := str(personaje.get(campo, "")).strip_edges()
		if not clave.is_empty() and not claves.has(clave):
			claves.append(clave)
	for clave in claves:
		var textura := _cargar_sprite_personaje_reino(directorio_reino, clave)
		if textura != null:
			return textura

	# El sprite base también se movió a la carpeta de personajes de Torres.
	return _cargar_sprite_personaje_reino(directorio_reino, "Sprite-0004")


func _cargar_sprite_personaje_reino(reino: String, clave: String) -> Texture2D:
	var nombre := clave.strip_edges()
	if nombre.is_empty() or nombre.contains("/") or nombre.contains("\\"):
		return null
	var directorios := [
		"res://assets/art/kingdom/" + reino + "/Personajes/",
		"res://assets/art/kingdom/Torres/Personajes/",
		"res://assets/art/OLDcharacters/",
		"res://assets/art/characters/"
	]
	for directorio in directorios:
		var ruta: String = str(directorio) + nombre + ".png"
		if ResourceLoader.exists(ruta):
			var textura := ResourceLoader.load(ruta) as Texture2D
			if textura != null:
				return textura
		# Los nombres del catálogo pueden variar en mayúsculas/minúsculas.
		var acceso := DirAccess.open(directorio)
		if acceso == null:
			continue
		for archivo in acceso.get_files():
			if archivo.get_extension().to_lower() != "png":
				continue
			if archivo.get_basename().to_lower() != nombre.to_lower():
				continue
			var ruta_encontrada: String = str(directorio) + str(archivo)
			if ResourceLoader.exists(ruta_encontrada):
				var textura_encontrada := ResourceLoader.load(ruta_encontrada) as Texture2D
				if textura_encontrada != null:
					return textura_encontrada
	return null


func _crear_fila(nombre: String, datos: Dictionary) -> void:
	var boton := Button.new()
	boton.text = nombre
	boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	boton.custom_minimum_size = Vector2(0, 34)
	boton.pressed.connect(_seleccionar.bind(datos))
	PIXEL_UI_THEME.apply(boton, false)
	_lista.add_child(boton)


func _crear_cuadricula() -> GridContainer:
	var cuadricula := GridContainer.new()
	cuadricula.columns = 4
	cuadricula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuadricula.add_theme_constant_override("h_separation", 5)
	cuadricula.add_theme_constant_override("v_separation", 5)
	_lista.add_child(cuadricula)
	return cuadricula


func _crear_celda_sprite(contenedor: GridContainer, nombre: String, textura: Texture2D, datos: Dictionary) -> void:
	var partes_nombre := nombre.split("\n", false, 1)
	var nombre_visible := str(partes_nombre[0]) if not partes_nombre.is_empty() else nombre
	var texto_secundario := str(partes_nombre[1]) if partes_nombre.size() > 1 else ""
	var boton := Button.new()
	boton.text = ""
	boton.tooltip_text = nombre_visible
	boton.custom_minimum_size = Vector2(52, 52)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	boton.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	boton.pressed.connect(_seleccionar.bind(datos))
	PIXEL_UI_THEME.apply(boton, false)
	contenedor.add_child(boton)

	if textura != null:
		var imagen := TextureRect.new()
		imagen.name = "Sprite"
		imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		imagen.offset_left = 6.0
		imagen.offset_top = 6.0
		imagen.offset_right = -6.0
		imagen.offset_bottom = -6.0
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		imagen.texture = textura
		boton.add_child(imagen)
	else:
		# Un asset ausente nunca debe convertirse en una tarjeta vacía: las
		# iniciales mantienen identificable al habitante hasta corregir el arte.
		var iniciales := Label.new()
		iniciales.name = "SpriteFallback"
		iniciales.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		iniciales.text = nombre_visible.substr(0, 2).to_upper()
		iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		iniciales.add_theme_font_size_override("font_size", 16)
		iniciales.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(iniciales)
	if not texto_secundario.is_empty():
		var etiqueta_saldo := Label.new()
		etiqueta_saldo.name = "SaldoActual"
		etiqueta_saldo.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		etiqueta_saldo.offset_top = -14.0
		etiqueta_saldo.offset_bottom = -1.0
		etiqueta_saldo.text = nombre_visible + " · " + texto_secundario
		etiqueta_saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_saldo.add_theme_font_size_override("font_size", 8)
		etiqueta_saldo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(etiqueta_saldo)


func _obtener_sprite_criatura(nombre: String) -> Texture2D:
	var rutas := [
		"res://assets/art/creatures/" + nombre + ".png",
		"res://assets/art/creatures/" + nombre + ".PNG",
		"res://assets/art/creatures/" + nombre + "/" + nombre + ".png",
		"res://assets/art/creatures/" + nombre + "/" + nombre + ".PNG",
		"res://assets/art/creatures/" + nombre + "/" + nombre + "_Idle.png",
		"res://assets/art/creatures/" + nombre + "/" + nombre + "_Idle.PNG",
		"res://assets/art/creatures/" + nombre + "/" + nombre + "_Walking.png",
		"res://assets/art/creatures/" + nombre + "/" + nombre + "_Walking.PNG"
	]
	if nombre.to_lower() == "humano":
		rutas.push_front("res://assets/art/creatures/Humano.png")
	for ruta in rutas:
		if ResourceLoader.exists(ruta):
			var recurso: Resource = load(ruta)
			if recurso is Texture2D:
				return recurso as Texture2D
	return null


func _seleccionar(datos: Dictionary) -> void:
	_seleccion = datos.duplicate(true)
	_mostrar_detalle()


func _limpiar_detalle() -> void:
	for hijo in _detalle.get_children():
		if hijo == _estado or hijo == _boton_accion or hijo == _cantidad:
			continue
		_detalle.remove_child(hijo)
		hijo.queue_free()


func _mostrar_detalle() -> void:
	if _detalle == null or _modo in ["dones", "aventuras"]:
		return

	if _modo == "dialogos":
		_mostrar_detalle_dialogos()
		return
	if _modo == "edificios":
		_mostrar_detalle_edificio()
		return

	_boton_accion.visible = true
	_limpiar_detalle()

	if _seleccion.is_empty():
		_estado.text = "Selecciona un elemento para ver su información."
		_boton_accion.disabled = true
		_cantidad.visible = false
		return

	if _modo == "aldeanos":
		_mostrar_detalle_aldeano()
		return

	var nombre := str(_seleccion.get("nombre", "Elemento"))
	var descripcion := str(_seleccion.get("descripcion", "Sin descripción."))

	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(120, 120)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if _modo == "criaturas":
		icono.texture = _obtener_sprite_criatura(nombre)
	else:
		icono.texture = ItemIconResolver.obtener_icono(_seleccion)

	_detalle.add_child(icono)
	_detalle.move_child(icono, 0)

	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 18)
	_detalle.add_child(titulo)
	_detalle.move_child(titulo, 1)

	var tiene_categoria := false
	if _modo == "objetos":
		var categoria_variant: Variant = _seleccion.get("categoria", {})
		if categoria_variant is Dictionary:
			var categoria := categoria_variant as Dictionary
			tiene_categoria = not categoria.is_empty()
			if tiene_categoria:
				var etiqueta_categoria := Label.new()
				etiqueta_categoria.text = "CATEGORÍA · " + str(categoria.get("nombre", "Sin categoría")).to_upper()
				etiqueta_categoria.tooltip_text = str(categoria.get("descripcion", ""))
				etiqueta_categoria.add_theme_font_size_override("font_size", 10)
				_detalle.add_child(etiqueta_categoria)
				_detalle.move_child(etiqueta_categoria, 2)

	var info := Label.new()
	info.text = descripcion
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(info)
	_detalle.move_child(info, 3 if tiene_categoria else 2)

	if _modo == "objetos":
		_cantidad.visible = true
		_boton_accion.text = "Dar al jugador"
	else:
		_cantidad.visible = false
		_boton_accion.text = "Invocar criatura"

	_boton_accion.disabled = false


func _mostrar_detalle_dialogos() -> void:
	_limpiar_detalle()
	_boton_accion.visible = false
	_cantidad.visible = false
	if _seleccion.is_empty():
		_estado.visible = true
		_estado.text = "Selecciona un personaje para explorar sus diálogos."
		if is_instance_valid(_retrato_dialogo_admin):
			_retrato_dialogo_admin.texture = null
			_retrato_dialogo_admin.visible = false
		if is_instance_valid(_nombre_retrato_dialogo_admin):
			_nombre_retrato_dialogo_admin.text = ""
			_nombre_retrato_dialogo_admin.visible = false
		return
	_estado.text = ""
	_estado.visible = false
	DIALOGUE_INSPECTOR.renderizar(_detalle, str(_seleccion.get("nombre", "Personaje")), _dialogos_admin)


func _obtener_saldo_personaje(personaje_id: String) -> int:
	if personaje_id.is_empty() or not is_instance_valid(GameState):
		return 0
	var cuenta: Dictionary = GameState.obtener_cuenta_hogar(personaje_id)
	return maxi(0, int(cuenta.get("saldo", 0)))


func _formatear_monedas(cantidad: int) -> String:
	return str(cantidad)


func _mostrar_detalle_aldeano() -> void:
	var nombre := str(_seleccion.get("nombre", "Personaje"))
	var personaje_id := str(_seleccion.get("id", ""))
	var npc: Creature = _buscar_npc_aldeano(personaje_id, nombre)
	var retrato := _obtener_retrato_cara_aldeano(_seleccion)
	var saldo_actual := _obtener_saldo_personaje(personaje_id)
	var perfil_economico: Dictionary = SupabaseClient.obtener_perfil_economico_personaje(personaje_id) if is_instance_valid(SupabaseClient) and SupabaseClient.has_method("obtener_perfil_economico_personaje") else {}
	var resultado_variant: Variant = ADMIN_VILLAGER_DETAIL_INSPECTOR.renderizar(
		_detalle,
		_seleccion,
		npc,
		retrato,
		saldo_actual,
		perfil_economico,
		_relationship_system,
		_boton_accion,
		_cantidad,
		Callable(self, "_crear_separador_tiempo"),
		Callable(self, "_nombres_dias"),
		Callable(self, "_crear_inspector_narrativo"),
		Callable(self, "_guardar_relacion_aldeano")
	)
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var campos_variant: Variant = resultado.get("campos", {})
	_campos_relacion = campos_variant as Dictionary if campos_variant is Dictionary else {}
	var boton_variant: Variant = resultado.get("boton", null)
	_boton_guardar_relacion = boton_variant as Button if boton_variant is Button else null


func _inspector_narrativo() -> RefCounted:
	if not is_instance_valid(_narrative_inspector):
		_narrative_inspector = NARRATIVE_INSPECTOR_SCRIPT.new()
	_narrative_inspector.call(
		"configurar",
		_detalle,
		_seleccion,
		_dialogue_system,
		_cutscene_director,
		_npc_conversation_system,
		_relationship_system,
		_atmosfera,
		_inventario,
		_estado,
		Callable(self, "_crear_separador_tiempo"),
		Callable(self, "_buscar_npc_aldeano"),
		Callable(self, "_es_admin")
	)
	return _narrative_inspector


func _crear_inspector_narrativo(personaje_id: String) -> void:
	var registros_variant: Variant = _inspector_narrativo().call("construir", personaje_id)
	_dialogos_admin.clear()
	if registros_variant is Array:
		for registro_variant in registros_variant as Array:
			if registro_variant is Dictionary:
				_dialogos_admin.append((registro_variant as Dictionary).duplicate(true))


func _cambiar_pestana_narrativa(pestana: String) -> void:
	_inspector_narrativo().call("_cambiar_pestana_narrativa", pestana)


func _mostrar_pestana_narrativa() -> void:
	_inspector_narrativo().call("_mostrar_pestana_narrativa")


func _evaluar_requisitos_narrativos(registro: Dictionary, contenido: Dictionary = {}) -> Dictionary:
	var resultado_variant: Variant = _inspector_narrativo().call(
		"_evaluar_requisitos_narrativos", registro, contenido
	)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _nombres_dias(dias_variant: Variant) -> String:
	if not dias_variant is Array or (dias_variant as Array).is_empty():
		return "Todos los días"
	var nombres := ["Día 1", "Día 2", "Día 3", "Día 4", "Día 5"]
	var resultado: Array[String] = []
	for dia_variant in dias_variant as Array:
		var dia := int(dia_variant)
		if dia >= 0 and dia < nombres.size():
			resultado.append(nombres[dia])
	return ", ".join(PackedStringArray(resultado)) if not resultado.is_empty() else "Sin días asignados"

func _buscar_npc_aldeano(personaje_id: String, nombre: String) -> Creature:
	for npc_variant in get_tree().get_nodes_in_group("torres_game_npc"):
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc: Creature = npc_variant as Creature
		if not personaje_id.is_empty() and str(npc.datos.get("personaje_game_id", "")) == personaje_id:
			return npc
		if str(npc.get_nombre_visual()).strip_edges().to_lower() == nombre.strip_edges().to_lower():
			return npc
	return null


func _guardar_relacion_aldeano() -> void:
	if not _es_admin() or _seleccion.is_empty() or _relationship_system == null:
		return
	var personaje_id := str(_seleccion.get("id", ""))
	var actual_variant: Variant = _relationship_system.call("obtener_relacion", personaje_id)
	if not actual_variant is Dictionary:
		_estado.text = "No se pudieron leer los valores actuales."
		return
	var actual := actual_variant as Dictionary
	var cambios := {}
	for clave in _campos_relacion:
		var campo := _campos_relacion[clave] as SpinBox
		cambios[clave] = float(campo.value) - float(actual.get(clave, 0.0))
	var resultado: Variant = _relationship_system.call("modificar_relacion", personaje_id, cambios)
	if resultado is Dictionary and not (resultado as Dictionary).is_empty():
		_estado.text = "Valores de relación actualizados."
	else:
		_estado.text = "No se pudieron guardar los valores."


func _teletransportar_a_aldeano() -> void:
	if not _es_admin() or _seleccion.is_empty():
		return
	var npc: Creature = _buscar_npc_aldeano(str(_seleccion.get("id", "")), str(_seleccion.get("nombre", "")))
	if npc == null:
		_estado.text = "El personaje no está presente en esta zona."
		return
	if _zone_manager == null or not is_instance_valid(_zone_manager):
		_estado.text = "No se encontró el administrador de zonas."
		return
	var zona: Node = _zone_manager.call("obtener_zona_actual") as Node
	if zona == null or not zona.has_method("teletransportar_jugador_a_npc"):
		_estado.text = "Esta zona todavía no permite teletransportarse hasta aldeanos."
		return
	if bool(zona.call("teletransportar_jugador_a_npc", npc)):
		_estado.text = "Te teletransportaste hasta " + str(_seleccion.get("nombre", "el aldeano")) + "."
	else:
		_estado.text = "No se pudo encontrar una posición segura junto al personaje."


func _ejecutar_accion() -> void:
	if _seleccion.is_empty():
		return

	if _modo == "criaturas":
		_invocar()
	elif _modo == "aldeanos":
		_teletransportar_a_aldeano()
	else:
		_dar_objeto()


func _invocar() -> void:
	var spawner := _world_entity_spawner
	if spawner == null or not is_instance_valid(spawner) or not spawner.has_method("summon_criatura"):
		_estado.text = "No se encontró WorldEntitySpawner."
		return

	var nombre := str(_seleccion.get("nombre", "")).strip_edges()
	var posicion := Vector2.ZERO
	if _jugador is Node2D and is_instance_valid(_jugador):
		posicion = (_jugador as Node2D).global_position
	var resultado: Variant = spawner.call("summon_criatura", nombre, posicion)

	if resultado is Dictionary and bool((resultado as Dictionary).get("ok", false)):
		_estado.text = "Invocada: " + str((resultado as Dictionary).get("nombre", nombre))
	elif resultado is Dictionary:
		_estado.text = str((resultado as Dictionary).get("mensaje", "No se pudo invocar."))
	else:
		_estado.text = "No se pudo invocar."


func _dar_objeto() -> void:
	var jugador := _jugador
	if jugador == null or not is_instance_valid(jugador):
		_estado.text = "No se encontró el jugador."
		return

	var inventario := _inventario
	if inventario == null or not is_instance_valid(inventario) or not inventario.has_method("agregar_objeto_desde_ui"):
		_estado.text = "No se encontró el inventario del jugador."
		return

	var cantidad := maxi(1, int(_cantidad.value))
	var objeto := _seleccion.duplicate(true)
	var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
	if item_id.is_empty():
		_estado.text = "El objeto seleccionado no tiene un item_id canónico."
		return
	# Volver a resolver el registro desde el catálogo evita entregar al runtime
	# una fila parcial del panel o un dato visual en lugar del objeto de inventario.
	var canonico := _world_items.buscar_item_por_id(item_id) if is_instance_valid(_world_items) else {}
	if canonico.is_empty():
		_estado.text = "El objeto aún no está disponible en el catálogo de inventario."
		return
	objeto = canonico
	objeto["id"] = item_id
	objeto["item_id"] = item_id
	objeto["cantidad"] = cantidad

	if inventario.call("agregar_objeto_desde_ui", objeto):
		_estado.text = "Añadido: " + str(objeto.get("nombre", "Objeto")) + " x" + str(cantidad)
	else:
		_estado.text = "No hay espacio suficiente en el inventario."

func _puede_controlar_tiempo() -> bool:
	# El panel de tiempo forma parte de las herramientas generales de Admin.
	# La autorización de entrada ya se valida con GarliaAuth.es_admin().
	return _es_admin()


func _servicio_controles_tiempo() -> RefCounted:
	if not is_instance_valid(_time_control_panel_service):
		_time_control_panel_service = ADMIN_TIME_CONTROL_PANEL_SCRIPT.new()
	_time_control_panel_service.call(
		"configurar",
		_atmosfera,
		Callable(self, "_crear_separador_tiempo")
	)
	return _time_control_panel_service


func _crear_panel_tiempo(contenedor: VBoxContainer) -> void:
	var panel_variant: Variant = _servicio_controles_tiempo().call("construir", contenedor)
	if panel_variant is ScrollContainer:
		_panel_tiempo = panel_variant as ScrollContainer
		_actualizar_panel_tiempo()


func _crear_separador_tiempo(texto: String) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 12)
	return etiqueta


func _actualizar_panel_tiempo() -> void:
	if not is_instance_valid(_time_control_panel_service):
		return
	_servicio_controles_tiempo().call("actualizar")


func _al_calendario_disponible() -> void:
	_actualizar_panel_tiempo()


func _al_cambio_calendario(_dia_del_anio: int, _anio: int) -> void:
	_actualizar_panel_tiempo()


func _al_cambio_estacion(_estacion: Dictionary) -> void:
	_actualizar_panel_tiempo()
