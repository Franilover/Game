extends RefCounted
class_name PixelUITheme

# Texturas opcionales: si todavía no existen, Godot conserva los estilos actuales.
const UI_DIR := "res://assets/art/UI/Menus/"
const THEME_CONFIG_PATH := "user://ui_theme.cfg"
const DEFAULT_THEME := "Default"
const BASE_THEME_ASSETS := ["background.png", "background_flotante.png", "bar_fill_eterium.png", "bar_fill_health.png", "bar_fill_stamina.png", "bar_frame.png", "button_disabled.png", "button_hover.png", "button_normal.png", "button_pressed.png", "input_frame.png", "slot_area.png", "slot_damage.png", "slot_eterium.png", "slot_frame.png", "slot_life.png", "slot_selected.png"]
static var _current_theme := ""
const SHARED_ASSET_LIBRARY: Script = preload("res://scripts/shared/assets/shared_asset_library.gd")
static var _style_cache: Dictionary = {}
static var _focus_style: StyleBoxEmpty = null
static var _button_fallback: StyleBoxFlat = null
const PIXEL_TITLE_FONT: Font = preload("res://assets/fonts/Pixelgrafia.ttf")
const CLOSE_BUTTON_TEXTURE: Texture2D = preload("res://assets/art/UI/Menus/Default/X Button.png")


static func available_themes() -> PackedStringArray:
	var themes := PackedStringArray()
	_recopilar_temas(UI_DIR, "", themes)
	themes.sort()
	return themes


static func _recopilar_temas(ruta: String, ruta_relativa: String, temas: PackedStringArray) -> void:
	var directorios := DirAccess.get_directories_at(ruta)
	directorios.sort()
	for directorio in directorios:
		var carpeta := ruta.path_join(directorio)
		var relativa := directorio if ruta_relativa.is_empty() else ruta_relativa.path_join(directorio)
		for archivo in ["button_normal.png", "background_flotante.png", "input_frame.png"]:
			if ResourceLoader.exists(carpeta.path_join(archivo)):
				temas.append(relativa)
				break
		_recopilar_temas(carpeta, relativa, temas)


static func current_theme() -> String:
	if not _current_theme.is_empty():
		return _current_theme
	var config := ConfigFile.new()
	if config.load(THEME_CONFIG_PATH) == OK:
		_current_theme = str(config.get_value("ui", "theme", DEFAULT_THEME))
	var themes := available_themes()
	# Compatibilidad con partidas que todavía guardan el nombre anterior.
	var tema_anterior := _current_theme == "Clásico"
	if tema_anterior:
		_current_theme = DEFAULT_THEME
	if not themes.has(_current_theme):
		_current_theme = DEFAULT_THEME if themes.has(DEFAULT_THEME) else (themes[0] if not themes.is_empty() else "")
		_save_theme()
	elif tema_anterior:
		_save_theme()
	return _current_theme


static func set_theme(theme_name: String) -> bool:
	if not available_themes().has(theme_name):
		return false
	_current_theme = theme_name
	_style_cache.clear()
	_save_theme()
	return true


static func _save_theme() -> void:
	var config := ConfigFile.new()
	config.set_value("ui", "theme", _current_theme)
	var error := config.save(THEME_CONFIG_PATH)
	if error != OK:
		push_warning("PixelUITheme: no se pudo guardar el tema seleccionado.")


static func _texture_path(file_name: String) -> String:
	if not BASE_THEME_ASSETS.has(file_name):
		return ""
	var theme_name := current_theme()
	var theme_path := UI_DIR.path_join(theme_name).path_join(file_name)
	if not theme_name.is_empty() and ResourceLoader.exists(theme_path):
		return theme_path

	# Los temas incompletos heredan únicamente del tema Default.
	# Ya no se consultan sprites en la raíz de Menus: los recursos viven dentro de cada tema.
	var default_path := UI_DIR.path_join(DEFAULT_THEME).path_join(file_name)
	if ResourceLoader.exists(default_path):
		return default_path
	return ""


static func apply(root: Control, use_pixel_titles: bool = true, force: bool = false) -> void:
	current_theme()
	if not is_instance_valid(root):
		return
	_apply_control(root, use_pixel_titles, force)
	_vigilar_panel_menu(root)
	_vigilar_interaccion(root)
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		_apply_control(control, use_pixel_titles, force)
		_vigilar_panel_menu(control)
		_vigilar_interaccion(control)


static func refresh_tree(root: Node) -> void:
	if not is_instance_valid(root):
		return
	current_theme()
	# Regenerar estilos y actualizar controles ya instanciados al cambiar de tema.
	_style_cache.clear()
	if root is Control:
		var root_control := root as Control
		if root_control.has_meta("pixel_ui_theme_applied"):
			_apply_control(root_control, bool(root_control.get_meta("pixel_ui_theme_applied")), true)
		_refrescar_recursos_tematicos(root_control)
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if control.has_meta("pixel_ui_theme_applied"):
			_apply_control(control, bool(control.get_meta("pixel_ui_theme_applied")), true)
		_refrescar_recursos_tematicos(control)
	# Algunos componentes conservan estilos/texturas manuales creados en _ready.
	# Se les pide re-enlazarlos sin reconstruir ni cerrar la interfaz.
	if root.has_method("refresh_ui_theme"):
		root.call("refresh_ui_theme")
	for node in root.find_children("*", "", true, false):
		if node.has_method("refresh_ui_theme"):
			node.call("refresh_ui_theme")


static func _textura_del_tema_actual(textura: Texture2D) -> Texture2D:
	if textura == null:
		return null
	var ruta := textura.resource_path
	if ruta.is_empty() or not ruta.begins_with(UI_DIR):
		return textura
	var nombre := ruta.get_file()
	if not BASE_THEME_ASSETS.has(nombre):
		return textura
	var reemplazo := theme_texture(nombre)
	return reemplazo if reemplazo != null else textura


static func _refrescar_recursos_tematicos(control: Control) -> void:
	# Reemplazar texturas directas que fueron cargadas desde un tema anterior.
	if control is TextureRect:
		var rect := control as TextureRect
		var textura_rect := _textura_del_tema_actual(rect.texture)
		if textura_rect != rect.texture:
			rect.texture = textura_rect
	elif control is TextureButton:
		var boton_textura := control as TextureButton
		boton_textura.texture_normal = _textura_del_tema_actual(boton_textura.texture_normal)
		boton_textura.texture_pressed = _textura_del_tema_actual(boton_textura.texture_pressed)
		boton_textura.texture_hover = _textura_del_tema_actual(boton_textura.texture_hover)
		boton_textura.texture_disabled = _textura_del_tema_actual(boton_textura.texture_disabled)
		boton_textura.texture_focused = _textura_del_tema_actual(boton_textura.texture_focused)
	elif control is TextureProgressBar:
		var barra_textura := control as TextureProgressBar
		barra_textura.texture_under = _textura_del_tema_actual(barra_textura.texture_under)
		barra_textura.texture_over = _textura_del_tema_actual(barra_textura.texture_over)
		barra_textura.texture_progress = _textura_del_tema_actual(barra_textura.texture_progress)
	elif control is NinePatchRect:
		var nueve_parches := control as NinePatchRect
		nueve_parches.texture = _textura_del_tema_actual(nueve_parches.texture)

	# También refrescar StyleBoxTexture asignados manualmente (inventario,
	# comercio, calendario, Garudex, etc.) conservando sus márgenes y estados.
	for nombre_estilo in ["panel", "normal", "hover", "pressed", "disabled", "focus", "background", "fill", "grabber_area", "grabber_area_highlight"]:
		if not control.has_theme_stylebox_override(nombre_estilo):
			continue
		var estilo := control.get_theme_stylebox(nombre_estilo)
		if not estilo is StyleBoxTexture:
			continue
		var estilo_textura := estilo as StyleBoxTexture
		var textura_nueva := _textura_del_tema_actual(estilo_textura.texture)
		if textura_nueva == estilo_textura.texture:
			continue
		var estilo_nuevo := estilo_textura.duplicate() as StyleBoxTexture
		estilo_nuevo.texture = textura_nueva
		control.add_theme_stylebox_override(nombre_estilo, estilo_nuevo)


static func _obtener_estilo_foco() -> StyleBoxEmpty:
	if _focus_style == null:
		_focus_style = StyleBoxEmpty.new()
	return _focus_style


static func focus_style() -> StyleBoxEmpty:
	return _obtener_estilo_foco()


static func button_fallback_style() -> StyleBoxFlat:
	if _button_fallback == null:
		_button_fallback = StyleBoxFlat.new()
		_button_fallback.bg_color = Color("#302014")
		_button_fallback.border_color = Color("#9B7950")
		_button_fallback.set_border_width_all(2)
	return _button_fallback


static func theme_texture(file_name: String) -> Texture2D:
	var ruta := _texture_path(file_name)
	if ruta.is_empty():
		return null
	return SHARED_ASSET_LIBRARY.textura(ruta)


static func _texture_style(file_name: String, margins: int = 8) -> StyleBoxTexture:
	var ruta := _texture_path(file_name)
	if ruta.is_empty():
		return null
	var clave := "%s:%d" % [ruta, margins]
	var cache: Variant = _style_cache.get(clave)
	if cache is StyleBoxTexture and is_instance_valid(cache):
		return cache as StyleBoxTexture

	var texture: Texture2D = theme_texture(file_name)
	if texture == null:
		return null
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = margins
	style.texture_margin_top = margins
	style.texture_margin_right = margins
	style.texture_margin_bottom = margins
	style.draw_center = true
	_style_cache[clave] = style
	return style

static func slot_style(selected: bool = false) -> StyleBoxTexture:
	return _texture_style("slot_selected.png" if selected else "slot_frame.png", 5)


static func button_surface_style() -> StyleBoxTexture:
	return _texture_style("button_normal.png", 5)


static func button_hover_style() -> StyleBoxTexture:
	return _texture_style("button_hover.png", 5)


static func button_pressed_style() -> StyleBoxTexture:
	return _texture_style("button_pressed.png", 5)


static func button_disabled_style() -> StyleBoxTexture:
	return _texture_style("button_disabled.png", 5)


static func floating_surface_style() -> StyleBoxTexture:
	return _texture_style("background_flotante.png", 5)


static func _background_role_for(control: Control) -> String:
	var current: Node = control
	while current != null:
		if current.has_meta("ui_background_role"):
			var role := str(current.get_meta("ui_background_role")).strip_edges().to_lower()
			if role in ["fixed", "floating", "button"]:
				return role
		current = current.get_parent()
	return "fixed"


static func _apply_control(control: Control, use_pixel_titles: bool = true, force: bool = false) -> void:
	if not force and control.has_meta("pixel_ui_theme_applied") and bool(control.get_meta("pixel_ui_theme_applied")) == use_pixel_titles:
		return
	# El juego no usa tooltips emergentes: la información vive en sus paneles y etiquetas.
	control.tooltip_text = ""
	if control is TextureRect and control.has_meta("ui_theme_texture"):
		var themed_texture := theme_texture(str(control.get_meta("ui_theme_texture")))
		if themed_texture != null:
			(control as TextureRect).texture = themed_texture
	# Pixelgrafia queda reservada para encabezados; el resto usa la fuente Open Sans integrada en Godot.
	var control_name := control.name.to_lower()
	var is_title := control_name == "title" or control_name.ends_with("_title") or control_name.begins_with("title_") or control_name == "heading" or control_name.ends_with("_heading")
	if use_pixel_titles and is_title and (control is Label or control is RichTextLabel):
		control.add_theme_font_override("font", PIXEL_TITLE_FONT)

	# Unificar el contorno de los textos con el acabado que ya usa Admin.
	# El borde oscuro mejora el contraste sin cambiar la tipografía ni los sprites.
	if control is Label or control is RichTextLabel or control is CheckBox or control is OptionButton or control is LineEdit or control is TextEdit:
		control.add_theme_color_override("font_outline_color", Color("#302014"))
		control.add_theme_constant_override("outline_size", 2)

	# El foco de teclado no debe dibujar el contorno blanco predeterminado de Godot.
	# Los estados normal, hover y pressed ya tienen el diseño visual propio del juego.
	if control is BaseButton:
		control.add_theme_stylebox_override("focus", _obtener_estilo_foco())
		var is_hand_slot := control is Button and control.name.ends_with("HandSlot")
		if is_hand_slot:
			var hand_slot: StyleBox = slot_style(false)
			var selected_hand_slot: StyleBox = slot_style(true)
			if hand_slot != null:
				control.add_theme_stylebox_override("normal", hand_slot)
				control.add_theme_stylebox_override(
					"hover", selected_hand_slot if selected_hand_slot != null else hand_slot
				)
				control.add_theme_stylebox_override(
					"pressed", selected_hand_slot if selected_hand_slot != null else hand_slot
				)
				control.add_theme_stylebox_override("disabled", hand_slot)
		else:
			var normal: StyleBox = button_surface_style()
			var hover: StyleBox = button_hover_style()
			var pressed: StyleBox = button_pressed_style()
			var disabled: StyleBox = button_disabled_style()
			if normal == null:
				normal = button_fallback_style()
			if hover == null:
				hover = normal
			if pressed == null:
				pressed = normal
			if disabled == null:
				disabled = normal
			control.add_theme_stylebox_override("normal", normal)
			control.add_theme_stylebox_override("hover", hover)
			control.add_theme_stylebox_override("pressed", pressed)
			control.add_theme_stylebox_override("disabled", disabled)

	if control is Button:
		var button := control as Button
		var close_name := control.name.to_lower()
		var is_close_button := button.text.strip_edges().to_lower() in ["×", "✕", "x"] or close_name.contains("close") or close_name.contains("cerrar")
		if is_close_button:
			button.text = ""
			button.icon = CLOSE_BUTTON_TEXTURE
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.expand_icon = true
			button.icon_max_width = 26
			button.flat = true
			if button.custom_minimum_size.x < 30.0 or button.custom_minimum_size.y < 30.0:
				button.custom_minimum_size = Vector2(maxf(30.0, button.custom_minimum_size.x), maxf(30.0, button.custom_minimum_size.y))
		# Texto claro con contorno oscuro para mantener la legibilidad.
		control.add_theme_color_override("font_color", Color("#FFF3D6"))
		control.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
		control.add_theme_color_override("font_pressed_color", Color("#F2DDB8"))
		control.add_theme_color_override("font_disabled_color", Color("#D0C3A8"))
		control.add_theme_color_override("font_outline_color", Color("#302014"))
		control.add_theme_constant_override("outline_size", 2)

	if control is Panel or control is PanelContainer:
		var background_role := _background_role_for(control)
		var background_file := "background.png"
		match background_role:
			"floating":
				background_file = "background_flotante.png"
			"button":
				background_file = "button_normal.png"
		# El fondo flotante usa el mismo margen de nueve sectores que button_normal:
		# conserva sus bordes y escala el centro sin deformar el marco.
		var background_margins := 5 if background_role in ["floating", "button"] else 0
		var panel_background := _texture_style(background_file, background_margins)
		if panel_background != null:
			control.add_theme_stylebox_override("panel", panel_background)

	if control is LineEdit:
		var input_style := _texture_style("input_frame.png", 4)
		if input_style != null:
			control.add_theme_stylebox_override("normal", input_style)
			control.add_theme_stylebox_override("focus", input_style)

	if control is ItemList:
		var list_style := _texture_style("input_frame.png", 4)
		if list_style != null:
			control.add_theme_stylebox_override("panel", list_style)

	if control is ProgressBar:
		var bar_background := _texture_style("bar_frame.png", 3)
		var fill_name := "bar_fill_health.png"
		match control.name:
			"HealthBar":
				fill_name = "bar_fill_health.png"
			"EteriumBar":
				fill_name = "bar_fill_eterium.png"
			"StaminaBar":
				fill_name = "bar_fill_stamina.png"
		var bar_fill := _texture_style(fill_name, 2)
		if bar_background != null:
			control.add_theme_stylebox_override("background", bar_background)
		if bar_fill != null:
			control.add_theme_stylebox_override("fill", bar_fill)

	control.set_meta("pixel_ui_theme_applied", use_pixel_titles)


# Respuesta táctil compartida: escala breve, sin cambiar el tamaño reservado en contenedores.
static func _vigilar_interaccion(control: Control) -> void:
	if not control is BaseButton:
		return
	var boton := control as BaseButton
	if boton.has_meta("ui_disable_hover_animation"):
		return
	if boton.has_meta("pixel_ui_hover_watched"):
		return
	boton.set_meta("pixel_ui_hover_watched", true)
	boton.set_meta("pixel_ui_hover_scale", boton.scale)
	boton.mouse_entered.connect(_animar_boton.bind(boton, Vector2(1.035, 1.035), 0.12))
	boton.mouse_exited.connect(_restaurar_boton.bind(boton))
	boton.button_down.connect(_animar_boton.bind(boton, Vector2(0.975, 0.975), 0.07))
	boton.button_up.connect(_restaurar_boton.bind(boton))
	boton.tree_exiting.connect(_detener_animacion_boton.bind(boton))


static func _animar_boton(boton: BaseButton, factor: Vector2, duracion: float) -> void:
	if not is_instance_valid(boton) or boton.disabled:
		return
	boton.pivot_offset = boton.size * 0.5
	var base: Vector2 = boton.get_meta("pixel_ui_hover_scale", Vector2.ONE)
	var tween := _nuevo_tween_boton(boton)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(boton, "scale", base * factor, duracion)


static func _restaurar_boton(boton: BaseButton) -> void:
	if not is_instance_valid(boton):
		return
	var base: Vector2 = boton.get_meta("pixel_ui_hover_scale", Vector2.ONE)
	var factor := Vector2(1.025, 1.025) if boton.is_hovered() and not boton.disabled else Vector2.ONE
	var tween := _nuevo_tween_boton(boton)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(boton, "scale", base * factor, 0.11)


static func _nuevo_tween_boton(boton: BaseButton) -> Tween:
	var anterior: Variant = boton.get_meta("pixel_ui_hover_tween") if boton.has_meta("pixel_ui_hover_tween") else null
	if anterior is Tween and (anterior as Tween).is_running():
		(anterior as Tween).kill()
	var tween := boton.create_tween()
	boton.set_meta("pixel_ui_hover_tween", tween)
	return tween


static func _detener_animacion_boton(boton: BaseButton) -> void:
	if not is_instance_valid(boton) or not boton.has_meta("pixel_ui_hover_tween"):
		return
	var anterior: Variant = boton.get_meta("pixel_ui_hover_tween")
	if anterior is Tween and is_instance_valid(anterior) and (anterior as Tween).is_running():
		(anterior as Tween).kill()
	boton.remove_meta("pixel_ui_hover_tween")


static func _vigilar_panel_menu(control: Control) -> void:
	if not (control is PanelContainer or control is Panel) or control.has_meta("pixel_ui_menu_layout_watched"):
		return
	var anclado_al_centro := is_equal_approx(control.anchor_left, 0.5) and is_equal_approx(control.anchor_right, 0.5) and is_equal_approx(control.anchor_top, 0.5) and is_equal_approx(control.anchor_bottom, 0.5)
	var centrado_por_contenedor := control.get_parent() is CenterContainer
	if anclado_al_centro or centrado_por_contenedor:
		MenuLayout.vigilar_panel_centrado(control)
		control.set_meta("pixel_ui_menu_layout_watched", true)
