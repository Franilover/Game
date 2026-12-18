extends Control
## Menú de viaje entre zonas. Las escenas siguen siendo responsabilidad de ZoneManager.

signal destino_solicitado(clave: String)

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const COLOR_TEXTO := Color(0.91, 0.86, 0.75, 1.0)
const COLOR_SECUNDARIO := Color(0.68, 0.61, 0.51, 1.0)

var _abierto: bool = false
var _supabase_client: GarliaSupabaseClient
var _game_state: GameStateService
var _tipo_zona_actual: String = ""
@onready var _panel: PanelContainer = $Centro/PanelReinos
@onready var _boton_cerrar: Button = $Centro/PanelReinos/Margen/Contenido/Cabecera/CloseButton
@onready var _lista: VBoxContainer = $Centro/PanelReinos/Margen/Contenido/DestinosScroll/Destinos


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	PIXEL_UI_THEME.apply(self)
	MENU_LAYOUT.aplicar_superficie(_panel, "floating")
	MENU_LAYOUT.configurar_boton_cerrar(_boton_cerrar, Callable(self, "cerrar"))
	MENU_LAYOUT.vigilar_panel_centrado(_panel, 16.0)


func esta_abierto() -> bool:
	return _abierto


func alternar(cliente: GarliaSupabaseClient, estado: GameStateService, tipo_zona: String) -> void:
	if _abierto:
		cerrar()
		return
	_supabase_client = cliente
	_game_state = estado
	_tipo_zona_actual = tipo_zona
	_reconstruir_destinos()
	_abierto = true
	visible = true
	MENU_MOTION.mostrar(_panel, $Velo)
	_notificar_estado_viaje_a_hogar(true)
	if not is_in_group("modal_ui"):
		add_to_group("modal_ui")
	_panel.grab_focus()


func cerrar() -> void:
	if not _abierto:
		return
	_abierto = false
	_notificar_estado_viaje_a_hogar(false)
	# El router debe seguir bloqueando el gameplay hasta ocultar el panel.
	MENU_MOTION.ocultar(_panel, $Velo, self, Callable(self, "_finalizar_cierre"))


func _finalizar_cierre() -> void:
	if is_in_group("modal_ui"):
		remove_from_group("modal_ui")


func _notificar_estado_viaje_a_hogar(abierto: bool) -> void:
	for hogar in get_tree().get_nodes_in_group("hogar_zone"):
		if is_instance_valid(hogar) and hogar.has_method("establecer_menu_viaje_abierto"):
			hogar.call("establecer_menu_viaje_abierto", abierto)




func _reconstruir_destinos() -> void:
	for hijo in _lista.get_children():
		hijo.queue_free()

	# Los viajes entre reinos se gestionan exclusivamente desde el Registro de la Puerta.
	_agregar_destino("mundo_abierto", "Mundo Abierto", "EXPLORACIÓN", _tipo_zona_actual == "mundo_abierto")
	# Hogar usa una escena y un guardado local; no se ofrece dentro del mundo
	# global multijugador para evitar mezclar parcelas entre jugadores.
	if not GarliaMultiplayer.es_servidor_dedicado() and not GarliaWorldNetwork.es_cliente_en_mundo_global():
		_agregar_destino("hogar", "Hogar", "PROPIEDAD PRIVADA", _tipo_zona_actual == "hogar")


func _agregar_destino(clave: String, nombre: String, categoria: String, actual: bool) -> void:
	var boton := Button.new()
	boton.text = nombre
	boton.custom_minimum_size = Vector2(0.0, 42.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clave_normalizada := clave.strip_edges().to_lower()
	var requiere_pasaje := categoria == "REINO" and clave_normalizada != "torres" and not KINGDOM_TRAVEL_PASS_SERVICE.puede_viajar(clave_normalizada)
	boton.disabled = actual or requiere_pasaje
	boton.focus_mode = Control.FOCUS_ALL
	boton.tooltip_text = ""
	_estilizar_boton(boton, actual)
	boton.pressed.connect(_seleccionar_destino.bind(clave))
	_lista.add_child(boton)


func _seleccionar_destino(clave: String) -> void:
	cerrar()
	destino_solicitado.emit(clave)


func _estilizar_boton(boton: Button, seleccionado: bool) -> void:
	PIXEL_UI_THEME.apply(boton)
	boton.add_theme_color_override("font_color", COLOR_TEXTO)
	boton.add_theme_color_override("font_hover_color", Color(1.0, 0.91, 0.73, 1.0))
	boton.add_theme_color_override("font_disabled_color", COLOR_SECUNDARIO)
	boton.add_theme_font_size_override("font_size", 13)




func _input(event: InputEvent) -> void:
	if not _abierto:
		return
	if event is InputEventKey:
		var tecla := event as InputEventKey
		if tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE:
			cerrar()
			get_viewport().set_input_as_handled()
