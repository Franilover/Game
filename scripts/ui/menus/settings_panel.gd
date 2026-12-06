extends Control
class_name SettingsPanel

signal closed

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")
const UI_BASE_PREVIEW_SCRIPT = preload("res://scripts/ui/base/ui_base_preview.gd")
const CONTROLES := [
	{"label": "Moverse", "keys": "W · A · S · D / FLECHAS"},
	{"label": "Correr / escalar en pared (3D Terror)", "keys": "ALT · CTRL (3D Terror)"},
	{"label": "Dash", "keys": "SHIFT"},
	{"label": "Recuperar Eterium / Curarse / Meditar", "keys": "ESPACIO"},
	{"label": "Acción principal", "keys": "CLIC IZQUIERDO"},
	{"label": "Acción secundaria", "keys": "CLIC DERECHO"},
	{"label": "Selector de mano izquierda", "keys": "Q"},
	{"label": "Selector de mano derecha", "keys": "E"},
	{"label": "Seleccionar objeto en mano / Hotbar", "keys": "1 · 2 · 3 · 4 · 5 · 6"},
	{"label": "Usar dones del compañero", "keys": "1 · 2 · 3"},
	{"label": "Cambiar compañero / Abrir selector", "keys": "R / MANTENER R"},
	{"label": "Misiones", "keys": "F"},
	{"label": "Mapa", "keys": "M"},
	{"label": "Viajar entre reinos", "keys": "CTRL + M"},
	{"label": "Inventario", "keys": "TAB / I"},
	{"label": "Garudex", "keys": "G"},
	{"label": "Pausa", "keys": "ESC"}
]
var _panel: Panel
var _center: CenterContainer
var _overlay: ColorRect
var _cerrando := false
var _ui_modos: Array[Dictionary] = []
var _ui_bases: Array[Dictionary] = []
var _ui_modo_selector: OptionButton = null
var _ui_base_selector: OptionButton = null
var _ui_preview: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_construir_interfaz()
	PIXEL_UI_THEME.apply(self)
	_aplicar_fondos_button()
	get_viewport().size_changed.connect(_ajustar_panel_a_pantalla)
	_ajustar_panel_a_pantalla()
	MENU_LAYOUT.vigilar_panel_centrado(_panel, 16.0)
	MENU_MOTION.mostrar(_panel, _overlay)


func _construir_interfaz() -> void:
	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.02, 0.015, 0.01, 0.82)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)

	_panel = Panel.new()
	_panel.set_meta("ui_background_role", "floating")
	_panel.custom_minimum_size = Vector2(620.0, 540.0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_center.add_child(_panel)

	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 24)
	margen.add_theme_constant_override("margin_top", 20)
	margen.add_theme_constant_override("margin_right", 24)
	margen.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margen)

	var scroll_general := ScrollContainer.new()
	scroll_general.name = "SettingsContentScroll"
	scroll_general.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_general.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_general.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen.add_child(scroll_general)

	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 10)
	scroll_general.add_child(columna)

	var titulo_panel := _crear_seccion_button(columna, "SettingsTitlePanel", 8)
	var titulo := Label.new()
	titulo.text = "Configuración"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 27)
	titulo_panel.add_child(titulo)

	var tema_panel := _crear_seccion_button(columna, "SettingsThemePanel", 8)
	var tema_fila := HBoxContainer.new()
	tema_fila.add_theme_constant_override("separation", 12)
	tema_panel.add_child(tema_fila)
	var tema_etiqueta := Label.new()
	tema_etiqueta.text = "Tema de interfaz"
	tema_etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tema_etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tema_fila.add_child(tema_etiqueta)
	var selector_tema := OptionButton.new()
	selector_tema.name = "ThemeSelector"
	selector_tema.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var temas := PIXEL_UI_THEME.available_themes()
	for tema in temas:
		selector_tema.add_item(tema)
	var tema_actual := PIXEL_UI_THEME.current_theme()
	var indice_tema := temas.find(tema_actual)
	if indice_tema >= 0:
		selector_tema.select(indice_tema)
	selector_tema.item_selected.connect(_on_tema_seleccionado.bind(temas))
	tema_fila.add_child(selector_tema)

	_construir_selector_bases_ui(columna)

	var volumen_panel := _crear_seccion_button(columna, "SettingsVolumePanel", 10)
	volumen_panel.add_theme_constant_override("separation", 8)
	_agregar_control_volumen(volumen_panel, "Volumen general", "Master")
	_agregar_control_volumen(volumen_panel, "Música", "Musica")
	_agregar_control_volumen(volumen_panel, "Efectos de sonido", "Efectos")

	var controles_panel := _crear_seccion_button(columna, "SettingsControlsPanel", 10)
	controles_panel.add_theme_constant_override("separation", 6)
	var controles_titulo := Label.new()
	controles_titulo.text = "CONTROLES"
	controles_titulo.add_theme_font_size_override("font_size", 15)
	controles_panel.add_child(controles_titulo)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 90 if get_viewport_rect().size.y < 560.0 else 120)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controles_panel.add_child(scroll)

	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 5)
	scroll.add_child(lista)
	_construir_lista_controles(lista)

	var cerrar := Button.new()
	cerrar.text = "Volver"
	cerrar.custom_minimum_size = Vector2(0, 40)
	cerrar.pressed.connect(_cerrar)
	columna.add_child(cerrar)


func _construir_selector_bases_ui(contenedor: VBoxContainer) -> void:
	var seccion := _crear_seccion_button(contenedor, "SettingsUIBasesPanel", 8)
	var titulo := Label.new()
	titulo.text = "BASES DE INTERFAZ"
	titulo.add_theme_font_size_override("font_size", 15)
	seccion.add_child(titulo)
	_ui_modos = UI_BASE_SETTINGS.obtener_modos()
	var fila_modo := HBoxContainer.new()
	fila_modo.add_theme_constant_override("separation", 10)
	seccion.add_child(fila_modo)
	var etiqueta_modo := Label.new()
	etiqueta_modo.text = "Modo de juego"
	etiqueta_modo.custom_minimum_size.x = 118.0
	etiqueta_modo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila_modo.add_child(etiqueta_modo)
	_ui_modo_selector = OptionButton.new()
	_ui_modo_selector.name = "UIBaseModeSelector"
	_ui_modo_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for modo in _ui_modos:
		_ui_modo_selector.add_item(str(modo.get("nombre", "Modo")))
		_ui_modo_selector.set_item_metadata(_ui_modo_selector.item_count - 1, str(modo.get("id", "")))
	var modo_activo := UI_BASE_SETTINGS.obtener_modo_activo()
	for i in range(_ui_modo_selector.item_count):
		if str(_ui_modo_selector.get_item_metadata(i)) == modo_activo:
			_ui_modo_selector.select(i)
			break
	_ui_modo_selector.item_selected.connect(_al_seleccionar_modo_ui)
	fila_modo.add_child(_ui_modo_selector)
	var fila_base := HBoxContainer.new()
	fila_base.add_theme_constant_override("separation", 10)
	seccion.add_child(fila_base)
	var etiqueta_base := Label.new()
	etiqueta_base.text = "Diseño"
	etiqueta_base.custom_minimum_size.x = 118.0
	etiqueta_base.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila_base.add_child(etiqueta_base)
	_ui_base_selector = OptionButton.new()
	_ui_base_selector.name = "UIBasePresetSelector"
	_ui_base_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ui_base_selector.item_selected.connect(_al_seleccionar_base_ui)
	fila_base.add_child(_ui_base_selector)
	var preview_titulo := Label.new()
	preview_titulo.text = "VISTA PREVIA DEL HUD"
	preview_titulo.add_theme_font_size_override("font_size", 10)
	seccion.add_child(preview_titulo)
	_ui_preview = UI_BASE_PREVIEW_SCRIPT.new() as Control
	_ui_preview.name = "UIBasePreview"
	_ui_preview.custom_minimum_size = Vector2(0.0, 112.0)
	_ui_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seccion.add_child(_ui_preview)
	var nota := Label.new()
	nota.text = "Cada modo guarda su diseño por separado. La vista previa es orientativa."
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.add_theme_font_size_override("font_size", 10)
	seccion.add_child(nota)
	if not _ui_modos.is_empty():
		_actualizar_selector_bases_ui()


func _al_seleccionar_modo_ui(indice: int) -> void:
	if indice < 0 or indice >= _ui_modos.size():
		return
	var modo := str(_ui_modos[indice].get("id", ""))
	if not UI_BASE_SETTINGS.establecer_modo_activo(modo):
		return
	_actualizar_selector_bases_ui()
	_aplicar_bases_ui_en_runtime()


func _actualizar_selector_bases_ui() -> void:
	if not is_instance_valid(_ui_modo_selector) or not is_instance_valid(_ui_base_selector):
		return
	var indice_modo := _ui_modo_selector.selected
	if indice_modo < 0 or indice_modo >= _ui_modos.size():
		indice_modo = 0
		_ui_modo_selector.select(indice_modo)
	var modo := str(_ui_modos[indice_modo].get("id", ""))
	_ui_bases = UI_BASE_SETTINGS.obtener_bases(modo)
	_ui_base_selector.clear()
	var base_guardada := UI_BASE_SETTINGS.obtener_base(modo)
	var indice_base := 0
	for i in range(_ui_bases.size()):
		var base: Dictionary = _ui_bases[i]
		_ui_base_selector.add_item(str(base.get("nombre", "Diseño")))
		_ui_base_selector.set_item_metadata(i, str(base.get("id", "")))
		if str(base.get("id", "")) == base_guardada:
			indice_base = i
	if not _ui_bases.is_empty():
		_ui_base_selector.select(indice_base)
		_actualizar_preview_base_ui(modo, str(_ui_bases[indice_base].get("id", UI_BASE_SETTINGS.BASE_ORIGINAL)))


func _al_seleccionar_base_ui(indice: int) -> void:
	if indice < 0 or indice >= _ui_bases.size() or not is_instance_valid(_ui_modo_selector):
		return
	var indice_modo := _ui_modo_selector.selected
	if indice_modo < 0 or indice_modo >= _ui_modos.size():
		return
	var modo := str(_ui_modos[indice_modo].get("id", ""))
	var base := str(_ui_base_selector.get_item_metadata(indice))
	if not UI_BASE_SETTINGS.establecer_base(modo, base):
		return
	_actualizar_preview_base_ui(modo, base)
	_aplicar_bases_ui_en_runtime()


func _actualizar_preview_base_ui(modo: String, base: String) -> void:
	if is_instance_valid(_ui_preview) and _ui_preview.has_method("configurar"):
		_ui_preview.call("configurar", modo, base)


func _aplicar_bases_ui_en_runtime() -> void:
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("aplicar_base_ui"):
			interfaz.call("aplicar_base_ui")

func _on_tema_seleccionado(indice: int, temas: PackedStringArray) -> void:
	if indice < 0 or indice >= temas.size():
		return
	if not PIXEL_UI_THEME.set_theme(temas[indice]):
		return
	PIXEL_UI_THEME.refresh_tree(get_tree().root)


func _crear_seccion_button(contenedor: VBoxContainer, nombre: String, padding: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = nombre
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.add_child(panel)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", padding)
	margen.add_theme_constant_override("margin_top", padding)
	margen.add_theme_constant_override("margin_right", padding)
	margen.add_theme_constant_override("margin_bottom", padding)
	panel.add_child(margen)

	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override("separation", 6)
	margen.add_child(contenido)
	return contenido


func _aplicar_fondos_button() -> void:
	for nombre in ["SettingsTitlePanel", "SettingsThemePanel", "SettingsUIBasesPanel", "SettingsVolumePanel", "SettingsControlsPanel"]:
		var panel := find_child(nombre, true, false) as PanelContainer
		if panel == null:
			continue
		var fondo := PIXEL_UI_THEME.button_surface_style()
		if fondo != null:
			panel.add_theme_stylebox_override("panel", fondo)


func _ajustar_panel_a_pantalla() -> void:
	if not is_instance_valid(_panel):
		return
	var area := get_viewport_rect().size
	var margen_seguro := 16.0
	var ancho := minf(620.0, maxf(240.0, area.x - margen_seguro * 2.0))
	var alto := minf(540.0, maxf(260.0, area.y - margen_seguro * 2.0))
	_panel.custom_minimum_size = Vector2(ancho, alto)
	_panel.size = Vector2(ancho, alto)
	var controles := find_child("SettingsControlsPanel", true, false) as Control
	if is_instance_valid(controles):
		controles.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _cerrar() -> void:
	if _cerrando:
		return
	_cerrando = true
	MENU_MOTION.ocultar(_panel, _overlay, null, Callable(self, "_emitir_cerrado"))


func _emitir_cerrado() -> void:
	closed.emit()


func _obtener_audio_settings() -> Node:
	return get_node_or_null("/root/AudioSettings")


func _agregar_control_volumen(contenedor: VBoxContainer, titulo: String, bus: String) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	contenedor.add_child(fila)

	var etiqueta := Label.new()
	etiqueta.text = titulo
	etiqueta.custom_minimum_size.x = 150.0 if get_viewport_rect().size.x >= 560.0 else 96.0
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fila.add_child(etiqueta)

	var deslizador := HSlider.new()
	deslizador.min_value = 0.0
	deslizador.max_value = 100.0
	deslizador.step = 1.0
	deslizador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deslizador.custom_minimum_size.x = 160.0 if get_viewport_rect().size.x >= 560.0 else 70.0
	var audio_settings := _obtener_audio_settings()
	deslizador.value = float(audio_settings.call("obtener_volumen", bus)) * 100.0 if audio_settings != null else 100.0
	fila.add_child(deslizador)

	var porcentaje := Label.new()
	porcentaje.custom_minimum_size.x = 36 if get_viewport_rect().size.x < 560.0 else 42
	porcentaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	porcentaje.text = str(roundi(deslizador.value)) + "%"
	fila.add_child(porcentaje)

	deslizador.value_changed.connect(_on_volumen_cambiado.bind(bus, porcentaje))


func _on_volumen_cambiado(valor: float, bus: String, etiqueta: Label) -> void:
	var audio_settings := _obtener_audio_settings()
	if audio_settings == null:
		push_warning("SettingsPanel: no se encontró /root/AudioSettings. Revisa el autoload en project.godot.")
	else:
		audio_settings.call("establecer_volumen", bus, valor / 100.0)
	etiqueta.text = str(roundi(valor)) + "%"


func _construir_lista_controles(lista: VBoxContainer) -> void:
	for control_info in CONTROLES:
		var nombre := str(control_info["label"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 12)
		lista.add_child(fila)

		var etiqueta := Label.new()
		etiqueta.text = nombre
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(etiqueta)

		var tecla := Label.new()
		tecla.text = str(control_info["keys"])
		tecla.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tecla.add_theme_color_override("font_color", Color(0.88, 0.76, 0.56))
		fila.add_child(tecla)


func _obtener_texto_atajos(accion: String) -> String:
	if not InputMap.has_action(accion):
		return "No asignado"

	var nombres: PackedStringArray = []
	for evento in InputMap.action_get_events(accion):
		var texto := evento.as_text().strip_edges()
		if not texto.is_empty() and not nombres.has(texto):
			nombres.append(texto)

	if nombres.is_empty():
		return "No asignado"
	return " / ".join(nombres)
