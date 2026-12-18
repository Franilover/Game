extends Control
class_name DonesAdminPanel

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")

var _system: DonesSystemService
var _repository: DonesRepositoryService
var _jugador: Player
var _lista: VBoxContainer
var _detalle: VBoxContainer
var _don_id: String = ""
var _don_id_pendiente: String = ""
var _campos: Dictionary = {}
var _composicion: Array[Dictionary] = []
var _composicion_modificada: bool = false
var _estado: Label
var _auditoria: Array[Dictionary] = []
var _es_admin: bool = false
var _boton_nuevo: Button
var _boton_categoria: Button
var _columnas: BoxContainer
var _panel_lista: PanelContainer
var _panel_detalle: PanelContainer
var _columna_lista: VBoxContainer
var _columna_detalle: VBoxContainer
var _scroll_lista: ScrollContainer
var _scroll_detalle: ScrollContainer
var _separador_columnas: VSeparator
var _encabezado: BoxContainer
var _grupo_dones: ButtonGroup
var _filtro_solo_existentes: CheckBox


func _ready() -> void:
	_system = get_node_or_null("/root/DonesSystem") as DonesSystemService
	_repository = get_node_or_null("/root/DonesRepository") as DonesRepositoryService
	_crear_interfaz()
	visible = false
	if is_instance_valid(_system):
		if not _system.catalogo_actualizado.is_connected(_al_catalogo_actualizado):
			_system.catalogo_actualizado.connect(_al_catalogo_actualizado)
		if not _system.estado_actualizado.is_connected(_al_estado_actualizado):
			_system.estado_actualizado.connect(_al_estado_actualizado)
	if is_instance_valid(_repository):
		if not _repository.operacion_completada.is_connected(_al_operacion_completada):
			_repository.operacion_completada.connect(_al_operacion_completada)
		if not _repository.auditoria_cargada.is_connected(_al_auditoria_cargada):
			_repository.auditoria_cargada.connect(_al_auditoria_cargada)


func abrir(jugador: Player = null) -> void:
	_jugador = jugador
	visible = true
	_es_admin = GarliaAuth.es_admin()
	_boton_nuevo.visible = _es_admin
	_boton_categoria.visible = _es_admin
	# Todos los usuarios autenticados consultan el catálogo publicado; solo
	# las cuentas Admin reciben controles de edición y publicación.
	if is_instance_valid(_repository):
		_repository.cargar_catalogo()
	_estado.text = "Actualizando catálogo de Dones desde Supabase..."
	_refrescar_lista()
	_refrescar_detalle()


func _crear_interfaz() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 6)
	add_child(layout)

	# Barra superior: título y acciones de autoría, separadas del catálogo.
	_encabezado = BoxContainer.new()
	_encabezado.vertical = false
	_encabezado.add_theme_constant_override("separation", 6)
	layout.add_child(_encabezado)

	var titulo := _crear_etiqueta("DONES")
	titulo.add_theme_color_override("font_color", Color("#D8C39D"))
	titulo.add_theme_font_size_override("font_size", 13)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_encabezado.add_child(titulo)

	_boton_nuevo = _crear_boton("+ NUEVO DON", _nuevo_don)
	_boton_nuevo.custom_minimum_size = Vector2(104, 28)
	_encabezado.add_child(_boton_nuevo)
	_boton_categoria = _crear_boton("+ CATEGORÍA", _nueva_categoria)
	_boton_categoria.custom_minimum_size = Vector2(104, 28)
	_encabezado.add_child(_boton_categoria)

	var divisor := HSeparator.new()
	layout.add_child(divisor)

	_columnas = BoxContainer.new()
	_columnas.name = "DonesColumns"
	_columnas.vertical = false
	_columnas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columnas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columnas.add_theme_constant_override("separation", 8)
	layout.add_child(_columnas)

	_panel_lista = PanelContainer.new()
	_panel_lista.name = "DonesListSurface"
	_panel_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_lista.size_flags_stretch_ratio = 0.34
	MENU_LAYOUT.aplicar_superficie(_panel_lista, "button")
	_columnas.add_child(_panel_lista)
	var margen_lista: MarginContainer = MENU_LAYOUT.crear_margen_interior(_panel_lista, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "DonesListMargin")
	_panel_lista.add_child(margen_lista)

	_columna_lista = VBoxContainer.new()
	_columna_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columna_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columna_lista.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	margen_lista.add_child(_columna_lista)

	var titulo_lista := _crear_etiqueta("CATÁLOGO")
	titulo_lista.add_theme_color_override("font_color", Color("#D8C39D"))
	_columna_lista.add_child(titulo_lista)

	_filtro_solo_existentes = CheckBox.new()
	_filtro_solo_existentes.name = "SoloDonesExistentes"
	_filtro_solo_existentes.text = "Solo Dones existentes"
	_filtro_solo_existentes.add_theme_font_size_override("font_size", 10)
	_filtro_solo_existentes.toggled.connect(func(_activo: bool) -> void:
		_refrescar_lista()
	)
	_columna_lista.add_child(_filtro_solo_existentes)

	_scroll_lista = ScrollContainer.new()
	_scroll_lista.name = "DonesCatalogScroll"
	_scroll_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_lista.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_lista.follow_focus = false
	_columna_lista.add_child(_scroll_lista)

	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 3)
	_scroll_lista.add_child(_lista)

	_separador_columnas = VSeparator.new()
	_columnas.add_child(_separador_columnas)

	_panel_detalle = PanelContainer.new()
	_panel_detalle.name = "DonesDetailSurface"
	_panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_detalle.size_flags_stretch_ratio = 0.66
	MENU_LAYOUT.aplicar_superficie(_panel_detalle, "button")
	_columnas.add_child(_panel_detalle)
	var margen_detalle: MarginContainer = MENU_LAYOUT.crear_margen_interior(_panel_detalle, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "DonesDetailMargin")
	_panel_detalle.add_child(margen_detalle)

	_columna_detalle = VBoxContainer.new()
	_columna_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columna_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columna_detalle.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	margen_detalle.add_child(_columna_detalle)

	var titulo_detalle := _crear_etiqueta("DETALLE")
	titulo_detalle.add_theme_color_override("font_color", Color("#D8C39D"))
	_columna_detalle.add_child(titulo_detalle)

	_scroll_detalle = ScrollContainer.new()
	_scroll_detalle.name = "DonesDetailScroll"
	_scroll_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_detalle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_detalle.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_detalle.follow_focus = false
	_columna_detalle.add_child(_scroll_detalle)

	_detalle = VBoxContainer.new()
	_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_theme_constant_override("separation", 6)
	_scroll_detalle.add_child(_detalle)

	_estado = Label.new()
	_estado.name = "DonesStatus"
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size = Vector2(0, 22)
	_estado.add_theme_font_size_override("font_size", 10)
	_columna_detalle.add_child(_estado)

	call_deferred("_ajustar_distribucion")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_ajustar_distribucion()


func _ajustar_distribucion() -> void:
	if not is_instance_valid(_columnas):
		return
	var compacto := size.x < 540.0
	_columnas.vertical = compacto
	_encabezado.vertical = compacto
	_separador_columnas.visible = not compacto
	if compacto:
		_panel_lista.custom_minimum_size = Vector2(0, 118)
		_panel_lista.size_flags_stretch_ratio = 0.32
		_panel_detalle.size_flags_stretch_ratio = 0.68
	else:
		_panel_lista.custom_minimum_size = Vector2(150, 0)
		_panel_lista.size_flags_stretch_ratio = 0.34
		_panel_detalle.size_flags_stretch_ratio = 0.66
	_scroll_lista.custom_minimum_size = Vector2(0, 0)
	_scroll_detalle.custom_minimum_size = Vector2(0, 0)


func _refrescar_lista() -> void:
	if not is_instance_valid(_system):
		return
	for hijo in _lista.get_children():
		hijo.queue_free()
	_grupo_dones = ButtonGroup.new()
	var catalogo := _system.obtener_catalogo()
	if catalogo.is_empty():
		_lista.add_child(_crear_etiqueta("Esperando catálogo de Supabase..."))
		return

	var solo_existentes := is_instance_valid(_filtro_solo_existentes) and _filtro_solo_existentes.button_pressed
	var cantidad_dones := 0
	for tipo in _system.obtener_tipos():
		var tipo_id := str(tipo.get("id", ""))
		var categorias_con_dones: Array[Dictionary] = []
		for categoria in _system.obtener_categorias(tipo_id):
			var categoria_id := str(categoria.get("id", ""))
			var dones_categoria := _system.obtener_dones(categoria_id)
			if dones_categoria.is_empty():
				continue
			cantidad_dones += dones_categoria.size()
			categorias_con_dones.append({
				"nombre": str(categoria.get("nombre", categoria_id)),
				"dones": dones_categoria
			})
		if categorias_con_dones.is_empty():
			continue
		if not solo_existentes:
			var encabezado_tipo := _crear_etiqueta(str(tipo.get("nombre", tipo_id)).to_upper())
			encabezado_tipo.add_theme_color_override("font_color", Color("#D8C39D"))
			_lista.add_child(encabezado_tipo)
		for grupo in categorias_con_dones:
			if not solo_existentes:
				var encabezado_categoria := _crear_etiqueta("  " + str(grupo.get("nombre", "")))
				encabezado_categoria.add_theme_color_override("font_color", Color("#D8C39D"))
				_lista.add_child(encabezado_categoria)
			for don in grupo.get("dones", []):
				_agregar_don_a_lista(don)
	if cantidad_dones == 0:
		_lista.add_child(_crear_etiqueta("No hay Dones registrados en el catálogo."))


func _agregar_don_a_lista(don: Dictionary) -> void:
	var don_id := str(don.get("id", ""))
	if don_id.is_empty():
		return
	var estado := str(don.get("estado", "borrador"))
	var texto_don := str(don.get("nombre", don_id))
	if _es_admin:
		texto_don += " · " + estado
	var boton := _crear_boton(texto_don, func() -> void:
		_seleccionar_don(don_id)
	)
	boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	boton.toggle_mode = true
	boton.button_group = _grupo_dones
	boton.button_pressed = don_id == _don_id
	boton.custom_minimum_size = Vector2(0, 25)
	_lista.add_child(boton)


func _seleccionar_don(don_id: String) -> void:
	_don_id = don_id
	_composicion_modificada = false
	_auditoria.clear()
	_repository.cargar_auditoria_don(don_id)
	_refrescar_detalle()


func _nuevo_don() -> void:
	if not _es_admin:
		return
	_don_id = ""
	_composicion.clear()
	_composicion_modificada = false
	_refrescar_detalle()


func _nueva_categoria() -> void:
	if not _es_admin:
		return
	_don_id = ""
	_composicion.clear()
	_composicion_modificada = false
	_limpiar_detalle()
	_detalle.add_child(_crear_etiqueta("Crear categoría"))
	var tipo_selector := OptionButton.new()
	for tipo in _system.obtener_tipos():
		tipo_selector.add_item(str(tipo.get("nombre", "")))
		tipo_selector.set_item_metadata(tipo_selector.item_count - 1, str(tipo.get("id", "")))
	_detalle.add_child(tipo_selector)
	var clave := _crear_line_edit("clave", "")
	var nombre := _crear_line_edit("Nombre de categoría", "")
	var orden := SpinBox.new()
	orden.min_value = 0
	orden.max_value = 999
	orden.value = 0
	_detalle.add_child(clave)
	_detalle.add_child(nombre)
	_detalle.add_child(orden)
	_detalle.add_child(_crear_boton("Crear categoría", func() -> void:
		if tipo_selector.item_count == 0:
			_estado.text = "No hay tipos de Dones."
			return
		_repository.admin_crear_categoria(
			str(tipo_selector.get_item_metadata(tipo_selector.selected)),
			clave.text,
			nombre.text,
			int(orden.value)
		)
		_estado.text = "Creando categoría en Supabase..."
	))


func _refrescar_detalle() -> void:
	if not is_instance_valid(_detalle) or not is_instance_valid(_system):
		return
	_limpiar_detalle()
	_campos.clear()
	var don := _obtener_don_actual()
	if not _don_id.is_empty() and don.is_empty():
		_detalle.add_child(_crear_etiqueta("El Don seleccionado ya no está disponible."))
		return
	if not _es_admin:
		if don.is_empty():
			_detalle.add_child(_crear_etiqueta("Selecciona un Don del catálogo."))
		else:
			_crear_detalle_jugador(don)
		return
	if don.is_empty():
		_detalle.add_child(_crear_etiqueta("Nuevo Don"))
	else:
		_detalle.add_child(_crear_etiqueta("Editar Don · " + str(don.get("estado", ""))))
		_crear_acciones_admin_personaje()
	_crear_formulario(don)


func _crear_acciones_admin_personaje() -> void:
	_detalle.add_child(_crear_etiqueta("GESTIÓN DEL PERSONAJE ACTUAL"))
	var personaje_activo := _system.tiene_personaje_activo()
	var aprendido := _system.esta_aprendido(_don_id)
	_detalle.add_child(_crear_etiqueta(
		"Personaje activo: listo para recibir Dones." if personaje_activo
		else "No hay un personaje activo. Inicia una partida para conceder Dones."
	))
	_detalle.add_child(_crear_etiqueta(
		"Estado en esta partida: ya concedido." if aprendido
		else "Estado en esta partida: todavía no concedido."
	))
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 6)
	var conceder := _crear_boton("CONCEDER", func() -> void:
		_estado.text = "Concediendo Don al personaje en Supabase..."
		_system.admin_conceder(_don_id, "Concedido desde el panel Admin de Dones")
	)
	var retirar := _crear_boton("RETIRAR", func() -> void:
		_estado.text = "Retirando Don del personaje en Supabase..."
		_system.admin_retirar(_don_id, "Retirado desde el panel Admin de Dones")
	)
	conceder.disabled = not personaje_activo or aprendido
	retirar.disabled = not personaje_activo or not aprendido
	acciones.add_child(conceder)
	acciones.add_child(retirar)
	_detalle.add_child(acciones)


func _crear_detalle_jugador(don: Dictionary) -> void:
	_detalle.add_child(_crear_etiqueta(str(don.get("nombre", "Don"))))
	var descripcion := str(don.get("descripcion", "")).strip_edges()
	if not descripcion.is_empty():
		_detalle.add_child(_crear_etiqueta(descripcion))
	var estado := str(don.get("estado", ""))
	if estado != "publicado":
		_detalle.add_child(_crear_etiqueta("Este Don todavía no está disponible para aprender."))
		return
	if _system.esta_aprendido(_don_id):
		_detalle.add_child(_crear_etiqueta("Ya forma parte de tu partida."))
		return
	var boton := _crear_boton("Añadir a mi partida", func() -> void:
		_system.aprender(_don_id)
	)
	boton.disabled = not _system.tiene_personaje_activo()
	_detalle.add_child(boton)
	if not _system.tiene_personaje_activo():
		_detalle.add_child(_crear_etiqueta("Inicia una partida para añadir este Don al personaje."))


func _crear_formulario(don: Dictionary) -> void:
	_campos["clave"] = _agregar_linea("Clave", str(don.get("clave", "")))
	_campos["nombre"] = _agregar_linea("Nombre", str(don.get("nombre", "")))
	_campos["descripcion"] = _agregar_texto("Descripción", str(don.get("descripcion", "")), 3)
	_campos["icono"] = _agregar_linea("Icono", str(don.get("icono", "")))

	var categoria := OptionButton.new()
	for entrada in _system.obtener_categorias():
		categoria.add_item(str(entrada.get("nombre", "")))
		categoria.set_item_metadata(categoria.item_count - 1, str(entrada.get("id", "")))
	_campos["categoria_id"] = categoria
	_agregar_control("Categoría", categoria)
	_seleccionar_metadata(categoria, str(don.get("categoria_id", "")))

	var modalidad := _crear_selector([
		["Instantánea", "instantanea"], ["Dirigida", "dirigida"],
		["Direccional", "direccional"], ["Área", "area"],
		["Canalizada", "canalizada"], ["Preparada", "preparada"]
	], str(don.get("modalidad", "instantanea")))
	_campos["modalidad"] = modalidad
	_agregar_control("Modalidad", modalidad)

	var estado := _crear_selector([
		["Borrador", "borrador"], ["Validado", "validado"],
		["Publicado", "publicado"], ["Deshabilitado", "deshabilitado"],
		["Archivado", "archivado"]
	], str(don.get("estado", "borrador")))
	_campos["estado"] = estado
	_agregar_control("Estado", estado)

	var visibilidad := _crear_selector([
		["Pública", "publica"], ["Descubrible", "descubrible"], ["Oculta", "oculta"]
	], str(don.get("visibilidad", "publica")))
	_campos["visibilidad"] = visibilidad
	_agregar_control("Visibilidad", visibilidad)

	var vis_requisitos := _crear_selector([
		["Públicos", "publicos"], ["Parciales", "parciales"], ["Privados", "privados"]
	], str(don.get("visibilidad_requisitos", "publicos")))
	_campos["visibilidad_requisitos"] = vis_requisitos
	_agregar_control("Visibilidad de requisitos", vis_requisitos)

	_campos["activacion"] = _agregar_texto("Activación · JSON", _json_texto(don.get("activacion", {"cooldown_s": 0.0, "max_pulsos": 1, "intervalo_s": 0.5, "primer_pulso_inmediato": true, "duracion_maxima_s": 0.0})), 3)
	_campos["coste"] = _agregar_texto("Coste de Eterium · JSON", _json_texto(don.get("coste", {"modelo": "total", "total": 0})), 3)
	_campos["condiciones"] = _agregar_texto("Condiciones · JSON", _json_texto(don.get("condiciones", {})), 3)
	_campos["objetivos"] = _agregar_texto("Objetivos · JSON", _json_texto(don.get("objetivos", {})), 2)
	_campos["interrupciones"] = _agregar_texto("Interrupciones · JSON", _json_texto(don.get("interrupciones", {
		"danio": true, "movimiento": true, "cambio_tipo": true,
		"cambio_categoria": true, "objetivo_perdido": true,
		"condiciones_perdidas": true, "cancelacion_manual": true
	})), 3)
	_campos["persistencia"] = _agregar_texto("Persistencia · JSON", _json_texto(don.get("persistencia", {"politica": "reemplazar", "max_instancias": 1, "alcance": "objetivo"})), 2)
	_campos["requisitos_aprendizaje"] = _agregar_texto("Requisitos de aprendizaje · JSON", _json_texto(don.get("requisitos_aprendizaje", {})), 2)
	_campos["comportamiento_especial"] = _agregar_linea("Comportamiento especial (ID Godot)", str(don.get("comportamiento_especial", "")))
	var especiales := _system.obtener_comportamientos_especiales()
	(_campos["comportamiento_especial"] as LineEdit).editable = not especiales.is_empty()
	if especiales.is_empty():
		(_campos["comportamiento_especial"] as LineEdit).placeholder_text = "Sin comportamientos especiales registrados"

	_detalle.add_child(_crear_boton("Guardar definición", _guardar_definicion))
	if not _don_id.is_empty():
		_crear_editor_composicion(don)
		_detalle.add_child(_crear_etiqueta("Historial administrativo"))
		if _auditoria.is_empty():
			_detalle.add_child(_crear_etiqueta("Cargando historial o sin cambios registrados."))
		else:
			for entrada in _auditoria:
				var marca := str(entrada.get("creado_en", ""))
				var accion := str(entrada.get("accion", ""))
				var version := int(entrada.get("version_definicion", 0))
				_detalle.add_child(_crear_etiqueta("%s · v%d · %s" % [accion, version, marca]))


func _crear_editor_composicion(don: Dictionary) -> void:
	_detalle.add_child(_crear_etiqueta("Composición de efectos"))
	if not _composicion_modificada:
		_composicion.clear()
		for entrada in _system.obtener_catalogo().get("composicion", []):
			if entrada is Dictionary and str((entrada as Dictionary).get("don_id", "")) == _don_id:
				_composicion.append((entrada as Dictionary).duplicate(true))
	for indice in range(_composicion.size()):
		var entrada: Dictionary = _composicion[indice]
		var texto := str(entrada.get("efecto_clave", "")) + " · " + _json_texto(entrada.get("parametros", {}))
		var fila := HBoxContainer.new()
		fila.add_child(_crear_etiqueta(texto))
		var quitar := _crear_boton("×", _quitar_efecto.bind(indice))
		quitar.custom_minimum_size = Vector2(28, 24)
		fila.add_child(quitar)
		_detalle.add_child(fila)

	var efectos_selector := OptionButton.new()
	var efectos: Variant = _system.obtener_catalogo().get("efectos", [])
	if efectos is Array:
		for efecto in efectos as Array:
			if efecto is Dictionary:
				efectos_selector.add_item(str((efecto as Dictionary).get("nombre", "")))
				efectos_selector.set_item_metadata(efectos_selector.item_count - 1, str((efecto as Dictionary).get("clave", "")))
	var cantidad := SpinBox.new()
	cantidad.min_value = 1
	cantidad.max_value = 999
	cantidad.value = 10
	var duracion := SpinBox.new()
	duracion.min_value = 1
	duracion.max_value = 600
	duracion.value = 5
	_detalle.add_child(efectos_selector)
	_detalle.add_child(cantidad)
	_detalle.add_child(_crear_etiqueta("Duración en segundos (si aplica)"))
	_detalle.add_child(duracion)
	_detalle.add_child(_crear_boton("Añadir efecto", func() -> void:
		if efectos_selector.item_count == 0:
			_estado.text = "No hay efectos registrados."
			return
		var clave := str(efectos_selector.get_item_metadata(efectos_selector.selected))
		var modalidad_actual := _metadata_seleccionada(_campos.get("modalidad"))
		var destino: Dictionary = {"tipo": "objetivo"} if clave == "danio_directo" else {"tipo": "jugador"}
		var parametros: Dictionary = {"cantidad": int(cantidad.value)}
		var duracion_config: Dictionary = {}
		if clave == "escudo_temporal":
			parametros = {"reduccion_porcentaje": mini(int(cantidad.value), 90)}
			duracion_config = {"segundos": float(duracion.value)}
		if modalidad_actual == "area" and clave == "danio_directo":
			destino = {"tipo": "area", "centro": "jugador", "radio": 96.0}
		_composicion.append({
			"efecto_clave": clave,
			"orden": _composicion.size(),
			"parametros": parametros,
			"objetivo": destino,
			"duracion": duracion_config
		})
		_composicion_modificada = true
		_refrescar_detalle()
	))
	_detalle.add_child(_crear_boton("Guardar composición", func() -> void:
		_repository.admin_guardar_composicion(_don_id, _composicion)
		_estado.text = "Guardando composición en Supabase..."
	))


func _guardar_definicion() -> void:
	var categoria := _campos.get("categoria_id") as OptionButton
	if categoria == null or categoria.item_count == 0:
		_estado.text = "Crea o selecciona una categoría antes de guardar."
		return
	var payload: Dictionary = {
		"clave": str((_campos.get("clave") as LineEdit).text).strip_edges(),
		"nombre": str((_campos.get("nombre") as LineEdit).text).strip_edges(),
		"descripcion": (_campos.get("descripcion") as TextEdit).text,
		"icono": str((_campos.get("icono") as LineEdit).text).strip_edges(),
		"categoria_id": str(categoria.get_item_metadata(categoria.selected)),
		"modalidad": _metadata_seleccionada(_campos.get("modalidad")),
		"estado": _metadata_seleccionada(_campos.get("estado")),
		"visibilidad": _metadata_seleccionada(_campos.get("visibilidad")),
		"visibilidad_requisitos": _metadata_seleccionada(_campos.get("visibilidad_requisitos")),
		"comportamiento_especial": str((_campos.get("comportamiento_especial") as LineEdit).text).strip_edges()
	}
	for clave in ["activacion", "coste", "condiciones", "objetivos", "interrupciones", "persistencia", "requisitos_aprendizaje"]:
		var campo := _campos.get(clave) as TextEdit
		var valor: Variant = JSON.parse_string(campo.text)
		if not valor is Dictionary:
			_estado.text = "El campo " + clave + " debe contener un objeto JSON válido."
			return
		payload[clave] = valor
	if payload["clave"].is_empty() or payload["nombre"].is_empty():
		_estado.text = "La clave y el nombre son obligatorios."
		return
	if str(payload.get("estado", "")) == "publicado":
		var coste: Dictionary = payload.get("coste", {})
		var modelo := str(coste.get("modelo", "total"))
		var max_pulsos := maxi(int((payload.get("activacion", {}) as Dictionary).get("max_pulsos", 1)), 1)
		var coste_total := 0
		match modelo:
			"total":
				coste_total = maxi(int(coste.get("total", coste.get("eterium", 0))), 0)
			"por_pulso":
				coste_total = maxi(int(coste.get("por_pulso", 0)), 0) * max_pulsos
			"hibrido":
				coste_total = maxi(int(coste.get("inicial", 0)), 0) + maxi(int(coste.get("por_pulso", 0)), 0) * max_pulsos
			_:
				_estado.text = "El modelo de coste no es válido."
				return
		if coste_total <= 0:
			_estado.text = "Un Don publicado debe consumir Eterium."
			return
		var composicion_disponible: Array[Dictionary] = []
		for efecto in _system.obtener_catalogo().get("composicion", []):
			if efecto is Dictionary and str((efecto as Dictionary).get("don_id", "")) == _don_id:
				composicion_disponible.append(efecto)
		if _don_id.is_empty() or composicion_disponible.is_empty():
			_estado.text = "Añade y guarda al menos un efecto funcional antes de publicar el Don."
			return
		if not _system.validar_composicion_publicable(composicion_disponible, payload):
			_estado.text = "La composición contiene efectos sin comportamiento implementado en Godot."
			return
	_repository.admin_guardar_don(_don_id, payload)
	_estado.text = "Guardando definición en Supabase..."


func _al_operacion_completada(operacion: String, exito: bool, detalle: String) -> void:
	if not visible:
		return
	if not exito:
		_estado.text = "Error · " + detalle
		return
	_estado.text = detalle
	if operacion == "guardar_don":
		_don_id_pendiente = detalle
	elif operacion == "guardar_composicion":
		_composicion_modificada = false
		_refrescar_detalle()
	elif operacion in ["conceder", "retirar", "aprender"]:
		# El repositorio recarga el aprendizaje desde Supabase tras el RPC;
		# el estado actualizado vuelve a pintar los botones disponibles.
		_estado.text = detalle + " Actualizando estado del personaje..."
	elif operacion == "crear_categoria":
		_refrescar_lista()


func _al_auditoria_cargada(don_id: String, entradas: Array) -> void:
	if don_id != _don_id:
		return
	_auditoria.clear()
	for entrada in entradas:
		if entrada is Dictionary:
			_auditoria.append((entrada as Dictionary).duplicate(true))
	if visible:
		_refrescar_detalle()


func _al_catalogo_actualizado() -> void:
	if not visible:
		return
	if not _don_id_pendiente.is_empty():
		_don_id = _don_id_pendiente
		_don_id_pendiente = ""
	_refrescar_lista()
	_refrescar_detalle()


func _al_estado_actualizado() -> void:
	if visible:
		_refrescar_lista()
		if not _don_id.is_empty():
			_refrescar_detalle()


func _quitar_efecto(indice: int) -> void:
	if indice < 0 or indice >= _composicion.size():
		return
	_composicion.remove_at(indice)
	_composicion_modificada = true
	_refrescar_detalle()


func _obtener_don_actual() -> Dictionary:
	for don in _system.obtener_dones():
		if str(don.get("id", "")) == _don_id:
			return don
	return {}


func _crear_selector(opciones: Array, seleccionado: String) -> OptionButton:
	var selector := OptionButton.new()
	for opcion in opciones:
		selector.add_item(str(opcion[0]))
		selector.set_item_metadata(selector.item_count - 1, str(opcion[1]))
	_seleccionar_metadata(selector, seleccionado)
	return selector


func _seleccionar_metadata(selector: OptionButton, valor: String) -> void:
	for indice in range(selector.item_count):
		if str(selector.get_item_metadata(indice)) == valor:
			selector.select(indice)
			return
	if selector.item_count > 0:
		selector.select(0)


func _metadata_seleccionada(control: Variant) -> String:
	if not control is OptionButton:
		return ""
	var selector := control as OptionButton
	if selector.item_count == 0:
		return ""
	return str(selector.get_item_metadata(selector.selected))


func _agregar_linea(titulo: String, valor: String) -> LineEdit:
	var campo := _crear_line_edit(titulo, valor)
	_agregar_control(titulo, campo)
	return campo


func _agregar_texto(titulo: String, valor: String, filas: int) -> TextEdit:
	var campo := TextEdit.new()
	campo.text = valor
	campo.custom_minimum_size = Vector2(0, float(filas * 28))
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_agregar_control(titulo, campo)
	return campo


func _agregar_control(titulo: String, control: Control) -> void:
	_detalle.add_child(_crear_etiqueta(titulo))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_child(control)


func _crear_line_edit(placeholder: String, valor: String) -> LineEdit:
	var campo := LineEdit.new()
	campo.placeholder_text = placeholder
	campo.text = valor
	campo.custom_minimum_size = Vector2(0, 26)
	return campo


func _crear_boton(texto: String, callback: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0, 27)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.add_theme_font_size_override("font_size", 10)
	boton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	boton.pressed.connect(callback)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _crear_etiqueta(texto: String) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta.add_theme_font_size_override("font_size", 10)
	return etiqueta


func _json_texto(valor: Variant) -> String:
	return JSON.stringify(valor, "\t")
	

func _limpiar_detalle() -> void:
	for hijo in _detalle.get_children():
		hijo.queue_free()
