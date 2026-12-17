extends CanvasLayer
class_name DonesSelectorView
## Selector único: permite equipar un solo Don entre todas las afinidades.

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_MOTION: Script = preload("res://scripts/ui/menu_motion.gd")
const TAM_ICONO := Vector2(30.0, 30.0)
const COLUMNAS := 3

var _system: DonesSystemService = null
var _panel: PanelContainer
var _scroll_principal: ScrollContainer
var _contenido: VBoxContainer
var _selector_afinidad: OptionButton
var _ids_tipos: Array[String] = []
var _actualizando: bool = false


func _ready() -> void:
	add_to_group("dones_selector")
	layer = 45
	visible = false
	_crear_estructura()
	get_viewport().size_changed.connect(_ajustar_panel)
	call_deferred("_ajustar_panel")


func configurar(system: DonesSystemService) -> void:
	_system = system
	if not is_instance_valid(_system):
		return
	for senal in ["selector_tipos_solicitado", "selector_general_solicitado"]:
		if not _system.is_connected(senal, _abrir):
			_system.connect(senal, _abrir)
	if not _system.estado_actualizado.is_connected(_al_estado_actualizado):
		_system.estado_actualizado.connect(_al_estado_actualizado)


func _crear_estructura() -> void:
	_panel = PanelContainer.new()
	_panel.name = "SelectorDonesCompacto"
	_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	add_child(_panel)

	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 7 if lado in ["left", "right"] else 6)
	_panel.add_child(margen)

	_scroll_principal = ScrollContainer.new()
	_scroll_principal.name = "ContenidoDesplazable"
	_scroll_principal.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_principal.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_principal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_principal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margen.add_child(_scroll_principal)

	_contenido = VBoxContainer.new()
	_contenido.add_theme_constant_override("separation", 5)
	_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_principal.add_child(_contenido)


func _ajustar_panel() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var alto_disponible := maxf(150.0, viewport_size.y - 40.0)
	_scroll_principal.custom_minimum_size = Vector2(0.0, minf(420.0, alto_disponible - 24.0))
	_panel.custom_minimum_size = Vector2(clampf(viewport_size.x - 24.0, 220.0, 420.0), 0.0)
	var minimo := _panel.get_combined_minimum_size()
	_panel.size = Vector2(minf(minimo.x, viewport_size.x - 24.0), minf(minimo.y, alto_disponible))
	_panel.position = (viewport_size - _panel.size) * 0.5


func _abrir() -> void:
	_mostrar()


func _mostrar() -> void:
	if not is_instance_valid(_system):
		return
	visible = true
	MENU_MOTION.mostrar(_panel)
	add_to_group("modal_ui")
	_refrescar()


func cerrar() -> void:
	_cerrar()


func _cerrar() -> void:
	if is_instance_valid(_panel) and _panel.visible:
		# El selector sigue siendo modal mientras termina su salida visual.
		MENU_MOTION.ocultar(_panel, null, null, Callable(self, "_finalizar_cierre"))
	else:
		_finalizar_cierre()


func _finalizar_cierre() -> void:
	visible = false
	if is_in_group("modal_ui"):
		remove_from_group("modal_ui")


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	var tecla := event as InputEventKey
	if tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE:
		_cerrar()
		get_viewport().set_input_as_handled()


func _al_estado_actualizado() -> void:
	if visible:
		_refrescar()


func _refrescar() -> void:
	if _actualizando or not is_instance_valid(_contenido) or not is_instance_valid(_system):
		return
	_actualizando = true
	for hijo in _contenido.get_children():
		if hijo != _selector_afinidad:
			hijo.queue_free()

	if not is_instance_valid(_selector_afinidad):
		_selector_afinidad = OptionButton.new()
		_selector_afinidad.name = "SelectorAfinidad"
		_selector_afinidad.custom_minimum_size = Vector2(0.0, 26.0)
		_selector_afinidad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_selector_afinidad.add_theme_font_size_override("font_size", 10)
		_selector_afinidad.item_selected.connect(_al_seleccionar_afinidad)
		_contenido.add_child(_selector_afinidad)
	_actualizar_selector_afinidad()

	var don_equipado := _system.obtener_don_equipado()
	var estado := _crear_etiqueta(
		"Equipado: " + str(don_equipado.get("nombre", "Ninguno"))
	)
	estado.add_theme_font_size_override("font_size", 10)
	_contenido.add_child(estado)
	if not don_equipado.is_empty():
		var quitar := _crear_boton("Quitar Don equipado", func() -> void:
			_system.des_equipar_don()
			_refrescar()
		)
		_contenido.add_child(quitar)

	var categorias := _system.obtener_categorias(_system.obtener_tipo_activo())
	var scroll_dones := ScrollContainer.new()
	scroll_dones.name = "DonesAgrupados"
	scroll_dones.custom_minimum_size = Vector2(0.0, 220.0)
	scroll_dones.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_dones.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_contenido.add_child(scroll_dones)

	var contenido_grupos := VBoxContainer.new()
	contenido_grupos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_grupos.add_theme_constant_override("separation", 4)
	scroll_dones.add_child(contenido_grupos)

	var grupos_con_dones := 0
	for categoria in categorias:
		var categoria_id := str(categoria.get("id", ""))
		var dones_grupo: Array[Dictionary] = []
		for don in _system.obtener_dones(categoria_id):
			var don_id := str(don.get("id", ""))
			if don_id.is_empty() or not _system.esta_aprendido(don_id):
				continue
			if str(don.get("estado", "")) != "publicado":
				continue
			dones_grupo.append(don)
		if dones_grupo.is_empty():
			continue

		grupos_con_dones += 1
		var encabezado := _crear_etiqueta(str(categoria.get("nombre", "Grupo")))
		encabezado.add_theme_font_size_override("font_size", 10)
		contenido_grupos.add_child(encabezado)

		var rejilla_dones := _crear_rejilla()
		contenido_grupos.add_child(rejilla_dones)
		for don in dones_grupo:
			var don_id := str(don.get("id", ""))
			var nombre_don := str(don.get("nombre", don_id))
			var boton_don := _crear_boton_con_icono(
				nombre_don,
				_obtener_icono_don(don),
				func() -> void:
					_system.asignar_don(don_id)
					_cerrar()
			)
			boton_don.tooltip_text = ""
			rejilla_dones.add_child(boton_don)

	if grupos_con_dones == 0:
		contenido_grupos.add_child(_crear_etiqueta("No tienes Dones aprendidos en esta afinidad."))

	_actualizando = false
	call_deferred("_ajustar_panel")


func _actualizar_selector_afinidad() -> void:
	if not is_instance_valid(_system) or not is_instance_valid(_selector_afinidad):
		return
	var tipo_activo := _system.obtener_tipo_activo()
	var tipos := _system.obtener_tipos()
	var opciones: Array[Dictionary] = []
	for clave in ["elementales", "oris", "pactos"]:
		for tipo in tipos:
			var id := str(tipo.get("id", "")).strip_edges()
			var nombre := str(tipo.get("nombre", id)).strip_edges().to_lower()
			if id.to_lower() == clave or nombre == clave:
				opciones.append(tipo)
				break
	_selector_afinidad.clear()
	_ids_tipos.clear()
	for tipo in opciones:
		var id := str(tipo.get("id", ""))
		var clave := str(tipo.get("nombre", id)).strip_edges().to_lower()
		var etiqueta := "Elemental" if clave == "elementales" or id.to_lower() == "elementales" else ("Orística" if clave == "oris" or id.to_lower() == "oris" else "Vínculos")
		_selector_afinidad.add_item(etiqueta)
		_ids_tipos.append(id)
		if id == tipo_activo:
			_selector_afinidad.select(_ids_tipos.size() - 1)


func _al_seleccionar_afinidad(indice: int) -> void:
	if not is_instance_valid(_system) or indice < 0 or indice >= _ids_tipos.size():
		return
	var tipo_id := _ids_tipos[indice]
	if tipo_id != _system.obtener_tipo_activo():
		_system.cambiar_tipo(tipo_id)
	_refrescar()


func _crear_rejilla() -> GridContainer:
	var rejilla := GridContainer.new()
	rejilla.columns = COLUMNAS
	rejilla.add_theme_constant_override("h_separation", 4)
	rejilla.add_theme_constant_override("v_separation", 4)
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return rejilla


func _crear_etiqueta(texto: String) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 9)
	etiqueta.add_theme_color_override("font_color", Color("#D8C39D"))
	return etiqueta


func _crear_boton(texto: String, callback: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 25)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.add_theme_font_size_override("font_size", 9)
	boton.pressed.connect(callback)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _crear_boton_con_icono(texto: String, ruta_icono: String, callback: Callable) -> Button:
	var boton := _crear_boton(texto, callback)
	boton.custom_minimum_size = Vector2(68, 54)
	if not ruta_icono.is_empty() and ResourceLoader.exists(ruta_icono):
		var textura := load(ruta_icono) as Texture2D
		if textura != null:
			var columna := VBoxContainer.new()
			columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
			columna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			columna.alignment = BoxContainer.ALIGNMENT_CENTER
			columna.add_theme_constant_override("separation", 1)
			var icono := TextureRect.new()
			icono.texture = textura
			icono.custom_minimum_size = TAM_ICONO
			icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icono.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			columna.add_child(icono)
			var nombre := Label.new()
			nombre.text = texto
			nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nombre.add_theme_font_size_override("font_size", 8)
			nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			columna.add_child(nombre)
			boton.add_child(columna)
			boton.text = ""
	return boton


func _obtener_icono_don(don: Dictionary) -> String:
	var ruta := str(don.get("icono", "")).strip_edges()
	return ruta if ruta.begins_with("res://") and ResourceLoader.exists(ruta) else ""
