extends Control

class_name RelationshipsUI

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

const TAMANO_RETRATO := Vector2(64.0, 72.0)
const SEPARACION_RETRATOS := 8

var lista: VBoxContainer
var detalle: VBoxContainer
var estado: Label
var _lista_scroll: ScrollContainer
var _botones: Array[Button] = []
var _personajes_por_id: Dictionary = {}
var _relationship_system: Node = null
var _personaje_seleccionado_id := ""
var _firma_catalogo_personajes := ""
var _scroll_antes_de_seleccionar := 0
var _restaurar_scroll_tras_seleccion := false
var _contenido_principal: BoxContainer
var _area_lista: Control
var _panel_detalle: PanelContainer
var _margen_principal: MarginContainer


func _ready() -> void:
	_crear_ui()
	PIXEL_UI_THEME.apply(self, false)
	var panel_detalle := get_node_or_null("DetailPanelRight") as PanelContainer
	if is_instance_valid(panel_detalle):
		panel_detalle.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())

	# La pestaña puede abrirse antes de que WorldData termine de recibir
	# personajes_game desde Supabase. Escuchar ambos eventos evita dejar
	# la lista vacía hasta volver a abrir el menú.
	if WorldData.has_signal("mundo_listo"):
		var senal_mundo_listo: Signal = WorldData.mundo_listo
		if not senal_mundo_listo.is_connected(_al_catalogo_personajes_actualizado):
			senal_mundo_listo.connect(_al_catalogo_personajes_actualizado)
	if WorldData.has_signal("mundo_actualizado"):
		var senal_mundo_actualizado: Signal = WorldData.mundo_actualizado
		if not senal_mundo_actualizado.is_connected(_al_catalogo_personajes_actualizado):
			senal_mundo_actualizado.connect(_al_catalogo_personajes_actualizado)

	_actualizar()
	if not GameState.personajes_conocidos_actualizados.is_connected(_al_personajes_conocidos_actualizados):
		GameState.personajes_conocidos_actualizados.connect(_al_personajes_conocidos_actualizados)
	# El snapshot completo se pausa durante la partida; pedir solo el roster
	# al abrir Relaciones permite mostrar altas recientes sin cargar topología.
	if WorldData.has_method("solicitar_actualizacion_personajes_game"):
		WorldData.call_deferred("solicitar_actualizacion_personajes_game")
	if not get_viewport().size_changed.is_connected(_adaptar_layout):
		get_viewport().size_changed.connect(_adaptar_layout)
	call_deferred("_adaptar_layout")


func _al_personajes_conocidos_actualizados() -> void:
	# Revelar a alguien sólo cambia su presentación; no reconstruir el roster
	# evita saltos de scroll y carreras con una actualización remota simultánea.
	for boton in _botones:
		if not is_instance_valid(boton):
			continue
		var personaje_id := str(boton.get_meta("personaje_id", "")).strip_edges()
		if personaje_id.is_empty():
			continue
		var nombre := str(boton.get_meta("personaje_nombre", personaje_id))
		var conocido := GameState.personaje_conocido(personaje_id)
		var retrato := boton.get_node_or_null("CharacterPortraitTexture") as TextureRect
		if is_instance_valid(retrato):
			retrato.modulate = Color.WHITE if conocido else Color.BLACK
		var iniciales := boton.get_node_or_null("CharacterInitials") as Label
		if is_instance_valid(iniciales):
			iniciales.text = nombre.substr(0, 2).to_upper() if conocido else "?"
		var etiqueta_nombre := boton.get_node_or_null("NameButtonSurface/NameMargin/CharacterNameLabel") as Label
		if is_instance_valid(etiqueta_nombre):
			etiqueta_nombre.text = nombre if conocido else "?"

	if (
		not _personaje_seleccionado_id.is_empty()
		and _personajes_por_id.has(_personaje_seleccionado_id)
	):
		var datos := _personajes_por_id[_personaje_seleccionado_id] as Dictionary
		_seleccionar(_personaje_seleccionado_id, str(datos.get("nombre", _personaje_seleccionado_id)))


func _al_catalogo_personajes_actualizado() -> void:
	_actualizar()


func configurar(sistema: Node) -> void:
	if _relationship_system != null and is_instance_valid(_relationship_system):
		if _relationship_system.has_signal("reglas_sociales_cargadas"):
			var senal_reglas_anterior: Signal = _relationship_system.reglas_sociales_cargadas
			if senal_reglas_anterior.is_connected(_al_reglas_sociales_cargadas):
				senal_reglas_anterior.disconnect(_al_reglas_sociales_cargadas)
		if _relationship_system.has_signal("relacion_cambiada"):
			var senal_relacion_anterior: Signal = _relationship_system.relacion_cambiada
			if senal_relacion_anterior.is_connected(_al_relacion_cambiada):
				senal_relacion_anterior.disconnect(_al_relacion_cambiada)

	_relationship_system = sistema
	if _relationship_system != null:
		if _relationship_system.has_signal("reglas_sociales_cargadas"):
			var senal_reglas: Signal = _relationship_system.reglas_sociales_cargadas
			if not senal_reglas.is_connected(_al_reglas_sociales_cargadas):
				senal_reglas.connect(_al_reglas_sociales_cargadas)
		if _relationship_system.has_signal("relacion_cambiada"):
			var senal_relacion: Signal = _relationship_system.relacion_cambiada
			if not senal_relacion.is_connected(_al_relacion_cambiada):
				senal_relacion.connect(_al_relacion_cambiada)
	_actualizar()


func _al_reglas_sociales_cargadas() -> void:
	# La carga social solo afecta al detalle. No reconstruir las tarjetas:
	# hacerlo reinicia el ScrollContainer y puede provocar un salto visible.
	if _personaje_seleccionado_id.is_empty():
		return
	var datos_personaje: Dictionary = _personajes_por_id.get(_personaje_seleccionado_id, {})
	if datos_personaje.is_empty():
		return
	var nombre := str(datos_personaje.get("nombre", _personaje_seleccionado_id))
	_seleccionar(_personaje_seleccionado_id, nombre)


func _al_relacion_cambiada(personaje_id: String, relacion: Dictionary) -> void:
	if personaje_id != _personaje_seleccionado_id or not is_instance_valid(detalle):
		return
	var barra := detalle.get_node_or_null("FriendshipPanel/FriendshipMargin/FriendshipContent/FriendshipBar") as ProgressBar
	if barra == null:
		return
	barra.value = _amistad_a_valor_visual(float(relacion.get("amistad", 0.0)))


func _crear_ui() -> void:
	var margen := MarginContainer.new()
	_margen_principal = margen
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 18)
	margen.add_theme_constant_override("margin_top", 12)
	margen.add_theme_constant_override("margin_right", 18)
	margen.add_theme_constant_override("margin_bottom", 12)
	add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 4)
	margen.add_child(columna)

	var contenido := BoxContainer.new()
	_contenido_principal = contenido
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 8)
	columna.add_child(contenido)

	# Mantener la proporción original entre la lista y el panel de detalle.
	var area_lista := HBoxContainer.new()
	_area_lista = area_lista
	area_lista.custom_minimum_size = Vector2(190.0, 0.0)
	area_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area_lista.size_flags_stretch_ratio = 1.35
	area_lista.add_theme_constant_override("separation", 3)
	contenido.add_child(area_lista)

	# Usar el ScrollContainer nativo, igual que las listas administrativas.
	# follow_focus desactivado evita que seleccionar un retrato mueva la lista.
	_lista_scroll = ScrollContainer.new()
	_lista_scroll.name = "CharacterListScroll"
	_lista_scroll.custom_minimum_size = Vector2(190.0, 0.0)
	_lista_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lista_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_lista_scroll.follow_focus = false
	_lista_scroll.resized.connect(_al_viewport_lista_redimensionado)
	area_lista.add_child(_lista_scroll)

	lista = VBoxContainer.new()
	lista.name = "KingdomGroups"
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lista.add_theme_constant_override("separation", 10)
	_lista_scroll.add_child(lista)

	var panel_detalle := PanelContainer.new()
	_panel_detalle = panel_detalle
	panel_detalle.name = "DetailPanelRight"
	panel_detalle.custom_minimum_size = Vector2(145.0, 0.0)
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_stretch_ratio = 0.8
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(panel_detalle)

	var margen_detalle := MarginContainer.new()
	margen_detalle.name = "DetailPanelMargin"
	margen_detalle.add_theme_constant_override("margin_left", 7)
	margen_detalle.add_theme_constant_override("margin_top", 7)
	margen_detalle.add_theme_constant_override("margin_right", 7)
	margen_detalle.add_theme_constant_override("margin_bottom", 7)
	panel_detalle.add_child(margen_detalle)

	detalle = VBoxContainer.new()
	detalle.name = "DetailContent"
	detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detalle.add_theme_constant_override("separation", 8)
	margen_detalle.add_child(detalle)

	estado = Label.new()
	estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	estado.add_theme_color_override("font_color", Color(0.55, 0.43, 0.29, 1.0))
	estado.add_theme_font_size_override("font_size", 10)
	columna.add_child(estado)
	call_deferred("_ajustar_columnas_retratos")


func _adaptar_layout() -> void:
	if not is_instance_valid(_contenido_principal) or not is_instance_valid(_area_lista) or not is_instance_valid(_panel_detalle):
		return
	var ancho := get_viewport().get_visible_rect().size.x
	var compacto := ancho < 620.0
	_contenido_principal.vertical = compacto
	if is_instance_valid(_margen_principal):
		var margen := 8 if ancho < 420.0 else (12 if compacto else 18)
		for lado in ["margin_left", "margin_right"]:
			_margen_principal.add_theme_constant_override(lado, margen)
		_margen_principal.add_theme_constant_override("margin_top", 8 if compacto else 12)
		_margen_principal.add_theme_constant_override("margin_bottom", 8 if compacto else 12)
	if compacto:
		_area_lista.custom_minimum_size = Vector2(0.0, 190.0)
		_area_lista.size_flags_stretch_ratio = 1.0
		_panel_detalle.custom_minimum_size = Vector2(0.0, 220.0)
		_panel_detalle.size_flags_stretch_ratio = 1.0
		_lista_scroll.custom_minimum_size = Vector2.ZERO
	else:
		_area_lista.custom_minimum_size = Vector2(190.0, 0.0)
		_area_lista.size_flags_stretch_ratio = 1.35
		_panel_detalle.custom_minimum_size = Vector2(145.0, 0.0)
		_panel_detalle.size_flags_stretch_ratio = 0.8
		_lista_scroll.custom_minimum_size = Vector2(190.0, 0.0)
	call_deferred("_ajustar_columnas_retratos")


func _ajustar_columnas_retratos() -> void:
	if not is_instance_valid(lista) or not is_instance_valid(_lista_scroll):
		return
	# Medir el viewport, no el VBox hijo: el ancho del contenido puede ser
	# temporalmente mínimo durante el primer layout y dejar la cuadrícula a 1 columna.
	var ancho_util := maxi(1, int(_lista_scroll.size.x))
	var paso := TAMANO_RETRATO.x + float(SEPARACION_RETRATOS)
	var columnas := clampi(floori(float(ancho_util + SEPARACION_RETRATOS) / paso), 1, 6)
	for rejilla_variant in lista.find_children("KingdomCharacterGrid", "GridContainer", true, false):
		var rejilla := rejilla_variant as GridContainer
		rejilla.columns = columnas


func _al_viewport_lista_redimensionado() -> void:
	call_deferred("_ajustar_columnas_retratos")


func _actualizar() -> void:
	# mundo_actualizado también se emite por cambios ajenos al roster.
	# Evitar reconstrucciones innecesarias; la lista no necesita reconstruirse por cambios ajenos al roster.
	var personajes: Array[Dictionary] = WorldData.obtener_personajes_game()
	var firma_nueva := _crear_firma_catalogo_personajes(personajes)
	if firma_nueva == _firma_catalogo_personajes and not lista.get_children().is_empty():
		return
	_firma_catalogo_personajes = firma_nueva
	var scroll_guardado := _lista_scroll.scroll_vertical
	_limpiar()

	# La lista visual depende del catálogo de personajes, no de que el
	# servicio de relaciones haya terminado de cargar. Antes se retornaba
	# aquí y se ocultaban todos los habitantes durante una carga social lenta.
	if personajes.is_empty():
		estado.text = "Sin habitantes"
		return

	var grupos: Dictionary = {}
	for personaje in personajes:
		var clave_reino := _clave_reino_personaje(personaje)
		if not grupos.has(clave_reino):
			grupos[clave_reino] = []
		(grupos[clave_reino] as Array).append(personaje)

	var reino_prioritario := "torres"
	if get_tree().get_first_node_in_group("froslia_reino") != null:
		reino_prioritario = "froslia"
	var claves_reinos: Array = grupos.keys()
	claves_reinos.sort_custom(func(a: Variant, b: Variant) -> bool:
		var clave_a := str(a)
		var clave_b := str(b)
		if clave_a == clave_b:
			return false
		if clave_a == reino_prioritario:
			return true
		if clave_b == reino_prioritario:
			return false
		return _nombre_reino(clave_a) < _nombre_reino(clave_b)
	)
	for clave_reino_variant in claves_reinos:
		var clave_reino := str(clave_reino_variant)
		var seccion := PanelContainer.new()
		seccion.name = "Kingdom_" + clave_reino
		seccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fondo_reino: StyleBox = PIXEL_UI_THEME.button_surface_style()
		if fondo_reino != null:
			seccion.add_theme_stylebox_override("panel", fondo_reino)
		lista.add_child(seccion)

		var margen_reino := MarginContainer.new()
		margen_reino.add_theme_constant_override("margin_left", 8)
		margen_reino.add_theme_constant_override("margin_top", 6)
		margen_reino.add_theme_constant_override("margin_right", 8)
		margen_reino.add_theme_constant_override("margin_bottom", 7)
		seccion.add_child(margen_reino)

		var contenido_reino := VBoxContainer.new()
		contenido_reino.add_theme_constant_override("separation", 6)
		margen_reino.add_child(contenido_reino)

		var titulo_reino := Label.new()
		titulo_reino.name = "KingdomHeading"
		titulo_reino.text = _nombre_reino(clave_reino).to_upper()
		titulo_reino.add_theme_color_override("font_color", Color("#E6D0A6"))
		titulo_reino.add_theme_font_size_override("font_size", 12)
		contenido_reino.add_child(titulo_reino)

		var rejilla := GridContainer.new()
		rejilla.name = "KingdomCharacterGrid"
		rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rejilla.add_theme_constant_override("h_separation", SEPARACION_RETRATOS)
		rejilla.add_theme_constant_override("v_separation", SEPARACION_RETRATOS)
		contenido_reino.add_child(rejilla)
		for personaje_variant in grupos[clave_reino] as Array:
			if personaje_variant is Dictionary:
				_crear_tarjeta_personaje(personaje_variant as Dictionary, rejilla)

	call_deferred("_ajustar_columnas_retratos")
	_restaurar_scroll_lista_despues_del_layout(scroll_guardado)

	estado.text = ""
	if not _personaje_seleccionado_id.is_empty():
		if _personajes_por_id.has(_personaje_seleccionado_id):
			var datos_personaje: Dictionary = _personajes_por_id[_personaje_seleccionado_id]
			_seleccionar(
				_personaje_seleccionado_id,
				str(datos_personaje.get("nombre", _personaje_seleccionado_id))
			)
		else:
			_personaje_seleccionado_id = ""


func _restaurar_scroll_lista_despues_del_layout(valor: int) -> void:
	# El contenido se reconstruye por cambios reales del catálogo; conservar
	# la posición anterior sin implementar un segundo sistema de scroll.
	await get_tree().process_frame
	if is_instance_valid(_lista_scroll):
		_lista_scroll.scroll_vertical = valor


func _crear_firma_catalogo_personajes(personajes: Array[Dictionary]) -> String:
	# Solo incluye campos que cambian identidad, orden o contenido de las tarjetas.
	# Amistad y otros estados dinámicos no fuerzan reconstrucciones.
	var partes: PackedStringArray = []
	for personaje in personajes:
		partes.append("%s|%s|%s|%s|%s" % [
			str(personaje.get("id", "")),
			str(personaje.get("nombre", "")),
			str(personaje.get("asset_key", "")),
			str(personaje.get("sprite_key", "")),
			_clave_reino_personaje(personaje)
		])
	partes.sort()
	return "\u001f".join(partes)


func _clave_reino_personaje(personaje: Dictionary) -> String:
	# Reconocimiento directo por FK para no depender del orden de carga
	# del catálogo de reinos ni de campos descriptivos opcionales.
	if str(personaje.get("reino_game_id", "")).strip_edges() == "c32fb9f8-a9bf-4fbf-ad91-3aa851c96c5a":
		return "omnisia"
	var relacion_reino_variant: Variant = personaje.get("reinos_game", {})
	if relacion_reino_variant is Dictionary:
		var clave_relacionada := str((relacion_reino_variant as Dictionary).get("clave", "")).strip_edges().to_lower()
		if not clave_relacionada.is_empty():
			return clave_relacionada
	for campo in ["reino_clave", "reino", "reino_nombre", "nacionalidad"]:
		var valor := str(personaje.get(campo, "")).strip_edges().to_lower()
		if valor.contains("frosl"):
			return "froslia"
		if valor.contains("torres"):
			return "torres"
		if valor.contains("omnisia"):
			return "omnisia"
		if valor.contains("ahiba"):
			return "ahiba"
	var reino_id := str(personaje.get("reino_game_id", personaje.get("reino_id", ""))).strip_edges()
	if not reino_id.is_empty():
		for reino in WorldData.obtener_reinos_game():
			if str(reino.get("id", "")).strip_edges() == reino_id:
				var clave := str(reino.get("clave", reino.get("nombre", ""))).to_lower()
				if clave.contains("frosl"):
					return "froslia"
				if clave.contains("torres"):
					return "torres"
				if clave.contains("omnisia"):
					return "omnisia"
				if clave.contains("ahiba"):
					return "ahiba"
	return "sin_reino"


func _nombre_reino(clave: String) -> String:
	if clave == "froslia":
		return "Froslia"
	if clave == "torres":
		return "Torres"
	if clave == "omnisia":
		return "Omnisia"
	if clave == "ahiba":
		return "Ahiba"
	var reinos: Array[Dictionary] = WorldData.obtener_reinos_game()
	for reino in reinos:
		if str(reino.get("clave", "")).strip_edges().to_lower() == clave.to_lower() or str(reino.get("id", "")).strip_edges().to_lower() == clave.to_lower():
			return str(reino.get("nombre", clave.capitalize()))
	return clave.replace("_", " ").capitalize()


func _crear_tarjeta_personaje(personaje: Dictionary, rejilla: GridContainer) -> void:
	# El catálogo ya contiene habitantes jugables/sociales; no excluirlos
	# por campos opcionales de activación que pueden faltar en snapshots antiguos.
	var personaje_id := str(personaje.get("id", "")).strip_edges()
	if personaje_id.is_empty():
		return
	var nombre := str(personaje.get("nombre", "")).strip_edges()
	if nombre.is_empty():
		nombre = personaje_id
	var asset_key := str(personaje.get("asset_key", nombre)).strip_edges()
	var visual := WorldData.obtener_configuracion_visual_personaje_game(personaje_id)
	_personajes_por_id[personaje_id] = {
		"nombre": nombre,
		"asset_key": asset_key,
		"sprite_key": str(personaje.get("sprite_key", "")).strip_edges(),
		"sprite_path": str(visual.get("sprite_path", "")).strip_edges(),
		"portrait_path": str(visual.get("portrait_path", "")).strip_edges(),
		"reino": _clave_reino_personaje(personaje)
	}

	var boton := Button.new()
	boton.name = "RelationshipPortraitButton"
	boton.custom_minimum_size = TAMANO_RETRATO
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.size_flags_vertical = Control.SIZE_FILL
	# La tarjeta conserva el estado pressed para mostrar la selección con
	# button_pressed_style() del tema. Los StyleBox compartidos usan los mismos
	# márgenes (5 px), así que el cambio visual no altera el tamaño del GridContainer.
	boton.toggle_mode = true
	boton.focus_mode = Control.FOCUS_NONE
	boton.clip_contents = true
	boton.text = ""
	boton.set_meta("personaje_id", personaje_id)
	boton.set_meta("personaje_nombre", nombre)
	boton.tooltip_text = ""
	boton.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	boton.button_down.connect(_guardar_scroll_antes_de_seleccionar)
	boton.pressed.connect(_seleccionar.bind(personaje_id, nombre))
	PIXEL_UI_THEME.apply(boton, false)

	# Resolver primero el recurso facial dedicado. Algunos registros visuales
	# antiguos pueden traer en portrait_path el sprite corporal del personaje.
	var textura_cara := _cargar_retrato_cara(asset_key, nombre, _clave_reino_personaje(personaje))
	if textura_cara == null:
		var ruta_retrato := str(visual.get("portrait_path", "")).strip_edges()
		var ruta_cuerpo := str(visual.get("sprite_path", "")).strip_edges()
		if not ruta_retrato.is_empty() and ruta_retrato != ruta_cuerpo:
			textura_cara = _cargar_textura_ruta(ruta_retrato)
	# Omnisia y otros reinos pueden tener sprite corporal sin retrato dedicado.
	# Usar ese recurso como imagen de tarjeta evita dejar al personaje reducido a iniciales.
	if textura_cara == null:
		textura_cara = _cargar_sprite_mapa(
			str(personaje.get("sprite_key", "")).strip_edges(),
			nombre,
			true
		)
	var conocido := GameState.personaje_conocido(personaje_id)
	var textura := textura_cara
	if textura != null:
		var retrato := TextureRect.new()
		retrato.name = "CharacterPortraitTexture"
		retrato.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		retrato.offset_left = 4.0
		retrato.offset_top = 3.0
		retrato.offset_right = -4.0
		retrato.offset_bottom = -16.0
		retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
		retrato.texture = textura
		retrato.modulate = Color.WHITE if conocido else Color.BLACK
		boton.add_child(retrato)
	else:
		var iniciales := Label.new()
		iniciales.name = "CharacterInitials"
		iniciales.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		iniciales.offset_bottom = -16.0
		iniciales.text = nombre.substr(0, 2).to_upper() if conocido else "?"
		iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		iniciales.add_theme_font_size_override("font_size", 14)
		iniciales.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(iniciales)

	var fondo_nombre := PanelContainer.new()
	fondo_nombre.name = "NameButtonSurface"
	fondo_nombre.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fondo_nombre.offset_left = 2.0
	fondo_nombre.offset_right = -2.0
	fondo_nombre.offset_top = -16.0
	fondo_nombre.offset_bottom = -1.0
	fondo_nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo_nombre.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	var nombre_margen := MarginContainer.new()
	nombre_margen.name = "NameMargin"
	nombre_margen.add_theme_constant_override("margin_left", 2)
	nombre_margen.add_theme_constant_override("margin_right", 2)
	nombre_margen.add_theme_constant_override("margin_top", 0)
	nombre_margen.add_theme_constant_override("margin_bottom", 0)
	var etiqueta := Label.new()
	etiqueta.name = "CharacterNameLabel"
	etiqueta.text = nombre if conocido else "?"
	etiqueta.clip_text = true
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 8)
	etiqueta.add_theme_color_override("font_color", Color("#FFF3D6"))
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nombre_margen.add_child(etiqueta)
	fondo_nombre.add_child(nombre_margen)
	boton.add_child(fondo_nombre)

	rejilla.add_child(boton)
	_botones.append(boton)



func _cargar_textura_ruta(ruta: String) -> Texture2D:
	var ruta_limpia := ruta.strip_edges()
	if ruta_limpia.is_empty() or not ruta_limpia.begins_with("res://") or not ResourceLoader.exists(ruta_limpia):
		return null
	var recurso: Resource = ResourceLoader.load(ruta_limpia)
	return recurso as Texture2D if recurso is Texture2D else null


func _cargar_retrato(asset_key: String, nombre: String) -> Texture2D:
	var claves: Array[String] = []
	if not asset_key.is_empty():
		claves.append(asset_key)
	if not nombre.is_empty() and nombre not in claves:
		claves.append(nombre)
	for clave in claves:
		var ruta := "res://assets/art/kingdom/Torres/Personajes/" + clave + ".png"
		if ResourceLoader.exists(ruta):
			var recurso: Resource = load(ruta)
			if recurso is Texture2D:
				return recurso as Texture2D
	return null


func _cargar_sprite_mapa(sprite_key: String, nombre: String, tiene_personaje: bool) -> Texture2D:
	var claves: Array[String] = []
	if not sprite_key.is_empty() and not sprite_key.contains("/") and not sprite_key.contains("\\"):
		claves.append(sprite_key)
	if not nombre.is_empty() and not nombre.contains("/") and not nombre.contains("\\") and nombre not in claves:
		claves.append(nombre)
	var reino_actual := _reino_del_personaje_seleccionado(nombre)
	var directorio := "Ahiba/Personajes/" if reino_actual == "ahiba" else ("Omnisia/Personajes/" if reino_actual == "omnisia" else ("Froslia/Personajes/" if reino_actual == "froslia" else "Torres/Personajes/"))
	for clave in claves:
		for extension in [".png", ".PNG"]:
			var ruta: String = "res://assets/art/kingdom/" + directorio + clave + str(extension)
			if not ResourceLoader.exists(ruta):
				continue
			var recurso: Resource = load(ruta)
			if recurso is Texture2D:
				return recurso as Texture2D

	# Es el mismo fallback que utiliza Creature._cargar_sprite() en el mapa.
	if tiene_personaje:
		var ruta_base := "res://assets/art/kingdom/Torres/Personajes/Sprite-0004.png"
		if ResourceLoader.exists(ruta_base):
			return load(ruta_base) as Texture2D
	return null



func _reino_del_personaje_seleccionado(nombre: String) -> String:
	if not _personaje_seleccionado_id.is_empty():
		var datos: Dictionary = _personajes_por_id.get(_personaje_seleccionado_id, {})
		var reino := str(datos.get("reino", "")).strip_edges().to_lower()
		if not reino.is_empty():
			return reino
	for personaje in WorldData.obtener_personajes_game():
		if str(personaje.get("nombre", "")).strip_edges().to_lower() == nombre.strip_edges().to_lower():
			return _clave_reino_personaje(personaje)
	return ""


func _cargar_retrato_cara(asset_key: String, nombre: String, reino: String = "") -> Texture2D:
	var claves: Array[String] = []
	if not asset_key.is_empty():
		claves.append(asset_key)
	if not nombre.is_empty() and nombre not in claves:
		claves.append(nombre)
	var reino_personaje := reino.to_lower()
	if reino_personaje.is_empty():
		reino_personaje = "froslia" if get_tree().get_first_node_in_group("froslia_reino") != null else "torres"
	var directorio := "Ahiba/Personajes/heads/" if reino_personaje == "ahiba" else ("Froslia/Personajes/Heads/" if reino_personaje == "froslia" else ("Omnisia/Personajes/heads/" if reino_personaje == "omnisia" else "Torres/Personajes/heads/"))
	for clave in claves:
		var ruta := "res://assets/art/kingdom/" + directorio + clave + ".png"
		if ResourceLoader.exists(ruta):
			var recurso: Resource = load(ruta)
			if recurso is Texture2D:
				return recurso as Texture2D
	return null


func _guardar_scroll_antes_de_seleccionar() -> void:
	if is_instance_valid(_lista_scroll):
		_scroll_antes_de_seleccionar = _lista_scroll.scroll_vertical
		_restaurar_scroll_tras_seleccion = true


func _seleccionar(personaje_id: String, nombre: String) -> void:
	# La selección actualiza el panel derecho. Si Godot desplaza el ScrollContainer
	# al pulsar un botón de una fila inferior, devolverlo a la posición previa.
	var restaurar_scroll := _restaurar_scroll_tras_seleccion
	var scroll_guardado := _scroll_antes_de_seleccionar
	_restaurar_scroll_tras_seleccion = false
	_personaje_seleccionado_id = personaje_id
	for boton in _botones:
		boton.button_pressed = str(boton.get_meta("personaje_id", "")) == personaje_id

	_limpiar_detalle()

	var sistema := _relationship_system
	var relacion: Dictionary = {}
	if sistema != null and is_instance_valid(sistema) and sistema.has_method("obtener_relacion"):
		# Lee el estado persistido aunque la sincronización remota siga pendiente.
		var relacion_variant: Variant = sistema.call("obtener_relacion", personaje_id)
		if relacion_variant is Dictionary:
			relacion = relacion_variant as Dictionary

	var datos_personaje: Dictionary = _personajes_por_id.get(personaje_id, {})
	var asset_key := str(datos_personaje.get("asset_key", nombre))
	var sprite_key := str(datos_personaje.get("sprite_key", "")).strip_edges()
	var sprite_path := str(datos_personaje.get("sprite_path", "")).strip_edges()
	var portrait_path := str(datos_personaje.get("portrait_path", "")).strip_edges()
	# El retrato facial de Heads tiene prioridad sobre portrait_path: ese
	# campo puede contener por error el mismo recurso que usa el sprite corporal.
	var textura_cara := _cargar_retrato_cara(asset_key, nombre, str(datos_personaje.get("reino", "")))
	if textura_cara == null and not portrait_path.is_empty() and portrait_path != sprite_path:
		textura_cara = _cargar_textura_ruta(portrait_path)
	var conocido := GameState.personaje_conocido(personaje_id)
	var textura_retrato := textura_cara
	var textura_mapa := _cargar_textura_ruta(sprite_path)
	if textura_mapa == null:
		textura_mapa = _cargar_sprite_mapa(sprite_key, nombre, not personaje_id.is_empty())

	# Las dos referencias visuales comparten el mismo ancho: retrato de perfil
	# a la izquierda y sprite real de exploración a la derecha.
	# Cada imagen tiene su propia superficie Button y no necesita rótulo.
	var fila_imagenes := HBoxContainer.new()
	fila_imagenes.name = "CharacterImagesRow"
	fila_imagenes.custom_minimum_size = Vector2(0.0, 112.0)
	fila_imagenes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_imagenes.add_theme_constant_override("separation", 5)
	detalle.add_child(fila_imagenes)

	var marco_retrato := PanelContainer.new()
	marco_retrato.name = "PortraitButtonSurface"
	marco_retrato.custom_minimum_size = Vector2(0.0, 112.0)
	marco_retrato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marco_retrato.size_flags_stretch_ratio = 1.0
	marco_retrato.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	fila_imagenes.add_child(marco_retrato)

	var retrato_cara := TextureRect.new()
	retrato_cara.name = "CharacterFace"
	retrato_cara.custom_minimum_size = Vector2(0.0, 102.0)
	retrato_cara.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retrato_cara.size_flags_vertical = Control.SIZE_EXPAND_FILL
	retrato_cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato_cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato_cara.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	retrato_cara.texture = textura_retrato
	retrato_cara.modulate = Color.WHITE if conocido else Color.BLACK
	if textura_retrato == null:
		var iniciales_retrato := Label.new()
		iniciales_retrato.name = "CharacterFaceFallback"
		iniciales_retrato.text = nombre.substr(0, 2).to_upper()
		iniciales_retrato.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iniciales_retrato.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		iniciales_retrato.add_theme_font_size_override("font_size", 20)
		marco_retrato.add_child(iniciales_retrato)
	else:
		marco_retrato.add_child(retrato_cara)

	var marco_mapa := PanelContainer.new()
	marco_mapa.name = "MapSpriteButtonSurface"
	marco_mapa.custom_minimum_size = Vector2(0.0, 112.0)
	marco_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marco_mapa.size_flags_stretch_ratio = 1.0
	marco_mapa.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())
	fila_imagenes.add_child(marco_mapa)

	var sprite_mapa := TextureRect.new()
	sprite_mapa.name = "CharacterMapSprite"
	sprite_mapa.custom_minimum_size = Vector2(0.0, 102.0)
	sprite_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite_mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sprite_mapa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite_mapa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite_mapa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_mapa.texture = textura_mapa
	sprite_mapa.modulate = Color.WHITE if conocido else Color.BLACK
	if textura_mapa == null:
		var sin_sprite := Label.new()
		sin_sprite.name = "MapSpriteFallback"
		sin_sprite.text = "—"
		sin_sprite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sin_sprite.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sin_sprite.add_theme_font_size_override("font_size", 18)
		marco_mapa.add_child(sin_sprite)
	else:
		marco_mapa.add_child(sprite_mapa)

	var titulo := Button.new()
	titulo.name = "CharacterName"
	titulo.text = nombre if conocido else "Desconocido"
	titulo.custom_minimum_size = Vector2(0.0, 28.0)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.focus_mode = Control.FOCUS_NONE
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titulo.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	titulo.add_theme_font_size_override("font_size", 13)
	titulo.add_theme_color_override("font_color", Color("#FFF3D6"))
	PIXEL_UI_THEME.apply(titulo, false)
	detalle.add_child(titulo)

	# Restaurar antes de cualquier salida temprana (p. ej. relaciones aún cargando).
	if restaurar_scroll:
		_restaurar_scroll_despues_de_seleccionar(scroll_guardado, personaje_id)

	if not conocido:
		var pista := Label.new()
		pista.name = "UndiscoveredCharacterHint"
		pista.text = "Habla con esta persona para conocerla."
		pista.add_theme_font_size_override("font_size", 9)
		detalle.add_child(pista)
		return

	if relacion.is_empty():
		var pendiente := (
			sistema != null
			and is_instance_valid(sistema)
			and sistema.has_method("esta_cargado")
			and not bool(sistema.call("esta_cargado"))
		)
		var estado_relacion := Label.new()
		if pendiente:
			estado_relacion.text = "Relaciones sociales cargando..."
		else:
			estado_relacion.text = "Sin datos sociales disponibles en esta copia local."
		estado_relacion.add_theme_font_size_override("font_size", 9)
		detalle.add_child(estado_relacion)
		return

	# Agrupar amistad y progreso sobre la misma superficie que los botones.
	var panel_amistad := PanelContainer.new()
	panel_amistad.name = "FriendshipPanel"
	panel_amistad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# La superficie Button del panel derecho ya contiene toda la columna;
	# la sección de amistad queda transparente para evitar un segundo recuadro.
	panel_amistad.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	detalle.add_child(panel_amistad)

	var margen_amistad := MarginContainer.new()
	margen_amistad.name = "FriendshipMargin"
	margen_amistad.add_theme_constant_override("margin_left", 7)
	margen_amistad.add_theme_constant_override("margin_top", 5)
	margen_amistad.add_theme_constant_override("margin_right", 7)
	margen_amistad.add_theme_constant_override("margin_bottom", 5)
	panel_amistad.add_child(margen_amistad)

	var contenido_amistad := VBoxContainer.new()
	contenido_amistad.name = "FriendshipContent"
	contenido_amistad.add_theme_constant_override("separation", 4)
	margen_amistad.add_child(contenido_amistad)

	var etiqueta_amistad := Label.new()
	etiqueta_amistad.text = "Amistad"
	etiqueta_amistad.add_theme_font_size_override("font_size", 10)
	contenido_amistad.add_child(etiqueta_amistad)

	var amistad_guardada := float(relacion.get("amistad", 0.0))
	var amistad_visual := _amistad_a_valor_visual(amistad_guardada)
	var barra_amistad := ProgressBar.new()
	barra_amistad.name = "FriendshipBar"
	barra_amistad.min_value = 0.0
	barra_amistad.max_value = 100.0
	barra_amistad.value = amistad_visual
	barra_amistad.show_percentage = false
	barra_amistad.custom_minimum_size = Vector2(0.0, 16.0)
	barra_amistad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(barra_amistad, false)
	contenido_amistad.add_child(barra_amistad)


func _restaurar_scroll_despues_de_seleccionar(valor: int, personaje_id: String) -> void:
	# Dejar que ScrollContainer procese su ajuste automático y restaurar en
	# el mismo ciclo de renderizado, sin esperar un segundo frame visible.
	await get_tree().process_frame
	call_deferred("_aplicar_scroll_seleccion", valor, personaje_id)


func _aplicar_scroll_seleccion(valor: int, personaje_id: String) -> void:
	if is_instance_valid(_lista_scroll) and _personaje_seleccionado_id == personaje_id:
		_lista_scroll.scroll_vertical = valor


func _amistad_a_valor_visual(amistad: float) -> float:
	return clampf(amistad, 0.0, 100.0)


func _limpiar() -> void:
	_botones.clear()
	_personajes_por_id.clear()
	if lista != null:
		for hijo in lista.get_children():
			hijo.queue_free()
	_limpiar_detalle()


func _limpiar_detalle() -> void:
	if detalle == null:
		return
	for hijo in detalle.get_children():
		hijo.queue_free()
