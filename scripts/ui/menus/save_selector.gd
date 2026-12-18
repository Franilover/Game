extends Control

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const THEME_LOADING_MOTIF = preload("res://scripts/ui/theme_loading_motif.gd")

@onready var list_container: VBoxContainer = $Panel/Margin/Column/Scroll/Partidas
@onready var status_label: Label = $Panel/Margin/Column/Status
@onready var character_creation: Control = $CharacterCreation
@onready var column: VBoxContainer = $Panel/Margin/Column
@onready var panel_margin: MarginContainer = $Panel/Margin
@onready var scroll_container: ScrollContainer = $Panel/Margin/Column/Scroll
@onready var create_button: Button = $Panel/Margin/Column/CreateButton
@onready var title_label: Label = $Panel/Margin/Column/HeaderRow/Title
@onready var close_button: Button = $Panel/Margin/Column/HeaderRow/CloseButton
@onready var subtitle_label: Label = $Panel/Margin/Column/Subtitle
var _confirmacion_borrado: ConfirmationDialog
var _editor_container: VBoxContainer
var _editor_scroll: ScrollContainer
var _editor_form: VBoxContainer
var _nombre_mundo_input: LineEdit
var _nombre_personaje_input: LineEdit
var _genero_input: OptionButton
var _genero_libre_input: LineEdit
var _aspectos_list: ItemList
var _semilla_label: Label
var _especie_label: Label
var _id_pendiente_borrar: String = ""
var _id_pendiente_editar: String = ""


var _aviso_carga: Label
var _tween_carga: Tween
var _tween_transicion: Tween
var _transicion_en_curso: bool = false
var _id_partida_en_carga: String = ""


func _ready() -> void:
	# El fondo y los controles fijos deben estar listos antes de consultar
	# metadatos. La carga de partidas nunca debe bloquear la primera vista.
	_normalizar_geometria_raiz()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_configurar_diseno_responsive()
	PIXEL_UI_THEME.apply(self)
	MENU_LAYOUT.configurar_boton_cerrar(close_button, Callable(self, "_cerrar_o_volver"))
	if not get_viewport().size_changed.is_connected(_configurar_diseno_responsive):
		get_viewport().size_changed.connect(_configurar_diseno_responsive)
	call_deferred("_normalizar_geometria_raiz")
	call_deferred("_configurar_diseno_responsive")
	_configurar_confirmacion_borrado()
	if not character_creation.confirmed.is_connected(_on_character_confirmed):
		character_creation.confirmed.connect(_on_character_confirmed)
	if not character_creation.cancelled.is_connected(_on_character_cancelled):
		character_creation.cancelled.connect(_on_character_cancelled)

	# El indicador de carga pertenece solo a la lista; el resto del selector
	# ya puede mostrarse y utilizarse desde este mismo frame.
	_aviso_carga = Label.new()
	_aviso_carga.name = "LoadingSaves"
	_aviso_carga.text = "Cargando tu partida..."
	_aviso_carga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_container.add_child(_aviso_carga)
	_animar_aviso_carga()
	call_deferred("_cargar_partidas_en_segundo_plano")


func _obtener_servicio_estado() -> Node:
	# Resolver el autoload desde el árbol evita invocar una referencia global
	# nula cuando el selector se instancia durante un cambio de escena.
	var servicio := get_node_or_null("/root/GameState")
	if not _servicio_estado_disponible(servicio):
		return null
	return servicio


func _servicio_estado_disponible(servicio: Variant) -> bool:
	return (
		is_instance_valid(servicio)
		and servicio is Node
		and servicio.has_method("obtener_partidas")
	)


func _mostrar_error_carga_partidas() -> void:
	if is_instance_valid(_aviso_carga):
		_aviso_carga.queue_free()
	_aviso_carga = null
	if is_instance_valid(_tween_carga):
		_tween_carga.kill()
	_tween_carga = null
	if is_instance_valid(status_label):
		status_label.text = "No se pudo acceder al guardado local. Vuelve a abrir el selector."
		status_label.visible = true


func _cargar_partidas_en_segundo_plano() -> void:
	# Cede frames para que el árbol de autoloads quede disponible después de
	# instanciar el selector desde el menú.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado):
		await get_tree().process_frame
		if not is_inside_tree():
			return
		servicio_estado = _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado):
		push_error("SaveSelector: el autoload /root/GameState no está disponible.")
		_mostrar_error_carga_partidas()
		return
	var inicio_lista_ms := Time.get_ticks_msec()
	# El precalentamiento es una optimización opcional: si se usa una versión
	# anterior del servicio, la lectura normal de metadatos sigue funcionando.
	if servicio_estado.has_method("precalentar_indice_metadata_partidas"):
		await servicio_estado.call("precalentar_indice_metadata_partidas")
	if not is_inside_tree():
		return
	await _actualizar_lista_progresiva(servicio_estado)
	print("SaveSelector: lista construida → ", list_container.get_child_count(), " entradas | ", Time.get_ticks_msec() - inicio_lista_ms, " ms")
	if is_instance_valid(_aviso_carga):
		_aviso_carga.queue_free()
	_aviso_carga = null
	if is_instance_valid(_tween_carga):
		_tween_carga.kill()
	_tween_carga = null


func _animar_aviso_carga() -> void:
	if not is_instance_valid(_aviso_carga):
		return
	_tween_carga = create_tween().set_loops()
	_tween_carga.tween_property(_aviso_carga, "modulate:a", 0.48, 0.42)
	_tween_carga.tween_property(_aviso_carga, "modulate:a", 1.0, 0.42)


func _actualizar_lista_progresiva(servicio_estado: Node) -> void:
	for child in list_container.get_children():
		if child == _aviso_carga:
			continue
		list_container.remove_child(child)
		if is_instance_valid(child):
			child.queue_free()
	var partidas: Array = servicio_estado.call("obtener_partidas")
	print("SaveSelector: obtención de metadatos → ", partidas.size())
	if partidas.is_empty():
		var vacio := Label.new()
		vacio.text = "Sin partidas guardadas."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.custom_minimum_size = Vector2(0, 44)
		list_container.add_child(vacio)
		return
	for i in range(partidas.size()):
		_crear_fila_partida(partidas[i])
		# Limitar el trabajo por frame evita que una lista larga con botones,
		# contenedores y estilos bloquee la animación de carga.
		if i % 3 == 2:
			await get_tree().process_frame


func _normalizar_geometria_raiz() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO


func actualizar_lista() -> void:
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado):
		_mostrar_error_carga_partidas()
		return
	for child in list_container.get_children():
		child.queue_free()

	var inicio_datos_ms := Time.get_ticks_msec()
	var partidas: Array = servicio_estado.call("obtener_partidas")
	print("SaveSelector: obtención de metadatos → ", partidas.size(), " | ", Time.get_ticks_msec() - inicio_datos_ms, " ms")
	var inicio_filas_ms := Time.get_ticks_msec()

	if partidas.is_empty():
		var vacio := Label.new()
		vacio.text = "Sin partidas guardadas."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.custom_minimum_size = Vector2(0, 44)
		list_container.add_child(vacio)
	else:
		for partida in partidas:
			_crear_fila_partida(partida)
	print("SaveSelector: creación de filas → ", Time.get_ticks_msec() - inicio_filas_ms, " ms")


func _crear_fila_partida(partida: Dictionary) -> void:
	var partida_id := str(partida.get("id", ""))
	# La fila es una superficie visual; las acciones quedan en botones
	# independientes para evitar botones interactivos anidados.
	var ficha := PanelContainer.new()
	ficha.name = "SaveSlotButton"
	ficha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ficha.custom_minimum_size = Vector2(0, 68)
	MENU_LAYOUT.aplicar_superficie(ficha, "button")

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ficha.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS if get_viewport_rect().size.x < 560.0 else MENU_LAYOUT.SEPARACION_SECCIONES)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio = 1.0
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)

	var title := Label.new()
	title.text = str(partida.get("nombre", "Partida"))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Tiempo jugado: " + _formatear_tiempo_jugado(float(partida.get("play_time", 0.0)))
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color("#D9C7A5"))
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(subtitle)

	var edit := Button.new()
	edit.text = "✎"
	edit.tooltip_text = "Editar partida"
	edit.custom_minimum_size = Vector2(36 if get_viewport_rect().size.x < 560.0 else 44, 42)
	edit.pressed.connect(_editar_partida.bind(partida_id))
	row.add_child(edit)

	var play := Button.new()
	play.text = "Jugar"
	play.custom_minimum_size = Vector2(66 if get_viewport_rect().size.x < 560.0 else 90, 42)
	play.pressed.connect(_jugar_partida.bind(partida_id))
	row.add_child(play)

	var delete := Button.new()
	delete.text = "Eliminar"
	delete.tooltip_text = "Eliminar partida"
	delete.custom_minimum_size = Vector2(70 if get_viewport_rect().size.x < 560.0 else 90, 42)
	delete.pressed.connect(_eliminar_partida.bind(partida_id))
	row.add_child(delete)

	list_container.add_child(ficha)
	PIXEL_UI_THEME.apply(ficha)
	var row_surface := PIXEL_UI_THEME.button_surface_style()
	if row_surface != null:
		ficha.add_theme_stylebox_override("panel", row_surface)


func _formatear_tiempo_jugado(segundos: float) -> String:
	var minutos_totales := maxi(0, floori(maxf(segundos, 0.0) / 60.0))
	if minutos_totales == 0:
		return "Menos de 1 min"
	var dias := minutos_totales / 1440
	var horas := (minutos_totales % 1440) / 60
	var minutos := minutos_totales % 60
	if dias > 0:
		return "%d d %d h" % [dias, horas]
	if horas > 0:
		return "%d h %d min" % [horas, minutos]
	return "%d min" % minutos_totales


func _jugar_partida(id: String) -> void:
	if id.is_empty() or _transicion_en_curso:
		return
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado) or not servicio_estado.has_method("iniciar_partida"):
		_mostrar_error_carga_partidas()
		return
	_transicion_en_curso = true
	_id_partida_en_carga = id
	_mostrar_transicion_partida()
	# Garantiza que el indicador se dibuje antes de leer y preparar el save.
	await get_tree().process_frame
	await get_tree().process_frame
	if not bool(servicio_estado.call("iniciar_partida", id)):
		_limpiar_transicion_partida()
		_transicion_en_curso = false
		visible = true
		status_label.text = "No se pudo abrir la partida."
		status_label.visible = true
		return


func _mostrar_transicion_partida() -> void:
	var overlay := ColorRect.new()
	overlay.name = "LoadingTransition"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color.TRANSPARENT
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 4096
	add_child(overlay)
	var fondo := TextureRect.new()
	fondo.name = "LoadingBackground"
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.texture = PIXEL_UI_THEME.theme_texture("background.png")
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fondo)
	var oscurecer := ColorRect.new()
	oscurecer.name = "LoadingTint"
	oscurecer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oscurecer.color = Color(0.025, 0.018, 0.014, 0.38)
	oscurecer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(oscurecer)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(centro)
	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COLUMNAS)
	contenido.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(contenido)

	# Motivo procedural pequeño: cada tema dibuja su propia secuencia pixelada.
	# No carga spritesheets ni crea recursos por frame; solo redibuja 72x56 a 12 FPS.
	var motivo := Control.new()
	motivo.name = "ThemeLoadingMotif"
	motivo.set_script(THEME_LOADING_MOTIF)
	motivo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	contenido.add_child(motivo)

	var tema := PIXEL_UI_THEME.current_theme().to_lower()
	var titulo := Label.new()
	titulo.text = _nombre_partida(_id_partida_en_carga)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 24)
	match tema:
		"omnisia":
			oscurecer.color = Color(0.015, 0.055, 0.075, 0.48)
		"froslia":
			oscurecer.color = Color(0.035, 0.075, 0.11, 0.48)
		_:
			oscurecer.color = Color(0.055, 0.035, 0.02, 0.42)
	contenido.add_child(titulo)

	var detalle := Label.new()
	detalle.name = "LoadingDetail"
	detalle.text = "Cargando mundo..."
	detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contenido.add_child(detalle)
	PIXEL_UI_THEME.apply(overlay)
	_tween_transicion = create_tween().set_loops()
	_tween_transicion.tween_property(detalle, "modulate:a", 0.45, 0.45)
	_tween_transicion.tween_property(detalle, "modulate:a", 1.0, 0.45)


func _limpiar_transicion_partida() -> void:
	if is_instance_valid(_tween_transicion) and _tween_transicion.is_running():
		_tween_transicion.kill()
	_tween_transicion = null
	var overlay := get_node_or_null("LoadingTransition")
	if is_instance_valid(overlay):
		overlay.queue_free()


func _configurar_confirmacion_borrado() -> void:
	_confirmacion_borrado = ConfirmationDialog.new()
	_confirmacion_borrado.title = "Eliminar mundo"
	_confirmacion_borrado.dialog_text = "Esta acción no se puede deshacer."
	_confirmacion_borrado.ok_button_text = "Eliminar mundo"
	_confirmacion_borrado.cancel_button_text = "Conservar mundo"
	_confirmacion_borrado.confirmed.connect(_confirmar_borrado_partida)
	_confirmacion_borrado.exclusive = true
	add_child(_confirmacion_borrado)


func _eliminar_partida(id: String) -> void:
	if id.is_empty() or _confirmacion_borrado == null:
		return
	_id_pendiente_borrar = id
	_confirmacion_borrado.dialog_text = "¿Seguro que quieres borrar el mundo «%s»? Esta acción no se puede deshacer." % _nombre_partida(id)
	_confirmacion_borrado.popup_centered()


func _confirmar_borrado_partida() -> void:
	var id := _id_pendiente_borrar
	_id_pendiente_borrar = ""
	if id.is_empty():
		return
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado) or not servicio_estado.has_method("eliminar_partida"):
		_mostrar_error_carga_partidas()
		return

	if bool(servicio_estado.call("eliminar_partida", id)):
		actualizar_lista()
		status_label.text = "Partida eliminada."
	else:
		status_label.text = "No se pudo eliminar la partida."


func _nombre_partida(id: String) -> String:
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado):
		return "Partida"
	var partidas: Array = servicio_estado.call("obtener_partidas")
	for partida in partidas:
		if str(partida.get("id", "")) == id:
			return str(partida.get("nombre", "Partida"))
	return "Partida"


func _configurar_diseno_responsive() -> void:
	var viewport_size := get_viewport_rect().size
	var compacto := viewport_size.x < 720.0 or viewport_size.y < 560.0
	var margen_horizontal := 12 if viewport_size.x < 520.0 else (18 if compacto else 26)
	var margen_vertical := 10 if viewport_size.y < 460.0 else (14 if compacto else 22)
	panel_margin.add_theme_constant_override("margin_left", margen_horizontal)
	panel_margin.add_theme_constant_override("margin_right", margen_horizontal)
	panel_margin.add_theme_constant_override("margin_top", margen_vertical)
	panel_margin.add_theme_constant_override("margin_bottom", margen_vertical)
	column.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES if compacto else MENU_LAYOUT.SEPARACION_COLUMNAS)
	if _editor_container != null:
		_editor_container.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS if compacto else MENU_LAYOUT.SEPARACION_COMPONENTES)
		if _aspectos_list != null:
			var ancho_util := maxf(180.0, viewport_size.x - margen_horizontal * 2.0 - 80.0)
			_aspectos_list.max_columns = clampi(int(ancho_util / 76.0), 2, 8)
			_aspectos_list.fixed_column_width = clampi(int(ancho_util / float(_aspectos_list.max_columns)), 58, 84)
			var alto_icono := 44 if compacto else 56
			_aspectos_list.fixed_icon_size = Vector2i(alto_icono, alto_icono)
			_aspectos_list.custom_minimum_size.y = 92 if compacto else 124


func _construir_editor_partida() -> void:
	_editor_container = VBoxContainer.new()
	_editor_container.name = "WorldEditor"
	_editor_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_container.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)

	_editor_scroll = ScrollContainer.new()
	_editor_scroll.name = "EditorScroll"
	_editor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_editor_container.add_child(_editor_scroll)

	_editor_form = VBoxContainer.new()
	_editor_form.name = "EditorFields"
	_editor_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_form.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	_editor_scroll.add_child(_editor_form)

	var label_mundo := Label.new()
	label_mundo.text = "Nombre del mundo"
	_editor_form.add_child(label_mundo)
	_nombre_mundo_input = LineEdit.new()
	_nombre_mundo_input.custom_minimum_size = Vector2(0, 36)
	_nombre_mundo_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nombre_mundo_input.max_length = 64
	_editor_form.add_child(_nombre_mundo_input)

	var label_personaje := Label.new()
	label_personaje.text = "Nombre del personaje"
	_editor_form.add_child(label_personaje)
	_nombre_personaje_input = LineEdit.new()
	_nombre_personaje_input.custom_minimum_size = Vector2(0, 36)
	_nombre_personaje_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nombre_personaje_input.max_length = 48
	_editor_form.add_child(_nombre_personaje_input)

	var label_genero := Label.new()
	label_genero.text = "Género"
	_editor_form.add_child(label_genero)
	_genero_input = OptionButton.new()
	_genero_input.custom_minimum_size = Vector2(0, 36)
	_genero_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for valor in ["El", "Ella", "Elle", "Eso", "Texto libre", "Sin género"]:
		_genero_input.add_item(valor)
	_genero_input.item_selected.connect(_al_cambiar_genero_edicion)
	_editor_form.add_child(_genero_input)

	_genero_libre_input = LineEdit.new()
	_genero_libre_input.custom_minimum_size = Vector2(0, 34)
	_genero_libre_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_genero_libre_input.placeholder_text = "Escribe tu género"
	_genero_libre_input.visible = false
	_editor_form.add_child(_genero_libre_input)

	var datos_fila := HBoxContainer.new()
	datos_fila.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COLUMNAS)
	_editor_form.add_child(datos_fila)
	var columna_semilla := VBoxContainer.new()
	columna_semilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos_fila.add_child(columna_semilla)
	var label_semilla := Label.new()
	label_semilla.text = "Semilla"
	columna_semilla.add_child(label_semilla)
	_semilla_label = Label.new()
	_semilla_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_semilla_label.add_theme_color_override("font_color", Color(0.78, 0.68, 0.52, 1))
	columna_semilla.add_child(_semilla_label)

	var columna_especie := VBoxContainer.new()
	columna_especie.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	datos_fila.add_child(columna_especie)
	var label_especie := Label.new()
	label_especie.text = "Especie"
	columna_especie.add_child(label_especie)
	_especie_label = Label.new()
	_especie_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_especie_label.add_theme_color_override("font_color", Color(0.78, 0.68, 0.52, 1))
	columna_especie.add_child(_especie_label)

	var label_aspecto := Label.new()
	label_aspecto.text = "Aspecto del personaje"
	label_aspecto.visible = false
	_editor_form.add_child(label_aspecto)
	_aspectos_list = ItemList.new()
	_aspectos_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aspectos_list.max_columns = 6
	_aspectos_list.fixed_column_width = 72
	_aspectos_list.fixed_icon_size = Vector2i(56, 56)
	_aspectos_list.icon_mode = ItemList.ICON_MODE_TOP
	_aspectos_list.select_mode = ItemList.SELECT_SINGLE
	_aspectos_list.visible = false
	_editor_form.add_child(_aspectos_list)
	_cargar_aspectos_edicion()

	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	_editor_container.add_child(botones)
	var guardar := Button.new()
	guardar.text = "Guardar"
	guardar.custom_minimum_size = Vector2(0, 42)
	guardar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guardar.pressed.connect(_guardar_edicion_partida)
	botones.add_child(guardar)

	column.add_child(_editor_container)
	column.move_child(_editor_container, 2)
	PIXEL_UI_THEME.apply(_editor_container)
	_editor_container.visible = false
	_configurar_diseno_responsive()

func _cargar_aspectos_edicion() -> void:
	_aspectos_list.clear()
	var directorio := DirAccess.open("res://assets/art/kingdom/Torres/Personajes/skins/")
	if directorio == null:
		return
	var archivos := directorio.get_files()
	archivos.sort()
	for archivo in archivos:
		if archivo.get_extension().to_lower() not in ["png", "webp", "jpg", "jpeg"]:
			continue
		var ruta := "res://assets/art/kingdom/Torres/Personajes/skins/" + archivo
		var textura := load(ruta) as Texture2D
		if textura == null:
			continue
		_aspectos_list.add_icon_item(textura, true)
		var indice := _aspectos_list.item_count - 1
		_aspectos_list.set_item_text(indice, archivo.get_basename())
		_aspectos_list.set_item_metadata(indice, ruta)


func _al_cambiar_genero_edicion(indice: int) -> void:
	_genero_libre_input.visible = indice == 4


func _editar_partida(id: String) -> void:
	if id.is_empty():
		return
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado) or not servicio_estado.has_method("obtener_datos_edicion_partida"):
		_mostrar_error_carga_partidas()
		return
	var datos_variant: Variant = servicio_estado.call("obtener_datos_edicion_partida", id)
	var datos: Dictionary = datos_variant if datos_variant is Dictionary else {}
	if datos.is_empty():
		_mostrar_estado_edicion("No se encontró ese mundo.")
		return
	if _editor_container == null:
		_construir_editor_partida()

	_id_pendiente_editar = id
	title_label.visible = true
	title_label.text = "Editar mundo"
	subtitle_label.visible = false
	scroll_container.visible = false
	create_button.visible = false
	status_label.visible = false
	_editor_container.visible = true
	_nombre_mundo_input.text = str(datos.get("nombre_mundo", "Partida"))
	_semilla_label.text = str(datos.get("semilla", "—"))

	var personaje: Dictionary = {}
	var variante_personaje: Variant = datos.get("personaje", {})
	if variante_personaje is Dictionary:
		personaje = variante_personaje as Dictionary
	_nombre_personaje_input.text = str(personaje.get("nombre", ""))
	_especie_label.text = _nombre_especie(personaje.get("especie", {}))
	var genero := str(personaje.get("genero", "El"))
	var indice_genero := _indice_genero(genero)
	_genero_input.select(indice_genero)
	_genero_libre_input.text = genero if indice_genero == 4 else ""
	_genero_libre_input.visible = indice_genero == 4

	var skin_path := str(personaje.get("skin", ""))
	var seleccionado := false
	for i in range(_aspectos_list.item_count):
		if str(_aspectos_list.get_item_metadata(i)) == skin_path:
			_aspectos_list.select(i)
			seleccionado = true
			break
	if not seleccionado and _aspectos_list.item_count > 0:
		_aspectos_list.select(0)


func _nombre_especie(valor: Variant) -> String:
	if valor is Dictionary:
		var especie: Dictionary = valor as Dictionary
		return str(especie.get("nombre", especie.get("name", especie.get("clave", "No especificada"))))
	if valor is String and not str(valor).strip_edges().is_empty():
		return str(valor)
	return "No especificada"


func _indice_genero(genero: String) -> int:
	match genero.strip_edges().to_lower():
		"el": return 0
		"ella": return 1
		"elle": return 2
		"eso": return 3
		"sin_genero", "sin género": return 5
		_: return 4


func _guardar_edicion_partida() -> void:
	if _id_pendiente_editar.is_empty():
		return
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado) or not servicio_estado.has_method("actualizar_personaje_partida"):
		_mostrar_error_carga_partidas()
		return
	var nombre_mundo := _nombre_mundo_input.text.strip_edges()
	var nombre_personaje := _nombre_personaje_input.text.strip_edges()
	if nombre_mundo.is_empty():
		_mostrar_estado_edicion("El nombre del mundo no puede estar vacío.")
		return
	if nombre_personaje.is_empty():
		_mostrar_estado_edicion("El nombre del personaje no puede estar vacío.")
		return
	var seleccionados := _aspectos_list.get_selected_items()

	var genero := _genero_input.get_item_text(_genero_input.selected)
	if _genero_input.selected == 4:
		genero = _genero_libre_input.text.strip_edges()
		if genero.is_empty():
			_mostrar_estado_edicion("Escribe el género del personaje.")
			return
	elif _genero_input.selected == 5:
		genero = "sin_genero"

	var skin_path := str(_aspectos_list.get_item_metadata(seleccionados[0])) if not seleccionados.is_empty() else ""
	if bool(servicio_estado.call("actualizar_personaje_partida", _id_pendiente_editar, nombre_mundo, nombre_personaje, genero, skin_path)):
		_id_pendiente_editar = ""
		_salir_editor_partida()
		actualizar_lista()
		_mostrar_estado_edicion("Cambios guardados.")
	else:
		_mostrar_estado_edicion("No se pudieron guardar los cambios.")


func _mostrar_estado_edicion(mensaje: String) -> void:
	status_label.visible = true
	status_label.text = mensaje


func _cancelar_edicion_partida() -> void:
	_id_pendiente_editar = ""
	_salir_editor_partida()


func _salir_editor_partida() -> void:
	if _editor_container != null:
		_editor_container.visible = false
	scroll_container.visible = true
	create_button.visible = true
	subtitle_label.visible = false
	title_label.visible = true
	title_label.text = "Partidas"


func _on_create_pressed() -> void:
	character_creation.z_index = 4000
	character_creation.open("nueva_partida")


func _cerrar_o_volver() -> void:
	# En edición la X cancela y vuelve a la lista; desde la lista cierra el selector.
	if _editor_container != null and _editor_container.visible:
		_cancelar_edicion_partida()
		return
	_on_back_pressed()


func _on_back_pressed() -> void:
	queue_free()


func _on_character_cancelled() -> void:
	status_label.text = "Creación de personaje cancelada."


func _on_character_confirmed(
	config: Dictionary,
	_action: String
) -> void:
	var servicio_estado := _obtener_servicio_estado()
	if not _servicio_estado_disponible(servicio_estado) or not servicio_estado.has_method("crear_partida") or not servicio_estado.has_method("iniciar_partida"):
		_mostrar_error_carga_partidas()
		return
	var nombre_partida := str(config.get("nombre_partida", "")).strip_edges()
	var semilla := str(config.get("semilla", "")).strip_edges()
	if nombre_partida.is_empty():
		status_label.text = "Ponle un nombre a la partida."
		return

	var id: String = str(servicio_estado.call(
		"crear_partida",
		nombre_partida,
		semilla,
		config
	))

	if id.is_empty():
		status_label.text = "No se pudo crear la partida."
		return

	visible = false

	if not bool(servicio_estado.call("iniciar_partida", id)):
		visible = true
		status_label.text = "Se creó la partida, pero no pudo abrirse."
