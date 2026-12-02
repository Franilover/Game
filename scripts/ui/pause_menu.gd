extends Control
class_name PauseMenu

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const START_MENU_PATH := "res://scenes/ui/start_menu.tscn"
const SETTINGS_SCENE = preload("res://scenes/ui/settings_panel.tscn")

@onready var volver_button: Button = $Panel/Margin/Column/VolverButton
@onready var mundo_button: Button = $Panel/Margin/Column/MundoButton
@onready var configuracion_button: Button = $Panel/Margin/Column/ConfiguracionButton
@onready var menu_button: Button = $Panel/Margin/Column/MenuButton

var abierto: bool = false
var _inventory: Node = null
var _settings_panel: SettingsPanel = null
var _modo_historia: bool = false
var _salida_en_curso: bool = false


func configurar(inventario: Node) -> void:
	_inventory = inventario


func establecer_modo_historia(activo: bool) -> void:
	_modo_historia = activo
	if is_instance_valid(mundo_button):
		mundo_button.visible = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	$Overlay.visible = false
	$Panel.visible = false

	volver_button.pressed.connect(_volver)
	configuracion_button.pressed.connect(_abrir_configuracion)
	menu_button.pressed.connect(_volver_al_menu)

	# No mostrar acciones todavía no implementadas.
	mundo_button.visible = false
	configuracion_button.disabled = false
	PIXEL_UI_THEME.apply(self)
	MENU_LAYOUT.vigilar_panel_centrado($Panel, 16.0)


func _unhandled_input(event: InputEvent) -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			_cerrar_configuracion()
			get_viewport().set_input_as_handled()
		return

	if event is not InputEventKey:
		return

	var key_event := event as InputEventKey

	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode != KEY_ESCAPE:
		return

	# El inventario conserva prioridad sobre la pausa.
	var inventario := _inventory

	if not abierto and inventario != null:
		if inventario is Control and (inventario as Control).visible:
			return

	_alternar()
	get_viewport().set_input_as_handled()


func _alternar() -> void:
	if abierto:
		_cerrar()
	else:
		_abrir()


func _abrir() -> void:
	if abierto:
		return

	abierto = true
	_cerrar_menus_contextuales_garumi()
	MENU_MOTION.mostrar($Panel, $Overlay)
	get_tree().paused = true
	volver_button.grab_focus()


func _cerrar() -> void:
	if not abierto:
		return

	abierto = false
	MENU_MOTION.ocultar($Panel, $Overlay)
	get_tree().paused = false


func _abrir_configuracion() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		return

	MENU_MOTION.ocultar($Panel, $Overlay)
	_settings_panel = SETTINGS_SCENE.instantiate() as SettingsPanel
	if _settings_panel == null:
		push_error("PauseMenu: no se pudo crear el panel de configuración.")
		MENU_MOTION.mostrar($Panel, $Overlay)
		return

	_settings_panel.closed.connect(_cerrar_configuracion)
	add_child(_settings_panel)
	_settings_panel.z_index = 5000


func _cerrar_menus_contextuales_garumi() -> void:
	# Los menús contextuales de Garumi viven en CanvasLayers globales
	# y pueden quedar por encima del menú de pausa (y Configuración).
	for garumi in get_tree().get_nodes_in_group("garumi_instances"):
		if is_instance_valid(garumi) and garumi.has_method("cerrar_menu_contextual"):
			garumi.call("cerrar_menu_contextual")


func _cerrar_configuracion() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.queue_free()
	_settings_panel = null
	if abierto:
		MENU_MOTION.mostrar($Panel, $Overlay)


func _volver() -> void:
	_cerrar()


func _volver_al_menu() -> void:
	if _salida_en_curso:
		return
	_salida_en_curso = true

	# Intentar confirmar el progreso antes de desmontar el runtime. Un fallo
	# de escritura no debe dejar al jugador atrapado dentro del menú de pausa.
	var guardado := GameState.guardar_progreso_actual("salir al menú principal")
	if not guardado:
		push_error(
			"PauseMenu: el guardado falló, pero se permitirá volver al menú. "
			+ "Revisar el motivo informado por GameState."
		)

	abierto = false
	MENU_MOTION.ocultar($Panel, $Overlay)
	get_tree().paused = false

	# Todos los cambios de escena pasan por el gestor central para evitar
	# competir con una transición que ya esté en curso.
	SceneManager.go_to(START_MENU_PATH)
