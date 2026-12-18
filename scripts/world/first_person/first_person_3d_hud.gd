extends CanvasLayer
class_name FirstPerson3DHUD

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")
const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const TEXTURED_PROGRESS_BAR = preload("res://scripts/ui/textured_progress_bar.gd")

## Marcadores de proximidad y estado del dash en una capa 2D fija a la pantalla.

@export_range(2.0, 20.0, 0.5) var distancia_marcadores: float = 9.0
@export_range(0.05, 0.5, 0.05) var intervalo_busqueda: float = 0.2

var _camara: Camera3D
var _jugador: Node3D
var _raiz: Control
var _marcadores: Dictionary = {}
var _temporizador_busqueda: float = 0.0
var _dash_barra: Control
var _stamina_barra: Control
var _perfil_local_ui: Dictionary = {}
var _ui_mostrar_dash: bool = true
var _ui_modo_terror: bool = false
var _ui_mostrar_marcadores: bool = true


func configurar(camara: Camera3D, jugador: Node3D) -> void:
	_camara = camara
	_jugador = jugador


func _ready() -> void:
	add_to_group("ui_base_runtime")
	_raiz = Control.new()
	_raiz.name = "HUD"
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_crear_indicador_dash()
	_crear_indicador_stamina()
	_actualizar_lista_marcadores()
	aplicar_base_ui()


func _process(delta: float) -> void:
	if not is_instance_valid(_camara) or not is_instance_valid(_jugador):
		if is_instance_valid(_dash_barra):
			_dash_barra.hide()
		for marcador in _marcadores.values():
			if is_instance_valid(marcador):
				marcador.hide()
		return
	var escena_actual := get_tree().current_scene
	if not is_instance_valid(escena_actual) or not escena_actual.is_ancestor_of(_jugador):
		if is_instance_valid(_dash_barra):
			_dash_barra.hide()
		for marcador in _marcadores.values():
			if is_instance_valid(marcador):
				marcador.hide()
		return
	_temporizador_busqueda -= delta
	if _temporizador_busqueda <= 0.0:
		_temporizador_busqueda = intervalo_busqueda
		_actualizar_lista_marcadores()
	_actualizar_marcadores()
	_actualizar_dash()
	_actualizar_stamina()


func _exit_tree() -> void:
	# Evita dejar una barra de recarga visible durante una transición de escena.
	if is_instance_valid(_dash_barra):
		_dash_barra.hide()
	if is_instance_valid(_stamina_barra):
		_stamina_barra.hide()
	for marcador in _marcadores.values():
		if is_instance_valid(marcador):
			marcador.hide()
	_marcadores.clear()


func _crear_indicador_dash() -> void:
	_dash_barra = TEXTURED_PROGRESS_BAR.new()
	_dash_barra.name = "DashRecarga"
	_dash_barra.configurar(
		PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png"),
		PIXEL_UI_THEME.theme_texture("bar_frame.png"),
		Vector2(108.0, 12.0)
	)
	_dash_barra.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dash_barra.anchor_left = 0.5
	_dash_barra.anchor_right = 0.5
	_dash_barra.anchor_top = 0.0
	_dash_barra.anchor_bottom = 0.0
	_dash_barra.offset_left = -54.0
	_dash_barra.offset_right = 54.0
	_dash_barra.offset_top = 20.0
	_dash_barra.offset_bottom = 32.0
	_dash_barra.visible = false
	_raiz.add_child(_dash_barra)

func _crear_indicador_stamina() -> void:
	_stamina_barra = TEXTURED_PROGRESS_BAR.new()
	_stamina_barra.name = "EnergiaTerror"
	_stamina_barra.configurar(
		PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png"),
		PIXEL_UI_THEME.theme_texture("bar_frame.png"),
		Vector2(160.0, 12.0)
	)
	_stamina_barra.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_stamina_barra.anchor_left = 0.5
	_stamina_barra.anchor_right = 0.5
	_stamina_barra.anchor_top = 1.0
	_stamina_barra.anchor_bottom = 1.0
	_stamina_barra.offset_left = -80.0
	_stamina_barra.offset_right = 80.0
	_stamina_barra.offset_top = -24.0
	_stamina_barra.offset_bottom = -12.0
	_stamina_barra.visible = false
	_raiz.add_child(_stamina_barra)


func refresh_ui_theme() -> void:
	var textura_relleno: Texture2D = PIXEL_UI_THEME.theme_texture("bar_fill_stamina.png")
	var textura_marco: Texture2D = PIXEL_UI_THEME.theme_texture("bar_frame.png")
	if is_instance_valid(_dash_barra):
		_dash_barra.actualizar_texturas(textura_relleno, textura_marco)
	if is_instance_valid(_stamina_barra):
		_stamina_barra.actualizar_texturas(textura_relleno, textura_marco)


func actualizar_energia(actual: float, maximo: float) -> void:
	if not is_instance_valid(_stamina_barra):
		return
	_stamina_barra.actualizar_progreso(clampf(actual / maxf(maximo, 0.001), 0.0, 1.0))


func _actualizar_stamina() -> void:
	if not _ui_modo_terror or not is_instance_valid(_jugador) or not is_instance_valid(_stamina_barra):
		return
	var actual := float(_jugador.get("energia_actual"))
	var maximo := maxf(float(_jugador.get("energia_maxima")), 0.001)
	actualizar_energia(actual, maximo)

func _actualizar_lista_marcadores() -> void:
	if not is_instance_valid(_camara) or not is_instance_valid(_jugador):
		return
	var encontrados := _camara.get_tree().get_nodes_in_group("marcador_hud")
	var escena_actual := _camara.get_tree().current_scene
	var vigentes: Dictionary = {}
	for nodo in encontrados:
		if not nodo is SpriteBase3D:
			continue
		var sprite := nodo as SpriteBase3D
		if not is_instance_valid(sprite) or sprite.is_queued_for_deletion():
			continue
		if not is_instance_valid(escena_actual) or not escena_actual.is_ancestor_of(sprite):
			continue
		if sprite == _jugador or _jugador.is_ancestor_of(sprite):
			continue
		vigentes[sprite.get_instance_id()] = sprite
		if not _marcadores.has(sprite.get_instance_id()):
			_marcadores[sprite.get_instance_id()] = _crear_marcador(sprite)
	for id in _marcadores.keys():
		if not vigentes.has(id):
			var marcador_variant: Variant = _marcadores[id]
			if is_instance_valid(marcador_variant) and marcador_variant is Label:
				(marcador_variant as Label).queue_free()
			_marcadores.erase(id)


func _crear_marcador(sprite: SpriteBase3D) -> Label:
	var marcador := Label.new()
	marcador.name = "Marcador_" + str(sprite.get_instance_id())
	marcador.text = str(sprite.get_meta("hud_nombre", sprite.name))
	marcador.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marcador.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marcador.size = Vector2(180.0, 24.0)
	marcador.add_theme_font_size_override("font_size", 14)
	marcador.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	marcador.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	marcador.add_theme_constant_override("outline_size", 4)
	marcador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(marcador)
	return marcador


func _actualizar_marcadores() -> void:
	if not _ui_mostrar_marcadores:
		for marcador in _marcadores.values():
			if is_instance_valid(marcador):
				marcador.hide()
		return
	var tamano := get_viewport().get_visible_rect().size
	for id in _marcadores.keys():
		var sprite := instance_from_id(int(id)) as SpriteBase3D
		var marcador_variant: Variant = _marcadores[id]
		if not is_instance_valid(marcador_variant) or not marcador_variant is Label:
			_marcadores.erase(id)
			continue
		var marcador := marcador_variant as Label
		if not is_instance_valid(sprite):
			marcador.hide()
			continue
		var distancia_cuadrada := _jugador.global_position.distance_squared_to(sprite.global_position)
		if not sprite.is_visible_in_tree() or distancia_cuadrada > distancia_marcadores * distancia_marcadores or _camara.is_position_behind(sprite.global_position):
			marcador.visible = false
			continue
		var posicion := _camara.unproject_position(sprite.global_position + Vector3.UP * 0.35)
		if posicion.x < -24.0 or posicion.y < -24.0 or posicion.x > tamano.x + 24.0 or posicion.y > tamano.y + 24.0:
			marcador.visible = false
			continue
		marcador.visible = true
		marcador.position = posicion - marcador.size * 0.5


func _actualizar_dash() -> void:
	if not _ui_mostrar_dash or not is_instance_valid(_jugador):
		_dash_barra.hide()
		return
	var restante := maxf(float(_jugador.get("dash_cooldown_restante")), 0.0)
	var total := maxf(float(_jugador.get("dash_cooldown")), 0.001)
	# Oculto mientras está disponible; aparece solo después de gastar el dash.
	if restante <= 0.0001:
		_dash_barra.hide()
		_dash_barra.actualizar_progreso(1.0)
		return
	_dash_barra.show()
	_dash_barra.actualizar_progreso(1.0 - restante / total)

func establecer_perfil_local(perfil: Dictionary) -> void:
	_perfil_local_ui = perfil.duplicate(true)
	aplicar_base_ui()


func restablecer_perfil_local() -> void:
	_perfil_local_ui.clear()
	aplicar_base_ui()


func aplicar_base_ui() -> void:
	var modo := UI_BASE_SETTINGS.MODO_3D_NORMAL
	_ui_modo_terror = UI_BASE_SETTINGS.obtener_modo_experiencia() == UI_BASE_SETTINGS.EXPERIENCIA_TERROR
	if _ui_modo_terror:
		modo = UI_BASE_SETTINGS.MODO_3D_TERROR
	var perfil: Dictionary = UI_BASE_SETTINGS.obtener_perfil(modo)
	for clave in _perfil_local_ui:
		perfil[clave] = _perfil_local_ui[clave]
	if _ui_modo_terror:
		perfil["mostrar_stamina"] = true
		perfil["mostrar_dash"] = false
	_ui_mostrar_dash = bool(perfil.get("mostrar_dash", true)) and not _ui_modo_terror
	_ui_mostrar_marcadores = bool(perfil.get("mostrar_marcadores", true))
	if not _ui_mostrar_dash:
		_dash_barra.hide()
	if is_instance_valid(_stamina_barra):
		_stamina_barra.visible = _ui_modo_terror and bool(perfil.get("mostrar_stamina", false))
		_actualizar_stamina()
