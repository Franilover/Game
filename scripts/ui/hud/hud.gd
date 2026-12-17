extends Control
class_name HUD

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MISSION_PANEL_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_mission_panel.tscn")
const INTERACTION_PANEL_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_interaction_panel.tscn")
const DISCOVERY_NOTICE_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_discovery_notice.tscn")
const CALENDAR_CLOCK_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_calendar_clock.tscn")
const HAND_SLOT_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_hand_slot.tscn")
const HAND_ITEM_SELECTOR_SCENE: PackedScene = preload("res://scenes/ui/hud/hud_hand_item_selector.tscn")
const TEXTURED_PROGRESS_BAR = preload("res://scripts/ui/textured_progress_bar.gd")
const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")
const DONES_TEMPORALMENTE_DESACTIVADOS := true

var player: Player = null
var world_context: WorldContext = null
var mission_manager: MissionManagerService = null
var entity_manager: WorldEntityManager = null
var supabase_client: GarliaSupabaseClient = null
var world_data: WorldDataService = null
var game_state: GameStateService = null
var _inventory_ref: GarliaInventory = null
var _hand_selector: PanelContainer = null
var _hand_selector_grid: Control = null
var _hand_selector_buttons: Array[Button] = []
var _hand_selector_activo: String = ""
var _hand_item_hover_label: Label = null
var _hand_item_hover_index: int = -1
var _left_hand_display: Button = null
var _right_hand_display: Button = null
var _world_atmosphere_ref: WorldAtmosphere = null
var _clock_panel: PanelContainer = null
var _clock_label: Label = null
var _coin_button: Button = null
var _modo_historia: bool = false
var _eterium_ui_elapsed: float = 0.0
var _hud_status_elapsed: float = 0.0
var _saltus_hud_mode: bool = false
var _modo_presentacion_override: String = ""
var _modo_ui_aplicado: String = ""
var _perfiles_locales_ui: Dictionary = {}
var _ui_mostrar_dash: bool = true

var mostrar_contexto_mundo: bool = false
var _boton_hitboxes_debug: Button = null
var _collision_debug_overlay: Node2D = null
const COLLISION_DEBUG_OVERLAY_SCRIPT: Script = preload("res://scripts/dev/collision_debug_overlay.gd")

var _tiempo_contexto: float = 0.0
var _ultima_tile_contexto: Vector2i = Vector2i(2147483647, 2147483647)

var location_panel: Control = null
var location_label: Label = null

var health_bar: ProgressBar = null
var health_value: Label = null

var stamina_bar: ProgressBar = null
var stamina_value: Label = null
var _dash_recharge_indicator = null

var eterium_bar: ProgressBar = null
var eterium_value: Label = null

var interaction_prompt: PanelContainer = null
var interaction_prompt_action: Label = null
var interaction_panel: PanelContainer = null
var interaction_title: Label = null
var interaction_body: Label = null
var interaction_close: Button = null
var _interaction_panel_open: bool = false

var mission_panel: PanelContainer = null
var mission_list: VBoxContainer = null
var _mission_panel_open: bool = false

var discovery_notice: Label = null
var _discovery_notice_timer: float = 0.0
var _garumis_vinculados_ids: Dictionary = {}
var _garumis_vinculados_nodos: Array[Node] = []
var _garumi_fuente_actual: Node = null
var _garumi_fuente_slot: Button = null
var _garumi_selector_panel: PanelContainer = null
var _garumi_selector_lista: HBoxContainer = null
var _garumi_mobile_menu: PanelContainer = null
var _garumi_mobile_companions: HBoxContainer = null
var _r_hold_activo := false
var _r_hold_elapsed := 0.0
var _r_selector_abierto := false
const R_HOLD_DELAY := 0.24
var _dialogo_ruptura_vinculo: ConfirmationDialog = null
var _aviso_evento_comunitario: Button = null
var _aviso_evento_comunitario_timer: float = 0.0
var _aviso_objetivo_abismo: Button = null
var _aviso_licencia: Label = null
var _aviso_licencia_timer: float = 0.0

@onready var _health_bar_node: ProgressBar = $HealthBar
@onready var _stamina_bar_node: ProgressBar = $StaminaBar
@onready var _stamina_value_node: Label = $StaminaValue
@onready var _eterium_bar_node: ProgressBar = $EteriumBar
@onready var _interaction_prompt_node: PanelContainer = $InteractionPrompt
@onready var _interaction_prompt_action_node: Label = $InteractionPrompt/Margin/Content/Action
@onready var _location_panel_node: Panel = $LocationPanel
@onready var _location_label_node: Label = $LocationPanel/Scroll/LocationLabel


func configurar(nuevo_player: Player = null, nuevo_world_context: WorldContext = null, nuevo_mission_manager: MissionManagerService = null, nuevo_entity_manager: WorldEntityManager = null, nuevo_supabase_client: GarliaSupabaseClient = null, nuevo_inventory: GarliaInventory = null, nuevo_world_data: WorldDataService = null, nuevo_game_state: GameStateService = null) -> void:
	if nuevo_player != null and is_instance_valid(nuevo_player):
		if is_instance_valid(player) and player != nuevo_player:
			_desconectar_senales_player()
		player = nuevo_player
	if nuevo_world_context != null and is_instance_valid(nuevo_world_context):
		world_context = nuevo_world_context
	if nuevo_mission_manager != null and is_instance_valid(nuevo_mission_manager):
		mission_manager = nuevo_mission_manager
	if nuevo_entity_manager != null and is_instance_valid(nuevo_entity_manager):
		entity_manager = nuevo_entity_manager
	if nuevo_supabase_client != null and is_instance_valid(nuevo_supabase_client):
		supabase_client = nuevo_supabase_client
	world_data = nuevo_world_data
	if nuevo_game_state != null and is_instance_valid(nuevo_game_state):
		if is_instance_valid(game_state) and game_state != nuevo_game_state:
			_desconectar_senal_game_state()
		game_state = nuevo_game_state
		_conectar_senal_game_state()
	if nuevo_inventory != null and is_instance_valid(nuevo_inventory):
		if is_instance_valid(_inventory_ref) and _inventory_ref != nuevo_inventory:
			_cerrar_selector_mano()
		if is_instance_valid(_inventory_ref):
			if _inventory_ref.hand_item_changed.is_connected(_actualizar_huecos_manos):
				_inventory_ref.hand_item_changed.disconnect(_actualizar_huecos_manos)
			if _inventory_ref.inventory_changed.is_connected(_al_cambiar_inventario_manos):
				_inventory_ref.inventory_changed.disconnect(_al_cambiar_inventario_manos)
		_inventory_ref = nuevo_inventory
		if not _inventory_ref.hand_item_changed.is_connected(_actualizar_huecos_manos):
			_inventory_ref.hand_item_changed.connect(_actualizar_huecos_manos)
		if not _inventory_ref.inventory_changed.is_connected(_al_cambiar_inventario_manos):
			_inventory_ref.inventory_changed.connect(_al_cambiar_inventario_manos)
		_actualizar_huecos_manos("", 0, {})
	if is_instance_valid(mission_manager):
		_conectar_senales_misiones()
	if is_inside_tree():
		_conectar_senales_player()
		_actualizar_vida()
		_actualizar_stamina()
		_actualizar_eterium()

func establecer_modo_cinematica(activo: bool) -> void:
	# El director conserva y restaura la visibilidad completa del HUD.
	visible = not activo


func obtener_modo_presentacion() -> String:
	return _modo_presentacion_override


func establecer_modo_presentacion(modo: String) -> void:
	_modo_presentacion_override = modo
	aplicar_base_ui()


## Compatibilidad para consumidores antiguos que solo gestionan un perfil.
func establecer_perfil_local(perfil: Dictionary) -> void:
	registrar_perfil_local(0, perfil)


func restablecer_perfil_local() -> void:
	_perfiles_locales_ui.erase(0)
	aplicar_base_ui()


## Cada UIBaseScope registra su perfil con una identidad independiente.
func registrar_perfil_local(id_scope: int, perfil: Dictionary) -> void:
	if perfil.is_empty():
		_perfiles_locales_ui.erase(id_scope)
	else:
		_perfiles_locales_ui[id_scope] = perfil.duplicate(true)
	aplicar_base_ui()


func quitar_perfil_local(id_scope: int) -> void:
	if _perfiles_locales_ui.erase(id_scope):
		aplicar_base_ui()


func _resolver_perfiles_locales_ui() -> Dictionary:
	var combinado: Dictionary = {}
	for perfil_local in _perfiles_locales_ui.values():
		if typeof(perfil_local) != TYPE_DICTIONARY:
			continue
		for clave in perfil_local:
			var valor: Variant = perfil_local[clave]
			if typeof(valor) == TYPE_BOOL:
				# Los scopes solo restringen visibilidad: false prevalece siempre.
				if combinado.has(clave):
					combinado[clave] = bool(combinado[clave]) and valor
				else:
					combinado[clave] = valor
			elif not combinado.has(clave):
				combinado[clave] = valor
	return combinado


func aplicar_base_ui() -> void:
	if not is_inside_tree():
		return
	# El tipo de HUD siempre se deduce de la escena/zona actual.
	# Los overrides heredados no pueden forzar un HUD 2D en una sesión 3D.
	var modo := UI_BASE_SETTINGS.obtener_modo_presentacion_actual()
	_modo_ui_aplicado = modo
	var perfil: Dictionary = UI_BASE_SETTINGS.obtener_perfil(modo)
	var perfil_local_compuesto := _resolver_perfiles_locales_ui()
	for clave in perfil_local_compuesto:
		perfil[clave] = perfil_local_compuesto[clave]
	if modo == UI_BASE_SETTINGS.MODO_3D_TERROR:
		perfil["mostrar_eterium"] = false
		perfil["mostrar_hora"] = false
		perfil["mostrar_dash"] = false
	_ui_mostrar_dash = bool(perfil.get("mostrar_dash", true))
	if is_instance_valid(health_bar):
		health_bar.visible = bool(perfil.get("mostrar_vida", true))
	if is_instance_valid(eterium_bar):
		eterium_bar.visible = bool(perfil.get("mostrar_eterium", true)) and modo != UI_BASE_SETTINGS.MODO_3D_TERROR
	if modo == UI_BASE_SETTINGS.MODO_3D_TERROR and is_instance_valid(_eterium_bar_node):
		_eterium_bar_node.hide()
	if is_instance_valid(_clock_panel):
		_clock_panel.visible = bool(perfil.get("mostrar_hora", true))
	if is_instance_valid(_coin_button):
		_coin_button.hide()
	if not _ui_mostrar_dash and is_instance_valid(_dash_recharge_indicator):
		_dash_recharge_indicator.hide()



func _desconectar_senales_player() -> void:
	if not is_instance_valid(player):
		return
	if player.health_changed.is_connected(_al_recibir_cambio_vida):
		player.health_changed.disconnect(_al_recibir_cambio_vida)
	if player.stamina_changed.is_connected(_al_recibir_cambio_stamina):
		player.stamina_changed.disconnect(_al_recibir_cambio_stamina)
	if player.mana_changed.is_connected(_al_recibir_cambio_mana):
		player.mana_changed.disconnect(_al_recibir_cambio_mana)

func _ready() -> void:
	add_to_group("hud")
	add_to_group("ui_base_runtime")

	_configurar_referencias_ui()
	_crear_indicador_recarga_dash()
	PIXEL_UI_THEME.apply(self)
	if is_instance_valid(interaction_prompt):
		# El aviso contextual usa la misma textura de fondo que los botones del juego.
		var interaction_style := PIXEL_UI_THEME.button_surface_style()
		if interaction_style != null:
			interaction_prompt.add_theme_stylebox_override("panel", interaction_style)
	_crear_selector_manos()
	_crear_huecos_manos()
	_preparar_location()
	_preparar_aviso_descubrimiento()
	_preparar_panel_interaccion()
	_preparar_panel_misiones()
	_preparar_reloj_calendario()
	_preparar_boton_monedas()
	_preparar_aviso_evento_comunitario()
	_preparar_aviso_objetivo_abismo()
	_preparar_aviso_licencia()
	if not get_viewport().size_changed.is_connected(_actualizar_layout_hud_movil):
		get_viewport().size_changed.connect(_actualizar_layout_hud_movil)
	_actualizar_layout_hud_movil()
	if not GameState.dinero_cambiado.is_connected(_al_cambiar_dinero):
		GameState.dinero_cambiado.connect(_al_cambiar_dinero)
	_conectar_senales_misiones()

	if is_instance_valid(location_panel):
		location_panel.visible = false

	if interaction_prompt:
		interaction_prompt.visible = false


	_conectar_senal_game_state()
	if Events.has_signal("community_event_started"):
		var callback_evento := Callable(self, "_al_iniciar_evento_comunitario")
		if not Events.is_connected("community_event_started", callback_evento):
			Events.connect("community_event_started", callback_evento)
	if Events.has_signal("notification_pushed"):
		var callback_aviso := Callable(self, "_al_recibir_aviso_temporal")
		if not Events.is_connected("notification_pushed", callback_aviso):
			Events.connect("notification_pushed", callback_aviso)
	if Events.has_signal("abismo_objective_changed"):
		var callback_objetivo := Callable(self, "_al_actualizar_objetivo_abismo")
		if not Events.is_connected("abismo_objective_changed", callback_objetivo):
			Events.connect("abismo_objective_changed", callback_objetivo)

	aplicar_base_ui()

func _desconectar_senal_game_state() -> void:
	if not is_instance_valid(game_state):
		return
	if game_state.has_signal("descubrimiento_mundo") and game_state.descubrimiento_mundo.is_connected(_al_descubrimiento_mundo):
		game_state.descubrimiento_mundo.disconnect(_al_descubrimiento_mundo)


func _conectar_senal_game_state() -> void:
	if not is_instance_valid(game_state):
		return
	if game_state.has_signal("descubrimiento_mundo") and not game_state.descubrimiento_mundo.is_connected(_al_descubrimiento_mundo):
		game_state.descubrimiento_mundo.connect(_al_descubrimiento_mundo)


func _process(delta: float) -> void:
	_actualizar_indicador_recarga_dash(delta)
	_eterium_ui_elapsed += delta
	if _eterium_ui_elapsed >= 0.1:
		_eterium_ui_elapsed = 0.0
		# Consultar las fuentes de verdad evita que el HUD dependa de una señal
		# perdida durante la inicialización o de una propiedad pública desfasada.
		_actualizar_stamina()
		_actualizar_eterium()
	if mostrar_contexto_mundo and not _interaction_panel_open and not _mission_panel_open:
		_tiempo_contexto += delta
		if _tiempo_contexto >= 0.25:
			_tiempo_contexto = 0.0
			_actualizar_contexto()
	else:
		_tiempo_contexto = 0.0

	if is_instance_valid(_aviso_evento_comunitario) and _aviso_evento_comunitario.visible:
		_aviso_evento_comunitario_timer -= delta
		if _aviso_evento_comunitario_timer <= 0.0:
			_aviso_evento_comunitario.hide()

	if is_instance_valid(_aviso_licencia) and _aviso_licencia.visible:
		_aviso_licencia_timer -= delta
		if _aviso_licencia_timer <= 0.0:
			_aviso_licencia.hide()

	_hud_status_elapsed += delta
	if _hud_status_elapsed >= 0.2:
		_hud_status_elapsed = 0.0
		var modo_contextual := UI_BASE_SETTINGS.obtener_modo_presentacion_actual()
		if modo_contextual != _modo_ui_aplicado:
			aplicar_base_ui()
		_actualizar_modo_lateral_saltus()
		_actualizar_reloj_calendario()
		_actualizar_boton_monedas()

	if is_instance_valid(discovery_notice) and discovery_notice.visible:
		_discovery_notice_timer -= delta
		if _discovery_notice_timer <= 0.0:
			discovery_notice.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey

		if not key_event.pressed or key_event.echo:
			return

		if _procesar_tecla_garumis(key_event):
			get_viewport().set_input_as_handled()
			return

		if key_event.keycode == KEY_F3:
			mostrar_contexto_mundo = not mostrar_contexto_mundo

			if is_instance_valid(location_panel):
				location_panel.visible = mostrar_contexto_mundo
				if mostrar_contexto_mundo:
					location_panel.move_to_front()

			if mostrar_contexto_mundo:
				_actualizar_contexto()

			get_viewport().set_input_as_handled()


func refresh_ui_theme() -> void:
	PIXEL_UI_THEME.apply(self, true, true)
	if is_instance_valid(interaction_prompt):
		var interaction_style := PIXEL_UI_THEME.button_surface_style()
		if interaction_style != null:
			interaction_prompt.add_theme_stylebox_override("panel", interaction_style)
	if is_instance_valid(_dash_recharge_indicator):
		_dash_recharge_indicator.actualizar_texturas(
			PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png"),
			PIXEL_UI_THEME.theme_texture("bar_frame.png")
		)
	if is_instance_valid(_clock_panel):
		var clock_style := PIXEL_UI_THEME.button_surface_style()
		if clock_style != null:
			_clock_panel.add_theme_stylebox_override("panel", clock_style)
	_actualizar_estilo_huecos_manos()


func _preparar_barra_dash() -> void:
	if not is_instance_valid(_stamina_bar_node):
		return
	# La stamina inferior queda desactivada permanentemente; solo se usa
	# el indicador flotante sobre el sprite durante la recarga del dash.
	_stamina_bar_node.hide()
	_stamina_value_node.hide()
	_stamina_bar_node.min_value = 0.0
	_stamina_bar_node.max_value = 1.0
	_stamina_bar_node.value = 1.0
	_stamina_value_node.visible = false


func _actualizar_barra_dash(actual: float, maximo: float) -> void:
	if not is_instance_valid(_stamina_bar_node):
		return
	_stamina_bar_node.min_value = 0.0
	_stamina_bar_node.max_value = maxf(maximo, 1.0)
	_stamina_bar_node.value = clampf(actual, 0.0, _stamina_bar_node.max_value)
	# La barra inferior está retirada; la recarga se representa únicamente
	# mediante DashRechargeAbovePlayer sobre el sprite.
	_stamina_bar_node.hide()
	_stamina_value_node.hide()

func _configurar_referencias_ui() -> void:
	_preparar_barra_dash()
	health_bar = _health_bar_node
	health_value = null
	stamina_bar = _stamina_bar_node
	stamina_value = _stamina_value_node
	eterium_bar = _eterium_bar_node
	eterium_value = null
	interaction_prompt = _interaction_prompt_node
	interaction_prompt_action = _interaction_prompt_action_node
	location_panel = _location_panel_node
	location_label = _location_label_node


func _crear_indicador_recarga_dash() -> void:
	_dash_recharge_indicator = TEXTURED_PROGRESS_BAR.new()
	_dash_recharge_indicator.name = "DashRechargeAbovePlayer"
	_dash_recharge_indicator.configurar(
		PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png"),
		PIXEL_UI_THEME.theme_texture("bar_frame.png"),
		Vector2(160.0, 16.0)
	)
	_dash_recharge_indicator.z_index = 10
	_dash_recharge_indicator.visible = false
	_dash_recharge_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dash_recharge_indicator.anchor_left = 0.5
	_dash_recharge_indicator.anchor_right = 0.5
	_dash_recharge_indicator.anchor_top = 0.0
	_dash_recharge_indicator.anchor_bottom = 0.0
	_dash_recharge_indicator.offset_left = -54.0
	_dash_recharge_indicator.offset_right = 54.0
	_dash_recharge_indicator.offset_top = 20.0
	_dash_recharge_indicator.offset_bottom = 32.0
	add_child(_dash_recharge_indicator)


func _actualizar_indicador_recarga_dash(delta: float) -> void:
	if not is_instance_valid(_dash_recharge_indicator):
		return
	# El indicador pertenece al jugador 2D que inició la recarga. Nunca debe
	# sobrevivir al cambio a una escena 3D ni a un cambio de jugador.
	if UI_BASE_SETTINGS.obtener_modo_activo() == UI_BASE_SETTINGS.MODO_3D_TERROR:
		_dash_recharge_indicator.hide()
		return
	var escena_actual := get_tree().current_scene
	if not is_instance_valid(escena_actual) or not is_instance_valid(player) or not escena_actual.is_ancestor_of(player):
		_dash_recharge_indicator.hide()
		return
	if not _ui_mostrar_dash:
		_dash_recharge_indicator.visible = false
		return
	if not is_instance_valid(player) or not player.is_alive:
		_dash_recharge_indicator.visible = false
		return

	# El indicador es contextual al mundo: nunca debe quedar sobre el inventario.
	for nodo in get_tree().get_nodes_in_group("inventory"):
		if nodo is CanvasItem and (nodo as CanvasItem).is_visible_in_tree():
			_dash_recharge_indicator.visible = false
			return

	# Leer la misma fuente de verdad que utiliza el controlador de dash.
	var maximo := maxf(float(player.max_stamina), 0.001)
	var actual := clampf(float(player.stamina), 0.0, maximo)
	var controlador: Variant = player.get("stamina_controller")
	if controlador != null:
		var actual_controlador: Variant = controlador.get("current")
		var maximo_controlador: Variant = controlador.get("maximum")
		if actual_controlador != null:
			actual = float(actual_controlador)
		if maximo_controlador != null:
			maximo = maxf(float(maximo_controlador), 0.001)
	actual = clampf(actual, 0.0, maximo)
	var recargando := actual < maximo - 0.0001
	_dash_recharge_indicator.visible = recargando
	if not recargando:
		_dash_recharge_indicator.actualizar_progreso(1.0)
		return

	# PlayerStaminaController ya recupera la carga de forma continua durante 3 s.
	# Mostrar su valor real evita una segunda interpolación que impedía completar la barra.
	_dash_recharge_indicator.actualizar_progreso(actual / maximo)
	var sprite := player.get_node_or_null("Visual/Sprite2D") as Sprite2D
	if sprite == null or sprite.texture == null:
		_dash_recharge_indicator.visible = false
		return
	var transformacion_sprite: Transform2D = sprite.get_global_transform_with_canvas()
	var borde_superior: Vector2 = transformacion_sprite * Vector2(0.0, -float(sprite.texture.get_height()) * 0.5)
	var transformacion_hud: Transform2D = get_global_transform_with_canvas()
	var punto_local_hud: Vector2 = transformacion_hud.affine_inverse() * borde_superior
	_dash_recharge_indicator.position = punto_local_hud + Vector2(-80.0, -4.0)


func _preparar_aviso_evento_comunitario() -> void:
	_aviso_evento_comunitario = Button.new()
	_aviso_evento_comunitario.name = "CommunityEventBanner"
	_aviso_evento_comunitario.text = ""
	_aviso_evento_comunitario.visible = false
	_aviso_evento_comunitario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_evento_comunitario.focus_mode = Control.FOCUS_NONE
	_aviso_evento_comunitario.custom_minimum_size = Vector2(280.0, 38.0)
	_aviso_evento_comunitario.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_aviso_evento_comunitario.anchor_left = 0.5
	_aviso_evento_comunitario.anchor_right = 0.5
	_aviso_evento_comunitario.anchor_top = 0.0
	_aviso_evento_comunitario.anchor_bottom = 0.0
	_aviso_evento_comunitario.offset_left = -140.0
	_aviso_evento_comunitario.offset_top = 18.0
	_aviso_evento_comunitario.offset_right = 140.0
	_aviso_evento_comunitario.offset_bottom = 56.0
	_aviso_evento_comunitario.z_index = 20
	var estilo_boton: StyleBox = PIXEL_UI_THEME.button_surface_style()
	if estilo_boton == null:
		estilo_boton = PIXEL_UI_THEME.button_fallback_style()
	for estado in ["normal", "hover", "pressed", "disabled"]:
		_aviso_evento_comunitario.add_theme_stylebox_override(estado, estilo_boton)
	_aviso_evento_comunitario.add_theme_color_override("font_color", Color("#FFF3D6"))
	_aviso_evento_comunitario.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	_aviso_evento_comunitario.add_theme_color_override("font_disabled_color", Color("#FFF3D6"))
	_aviso_evento_comunitario.add_theme_color_override("font_outline_color", Color("#302014"))
	_aviso_evento_comunitario.add_theme_constant_override("outline_size", 2)
	_aviso_evento_comunitario.add_theme_font_size_override("font_size", 12)
	add_child(_aviso_evento_comunitario)


func _al_iniciar_evento_comunitario(mensaje: String) -> void:
	if not is_instance_valid(_aviso_evento_comunitario):
		return
	var texto := mensaje.strip_edges()
	if texto.is_empty():
		return
	_aviso_evento_comunitario.text = texto
	_aviso_evento_comunitario.show()
	_aviso_evento_comunitario_timer = 6.0


func _preparar_aviso_objetivo_abismo() -> void:
	_aviso_objetivo_abismo = Button.new()
	_aviso_objetivo_abismo.name = "AbismoObjectiveBanner"
	_aviso_objetivo_abismo.text = ""
	_aviso_objetivo_abismo.visible = false
	_aviso_objetivo_abismo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_objetivo_abismo.focus_mode = Control.FOCUS_NONE
	_aviso_objetivo_abismo.custom_minimum_size = Vector2(520.0, 64.0)
	_aviso_objetivo_abismo.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_aviso_objetivo_abismo.anchor_left = 0.5
	_aviso_objetivo_abismo.anchor_right = 0.5
	_aviso_objetivo_abismo.anchor_top = 0.0
	_aviso_objetivo_abismo.anchor_bottom = 0.0
	_aviso_objetivo_abismo.offset_left = -260.0
	_aviso_objetivo_abismo.offset_top = 18.0
	_aviso_objetivo_abismo.offset_right = 260.0
	_aviso_objetivo_abismo.offset_bottom = 82.0
	_aviso_objetivo_abismo.z_index = 21
	_aviso_objetivo_abismo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var estilo_boton: StyleBox = PIXEL_UI_THEME.button_surface_style()
	if estilo_boton == null:
		estilo_boton = PIXEL_UI_THEME.button_fallback_style()
	for estado in ["normal", "hover", "pressed", "disabled"]:
		_aviso_objetivo_abismo.add_theme_stylebox_override(estado, estilo_boton)
	_aviso_objetivo_abismo.add_theme_color_override("font_color", Color("#FFF3D6"))
	_aviso_objetivo_abismo.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	_aviso_objetivo_abismo.add_theme_color_override("font_disabled_color", Color("#FFF3D6"))
	_aviso_objetivo_abismo.add_theme_color_override("font_outline_color", Color("#302014"))
	_aviso_objetivo_abismo.add_theme_constant_override("outline_size", 3)
	_aviso_objetivo_abismo.add_theme_font_size_override("font_size", 20)
	add_child(_aviso_objetivo_abismo)


func _al_actualizar_objetivo_abismo(mensaje: String) -> void:
	if not is_instance_valid(_aviso_objetivo_abismo):
		return
	var texto := mensaje.strip_edges()
	_aviso_objetivo_abismo.text = texto
	_aviso_objetivo_abismo.visible = not texto.is_empty()


func _preparar_aviso_licencia() -> void:
	_aviso_licencia = Label.new()
	_aviso_licencia.name = "LicenseWarning"
	_aviso_licencia.visible = false
	_aviso_licencia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso_licencia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aviso_licencia.autowrap_mode = TextServer.AUTOWRAP_OFF
	_aviso_licencia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_licencia.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_aviso_licencia.anchor_left = 0.5
	_aviso_licencia.anchor_right = 0.5
	_aviso_licencia.anchor_top = 0.0
	_aviso_licencia.anchor_bottom = 0.0
	_aviso_licencia.offset_left = -220.0
	_aviso_licencia.offset_top = 62.0
	_aviso_licencia.offset_right = 220.0
	_aviso_licencia.offset_bottom = 92.0
	_aviso_licencia.z_index = 30
	_aviso_licencia.add_theme_color_override("font_color", Color("#FFF3D6"))
	_aviso_licencia.add_theme_color_override("font_outline_color", Color("#302014"))
	_aviso_licencia.add_theme_constant_override("outline_size", 3)
	_aviso_licencia.add_theme_font_size_override("font_size", 14)
	add_child(_aviso_licencia)


func _al_recibir_aviso_temporal(mensaje: String) -> void:
	if not is_instance_valid(_aviso_licencia):
		return
	var texto := mensaje.strip_edges()
	if texto.is_empty():
		return
	_aviso_licencia.text = texto
	_aviso_licencia.show()
	_aviso_licencia_timer = 2.8


func _preparar_aviso_descubrimiento() -> void:
	discovery_notice = DISCOVERY_NOTICE_SCENE.instantiate() as Label
	if not is_instance_valid(discovery_notice):
		push_error("HUD: no se pudo instanciar hud_discovery_notice.tscn.")
		return
	add_child(discovery_notice)


func _al_descubrimiento_mundo(nivel: String, id: String) -> void:
	if not is_instance_valid(discovery_notice):
		return

	var texto := id if not id.is_empty() else "Nuevo descubrimiento"

	discovery_notice.text = texto
	discovery_notice.visible = true
	_discovery_notice_timer = 4.0


func _preparar_location() -> void:
	if not is_instance_valid(location_panel):
		push_error("HUD: falta LocationPanel en hud.tscn.")
		return
	if not is_instance_valid(location_label):
		push_error("HUD: falta LocationLabel en hud.tscn.")
		return

	# El panel de diagnóstico vive en una capa propia para quedar por encima
	# del mundo, el HUD y las interfaces habituales.
	var capa_contexto := CanvasLayer.new()
	capa_contexto.name = "WorldContextLayer"
	capa_contexto.layer = 300
	add_child(capa_contexto)
	location_panel.reparent(capa_contexto, false)
	location_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	location_panel.position = Vector2(16.0, 16.0)
	var viewport_size := get_viewport_rect().size
	location_panel.size = Vector2(
		minf(560.0, maxf(280.0, viewport_size.x - 32.0)),
		minf(760.0, maxf(220.0, viewport_size.y - 32.0))
	)
	location_panel.z_index = 0
	location_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	PIXEL_UI_THEME.apply(location_panel, false)
	var scroll_contexto := location_panel.get_node_or_null("Scroll") as ScrollContainer
	if is_instance_valid(scroll_contexto):
		scroll_contexto.offset_top = 42.0
	_boton_hitboxes_debug = Button.new()
	_boton_hitboxes_debug.name = "ToggleAllHitboxes"
	_boton_hitboxes_debug.text = "Mostrar todas las hitboxes: NO"
	_boton_hitboxes_debug.position = Vector2(12.0, 7.0)
	_boton_hitboxes_debug.size = Vector2(260.0, 28.0)
	_boton_hitboxes_debug.focus_mode = Control.FOCUS_NONE
	_boton_hitboxes_debug.tooltip_text = ""
	PIXEL_UI_THEME.apply(_boton_hitboxes_debug)
	_boton_hitboxes_debug.pressed.connect(_alternar_hitboxes_debug)
	location_panel.add_child(_boton_hitboxes_debug)


func _alternar_hitboxes_debug() -> void:
	var activar := not is_instance_valid(_collision_debug_overlay) or not _collision_debug_overlay.visible
	if activar:
		if not is_instance_valid(_collision_debug_overlay):
			_collision_debug_overlay = COLLISION_DEBUG_OVERLAY_SCRIPT.new() as Node2D
			_collision_debug_overlay.name = "CollisionDebugOverlay"
			var raiz := get_tree().current_scene
			if not is_instance_valid(raiz):
				raiz = get_tree().root
			raiz.add_child(_collision_debug_overlay)
			_collision_debug_overlay.set_as_top_level(true)
			_collision_debug_overlay.global_position = Vector2.ZERO
			_collision_debug_overlay.z_as_relative = false
			_collision_debug_overlay.z_index = 4096
		_collision_debug_overlay.call("establecer_activo", true)
	else:
		_collision_debug_overlay.call("establecer_activo", false)
	if is_instance_valid(_boton_hitboxes_debug):
		_boton_hitboxes_debug.text = "Mostrar todas las hitboxes: " + ("SÍ" if activar else "NO")

func _buscar_primer_label(nodo: Node) -> Label:
	for child in nodo.get_children():
		if child is Label:
			return child as Label

		var encontrado := _buscar_primer_label(child)

		if encontrado != null:
			return encontrado

	return null


func _conectar_senales_player() -> void:
	if not is_instance_valid(player):
		return

	if player.has_signal("health_changed"):
		if not player.health_changed.is_connected(_al_recibir_cambio_vida):
			player.health_changed.connect(_al_recibir_cambio_vida)

	if player.has_signal("stamina_changed"):
		if not player.stamina_changed.is_connected(_al_recibir_cambio_stamina):
			player.stamina_changed.connect(_al_recibir_cambio_stamina)

	if player.has_signal("mana_changed"):
		if not player.mana_changed.is_connected(_al_recibir_cambio_mana):
			player.mana_changed.connect(_al_recibir_cambio_mana)


func _al_recibir_cambio_vida(actual: int, maximo: int) -> void:
	_actualizar_barra(
		health_bar,
		health_value,
		actual,
		maximo
	)


func _al_recibir_cambio_stamina(actual: float, maximo: float) -> void:
	_actualizar_barra_dash(actual, maximo)


func _al_recibir_cambio_mana(actual: int, maximo: int) -> void:
	_actualizar_barra(
		eterium_bar,
		eterium_value,
		actual,
		maximo
	)


func _actualizar_vida() -> void:
	var vida_actual := _obtener_entero(
		player,
		"health",
		0
	)

	var vida_maxima := _obtener_entero(
		player,
		"max_health",
		100
	)

	_actualizar_barra(
		health_bar,
		health_value,
		vida_actual,
		vida_maxima
	)


func _actualizar_stamina() -> void:
	var stamina_actual := _obtener_float(
		player,
		"stamina",
		0.0
	)
	var stamina_maxima := _obtener_float(
		player,
		"max_stamina",
		1.0
	)

	# PlayerStaminaController es la fuente de verdad de las cargas de dash.
	var controlador: Variant = player.get("stamina_controller") if is_instance_valid(player) else null
	if controlador != null:
		var actual_controlador: Variant = controlador.get("current")
		var maximo_controlador: Variant = controlador.get("maximum")
		if actual_controlador != null:
			stamina_actual = float(actual_controlador)
		if maximo_controlador != null:
			stamina_maxima = float(maximo_controlador)

	_actualizar_barra_dash(stamina_actual, stamina_maxima)


func _actualizar_eterium() -> void:
	var eterium_actual := _obtener_float(
		player,
		"mana",
		0.0
	)
	var eterium_maximo := _obtener_float(
		player,
		"max_mana",
		100.0
	)

	# El runtime opera directamente sobre VitalState; leerlo evita mostrar una
	# copia antigua de Player.mana entre dos sincronizaciones.
	var runtime: Variant = player.get("eterium_runtime") if is_instance_valid(player) else null
	if runtime != null and runtime.has_method("mana") and runtime.has_method("max_mana"):
		eterium_actual = float(runtime.call("mana"))
		eterium_maximo = float(runtime.call("max_mana"))

	_actualizar_barra_float(
		eterium_bar,
		eterium_value,
		eterium_actual,
		eterium_maximo
	)


func _actualizar_barra(
	barra: ProgressBar,
	texto: Label,
	actual: int,
	maximo: int
) -> void:
	if barra == null:
		return

	barra.max_value = maximo
	barra.value = actual

	if texto != null:
		var nuevo_texto := str(actual) + " / " + str(maximo)
		if texto.text != nuevo_texto:
			texto.text = nuevo_texto


func _actualizar_barra_float(
	barra: ProgressBar,
	texto: Label,
	actual: float,
	maximo: float
) -> void:
	if barra == null:
		return

	barra.max_value = maximo
	barra.value = actual

	if texto != null:
		var nuevo_texto := str(roundi(actual)) + " / " + str(roundi(maximo))
		if texto.text != nuevo_texto:
			texto.text = nuevo_texto


func _actualizar_contexto() -> void:
	if not mostrar_contexto_mundo:
		if is_instance_valid(location_panel):
			location_panel.visible = false
		return

	if is_instance_valid(location_panel):
		location_panel.visible = true

	if not is_instance_valid(location_label):
		return

	if not is_instance_valid(player):
		location_label.text = "Sin jugador"
		return

	if not is_instance_valid(world_context):
		location_label.text = "Sin WorldGenerator"
		return

	var tile_actual: Vector2i = world_context.get_tile_at(player.global_position)

	var cambio_de_tile := tile_actual != _ultima_tile_contexto
	_ultima_tile_contexto = tile_actual

	var bioma := "Desconocido"
	var ecosistema := "Desconocido"
	var habitat := "Desconocido"
	if cambio_de_tile:
		var contexto := _obtener_contexto_mundo(player.global_position)
		bioma = _obtener_nombre_contexto(contexto, "bioma")
		ecosistema = _obtener_nombre_contexto(contexto, "ecosistema")
		habitat = _obtener_nombre_contexto(contexto, "habitat")
	else:
		var lineas_actuales: PackedStringArray = location_label.text.split("\n")
		for linea in lineas_actuales:
			if linea.begins_with("Bioma: "):
				bioma = linea.trim_prefix("Bioma: ")
			elif linea.begins_with("Ecosistema: "):
				ecosistema = linea.trim_prefix("Ecosistema: ")
			elif linea.begins_with("Hábitat: "):
				habitat = linea.trim_prefix("Hábitat: ")

	var tile := tile_actual

	var chunk_size: int = maxi(world_context.get_chunk_size_tiles(), 1)
	var chunk := Vector2i(
		floori(float(tile.x) / float(chunk_size)),
		floori(float(tile.y) / float(chunk_size))
	)

	var reinos: Array[Dictionary] = world_context.get_reinos_at_position(player.global_position)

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

	var seed := str(world_context.get_map_seed())
	var version := "—"
	if is_instance_valid(world_data):
		var mundo: Dictionary = world_data.mundo
		version = str(mundo.get("version", "—"))
	var supabase_estado := "Connected"
	if is_instance_valid(supabase_client) and not supabase_client.esta_conectado():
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
	if is_instance_valid(entity_manager):
		for entidad in entity_manager.obtener_entidades_activas():
			if entidad is Node and entidad.is_in_group("creatures"):
				criaturas += 1
			elif entidad is Node and entidad.is_in_group("world_props"):
				props += 1
	var entidades := criaturas + props

	var chunks_cargados: int = world_context.get_chunks_cargados().size()

	location_label.text = (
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

func _formatear_ambiente_efectivo(
	factores: Dictionary
) -> String:
	var partes: Array[String] = []

	var temperatura: Variant = _obtener_valor_factor(
		factores,
		"temperatura_media"
	)
	if temperatura != null:
		partes.append("T: " + _formatear_numero(float(temperatura)))

	var humedad: Variant = _obtener_valor_factor(
		factores,
		"humedad_relativa"
	)
	if humedad != null:
		partes.append(
			"H: " + _formatear_numero(
				float(humedad) * 100.0
			) + "%"
		)

	var agua: Variant = _obtener_valor_factor(
		factores,
		"disponibilidad_agua"
	)
	if agua != null:
		partes.append(
			"Agua: " + _formatear_numero(
				float(agua) * 100.0
			) + "%"
		)

	if partes.is_empty():
		return ""

	return "Ambiente: " + " · ".join(partes)


func _obtener_valor_factor(
	factores: Dictionary,
	clave: String
) -> Variant:
	var factor_variant: Variant = factores.get(
		clave,
		null
	)

	if not factor_variant is Dictionary:
		return null

	var factor: Dictionary = factor_variant as Dictionary

	if not factor.has("valor"):
		return null

	var valor: Variant = factor.get("valor")
	if valor == null:
		return null

	return valor


func _formatear_numero(
	valor: float
) -> String:
	return "%.2f" % valor


func _obtener_tiempo_mundo() -> Dictionary:
	if not is_instance_valid(world_context):
		return {}
	return world_context.obtener_tiempo()

func _obtener_contexto_mundo(posicion: Vector2) -> Dictionary:
	if not is_instance_valid(world_context):
		return {}
	return world_context.get_contexto_at(posicion)


func _obtener_nombre_contexto(
	contexto: Dictionary,
	clave: String
) -> String:
	var valor = contexto.get(clave, null)

	if valor == null:
		valor = contexto.get(
			clave + "_nombre",
			null
		)

	if valor == null:
		return "Desconocido"

	if valor is String:
		return valor

	if valor is Dictionary:
		if valor.has("nombre"):
			return str(valor["nombre"])

		if valor.has("name"):
			return str(valor["name"])

		if valor.has(clave + "_nombre"):
			return str(valor[clave + "_nombre"])

		return "Desconocido"

	if valor is Object:
		var nombre = valor.get("nombre")

		if nombre != null:
			return str(nombre)

		nombre = valor.get("name")

		if nombre != null:
			return str(nombre)

	return str(valor)


func _obtener_entero(
	objeto: Object,
	propiedad: String,
	valor_por_defecto: int
) -> int:
	if not is_instance_valid(objeto):
		return valor_por_defecto

	var valor = objeto.get(propiedad)

	if valor == null:
		return valor_por_defecto

	return int(valor)


func _obtener_float(
	objeto: Object,
	propiedad: String,
	valor_por_defecto: float
) -> float:
	if not is_instance_valid(objeto):
		return valor_por_defecto

	var valor = objeto.get(propiedad)

	if valor == null:
		return valor_por_defecto

	return float(valor)


func mostrar_interaccion(texto: String) -> void:
	if interaction_prompt == null:
		return

	if interaction_prompt_action != null:
		interaction_prompt_action.text = texto
	interaction_prompt.visible = true
	interaction_prompt.z_index = 1000


func ocultar_interaccion() -> void:
	if interaction_prompt == null:
		return

	interaction_prompt.visible = false


func _obtener_mission_manager() -> MissionManagerService:
	return mission_manager


func _conectar_senales_misiones() -> void:
	var manager: MissionManagerService = _obtener_mission_manager()
	if manager == null:
		return

	if not manager.misiones_cargadas.is_connected(_actualizar_panel_misiones):
		manager.misiones_cargadas.connect(_actualizar_panel_misiones)

	if not manager.progreso_actualizado.is_connected(_al_progreso_mision):
		manager.progreso_actualizado.connect(_al_progreso_mision)

	if not manager.mision_aceptada.is_connected(_al_mision_aceptada):
		manager.mision_aceptada.connect(_al_mision_aceptada)

	if not manager.mision_completada.is_connected(_al_mision_completada):
		manager.mision_completada.connect(_al_mision_completada)


func _al_progreso_mision(
	_mision_id: String,
	_objetivo_id: String,
	_progreso: int,
	_requerido: int
) -> void:
	if _mission_panel_open:
		_actualizar_panel_misiones()


func _al_mision_aceptada(_mision: Dictionary) -> void:
	if _mission_panel_open:
		_actualizar_panel_misiones()


func _al_mision_completada(_mision: Dictionary) -> void:
	if _mission_panel_open:
		_actualizar_panel_misiones()


func _preparar_panel_misiones() -> void:
	mission_panel = MISSION_PANEL_SCENE.instantiate() as PanelContainer
	if mission_panel == null:
		push_error("HUD: no se pudo instanciar hud_mission_panel.tscn.")
		return

	mission_panel.visible = false
	mission_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mission_panel.z_index = 2500
	mission_panel.set_anchors_preset(Control.PRESET_CENTER)
	mission_panel.position = Vector2(-280.0, -210.0)
	mission_panel.size = Vector2(560.0, 420.0)
	mission_list = mission_panel.get_node("Margin/Column/MissionList") as VBoxContainer
	add_child(mission_panel)
	PIXEL_UI_THEME.apply(mission_panel)


func _limpiar_lista_misiones() -> void:
	if mission_list == null:
		return

	for child in mission_list.get_children():
		child.queue_free()


func _actualizar_panel_misiones() -> void:
	if mission_list == null:
		return

	_limpiar_lista_misiones()

	var manager := _obtener_mission_manager()
	if manager == null:
		return

	# El registro general contiene también misiones disponibles/no aceptadas.
	# El panel de la tecla F representa el diario activo del jugador.
	var misiones: Array[Dictionary] = manager.obtener_misiones_activas()
	if misiones.is_empty():
		var vacio := Label.new()
		vacio.text = "Sin misiones"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.add_theme_color_override("font_color", Color(0.72, 0.64, 0.52, 1.0))
		mission_list.add_child(vacio)
		return

	for mision in misiones:
		var estado_mision: Dictionary = manager.obtener_estado_mision(
			str(mision.get("id", ""))
		)

		var estado := str(estado_mision.get("estado", "disponible"))
		var titulo_texto := str(mision.get("nombre", "Misión"))

		var tarjeta := PanelContainer.new()
		tarjeta.name = "MissionCard"
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mission_list.add_child(tarjeta)

		var margen_tarjeta := MarginContainer.new()
		margen_tarjeta.add_theme_constant_override("margin_left", 12)
		margen_tarjeta.add_theme_constant_override("margin_top", 8)
		margen_tarjeta.add_theme_constant_override("margin_right", 12)
		margen_tarjeta.add_theme_constant_override("margin_bottom", 8)
		tarjeta.add_child(margen_tarjeta)

		var bloque := VBoxContainer.new()
		bloque.add_theme_constant_override("separation", 4)
		margen_tarjeta.add_child(bloque)

		var encabezado := Label.new()
		var indicador := "✓" if estado == "completada" else "○"
		var estado_texto := "COMPLETADA" if estado == "completada" else ("EN CURSO" if estado == "activa" else "NO INICIADA")
		encabezado.text = indicador + "  " + titulo_texto + "  ·  " + estado_texto
		encabezado.add_theme_color_override(
			"font_color",
			Color(0.82, 0.92, 0.68, 1.0) if estado == "completada" else Color(0.9, 0.79, 0.58, 1.0)
		)
		encabezado.add_theme_font_size_override("font_size", 13)
		bloque.add_child(encabezado)

		var descripcion := str(mision.get("descripcion", "")).strip_edges()
		if not descripcion.is_empty():
			var desc_label := Label.new()
			desc_label.text = "   " + descripcion
			desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc_label.add_theme_color_override("font_color", Color(0.70, 0.63, 0.51, 1.0))
			desc_label.add_theme_font_size_override("font_size", 10)
			bloque.add_child(desc_label)

		var objetivos_variant: Variant = estado_mision.get("objetivos", [])
		if objetivos_variant is Array:
			for objetivo_variant in objetivos_variant as Array:
				if not objetivo_variant is Dictionary:
					continue

				var objetivo := objetivo_variant as Dictionary
				var progreso := int(objetivo.get("progreso", 0))
				var requerido := maxi(1, int(objetivo.get("cantidad_requerida", 1)))
				var objetivo_completado := bool(objetivo.get("completado", false))
				var objetivo_indicador := "✓" if objetivo_completado else "•"
				var objetivo_texto := str(objetivo.get("descripcion", "Objetivo"))
				var linea := "   " + objetivo_indicador + " " + objetivo_texto
				linea += "  [" + str(progreso) + "/" + str(requerido) + "]"

				var objetivo_label := Label.new()
				objetivo_label.text = linea
				objetivo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				objetivo_label.add_theme_color_override(
					"font_color",
					Color(0.76, 0.88, 0.65, 1.0) if objetivo_completado else Color(0.78, 0.70, 0.57, 1.0)
				)
				objetivo_label.add_theme_font_size_override("font_size", 11)
				bloque.add_child(objetivo_label)

		# Las tarjetas heredan el mismo marco pixel-art que los paneles del menú.
		PIXEL_UI_THEME.apply(tarjeta)


func mostrar_panel_misiones() -> void:
	if mission_panel == null:
		return

	if _interaction_panel_open:
		cerrar_panel_interaccion()

	_actualizar_panel_misiones()
	mission_panel.visible = true
	_mission_panel_open = true
	get_viewport().set_input_as_handled()


func cerrar_panel_misiones() -> void:
	if mission_panel == null:
		return

	mission_panel.visible = false
	_mission_panel_open = false


func _toggle_panel_misiones() -> void:
	if _mission_panel_open:
		cerrar_panel_misiones()
	else:
		mostrar_panel_misiones()


func esta_mostrando_panel_misiones() -> bool:
	return _mission_panel_open


func _preparar_panel_interaccion() -> void:
	interaction_panel = INTERACTION_PANEL_SCENE.instantiate() as PanelContainer
	if interaction_panel == null:
		push_error("HUD: no se pudo instanciar hud_interaction_panel.tscn.")
		return

	interaction_panel.visible = false
	interaction_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	interaction_panel.z_index = 2000
	interaction_panel.set_anchors_preset(Control.PRESET_CENTER)
	interaction_panel.position = Vector2(-280.0, -190.0)
	interaction_panel.size = Vector2(560.0, 380.0)
	interaction_title = interaction_panel.get_node("Margin/Column/Title") as Label
	interaction_body = interaction_panel.get_node("Margin/Column/Body") as Label
	interaction_close = interaction_panel.get_node("Margin/Column/Close") as Button
	interaction_close.pressed.connect(cerrar_panel_interaccion)
	add_child(interaction_panel)
	PIXEL_UI_THEME.apply(interaction_panel)


func mostrar_panel_interaccion(datos: Dictionary) -> void:
	if interaction_panel == null:
		return

	var titulo: String = str(
		datos.get(
			"titulo",
			"Interacción"
		)
	)

	var accion: String = str(
		datos.get(
			"accion",
			""
		)
	)

	if not accion.is_empty():
		interaction_title.text = accion + " · " + titulo
	else:
		interaction_title.text = titulo

	var lineas: Array[String] = []

	var bioma: String = str(datos.get("bioma", "")).strip_edges()
	if not bioma.is_empty():
		lineas.append("Bioma: " + bioma)

	var ecosistema: String = str(datos.get("ecosistema", "")).strip_edges()
	if not ecosistema.is_empty():
		lineas.append("Ecosistema: " + ecosistema)

	var habitat: String = str(datos.get("habitat", "")).strip_edges()
	if not habitat.is_empty():
		lineas.append("Hábitat: " + habitat)

	var item_nombre: String = str(datos.get("item_nombre", "")).strip_edges()
	if not item_nombre.is_empty():
		lineas.append("Objeto relacionado: " + item_nombre)

	var descripcion: String = str(datos.get("descripcion", "")).strip_edges()
	if not descripcion.is_empty():
		lineas.append("")
		lineas.append(descripcion)

	if lineas.is_empty():
		lineas.append("No hay información adicional registrada.")

	interaction_body.text = "
".join(lineas)
	interaction_panel.visible = true
	_interaction_panel_open = true

	if interaction_close != null:
		interaction_close.grab_focus()


func cerrar_panel_interaccion() -> void:
	if interaction_panel == null:
		return

	interaction_panel.visible = false
	_interaction_panel_open = false

	if interaction_close != null:
		interaction_close.release_focus()


func esta_mostrando_panel_interaccion() -> bool:
	return _interaction_panel_open or _mission_panel_open


func _crear_huecos_manos() -> void:
	_left_hand_display = _crear_hueco_mano("LeftHandSlot", "Q")
	_right_hand_display = _crear_hueco_mano("RightHandSlot", "E")
	_actualizar_huecos_manos("", 0, {})


func _crear_hueco_mano(nombre: String, tecla: String) -> Button:
	var slot := HAND_SLOT_SCENE.instantiate() as Button
	if slot == null:
		push_error("HUD: no se pudo instanciar hud_hand_slot.tscn.")
		return null
	slot.name = nombre
	slot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	slot.anchor_left = 0.5
	slot.anchor_right = 0.5
	slot.anchor_top = 1.0
	slot.anchor_bottom = 1.0
	slot.offset_top = -48.0
	slot.offset_bottom = 0.0
	slot.offset_left = -134.0 if tecla == "Q" else 86.0
	slot.offset_right = -86.0 if tecla == "Q" else 134.0
	# Q/E conservan el marco de ranura; el tema aplica su estado base.
	PIXEL_UI_THEME.apply(slot)
	var estilo_slot := PIXEL_UI_THEME.slot_style(false)
	if estilo_slot != null:
		slot.add_theme_stylebox_override("disabled", estilo_slot)
	slot.tooltip_text = ""
	var etiqueta_tecla := slot.get_node_or_null("HandKey") as Label
	if etiqueta_tecla != null:
		etiqueta_tecla.text = tecla
	slot.pressed.connect(func() -> void:
		if _interaction_panel_open or _mission_panel_open or (is_instance_valid(_inventory_ref) and _inventory_ref.esta_abierto()):
			return
		var mano := "izquierda" if tecla == "Q" else "derecha"
		if _hand_selector_activo == mano:
			_hand_selector_activo = ""
			if is_instance_valid(_hand_selector):
				_hand_selector.visible = false
		else:
			_abrir_selector_mano(mano)
		_actualizar_estilo_huecos_manos()
	)
	add_child(slot)
	return slot



func _actualizar_estilo_huecos_manos() -> void:
	var estilo_normal := PIXEL_UI_THEME.slot_style(false)
	var estilo_activo := PIXEL_UI_THEME.slot_style(true)
	if estilo_normal == null:
		return
	for par in [
		{"slot": _left_hand_display, "mano": "izquierda"},
		{"slot": _right_hand_display, "mano": "derecha"}
	]:
		var slot: Button = par["slot"]
		if not is_instance_valid(slot):
			continue
		var activo := _hand_selector_activo == str(par["mano"])
		var estilo_actual := estilo_activo if activo and estilo_activo != null else estilo_normal
		var estilo_hover := estilo_activo if estilo_activo != null else estilo_normal
		slot.add_theme_stylebox_override("normal", estilo_actual)
		slot.add_theme_stylebox_override("hover", estilo_hover)
		slot.add_theme_stylebox_override("pressed", estilo_hover)
		slot.add_theme_stylebox_override("disabled", estilo_normal)

func _al_cambiar_inventario_manos() -> void:
	_actualizar_huecos_manos("", 0, {})


func _actualizar_huecos_manos(_mano: String, _slot_index: int, _datos: Dictionary) -> void:
	if not is_instance_valid(_inventory_ref):
		return
	_actualizar_hueco_mano(_left_hand_display, "izquierda")
	_actualizar_hueco_mano(_right_hand_display, "derecha")
	_actualizar_opciones_selector_mano()


func _actualizar_opciones_selector_mano() -> void:
	if _hand_selector_activo.is_empty() or not is_instance_valid(_hand_selector) or not is_instance_valid(_inventory_ref):
		return
	var mano := _hand_selector_activo
	for i in range(mini(6, _hand_selector_buttons.size())):
		var indice := i if mano == "izquierda" else 12 + i
		var datos := _inventory_ref.obtener_objeto(indice)
		var button := _hand_selector_buttons[i]
		button.text = "" if not datos.is_empty() else str(i + 1)
		button.icon = ItemIconResolver.obtener_icono(datos) if not datos.is_empty() else null
		button.tooltip_text = ""
		var indice_activo := _inventory_ref.obtener_indice_mano_activa(mano)
		var estilo_normal := PIXEL_UI_THEME.button_surface_style()
		var estilo_hover := PIXEL_UI_THEME.button_hover_style()
		var estilo_presionado := PIXEL_UI_THEME.button_pressed_style()
		var estilo_deshabilitado := PIXEL_UI_THEME.button_disabled_style()
		if estilo_normal == null:
			continue
		if estilo_hover == null:
			estilo_hover = estilo_normal
		if estilo_presionado == null:
			estilo_presionado = estilo_normal
		if estilo_deshabilitado == null:
			estilo_deshabilitado = estilo_normal
		button.add_theme_stylebox_override(
			"normal", estilo_presionado if indice == indice_activo else estilo_normal
		)
		button.add_theme_stylebox_override("hover", estilo_hover)
		button.add_theme_stylebox_override("pressed", estilo_presionado)
		button.add_theme_stylebox_override("disabled", estilo_deshabilitado)
	if _hand_item_hover_index >= 0:
		_mostrar_detalle_item_mano(_hand_item_hover_index)


func _mostrar_detalle_item_mano(indice: int) -> void:
	if not is_instance_valid(_hand_item_hover_label) or _hand_selector_activo.is_empty() or not is_instance_valid(_inventory_ref):
		return
	var indice_inventario := indice if _hand_selector_activo == "izquierda" else 12 + indice
	var datos: Dictionary = _inventory_ref.obtener_objeto(indice_inventario)
	if datos.is_empty():
		_ocultar_detalle_item_mano()
		return
	var nombre := str(datos.get("nombre", datos.get("name", "Objeto"))).strip_edges()
	if nombre.is_empty():
		nombre = "Objeto"
	var cantidad := maxi(0, int(datos.get("cantidad", 1)))
	_hand_item_hover_index = indice
	_hand_item_hover_label.text = "%s  ×%d" % [nombre, cantidad]
	_hand_item_hover_label.reset_size()
	_hand_item_hover_label.size = _hand_item_hover_label.get_combined_minimum_size()
	var boton := _hand_selector_buttons[indice]
	var boton_rect := boton.get_global_rect()
	var hud_rect := get_global_rect()
	var separacion := 10.0
	var x_global := boton_rect.end.x + separacion if _hand_selector_activo == "izquierda" else boton_rect.position.x - _hand_item_hover_label.size.x - separacion
	var y_global := boton_rect.position.y + (boton_rect.size.y - _hand_item_hover_label.size.y) * 0.5
	_hand_item_hover_label.position = Vector2(
		clampf(x_global - hud_rect.position.x, 4.0, maxf(4.0, size.x - _hand_item_hover_label.size.x - 4.0)),
		clampf(y_global - hud_rect.position.y, 4.0, maxf(4.0, size.y - _hand_item_hover_label.size.y - 4.0))
	)
	_hand_item_hover_label.show()
	_hand_item_hover_label.move_to_front()


func _ocultar_detalle_item_mano() -> void:
	_hand_item_hover_index = -1
	if is_instance_valid(_hand_item_hover_label):
		_hand_item_hover_label.hide()


func _actualizar_hueco_mano(slot: Button, mano: String) -> void:
	if not is_instance_valid(slot) or not is_instance_valid(_inventory_ref):
		return
	var datos: Dictionary = _inventory_ref.obtener_objeto_mano_activa(mano)
	slot.icon = ItemIconResolver.obtener_icono(datos) if not datos.is_empty() else null
	slot.text = "" if not datos.is_empty() else "—"
	slot.tooltip_text = ""


func _crear_selector_manos() -> void:
	_hand_selector = HAND_ITEM_SELECTOR_SCENE.instantiate() as PanelContainer
	if not is_instance_valid(_hand_selector):
		push_error("HUD: no se pudo instanciar hud_hand_item_selector.tscn.")
		return
	PIXEL_UI_THEME.apply(_hand_selector)
	# La columna no tiene panel propio; cada uno de sus seis botones
	# conserva las texturas button del tema activo.
	_hand_selector.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_hand_selector_grid = _hand_selector.get_node_or_null("Buttons") as VBoxContainer
	if _hand_selector_grid == null:
		push_error("HUD: falta Buttons en hud_hand_item_selector.tscn.")
		return
	_hand_selector_buttons.clear()
	for i in range(6):
		var button := _hand_selector_grid.get_node_or_null("Slot%d" % (i + 1)) as Button
		if button == null:
			push_error("HUD: falta Slot%d en el selector de manos." % (i + 1))
			continue
		# Los seis espacios mantienen proporción cuadrada para que el sprite tenga
		# suficiente superficie visible y no se comprima verticalmente.
		button.custom_minimum_size = Vector2(48.0, 48.0)
		button.size = Vector2(48.0, 48.0)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.expand_icon = true
		button.text = str(i + 1)
		button.pressed.connect(_al_pulsar_selector_mano.bind(i))
		button.mouse_entered.connect(_mostrar_detalle_item_mano.bind(i))
		button.mouse_exited.connect(_ocultar_detalle_item_mano)
		_hand_selector_buttons.append(button)
	add_child(_hand_selector)
	_hand_item_hover_label = Label.new()
	_hand_item_hover_label.name = "HandItemHoverDetails"
	_hand_item_hover_label.visible = false
	_hand_item_hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_item_hover_label.z_index = 120
	_hand_item_hover_label.add_theme_color_override("font_color", Color("#FFF3D6"))
	_hand_item_hover_label.add_theme_color_override("font_outline_color", Color("#302014"))
	_hand_item_hover_label.add_theme_constant_override("outline_size", 3)
	_hand_item_hover_label.add_theme_font_size_override("font_size", 12)
	_hand_item_hover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hand_item_hover_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_hand_item_hover_label)


func _abrir_selector_mano(mano: String) -> void:
	if not is_instance_valid(_inventory_ref) or mano not in ["izquierda", "derecha"]:
		return
	if not is_instance_valid(_hand_selector) or _hand_selector_buttons.size() != 6:
		return
	_hand_selector_activo = mano
	_actualizar_estilo_huecos_manos()
	_actualizar_opciones_selector_mano()
	var boton_mano := _left_hand_display if mano == "izquierda" else _right_hand_display
	if not is_instance_valid(boton_mano):
		_cerrar_selector_mano()
		return

	# Posición local respecto al HUD: justo encima del botón que abrió el selector.
	_hand_selector.size = Vector2(48, 0)
	_hand_selector.reset_size()
	_hand_selector.size = Vector2(48, _hand_selector.get_combined_minimum_size().y)
	var rect := boton_mano.get_global_rect()
	var hud_rect := get_global_rect()
	var x := rect.position.x + (rect.size.x - _hand_selector.size.x) * 0.5 - hud_rect.position.x
	var y := rect.position.y - _hand_selector.size.y - 6.0 - hud_rect.position.y
	_hand_selector.position = Vector2(
		clampf(x, 4.0, maxf(4.0, size.x - _hand_selector.size.x - 4.0)),
		clampf(y, 4.0, maxf(4.0, size.y - _hand_selector.size.y - 4.0))
	)
	_hand_selector.visible = true
	_hand_selector.move_to_front()


func _confirmar_selector_mano(posicion: Vector2) -> void:
	var mano := _hand_selector_activo
	if mano.is_empty() or not is_instance_valid(_inventory_ref):
		_cerrar_selector_mano()
		return
	for i in range(_hand_selector_buttons.size()):
		if _hand_selector_buttons[i].get_global_rect().has_point(posicion):
			_inventory_ref.seleccionar_slot_mano(mano, i)
			_cerrar_selector_mano()
			return
	_cerrar_selector_mano()


func _cerrar_selector_mano() -> void:
	_hand_selector_activo = ""
	_ocultar_detalle_item_mano()
	if is_instance_valid(_hand_selector):
		_hand_selector.hide()
	_actualizar_estilo_huecos_manos()


func esta_selector_mano_abierto() -> bool:
	return not _hand_selector_activo.is_empty() and is_instance_valid(_hand_selector) and _hand_selector.visible


func _al_pulsar_selector_mano(indice: int) -> void:
	if _hand_selector_activo.is_empty() or not is_instance_valid(_inventory_ref):
		_cerrar_selector_mano()
		return
	if indice < 0 or indice >= 6:
		return
	_inventory_ref.seleccionar_slot_mano(_hand_selector_activo, indice)
	_cerrar_selector_mano()


func _obtener_inventario_activo() -> Node:
	var inventario: Node = get_tree().get_first_node_in_group("inventory")
	if not is_instance_valid(inventario) or inventario.is_queued_for_deletion():
		return null
	return inventario


func accion_controles_moviles(accion: String) -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS and accion in ["toggle_garumi_selector", "garumi_slot_1", "garumi_slot_2", "garumi_slot_3"]:
		return
	match accion:
		"abrir_selector_q":
			_abrir_selector_mano("izquierda")
		"abrir_selector_e":
			_abrir_selector_mano("derecha")
		"toggle_inventory":
			var inventory_node := _obtener_inventario_activo()
			if is_instance_valid(inventory_node) and inventory_node.has_method("toggle"):
				inventory_node.call_deferred("toggle")
		"toggle_map":
			var map_inventory := _obtener_inventario_activo()
			if is_instance_valid(map_inventory) and map_inventory.has_method("toggle_mapa"):
				map_inventory.call("toggle_mapa")
		"toggle_missions":
			_toggle_panel_misiones()
		"toggle_garumi_selector":
			if _es_interfaz_movil():
				_alternar_menu_garumis_movil()
			elif _r_selector_abierto:
				_cerrar_selector_garumi()
			else:
				_abrir_selector_garumi()
		"garumi_slot_1":
			_usar_don_garumi(0)
		"garumi_slot_2":
			_usar_don_garumi(1)
		"garumi_slot_3":
			_usar_don_garumi(2)


func _input(event: InputEvent) -> void:
	if _modo_historia and event is InputEventKey:
		var tecla_historia := event as InputEventKey
		if tecla_historia.pressed and not tecla_historia.echo:
			var codigo_historia := tecla_historia.keycode if tecla_historia.keycode != KEY_NONE else tecla_historia.physical_keycode
			if codigo_historia in [KEY_M, KEY_G, KEY_T, KEY_F, KEY_F3, KEY_SLASH, KEY_KP_DIVIDE]:
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var hand_key := event as InputEventKey
		if DONES_TEMPORALMENTE_DESACTIVADOS and _hand_selector_activo.is_empty() and hand_key.pressed and not hand_key.echo:
			var codigo_dones := hand_key.physical_keycode if hand_key.physical_keycode != KEY_NONE else hand_key.keycode
			if codigo_dones in [KEY_1, KEY_2, KEY_3, KEY_R]:
				get_viewport().set_input_as_handled()
				return
		# Capturar Tab en _input para evitar que otro control consuma la entrada.
		if hand_key.pressed and not hand_key.echo and hand_key.keycode == KEY_M and not hand_key.shift_pressed and not hand_key.ctrl_pressed:
			var inventory_node := _obtener_inventario_activo()
			if is_instance_valid(inventory_node) and inventory_node.has_method("toggle_mapa"):
				inventory_node.call("toggle_mapa")
				get_viewport().set_input_as_handled()
				return
		if hand_key.pressed and not hand_key.echo and hand_key.keycode == KEY_TAB:
			var inventory_node := _obtener_inventario_activo()
			if is_instance_valid(inventory_node) and inventory_node.has_method("toggle"):
				inventory_node.call("toggle")
				get_viewport().set_input_as_handled()
				return
		# Mientras el selector de mano está abierto, 1–6 elige un objeto.
		var codigo_numerico := hand_key.physical_keycode if hand_key.physical_keycode != KEY_NONE else hand_key.keycode
		if codigo_numerico >= KEY_KP_1 and codigo_numerico <= KEY_KP_6:
			codigo_numerico = KEY_1 + (codigo_numerico - KEY_KP_1)
		if hand_key.pressed and not hand_key.echo and not _hand_selector_activo.is_empty() and codigo_numerico >= KEY_1 and codigo_numerico <= KEY_6:
			var indice_mano := codigo_numerico - KEY_1
			if is_instance_valid(_inventory_ref):
				_inventory_ref.seleccionar_slot_mano(_hand_selector_activo, indice_mano)
			_cerrar_selector_mano()
			get_viewport().set_input_as_handled()
			return
		if hand_key.keycode == KEY_Q or hand_key.keycode == KEY_E:
			if hand_key.pressed and not hand_key.echo:
				var mano_solicitada := "izquierda" if hand_key.keycode == KEY_Q else "derecha"
				# Permitir cerrar el selector, pero nunca abrir/cambiar una mano
				# detrás de un diálogo, pausa, consola u otro modal.
				if _hand_selector_activo == mano_solicitada:
					_cerrar_selector_mano()
				elif not GameplayInputGate.esta_entrada_bloqueada(get_tree()) and not _interaction_panel_open and not _mission_panel_open and (not is_instance_valid(_inventory_ref) or not _inventory_ref.esta_abierto()):
					_abrir_selector_mano(mano_solicitada)
				get_viewport().set_input_as_handled()
				return
		if hand_key.pressed and not hand_key.echo:
			if hand_key.keycode == KEY_F:
				_toggle_panel_misiones()
				get_viewport().set_input_as_handled()
				return

			if hand_key.keycode == KEY_ESCAPE and _mission_panel_open:
				cerrar_panel_misiones()
				get_viewport().set_input_as_handled()
				return

	if not _hand_selector_activo.is_empty() and event is InputEventMouseButton:
		var click_selector := event as InputEventMouseButton
		if click_selector.pressed and click_selector.button_index == MOUSE_BUTTON_LEFT:
			var dentro_de_opcion := false
			for boton_selector in _hand_selector_buttons:
				if boton_selector.get_global_rect().has_point(click_selector.position):
					dentro_de_opcion = true
					break
			if not dentro_de_opcion:
				_cerrar_selector_mano()
				get_viewport().set_input_as_handled()
				return

	if not _interaction_panel_open:
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return

		if key_event.keycode == KEY_ESCAPE:
			cerrar_panel_interaccion()
			get_viewport().set_input_as_handled()


func establecer_modo_historia(activo: bool) -> void:
	_modo_historia = activo
	# El selector de dones no forma parte del HUD de Historia.
	if is_instance_valid(_garumi_fuente_slot):
		_garumi_fuente_slot.visible = not activo and not _es_interfaz_movil()
	if is_instance_valid(_garumi_selector_panel):
		_garumi_selector_panel.visible = false if activo else _r_selector_abierto
	if is_instance_valid(_garumi_mobile_menu) and activo:
		_garumi_mobile_menu.hide()
	if activo:
		_r_hold_activo = false
		_r_hold_elapsed = 0.0
		_r_selector_abierto = false


func configurar_reloj_calendario(atmosfera: WorldAtmosphere) -> void:
	if is_instance_valid(_world_atmosphere_ref):
		if _world_atmosphere_ref.dia_cambiado.is_connected(_al_cambiar_dia_calendario):
			_world_atmosphere_ref.dia_cambiado.disconnect(_al_cambiar_dia_calendario)
		if _world_atmosphere_ref.estacion_cambiada.is_connected(_al_cambiar_dia_calendario):
			_world_atmosphere_ref.estacion_cambiada.disconnect(_al_cambiar_dia_calendario)
	_world_atmosphere_ref = atmosfera
	if is_instance_valid(_world_atmosphere_ref):
		if not _world_atmosphere_ref.dia_cambiado.is_connected(_al_cambiar_dia_calendario):
			_world_atmosphere_ref.dia_cambiado.connect(_al_cambiar_dia_calendario)
		if not _world_atmosphere_ref.estacion_cambiada.is_connected(_al_cambiar_dia_calendario):
			_world_atmosphere_ref.estacion_cambiada.connect(_al_cambiar_dia_calendario)
	_actualizar_reloj_calendario()


func _al_cambiar_dia_calendario(_dato = null, _anio: int = 0) -> void:
	_actualizar_reloj_calendario()


func _es_interfaz_movil() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


func _actualizar_layout_hud_movil() -> void:
	if not is_inside_tree():
		return
	_actualizar_layout_hud_superior()
	if not _es_interfaz_movil():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	# El botón R de escritorio se sustituye por el control Garumis táctil.
	if is_instance_valid(_garumi_fuente_slot):
		_garumi_fuente_slot.hide()

	# El desplegable táctil se abre debajo del único botón Garumis.
	if is_instance_valid(_garumi_mobile_menu):
		var menu_width := minf(224.0, viewport_size.x - 24.0)
		_garumi_mobile_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_garumi_mobile_menu.position = Vector2(maxf(12.0, viewport_size.x - menu_width - 12.0), 62.0)
		_garumi_mobile_menu.size = Vector2(menu_width, _garumi_mobile_menu.get_combined_minimum_size().y)
		_garumi_mobile_menu.custom_minimum_size.x = menu_width
	# El selector R tradicional se conserva para escritorio.
	if is_instance_valid(_garumi_selector_panel):
		var selector_size := Vector2(minf(164.0, viewport_size.x - 24.0), 58.0)
		_garumi_selector_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_garumi_selector_panel.position = Vector2(
			maxf(12.0, viewport_size.x - selector_size.x - 12.0),
			62.0
		)
		_garumi_selector_panel.size = selector_size
		_garumi_selector_panel.custom_minimum_size = selector_size

	_actualizar_layout_hud_superior()


func _actualizar_modo_lateral_saltus() -> void:
	var gestor := get_tree().get_first_node_in_group("zone_manager")
	var tipo_zona := str(gestor.call("obtener_tipo_actual")) if is_instance_valid(gestor) and gestor.has_method("obtener_tipo_actual") else ""
	var modo_lateral := tipo_zona == "expedicion:saltus"
	if modo_lateral == _saltus_hud_mode:
		return
	_saltus_hud_mode = modo_lateral
	if is_instance_valid(_clock_panel):
		_clock_panel.visible = not modo_lateral
	if is_instance_valid(_coin_button):
		_coin_button.visible = not modo_lateral
	if not modo_lateral:
		_actualizar_layout_hud_superior()
	aplicar_base_ui()


func _preparar_reloj_calendario() -> void:
	_clock_panel = CALENDAR_CLOCK_SCENE.instantiate() as PanelContainer
	if not is_instance_valid(_clock_panel):
		push_error("HUD: no se pudo instanciar hud_calendar_clock.tscn.")
		return
	_clock_panel.name = "WorldClock"
	_clock_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_clock_label = _clock_panel.get_node("CalendarText") as Label
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock_label.text = "--:--\nDía —"
	add_child(_clock_panel)
	PIXEL_UI_THEME.apply(_clock_panel)
	var fondo_reloj := PIXEL_UI_THEME.button_surface_style()
	if fondo_reloj != null:
		_clock_panel.add_theme_stylebox_override("panel", fondo_reloj)



func _preparar_boton_monedas() -> void:
	_coin_button = Button.new()
	_coin_button.name = "CoinBalance"
	_coin_button.custom_minimum_size = Vector2(40.0, 28.0)
	_coin_button.add_theme_font_size_override("font_size", 10)
	PIXEL_UI_THEME.apply(_coin_button)
	add_child(_coin_button)
	_actualizar_boton_monedas()


func _actualizar_boton_monedas() -> void:
	if not is_instance_valid(_coin_button):
		return
	var cantidad := str(GameState.obtener_dinero())
	_coin_button.text = cantidad
	var ancho := maxf(40.0, 20.0 + float(cantidad.length()) * 7.0)
	_coin_button.custom_minimum_size = Vector2(ancho, 28.0)
	_coin_button.size = Vector2(ancho, 28.0)
	_actualizar_layout_hud_superior()


func _al_cambiar_dinero(_cantidad: int) -> void:
	_actualizar_boton_monedas()


func _actualizar_reloj_calendario() -> void:
	if not is_instance_valid(_clock_label):
		return
	if not is_instance_valid(_world_atmosphere_ref):
		_clock_label.text = "--:--\nDía —"
		_ajustar_ancho_reloj()
		return
	var tiempo: Dictionary = _world_atmosphere_ref.obtener_tiempo()
	if not bool(tiempo.get("calendario_cargado", false)):
		_clock_label.text = "Cargando…\nDía —"
		_ajustar_ancho_reloj()
		return
	_clock_label.text = "%s\nDía %d" % [
		str(tiempo.get("hora", "--:--")),
		int(tiempo.get("dia_de_estacion", tiempo.get("dia", 0)))
	]
	_ajustar_ancho_reloj()


func _ajustar_ancho_reloj() -> void:
	if not is_instance_valid(_clock_panel) or not is_instance_valid(_clock_label):
		return
	var lineas := _clock_label.text.split("\n")
	var caracteres_maximos := 0
	for linea in lineas:
		caracteres_maximos = maxi(caracteres_maximos, linea.length())
	# El ancho sigue el texto más largo (hora o número de día), con márgenes
	# suficientes para conservar el marco y evitar que las cifras queden apretadas.
	var ancho := maxf(48.0, 20.0 + float(caracteres_maximos) * 7.0)
	_clock_panel.custom_minimum_size = Vector2(ancho, 48.0)
	_actualizar_layout_hud_superior()



func _actualizar_layout_hud_superior() -> void:
	if not is_inside_tree():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var movil := _es_interfaz_movil()
	var ancho_reloj := 48.0
	if is_instance_valid(_clock_panel):
		ancho_reloj = maxf(48.0, _clock_panel.custom_minimum_size.x)
		var clock_size := Vector2(ancho_reloj, 48.0)
		_clock_panel.position = Vector2((viewport_size.x - clock_size.x) * 0.5, 12.0) if movil else Vector2(viewport_size.x - clock_size.x - 16.0, 12.0)
		_clock_panel.size = clock_size
	if is_instance_valid(_coin_button):
		var ancho_monedas := maxf(40.0, _coin_button.custom_minimum_size.x)
		var alto_monedas := 28.0
		var x_reloj := (viewport_size.x - ancho_reloj) * 0.5 if movil else viewport_size.x - ancho_reloj - 16.0
		x_reloj += (ancho_reloj - ancho_monedas) * 0.5
		var y_reloj := 12.0 + 48.0 + 6.0
		_coin_button.position = Vector2(x_reloj, y_reloj)
		_coin_button.size = Vector2(ancho_monedas, alto_monedas)




func _preparar_menu_garumis_movil() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	_garumi_mobile_menu = PanelContainer.new()
	_garumi_mobile_menu.name = "MobileGarumiMenu"
	_garumi_mobile_menu.visible = false
	_garumi_mobile_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_garumi_mobile_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	PIXEL_UI_THEME.apply(_garumi_mobile_menu, false)
	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override("separation", 6)
	_garumi_mobile_menu.add_child(contenido)
	var titulo_habilidades := Label.new()
	titulo_habilidades.text = "Habilidades"
	titulo_habilidades.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contenido.add_child(titulo_habilidades)
	var fila_habilidades := HBoxContainer.new()
	fila_habilidades.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_habilidades.add_theme_constant_override("separation", 6)
	contenido.add_child(fila_habilidades)
	for i in range(3):
		var boton := Button.new()
		boton.text = "Don %d" % (i + 1)
		boton.custom_minimum_size = Vector2(60.0, 40.0)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PIXEL_UI_THEME.apply(boton)
		boton.pressed.connect(_usar_don_desde_menu_movil.bind(i))
		fila_habilidades.add_child(boton)
	var titulo_garumis_vinculados := Label.new()
	titulo_garumis_vinculados.text = "Garumis vinculados"
	titulo_garumis_vinculados.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contenido.add_child(titulo_garumis_vinculados)
	_garumi_mobile_companions = HBoxContainer.new()
	_garumi_mobile_companions.alignment = BoxContainer.ALIGNMENT_CENTER
	_garumi_mobile_companions.add_theme_constant_override("separation", 6)
	contenido.add_child(_garumi_mobile_companions)
	add_child(_garumi_mobile_menu)
	_actualizar_menu_garumis_movil()
	_actualizar_layout_hud_movil()


func _alternar_menu_garumis_movil() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	if not is_instance_valid(_garumi_mobile_menu) or _modo_historia:
		return
	if _garumi_mobile_menu.visible:
		_garumi_mobile_menu.hide()
	else:
		_actualizar_menu_garumis_movil()
		_garumi_mobile_menu.show()
		_garumi_mobile_menu.move_to_front()


func _actualizar_menu_garumis_movil() -> void:
	if not is_instance_valid(_garumi_mobile_companions):
		return
	for hijo in _garumi_mobile_companions.get_children():
		hijo.queue_free()
	var cantidad := 0
	for i in range(_garumis_vinculados_nodos.size()):
		var garumi := _garumis_vinculados_nodos[i]
		if not is_instance_valid(garumi):
			continue
		cantidad += 1
		var boton := Button.new()
		boton.name = "Garumi%d" % (i + 1)
		boton.custom_minimum_size = Vector2(48.0, 44.0)
		boton.tooltip_text = ""
		var textura := _buscar_textura_garumi(garumi)
		if textura != null:
			boton.icon = textura
			boton.expand_icon = true
		else:
			boton.text = str(i + 1)
		PIXEL_UI_THEME.apply(boton)
		boton.pressed.connect(_seleccionar_fuente_desde_menu_movil.bind(garumi))
		_garumi_mobile_companions.add_child(boton)
	if cantidad == 0:
		var vacio := Label.new()
		vacio.text = "Sin Garumis vinculados"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_garumi_mobile_companions.add_child(vacio)


func _usar_don_desde_menu_movil(indice: int) -> void:
	_usar_don_garumi(indice)
	if is_instance_valid(_garumi_mobile_menu):
		_garumi_mobile_menu.hide()


func _seleccionar_fuente_desde_menu_movil(garumi: Node) -> void:
	_seleccionar_fuente_garumi(garumi)
	if is_instance_valid(_garumi_mobile_menu):
		_garumi_mobile_menu.hide()


func _preparar_panel_garumis_vinculados() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	# Un único botón cuadrado, reutilizando exactamente la escena visual de Q/E.
	_garumi_fuente_slot = HAND_SLOT_SCENE.instantiate() as Button
	if not is_instance_valid(_garumi_fuente_slot):
		push_error("HUD: no se pudo crear el selector de fuente Garumi.")
		return
	_garumi_fuente_slot.name = "GarumiAbilitySourceSlot"
	# El acceso a la fuente Garumi permanece fijo en la esquina superior izquierda.
	_garumi_fuente_slot.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_garumi_fuente_slot.anchor_left = 0.0
	_garumi_fuente_slot.anchor_right = 0.0
	_garumi_fuente_slot.anchor_top = 0.0
	_garumi_fuente_slot.anchor_bottom = 0.0
	_garumi_fuente_slot.offset_left = 16.0
	_garumi_fuente_slot.offset_top = 16.0
	_garumi_fuente_slot.offset_right = 64.0
	_garumi_fuente_slot.offset_bottom = 64.0
	PIXEL_UI_THEME.apply(_garumi_fuente_slot)
	_garumi_fuente_slot.tooltip_text = ""
	var etiqueta := _garumi_fuente_slot.get_node_or_null("HandKey") as Label
	if is_instance_valid(etiqueta):
		etiqueta.text = "R"
	_garumi_fuente_slot.pressed.connect(_asegurar_fuente_garumi)
	_garumi_fuente_slot.visible = not _es_interfaz_movil()
	add_child(_garumi_fuente_slot)

	_garumi_selector_panel = PanelContainer.new()
	_garumi_selector_panel.name = "GarumiCompanionSelector"
	_garumi_selector_panel.visible = false
	# El selector se despliega junto al slot R, sin moverlo ni mostrar slots permanentes.
	_garumi_selector_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_garumi_selector_panel.anchor_left = 0.0
	_garumi_selector_panel.anchor_right = 0.0
	_garumi_selector_panel.anchor_top = 0.0
	_garumi_selector_panel.anchor_bottom = 0.0
	_garumi_selector_panel.offset_left = 16.0
	_garumi_selector_panel.offset_right = 166.0
	_garumi_selector_panel.offset_top = 72.0
	_garumi_selector_panel.offset_bottom = 126.0
	PIXEL_UI_THEME.apply(_garumi_selector_panel, false)
	_garumi_selector_lista = HBoxContainer.new()
	_garumi_selector_lista.alignment = BoxContainer.ALIGNMENT_CENTER
	_garumi_selector_lista.add_theme_constant_override("separation", 5)
	_garumi_selector_panel.add_child(_garumi_selector_lista)
	add_child(_garumi_selector_panel)
	_actualizar_layout_hud_movil()


func mostrar_resultado_vinculo(garumi: Node, exito: bool, tipo: String = "") -> void:
	if not is_instance_valid(discovery_notice):
		return
	var nombre := "Garumi"
	if is_instance_valid(garumi):
		nombre = str(garumi.get("criatura_nombre"))
		if nombre.strip_edges().is_empty() or nombre == "<null>":
			nombre = garumi.name
	if exito:
		var detalle := "vínculo establecido"
		if tipo == "forzado":
			detalle = "vínculo establecido tras el enfrentamiento"
		discovery_notice.text = nombre + ": " + detalle
		_agregar_garumi_vinculado(garumi, nombre)
	else:
		discovery_notice.text = nombre + " rechazó la propuesta de vínculo."
	discovery_notice.visible = true
	_discovery_notice_timer = 3.8


func registrar_garumi_restaurado(garumi: Node) -> void:
	if not is_instance_valid(garumi):
		return
	var nombre := str(garumi.get("criatura_nombre"))
	if nombre.strip_edges().is_empty() or nombre == "<null>":
		nombre = garumi.name
	_agregar_garumi_vinculado(garumi, nombre)


func _agregar_garumi_vinculado(garumi: Node, _nombre: String) -> void:
	if not is_instance_valid(garumi):
		return
	var id := str(garumi.get_instance_id())
	if _garumis_vinculados_ids.has(id):
		_actualizar_selector_garumi()
		return
	if _garumis_vinculados_nodos.size() >= 3:
		return
	_garumis_vinculados_ids[id] = true
	_garumis_vinculados_nodos.append(garumi)
	if not is_instance_valid(_garumi_fuente_actual):
		_establecer_fuente_garumi(garumi)
	_actualizar_selector_garumi()
	_actualizar_menu_garumis_movil()


func _procesar_hold_selector_garumi(delta: float) -> void:
	if not _r_hold_activo or _r_selector_abierto:
		return
	_r_hold_elapsed += delta
	if _r_hold_elapsed >= R_HOLD_DELAY:
		_abrir_selector_garumi()


func _abrir_selector_garumi() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	if not is_instance_valid(_garumi_selector_panel):
		return
	_r_selector_abierto = true
	for hijo in _garumi_selector_lista.get_children():
		hijo.queue_free()
	for i in range(_garumis_vinculados_nodos.size()):
		var garumi := _garumis_vinculados_nodos[i]
		if not is_instance_valid(garumi):
			continue
		var boton := HAND_SLOT_SCENE.instantiate() as Button
		if boton == null:
			continue
		boton.name = "ElegirGarumi%d" % (i + 1)
		boton.custom_minimum_size = Vector2(42, 42)
		boton.text = ""
		boton.tooltip_text = ""
		var tecla := boton.get_node_or_null("HandKey") as Label
		if is_instance_valid(tecla):
			tecla.text = str(i + 1)
		var textura := _buscar_textura_garumi(garumi)
		if textura != null:
			boton.icon = textura
		boton.pressed.connect(_seleccionar_fuente_garumi.bind(garumi))
		_garumi_selector_lista.add_child(boton)
	_garumi_selector_panel.visible = not _garumis_vinculados_nodos.is_empty()
	_garumi_selector_panel.move_to_front()


func _cerrar_selector_garumi() -> void:
	_r_selector_abierto = false
	if is_instance_valid(_garumi_selector_panel):
		_garumi_selector_panel.visible = false


func _seleccionar_fuente_garumi(garumi: Node) -> void:
	if not is_instance_valid(garumi):
		return
	_establecer_fuente_garumi(garumi)
	_cerrar_selector_garumi()


func _establecer_fuente_garumi(garumi: Node) -> void:
	# Seleccionar un Garumi solo cambia la fuente de dones; nunca lo invoca.
	if not is_instance_valid(garumi) or not _garumis_vinculados_nodos.has(garumi):
		return
	_garumi_fuente_actual = garumi
	_actualizar_selector_garumi()


func _asegurar_fuente_garumi() -> void:
	# R ya no invoca/guarda seres. El selector se abre manteniendo la tecla.
	if not is_instance_valid(_garumi_fuente_actual) and not _garumis_vinculados_nodos.is_empty():
		_establecer_fuente_garumi(_garumis_vinculados_nodos[0])


func _actualizar_selector_garumi() -> void:
	if not is_instance_valid(_garumi_fuente_slot):
		return
	var retrato := _buscar_textura_garumi(_garumi_fuente_actual) if is_instance_valid(_garumi_fuente_actual) else null
	_garumi_fuente_slot.icon = retrato
	_garumi_fuente_slot.text = "" if retrato != null else "—"
	if is_instance_valid(_garumi_fuente_actual):
		_garumi_fuente_slot.tooltip_text = ""
	else:
		_garumi_fuente_slot.tooltip_text = ""


func _buscar_textura_garumi(nodo: Node) -> Texture2D:
	if not is_instance_valid(nodo):
		return null
	if nodo is Sprite2D and (nodo as Sprite2D).texture != null:
		return (nodo as Sprite2D).texture
	if nodo is AnimatedSprite2D:
		var animado := nodo as AnimatedSprite2D
		if animado.sprite_frames != null and animado.sprite_frames.has_animation(animado.animation):
			var fotograma := animado.sprite_frames.get_frame_texture(animado.animation, animado.frame)
			if fotograma != null:
				return fotograma
	if nodo is TextureRect and (nodo as TextureRect).texture != null:
		return (nodo as TextureRect).texture
	for hijo in nodo.get_children():
		var textura := _buscar_textura_garumi(hijo)
		if textura != null:
			return textura
	return null

func _procesar_tecla_garumis(evento: InputEventKey) -> bool:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return false
	# 1, 2 y 3 activan dones de la fuente Garumi seleccionada.
	for nodo_inventario in get_tree().get_nodes_in_group("inventory"):
		if nodo_inventario is CanvasItem and (nodo_inventario as CanvasItem).visible:
			return false
	for modal in get_tree().get_nodes_in_group("modal_ui"):
		if is_instance_valid(modal) and modal.is_inside_tree() and not modal.is_queued_for_deletion():
			return false
	var codigo := evento.keycode
	if codigo >= KEY_KP_1 and codigo <= KEY_KP_3:
		codigo = KEY_1 + (codigo - KEY_KP_1)
	if codigo < KEY_1 or codigo > KEY_3:
		return false
	var indice := codigo - KEY_1
	# Con el selector abierto, 1–3 cambian la fuente Garumi; fuera de él usan dones.
	if _r_selector_abierto:
		if indice < _garumis_vinculados_nodos.size():
			_seleccionar_fuente_garumi(_garumis_vinculados_nodos[indice])
		return true
	_usar_don_garumi(indice)
	return true


func _usar_don_garumi(indice: int) -> void:
	if not is_instance_valid(_garumi_fuente_actual):
		return
	if _garumi_fuente_actual.has_method("usar_don_por_slot"):
		_garumi_fuente_actual.call("usar_don_por_slot", indice)
	elif is_instance_valid(discovery_notice):
		discovery_notice.text = "Los dones de este Garumi aún no están disponibles."
		discovery_notice.visible = true
		_discovery_notice_timer = 2.0


func _pedir_ruptura_vinculo(garumi: Node) -> void:
	if not is_instance_valid(garumi) or not garumi.has_method("romper_vinculo"):
		return
	if is_instance_valid(_dialogo_ruptura_vinculo):
		_dialogo_ruptura_vinculo.queue_free()
	_dialogo_ruptura_vinculo = ConfirmationDialog.new()
	_dialogo_ruptura_vinculo.title = "Romper vínculo"
	_dialogo_ruptura_vinculo.dialog_text = "¿Quieres romper el vínculo con %s? El Garumi quedará libre y terminará la relación." % str(garumi.get("criatura_nombre"))
	_dialogo_ruptura_vinculo.ok_button_text = "Romper vínculo"
	_dialogo_ruptura_vinculo.cancel_button_text = "Conservar vínculo"
	add_child(_dialogo_ruptura_vinculo)
	_dialogo_ruptura_vinculo.confirmed.connect(_confirmar_ruptura_vinculo.bind(garumi))
	_dialogo_ruptura_vinculo.canceled.connect(_al_cancelar_dialogo_ruptura)
	for control in _dialogo_ruptura_vinculo.find_children("*", "Control", true, false):
		PIXEL_UI_THEME.apply(control as Control)
	_dialogo_ruptura_vinculo.popup_centered()


func _confirmar_ruptura_vinculo(garumi: Node) -> void:
	if is_instance_valid(garumi) and garumi.has_method("romper_vinculo"):
		garumi.call("romper_vinculo")
	if is_instance_valid(_dialogo_ruptura_vinculo):
		_dialogo_ruptura_vinculo.queue_free()
	_dialogo_ruptura_vinculo = null


func _al_cancelar_dialogo_ruptura() -> void:
	if is_instance_valid(_dialogo_ruptura_vinculo):
		_dialogo_ruptura_vinculo.queue_free()
	_dialogo_ruptura_vinculo = null


func eliminar_garumi_vinculado(garumi: Node) -> void:
	if not is_instance_valid(garumi):
		return
	var id := str(garumi.get_instance_id())
	_garumis_vinculados_ids.erase(id)
	_garumis_vinculados_nodos.erase(garumi)
	if _garumi_fuente_actual == garumi:
		_garumi_fuente_actual = null
		if not _garumis_vinculados_nodos.is_empty():
			_establecer_fuente_garumi(_garumis_vinculados_nodos[0])
	_actualizar_selector_garumi()
	_actualizar_menu_garumis_movil()


func actualizar_estado_garumi(garumi: Node, _guardado: bool) -> void:
	if garumi == _garumi_fuente_actual:
		_actualizar_selector_garumi()
