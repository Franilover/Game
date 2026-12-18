extends Control

class_name DeathMenu

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const START_MENU_PATH := "res://scenes/ui/menus/start_menu.tscn"

@onready var overlay: ColorRect = $Overlay
@onready var panel: PanelContainer = $Panel
@onready var reaparecer_button: Button = $Panel/Margin/Column/ReaparecerButton
@onready var menu_button: Button = $Panel/Margin/Column/MenuButton

var _player: Node = null
var _inventory: Node = null
var _abierto: bool = false
var _esperando: bool = false


func _ready() -> void:
	add_to_group("death_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	# El menú permanece en la escena, pero cerrado no debe bloquear
	# ningún click del juego ni de otras interfaces.
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	visible = true
	overlay.visible = false
	panel.visible = false

	reaparecer_button.pressed.connect(_reaparecer)
	menu_button.pressed.connect(_volver_al_menu)
	PIXEL_UI_THEME.apply(self)
	MENU_LAYOUT.vigilar_panel_centrado(panel, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)
	get_viewport().size_changed.connect(_adaptar_panel_a_pantalla)
	_adaptar_panel_a_pantalla()



func _adaptar_panel_a_pantalla() -> void:
	if not is_instance_valid(panel):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var ancho := minf(MENU_LAYOUT.ANCHO_MODAL_MENU, viewport_size.x - MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD * 2.0)
	var alto := minf(MENU_LAYOUT.ALTO_MODAL_MUERTE, viewport_size.y - MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD * 2.0)
	panel.offset_left = -ancho * 0.5
	panel.offset_right = ancho * 0.5
	panel.offset_top = -alto * 0.5
	panel.offset_bottom = alto * 0.5
	var margen_horizontal := MENU_LAYOUT.MARGEN_MODAL_COMPACTO_HORIZONTAL if viewport_size.x < 600.0 else MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_HORIZONTAL
	var margen_vertical := MENU_LAYOUT.MARGEN_MODAL_COMPACTO_VERTICAL if viewport_size.y < 500.0 else MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_VERTICAL
	$Panel/Margin.add_theme_constant_override("margin_left", margen_horizontal)
	$Panel/Margin.add_theme_constant_override("margin_right", margen_horizontal)
	$Panel/Margin.add_theme_constant_override("margin_top", margen_vertical)
	$Panel/Margin.add_theme_constant_override("margin_bottom", margen_vertical)
	MENU_LAYOUT.vigilar_panel_centrado(panel, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)


func configurar(jugador: Node, inventario: Node) -> void:
	_player = jugador
	_inventory = inventario
	if _player != null and is_instance_valid(_player) and _player.has_signal("died"):
		if not _player.died.is_connected(_al_morir):
			_player.died.connect(_al_morir)


func _al_morir() -> void:
	if _abierto or _esperando:
		return

	var inventario := _inventory

	if inventario != null and is_instance_valid(inventario):
		if inventario.has_method("cerrar"):
			inventario.call("cerrar")

	_esperando = true

	# Dejamos terminar la animación de muerte antes de detener el mundo.
	await get_tree().create_timer(0.4, true).timeout

	_esperando = false

	if _player == null or not is_instance_valid(_player):
		return

	if bool(_player.get("is_alive")):
		return

	_abierto = true
	overlay.visible = true
	panel.visible = true

	get_tree().paused = true

	reaparecer_button.grab_focus()


func _reaparecer() -> void:
	if not _abierto:
		return

	var inventario := _inventory
	if inventario != null and is_instance_valid(inventario):
		if inventario.has_method("limpiar_inventario"):
			inventario.call("limpiar_inventario")

	if _player == null or not is_instance_valid(_player):
		_cerrar()
		get_tree().paused = false
		return

	# La transición a Torres necesita que ZoneManager y su escena puedan procesar.
	get_tree().paused = false
	var recuperado_en_posada := await _reaparecer_en_posada()
	if not recuperado_en_posada and _player.has_method("reaparecer"):
		_player.call("reaparecer")

	_cerrar()
	# Persistimos inmediatamente la pérdida de objetos y la nueva ubicación.
	GameState.guardar_progreso_actual("reaparecer en la Posada después de morir")


## Punto de recuperación compartido por muerte y desmayo.
## En sesiones multijugador la autoridad conserva el control del respawn.
func _reaparecer_en_posada() -> bool:
	if GarliaMultiplayer.es_servidor_dedicado() or GarliaWorldNetwork.es_cliente_en_mundo_global():
		return false

	var main := get_tree().root.find_child("Main", true, false)
	if not is_instance_valid(main):
		return false
	var zone_manager := main.get_node_or_null("World/ZoneManager")
	if not is_instance_valid(zone_manager):
		return false

	if str(zone_manager.call("obtener_tipo_actual")) != "reino_torres":
		zone_manager.call("entrar_reino", "torres")
		for _intento in range(600):
			await get_tree().process_frame
			if (
				not bool(zone_manager.call("esta_transicionando"))
				and str(zone_manager.call("obtener_tipo_actual")) == "reino_torres"
			):
				break
		if (
				bool(zone_manager.call("esta_transicionando"))
				or str(zone_manager.call("obtener_tipo_actual")) != "reino_torres"
			):
				push_warning("DeathMenu: no se pudo completar el regreso a Torres para reaparecer en la Posada.")
				return false
		await get_tree().process_frame
		await get_tree().process_frame

	var zona := zone_manager.call("obtener_zona_actual") as Node
	if not is_instance_valid(zona) or not zona.has_method("reaparecer_jugador_en_habitacion"):
		return false
	return bool(zona.call("reaparecer_jugador_en_habitacion", _player))


## Entrada pública para los sistemas que detecten un desmayo.
## No elimina objetos del inventario; sólo recupera al jugador en su cama.
func resolver_desmayo() -> void:
	if _esperando or _abierto or _player == null or not is_instance_valid(_player):
		return
	_esperando = true
	get_tree().paused = false
	var recuperado_en_posada := await _reaparecer_en_posada()
	if not recuperado_en_posada and _player.has_method("reaparecer"):
		_player.call("reaparecer")
	_esperando = false
	GameState.guardar_progreso_actual("recuperación tras desmayo en la Posada")


func _volver_al_menu() -> void:
	if not _abierto:
		return

	_cerrar()
	get_tree().paused = false

	var error := get_tree().change_scene_to_file(
		START_MENU_PATH
	)

	if error != OK:
		push_error(
			"DeathMenu: no se pudo volver al menú. Error: "
			+ str(error)
		)


func _cerrar() -> void:
	_abierto = false
	overlay.visible = false
	panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _abierto:
		return

	if event.is_action_pressed("cancel"):
		_reaparecer()
		get_viewport().set_input_as_handled()
