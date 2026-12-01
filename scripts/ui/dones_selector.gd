extends CanvasLayer
class_name DonesSelectorView
## Selector compacto: tres espacios y todos los Dones aprendidos de la afinidad activa.

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const TAM_ICONO := Vector2(30.0, 30.0)
const COLUMNAS := 3

var _system: DonesSystemService = null
var _panel: PanelContainer
var _scroll_principal: ScrollContainer
var _contenido: VBoxContainer
var _selector_afinidad: OptionButton
var _ids_tipos: Array[String] = []
var _espacio_objetivo: int = 1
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
	for senal in [
		"selector_tipos_solicitado",
		"selector_general_solicitado"
	]:
		if not _system.is_connected(senal, _abrir):
			_system.connect(senal, _abrir)
	if not _system.selector_espacio_solicitado.is_connected(_abrir_espacio):
		_system.selector_espacio_solicitado.connect(_abrir_espacio)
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
	_scroll_principal.custom_minimum_size = Vector2(
		0.0,
		minf(420.0, alto_disponible - 24.0)
	)
	_panel.custom_minimum_size = Vector2(
		clampf(viewport_size.x - 24.0, 220.0, 420.0),
		0.0
	)
	var minimo := _panel.get_combined_minimum_size()
	_panel.size = Vector2(
		minf(minimo.x, viewport_size.x - 24.0),
		minf(minimo.y, alto_disponible)
	)
	_panel.position = (viewport_size - _panel.size) * 0.5


func _abrir() -> void:
	_espacio_objetivo = clampi(_espacio_objetivo, 1, 3)
	_mostrar()


func _abrir_espacio(espacio: int) -> void:
	_espacio_objetivo = clampi(espacio, 1, 3)
	_mostrar()


func _mostrar() -> void:
	if not is_instance_valid(_system):
		return
	# Reabrir siempre en el modo y la afinidad que ya están activos.
	visible = true
	add_to_group("modal_ui")
	_refrescar()


func cerrar() -> void:
	_cerrar()


func _cerrar() -> void:
	visible = false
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

	# El selector de afinidad comparte el mismo catálogo y orden que Inventario.
	if not is_instance_valid(_selector_afinidad):
		_selector_afinidad = OptionButton.new()
		_selector_afinidad.name = "SelectorAfinidad"
		_selector_afinidad.custom_minimum_size = Vector2(0.0, 26.0)
		_selector_afinidad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_selector_afinidad.add_theme_font_size_override("font_size", 10)
		_selector_afinidad.item_selected.connect(_al_seleccionar_afinidad)
		_contenido.add_child(_selector_afinidad)
	_actualizar_selector_afinidad()

	# Los tres espacios pertenecen al tipo principal activo.
	var barra_espacios := HBoxContainer.new()
	barra_espacios.add_theme_constant_override("separation", 5)
	_contenido.add_child(barra_espacios)
	var grupo_espacios := ButtonGroup.new()
	for espacio in range(1, 4):
		var boton_espacio := _crear_boton(str(espacio), func() -> void:
			_espacio_objetivo = espacio
			_refrescar()
		)
		boton_espacio.custom_minimum_size = Vector2(0.0, 30.0)
		boton_espacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton_espacio.toggle_mode = true
		boton_espacio.button_group = grupo_espacios
		boton_espacio.button_pressed = _espacio_objetivo == espacio
		barra_espacios.add_child(boton_espacio)

	var tipo_id := _system.obtener_tipo_activo()
	var categorias := _system.obtener_categorias(tipo_id)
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
		var encabezado := _crear_etiqueta(str(categoria.get("nombre", "Grupo")))
		encabezado.add_theme_font_size_override("font_size", 10)
		contenido_grupos.add_child(encabezado)

		if dones_grupo.is_empty():
			var sin_dones := _crear_etiqueta("Sin Dones aprendidos")
			sin_dones.add_theme_color_override("font_color", Color("#8F887A"))
			contenido_grupos.add_child(sin_dones)
			continue

		var rejilla_dones := _crear_rejilla()
		rejilla_dones.columns = COLUMNAS
		contenido_grupos.add_child(rejilla_dones)
		for don in dones_grupo:
			var don_id := str(don.get("id", ""))
			var nombre_don := str(don.get("nombre", don_id))
			var boton_don := _crear_boton_con_icono(
				nombre_don,
				_obtener_icono_don(don),
				func() -> void:
					_system.asignar_espacio(_espacio_objetivo, don_id)
					_cerrar()
			)
			boton_don.tooltip_text = nombre_don
			rejilla_dones.add_child(boton_don)

	if categorias.is_empty():
		contenido_grupos.add_child(_crear_etiqueta("Esta afinidad todavía no tiene grupos."))

	_actualizando = false
	call_deferred("_ajustar_panel")


func _actualizar_selector_afinidad() -> void:
	if not is_instance_valid(_system) or not is_instance_valid(_selector_afinidad):
		return
	var tipo_activo := _system.obtener_tipo_activo()
	var tipos := _system.obtener_tipos()
	var opciones: Array[Dictionary] = []
	var orden := ["elementales", "oris", "pactos"]
	for clave in orden:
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
		var indice := _ids_tipos.size() - 1
		if id == tipo_activo:
			_selector_afinidad.select(indice)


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


func _obtener_icono_categoria(categoria: Dictionary) -> String:
	var icono := str(categoria.get("icono", "")).strip_edges()
	if icono.begins_with("res://") and ResourceLoader.exists(icono):
		return icono
	var clave := str(categoria.get("clave", "")).to_lower()
	var partes_clave := clave.split(":")
	if not partes_clave.is_empty():
		clave = str(partes_clave[partes_clave.size() - 1])
	var alias := {"terabs": "Terarb", "terava": "Terarb", "nayrel": "Nayrel", "auvra": "Auvra"}
	var nombre_clave := str(alias.get(clave, ""))
	return _buscar_icono_en_assets([
		nombre_clave,
		str(categoria.get("nombre", "")),
		str(categoria.get("clave", ""))
	], ["Elementos", "Oris", "Tipos"])


func _buscar_icono_en_assets(nombres: Array, carpetas: Array) -> String:
	for nombre_variant in nombres:
		var nombre := str(nombre_variant).strip_edges()
		if nombre.is_empty():
			continue
		var limpio := nombre.replace(" ", "").replace("á", "a").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ú", "u").replace("ñ", "n")
		for carpeta_variant in carpetas:
			var ruta := "res://assets/art/UI/" + str(carpeta_variant) + "/" + limpio + ".png"
			if ResourceLoader.exists(ruta):
				return ruta
	return ""


func _obtener_icono_don(don: Dictionary) -> String:
	var ruta := str(don.get("icono", "")).strip_edges()
	return ruta if ruta.begins_with("res://") and ResourceLoader.exists(ruta) else ""
