extends Control
class_name PauseMenu

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const START_MENU_PATH := "res://scenes/ui/menus/start_menu.tscn"
const SETTINGS_SCENE = preload("res://scenes/ui/menus/settings_panel.tscn")

@onready var mundo_button: Button = $Panel/Margin/Column/MundoButton
@onready var configuracion_button: Button = $Panel/Margin/Column/ConfiguracionButton
@onready var menu_button: Button = $Panel/Margin/Column/MenuButton

var abierto: bool = false
var _cerrando: bool = false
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

	var boton_cerrar := $Panel/Margin/Column/HeaderRow/CloseButton as Button
	MENU_LAYOUT.configurar_boton_cerrar(boton_cerrar, Callable(self, "_cerrar"))
	configuracion_button.pressed.connect(_abrir_configuracion)
	menu_button.pressed.connect(_volver_al_menu)

	# No mostrar acciones todavía no implementadas.
	mundo_button.visible = false
	configuracion_button.disabled = false
	PIXEL_UI_THEME.apply(self)
	MENU_LAYOUT.vigilar_panel_centrado($Panel, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)
	get_viewport().size_changed.connect(_adaptar_panel_a_pantalla)
	_adaptar_panel_a_pantalla()


func _input(event: InputEvent) -> void:
	# Usar la acción configurada evita depender de que ESC llegue a
	# _unhandled_input: los controles enfocados pueden consumir ui_cancel antes.
	if not event.is_action_pressed("pause"):
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return

	if _settings_panel != null and is_instance_valid(_settings_panel):
		_cerrar_configuracion()
		get_viewport().set_input_as_handled()
		return

	# Las interfaces modales abiertas conservan prioridad sobre la pausa.
	for interfaz in get_tree().get_nodes_in_group("modal_ui"):
		if is_instance_valid(interfaz) and interfaz.is_inside_tree() and not interfaz.is_queued_for_deletion():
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

	_cerrando = false
	abierto = true
	_cerrar_menus_contextuales_garumi()
	MENU_MOTION.mostrar($Panel, $Overlay)
	get_tree().paused = true
	configuracion_button.grab_focus()


func _cerrar() -> void:
	if not abierto or _cerrando:
		return

	abierto = false
	_cerrando = true
	# La pausa se mantiene durante el fade para que el gameplay no reciba
	# entradas detrás del panel todavía visible.
	MENU_MOTION.ocultar($Panel, $Overlay, null, Callable(self, "_finalizar_cierre"))


func _finalizar_cierre() -> void:
	_cerrando = false
	if not abierto and (_settings_panel == null or not is_instance_valid(_settings_panel)):
		get_tree().paused = false


func _abrir_configuracion() -> void:
	if _cerrando or not abierto:
		return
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


func _adaptar_panel_a_pantalla() -> void:
	if not is_instance_valid($Panel):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var ancho := minf(MENU_LAYOUT.ANCHO_MODAL_MENU, viewport_size.x - MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD * 2.0)
	var alto := minf(MENU_LAYOUT.ALTO_MODAL_PAUSA, viewport_size.y - MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD * 2.0)
	$Panel.offset_left = -ancho * 0.5
	$Panel.offset_right = ancho * 0.5
	$Panel.offset_top = -alto * 0.5
	$Panel.offset_bottom = alto * 0.5
	var margen := MENU_LAYOUT.MARGEN_MODAL_COMPACTO_HORIZONTAL if viewport_size.x < 600.0 else MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_HORIZONTAL
	$Panel/Margin.add_theme_constant_override("margin_left", margen)
	$Panel/Margin.add_theme_constant_override("margin_right", margen)
	$Panel/Margin.add_theme_constant_override("margin_top", MENU_LAYOUT.MARGEN_MODAL_COMPACTO_VERTICAL if viewport_size.y < 500.0 else MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_VERTICAL)
	$Panel/Margin.add_theme_constant_override("margin_bottom", MENU_LAYOUT.MARGEN_MODAL_COMPACTO_VERTICAL if viewport_size.y < 500.0 else MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_VERTICAL)
	MENU_LAYOUT.vigilar_panel_centrado($Panel, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)
