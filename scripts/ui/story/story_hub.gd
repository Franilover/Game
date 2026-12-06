extends Control

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")

@onready var lista_historias: VBoxContainer = $Content/StoryList
@onready var back_button: Button = $Content/BackButton


func _ready() -> void:
	PIXEL_UI_THEME.apply(self)
	back_button.pressed.connect(_volver_al_menu)
	var errores_catalogo: Array[String] = STORY_CATALOG.validar_catalogo(GameState)
	if not errores_catalogo.is_empty():
		for mensaje in errores_catalogo:
			push_error("StoryHub: " + mensaje)
		return
	_crear_lista_historias()


func _crear_lista_historias() -> void:
	for hijo in lista_historias.get_children():
		hijo.queue_free()
	for historia in STORY_CATALOG.obtener_historias():
		if STORY_CATALOG.es_coleccion_capitulos(historia):
			var encabezado := Label.new()
			encabezado.text = str(historia.get("nombre", "Historia"))
			encabezado.add_theme_font_size_override("font_size", 20)
			lista_historias.add_child(encabezado)
			for capitulo in STORY_CATALOG.obtener_capitulos(str(historia.get("id", ""))):
				_crear_boton_historia(capitulo)
		else:
			_crear_boton_historia(historia)


func _crear_boton_historia(historia: Dictionary) -> void:
	var id := str(historia.get("id", ""))
	var nombre := str(historia.get("nombre", "Historia"))
	var capitulo := str(historia.get("capitulo", ""))
	var boton := Button.new()
	boton.text = "%s   ·   %s" % [capitulo, nombre] if not capitulo.is_empty() else nombre
	var etiqueta_progreso := _obtener_etiqueta_progreso(historia)
	if not etiqueta_progreso.is_empty():
		boton.text = etiqueta_progreso + " · " + nombre
	boton.custom_minimum_size = Vector2(0, 72)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_abrir_historia.bind(id))
	PIXEL_UI_THEME.apply(boton, false)
	lista_historias.add_child(boton)


func _obtener_etiqueta_progreso(historia: Dictionary) -> String:
	if not STORY_CATALOG.tiene_progreso(historia, GameState):
		return ""
	var flag_completada := str(historia.get("flag_completada", ""))
	var completada := bool(GameState.world_state.flags.get(flag_completada, false))
	if not flag_completada.is_empty() and completada:
		return "REVISITAR"
	return "CONTINUAR"


func _abrir_historia(id: String) -> void:
	var historia: Dictionary = STORY_CATALOG.obtener_historia(id)
	if historia.is_empty():
		push_warning("Historia: no existe una definición para '%s'." % id)
		return

	var tiene_progreso: bool = bool(STORY_CATALOG.tiene_progreso(historia, GameState))
	var escena := str(historia.get("escena_inicio", ""))
	if tiene_progreso:
		var escena_reanudar := str(historia.get("escena_reanudar", ""))
		if not escena_reanudar.is_empty():
			escena = escena_reanudar
		var metodo_preparar := str(historia.get("metodo_preparar_reanudacion", ""))
		if not metodo_preparar.is_empty():
			if not GameState.has_method(metodo_preparar):
				push_error("Historia '%s': falta el método de reanudación '%s'." % [id, metodo_preparar])
				return
			var preparado: Variant = GameState.call(metodo_preparar, false)
			if preparado is bool and not preparado:
				push_error("Historia '%s': no se pudo preparar la reanudación." % id)
				return

	var flag_inicio := str(historia.get("flag_inicio", ""))
	var flag_inicio_existia := not flag_inicio.is_empty() and GameState.world_state.flags.has(flag_inicio)
	var valor_flag_inicio_previo: Variant = GameState.world_state.flags.get(flag_inicio) if flag_inicio_existia else null
	var capitulo_omnisia := str(historia.get("historia_padre", "")) == "omnisia"
	var flag_capitulo_omnisia := "omnisia_capitulo_seleccionado"
	var capitulo_previo: Variant = GameState.world_state.flags.get(flag_capitulo_omnisia)
	if capitulo_omnisia:
		GameState.world_state.flags[flag_capitulo_omnisia] = id
	if not tiene_progreso and not flag_inicio.is_empty():
		GameState.world_state.flags[flag_inicio] = true

	var error := get_tree().change_scene_to_file(escena)
	if error != OK:
		_restaurar_flag_inicio(GameState.world_state.flags, flag_inicio, flag_inicio_existia, valor_flag_inicio_previo)
		if capitulo_omnisia:
			if capitulo_previo == null:
				GameState.world_state.flags.erase(flag_capitulo_omnisia)
			else:
				GameState.world_state.flags[flag_capitulo_omnisia] = capitulo_previo
		push_error("Historia '%s': no se pudo abrir la escena '%s'. Error: %s" % [id, escena, error])


func _volver_al_menu() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/ui/start_menu.tscn")
	if error != OK:
		push_error("Historia: no se pudo volver al menú principal. Error: %s" % error)


static func _restaurar_flag_inicio(flags: Dictionary, flag_inicio: String, existia: bool, valor_previo: Variant) -> void:
	if flag_inicio.is_empty():
		return
	if existia:
		flags[flag_inicio] = valor_previo
	else:
		flags.erase(flag_inicio)
