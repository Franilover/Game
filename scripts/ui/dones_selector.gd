extends CanvasLayer
class_name DonesSelectorView
## Selector único y compacto: tipo, afinidad y Dones en una sola ventana.

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const TAM_ICONO := Vector2(30.0, 30.0)
const COLUMNAS := 3

var _system: DonesSystemService = null
var _panel: PanelContainer
var _scroll_principal: ScrollContainer
var _contenido: VBoxContainer
var _rejilla_tipos: GridContainer
var _rejilla_categorias: GridContainer
var _rejilla_dones: GridContainer
var _rejilla_espacios: GridContainer
var _espacio_objetivo: int = 1
var _tipo_seleccionado: Dictionary = {}
var _categoria_seleccionada: Dictionary = {}
var _actualizando: bool = false


func _ready() -> void:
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
	_tipo_seleccionado = _buscar_tipo_por_id(_system.obtener_tipo_activo())
	_categoria_seleccionada = _buscar_categoria_por_id(_system.obtener_categoria_activa())
	if _tipo_seleccionado.is_empty():
		var tipos_visibles := _obtener_tipos_visibles()
		if not tipos_visibles.is_empty():
			_tipo_seleccionado = tipos_visibles[0]
	visible = true
	add_to_group("modal_ui")
	_refrescar()


func _buscar_tipo_por_id(tipo_id: String) -> Dictionary:
	for tipo in _obtener_tipos_visibles():
		if str(tipo.get("id", "")) == tipo_id:
			return tipo
	return {}


func _buscar_categoria_por_id(categoria_id: String) -> Dictionary:
	if categoria_id.is_empty():
		return {}
	for categoria in _system.obtener_categorias(_system.obtener_tipo_activo()):
		if str(categoria.get("id", "")) == categoria_id:
			return categoria
	return {}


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
	if _actualizando or not is_instance_valid(_contenido):
		return
	_actualizando = true
	for hijo in _contenido.get_children():
		hijo.queue_free()

	# Primera fila dinámica: tipos, categorías o el nombre de la categoría elegida.
	if _categoria_seleccionada.is_empty():
		if _tipo_seleccionado.is_empty():
			var rejilla_tipos := _crear_rejilla()
			rejilla_tipos.columns = 3
			_contenido.add_child(rejilla_tipos)
			var grupo_tipos := ButtonGroup.new()
			for tipo in _obtener_tipos_visibles():
				var id_tipo := str(tipo.get("id", ""))
				var boton_tipo := _crear_boton_con_icono(
					str(tipo.get("nombre", id_tipo)),
					_obtener_icono_tipo(tipo),
					func() -> void:
						_tipo_seleccionado = tipo
						_categoria_seleccionada = {}
						if not _system.cambiar_tipo(id_tipo):
							_tipo_seleccionado = {}
							_refrescar()
				)
				boton_tipo.custom_minimum_size = Vector2(88.0, 48.0)
				boton_tipo.toggle_mode = true
				boton_tipo.button_group = grupo_tipos
				boton_tipo.button_pressed = id_tipo == _system.obtener_tipo_activo()
				rejilla_tipos.add_child(boton_tipo)
		else:
			var titulo_tipo := _crear_boton(
				str(_tipo_seleccionado.get("nombre", "Volver")),
				func() -> void:
					_tipo_seleccionado = {}
					_categoria_seleccionada = {}
					_refrescar()
			)
			titulo_tipo.custom_minimum_size = Vector2(0.0, 30.0)
			_contenido.add_child(titulo_tipo)

			var rejilla_categorias := _crear_rejilla()
			rejilla_categorias.columns = COLUMNAS
			_contenido.add_child(rejilla_categorias)
			var categorias := _system.obtener_categorias(str(_tipo_seleccionado.get("id", _system.obtener_tipo_activo())))
			for categoria in categorias:
				var id_categoria := str(categoria.get("id", ""))
				var boton_categoria := _crear_boton_con_icono(
					str(categoria.get("nombre", id_categoria)),
					_obtener_icono_categoria(categoria),
					func() -> void:
						_categoria_seleccionada = categoria
						if not _system.cambiar_categoria(id_categoria):
							_categoria_seleccionada = {}
							_refrescar()
				)
				rejilla_categorias.add_child(boton_categoria)
			if categorias.is_empty():
				rejilla_categorias.add_child(_crear_etiqueta("No hay afinidades disponibles."))
	else:
		var titulo_categoria := _crear_boton(
			str(_categoria_seleccionada.get("nombre", "Volver")),
			func() -> void:
				_tipo_seleccionado = {}
				_categoria_seleccionada = {}
				_refrescar()
		)
		titulo_categoria.custom_minimum_size = Vector2(0.0, 30.0)
		_contenido.add_child(titulo_categoria)

	# Segunda fila: los tres espacios de asignación.
	var barra_espacios := HBoxContainer.new()
	barra_espacios.add_theme_constant_override("separation", 5)
	_contenido.add_child(barra_espacios)
	var grupo_espacios := ButtonGroup.new()
	for espacio in range(1, 4):
		var boton_espacio := _crear_boton(str(espacio), func() -> void:
			_espacio_objetivo = espacio
			_refrescar()
		)
		boton_espacio.custom_minimum_size = Vector2(0.0, 28.0)
		boton_espacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton_espacio.toggle_mode = true
		boton_espacio.button_group = grupo_espacios
		boton_espacio.button_pressed = _espacio_objetivo == espacio
		barra_espacios.add_child(boton_espacio)

	# Tercera fila: los Dones de la afinidad seleccionada.
	if not _categoria_seleccionada.is_empty():
		var scroll_dones := ScrollContainer.new()
		scroll_dones.name = "DonesDesplazables"
		scroll_dones.custom_minimum_size = Vector2(0.0, 160.0)
		scroll_dones.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll_dones.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_contenido.add_child(scroll_dones)

		var rejilla_dones := _crear_rejilla()
		rejilla_dones.columns = COLUMNAS
		rejilla_dones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll_dones.add_child(rejilla_dones)

		var disponibles := 0
		var categoria_id := str(_categoria_seleccionada.get("id", ""))
		for don in _system.obtener_dones(categoria_id):
			var don_id := str(don.get("id", ""))
			if don_id.is_empty() or not _system.esta_aprendido(don_id):
				continue
			disponibles += 1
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
		if disponibles == 0:
			rejilla_dones.add_child(_crear_etiqueta("Sin Dones aprendidos en esta afinidad."))

	_actualizando = false
	call_deferred("_ajustar_panel")


func _obtener_tipos_visibles() -> Array:
	var orden := ["elementales", "oris", "pactos"]
	var encontrados: Dictionary = {}
	for tipo in _system.obtener_tipos():
		var nombre := str(tipo.get("nombre", "")).strip_edges().to_lower()
		var id := str(tipo.get("id", "")).strip_edges().to_lower()
		var clave := nombre if orden.has(nombre) else id
		if clave == "vacío" or clave == "vacio" or clave == "void":
			continue
		if orden.has(clave):
			encontrados[clave] = tipo
	var resultado: Array = []
	for clave in orden:
		if encontrados.has(clave):
			resultado.append(encontrados[clave])
	return resultado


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


func _obtener_icono_tipo(tipo: Dictionary) -> String:
	return _buscar_icono_en_assets([
		str(tipo.get("icono", "")),
		str(tipo.get("nombre", "")),
		str(tipo.get("id", ""))
	], ["Tipos", "Elementos", "Oris"])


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
