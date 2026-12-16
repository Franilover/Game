extends Control
class_name AdminInventory

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")

var _jugador: Player = null
var _world_entity_spawner: WorldEntitySpawner = null
var _inventario: GarliaInventory = null
var _world_items: GarliaWorldItems = null
var _modo: String = "criaturas"
var _seleccion: Dictionary = {}
var _lista: VBoxContainer
var _detalle: VBoxContainer
var _titulo: Label
var _estado: Label
var _cantidad: SpinBox
var _boton_accion: Button
var _botones: Dictionary = {}
var _menu_secciones_admin: PopupMenu = null
var _boton_selector_secciones: TextureButton = null
var _boton_cerrar_admin: TextureButton = null
var _zona_accesos_superiores: Control = null
var _panel_economia_admin: VBoxContainer = null
var _contenido_catalogo: HBoxContainer
var _panel_tiempo: ScrollContainer
var _atmosfera: WorldAtmosphere = null
var _estado_tiempo: Label
var _estado_tiempo_accion: Label
var _boton_bloqueo_tiempo: Button
var _botones_velocidad_tiempo: Dictionary = {}
var _hora_spin: SpinBox
var _minuto_spin: SpinBox
var _dias_spin: SpinBox
var _estacion_selector: OptionButton
var _anio_spin: SpinBox
var _relationship_system: Node = null
var _zone_manager: Node = null
var _campos_relacion: Dictionary = {}
var _boton_guardar_relacion: Button = null
var _dialogue_system: DialogueSystem = null
var _cutscene_director: CutsceneDirector = null
var _npc_conversation_system: Node = null
var _contenido_narrativo: VBoxContainer = null
var _pestana_narrativa := "dialogos"
var _dialogos_admin: Array[Dictionary] = []
var _dialogo_seleccionado_admin: int = -1
var _filas_dialogos_admin: Array[Button] = []
var _etiqueta_cantidad_dialogos_admin: Label = null
var _retrato_dialogo_admin: TextureRect = null
var _nombre_retrato_dialogo_admin: Label = null
var _escenas_admin: Array[Dictionary] = []
var _eventos_admin: Array[Dictionary] = []
var _botones_pestana_narrativa: Dictionary = {}
var _escenario_debug: Dictionary = {}
var _controles_debug: Dictionary = {}
var _resultado_debug: VBoxContainer = null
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
var _viaje_admin_en_curso: bool = false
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
	_boton_cerrar_admin.custom_minimum_size = Vector2(30, 30)
	_boton_cerrar_admin.ignore_texture_size = true
	_boton_cerrar_admin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_boton_cerrar_admin.texture_normal = preload("res://assets/art/UI/Menus/Default/X Button.png")
	_boton_cerrar_admin.texture_hover = _boton_cerrar_admin.texture_normal
	_boton_cerrar_admin.texture_pressed = _boton_cerrar_admin.texture_normal
	_boton_cerrar_admin.focus_mode = Control.FOCUS_NONE
	_boton_cerrar_admin.set_meta("ui_disable_hover_animation", true)
	_boton_cerrar_admin.visible = false
	_boton_cerrar_admin.position = Vector2(0, 4)
	_boton_cerrar_admin.size = Vector2(30, 30)
	_boton_cerrar_admin.pressed.connect(_cerrar_panel_admin)
	_zona_accesos_superiores.add_child(_boton_cerrar_admin)

	_boton_selector_secciones = TextureButton.new()
	_boton_selector_secciones.name = "AdminSectionsDropdownButton"
	_boton_selector_secciones.custom_minimum_size = Vector2(30, 30)
	_boton_selector_secciones.ignore_texture_size = true
	_boton_selector_secciones.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_boton_selector_secciones.texture_normal = preload("res://assets/art/UI/Menus/Default/Boton de Dropdown.png")
	_boton_selector_secciones.focus_mode = Control.FOCUS_NONE
	_boton_selector_secciones.set_meta("ui_disable_hover_animation", true)
	_boton_selector_secciones.visible = false
	_boton_selector_secciones.position = Vector2(38, 4)
	_boton_selector_secciones.size = Vector2(30, 30)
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
	etiqueta_menu.text = "Menú"
	etiqueta_menu.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_filtros_edificios.add_child(etiqueta_menu)
	_filtro_menu_selector = OptionButton.new()
	_filtro_menu_selector.custom_minimum_size = Vector2(132, 26)
	for opcion in [["Todos", "todos"], ["Con menú", "con_menu"], ["Sin menú", "sin_menu"]]:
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
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 5)
	titulo_columna.add_child(contenido)

	var izquierda := VBoxContainer.new()
	_columna_lista_admin = izquierda
	izquierda.custom_minimum_size = Vector2(112, 0)
	izquierda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izquierda.size_flags_vertical = Control.SIZE_EXPAND_FILL
	izquierda.size_flags_stretch_ratio = 0.22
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	scroll_detalle.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_detalle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_detalle.size_flags_stretch_ratio = 0.78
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
		_columna_lista_admin.size_flags_stretch_ratio = 0.5 if _modo == "edificios" else 0.22
	if is_instance_valid(_panel_detalle_admin):
		_panel_detalle_admin.visible = not es_dones and not es_aventuras and not es_eventos
		_panel_detalle_admin.size_flags_stretch_ratio = 0.5 if _modo == "edificios" else 0.78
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
	titulo.add_theme_font_size_override("font_size", 16)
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


func _iniciar_aventura(destino: String) -> void:
	if not GarliaAuth.es_admin():
		return
	if _viaje_admin_en_curso:
		return
	if destino.begins_with("omnisia:"):
		var capitulo_id := destino.trim_prefix("omnisia:")
		var capitulo: Dictionary = STORY_CATALOG.obtener_historia(capitulo_id)
		if capitulo.is_empty() or str(capitulo.get("historia_padre", "")) != "omnisia":
			_estado_aventuras_admin.text = "El capítulo de Omnisia no existe en el catálogo compartido."
			return
		GameState.world_state.flags["omnisia_capitulo_seleccionado"] = capitulo_id
		destino = "omnisia"
	if not is_instance_valid(_zone_manager):
		_estado_aventuras_admin.text = "No se encontró ZoneManager."
		return
	_viaje_admin_en_curso = true

	# Salir de una expedición o sesión 3D previa antes de capturar el retorno.
	# Así no se deja al jugador 2D oculto ni se intenta recargar una expedición
	# como si fuera una zona base.
	if _zone_manager.has_method("normalizar_origen_aventura_admin"):
		var origen_normalizado: bool = await _zone_manager.call("normalizar_origen_aventura_admin")
		if not origen_normalizado:
			_estado_aventuras_admin.text = "No se pudo preparar la zona actual para el viaje."
			_viaje_admin_en_curso = false
			return

	# Capturar primero el origen. Si falla, el panel permanece abierto y el
	# administrador puede leer el motivo sin perder el contexto.
	if not _zone_manager.has_method("preparar_retorno_aventura_admin") or not bool(_zone_manager.call("preparar_retorno_aventura_admin")):
		_estado_aventuras_admin.text = "No se pudo guardar el lugar de retorno. No se inició el viaje."
		_viaje_admin_en_curso = false
		return

	_cerrar_inventario_para_viajar()
	var resultado: bool = false
	match destino:
		"desconocido_3d":
			resultado = bool(_zone_manager.call("entrar_exploracion_3d")) if _zone_manager.has_method("entrar_exploracion_3d") else false
		"bosque":
			if await _asegurar_reino_base_admin() and _zone_manager.has_method("iniciar_expedicion"):
				resultado = bool(await _zone_manager.call("iniciar_expedicion", "primera_expedicion"))
				if resultado:
					resultado = await _esperar_tipo_zona_admin("expedicion:bosque")
		"saltus":
			if await _asegurar_reino_base_admin() and _zone_manager.has_method("iniciar_expedicion_saltus"):
				resultado = bool(await _zone_manager.call("iniciar_expedicion_saltus"))
		"reserva_carmesi":
			resultado = bool(await _zone_manager.call("entrar_reserva_carmesi")) if _zone_manager.has_method("entrar_reserva_carmesi") else false
		"omnisia":
			resultado = bool(await _zone_manager.call("entrar_omnisia")) if _zone_manager.has_method("entrar_omnisia") else false
		"bosque_que_escucha":
			resultado = bool(_zone_manager.call("entrar_historia_bosque", false)) if _zone_manager.has_method("entrar_historia_bosque") else false
		"mundo_abierto":
			_zone_manager.call("entrar_mundo_abierto")
			resultado = await _esperar_tipo_zona_admin("mundo_abierto")
		"torres":
			_zone_manager.call("entrar_reino", "torres")
			resultado = await _esperar_tipo_zona_admin("reino_torres")
		"froslia":
			_zone_manager.call("entrar_reino", "froslia")
			resultado = await _esperar_tipo_zona_admin("reino:froslia")
		_:
			resultado = false

	_viaje_admin_en_curso = false
	if resultado:
		return

	# Si el destino ya cambió pero su generador agotó el tiempo de espera,
	# conservar el retorno para que Admin nunca deje al personaje varado.
	var retorno_disponible := _zone_manager.has_method("puede_volver_aventura_admin") and bool(_zone_manager.call("puede_volver_aventura_admin"))
	if not retorno_disponible and _zone_manager.has_method("cancelar_retorno_aventura_admin"):
		_zone_manager.call("cancelar_retorno_aventura_admin")
	if retorno_disponible:
		_mostrar_error_viaje_admin("La zona sigue cargando. Puedes esperar o regresar con Ctrl+M.")
	else:
		_mostrar_error_viaje_admin("No se pudo iniciar '" + destino + "'. Revisa la consola para conocer el motivo.")


func _esperar_tipo_zona_admin(tipo_esperado: String) -> bool:
	# El cambio de tipo ocurre antes de que el primer mundo procedural termine
	# de preparar su runtime. No cerrar el viaje hasta que el generador esté listo.
	for _intento in range(600):
		if not is_instance_valid(_zone_manager):
			return false
		if str(_zone_manager.call("obtener_tipo_actual")) == tipo_esperado:
			var transicionando := bool(_zone_manager.call("esta_transicionando")) if _zone_manager.has_method("esta_transicionando") else false
			if not transicionando:
				var world_generator: Node = _zone_manager.call("obtener_world_generator") if _zone_manager.has_method("obtener_world_generator") else null
				if is_instance_valid(world_generator) and world_generator.has_method("is_world_ready"):
					if not bool(world_generator.call("is_world_ready")):
						await get_tree().process_frame
						continue
				return true
		await get_tree().process_frame
	return false


func _asegurar_reino_base_admin() -> bool:
	if not is_instance_valid(_zone_manager):
		return false
	var tipo_actual := str(_zone_manager.call("obtener_tipo_actual"))
	if tipo_actual in ["reino_torres", "reino:froslia"]:
		return true
	if not _zone_manager.has_method("entrar_reino"):
		return false
	_zone_manager.call("entrar_reino", "torres")
	return await _esperar_tipo_zona_admin("reino_torres")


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
	for hijo in _lista.get_children():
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
		{"reino":"Torres","id":"posada","nombre":"Posada","sprite":"Posada.png","acciones":[{"nombre":"Recepción y estancia","servicio":"posada"}]},
		{"reino":"Torres","id":"forja","nombre":"Forja","sprite":"Forja.png","acciones":[{"nombre":"Yunque · Reparar herramientas","servicio":"forja"},{"nombre":"Mesa de análisis","servicio":"laboratorio_forja"}]},
		{"reino":"Torres","id":"casa_estudio","nombre":"Estudio Oris","sprite":"Casa_de_Estudio_Oris.png","acciones":[]},
		{"reino":"Torres","id":"carpinteria","nombre":"Carpintería","sprite":"Carpinteria.png","acciones":[{"nombre":"Banco de carpintería · Encargar muebles","servicio":"carpinteria"}]},
		{"reino":"Torres","id":"herbolario","nombre":"Herbolario","sprite":"Herbolario.png","acciones":[{"nombre":"Mesa de elaboración · Infusiones y remedios","servicio":"herbolario_elaboracion"},{"nombre":"Mesa de procesamiento · Secar y triturar","servicio":"herbolario_procesamiento"}]},
		{"reino":"Torres","id":"vivero","nombre":"Vivero","sprite":"Vivero.png","acciones":[{"nombre":"Bancales · Cultivos y riego","servicio":"vivero"}]},
		{"reino":"Torres","id":"biblioteca","nombre":"Biblioteca","sprite":"Biblioteca.png","acciones":[{"nombre":"Consultar biblioteca","servicio":"biblioteca"}]},
		{"reino":"Torres","id":"archivo_real","nombre":"Archivo Real","sprite":"Archivo_Real.png","acciones":[{"nombre":"Documentos de personajes","servicio":"archivo_personajes"},{"nombre":"Historia de Torres","servicio":"archivo_historia"}]},
		{"reino":"Torres","id":"centro_expediciones","nombre":"Centro de Expediciones","sprite":"Centro de Expediciones.png","acciones":[{"nombre":"Mesa de expediciones","servicio":"centro_expediciones"}]},
		{"reino":"Torres","id":"clinica","nombre":"Clínica","sprite":"Clinica.png","acciones":[{"nombre":"Tratamientos","servicio":"clinica"}]},
		{"reino":"Torres","id":"cuartel","nombre":"Cuartel de la Guardia","sprite":"Cuartel_de_la_Guardia.png","acciones":[{"nombre":"Licencias y entrenamiento","servicio":"cuartel"}]},
		{"reino":"Torres","id":"casa_comercio","nombre":"Casa de Comercio","sprite":"Casa_de_Comercio.png","acciones":[]},
		{"reino":"Torres","id":"taberna","nombre":"Taberna","sprite":"Taberna.png","acciones":[{"nombre":"Sala común","servicio":"taberna"}]},
		{"reino":"Torres","id":"escuela","nombre":"Escuela de Oficios","sprite":"Escuela.png","acciones":[{"nombre":"Consultar lecciones","servicio":"escuela"}]},
		{"reino":"Torres","id":"registro","nombre":"Registro de la Puerta","sprite":"Registro_de_la_Puerta.png","acciones":[{"nombre":"Solicitar pasaje al exterior","servicio":"pasaje_exterior"}]},
		{"reino":"Torres","id":"sala_consejo","nombre":"Sala del Consejo","sprite":"Sala_del_Consejo.png","acciones":[]},
		{"reino":"Torres","id":"reparaciones","nombre":"Taller de Reparaciones","sprite":"Taller_de_Reparaciones.png","acciones":[]},
		{"reino":"Torres","id":"granero","nombre":"Granero","sprite":"Granero.png","acciones":[]},
		{"reino":"Torres","id":"molino","nombre":"Molino","sprite":"Molino.png","acciones":[]},
		{"reino":"Torres","id":"corrales","nombre":"Corrales","sprite":"Corrales.png","acciones":[]},
		{"reino":"Froslia","id":"centro_expediciones","nombre":"Centro de Expediciones","sprite":"Centro de Expediciones.png","acciones":[{"nombre":"Mesa de expediciones","servicio":"centro_expediciones"}]},
		{"reino":"Froslia","id":"escuela","nombre":"Escuela","sprite":"Escuela.png","acciones":[{"nombre":"Consultar lecciones","servicio":"escuela"}]},
		{"reino":"Froslia","id":"cuartel","nombre":"Cuartel de la Guardia","sprite":"Cuartel_de_la_Guardia.png","acciones":[{"nombre":"Licencias y entrenamiento","servicio":"cuartel"}]}
	]
	var edificios_visibles: Array[Dictionary] = []
	for edificio in _edificios_admin:
		var coincide_reino := _filtro_reino_edificios == "todos" or str(edificio.get("reino", "")) == _filtro_reino_edificios
		var tiene_menu := _detectar_menu_edificio(edificio)
		var coincide_menu := _filtro_menu_edificios == "todos" or (_filtro_menu_edificios == "con_menu" and tiene_menu) or (_filtro_menu_edificios == "sin_menu" and not tiene_menu)
		if coincide_reino and coincide_menu:
			edificios_visibles.append(edificio)
	var seleccion_valida := false
	for edificio in edificios_visibles:
		if str(edificio.get("id", "")) == _edificio_seleccionado and str(edificio.get("reino", "")) == _reino_edificio_seleccionado:
			seleccion_valida = true
			break
	if not seleccion_valida and not edificios_visibles.is_empty():
		_edificio_seleccionado = str(edificios_visibles[0].get("id", ""))
		_reino_edificio_seleccionado = str(edificios_visibles[0].get("reino", "Torres"))
	var grupo_edificios := ButtonGroup.new()
	var cuadricula := _crear_cuadricula()
	cuadricula.columns = 5
	cuadricula.add_theme_constant_override("h_separation", 6)
	cuadricula.add_theme_constant_override("v_separation", 6)
	for edificio in edificios_visibles:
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


func _detectar_menu_edificio(edificio: Dictionary) -> bool:
	if _edificio_tiene_tienda(str(edificio.get("id", ""))):
		return true
	var acciones_variant: Variant = edificio.get("acciones", [])
	if not acciones_variant is Array:
		return false
	for accion_variant in acciones_variant as Array:
		if not accion_variant is Dictionary:
			continue
		var servicio := str((accion_variant as Dictionary).get("servicio", ""))
		if _servicio_tiene_interfaz_registrada(servicio):
			return true
	return false


func _servicio_tiene_interfaz_registrada(servicio: String) -> bool:
	return servicio in [
		"posada", "forja", "laboratorio_forja", "carpinteria", "herbolario_elaboracion",
		"herbolario_procesamiento", "vivero", "biblioteca", "archivo_personajes",
		"archivo_historia", "centro_expediciones", "clinica", "cuartel", "taberna",
		"escuela", "pasaje_exterior"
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
	imagen.custom_minimum_size = Vector2(0, 172)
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
	estado_menu.add_theme_font_size_override("font_size", 11)
	_detalle.add_child(estado_menu)
	var teletransporte := Button.new()
	teletransporte.text = "Teletransportarme"
	teletransporte.custom_minimum_size = Vector2(0, 30)
	teletransporte.pressed.connect(_teletransportar_a_edificio_admin.bind(_edificio_seleccionado, ""))
	PIXEL_UI_THEME.apply(teletransporte, false)
	_detalle.add_child(teletransporte)
	if _edificio_tiene_tienda(_edificio_seleccionado):
		var ver_tienda := Button.new()
		ver_tienda.name = "VerTiendaAdmin"
		ver_tienda.text = "Ver tienda"
		ver_tienda.custom_minimum_size = Vector2(0, 32)
		ver_tienda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ver_tienda.pressed.connect(_abrir_tienda_edificio_admin.bind(_edificio_seleccionado))
		PIXEL_UI_THEME.apply(ver_tienda, false)
		_detalle.add_child(ver_tienda)
	var subtitulo := Label.new()
	subtitulo.text = "Muebles y funciones"
	subtitulo.add_theme_font_size_override("font_size", 12)
	_detalle.add_child(subtitulo)
	var acciones_variant: Variant = edificio.get("acciones", [])
	if acciones_variant is Array:
		for accion_variant in acciones_variant as Array:
			if not accion_variant is Dictionary:
				continue
			var accion := accion_variant as Dictionary
			var boton := Button.new()
			boton.text = str(accion.get("nombre", "Abrir"))
			boton.custom_minimum_size = Vector2(0, 28)
			boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			boton.pressed.connect(_teletransportar_a_edificio_admin.bind(_edificio_seleccionado, str(accion.get("servicio", ""))))
			PIXEL_UI_THEME.apply(boton, false)
			_detalle.add_child(boton)
	if (acciones_variant as Array).is_empty():
		var vacio := Label.new()
		vacio.text = "Sin funciones interactivas registradas."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detalle.add_child(vacio)


func _edificio_tiene_tienda(edificio_id: String) -> bool:
	return edificio_id in ["panaderia", "forja", "casa_comercio"]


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
		var margen := MarginContainer.new()
		margen.add_theme_constant_override("margin_left", 8)
		margen.add_theme_constant_override("margin_top", 6)
		margen.add_theme_constant_override("margin_right", 8)
		margen.add_theme_constant_override("margin_bottom", 7)
		seccion.add_child(margen)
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


func _obtener_grupo_objeto(item: Dictionary) -> String:
	var categoria_variant: Variant = item.get("categoria", {})
	if categoria_variant is Dictionary:
		return str((categoria_variant as Dictionary).get("nombre", "Sin categoría"))
	return "Sin categoría"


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
	var nombre := str(_seleccion.get("nombre", "Personaje"))
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 14)
	_detalle.add_child(titulo)
	if _dialogos_admin.is_empty():
		var vacio := Label.new()
		vacio.text = "No hay diálogos cargados para este personaje."
		vacio.add_theme_font_size_override("font_size", 10)
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detalle.add_child(vacio)
		return
	for registro in _dialogos_admin:
		var clave_registro := str(registro.get("clave", "principal"))
		var contenido_variant: Variant = registro.get("dialogo", {})
		if contenido_variant is Array:
			contenido_variant = {"lineas": contenido_variant}
		if not contenido_variant is Dictionary:
			continue
		var contenido := contenido_variant as Dictionary
		var titulo_registro_texto := str(registro.get("titulo", "")).strip_edges()
		if titulo_registro_texto.is_empty() and clave_registro.to_lower() != "principal":
			titulo_registro_texto = clave_registro.replace("_", " ").capitalize()
		if not titulo_registro_texto.is_empty() and titulo_registro_texto.to_lower() != "principal":
			var titulo_registro := Label.new()
			titulo_registro.text = titulo_registro_texto
			titulo_registro.add_theme_font_size_override("font_size", 11)
			_detalle.add_child(titulo_registro)
		var variantes_variant: Variant = contenido.get("variantes", [])
		var variantes: Array = variantes_variant if variantes_variant is Array else []
		if variantes.is_empty() and contenido.has("lineas"):
			variantes = [{"clave": clave_registro, "lineas": contenido.get("lineas", [])}]
		if not variantes.is_empty():
			var seccion_base := _crear_seccion_dialogo(_detalle, "DIÁLOGOS SITUACIONALES", "%d variantes" % variantes.size())
			for variante_variant in variantes:
				if variante_variant is Dictionary:
					_renderizar_variante_dialogo(seccion_base, variante_variant as Dictionary)
		var temas_variant: Variant = contenido.get("temas_conversacion", [])
		if temas_variant is Array and not (temas_variant as Array).is_empty():
			var temas := temas_variant as Array
			var seccion_social := _crear_seccion_dialogo(_detalle, "CONVERSACIÓN SOCIAL", "%d temas" % temas.size())
			for tema_variant in temas:
				if tema_variant is Dictionary:
					_renderizar_tema_dialogo(seccion_social, tema_variant as Dictionary)
		var respuestas_variant: Variant = contenido.get("respuestas_rutina", {})
		var rutina_variant: Variant = contenido.get("rutina_contextual", {})
		var hay_respuestas := respuestas_variant is Dictionary and not (respuestas_variant as Dictionary).is_empty()
		var hay_rutina := rutina_variant is Dictionary and not (rutina_variant as Dictionary).is_empty()
		if hay_respuestas or hay_rutina:
			var total_rutina := 0
			if hay_respuestas:
				total_rutina += (respuestas_variant as Dictionary).size()
			if hay_rutina:
				total_rutina += (rutina_variant as Dictionary).size()
			var seccion_rutina := _crear_seccion_dialogo(_detalle, "RUTINA Y ACTIVIDADES", "%d grupos" % total_rutina)
			if hay_respuestas:
				_renderizar_mapa_dialogo(seccion_rutina, respuestas_variant as Dictionary, 0)
			if hay_rutina:
				_renderizar_mapa_dialogo(seccion_rutina, rutina_variant as Dictionary, 0)
		var saludos_variant: Variant = contenido.get("saludos_contextuales", {})
		if saludos_variant is Dictionary and not (saludos_variant as Dictionary).is_empty():
			var saludos := saludos_variant as Dictionary
			var seccion_saludos := _crear_seccion_dialogo(_detalle, "SALUDOS CONTEXTUALES", "%d grupos" % saludos.size())
			_renderizar_mapa_dialogo(seccion_saludos, saludos, 0)
		var claves_conocidas := ["variantes", "lineas", "temas_conversacion", "respuestas_rutina", "rutina_contextual", "saludos_contextuales"]
		for clave in contenido.keys():
			if str(clave) in claves_conocidas:
				continue
			var seccion_extra := _crear_seccion_dialogo(_detalle, "OTROS DATOS · " + str(clave).replace("_", " ").to_upper())
			_renderizar_valor_dialogo(seccion_extra, contenido[clave], 0)


func _crear_seccion_dialogo(padre: Control, texto: String, detalle: String = "") -> VBoxContainer:
	var grupo := VBoxContainer.new()
	grupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grupo.add_theme_constant_override("separation", 3)
	padre.add_child(grupo)
	var encabezado := Button.new()
	encabezado.toggle_mode = true
	encabezado.button_pressed = true
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	encabezado.custom_minimum_size = Vector2(0, 23)
	encabezado.add_theme_font_size_override("font_size", 10)
	encabezado.text = "▾  " + texto + ("  ·  " + detalle if not detalle.is_empty() else "")
	grupo.add_child(encabezado)
	var contenido := VBoxContainer.new()
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 4)
	grupo.add_child(contenido)
	encabezado.toggled.connect(func(expandido: bool) -> void:
		contenido.visible = expandido
		encabezado.text = ("▾  " if expandido else "▸  ") + texto + ("  ·  " + detalle if not detalle.is_empty() else "")
	)
	return contenido


func _crear_tarjeta_dialogo(padre: Control, titulo_texto: String, subtitulo: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padre.add_child(panel)
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 6)
	margen.add_theme_constant_override("margin_right", 6)
	margen.add_theme_constant_override("margin_top", 4)
	margen.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margen)
	var tarjeta := VBoxContainer.new()
	tarjeta.add_theme_constant_override("separation", 3)
	margen.add_child(tarjeta)
	var titulo := Label.new()
	titulo.text = titulo_texto.replace("_", " ").capitalize()
	titulo.add_theme_font_size_override("font_size", 10)
	tarjeta.add_child(titulo)
	if not subtitulo.is_empty():
		var etiqueta := Label.new()
		etiqueta.text = subtitulo
		etiqueta.add_theme_font_size_override("font_size", 8)
		etiqueta.modulate = Color(0.7, 0.74, 0.82)
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tarjeta.add_child(etiqueta)
	return tarjeta


func _agregar_texto_dialogo(padre: Control, etiqueta: String, texto: String) -> void:
	if texto.strip_edges().is_empty():
		return
	var bloque := VBoxContainer.new()
	bloque.add_theme_constant_override("separation", 1)
	padre.add_child(bloque)
	if not etiqueta.is_empty():
		var titulo := Label.new()
		titulo.text = etiqueta.replace("_", " ").capitalize()
		titulo.add_theme_font_size_override("font_size", 8)
		titulo.modulate = Color(0.68, 0.74, 0.86)
		bloque.add_child(titulo)
	var cuerpo := Label.new()
	cuerpo.text = texto
	cuerpo.add_theme_font_size_override("font_size", 9)
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloque.add_child(cuerpo)


func _renderizar_variante_dialogo(padre: Control, variante: Dictionary) -> void:
	var clave := str(variante.get("clave", "Conversación"))
	var prioridad := int(variante.get("prioridad", 0))
	var requisitos: Array[String] = []
	for campo in ["requisito_social", "requisito_contextual"]:
		var requisito_variant: Variant = variante.get(campo, {})
		if requisito_variant is Dictionary:
			for requisito_clave in (requisito_variant as Dictionary).keys():
				requisitos.append("%s: %s" % [str(requisito_clave).replace("_", " "), str((requisito_variant as Dictionary)[requisito_clave])])
	var tarjeta := _crear_tarjeta_dialogo(padre, clave, "Prioridad %d" % prioridad + ("  ·  " + "  /  ".join(PackedStringArray(requisitos)) if not requisitos.is_empty() else ""))
	var lineas_variant: Variant = variante.get("lineas", [])
	if lineas_variant is Array:
		for linea_variant in lineas_variant as Array:
			if not linea_variant is Dictionary:
				continue
			var linea := linea_variant as Dictionary
			_agregar_texto_dialogo(tarjeta, str(linea.get("hablante", "Personaje")), str(linea.get("texto", "")))
	if tarjeta.get_child_count() == 1:
		_agregar_texto_dialogo(tarjeta, "", "Esta variante no contiene líneas de texto.")


func _renderizar_tema_dialogo(padre: Control, tema: Dictionary) -> void:
	var clave := str(tema.get("clave", "tema"))
	var subtitulo := str(tema.get("tipo", "conversación")).capitalize()
	var requisitos: Array[String] = []
	for campo in ["requiere_tema", "requisito_social"]:
		var valor: Variant = tema.get(campo, null)
		if valor is Dictionary:
			for requisito_clave in (valor as Dictionary).keys():
				requisitos.append("%s: %s" % [str(requisito_clave).replace("_", " "), str((valor as Dictionary)[requisito_clave])])
		elif valor != null:
			requisitos.append(str(campo).replace("_", " ") + ": " + str(valor))
	if not requisitos.is_empty():
		subtitulo += "  ·  " + " / ".join(PackedStringArray(requisitos))
	var tarjeta := _crear_tarjeta_dialogo(padre, str(tema.get("texto", clave)), subtitulo)
	_agregar_texto_dialogo(tarjeta, "Jugador", str(tema.get("jugador", "")))
	_agregar_texto_dialogo(tarjeta, str(_seleccion.get("nombre", "Personaje")), str(tema.get("respuesta", "")))
	_agregar_texto_dialogo(tarjeta, "Respuesta repetida", str(tema.get("respuesta_repetida", "")))


func _renderizar_mapa_dialogo(padre: Control, datos: Dictionary, profundidad: int) -> void:
	if profundidad > 4:
		return
	var claves: Array = datos.keys()
	claves.sort()
	for clave_variant in claves:
		var clave := str(clave_variant)
		var valor: Variant = datos[clave_variant]
		if valor is Dictionary:
			var grupo := _crear_tarjeta_dialogo(padre, clave)
			_renderizar_mapa_dialogo(grupo, valor as Dictionary, profundidad + 1)
		elif valor is Array:
			var elementos := valor as Array
			var grupo := _crear_tarjeta_dialogo(padre, clave, "%d entradas" % elementos.size())
			for indice in range(elementos.size()):
				_renderizar_valor_dialogo(grupo, elementos[indice], profundidad + 1, "Opción %d" % (indice + 1))
		else:
			_renderizar_valor_dialogo(padre, valor, profundidad, clave)


func _renderizar_valor_dialogo(padre: Control, valor: Variant, profundidad: int, etiqueta: String = "") -> void:
	if profundidad > 4:
		return
	if valor is Dictionary:
		var grupo := _crear_tarjeta_dialogo(padre, etiqueta if not etiqueta.is_empty() else "Detalles")
		_renderizar_mapa_dialogo(grupo, valor as Dictionary, profundidad + 1)
	elif valor is Array:
		var elementos := valor as Array
		var grupo := _crear_tarjeta_dialogo(padre, etiqueta if not etiqueta.is_empty() else "Opciones", "%d entradas" % elementos.size())
		for indice in range(elementos.size()):
			_renderizar_valor_dialogo(grupo, elementos[indice], profundidad + 1, "Opción %d" % (indice + 1))
	else:
		_agregar_texto_dialogo(padre, etiqueta, str(valor))


func _seleccionar_registro_dialogo(indice: int) -> void:
	if indice < 0 or indice >= _dialogos_admin.size():
		return
	_dialogo_seleccionado_admin = indice
	_mostrar_detalle()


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
	var retrato := TextureRect.new()
	retrato.custom_minimum_size = Vector2(120, 120)
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	retrato.texture = _obtener_retrato_cara_aldeano(_seleccion)
	_detalle.add_child(retrato)
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 18)
	_detalle.add_child(titulo)
	var saldo_actual := _obtener_saldo_personaje(personaje_id)
	var perfil_economico: Dictionary = SupabaseClient.obtener_perfil_economico_personaje(personaje_id) if is_instance_valid(SupabaseClient) and SupabaseClient.has_method("obtener_perfil_economico_personaje") else {}
	if bool(perfil_economico.get("patrimonio_familiar", false)):
		var fortuna := Label.new()
		fortuna.text = "Fortuna familiar: acceso prácticamente ilimitado"
		fortuna.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detalle.add_child(fortuna)
	var dinero := Label.new()
	dinero.text = "Dinero actual en esta partida: %s monedas" % _formatear_monedas(saldo_actual)
	dinero.add_theme_font_size_override("font_size", 13)
	_detalle.add_child(dinero)

	var estado_actual := Label.new()
	if npc != null:
		var actividad := str(npc.datos.get("actividad_actual", npc.get_meta("rutina_actual", "Sin actividad")))
		var ubicacion := str(npc.get_meta("rutina_ubicacion", _seleccion.get("ubicacion_clave", "Sin ubicación")))
		estado_actual.text = "Ahora: %s\nLugar: %s" % [actividad.replace("_", " ").capitalize(), ubicacion.replace("_", " ").capitalize()]
	else:
		estado_actual.text = "Este personaje no está presente en la zona actual."
	estado_actual.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.add_child(estado_actual)

	_boton_accion.text = "Teletransportarme hasta " + nombre
	_boton_accion.disabled = npc == null
	_cantidad.visible = false

	_detalle.add_child(_crear_separador_tiempo("Horario semanal"))
	var rutinas_variant: Variant = _seleccion.get("rutinas", [])
	var rutinas: Array = rutinas_variant if rutinas_variant is Array else []
	if rutinas.is_empty():
		var sin_horario := Label.new()
		sin_horario.text = "No tiene horarios configurados."
		_detalle.add_child(sin_horario)
	else:
		for rutina_variant in rutinas:
			if not rutina_variant is Dictionary:
				continue
			var rutina := rutina_variant as Dictionary
			var dias := _nombres_dias(rutina.get("dias_semana", []))
			var actividad := str(rutina.get("actividad_clave", "Actividad")).replace("_", " ").capitalize()
			var ubicacion := str(rutina.get("ubicacion_clave", "Sin lugar")).replace("_", " ").capitalize()
			var horario := Label.new()
			horario.text = "%s · %s–%s\n%s · %s" % [dias, str(rutina.get("hora_inicio", "--:--")), str(rutina.get("hora_fin", "--:--")), actividad, ubicacion]
			horario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detalle.add_child(horario)
	var descanso := Label.new()
	descanso.text = "Día 5 · Descanso semanal"
	_detalle.add_child(descanso)
	_crear_inspector_narrativo(personaje_id)

	var separador_relaciones := _crear_separador_tiempo("Relación con el jugador")
	_detalle.add_child(separador_relaciones)
	_campos_relacion.clear()
	if _relationship_system == null or not is_instance_valid(_relationship_system) or not _relationship_system.has_method("obtener_relacion"):
		var sin_sistema := Label.new()
		sin_sistema.text = "No se encontró el sistema de relaciones."
		_detalle.add_child(sin_sistema)
		return
	var relacion_variant: Variant = _relationship_system.call("obtener_relacion", personaje_id)
	if not relacion_variant is Dictionary or (relacion_variant as Dictionary).is_empty():
		var sin_datos := Label.new()
		sin_datos.text = "Todavía no hay datos sociales disponibles para este personaje."
		_detalle.add_child(sin_datos)
		return
	var relacion := relacion_variant as Dictionary
	for clave in ["amistad", "confianza", "respeto", "afecto"]:
		var campo := SpinBox.new()
		campo.min_value = -100.0
		campo.max_value = 100.0
		campo.step = 0.5
		campo.value = float(relacion.get(clave, 0.0))
		campo.custom_minimum_size = Vector2(82, 26)
		_campos_relacion[clave] = campo
		var fila := HBoxContainer.new()
		var etiqueta := Label.new()
		etiqueta.text = clave.capitalize()
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(etiqueta)
		fila.add_child(campo)
		_detalle.add_child(fila)
	_boton_guardar_relacion = Button.new()
	_boton_guardar_relacion.text = "Guardar valores"
	_boton_guardar_relacion.custom_minimum_size = Vector2(0, 26)
	_boton_guardar_relacion.pressed.connect(_guardar_relacion_aldeano)
	PIXEL_UI_THEME.apply(_boton_guardar_relacion, false)
	_detalle.add_child(_boton_guardar_relacion)



func _crear_inspector_narrativo(personaje_id: String) -> void:
	_detalle.add_child(_crear_separador_tiempo("Contenido narrativo"))
	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override("separation", 3)
	_detalle.add_child(pestanas)
	_botones_pestana_narrativa.clear()
	for entrada in [["dialogos", "Diálogos"], ["escenas", "Escenas"], ["eventos", "Eventos"], ["pruebas", "Pruebas"]]:
		var boton := Button.new()
		boton.text = str(entrada[1])
		boton.toggle_mode = true
		boton.button_pressed = _pestana_narrativa == str(entrada[0])
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_cambiar_pestana_narrativa.bind(str(entrada[0])))
		PIXEL_UI_THEME.apply(boton, false)
		pestanas.add_child(boton)
		_botones_pestana_narrativa[str(entrada[0])] = boton
	_contenido_narrativo = VBoxContainer.new()
	_contenido_narrativo.add_theme_constant_override("separation", 5)
	_detalle.add_child(_contenido_narrativo)
	var catalogo: Dictionary = {}
	if is_instance_valid(_npc_conversation_system):
		var datos: Variant = _npc_conversation_system.call("obtener_narrativa_personaje", personaje_id)
		if datos is Dictionary:
			catalogo = datos
	_dialogos_admin = _copiar_registros(catalogo.get("dialogos", []))
	_escenas_admin = _copiar_registros(catalogo.get("escenas", []))
	_eventos_admin = _copiar_registros(catalogo.get("eventos", []))
	_inicializar_escenario_debug(personaje_id)
	_mostrar_pestana_narrativa()


func _copiar_registros(valor: Variant) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if valor is Array:
		for item in valor:
			if item is Dictionary:
				resultado.append((item as Dictionary).duplicate(true))
	return resultado


func _cambiar_pestana_narrativa(pestana: String) -> void:
	_pestana_narrativa = pestana
	for clave in _botones_pestana_narrativa:
		var boton := _botones_pestana_narrativa[clave] as Button
		if is_instance_valid(boton):
			boton.button_pressed = str(clave) == _pestana_narrativa
	_mostrar_pestana_narrativa()


func _limpiar_narrativa() -> void:
	if not is_instance_valid(_contenido_narrativo):
		return
	for hijo in _contenido_narrativo.get_children():
		hijo.queue_free()


func _texto_narrativo(texto: String, titulo: bool = false) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if titulo:
		etiqueta.add_theme_font_size_override("font_size", 12)
	_contenido_narrativo.add_child(etiqueta)


func _requisitos_narrativos(registro: Dictionary, dialogo: Dictionary = {}) -> String:
	var partes: Array[String] = []
	for fuente in [registro, dialogo]:
		for clave in ["requisitos", "requisitos_game", "condiciones", "condiciones_game", "requisito", "desbloqueo", "desbloqueo_game", "restricciones", "requirements"]:
			if not fuente.has(clave):
				continue
			var valor: Variant = fuente.get(clave)
			if valor is String and not str(valor).is_empty():
				partes.append(str(valor))
			elif valor is Array or valor is Dictionary:
				partes.append(JSON.stringify(valor))
	return "\n".join(partes) if not partes.is_empty() else "Sin requisitos declarados en los datos."


func _mostrar_pestana_narrativa() -> void:
	_limpiar_narrativa()
	match _pestana_narrativa:
		"dialogos":
			_mostrar_dialogos_admin()
		"escenas":
			_mostrar_escenas_admin()
		"eventos":
			_mostrar_eventos_admin()
		"pruebas":
			_mostrar_pruebas_narrativas()


func _mostrar_dialogos_admin() -> void:
	_texto_narrativo("Diálogos registrados: %d" % _dialogos_admin.size(), true)
	if _dialogos_admin.is_empty():
		_texto_narrativo("No hay diálogos de este personaje en WorldData.")
		return
	for registro in _dialogos_admin:
		var contenido_variant: Variant = registro.get("dialogo", {})
		var dialogo: Dictionary = contenido_variant.duplicate(true) if contenido_variant is Dictionary else {}
		if contenido_variant is Array:
			dialogo["lineas"] = (contenido_variant as Array).duplicate(true)
		var clave := str(registro.get("clave", "principal"))
		dialogo["clave"] = clave
		_texto_narrativo(str(dialogo.get("titulo", registro.get("titulo", clave))), true)
		_texto_narrativo("Requisitos: " + _requisitos_narrativos(registro, dialogo))
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(registro, dialogo).get("estado", "No evaluado")))
		var lineas: Array = dialogo.get("lineas", []) if dialogo.get("lineas", []) is Array else []
		for linea_variant in lineas:
			if linea_variant is Dictionary:
				var linea := linea_variant as Dictionary
				_texto_narrativo(str(linea.get("hablante", linea.get("npc", ""))) + ": " + str(linea.get("texto", "")))
		var boton := Button.new()
		boton.text = "Simular diálogo"
		boton.disabled = not is_instance_valid(_dialogue_system) or lineas.is_empty()
		boton.pressed.connect(_simular_dialogo_admin.bind(dialogo))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _simular_dialogo_admin(dialogo: Dictionary) -> void:
	if not _es_admin() or not is_instance_valid(_dialogue_system):
		return
	# La fuente nula evita registrar recuerdos, relaciones o avance de misión.
	if _dialogue_system.abrir(dialogo.duplicate(true), null, true):
		_estado.text = "Vista previa de diálogo: sin guardar progreso."


func _mostrar_escenas_admin() -> void:
	_texto_narrativo("Escenas registradas: %d" % _escenas_admin.size(), true)
	if _escenas_admin.is_empty():
		_texto_narrativo("No hay escenas narrativas registradas.")
		return
	for escena in _escenas_admin:
		_texto_narrativo(_nombre_con_inicial_mayuscula(str(escena.get("titulo", escena.get("clave", "Escena")))), true)
		_texto_narrativo("Participantes: %s y %s\nEtapas: %s\nRequisitos: %s" % [
			_nombre_con_inicial_mayuscula(str(escena.get("npc_a", "?"))), _nombre_con_inicial_mayuscula(str(escena.get("npc_b", "?"))),
			str(escena.get("etapas", "1–3")), str(escena.get("requisitos_texto", "Etapa narrativa disponible."))
		])
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(escena).get("estado", "No evaluado")))
		_mostrar_lineas_escena_admin("Etapa 1", escena.get("lineas", []))
		_mostrar_lineas_escena_admin("Etapa 2", escena.get("lineas_siguientes", []))
		_mostrar_lineas_escena_admin("Etapa 3", escena.get("lineas_tercera_etapa", []))
		_mostrar_lineas_escena_admin("Variante con tensión", escena.get("lineas_tercera_tension", []))
		_mostrar_lineas_escena_admin("Variante alternativa", escena.get("lineas_alternativas", []))
		var boton := Button.new()
		boton.text = "Ver escena"
		boton.disabled = not is_instance_valid(_cutscene_director)
		boton.pressed.connect(_ver_escena_admin.bind(escena))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _mostrar_lineas_escena_admin(titulo: String, valor: Variant) -> void:
	if not valor is Array or (valor as Array).is_empty():
		return
	_texto_narrativo(titulo, true)
	for linea_variant in valor as Array:
		if not linea_variant is Dictionary:
			continue
		var linea := linea_variant as Dictionary
		var hablante := _nombre_con_inicial_mayuscula(str(linea.get("npc", "")))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var npc: Creature = _buscar_npc_aldeano("", str(linea.get("npc", "")))
		if is_instance_valid(npc):
			var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
			if is_instance_valid(sprite) and is_instance_valid(sprite.texture):
				var retrato := TextureRect.new()
				retrato.custom_minimum_size = Vector2(32, 32)
				retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				retrato.texture = sprite.texture
				fila.add_child(retrato)
		var etiqueta := Label.new()
		etiqueta.text = hablante + ": " + str(linea.get("texto", ""))
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(etiqueta)
		_contenido_narrativo.add_child(fila)


func _nombre_con_inicial_mayuscula(nombre: String) -> String:
	var texto := nombre.strip_edges()
	if texto.is_empty():
		return texto
	return texto.left(1).to_upper() + texto.substr(1)


func _ver_escena_admin(escena: Dictionary) -> void:
	if not _es_admin() or not is_instance_valid(_cutscene_director):
		return
	var nombre_a := str(escena.get("npc_a", ""))
	var nombre_b := str(escena.get("npc_b", ""))
	var npc_a: Creature = _buscar_npc_aldeano("", nombre_a)
	var npc_b: Creature = _buscar_npc_aldeano("", nombre_b)
	if npc_a == null or npc_b == null:
		_estado.text = "Ambos NPC deben estar presentes en la zona actual."
		return
	if _cutscene_director.esta_activo():
		_estado.text = "Ya hay una cinemática en reproducción."
		return
	# Cerrar el inventario/admin antes de mover la cámara: así la vista previa
	# queda completamente visible y el jugador no conserva el foco de la UI.
	if is_instance_valid(_inventario) and _inventario.has_method("cerrar"):
		_inventario.cerrar()
	var centro: Vector2 = (npc_a.global_position + npc_b.global_position) * 0.5
	var camara := get_viewport().get_camera_2d()
	var distancia: float = npc_a.global_position.distance_to(npc_b.global_position)
	# Ajustar el encuadre para que ambos personajes y el espacio entre ellos
	# queden visibles, incluso cuando la escena ocurre dentro de un edificio.
	var zoom := clampf(2.35 - distancia / 420.0, 1.25, 2.35)
	var pasos: Array[Dictionary] = [
		{"tipo":"camara","x":centro.x,"y":centro.y,"zoom":zoom,"duracion":0.75},
		{"tipo":"mirar_npc","npc":nombre_a,"hacia_npc":nombre_b},
		{"tipo":"mirar_npc","npc":nombre_b,"hacia_npc":nombre_a}
	]
	var clave_etapa := "lineas"
	match int(_escenario_debug.get("etapa", 0)):
		1:
			clave_etapa = "lineas_siguientes"
		2, 3:
			clave_etapa = "lineas_tercera_etapa"
	var lineas_escena: Variant = escena.get(clave_etapa, escena.get("lineas", []))
	var lineas_preview: Array[Dictionary] = []
	for item in lineas_escena:
		if item is Dictionary:
			var linea := item as Dictionary
			lineas_preview.append({"hablante":str(linea.get("npc","")),"texto":str(linea.get("texto",""))})
	if not lineas_preview.is_empty():
		pasos.append({"tipo":"dialogo","datos":{"clave":"admin_preview_" + str(escena.get("clave","escena")),"lineas":lineas_preview}})
	pasos.append({"tipo":"gesto_npc","npc":nombre_a,"gesto":str(escena.get("gesto_a","asentir")),"duracion":0.65})
	pasos.append({"tipo":"gesto_npc","npc":nombre_b,"gesto":str(escena.get("gesto_b","asentir")),"duracion":0.65})
	pasos.append({"tipo":"esperar","segundos":0.5})
	_estado.text = "Vista previa · etapa %d · %s" % [int(_escenario_debug.get("etapa", 0)), str(escena.get("titulo", "Escena"))]
	await _cutscene_director.ejecutar("admin_preview_" + str(escena.get("clave", "escena")), pasos)



func _inicializar_escenario_debug(personaje_id: String) -> void:
	_escenario_debug = {
		"amistad": 0.0, "confianza": 0.0, "respeto": 0.0, "afecto": 0.0,
		"mision_clave": "ayuda_horno_elian", "mision_estado": "sin_aceptar",
		"etapa": 0, "dia": 1, "anio": 1, "hora": 12
	}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_relacion"):
		var relacion: Variant = _relationship_system.call("obtener_relacion", personaje_id)
		if relacion is Dictionary:
			for clave in ["amistad", "confianza", "respeto", "afecto"]:
				_escenario_debug[clave] = float(relacion.get(clave, 0.0))
	if is_instance_valid(_atmosfera):
		var tiempo := _atmosfera.obtener_tiempo()
		_escenario_debug["dia"] = int(tiempo.get("dia", 1))
		_escenario_debug["anio"] = int(tiempo.get("anio", 1))
		_escenario_debug["hora"] = int(floor(float(tiempo.get("hora_del_dia", 12.0))))
	_controles_debug.clear()


func _crear_spin_debug(valor: float, minimo: float, maximo: float, paso: float = 1.0) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimo
	spin.max_value = maximo
	spin.step = paso
	spin.value = valor
	spin.custom_minimum_size = Vector2(72, 25)
	return spin


func _fila_control_debug(etiqueta_texto: String, control: Control) -> void:
	var fila := HBoxContainer.new()
	var etiqueta := Label.new()
	etiqueta.text = etiqueta_texto
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(etiqueta)
	fila.add_child(control)
	_contenido_narrativo.add_child(fila)


func _mostrar_pruebas_narrativas() -> void:
	_texto_narrativo("Laboratorio de condiciones narrativas", true)
	_texto_narrativo("Valores temporales: no modifican la partida, las relaciones, el calendario ni las misiones reales.")
	for clave in ["amistad", "confianza", "respeto", "afecto"]:
		var spin := _crear_spin_debug(float(_escenario_debug.get(clave, 0.0)), -100.0, 100.0, 0.5)
		_controles_debug[clave] = spin
		_fila_control_debug(clave.capitalize(), spin)
	var mision := LineEdit.new()
	mision.placeholder_text = "Clave de misión (opcional)"
	mision.text = str(_escenario_debug.get("mision_clave", ""))
	_controles_debug["mision_clave"] = mision
	_fila_control_debug("Misión", mision)
	var estado_mision := OptionButton.new()
	for opcion in [["Sin aceptar", "sin_aceptar"], ["Activa", "activa"], ["Completada", "completada"]]:
		estado_mision.add_item(str(opcion[0]))
		estado_mision.set_item_metadata(estado_mision.item_count - 1, str(opcion[1]))
	for i in range(estado_mision.item_count):
		if str(estado_mision.get_item_metadata(i)) == str(_escenario_debug.get("mision_estado", "sin_aceptar")):
			estado_mision.select(i)
	_controles_debug["mision_estado"] = estado_mision
	_fila_control_debug("Estado de misión", estado_mision)
	for par in [["etapa", "Etapa narrativa", 0.0, 2.0], ["dia", "Día", 1.0, 365.0], ["anio", "Año", -100000.0, 100000.0], ["hora", "Hora", 0.0, 23.0]]:
		var spin := _crear_spin_debug(float(_escenario_debug.get(str(par[0]), 0.0)), float(par[2]), float(par[3]))
		_controles_debug[str(par[0])] = spin
		_fila_control_debug(str(par[1]), spin)
	var acciones := HBoxContainer.new()
	var aplicar := Button.new()
	aplicar.text = "Evaluar escenario"
	aplicar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aplicar.pressed.connect(_aplicar_escenario_debug)
	PIXEL_UI_THEME.apply(aplicar, false)
	acciones.add_child(aplicar)
	var reiniciar := Button.new()
	reiniciar.text = "Restablecer"
	reiniciar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reiniciar.pressed.connect(_restablecer_escenario_debug)
	PIXEL_UI_THEME.apply(reiniciar, false)
	acciones.add_child(reiniciar)
	_contenido_narrativo.add_child(acciones)
	_resultado_debug = VBoxContainer.new()
	_resultado_debug.add_theme_constant_override("separation", 4)
	_contenido_narrativo.add_child(_resultado_debug)
	_mostrar_resultados_debug()


func _aplicar_escenario_debug() -> void:
	if not _es_admin():
		return
	for clave in ["amistad", "confianza", "respeto", "afecto", "etapa", "dia", "anio", "hora"]:
		var control := _controles_debug.get(clave) as SpinBox
		if is_instance_valid(control):
			_escenario_debug[clave] = control.value
	var mision := _controles_debug.get("mision_clave") as LineEdit
	if is_instance_valid(mision):
		_escenario_debug["mision_clave"] = mision.text.strip_edges()
	var estado := _controles_debug.get("mision_estado") as OptionButton
	if is_instance_valid(estado) and estado.selected >= 0:
		_escenario_debug["mision_estado"] = str(estado.get_item_metadata(estado.selected))
	_mostrar_resultados_debug()
	_estado.text = "Escenario narrativo temporal aplicado. La partida no fue modificada."


func _restablecer_escenario_debug() -> void:
	_inicializar_escenario_debug(str(_seleccion.get("id", "")))
	_mostrar_pestana_narrativa()


func _mostrar_resultados_debug() -> void:
	if not is_instance_valid(_resultado_debug):
		return
	for hijo in _resultado_debug.get_children():
		hijo.queue_free()
	var todos: Array[Dictionary] = []
	for registro in _dialogos_admin:
		var dialogo_variant: Variant = registro.get("dialogo", {})
		var dialogo: Dictionary = dialogo_variant if dialogo_variant is Dictionary else {}
		todos.append({"tipo":"Diálogo","nombre":str(registro.get("titulo", registro.get("clave", "Diálogo"))),"datos":registro,"contenido":dialogo})
	for escena in _escenas_admin:
		todos.append({"tipo":"Escena","nombre":str(escena.get("titulo", escena.get("clave", "Escena"))),"datos":escena,"contenido":{}})
	for evento in _eventos_admin:
		todos.append({"tipo":"Evento","nombre":str(evento.get("titulo", evento.get("clave", "Evento"))),"datos":evento,"contenido":{}})
	var compatibles := 0
	for entrada in todos:
		var evaluacion := _evaluar_requisitos_narrativos(entrada["datos"], entrada["contenido"])
		var estado := str(evaluacion.get("estado", "No evaluable"))
		if estado == "Cumple":
			compatibles += 1
		var etiqueta := Label.new()
		etiqueta.text = "%s · %s — %s" % [str(entrada["tipo"]), str(entrada["nombre"]), estado]
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_resultado_debug.add_child(etiqueta)
		for detalle in evaluacion.get("detalles", []):
			var nota := Label.new()
			nota.text = "  · " + str(detalle)
			nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_resultado_debug.add_child(nota)
	var resumen := Label.new()
	resumen.text = "Compatibles: %d / %d. Requisitos no estructurados quedan como no verificables." % [compatibles, todos.size()]
	resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resultado_debug.add_child(resumen)


func _evaluar_requisitos_narrativos(registro: Dictionary, contenido: Dictionary = {}) -> Dictionary:
	var fallos: Array[String] = []
	var detalles: Array[String] = []
	var reconocidos := 0
	var fuentes: Array[Dictionary] = [registro, contenido]
	for fuente_base in [registro, contenido]:
		for clave_anidada in ["requisitos", "requisitos_game", "condiciones", "condiciones_game", "desbloqueo"]:
			var anidado: Variant = fuente_base.get(clave_anidada, {})
			if anidado is Dictionary:
				fuentes.append(anidado)
	var escenario := _escenario_debug
	var alias_relacion := {
		"amistad":["amistad_minima","amistad_min","min_amistad","amistad_requerida"],
		"confianza":["confianza_minima","confianza_min","min_confianza","confianza_requerida"],
		"respeto":["respeto_minimo","respeto_min","min_respeto","respeto_requerido"],
		"afecto":["afecto_minimo","afecto_min","min_afecto","afecto_requerido"]
	}
	for fuente in fuentes:
		for relacion in alias_relacion:
			for clave in alias_relacion[relacion]:
				if fuente.has(clave) and (fuente[clave] is int or fuente[clave] is float):
					reconocidos += 1
					var requerido := float(fuente[clave])
					var actual := float(escenario.get(relacion, 0.0))
					var cumple := actual >= requerido
					detalles.append("%s: %.1f / %.1f %s" % [relacion.capitalize(), actual, requerido, "OK" if cumple else "NO"])
					if not cumple:
						fallos.append(relacion)
		for clave_etapa in ["etapa_minima","etapa_min","min_etapa","etapa_requerida"]:
			if fuente.has(clave_etapa) and (fuente[clave_etapa] is int or fuente[clave_etapa] is float):
				reconocidos += 1
				var requerido_etapa := int(fuente[clave_etapa])
				var cumple_etapa := int(escenario.get("etapa", 0)) >= requerido_etapa
				detalles.append("Etapa: %d / %d %s" % [int(escenario.get("etapa", 0)), requerido_etapa, "OK" if cumple_etapa else "NO"])
				if not cumple_etapa:
					fallos.append("etapa")
		for clave_dia in ["dia_minimo","dia_min","min_dia","dia_requerido"]:
			if fuente.has(clave_dia) and (fuente[clave_dia] is int or fuente[clave_dia] is float):
				reconocidos += 1
				var requerido_dia := int(fuente[clave_dia])
				var cumple_dia := int(escenario.get("dia", 1)) >= requerido_dia
				detalles.append("Día: %d / %d %s" % [int(escenario.get("dia", 1)), requerido_dia, "OK" if cumple_dia else "NO"])
				if not cumple_dia:
					fallos.append("día")
		for clave_anio in ["anio_minimo","anio_min","min_anio","anio_requerido"]:
			if fuente.has(clave_anio) and (fuente[clave_anio] is int or fuente[clave_anio] is float):
				reconocidos += 1
				var requerido_anio := int(fuente[clave_anio])
				var cumple_anio := int(escenario.get("anio", 1)) >= requerido_anio
				detalles.append("Año: %d / %d %s" % [int(escenario.get("anio", 1)), requerido_anio, "OK" if cumple_anio else "NO"])
				if not cumple_anio:
					fallos.append("año")
		for clave_hora in ["hora_minima","hora_min","min_hora","hora_requerida"]:
			if fuente.has(clave_hora) and (fuente[clave_hora] is int or fuente[clave_hora] is float):
				reconocidos += 1
				var requerida_hora := int(fuente[clave_hora])
				var cumple_hora := int(escenario.get("hora", 0)) >= requerida_hora
				detalles.append("Hora: %02d:00 / %02d:00 %s" % [int(escenario.get("hora", 0)), requerida_hora, "OK" if cumple_hora else "NO"])
				if not cumple_hora:
					fallos.append("hora")
		var mision_clave := str(fuente.get("mision_clave", fuente.get("mission_key", ""))).strip_edges()
		var mision_estado_requerido := str(fuente.get("mision_estado", fuente.get("mission_status", ""))).strip_edges().to_lower()
		if not mision_clave.is_empty() or not mision_estado_requerido.is_empty():
			reconocidos += 1
			var clave_coincide := mision_clave.is_empty() or mision_clave == str(escenario.get("mision_clave", ""))
			var estado_coincide := mision_estado_requerido.is_empty() or mision_estado_requerido == str(escenario.get("mision_estado", ""))
			var cumple_mision := clave_coincide and estado_coincide
			detalles.append("Misión: %s · %s %s" % [str(escenario.get("mision_clave", "sin clave")), str(escenario.get("mision_estado", "sin_aceptar")), "OK" if cumple_mision else "NO"])
			if not cumple_mision:
				fallos.append("misión")
	if reconocidos == 0:
		return {"estado":"No evaluable","detalles":["No hay requisitos estructurados compatibles con este simulador; revisa el texto original."]}
	if not fallos.is_empty():
		return {"estado":"No cumple","detalles":detalles}
	return {"estado":"Cumple","detalles":detalles}


func _mostrar_eventos_admin() -> void:
	_texto_narrativo("Eventos asociados: %d" % _eventos_admin.size(), true)
	if _eventos_admin.is_empty():
		_texto_narrativo("No hay acontecimientos registrados.")
		return
	for evento in _eventos_admin:
		_texto_narrativo(str(evento.get("titulo", evento.get("clave", "Evento"))), true)
		_texto_narrativo("Tipo: %s\nParticipantes: %s y %s\nRequisitos: %s" % [
			str(evento.get("tipo", "cotidiano")), str(evento.get("npc_a", "?")),
			str(evento.get("npc_b", "?")), str(evento.get("requisitos_texto", "Fecha y NPC disponibles."))
		])
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(evento).get("estado", "No evaluado")))
		var lineas: Array = evento.get("lineas", []) if evento.get("lineas", []) is Array else []
		for linea_variant in lineas:
			if linea_variant is Dictionary:
				var linea := linea_variant as Dictionary
				_texto_narrativo(str(linea.get("npc", "")) + ": " + str(linea.get("texto", "")))
		var boton := Button.new()
		boton.text = "Simular evento"
		boton.disabled = not is_instance_valid(_dialogue_system) or lineas.is_empty()
		boton.pressed.connect(_simular_evento_admin.bind(evento))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _simular_evento_admin(evento: Dictionary) -> void:
	if not _es_admin() or not is_instance_valid(_dialogue_system):
		return
	var lineas_preview: Array[Dictionary] = []
	for item in evento.get("lineas", []):
		if item is Dictionary:
			var linea := item as Dictionary
			lineas_preview.append({"hablante":str(linea.get("npc","")),"texto":str(linea.get("texto",""))})
	if lineas_preview.is_empty():
		return
	var datos := {"clave":"admin_preview_" + str(evento.get("clave","evento")),"lineas":lineas_preview}
	if _dialogue_system.abrir(datos, null, true):
		_estado.text = "Vista previa de evento: sin guardar progreso."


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


func _crear_panel_tiempo(contenedor: VBoxContainer) -> void:
	_panel_tiempo = ScrollContainer.new()
	_panel_tiempo.name = "TimeControls"
	_panel_tiempo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_tiempo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_tiempo.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_panel_tiempo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_tiempo.visible = false
	contenedor.add_child(_panel_tiempo)

	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 7)
	_panel_tiempo.add_child(columna)

	_estado_tiempo = Label.new()
	_estado_tiempo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado_tiempo.add_theme_font_size_override("font_size", 13)
	columna.add_child(_estado_tiempo)

	_boton_bloqueo_tiempo = _crear_boton_tiempo("Bloquear avance del tiempo")
	_boton_bloqueo_tiempo.pressed.connect(_alternar_bloqueo_tiempo)
	columna.add_child(_boton_bloqueo_tiempo)

	columna.add_child(_crear_separador_tiempo("Velocidad del reloj"))
	var fila_velocidad := HBoxContainer.new()
	fila_velocidad.add_theme_constant_override("separation", 5)
	columna.add_child(fila_velocidad)
	for multiplicador in [1, 10, 60]:
		var boton_velocidad := _crear_boton_tiempo("×%d" % multiplicador)
		boton_velocidad.toggle_mode = true
		boton_velocidad.pressed.connect(_establecer_velocidad_tiempo.bind(multiplicador))
		fila_velocidad.add_child(boton_velocidad)
		_botones_velocidad_tiempo[multiplicador] = boton_velocidad

	columna.add_child(_crear_separador_tiempo("Hora del día"))
	var fila_hora := HBoxContainer.new()
	fila_hora.add_theme_constant_override("separation", 5)
	columna.add_child(fila_hora)
	_hora_spin = _crear_spin_tiempo(0, 23, 1)
	_minuto_spin = _crear_spin_tiempo(0, 59, 1)
	fila_hora.add_child(_campo_tiempo("Hora", _hora_spin))
	fila_hora.add_child(_campo_tiempo("Minuto", _minuto_spin))
	var aplicar_hora := _crear_boton_tiempo("Aplicar hora")
	aplicar_hora.pressed.connect(_aplicar_hora_tiempo)
	fila_hora.add_child(aplicar_hora)

	var fila_periodo := HBoxContainer.new()
	fila_periodo.add_theme_constant_override("separation", 5)
	columna.add_child(fila_periodo)
	var boton_dia := _crear_boton_tiempo("Mediodía")
	boton_dia.pressed.connect(_establecer_dia_tiempo)
	fila_periodo.add_child(boton_dia)
	var boton_noche := _crear_boton_tiempo("Medianoche")
	boton_noche.pressed.connect(_establecer_noche_tiempo)
	fila_periodo.add_child(boton_noche)

	columna.add_child(_crear_separador_tiempo("Días"))
	var fila_dias := HBoxContainer.new()
	fila_dias.add_theme_constant_override("separation", 5)
	columna.add_child(fila_dias)
	_dias_spin = _crear_spin_tiempo(1, 36500, 1)
	fila_dias.add_child(_campo_tiempo("Cantidad", _dias_spin))
	var retroceder := _crear_boton_tiempo("Retroceder")
	retroceder.pressed.connect(_desplazar_tiempo.bind(-1))
	fila_dias.add_child(retroceder)
	var avanzar := _crear_boton_tiempo("Avanzar")
	avanzar.pressed.connect(_desplazar_tiempo.bind(1))
	fila_dias.add_child(avanzar)

	columna.add_child(_crear_separador_tiempo("Estación"))
	var fila_estacion := HBoxContainer.new()
	fila_estacion.add_theme_constant_override("separation", 5)
	columna.add_child(fila_estacion)
	_estacion_selector = OptionButton.new()
	_estacion_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_estacion.add_child(_estacion_selector)
	var aplicar_estacion := _crear_boton_tiempo("Cambiar")
	aplicar_estacion.pressed.connect(_aplicar_estacion_tiempo)
	fila_estacion.add_child(aplicar_estacion)

	columna.add_child(_crear_separador_tiempo("Año"))
	var fila_anio := HBoxContainer.new()
	fila_anio.add_theme_constant_override("separation", 5)
	columna.add_child(fila_anio)
	_anio_spin = _crear_spin_tiempo(-100000, 100000, 1)
	fila_anio.add_child(_campo_tiempo("Año", _anio_spin))
	var aplicar_anio := _crear_boton_tiempo("Cambiar año")
	aplicar_anio.pressed.connect(_aplicar_anio_tiempo)
	fila_anio.add_child(aplicar_anio)

	_estado_tiempo_accion = Label.new()
	_estado_tiempo_accion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_estado_tiempo_accion)


func _crear_separador_tiempo(texto: String) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 12)
	return etiqueta


func _crear_spin_tiempo(minimo: float, maximo: float, paso: float) -> SpinBox:
	var control := SpinBox.new()
	control.min_value = minimo
	control.max_value = maximo
	control.step = paso
	control.custom_minimum_size = Vector2(75, 26)
	return control


func _crear_boton_tiempo(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 26)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _campo_tiempo(texto: String, control: Control) -> Control:
	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 10)
	columna.add_child(etiqueta)
	columna.add_child(control)
	return columna


func _actualizar_panel_tiempo() -> void:
	if not is_instance_valid(_estado_tiempo):
		return
	if _atmosfera == null or not is_instance_valid(_atmosfera):
		_estado_tiempo.text = "No se encontró el calendario del mundo."
		_boton_bloqueo_tiempo.disabled = true
		return

	var datos := _atmosfera.obtener_tiempo()
	if not bool(datos.get("calendario_cargado", false)):
		_estado_tiempo.text = "Cargando calendario del mundo..."
		_boton_bloqueo_tiempo.disabled = true
		return

	_estado_tiempo.text = "Día %d · %s · Año %d · %s" % [int(datos.get("dia", 1)), str(datos.get("estacion", "—")), int(datos.get("anio", 0)), str(datos.get("hora", "00:00"))]
	_boton_bloqueo_tiempo.disabled = false
	_boton_bloqueo_tiempo.text = "Reanudar avance del tiempo" if _atmosfera.esta_bloqueado() else "Bloquear avance del tiempo"
	var velocidad_actual := _atmosfera.obtener_multiplicador_tiempo()
	for multiplicador in _botones_velocidad_tiempo:
		var boton_velocidad: Button = _botones_velocidad_tiempo[multiplicador]
		boton_velocidad.button_pressed = int(multiplicador) == velocidad_actual
		boton_velocidad.disabled = false
	var minutos_totales := int(floor(float(datos.get("hora_del_dia", 0.0)) * 60.0))
	_hora_spin.max_value = maxi(0, int(ceil(float(datos.get("horas_por_dia", 24.0)))) - 1)
	_hora_spin.value = int(floor(float(minutos_totales) / 60.0))
	_minuto_spin.value = minutos_totales % 60
	_anio_spin.value = int(datos.get("anio", 0))

	var estacion_actual := str(datos.get("estacion_id", ""))
	_estacion_selector.clear()
	for estacion_variant in _atmosfera.estaciones:
		if not estacion_variant is Dictionary:
			continue
		var estacion := estacion_variant as Dictionary
		var id := str(estacion.get("id", ""))
		var nombre := str(estacion.get("nombre", id))
		if id.is_empty():
			continue
		_estacion_selector.add_item(nombre)
		_estacion_selector.set_item_metadata(_estacion_selector.item_count - 1, id)
		if id == estacion_actual:
			_estacion_selector.select(_estacion_selector.item_count - 1)


func _registrar_accion_tiempo(ok: bool, mensaje: String) -> void:
	_estado_tiempo_accion.text = mensaje if ok else "No se pudo aplicar: " + mensaje
	_actualizar_panel_tiempo()


func _establecer_velocidad_tiempo(multiplicador: int) -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_multiplicador_tiempo(multiplicador)
	var mensaje := "Velocidad del reloj: ×%d." % multiplicador
	_registrar_accion_tiempo(ok, mensaje if ok else "Velocidad no admitida.")


func _alternar_bloqueo_tiempo() -> void:
	if _atmosfera == null:
		return
	if _atmosfera.esta_bloqueado():
		_atmosfera.desbloquear_tiempo()
		_registrar_accion_tiempo(true, "El tiempo vuelve a avanzar.")
	else:
		_atmosfera.bloquear_tiempo()
		_registrar_accion_tiempo(true, "El tiempo quedó bloqueado.")


func _aplicar_hora_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_hora_del_dia(int(_hora_spin.value), int(_minuto_spin.value))
	_registrar_accion_tiempo(ok, "Hora actualizada." if ok else "El calendario aún no está cargado.")


func _establecer_dia_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_dia()
	_registrar_accion_tiempo(ok, "Hora establecida al mediodía." if ok else "El calendario aún no está cargado.")


func _establecer_noche_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_noche()
	_registrar_accion_tiempo(ok, "Hora establecida a medianoche." if ok else "El calendario aún no está cargado.")


func _desplazar_tiempo(direccion: int) -> void:
	if _atmosfera == null:
		return
	var cantidad := maxi(1, int(_dias_spin.value)) * direccion
	var ok := _atmosfera.desplazar_dias(cantidad)
	var mensaje := "Se avanzaron %d días." % cantidad if cantidad > 0 else "Se retrocedieron %d días." % absi(cantidad)
	_registrar_accion_tiempo(ok, mensaje if ok else "El calendario aún no está cargado.")


func _aplicar_estacion_tiempo() -> void:
	if _atmosfera == null or _estacion_selector.selected < 0:
		return
	var id := str(_estacion_selector.get_item_metadata(_estacion_selector.selected))
	var ok := _atmosfera.establecer_estacion(id)
	_registrar_accion_tiempo(ok, "Estación actualizada." if ok else "No se pudo cambiar la estación.")


func _aplicar_anio_tiempo() -> void:
	if _atmosfera == null:
		return
	var ok := _atmosfera.establecer_anio(int(_anio_spin.value))
	_registrar_accion_tiempo(ok, "Año actualizado." if ok else "El calendario aún no está cargado.")


func _al_calendario_disponible() -> void:
	_actualizar_panel_tiempo()


func _al_cambio_calendario(_dia_del_anio: int, _anio: int) -> void:
	_actualizar_panel_tiempo()


func _al_cambio_estacion(_estacion: Dictionary) -> void:
	_actualizar_panel_tiempo()
