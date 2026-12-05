extends Control

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")

@onready var lista_historias: VBoxContainer = $Content/StoryList
@onready var back_button: Button = $Content/BackButton


func _ready() -> void:
	PIXEL_UI_THEME.apply(self)
	_crear_lista_historias()
	back_button.pressed.connect(_volver_al_menu)


func _crear_lista_historias() -> void:
	for hijo in lista_historias.get_children():
		hijo.queue_free()
	for historia in STORY_CATALOG.obtener_historias():
		var id := str(historia.get("id", ""))
		var nombre := str(historia.get("nombre", "Historia"))
		var capitulo := str(historia.get("capitulo", ""))
		var boton := Button.new()
		boton.text = "%s   ·   %s" % [capitulo, nombre] if not capitulo.is_empty() else nombre
		if id == "reserva_carmesi" and GameState.historia_reserva_tiene_progreso():
			boton.text = "CONTINUAR · " + nombre
		elif id == "bosque_que_escucha" and bool(GameState.world_state.flags.get("historia_bosque_completada", false)):
			boton.text = "REVISITAR · " + nombre
		boton.custom_minimum_size = Vector2(0, 72)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_abrir_historia.bind(id))
		PIXEL_UI_THEME.apply(boton, false)
		lista_historias.add_child(boton)


func _abrir_historia(id: String) -> void:
	match id:
		"reserva_carmesi":
			if GameState.historia_reserva_tiene_progreso():
				GameState.preparar_historia_reserva_carmesi(false)
				var error := get_tree().change_scene_to_file("res://scenes/world/main.tscn")
				if error != OK:
					push_error("Historia: no se pudo reanudar La Reserva Carmesí. Error: %s" % error)
				return
			var error := get_tree().change_scene_to_file("res://scenes/story/reserva_carmesi_intro.tscn")
			if error != OK:
				push_error("Historia: no se pudo abrir La Reserva Carmesí. Error: %s" % error)
		"bosque_que_escucha":
			GameState.world_state.flags["historia_bosque_iniciar"] = true
			var error := get_tree().change_scene_to_file("res://scenes/world/main.tscn")
			if error != OK:
				GameState.world_state.flags.erase("historia_bosque_iniciar")
				push_error("Historia: no se pudo iniciar El Bosque que Escucha. Error: %s" % error)
		_:
			push_warning("Historia: no existe una ruta de inicio para '%s'." % id)


func _volver_al_menu() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/ui/start_menu.tscn")
	if error != OK:
		push_error("Historia: no se pudo volver al menú principal. Error: %s" % error)
