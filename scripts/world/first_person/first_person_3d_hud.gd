extends CanvasLayer
class_name FirstPerson3DHUD

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")

## Marcadores de proximidad y estado del dash en una capa 2D fija a la pantalla.

@export_range(2.0, 20.0, 0.5) var distancia_marcadores: float = 9.0
@export_range(0.05, 0.5, 0.05) var intervalo_busqueda: float = 0.2

var _camara: Camera3D
var _jugador: Node3D
var _raiz: Control
var _marcadores: Dictionary = {}
var _temporizador_busqueda: float = 0.0
var _dash_label: Label
var _dash_barra: ProgressBar
var _perfil_local_ui: Dictionary = {}
var _ui_mostrar_dash: bool = true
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
	_actualizar_lista_marcadores()
	aplicar_base_ui()


func _process(delta: float) -> void:
	if not is_instance_valid(_camara) or not is_instance_valid(_jugador):
		return
	_temporizador_busqueda -= delta
	if _temporizador_busqueda <= 0.0:
		_temporizador_busqueda = intervalo_busqueda
		_actualizar_lista_marcadores()
	_actualizar_marcadores()
	_actualizar_dash()


func _crear_indicador_dash() -> void:
	_dash_label = Label.new()
	_dash_label.name = "DashLabel"
	_dash_label.text = "DASH"
	_dash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dash_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dash_label.position = Vector2(-166.0, -58.0)
	_dash_label.size = Vector2(150.0, 22.0)
	_dash_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	_dash_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_dash_label.add_theme_constant_override("outline_size", 3)
	_raiz.add_child(_dash_label)

	_dash_barra = ProgressBar.new()
	_dash_barra.name = "DashRecarga"
	_dash_barra.min_value = 0.0
	_dash_barra.max_value = 1.0
	_dash_barra.value = 1.0
	_dash_barra.show_percentage = false
	_dash_barra.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dash_barra.position = Vector2(-126.0, -34.0)
	_dash_barra.size = Vector2(110.0, 7.0)
	_raiz.add_child(_dash_barra)


func _actualizar_lista_marcadores() -> void:
	if not is_instance_valid(_camara) or not is_instance_valid(_jugador):
		return
	var encontrados: Array[SpriteBase3D] = []
	_buscar_sprites(_camara.get_tree().current_scene, encontrados)
	var vigentes: Dictionary = {}
	for sprite in encontrados:
		if not is_instance_valid(sprite) or sprite.is_queued_for_deletion():
			continue
		if sprite.get_parent() == _jugador or _jugador.is_ancestor_of(sprite):
			continue
		vigentes[sprite.get_instance_id()] = sprite
		if not _marcadores.has(sprite.get_instance_id()):
			_marcadores[sprite.get_instance_id()] = _crear_marcador(sprite)
	for id in _marcadores.keys():
		if not vigentes.has(id):
			var marcador: Label = _marcadores[id]
			if is_instance_valid(marcador):
				marcador.queue_free()
			_marcadores.erase(id)


func _buscar_sprites(nodo: Node, salida: Array[SpriteBase3D]) -> void:
	if not is_instance_valid(nodo):
		return
	if nodo is SpriteBase3D and (nodo as SpriteBase3D).is_in_group("marcador_hud"):
		salida.append(nodo as SpriteBase3D)
	for hijo in nodo.get_children():
		_buscar_sprites(hijo, salida)


func _crear_marcador(sprite: Sprite3D) -> Label:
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
		var marcador: Label = _marcadores[id]
		if not is_instance_valid(sprite) or not is_instance_valid(marcador):
			marcador.visible = false
			continue
		var distancia := _jugador.global_position.distance_to(sprite.global_position)
		if not sprite.is_visible_in_tree() or distancia > distancia_marcadores or _camara.is_position_behind(sprite.global_position):
			marcador.visible = false
			continue
		var posicion := _camara.unproject_position(sprite.global_position + Vector3.UP * 0.35)
		if posicion.x < -24.0 or posicion.y < -24.0 or posicion.x > tamano.x + 24.0 or posicion.y > tamano.y + 24.0:
			marcador.visible = false
			continue
		marcador.visible = true
		marcador.position = posicion - marcador.size * 0.5


func _actualizar_dash() -> void:
	if not _ui_mostrar_dash:
		_dash_label.hide()
		_dash_barra.hide()
		return
	_dash_label.show()
	_dash_barra.show()
	if not is_instance_valid(_jugador):
		return
	var restante := float(_jugador.get("dash_cooldown_restante"))
	var total := maxf(float(_jugador.get("dash_cooldown")), 0.001)
	_dash_barra.value = clampf(1.0 - restante / total, 0.0, 1.0)
	_dash_label.text = "DASH" if restante <= 0.0 else "DASH  %.1f" % restante


func establecer_perfil_local(perfil: Dictionary) -> void:
	_perfil_local_ui = perfil.duplicate(true)
	aplicar_base_ui()


func restablecer_perfil_local() -> void:
	_perfil_local_ui.clear()
	aplicar_base_ui()


func aplicar_base_ui() -> void:
	var perfil: Dictionary = UI_BASE_SETTINGS.obtener_perfil(UI_BASE_SETTINGS.MODO_3D_NORMAL)
	for clave in _perfil_local_ui:
		perfil[clave] = _perfil_local_ui[clave]
	_ui_mostrar_dash = bool(perfil.get("mostrar_dash", true))
	_ui_mostrar_marcadores = bool(perfil.get("mostrar_marcadores", true))
	if not _ui_mostrar_dash:
		_dash_label.hide()
		_dash_barra.hide()
