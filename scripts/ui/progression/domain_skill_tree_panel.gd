extends Control
class_name DomainSkillTreePanel

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const SKILL_EFFECTS = preload("res://scripts/gameplay/progression/domain_skill_tree_effect_service.gd")

var _catalogo: Array[Dictionary] = []
var _estados: Array[Dictionary] = []
var _dominio_actual := ""
var _nodo_actual := ""
var _botones_dominios: HBoxContainer
var _lista_nodos: VBoxContainer
var _titulo: Label
var _descripcion: Label
var _estado: Label
var _requisitos: RichTextLabel
var _efecto: Label
var _fuente: Label
var _aprender: Button
var _mensaje: Label


func _ready() -> void:
	_construir_interfaz()
	if is_instance_valid(WorldData) and not WorldData.habilidades_dominios_game_actualizadas.is_connected(_al_catalogo_habilidades_actualizado):
		WorldData.habilidades_dominios_game_actualizadas.connect(_al_catalogo_habilidades_actualizado)
	if is_instance_valid(SupabaseClient) and not SupabaseClient.habilidades_dominios_game_cargadas.is_connected(_al_catalogo_habilidades_cargado):
		SupabaseClient.habilidades_dominios_game_cargadas.connect(_al_catalogo_habilidades_cargado)
	actualizar()
	if _catalogo.is_empty() and is_instance_valid(SupabaseClient):
		SupabaseClient.call_deferred("cargar_habilidades_dominios_game")


func _al_catalogo_habilidades_actualizado() -> void:
	actualizar()


func _al_catalogo_habilidades_cargado(habilidades: Array) -> void:
	configurar_catalogo(habilidades)


func _construir_interfaz() -> void:
	for hijo in get_children():
		hijo.queue_free()
	var raiz := VBoxContainer.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_theme_constant_override("separation", 6)
	add_child(raiz)

	_botones_dominios = HBoxContainer.new()
	_botones_dominios.add_theme_constant_override("separation", 4)
	_botones_dominios.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel_dominios := PanelContainer.new()
	MENU_LAYOUT.aplicar_superficie(panel_dominios, "button")
	panel_dominios.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raiz.add_child(panel_dominios)
	var margen_dominios: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		panel_dominios,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"SkillDomainsMargin"
	)
	margen_dominios.add_child(_botones_dominios)

	_mensaje = Label.new()
	_mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensaje.add_theme_font_size_override("font_size", 11)
	_mensaje.add_theme_color_override("font_color", Color(0.75, 0.67, 0.54, 1))
	_mensaje.text = ""
	_mensaje.visible = false
	raiz.add_child(_mensaje)

	var contenido := HBoxContainer.new()
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 8)
	raiz.add_child(contenido)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(205, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var panel_lista := PanelContainer.new()
	MENU_LAYOUT.aplicar_superficie(panel_lista, "button")
	panel_lista.custom_minimum_size = Vector2(205, 0)
	panel_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(panel_lista)
	var margen_lista: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		panel_lista,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"SkillListMargin"
	)
	margen_lista.add_child(scroll)

	_lista_nodos = VBoxContainer.new()
	_lista_nodos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_nodos.add_theme_constant_override("separation", 3)
	scroll.add_child(_lista_nodos)

	var detalle := VBoxContainer.new()
	detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detalle.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	var panel_detalle := PanelContainer.new()
	MENU_LAYOUT.aplicar_superficie(panel_detalle, "button")
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(panel_detalle)
	var margen_detalle: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		panel_detalle,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"SkillDetailMargin"
	)
	margen_detalle.add_child(detalle)

	_titulo = Label.new()
	_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titulo.add_theme_font_size_override("font_size", 13)
	_titulo.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7, 1))
	detalle.add_child(_titulo)

	_estado = Label.new()
	_estado.add_theme_font_size_override("font_size", 10)
	_estado.add_theme_color_override("font_color", Color(0.78, 0.68, 0.52, 1))
	detalle.add_child(_estado)

	_descripcion = Label.new()
	_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_descripcion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_descripcion.add_theme_font_size_override("font_size", 11)
	_descripcion.add_theme_color_override("font_color", Color(0.88, 0.82, 0.7, 1))
	detalle.add_child(_descripcion)

	_requisitos = RichTextLabel.new()
	_requisitos.bbcode_enabled = false
	_requisitos.fit_content = true
	_requisitos.scroll_active = false
	_requisitos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_requisitos.add_theme_font_size_override("normal_font_size", 10)
	_requisitos.add_theme_color_override("default_color", Color(0.78, 0.68, 0.52, 1))
	detalle.add_child(_requisitos)

	_efecto = Label.new()
	_efecto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_efecto.add_theme_font_size_override("font_size", 10)
	_efecto.add_theme_color_override("font_color", Color(0.82, 0.76, 0.64, 1))
	detalle.add_child(_efecto)

	_fuente = Label.new()
	_fuente.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fuente.add_theme_font_size_override("font_size", 10)
	_fuente.add_theme_color_override("font_color", Color(0.82, 0.76, 0.64, 1))
	detalle.add_child(_fuente)

	_aprender = Button.new()
	_aprender.text = "Aprender"
	_aprender.custom_minimum_size = Vector2(0, 28)
	_aprender.pressed.connect(_al_aprender)
	detalle.add_child(_aprender)
	PIXEL_UI_THEME.apply(self, false)


func actualizar() -> void:
	var catalogo_variant: Variant = GameState.obtener_catalogo_habilidades_dominios()
	var catalogo: Array = catalogo_variant as Array if catalogo_variant is Array else []
	configurar_catalogo(catalogo)


func configurar_catalogo(nodos: Array) -> void:
	_catalogo.clear()
	for variante in nodos:
		if variante is Dictionary:
			_catalogo.append((variante as Dictionary).duplicate(true))
	_estados = GameState.evaluar_arbol_habilidades(_catalogo)
	_reconstruir_dominios()
	_reconstruir_nodos()
	if _catalogo.is_empty():
		_mensaje.text = "Sin habilidades disponibles."
		_mensaje.visible = true
		_mostrar_detalle_vacio("Sin habilidades", "")
	else:
		var primero := _primer_nodo_visible()
		if primero.is_empty():
			_dominio_actual = ""
			_nodo_actual = ""
			_reconstruir_dominios()
			_reconstruir_nodos()
			_mensaje.text = "Sin habilidades disponibles."
			_mensaje.visible = true
			_mostrar_detalle_vacio("Sin habilidades disponibles.", "")
			return
		_mensaje.visible = false
		if _nodo_actual.is_empty() or _buscar_nodo(_nodo_actual).is_empty():
			_nodo_actual = str(primero.get("id", ""))
		_mostrar_nodo(_nodo_actual)


func _reconstruir_dominios() -> void:
	for hijo in _botones_dominios.get_children():
		hijo.queue_free()
	var dominios: Array[String] = []
	for nodo in _catalogo:
		var dominio := str(nodo.get("dominio_id", "")).strip_edges()
		var estado := _estado_nodo(str(nodo.get("id", "")))
		if dominio.is_empty() or not bool(estado.get("visible", nodo.get("visible", false))):
			continue
		if not dominios.has(dominio):
			dominios.append(dominio)
	dominios.sort_custom(func(a: String, b: String) -> bool:
		var orden_a := _orden_dominio(a)
		var orden_b := _orden_dominio(b)
		return orden_a < orden_b if orden_a != orden_b else a < b
	)
	if dominios.is_empty():
		_dominio_actual = ""
		return
	if not dominios.has(_dominio_actual):
		_dominio_actual = dominios[0]
	for dominio in dominios:
		var boton := Button.new()
		boton.text = _nombre_dominio(dominio)
		boton.toggle_mode = true
		boton.button_pressed = dominio == _dominio_actual
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.custom_minimum_size = Vector2(0, 24)
		boton.add_theme_font_size_override("font_size", 9)
		boton.pressed.connect(_al_seleccionar_dominio.bind(dominio))
		_botones_dominios.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)


func _reconstruir_nodos() -> void:
	for hijo in _lista_nodos.get_children():
		hijo.queue_free()
	var visibles: Array[Dictionary] = []
	for nodo in _catalogo:
		var id := str(nodo.get("id", ""))
		var estado := _estado_nodo(id)
		if str(nodo.get("dominio_id", "")) != _dominio_actual or not bool(estado.get("visible", nodo.get("visible", false))):
			continue
		visibles.append(nodo)
	visibles.sort_custom(Callable(self, "_comparar_nodos_por_rama"))
	for indice in range(visibles.size()):
		var nodo: Dictionary = visibles[indice]
		var id := str(nodo.get("id", ""))
		var estado := _estado_nodo(id)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 3)
		var conector := Label.new()
		var profundidad := _profundidad_nodo(id)
		var prefijo := "│  ".repeat(maxi(profundidad - 1, 0))
		prefijo += "└─ " if indice == visibles.size() - 1 else "├─ "
		conector.text = prefijo
		conector.custom_minimum_size = Vector2(30, 28)
		conector.add_theme_font_size_override("font_size", 9)
		conector.add_theme_color_override("font_color", Color(0.65, 0.52, 0.35, 1))
		fila.add_child(conector)
		var boton := Button.new()
		boton.text = _nombre_nodo(nodo)
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.custom_minimum_size = Vector2(0, 28)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.add_theme_font_size_override("font_size", 9)
		boton.pressed.connect(_al_seleccionar_nodo.bind(id))
		fila.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
		_lista_nodos.add_child(fila)


func _comparar_nodos_por_rama(a: Dictionary, b: Dictionary) -> bool:
	var profundidad_a := _profundidad_nodo(str(a.get("id", "")))
	var profundidad_b := _profundidad_nodo(str(b.get("id", "")))
	if profundidad_a != profundidad_b:
		return profundidad_a < profundidad_b
	return int(a.get("orden_visual", 0)) < int(b.get("orden_visual", 0))


func _profundidad_nodo(nodo_id: String, visitados: Dictionary = {}) -> int:
	if nodo_id.is_empty() or bool(visitados.get(nodo_id, false)):
		return 0
	var visitados_siguiente := visitados.duplicate()
	visitados_siguiente[nodo_id] = true
	var nodo := _buscar_nodo(nodo_id)
	var prerrequisitos_variant: Variant = nodo.get("prerrequisitos", [])
	if not prerrequisitos_variant is Array:
		return 0
	var profundidad := 0
	for requisito_variant in prerrequisitos_variant as Array:
		var requisito := str(requisito_variant).strip_edges()
		profundidad = maxi(profundidad, 1 + _profundidad_nodo(requisito, visitados_siguiente))
	return profundidad


func _al_seleccionar_dominio(dominio: String) -> void:
	_dominio_actual = dominio
	_nodo_actual = ""
	_reconstruir_dominios()
	_reconstruir_nodos()
	var primero := _primer_nodo_visible()
	_nodo_actual = str(primero.get("id", ""))
	_mostrar_nodo(_nodo_actual)


func _al_seleccionar_nodo(nodo_id: String) -> void:
	_nodo_actual = nodo_id
	_mostrar_nodo(nodo_id)


func _mostrar_nodo(nodo_id: String) -> void:
	var nodo := _buscar_nodo(nodo_id)
	if nodo.is_empty():
		_mostrar_detalle_vacio("Selecciona una habilidad", "Elige un nodo de la rama para consultar sus requisitos.")
		return
	var estado := _estado_nodo(nodo_id)
	var estado_texto := str(estado.get("estado", "desconocido"))
	_titulo.text = _nombre_nodo(nodo)
	_estado.text = _etiqueta_estado(estado_texto)
	_descripcion.text = str(nodo.get("descripcion", nodo.get("resumen", ""))).strip_edges()
	_descripcion.visible = not _descripcion.text.is_empty()
	var faltantes_variant: Variant = estado.get("faltantes", [])
	var faltantes: Array = faltantes_variant as Array if faltantes_variant is Array else []
	if faltantes.is_empty():
		_requisitos.text = ""
		_requisitos.visible = false
	else:
		var lineas_faltantes := PackedStringArray()
		for valor in faltantes:
			lineas_faltantes.append("• " + str(valor))
		_requisitos.text = "\n".join(lineas_faltantes)
	_requisitos.visible = not _requisitos.text.is_empty()
	var efecto_descripcion := str(nodo.get("efecto_descripcion", "")).strip_edges()
	if efecto_descripcion.is_empty():
		efecto_descripcion = SKILL_EFFECTS.obtener_descripcion_efecto(nodo)
	if efecto_descripcion.to_lower().contains("pendiente") or efecto_descripcion.to_lower().contains("por definir"):
		efecto_descripcion = ""
	_efecto.text = efecto_descripcion
	_efecto.visible = not efecto_descripcion.is_empty()
	var fuente_variant: Variant = nodo.get("fuente_aprendizaje", {})
	var fuente: Dictionary = fuente_variant as Dictionary if fuente_variant is Dictionary else {}
	_fuente.text = str(fuente.get("nombre", "")).strip_edges()
	_fuente.visible = not _fuente.text.is_empty() and not _fuente.text.to_lower().contains("por definir")
	var efecto_disponible := SKILL_EFFECTS.puede_aplicar(nodo)
	if estado_texto == "disponible" and not efecto_disponible:
		_estado.text = "No disponible"
	_aprender.visible = estado_texto == "disponible" and efecto_disponible and fuente.is_empty()
	_aprender.disabled = not _aprender.visible
	if estado_texto == "disponible" and efecto_disponible and not fuente.is_empty():
		_aprender.visible = true
		_aprender.disabled = true
		_aprender.text = "Aprender en la fuente"
	else:
		_aprender.text = "Aprender"


func _mostrar_detalle_vacio(titulo: String, descripcion: String) -> void:
	_titulo.text = titulo
	_estado.text = ""
	_descripcion.text = descripcion
	_descripcion.visible = not descripcion.is_empty()
	_requisitos.text = ""
	_requisitos.visible = false
	_efecto.text = ""
	_fuente.text = ""
	_aprender.visible = false


func _al_aprender() -> void:
	if _nodo_actual.is_empty():
		return
	var resultado: Dictionary = GameState.aprender_habilidad([], _nodo_actual)
	if not bool(resultado.get("ok", false)):
		_estado.text = "Aún no puedes aprenderla."
		return
	actualizar()
	_mostrar_nodo(_nodo_actual)


func _primer_nodo_visible() -> Dictionary:
	for nodo in _catalogo:
		var estado := _estado_nodo(str(nodo.get("id", "")))
		if str(nodo.get("dominio_id", "")) == _dominio_actual and bool(estado.get("visible", nodo.get("visible", false))):
			return nodo
	return {}


func _buscar_nodo(nodo_id: String) -> Dictionary:
	for nodo in _catalogo:
		if str(nodo.get("id", "")) == nodo_id:
			return nodo
	return {}


func _estado_nodo(nodo_id: String) -> Dictionary:
	for estado in _estados:
		if str(estado.get("id", "")) == nodo_id:
			return estado
	return {}


func _nombre_nodo(nodo: Dictionary) -> String:
	return str(nodo.get("nombre", nodo.get("titulo", nodo.get("id", "Habilidad"))))


func _orden_dominio(dominio: String) -> int:
	for nodo in _catalogo:
		if str(nodo.get("dominio_id", "")) == dominio:
			return int(nodo.get("dominio_orden", 99))
	return 99


func _nombre_dominio(dominio: String) -> String:
	var clave := "dominio_nombre"
	for nodo in _catalogo:
		if str(nodo.get("dominio_id", "")) == dominio:
			var nombre := str(nodo.get(clave, "")).strip_edges()
			if not nombre.is_empty():
				return nombre
	return dominio.replace("_", " ").capitalize()


func _etiqueta_estado(estado: String) -> String:
	match estado:
		"aprendido":
			return "Aprendida"
		"disponible":
			return "Disponible"
		"bloqueado":
			return "Bloqueada"
		_:
			return "No disponible"
