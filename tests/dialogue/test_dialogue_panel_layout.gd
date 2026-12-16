extends Node

const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud/hud.tscn")
const DIALOGUE_SCRIPT = preload("res://scripts/gameplay/dialogue/dialogue_system.gd")


func _tiene_fondo_visible(estilo: StyleBox) -> bool:
	if estilo is StyleBoxTexture:
		var textura_estilo := estilo as StyleBoxTexture
		return textura_estilo.texture != null and textura_estilo.draw_center
	if estilo is StyleBoxFlat:
		return (estilo as StyleBoxFlat).bg_color.a > 0.0
	return false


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
	var fondo_principal := dialogo.dialogue_panel.get_theme_stylebox("panel")
	if not _tiene_fondo_visible(fondo_principal):
		errores.append("El panel completo no tiene un fondo opaco y dibujable.")
	var fondo_texto := panel_texto.get_theme_stylebox("panel")
	if not _tiene_fondo_visible(fondo_texto):
		errores.append("La superficie del texto no tiene un fondo dibujable.")
	if panel_texto.size.x <= 0.0 or panel_texto.size.y <= 0.0:
		errores.append("La superficie del texto quedó sin espacio.")
	if scroll.size.x <= 0.0 or scroll.size.y < 70.0:
		errores.append("El scroll del texto no recibió una ventana visible.")
	if dialogo.text_label.size.x <= 0.0 or dialogo.text_label.size.y <= 0.0:
		errores.append("El texto del NPC quedó sin espacio.")
	if scroll.get_child_count() != 1 or scroll.get_child(0).get_child_count() != 2:
		errores.append("El scroll contiene elementos ajenos al nombre y al texto.")
	if dialogo._respuestas_container.get_parent() != dialogo._dialogue_text_column:
		errores.append("Las opciones siguen dentro del área desplazable.")
	if scroll.is_ancestor_of(dialogo._respuestas_container):
		errores.append("Las opciones se desplazan junto con el texto.")
	if dialogo._botones_accion.get_parent() != dialogo._dialogue_text_column:
		errores.append("Las acciones siguen dentro del scroll del texto.")
	if not dialogo._respuestas_container.visible:
		errores.append("El contenedor fijo de opciones no se hizo visible.")
	if dialogo._respuestas_container.get_child_count() != 3:
		errores.append("No se crearon los tres botones de respuesta esperados.")
	for hijo in dialogo._respuestas_container.get_children():
		var boton := hijo as Button
		if not is_instance_valid(boton) or boton.size.x <= 0.0 or boton.size.y <= 0.0:
			errores.append("Una opción fija no recibió dimensiones visibles.")
		elif boton.get_global_rect().position.y < panel_texto.get_global_rect().end.y - 1.0:
			errores.append("Las opciones no quedaron debajo del texto.")

	# Cerrar debe usar el mismo contenedor y aspecto de las opciones, no la
	# antigua fila independiente de acciones.
	dialogo._respuestas.clear()
	dialogo._limpiar_botones_respuesta()
	dialogo._cierre_breve_pendiente = true
	dialogo._actualizar_boton_accion()
	await get_tree().process_frame
	if not dialogo._respuestas_container.visible or dialogo._respuestas_container.get_child_count() != 1:
		errores.append("Cerrar no se mostró como una opción fija.")
	else:
		var boton_cerrar := dialogo._respuestas_container.get_child(0) as Button
		if boton_cerrar.name != "DialogueCloseOption" or boton_cerrar.text != "Cerrar":
			errores.append("Cerrar no comparte el formato de las opciones.")
		if boton_cerrar.size.x <= 0.0 or boton_cerrar.size.y <= 0.0:
			errores.append("La opción Cerrar no recibió dimensiones visibles.")
	if dialogo.action_button.visible:
		errores.append("El botón antiguo de cerrar sigue apareciendo separado.")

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
