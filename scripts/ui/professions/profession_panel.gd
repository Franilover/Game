extends Control
class_name ProfessionPanel

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const BUNDLED_SNAPSHOT_PATH := "res://data/offline_profession_social_snapshot.json"
const USER_CACHE_PATH := "user://cache/profession_catalog.json"
const ICONOS_INSTITUCIONES := {
	"Consejo de Torres": preload("res://assets/art/kingdom/Torres/Edificios/Casa_del_Consejo.png"),
	"Guardia de Torres": preload("res://assets/art/kingdom/Torres/Edificios/Cuartel_de_la_Guardia.png"),
	"Centro de Expediciones": preload("res://assets/art/kingdom/Torres/Edificios/Centro de Expediciones.png"),
	"Casa de Comercio": preload("res://assets/art/kingdom/Torres/Edificios/Casa_de_Comercio.png"),
	"Herbolario de Torres": preload("res://assets/art/kingdom/Torres/Edificios/Herbolario.png"),
	"Casa de Estudio": preload("res://assets/art/kingdom/Torres/Edificios/Casa_de_Estudio_Oris.png"),
	"Archivo Real": preload("res://assets/art/kingdom/Torres/Edificios/Archivo_Real.png"),
	"Taller de Oficios": preload("res://assets/art/kingdom/Torres/Edificios/Forja.png"),
	"Casa de Cuidado": preload("res://assets/art/kingdom/Torres/Edificios/Corrales.png")
}

var _instituciones: Array[Dictionary] = []
var _cargos: Array[Dictionary] = []
var _rangos: Array[Dictionary] = []
var _instituciones_cargadas := false
var _cargos_cargados := false
var _rangos_cargados := false
var _request_instituciones := -1
var _request_cargos := -1
var _request_rangos := -1
var _cache_local_cargado := false
var _remoto_instituciones_cargado := false
var _remoto_cargos_cargado := false
var _remoto_rangos_cargado := false
var _catalogos_configurados_externamente := false
var _institucion_seleccionada := ""
var _contenedor_lista: VBoxContainer
var _contenedor_detalle: VBoxContainer
var _mensaje: Label
var _dialogo_abandonar: ConfirmationDialog
var _institucion_pendiente_abandono := ""


func _ready() -> void:
	_construir_interfaz()
	_cargar_catalogos_locales()
	if is_instance_valid(SupabaseClient) and not SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo):
		SupabaseClient.request_completed.connect(_al_respuesta_catalogo)
	_dialogo_abandonar = ConfirmationDialog.new()
	_dialogo_abandonar.title = "Abandonar profesión"
	_dialogo_abandonar.dialog_text = "¿Quieres abandonar esta afiliación?"
	_dialogo_abandonar.confirmed.connect(_confirmar_abandono)
	add_child(_dialogo_abandonar)
	_cargar_catalogos()
	actualizar()


func _exit_tree() -> void:
	if is_instance_valid(SupabaseClient) and SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo):
		SupabaseClient.request_completed.disconnect(_al_respuesta_catalogo)


func _construir_interfaz() -> void:
	for hijo in get_children():
		if hijo != _dialogo_abandonar:
			hijo.queue_free()
	var raiz := HBoxContainer.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_theme_constant_override("separation", 8)
	add_child(raiz)

	var panel_lista := PanelContainer.new()
	MENU_LAYOUT.aplicar_superficie(panel_lista, "button")
	panel_lista.custom_minimum_size = Vector2(190, 0)
	panel_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(panel_lista)

	var margen_lista: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		panel_lista,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"ProfessionListMargin"
	)
	var scroll_lista := ScrollContainer.new()
	scroll_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_lista.add_child(scroll_lista)
	_contenedor_lista = VBoxContainer.new()
	_contenedor_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenedor_lista.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	scroll_lista.add_child(_contenedor_lista)

	var panel_detalle := PanelContainer.new()
	MENU_LAYOUT.aplicar_superficie(panel_detalle, "button")
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(panel_detalle)

	var margen_detalle: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		panel_detalle,
		MENU_LAYOUT.MARGEN_PANEL_INTERNO,
		"ProfessionDetailMargin"
	)
	var scroll_detalle := ScrollContainer.new()
	scroll_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_detalle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_detalle.add_child(scroll_detalle)
	_contenedor_detalle = VBoxContainer.new()
	_contenedor_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenedor_detalle.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	scroll_detalle.add_child(_contenedor_detalle)

	_mensaje = Label.new()
	_mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensaje.add_theme_font_size_override("font_size", 10)
	_mensaje.add_theme_color_override("font_color", Color(0.78, 0.68, 0.52, 1))
	_contenedor_detalle.add_child(_mensaje)
	PIXEL_UI_THEME.apply(self, false)


func _cargar_catalogos_locales() -> bool:
	if _cache_local_cargado:
		return _instituciones_cargadas and _cargos_cargados and _rangos_cargados
	_cache_local_cargado = true
	var cache := _leer_snapshot_catalogo(USER_CACHE_PATH)
	var incluido := _leer_snapshot_catalogo(BUNDLED_SNAPSHOT_PATH)
	if cache.is_empty() and incluido.is_empty():
		return false
	var instituciones_variant: Variant = cache.get(
		"instituciones",
		incluido.get("instituciones", null)
	)
	var cargos_variant: Variant = cache.get("cargos", incluido.get("cargos", null))
	var rangos_variant: Variant = cache.get("rangos", incluido.get("rangos", null))
	if (
		not instituciones_variant is Array
		or not cargos_variant is Array
		or not rangos_variant is Array
	):
		return false
	_instituciones = _copiar_registros(instituciones_variant as Array)
	_cargos = _copiar_registros(cargos_variant as Array)
	_rangos = _copiar_registros(rangos_variant as Array)
	_instituciones_cargadas = true
	_cargos_cargados = true
	_rangos_cargados = true
	if _institucion_seleccionada.is_empty() and not _instituciones.is_empty():
		_institucion_seleccionada = str(_instituciones[0].get("id", ""))
	return true


func _leer_snapshot_catalogo(ruta: String) -> Dictionary:
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return {}
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null:
		return {}
	var texto := archivo.get_as_text()
	archivo.close()
	var datos: Variant = JSON.parse_string(texto)
	return datos as Dictionary if datos is Dictionary else {}


func _guardar_cache_catalogos() -> void:
	var directorio := ProjectSettings.globalize_path("user://cache")
	var error := DirAccess.make_dir_recursive_absolute(directorio)
	if error != OK and error != ERR_ALREADY_EXISTS:
		push_warning("ProfessionPanel: no se pudo crear el directorio de caché local.")
		return
	var archivo := FileAccess.open(USER_CACHE_PATH, FileAccess.WRITE)
	if archivo == null:
		push_warning("ProfessionPanel: no se pudo actualizar la caché local de profesiones.")
		return
	archivo.store_string(JSON.stringify({
		"actualizado_en": Time.get_datetime_string_from_system(true),
		"instituciones": _instituciones,
		"cargos": _cargos,
		"rangos": _rangos
	}))
	archivo.close()


func _cargar_catalogos() -> void:
	if not is_instance_valid(SupabaseClient) or not SupabaseClient.esta_autenticado():
		return
	if not _remoto_instituciones_cargado and _request_instituciones < 0:
		_request_instituciones = SupabaseClient.get_rest(
			"instituciones",
			"select=id,nombre,tipo,descripcion,funcion&reino=eq.Torres&order=nombre.asc"
		)
	if not _remoto_cargos_cargado and _request_cargos < 0:
		_request_cargos = SupabaseClient.get_rest(
			"institucion_cargos",
			"select=id,institucion_id,nombre,descripcion,beneficios,orden&activo=eq.true&order=orden.asc"
		)
	if not _remoto_rangos_cargado and _request_rangos < 0:
		_request_rangos = SupabaseClient.get_rest(
			"institucion_rangos",
			"select=id,institucion_id,nombre,descripcion,nivel,orden&activo=eq.true&order=nivel.asc"
		)


func _marcar_catalogo_remoto_cargado(tipo: String) -> void:
	match tipo:
		"instituciones":
			_remoto_instituciones_cargado = true
			_instituciones_cargadas = true
		"cargos":
			_remoto_cargos_cargado = true
			_cargos_cargados = true
		"rangos":
			_remoto_rangos_cargado = true
			_rangos_cargados = true


func _al_respuesta_catalogo(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	var tipo := ""
	if request_id == _request_instituciones:
		tipo = "instituciones"
		_request_instituciones = -1
	elif request_id == _request_cargos:
		tipo = "cargos"
		_request_cargos = -1
	elif request_id == _request_rangos:
		tipo = "rangos"
		_request_rangos = -1
	else:
		return
	if _catalogos_configurados_externamente:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		_marcar_catalogo_remoto_cargado(tipo)
		push_warning(
			"ProfessionPanel: no se pudo actualizar %s (HTTP %d); se conserva el catálogo local."
			% [tipo, codigo_http]
		)
		actualizar()
		return
	var datos: Variant = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not datos is Array:
		_marcar_catalogo_remoto_cargado(tipo)
		push_warning(
			"ProfessionPanel: respuesta inválida al actualizar %s; se conserva el catálogo local."
			% tipo
		)
		actualizar()
		return
	var registros: Array[Dictionary] = []
	for fila in datos as Array:
		if fila is Dictionary:
			registros.append((fila as Dictionary).duplicate(true))
	match tipo:
		"instituciones":
			_instituciones = registros
			_instituciones_cargadas = true
		"cargos":
			_cargos = registros
			_cargos_cargados = true
		"rangos":
			_rangos = registros
			_rangos_cargados = true
	_marcar_catalogo_remoto_cargado(tipo)
	_guardar_cache_catalogos()
	actualizar()


func configurar_catalogos(
	instituciones: Array,
	cargos: Array,
	rangos: Array
) -> void:
	# Una configuración explícita tiene prioridad sobre respuestas HTTP que
	# hayan quedado en vuelo desde _ready().
	_catalogos_configurados_externamente = true
	_instituciones = _copiar_registros(instituciones)
	_cargos = _copiar_registros(cargos)
	_rangos = _copiar_registros(rangos)
	_instituciones_cargadas = true
	_cargos_cargados = true
	_rangos_cargados = true
	if _institucion_seleccionada.is_empty() and not _instituciones.is_empty():
		_institucion_seleccionada = str(_instituciones[0].get("id", ""))
	actualizar()


func _copiar_registros(origen: Array) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for fila in origen:
		if fila is Dictionary:
			resultado.append((fila as Dictionary).duplicate(true))
	return resultado


func actualizar() -> void:
	if not is_instance_valid(_contenedor_lista) or not is_instance_valid(_contenedor_detalle):
		return
	if not (_instituciones_cargadas and _cargos_cargados and _rangos_cargados):
		_cargar_catalogos()
	_reconstruir_lista()
	if _instituciones.is_empty():
		var esperando := _request_instituciones >= 0 or _request_cargos >= 0 or _request_rangos >= 0
		var texto_estado := "Cargando profesiones…" if esperando else (
			"Conéctate para consultar las profesiones." if is_instance_valid(SupabaseClient) and not SupabaseClient.esta_autenticado() else "No hay instituciones publicadas."
		)
		_mostrar_estado(texto_estado)
		return
	if _institucion_seleccionada.is_empty() or _buscar_institucion(_institucion_seleccionada).is_empty():
		_institucion_seleccionada = str(_instituciones[0].get("id", ""))
	_construir_detalle()


func _reconstruir_lista() -> void:
	for hijo in _contenedor_lista.get_children():
		hijo.queue_free()
	var afiliaciones: Array[Dictionary] = []
	if is_instance_valid(GameState.player_state):
		afiliaciones = GameState.player_state.obtener_afiliaciones()
	for institucion in _instituciones:
		var id := str(institucion.get("id", ""))
		var afiliacion := _buscar_afiliacion(id, afiliaciones)
		var estado := str(afiliacion.get("estado", ""))
		var estado_corto := "Principal" if bool(afiliacion.get("es_principal", false)) else (
			"Miembro" if estado == "miembro" else "En revisión" if estado == "postulacion" else "Disponible"
		)
		var boton := Button.new()
		boton.text = str(institucion.get("nombre", "Institución")) + "\n" + estado_corto
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.custom_minimum_size = Vector2(0, 58)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.toggle_mode = true
		boton.button_pressed = id == _institucion_seleccionada
		boton.add_theme_font_size_override("font_size", 10)
		var icono: Texture2D = ICONOS_INSTITUCIONES.get(str(institucion.get("nombre", "")))
		if icono != null:
			boton.icon = icono
			boton.expand_icon = true
		boton.pressed.connect(_seleccionar_institucion.bind(id))
		PIXEL_UI_THEME.apply(boton, false)
		_contenedor_lista.add_child(boton)


func _seleccionar_institucion(institucion_id: String) -> void:
	_institucion_seleccionada = institucion_id
	_reconstruir_lista()
	_construir_detalle()


func _construir_detalle() -> void:
	for hijo in _contenedor_detalle.get_children():
		hijo.queue_free()
	var institucion := _buscar_institucion(_institucion_seleccionada)
	if institucion.is_empty():
		_mostrar_estado("Selecciona una profesión.")
		return
	var afiliaciones: Array[Dictionary] = []
	if is_instance_valid(GameState.player_state):
		afiliaciones = GameState.player_state.obtener_afiliaciones()
	var afiliacion := _buscar_afiliacion(_institucion_seleccionada, afiliaciones)
	var nombre := str(institucion.get("nombre", "Institución"))
	var icono: Texture2D = ICONOS_INSTITUCIONES.get(nombre)
	if icono != null:
		var imagen := TextureRect.new()
		imagen.texture = icono
		imagen.custom_minimum_size = Vector2(88, 72)
		imagen.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_contenedor_detalle.add_child(imagen)
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7, 1))
	_contenedor_detalle.add_child(titulo)
	var descripcion := str(institucion.get("descripcion", institucion.get("funcion", ""))).strip_edges()
	if not descripcion.is_empty():
		_contenedor_detalle.add_child(_crear_texto(descripcion, 11))
	if not afiliacion.is_empty():
		_construir_resumen_afiliacion(afiliacion)
	else:
		_construir_opciones_cargos(institucion)
	if not _instituciones_cargadas or not _cargos_cargados or not _rangos_cargados:
		_contenedor_detalle.add_child(_crear_texto("Actualizando catálogo…", 9))


func _construir_resumen_afiliacion(afiliacion: Dictionary) -> void:
	var cargo := _buscar_cargo(str(afiliacion.get("rol_id", "")))
	var rango := _buscar_rango(str(afiliacion.get("rango_id", "")))
	var estado := str(afiliacion.get("estado", "postulacion"))
	var principal := bool(afiliacion.get("es_principal", false))
	var estado_label := Label.new()
	estado_label.text = "Principal" if principal else (
		"Miembro" if estado == "miembro" else "Postulación en revisión" if estado == "postulacion" else "Suspendida"
	)
	estado_label.add_theme_font_size_override("font_size", 12)
	_contenedor_detalle.add_child(estado_label)
	var cargo_nombre := str(cargo.get("nombre", afiliacion.get("rol_nombre", "Cargo")))
	_contenedor_detalle.add_child(_crear_texto(cargo_nombre, 13))
	var cargo_descripcion := str(cargo.get("descripcion", "")).strip_edges()
	if not cargo_descripcion.is_empty():
		_contenedor_detalle.add_child(_crear_texto(cargo_descripcion, 10))
	var rango_nombre := str(rango.get("nombre", afiliacion.get("rango_nombre", ""))).strip_edges()
	if rango_nombre.is_empty():
		rango_nombre = "Sin rango asignado"
	_contenedor_detalle.add_child(_crear_texto("Rango · " + rango_nombre, 10))
	_contenedor_detalle.add_child(_crear_texto("Progreso · %d" % maxi(int(afiliacion.get("progreso", 0)), 0), 10))
	_construir_beneficios(cargo)
	if estado == "miembro":
		var acciones := HBoxContainer.new()
		acciones.add_theme_constant_override("separation", 6)
		_contenedor_detalle.add_child(acciones)
		if not principal:
			var principal_boton := Button.new()
			principal_boton.text = "Hacer principal"
			principal_boton.pressed.connect(_establecer_principal.bind(str(afiliacion.get("institucion_id", ""))))
			PIXEL_UI_THEME.apply(principal_boton, false)
			acciones.add_child(principal_boton)
		var abandonar := Button.new()
		abandonar.text = "Abandonar"
		abandonar.pressed.connect(_solicitar_abandono.bind(str(afiliacion.get("institucion_id", ""))))
		PIXEL_UI_THEME.apply(abandonar, false)
		acciones.add_child(abandonar)
	elif estado == "postulacion":
		var retirar := Button.new()
		retirar.text = "Retirar"
		retirar.pressed.connect(_abandonar.bind(str(afiliacion.get("institucion_id", ""))))
		PIXEL_UI_THEME.apply(retirar, false)
		_contenedor_detalle.add_child(retirar)


func _construir_opciones_cargos(institucion: Dictionary) -> void:
	if not _instituciones_cargadas or not _cargos_cargados:
		_contenedor_detalle.add_child(_crear_texto("Cargando cargos…", 10))
		return
	var institucion_id := str(institucion.get("id", ""))
	var encontrados := 0
	for cargo in _cargos:
		if str(cargo.get("institucion_id", "")) != institucion_id:
			continue
		encontrados += 1
		var cargo_panel := PanelContainer.new()
		cargo_panel.name = "ProfessionRoleCard"
		MENU_LAYOUT.aplicar_superficie(cargo_panel, "button")
		_contenedor_detalle.add_child(cargo_panel)
		var margen_cargo: MarginContainer = MENU_LAYOUT.crear_margen_interior(
			cargo_panel,
			MENU_LAYOUT.MARGEN_PANEL_INTERNO,
			"ProfessionRoleMargin"
		)
		var columna := VBoxContainer.new()
		columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
		margen_cargo.add_child(columna)
		columna.add_child(_crear_texto(str(cargo.get("nombre", "Cargo")), 13))
		var descripcion := str(cargo.get("descripcion", "")).strip_edges()
		if not descripcion.is_empty():
			columna.add_child(_crear_texto(descripcion, 10))
		_construir_beneficios(cargo, columna)
		var postular := Button.new()
		postular.text = "Postular"
		postular.custom_minimum_size = Vector2(0, 30)
		postular.pressed.connect(_postular.bind(institucion, cargo))
		PIXEL_UI_THEME.apply(postular, false)
		columna.add_child(postular)
	if encontrados == 0:
		_contenedor_detalle.add_child(_crear_texto("Sin cargos publicados.", 10))


func _construir_beneficios(cargo: Dictionary, destino: VBoxContainer = null) -> void:
	var contenedor := destino if is_instance_valid(destino) else _contenedor_detalle
	var beneficios_variant: Variant = cargo.get("beneficios", [])
	var beneficios: Array = beneficios_variant as Array if beneficios_variant is Array else []
	contenedor.add_child(_crear_texto("Beneficios", 11))
	if beneficios.is_empty():
		contenedor.add_child(_crear_texto("Sin beneficios definidos.", 9))
		return
	for beneficio in beneficios:
		if beneficio is Dictionary:
			var nombre := str((beneficio as Dictionary).get("nombre", "")).strip_edges()
			var detalle := str((beneficio as Dictionary).get("descripcion", "")).strip_edges()
			var linea := nombre
			if not detalle.is_empty():
				linea += " · " + detalle if not linea.is_empty() else detalle
			if not linea.is_empty():
				contenedor.add_child(_crear_texto("• " + linea, 10))
		elif not str(beneficio).strip_edges().is_empty():
			contenedor.add_child(_crear_texto("• " + str(beneficio).strip_edges(), 10))


func _postular(institucion: Dictionary, cargo: Dictionary) -> void:
	if not is_instance_valid(GameState.player_state):
		return
	var institucion_id := str(institucion.get("id", ""))
	if not GameState.player_state.registrar_postulacion(
		institucion_id,
		str(cargo.get("id", "")),
		Time.get_datetime_string_from_system(true),
		str(institucion.get("nombre", "")),
		str(cargo.get("nombre", ""))
	):
		return
	GameState.guardar_progreso_actual("postulación a profesión")
	actualizar()


func _establecer_principal(institucion_id: String) -> void:
	if GameState.player_state.establecer_afiliacion_principal(institucion_id):
		GameState.guardar_progreso_actual("cambio de profesión principal")
		actualizar()


func _solicitar_abandono(institucion_id: String) -> void:
	_institucion_pendiente_abandono = institucion_id
	_dialogo_abandonar.popup_centered()


func _confirmar_abandono() -> void:
	_abandonar(_institucion_pendiente_abandono)
	_institucion_pendiente_abandono = ""


func _abandonar(institucion_id: String) -> void:
	if GameState.player_state.abandonar_afiliacion(institucion_id):
		GameState.guardar_progreso_actual("abandono de profesión")
		actualizar()


func _buscar_institucion(id: String) -> Dictionary:
	for institucion in _instituciones:
		if str(institucion.get("id", "")) == id:
			return institucion
	return {}


func _buscar_afiliacion(id: String, afiliaciones: Array[Dictionary]) -> Dictionary:
	for afiliacion in afiliaciones:
		if str(afiliacion.get("institucion_id", "")) == id:
			return afiliacion
	return {}


func _buscar_cargo(id: String) -> Dictionary:
	for cargo in _cargos:
		if str(cargo.get("id", "")) == id:
			return cargo
	return {}


func _buscar_rango(id: String) -> Dictionary:
	for rango in _rangos:
		if str(rango.get("id", "")) == id:
			return rango
	return {}


func _crear_texto(contenido: String, tamano: int = 10) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = contenido
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", Color(0.86, 0.8, 0.68, 1))
	return etiqueta


func _mostrar_estado(texto: String) -> void:
	for hijo in _contenedor_detalle.get_children():
		hijo.queue_free()
	_mensaje = Label.new()
	_mensaje.text = texto
	_mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mensaje.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mensaje.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contenedor_detalle.add_child(_mensaje)
