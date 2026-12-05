extends Control

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

@onready var chapter_button: Button = $Content/ChapterButton
@onready var forest_button: Button = $Content/ForestButton
@onready var back_button: Button = $Content/BackButton


func _ready() -> void:
	chapter_button.pressed.connect(_abrir_reserva_carmesi)
	forest_button.pressed.connect(_abrir_bosque_que_escucha)
	back_button.pressed.connect(_volver_al_menu)
	PIXEL_UI_THEME.apply(self)
	if GameState.historia_reserva_tiene_progreso():
		chapter_button.text = "CONTINUAR · LA RESERVA CARMESÍ"
	if bool(GameState.world_state.flags.get("historia_bosque_completada", false)):
		forest_button.text = "REVISITAR · EL BOSQUE QUE ESCUCHA"
	chapter_button.grab_focus()


func _abrir_reserva_carmesi() -> void:
	if GameState.historia_reserva_tiene_progreso():
		GameState.preparar_historia_reserva_carmesi(false)
		var error := get_tree().change_scene_to_file("res://scenes/world/main.tscn")
		if error != OK:
			push_error("Historia: no se pudo reanudar La Reserva Carmesí. Error: %s" % error)
		return
	var error := get_tree().change_scene_to_file("res://scenes/story/reserva_carmesi_intro.tscn")
	if error != OK:
		push_error("Historia: no se pudo abrir La Reserva Carmesí. Error: %s" % error)


func _abrir_bosque_que_escucha() -> void:
	GameState.world_state.flags["historia_bosque_iniciar"] = true
	var error := get_tree().change_scene_to_file("res://scenes/world/main.tscn")
	if error != OK:
		GameState.world_state.flags.erase("historia_bosque_iniciar")
		push_error("Historia: no se pudo iniciar El Bosque que Escucha. Error: %s" % error)


func _volver_al_menu() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/ui/start_menu.tscn")
	if error != OK:
		push_error("Historia: no se pudo volver al menú principal. Error: %s" % error)
