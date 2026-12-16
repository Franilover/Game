extends Node

const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud/hud.tscn")
const DIALOGUE_SCRIPT = preload("res://scripts/gameplay/dialogue/dialogue_system.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var hud := HUD_SCENE.instantiate() as HUD
	add_child(hud)
	await get_tree().process_frame

	var dialogo := DIALOGUE_SCRIPT.new() as DialogueSystem
	add_child(dialogo)
	dialogo.ui_root = hud
	dialogo._crear_interfaz()

	if not is_instance_valid(dialogo.dialogue_panel):
		errores.append("El panel principal del diálogo no fue creado.")
		_fail(errores)
		return

	var panel_texto := dialogo.dialogue_panel.find_child("SpeakerTextButtonSurface", true, false) as PanelContainer
	var scroll := dialogo.dialogue_panel.find_child("DialogueContentScroll", true, false) as ScrollContainer
	var contenido := dialogo.dialogue_panel.find_child("SpeakerTextContent", true, false) as VBoxContainer

	if not is_instance_valid(panel_texto):
		errores.append("No se creó la superficie de fondo del texto.")
	if not is_instance_valid(scroll):
		errores.append("No se creó el scroll único del diálogo.")
	if not is_instance_valid(contenido):
		errores.append("No se creó el contenido del diálogo.")
	if not errores.is_empty():
		_fail(errores)
		return

	dialogo.dialogue_panel.visible = true
	dialogo._abierto = true
	dialogo._lineas = [{"hablante": "Mara", "texto": "He podido descansar un poco. ¿Qué querías contarme?"}]
	dialogo._indice_linea = 0
	dialogo.speaker_label.text = "Mara"
	dialogo._texto_completo = "He podido descansar un poco. ¿Qué querías contarme?"
	dialogo._indice_caracter = dialogo._texto_completo.length()
	dialogo.text_label.text = dialogo._texto_completo
	dialogo._respuestas = [
		{"texto": "Preguntar por el día", "jugador": "¿Cómo ha ido tu día?", "respuesta": "Tranquilo, necesitaba un descanso."},
		{"texto": "Hablar de Torres", "jugador": "¿Qué opinas de Torres?", "respuesta": "Todavía estoy conociendo el lugar."},
		{"texto": "Hablar de otra cosa", "jugador": "¿Hay algo más?", "respuesta": "Por ahora, nada que deba preocuparte."}
	]
	dialogo._actualizar_boton_accion()
	await get_tree().process_frame
	await get_tree().process_frame

	if not dialogo.dialogue_panel.visible:
		errores.append("El panel principal quedó oculto al abrir el diálogo.")
	if dialogo.dialogue_panel.size.x <= 0.0 or dialogo.dialogue_panel.size.y <= 0.0:
		errores.append("El panel principal no recibió dimensiones visibles.")
	if dialogo.dialogue_panel.get_theme_stylebox("panel") == null:
		errores.append("El fondo principal del diálogo no tiene una superficie.")
	if panel_texto.get_theme_stylebox("panel") == null:
		errores.append("La superficie del texto no tiene fondo.")
	if panel_texto.size.x <= 0.0 or panel_texto.size.y <= 0.0:
		errores.append("La superficie del texto quedó sin espacio.")
	if scroll.size.x <= 0.0 or scroll.size.y < 80.0:
		errores.append("El scroll compartido no recibió una ventana visible.")
	if dialogo.text_label.size.x <= 0.0 or dialogo.text_label.size.y <= 0.0:
		errores.append("El texto del NPC quedó sin espacio.")
	if not dialogo._respuestas_container.visible:
		errores.append("El contenedor de opciones no se hizo visible.")
	if dialogo._respuestas_container.get_child_count() != 3:
		errores.append("No se crearon los tres botones de respuesta esperados.")
	for hijo in dialogo._respuestas_container.get_children():
		var boton := hijo as Button
		if not is_instance_valid(boton) or boton.size.x <= 0.0 or boton.size.y <= 0.0:
			errores.append("Una opción no recibió dimensiones visibles.")

	dialogo.free()
	hud.free()
	if not errores.is_empty():
		_fail(errores)
		return
	print("DialoguePanelLayout: PASS")
	get_tree().quit(0)


func _fail(errores: Array[String]) -> void:
	for error in errores:
		push_error("DialoguePanelLayout: FAIL: " + error)
	get_tree().quit(1)
