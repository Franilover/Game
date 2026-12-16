extends CanvasLayer
class_name BuildingServiceUI

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const BARRACKS_TRAINING_SCRIPT = preload("res://scripts/gameplay/barracks_training_session.gd")
const BARRACKS_PARKOUR_SESSION_SCRIPT = preload("res://scripts/gameplay/barracks_parkour_session.gd")
const ENCYCLOPEDIA_UI_SCRIPT = preload("res://scripts/ui/garumis/encyclopedia.gd")
const CRAFTING_PANEL_SCENE: PackedScene = preload("res://scenes/ui/crafting/crafting_panel.tscn")

const RIESGO_SPRITES: Dictionary = {
	"Aoris": "res://assets/art/creatures/Aoris.png",
	"Cambiaformas": "res://assets/art/creatures/Cambiaformas.png",
	"Demonio": "res://assets/art/creatures/Demonio.png",
	"Dramarias": "res://assets/art/creatures/Dramarias.png",
	"Errante": "res://assets/art/creatures/Errante.png",
	"Espiritu Estelar": "res://assets/art/creatures/Espiritu Estelar.png",
	"Feerin": "res://assets/art/creatures/Feerin.png",
	"Feerin florales": "res://assets/art/creatures/Feerin florales.png",
	"Flaxis": "res://assets/art/creatures/Flaxis/Flaxis.png",
	"Grifos": "res://assets/art/creatures/Grifos.png",
	"Hibridos": "res://assets/art/creatures/Hibridos.png",
	"Humano": "res://assets/art/creatures/Humano.png",
	"Lesfleeng": "res://assets/art/creatures/Lesfleeng.png",
	"Lignianos": "res://assets/art/creatures/Lignianos.png",
	"Necromanser": "res://assets/art/creatures/Necromancer.png",
	"Quimera": "res://assets/art/creatures/Quimera.png",
	"Rancrodeen": "res://assets/art/creatures/Rancrodeen.png",
	"Seiloris": "res://assets/art/creatures/Seiloris.png",
	"Sirena": "res://assets/art/creatures/Sirena.png",
	"Vampiro": "res://assets/art/creatures/Vampiro.png",
	"Waarin": "res://assets/art/creatures/Waarin.png",
	"Zlish": "res://assets/art/creatures/Zlish.png"
}

const PRECIO_REPARACION_BRUNA := 15
const PRECIO_LICENCIA_ESPADA := 50
const PRECIO_ESPADA_MADERA := 30
const PRECIO_ESPADA_PIEDRA := 60
const PRECIO_CLINICA_BASICA := 12
const PRECIO_CLINICA_COMPLETA := 25

const CATALOGO_CARPINTERIA: Array[Dictionary] = [
	{"id":"silla", "nombre":"Silla", "madera":2, "precio":8},
	{"id":"mesa", "nombre":"Mesa", "madera":3, "precio":12},
	{"id":"cofre", "nombre":"Cofre", "madera":4, "precio":18},
	{"id":"armario", "nombre":"Armario", "madera":6, "precio":25}
]

var _tipo := ""
var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _panel: PanelContainer
var _fondo: ColorRect
var _contenido: VBoxContainer
var _barra_superior: HBoxContainer
var _tipo_anterior_afiliaciones := ""
var _saldo_superior: Label
var _titulo_horno_superior: Label
var _tab_reparacion_forja: Button
var _tab_fabricacion_forja: Button
var _seccion_forja := "fabricacion"
var _estado: Label
var _jugador: Node
var _jugador_fisica_previa := true
var _jugador_input_previo := true
var _jugador_unhandled_previo := true
var _herramienta_seleccionada := -1
var _arma_seleccionada := ""
var _mueble_seleccionado := "silla"
var _receta_seleccionada := ""
var _bancal_seleccionado := "BancalOeste"
var _seccion_biblioteca := "criaturas"
var _seccion_clinica := "basico"
var _seleccion_equipo_expedicion: Dictionary = {}
var _request_id_riesgo_catalogo: int = -1
var _registros_riesgo: Array[Dictionary] = []
var _lista_riesgo: GridContainer
var _detalle_riesgo: VBoxContainer
var _filtro_riesgo := ""
var _criatura_riesgo_seleccionada := ""
var _catalogo_instituciones: Array[Dictionary] = []
var _catalogo_cargos: Array[Dictionary] = []
var _request_id_afiliaciones_instituciones := -1
var _request_id_afiliaciones_cargos := -1
var _afiliaciones_instituciones_cargadas := false
var _afiliaciones_cargos_cargados := false
signal solicitar_destino_viaje(destino_id: String)
signal solicitar_expedicion_saltus
signal solicitar_expedicion_abismo
signal solicitar_exploracion_3d


func configurar(tipo: String, inventario: InventoryController, world_items: GarliaWorldItems, jugador: Node = null) -> void:
	# El identificador de entrada y el identificador de interfaz no siempre
	# coinciden. Mantener una única clave canónica para el servicio del Consejo.
	_tipo = "consejo" if tipo.strip_edges().to_lower() == "sala_consejo" else tipo.strip_edges().to_lower()
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador
	if is_instance_valid(_jugador):
		_jugador_fisica_previa = _jugador.is_physics_processing()
		_jugador_input_previo = _jugador.is_processing_input()
		_jugador_unhandled_previo = _jugador.is_processing_unhandled_input()
		_jugador.set_physics_process(false)
		_jugador.set_process_input(false)
		_jugador.set_process_unhandled_input(false)
	call_deferred("_actualizar")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")
	_crear_interfaz()
	MENU_MOTION.mostrar(_panel, _fondo)


func _crear_interfaz() -> void:
	_fondo = ColorRect.new()
	_fondo.color = Color(0.025, 0.02, 0.015, 0.78)
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fondo.add_child(centro)

	_panel = PanelContainer.new()
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(
		minf(900.0, maxf(320.0, viewport_size.x - 48.0)),
		minf(680.0, maxf(300.0, viewport_size.y - 48.0))
	)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	centro.add_child(_panel)
	_panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(_panel, false)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 14)
	margen.add_theme_constant_override("margin_top", 12)
	margen.add_theme_constant_override("margin_right", 14)
	margen.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margen)

	# MarginContainer admite un único hijo. La columna organiza la barra
	# superior y el área desplazable sin solaparlas.
	var columna_principal := VBoxContainer.new()
	columna_principal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna_principal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna_principal.add_theme_constant_override("separation", 8)
	margen.add_child(columna_principal)

	_barra_superior = HBoxContainer.new()
	_barra_superior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra_superior.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_barra_superior.alignment = BoxContainer.ALIGNMENT_BEGIN
	columna_principal.add_child(_barra_superior)

	_tab_reparacion_forja = Button.new()
	_tab_reparacion_forja.text = "Reparación"
	_tab_reparacion_forja.custom_minimum_size = Vector2(0, 32)
	_tab_reparacion_forja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_reparacion_forja.visible = false
	_tab_reparacion_forja.toggle_mode = true
	_tab_reparacion_forja.pressed.connect(_seleccionar_seccion_forja.bind("reparacion"))
	_barra_superior.add_child(_tab_reparacion_forja)
	PIXEL_UI_THEME.apply(_tab_reparacion_forja, false)

	_tab_fabricacion_forja = Button.new()
	_tab_fabricacion_forja.text = "Fabricación"
	_tab_fabricacion_forja.custom_minimum_size = Vector2(0, 32)
	_tab_fabricacion_forja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_fabricacion_forja.visible = false
	_tab_fabricacion_forja.toggle_mode = true
	_tab_fabricacion_forja.pressed.connect(_seleccionar_seccion_forja.bind("fabricacion"))
	_barra_superior.add_child(_tab_fabricacion_forja)
	PIXEL_UI_THEME.apply(_tab_fabricacion_forja, false)

	var saldo_panel := PanelContainer.new()
	var fondo_saldo := PIXEL_UI_THEME.button_surface_style()
	if fondo_saldo != null:
		saldo_panel.add_theme_stylebox_override("panel", fondo_saldo)
	var saldo_margen := MarginContainer.new()
	saldo_margen.add_theme_constant_override("margin_left", 8)
	saldo_margen.add_theme_constant_override("margin_top", 4)
	saldo_margen.add_theme_constant_override("margin_right", 8)
	saldo_margen.add_theme_constant_override("margin_bottom", 4)
	saldo_panel.add_child(saldo_margen)
	_saldo_superior = Label.new()
	_saldo_superior.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	saldo_margen.add_child(_saldo_superior)
	_barra_superior.add_child(saldo_panel)

	var cerrar_superior := Button.new()
	cerrar_superior.text = "×"
	cerrar_superior.custom_minimum_size = Vector2(32, 32)
	cerrar_superior.pressed.connect(cerrar_interfaz)
	_barra_superior.add_child(cerrar_superior)
	PIXEL_UI_THEME.apply(cerrar_superior, false)

	var scroll_contenido := ScrollContainer.new()
	var alto_viewport: float = get_viewport().get_visible_rect().size.y
	scroll_contenido.custom_minimum_size = Vector2.ZERO
	scroll_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_contenido.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_contenido.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	columna_principal.add_child(scroll_contenido)

	_contenido = VBoxContainer.new()
	_contenido.add_theme_constant_override("separation", 7)
	_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_contenido.add_child(_contenido)


func _actualizar() -> void:
	if not is_instance_valid(_contenido):
		return
	for hijo in _contenido.get_children():
		hijo.queue_free()
	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if _tipo not in ["forja", "horno", "panaderia", "carpinteria", "vivero", "herbolario_elaboracion", "herbolario_procesamiento", "herbolario", "centro_expediciones"]:
		var titulo := Label.new()
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.add_theme_font_size_override("font_size", 18)
		match _tipo:
			"cuartel": titulo.text = "CUARTEL DE LA GUARDIA"
			"consejo": titulo.text = "SALA DEL CONSEJO"
			"afiliaciones": titulo.text = "AFILIACIONES"
			"cuartel_licencia": titulo.text = "LICENCIAS"
			"cuartel_armas": titulo.text = "ARSENAL"
			"cuartel_entrenamiento": titulo.text = "ENTRENAMIENTO"
			"carpinteria": titulo.text = "CARPINTERÍA"
			"vivero": titulo.text = "VIVERO"
			"herbolario_elaboracion": titulo.text = "ELABORACIÓN BOTÁNICA"
			"herbolario_procesamiento": titulo.text = "PROCESAMIENTO BOTÁNICO"
			"herbolario": titulo.text = "HERBOLARIO"
			"biblioteca": titulo.text = "BIBLIOTECA"
			"taberna": titulo.text = "TABERNA"
			"escuela": titulo.text = "ESCUELA DE OFICIOS"
			"clinica": titulo.text = "CLÍNICA"
			_: titulo.text = "EDIFICIO"
		_contenido.add_child(titulo)

	if _tipo == "horno":
		if not is_instance_valid(_titulo_horno_superior):
			_titulo_horno_superior = Label.new()
			_titulo_horno_superior.text = "HORNO"
			_titulo_horno_superior.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_titulo_horno_superior.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_titulo_horno_superior.add_theme_font_size_override("font_size", 18)
			_titulo_horno_superior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_barra_superior.add_child(_titulo_horno_superior)
			_barra_superior.move_child(_titulo_horno_superior, 0)
		_titulo_horno_superior.visible = true
	elif is_instance_valid(_titulo_horno_superior):
		_titulo_horno_superior.visible = false
	_saldo_superior.visible = _tipo not in ["vivero", "consejo", "afiliaciones"]
	_tab_reparacion_forja.visible = _tipo == "forja"
	_tab_fabricacion_forja.visible = _tipo == "forja"
	_saldo_superior.text = "%d" % GameState.obtener_dinero()

	match _tipo:
		"cuartel": _construir_menu_cuartel()
		"consejo": _construir_registro_riesgo()
		"afiliaciones": _construir_afiliaciones()
		"forja": _construir_forja()
		"horno": _construir_horno()
		"panaderia": _construir_panaderia()
		"carpinteria": _construir_carpinteria()
		"cuartel_licencia": _construir_cuartel_licencia()
		"cuartel_armas": _construir_cuartel_armas()
		"cuartel_entrenamiento": _construir_cuartel_entrenamiento()
		"vivero": _construir_vivero()
		"herbolario_elaboracion": _construir_elaboracion_herbolario()
		"herbolario_procesamiento": _construir_procesamiento_herbolario()
		"herbolario": _construir_elaboracion_herbolario()
		"biblioteca": _construir_biblioteca()
		"centro_expediciones": _construir_centro_expediciones()
		"taberna": _construir_taberna()
		"escuela": _construir_escuela()
		"clinica": _construir_clinica()

	_contenido.add_child(_estado)
	# Los textos informativos conservan contraste aunque el tema global cambie.
	for nodo in _contenido.find_children("*", "Label", true, false):
		var etiqueta := nodo as Label
		etiqueta.add_theme_color_override("font_color", Color("#FFF3D6"))
		etiqueta.add_theme_color_override("font_outline_color", Color("#302014"))
		etiqueta.add_theme_constant_override("outline_size", 2)
	call_deferred("_ajustar_menu_al_viewport")


func _abrir_afiliaciones() -> void:
	if _tipo == "afiliaciones":
		return
	_tipo_anterior_afiliaciones = _tipo
	_tipo = "afiliaciones"
	_cargar_catalogo_afiliaciones()
	_actualizar()


func _cargar_catalogo_afiliaciones() -> void:
	if not SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_afiliaciones):
		SupabaseClient.request_completed.connect(_al_respuesta_catalogo_afiliaciones)
	if not _afiliaciones_instituciones_cargadas and _request_id_afiliaciones_instituciones < 0:
		_request_id_afiliaciones_instituciones = SupabaseClient.get_rest(
			"instituciones",
			"select=id,nombre,tipo,descripcion,funcion&reino=eq.Torres&order=nombre.asc"
		)
	if not _afiliaciones_cargos_cargados and _request_id_afiliaciones_cargos < 0:
		_request_id_afiliaciones_cargos = SupabaseClient.get_rest(
			"institucion_cargos",
			"select=id,institucion_id,nombre,descripcion,orden&activo=eq.true&order=orden.asc"
		)


func _al_respuesta_catalogo_afiliaciones(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	var es_instituciones := request_id == _request_id_afiliaciones_instituciones
	var es_cargos := request_id == _request_id_afiliaciones_cargos
	if not es_instituciones and not es_cargos:
		return
	if es_instituciones:
		_request_id_afiliaciones_instituciones = -1
	else:
		_request_id_afiliaciones_cargos = -1
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		push_warning("BuildingServiceUI: no se pudo cargar el catálogo de afiliaciones (HTTP %d)." % codigo_http)
		return
	var datos: Variant = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not datos is Array:
		push_warning("BuildingServiceUI: respuesta inválida del catálogo de afiliaciones.")
		return
	var registros: Array[Dictionary] = []
	for fila_variant in datos as Array:
		if fila_variant is Dictionary:
			registros.append((fila_variant as Dictionary).duplicate(true))
	if es_instituciones:
		_catalogo_instituciones = registros
		_afiliaciones_instituciones_cargadas = true
	else:
		_catalogo_cargos = registros
		_afiliaciones_cargos_cargados = true
	if _tipo == "afiliaciones":
		_actualizar()


func _institucion_del_edificio_actual() -> Dictionary:
	var nombre_buscado := ""
	match _tipo_anterior_afiliaciones:
		"consejo": nombre_buscado = "Consejo de Torres"
		"cuartel": nombre_buscado = "Guardia de Torres"
		"centro_expediciones": nombre_buscado = "Centro de Expediciones"
		"casa_comercio": nombre_buscado = "Casa de Comercio"
		"herbolario", "vivero": nombre_buscado = "Herbolario de Torres"
		_: return {}
	for institucion in _catalogo_instituciones:
		if str(institucion.get("nombre", "")) == nombre_buscado:
			return institucion.duplicate(true)
	return {}


func _postular_a_cargo(institucion: Dictionary, cargo: Dictionary) -> void:
	var institucion_id := str(institucion.get("id", ""))
	var cargo_id := str(cargo.get("id", ""))
	if not GameState.player_state.registrar_postulacion(
		institucion_id,
		cargo_id,
		Time.get_datetime_string_from_system(true),
		str(institucion.get("nombre", "")),
		str(cargo.get("nombre", ""))
	):
		return
	GameState.guardar_progreso_actual("postulación a institución")
	_actualizar()


func _construir_opciones_postulacion() -> void:
	var institucion := _institucion_del_edificio_actual()
	if institucion.is_empty():
		return
	var institucion_id := str(institucion.get("id", ""))
	if GameState.player_state.obtener_afiliacion(institucion_id).size() > 0:
		return
	var titulo := Label.new()
	titulo.text = str(institucion.get("nombre", "Institución"))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	_contenido.add_child(titulo)
	if not _afiliaciones_instituciones_cargadas or not _afiliaciones_cargos_cargados:
		var cargando := Label.new()
		cargando.text = "Cargando cargos…"
		cargando.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_contenido.add_child(cargando)
		return
	var cargos_disponibles: Array[Dictionary] = []
	for cargo in _catalogo_cargos:
		if str(cargo.get("institucion_id", "")) == institucion_id:
			cargos_disponibles.append(cargo)
	if cargos_disponibles.is_empty():
		var vacio := Label.new()
		vacio.text = "No hay cargos disponibles."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_contenido.add_child(vacio)
		return
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 8)
	rejilla.add_theme_constant_override("v_separation", 8)
	_contenido.add_child(rejilla)
	for cargo in cargos_disponibles:
		var boton := Button.new()
		boton.text = str(cargo.get("nombre", "Postular"))
		boton.custom_minimum_size = Vector2(0, 56)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_postular_a_cargo.bind(institucion, cargo))
		rejilla.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)


func _construir_afiliaciones() -> void:
	var afiliaciones: Array[Dictionary] = GameState.player_state.obtener_afiliaciones()
	if afiliaciones.is_empty():
		var vacio := Label.new()
		vacio.text = "Aún no tienes afiliaciones."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_contenido.add_child(vacio)
	else:
		var rejilla := GridContainer.new()
		rejilla.columns = 2
		rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rejilla.add_theme_constant_override("h_separation", 8)
		rejilla.add_theme_constant_override("v_separation", 8)
		_contenido.add_child(rejilla)
		for afiliacion in afiliaciones:
			var tarjeta := PanelContainer.new()
			tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tarjeta.set_meta("ui_background_role", "floating")
			PIXEL_UI_THEME.apply(tarjeta, false)
			var superficie := PIXEL_UI_THEME.floating_surface_style()
			if superficie != null:
				tarjeta.add_theme_stylebox_override("panel", superficie)
			rejilla.add_child(tarjeta)
			var columna := VBoxContainer.new()
			columna.add_theme_constant_override("separation", 5)
			tarjeta.add_child(columna)
			var nombre := Label.new()
			nombre.text = str(afiliacion.get("institucion_nombre", afiliacion.get("institucion_id", "Institución")))
			nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nombre.add_theme_font_size_override("font_size", 14)
			columna.add_child(nombre)
			var funcion := str(afiliacion.get("rol_nombre", afiliacion.get("rol_id", "Sin función asignada")))
			var rango := str(afiliacion.get("rango_nombre", afiliacion.get("rango_id", "")))
			var estado := str(afiliacion.get("estado", "postulacion"))
			var detalle := Label.new()
			detalle.text = funcion
			if not rango.is_empty():
				detalle.text += " · " + rango
			detalle.text += "\n" + ("Miembro" if estado == "miembro" else "Postulación en revisión" if estado == "postulacion" else "Suspendida")
			detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			columna.add_child(detalle)
			var progreso := Label.new()
			progreso.text = "Progreso · %d" % maxi(int(afiliacion.get("progreso", 0)), 0)
			progreso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			columna.add_child(progreso)
			if estado == "miembro" and not bool(afiliacion.get("es_principal", false)):
				var principal := Button.new()
				principal.text = "Establecer como principal"
				principal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				principal.pressed.connect(_establecer_afiliacion_principal.bind(str(afiliacion.get("institucion_id", ""))))
				columna.add_child(principal)
				PIXEL_UI_THEME.apply(principal, false)
			elif bool(afiliacion.get("es_principal", false)):
				var principal_actual := Label.new()
				principal_actual.text = "Principal"
				principal_actual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				columna.add_child(principal_actual)
			var abandonar := Button.new()
			abandonar.text = "Retirar afiliación"
			abandonar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			abandonar.pressed.connect(_abandonar_afiliacion.bind(str(afiliacion.get("institucion_id", ""))))
			columna.add_child(abandonar)
			PIXEL_UI_THEME.apply(abandonar, false)

	_construir_opciones_postulacion()

	var volver := Button.new()
	volver.text = "Volver"
	volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volver.pressed.connect(_volver_de_afiliaciones)
	_contenido.add_child(volver)
	PIXEL_UI_THEME.apply(volver, false)


func _establecer_afiliacion_principal(institucion_id: String) -> void:
	if GameState.player_state.establecer_afiliacion_principal(institucion_id):
		GameState.guardar_progreso_actual("cambio de afiliación principal")
		_actualizar()


func _abandonar_afiliacion(institucion_id: String) -> void:
	if GameState.player_state.abandonar_afiliacion(institucion_id):
		GameState.guardar_progreso_actual("actualización de afiliación")
		_actualizar()


func _volver_de_afiliaciones() -> void:
	_tipo = _tipo_anterior_afiliaciones if not _tipo_anterior_afiliaciones.is_empty() else "cuartel"
	_tipo_anterior_afiliaciones = ""
	_actualizar()


func _ajustar_menu_al_viewport() -> void:
	if is_instance_valid(_panel) and _panel.is_inside_tree():
		MENU_LAYOUT.vigilar_panel_centrado(_panel)


func _aplicar_fondo_seccion_boton(panel: PanelContainer) -> void:
	if not is_instance_valid(panel):
		return
	PIXEL_UI_THEME.apply(panel, false)
	var superficie := PIXEL_UI_THEME.floating_surface_style()
	if superficie != null:
		panel.add_theme_stylebox_override("panel", superficie)


func _construir_horno() -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		_agregar_texto("No se pudo acceder al inventario.")
		return
	var panel := CRAFTING_PANEL_SCENE.instantiate() as CraftingUI
	if panel == null:
		push_error("Horno: no se pudo crear el panel de procesamiento.")
		return
	panel.custom_minimum_size = Vector2(0, 360)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contenido.add_child(panel)
	panel.configurar(_inventario, _world_items, "horno")


func _construir_forja() -> void:
	_tab_reparacion_forja.visible = true
	_tab_fabricacion_forja.visible = true
	_tab_reparacion_forja.button_pressed = _seccion_forja == "reparacion"
	_tab_fabricacion_forja.button_pressed = _seccion_forja == "fabricacion"
	if _seccion_forja == "reparacion":
		_construir_reparacion_forja()
	else:
		_agregar_fabricacion_forja()


func _seleccionar_seccion_forja(seccion: String) -> void:
	if seccion not in ["reparacion", "fabricacion"] or _seccion_forja == seccion:
		return
	_seccion_forja = seccion
	_actualizar()


func _construir_reparacion_forja() -> void:
	if not is_instance_valid(_inventario):
		return

	var indices: Array[int] = []
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		if _es_herramienta_reparable(objeto) and _puede_reparar(indice):
			indices.append(indice)

	if indices.is_empty():
		var vacio := Label.new()
		vacio.text = "No tienes nada que reparar."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_contenido.add_child(vacio)
		return

	if not indices.has(_herramienta_seleccionada):
		_herramienta_seleccionada = indices[0]

	var rejilla := GridContainer.new()
	rejilla.columns = 5
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 6)
	rejilla.add_theme_constant_override("v_separation", 6)
	_contenido.add_child(rejilla)

	for indice in indices:
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var boton_icono := Button.new()
		boton_icono.custom_minimum_size = Vector2(64, 64)
		boton_icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton_icono.icon = ITEM_ICON_RESOLVER.obtener_icono(objeto)
		boton_icono.expand_icon = true
		boton_icono.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boton_icono.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		boton_icono.toggle_mode = true
		boton_icono.button_pressed = indice == _herramienta_seleccionada
		boton_icono.pressed.connect(_seleccionar_herramienta.bind(indice))
		rejilla.add_child(boton_icono)
		PIXEL_UI_THEME.apply(boton_icono, false)

	var herramienta: Dictionary = _inventario.runtime.state.items[_herramienta_seleccionada]
	var propiedades: Dictionary = herramienta.get("propiedades_game", {})
	var maximo := maxi(1, int(propiedades.get("durabilidad", 1)))
	var actual := clampi(int(herramienta.get("durabilidad_actual", maximo)), 0, maximo)

	var barra := ProgressBar.new()
	barra.min_value = 0
	barra.max_value = maximo
	barra.value = actual
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 12)
	_contenido.add_child(barra)
	PIXEL_UI_THEME.apply(barra, false)

	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 6)
	acciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenido.add_child(acciones)

	var material_id := _material_reparacion(herramienta)
	var boton_yunque := Button.new()
	boton_yunque.text = "Yunque"
	boton_yunque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_yunque.disabled = material_id.is_empty() or _contar_item(material_id) < 1
	boton_yunque.pressed.connect(_reparar_con_material.bind(_herramienta_seleccionada, material_id))
	acciones.add_child(boton_yunque)
	PIXEL_UI_THEME.apply(boton_yunque, false)

	var boton_bruna := Button.new()
	boton_bruna.text = "Bruna · %d" % PRECIO_REPARACION_BRUNA
	boton_bruna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_bruna.disabled = GameState.obtener_dinero() < PRECIO_REPARACION_BRUNA
	boton_bruna.pressed.connect(_reparar_con_bruna.bind(_herramienta_seleccionada))
	acciones.add_child(boton_bruna)
	PIXEL_UI_THEME.apply(boton_bruna, false)


func _agregar_fabricacion_forja() -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return
	var panel := CRAFTING_PANEL_SCENE.instantiate() as CraftingUI
	if panel == null:
		push_error("Forja: no se pudo crear el panel de fabricación.")
		return
	panel.custom_minimum_size = Vector2(0, 350)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contenido.add_child(panel)
	panel.configurar(_inventario, _world_items, "forja")


func _construir_panaderia() -> void:
	_agregar_titulo_detalle(_contenido, "Panadería")
	var recetas_disponibles := false
	if is_instance_valid(_world_items) and _world_items.recetas_disponibles:
		for receta in _world_items.obtener_recetas():
			var propiedades_variant: Variant = receta.get("propiedades", {})
			if not propiedades_variant is Dictionary:
				continue
			var propiedades := propiedades_variant as Dictionary
			if str(propiedades.get("edificio_id", "")).strip_edges().to_lower() == "panaderia":
				recetas_disponibles = true
				break
	if not recetas_disponibles:
		_agregar_texto("No hay recetas canónicas asignadas a esta panadería todavía.")
	else:
		_agregar_texto("Las recetas compatibles se habilitarán cuando sus ingredientes estén disponibles.")
	_construir_existencias_edificio(_contenido, "panaderia")


func _construir_existencias_edificio(detalle: VBoxContainer, edificio_id: String) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return
	var separador := HSeparator.new()
	detalle.add_child(separador)
	_agregar_titulo_detalle(detalle, "Existencias")
	var descripcion := Label.new()
	descripcion.text = "Materiales almacenados en este edificio"
	descripcion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(descripcion)

	var stock := GameState.obtener_existencias_edificio(edificio_id)
	var ids_stock: Array[String] = []
	for clave in stock.keys():
		ids_stock.append(str(clave))
	ids_stock.sort()
	if ids_stock.is_empty():
		var vacio := Label.new()
		vacio.text = "Almacén vacío"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detalle.add_child(vacio)
	else:
		for item_id in ids_stock:
			var cantidad := int(stock.get(item_id, 0))
			if cantidad <= 0:
				continue
			var objeto := _world_items.buscar_item_por_id(item_id)
			if objeto.is_empty() or int(objeto.get("max_stack", 1)) <= 1:
				continue
			var fila := HBoxContainer.new()
			fila.add_theme_constant_override("separation", 6)
			detalle.add_child(fila)
			var nombre := Label.new()
			nombre.text = "%s · %d" % [str(objeto.get("nombre", item_id)), cantidad]
			nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fila.add_child(nombre)
			var retirar := Button.new()
			retirar.text = "Retirar 1"
			retirar.disabled = not _puede_retirar_existencia(edificio_id, item_id, 1)
			retirar.pressed.connect(_retirar_existencia_edificio.bind(edificio_id, item_id))
			fila.add_child(retirar)
			PIXEL_UI_THEME.apply(retirar, false)

	var titulo_mochila := Label.new()
	titulo_mochila.text = "Materiales en tu inventario"
	titulo_mochila.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(titulo_mochila)
	# Agrupa pilas separadas del mismo material para evitar filas duplicadas.
	var materiales_mochila: Dictionary = {}
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto_jugador: Dictionary = _inventario.runtime.state.items[indice]
		if objeto_jugador.is_empty() or bool(objeto_jugador.get("es_ejemplar", false)):
			continue
		var item_id := str(objeto_jugador.get("item_id", objeto_jugador.get("id", ""))).strip_edges()
		if item_id.is_empty():
			continue
		var canonico := _world_items.buscar_item_por_id(item_id)
		if canonico.is_empty() or int(canonico.get("max_stack", 1)) <= 1:
			continue
		var cantidad_pila := int(objeto_jugador.get("cantidad", 1))
		if cantidad_pila <= 0:
			continue
		if not materiales_mochila.has(item_id):
			materiales_mochila[item_id] = {
				"nombre": str(objeto_jugador.get("nombre", canonico.get("nombre", item_id))),
				"cantidad": 0,
				"indices": []
			}
		var grupo: Dictionary = materiales_mochila[item_id]
		grupo["cantidad"] = int(grupo.get("cantidad", 0)) + cantidad_pila
		var indices: Array = grupo.get("indices", [])
		indices.append(indice)
		grupo["indices"] = indices
		materiales_mochila[item_id] = grupo

	var ids_mochila: Array[String] = []
	for clave in materiales_mochila.keys():
		ids_mochila.append(str(clave))
	ids_mochila.sort()
	for item_id in ids_mochila:
		var grupo: Dictionary = materiales_mochila[item_id]
		var cantidad_total := int(grupo.get("cantidad", 0))
		if cantidad_total <= 0:
			continue
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		detalle.add_child(fila)
		var nombre := Label.new()
		nombre.text = "%s · %d" % [str(grupo.get("nombre", item_id)), cantidad_total]
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(nombre)
		var depositar := Button.new()
		depositar.text = "Guardar todo"
		depositar.disabled = false
		depositar.pressed.connect(_depositar_existencias_edificio.bind(edificio_id, item_id))
		fila.add_child(depositar)
		PIXEL_UI_THEME.apply(depositar, false)
	if ids_mochila.is_empty():
		var sin_materiales := Label.new()
		sin_materiales.text = "No tienes materiales apilables para guardar."
		sin_materiales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detalle.add_child(sin_materiales)


func _depositar_existencias_edificio(edificio_id: String, item_id: String) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return
	var canonico := _world_items.buscar_item_por_id(item_id)
	if canonico.is_empty() or int(canonico.get("max_stack", 1)) <= 1:
		_mostrar_estado("El material ya no pertenece al catálogo apilable.")
		_actualizar()
		return
	# Captura índices actuales y elimina de mayor a menor para que cada
	# eliminación no desplace los índices que todavía faltan procesar.
	var indices: Array[int] = []
	var cantidad_total := 0
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var identidad := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		if identidad != item_id or bool(objeto.get("es_ejemplar", false)):
			continue
		var cantidad := int(objeto.get("cantidad", 1))
		if cantidad <= 0:
			continue
		indices.append(indice)
		cantidad_total += cantidad
	if cantidad_total <= 0:
		_actualizar()
		return
	var snapshot: Array = _inventario.runtime.state.items.duplicate(true)
	if not GameState.ajustar_existencias_edificio(edificio_id, item_id, cantidad_total):
		_mostrar_estado("No se pudo guardar el material.")
		_actualizar()
		return
	indices.reverse()
	for indice in indices:
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var cantidad := int(objeto.get("cantidad", 1))
		if not _inventario.quitar_cantidad_desde_ui(indice, cantidad):
			GameState.ajustar_existencias_edificio(edificio_id, item_id, -cantidad_total)
			_inventario.runtime.establecer_items(snapshot)
			_inventario.inventario_cambio.emit()
			_mostrar_estado("No se pudo completar la transferencia; se revirtió.")
			_actualizar()
			return
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_actualizar()


func _puede_retirar_existencia(edificio_id: String, item_id: String, cantidad: int) -> bool:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return false
	if cantidad <= 0 or int(GameState.obtener_existencias_edificio(edificio_id).get(item_id, 0)) < cantidad:
		return false
	var canonico := _world_items.buscar_item_por_id(item_id)
	return not canonico.is_empty() and int(canonico.get("max_stack", 1)) > 1


func _retirar_existencia_edificio(edificio_id: String, item_id: String) -> void:
	if not _puede_retirar_existencia(edificio_id, item_id, 1):
		_mostrar_estado("No hay existencias disponibles para retirar.")
		_actualizar()
		return
	var canonico := _world_items.buscar_item_por_id(item_id)
	canonico["cantidad"] = 1
	var snapshot: Array = _inventario.runtime.state.items.duplicate(true)
	if not _inventario.agregar_objeto_desde_ui(canonico):
		_mostrar_estado("No tienes espacio en el inventario.")
		return
	if not GameState.ajustar_existencias_edificio(edificio_id, item_id, -1):
		_inventario.runtime.establecer_items(snapshot)
		_inventario.inventario_cambio.emit()
		_mostrar_estado("No se pudo retirar el material; se revirtió.")
		_actualizar()
		return
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_actualizar()


func _seleccionar_herramienta(indice: int) -> void:
	_herramienta_seleccionada = indice
	_actualizar()


func _es_herramienta_reparable(objeto: Dictionary) -> bool:
	if objeto.is_empty():
		return false
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return false
	var propiedades := propiedades_variant as Dictionary
	var maximo := int(propiedades.get("durabilidad", 0))
	var recoleccion_variant: Variant = propiedades.get("recoleccion", {})
	var tiene_recoleccion := recoleccion_variant is Dictionary and not (recoleccion_variant as Dictionary).is_empty()
	var nombre := str(objeto.get("nombre", "")).to_lower()
	var tipo := str(objeto.get("tipo", "")).to_lower()
	return maximo > 0 and (tipo.contains("herramienta") or tipo.contains("arma") or tiene_recoleccion or nombre.contains("pico") or nombre.contains("pala") or nombre.contains("espada"))


func _material_reparacion(objeto: Dictionary) -> String:
	var nombre := str(objeto.get("nombre", "")).strip_edges().to_lower()
	if nombre.contains("madera"):
		return _obtener_item_id_catalogo("Madera")
	if nombre.contains("piedra"):
		return _obtener_item_id_catalogo("Piedra Mediana")
	return ""


func _obtener_item_id_catalogo(nombre: String) -> String:
	if not is_instance_valid(_world_items):
		return ""
	var item := _world_items.buscar_item_por_nombre(nombre)
	return str(item.get("item_id", item.get("id", ""))).strip_edges()


func _obtener_catalogo_armas_cuartel() -> Array[Dictionary]:
	var catalogo: Array[Dictionary] = []
	var definiciones: Array[Dictionary] = [
		{"nombre": "Espada de Madera", "precio": PRECIO_ESPADA_MADERA},
		{"nombre": "Espada de Piedra", "precio": PRECIO_ESPADA_PIEDRA}
	]
	for definicion in definiciones:
		var nombre := str(definicion.get("nombre", "")).strip_edges()
		var item_id := _obtener_item_id_catalogo(nombre)
		if item_id.is_empty():
			continue
		catalogo.append({
			"id": item_id,
			"nombre": nombre,
			"precio": int(definicion.get("precio", 0))
		})
	return catalogo
func _reparar_con_material(indice: int, material_id: String) -> void:
	if not is_instance_valid(_inventario) or material_id.is_empty() or not _puede_reparar(indice):
		_mostrar_estado("La herramienta ya no necesita reparación o no es válida.")
		_actualizar()
		return
	var slot_material := _buscar_slot_item(material_id)
	if slot_material < 0:
		_mostrar_estado("No tienes el material necesario.")
		_actualizar()
		return
	var material_antes := _inventario.obtener_item(slot_material).duplicate(true)
	if not _inventario.quitar_cantidad_desde_ui(slot_material, 1):
		_mostrar_estado("No se pudo entregar el material.")
		return
	if not _reparar_herramienta(indice):
		var devolver := material_antes.duplicate(true)
		devolver["cantidad"] = 1
		if not _inventario.agregar_objeto_desde_ui(devolver):
			push_error("Forja: no se pudo devolver el material tras una reparación fallida.")
		_mostrar_estado("No se pudo reparar; se intentó devolver el material.")
		_actualizar()
		return
	_guardar_reparacion()
	_mostrar_estado("Herramienta reparada por completo en el yunque.")
	_actualizar()


func _reparar_con_bruna(indice: int) -> void:
	if not _puede_reparar(indice):
		_mostrar_estado("La herramienta ya no necesita reparación o no es válida.")
		_actualizar()
		return
	if not GameState.modificar_dinero(-PRECIO_REPARACION_BRUNA):
		_mostrar_estado("No tienes suficientes monedas.")
		return
	if not _reparar_herramienta(indice):
		GameState.modificar_dinero(PRECIO_REPARACION_BRUNA)
		_mostrar_estado("No se pudo reparar; se revirtió el cobro.")
		_actualizar()
		return
	_guardar_reparacion()
	_mostrar_estado("Bruna reparó tu herramienta por completo.")
	_actualizar()


func _puede_reparar(indice: int) -> bool:
	if not is_instance_valid(_inventario) or indice < 0 or indice >= _inventario.runtime.state.items.size():
		return false
	var objeto: Dictionary = _inventario.runtime.state.items[indice]
	if not _es_herramienta_reparable(objeto):
		return false
	var propiedades: Dictionary = objeto.get("propiedades_game", {})
	var maximo := int(propiedades.get("durabilidad", 0))
	return int(objeto.get("durabilidad_actual", maximo)) < maximo


func _reparar_herramienta(indice: int) -> bool:
	if not _puede_reparar(indice):
		return false
	var objeto: Dictionary = _inventario.runtime.state.items[indice].duplicate(true)
	var propiedades: Dictionary = objeto.get("propiedades_game", {})
	objeto["durabilidad_actual"] = int(propiedades.get("durabilidad", 0))
	_inventario.runtime.state.items[indice] = objeto
	_inventario.inventario_cambio.emit()
	return true


func _guardar_reparacion() -> void:
	# El inventario forma parte del estado local de la partida; el guardado rápido
	# evita depender únicamente del siguiente ciclo de autoguardado.
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _migrar_muebles_antiguos_a_posada() -> void:
	if not is_instance_valid(_inventario):
		return
	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	var cambio := false
	for indice in range(_inventario.runtime.state.items.size() - 1, -1, -1):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var item_id := str(objeto.get("item_id", objeto.get("id", "")))
		if not item_id.begins_with("carpinteria_mueble_"):
			continue
		var mueble_id := item_id.trim_prefix("carpinteria_mueble_")
		var reconocido := false
		for definicion in CATALOGO_CARPINTERIA:
			if str(definicion.get("id", "")) == mueble_id:
				reconocido = true
				break
		if not reconocido:
			continue
		var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
		disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + cantidad
		_inventario.quitar_cantidad_desde_ui(indice, cantidad)
		cambio = true
	if cambio:
		estado["muebles_disponibles"] = disponibles
		GameState.world_state.flags["posada_estado"] = estado
		GameState.call_deferred("_ejecutar_guardado_rapido")


func _construir_carpinteria() -> void:
	_migrar_muebles_antiguos_a_posada()
	if not is_instance_valid(_inventario):
		_agregar_texto("No se pudo acceder al inventario.")
		return

	# Distribución compartida con Crafteo nuevo: catálogo a la izquierda
	# y detalle fijo a la derecha, sin desplazar las columnas al seleccionar.
	var contenido := HBoxContainer.new()
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 8)
	_contenido.add_child(contenido)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	contenido.add_child(scroll)

	var rejilla := GridContainer.new()
	rejilla.name = "CarpentryFurnitureGrid"
	rejilla.columns = 3
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 6)
	rejilla.add_theme_constant_override("v_separation", 6)
	scroll.add_child(rejilla)

	var detalle_panel := PanelContainer.new()
	detalle_panel.custom_minimum_size = Vector2(210, 0)
	detalle_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detalle_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(detalle_panel)
	detalle_panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style())

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 6)
	margen.add_theme_constant_override("margin_top", 6)
	margen.add_theme_constant_override("margin_right", 6)
	margen.add_theme_constant_override("margin_bottom", 6)
	detalle_panel.add_child(margen)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	margen.add_child(columna)

	var visuales := HBoxContainer.new()
	visuales.alignment = BoxContainer.ALIGNMENT_CENTER
	visuales.add_theme_constant_override("separation", 5)
	columna.add_child(visuales)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(76, 76)
	salida.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	salida.text = ""
	salida.disabled = true
	visuales.add_child(salida)
	PIXEL_UI_THEME.apply(salida, false)
	var icono_salida := TextureRect.new()
	icono_salida.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono_salida.offset_left = 6
	icono_salida.offset_top = 6
	icono_salida.offset_right = -6
	icono_salida.offset_bottom = -6
	icono_salida.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_salida.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_salida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_salida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	salida.add_child(icono_salida)

	var materiales := GridContainer.new()
	materiales.columns = 2
	materiales.add_theme_constant_override("h_separation", 4)
	materiales.add_theme_constant_override("v_separation", 4)
	visuales.add_child(materiales)

	var nombre := Label.new()
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.add_theme_font_size_override("font_size", 13)
	columna.add_child(nombre)
	var precio := Label.new()
	precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(precio)
	var inventario := Label.new()
	inventario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	columna.add_child(inventario)
	var encargar := Button.new()
	encargar.text = "Encargar"
	encargar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_child(encargar)
	PIXEL_UI_THEME.apply(encargar, false)

	var grupo := ButtonGroup.new()
	var botones: Dictionary = {}
	for mueble in CATALOGO_CARPINTERIA:
		var id := str(mueble.get("id", ""))
		var seleccionado := id == _mueble_seleccionado
		var tarjeta := Button.new()
		tarjeta.custom_minimum_size = Vector2(64, 64)
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tarjeta.toggle_mode = true
		tarjeta.button_group = grupo
		tarjeta.button_pressed = seleccionado
		tarjeta.text = ""
		tarjeta.tooltip_text = str(mueble.get("nombre", "Mueble"))
		var icono := TextureRect.new()
		icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icono.offset_left = 6
		icono.offset_top = 6
		icono.offset_right = -6
		icono.offset_bottom = -6
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icono.texture = ITEM_ICON_RESOLVER.obtener_icono({"nombre": str(mueble.get("nombre", ""))})
		tarjeta.add_child(icono)
		tarjeta.pressed.connect(_mostrar_detalle_mueble.bind(mueble, icono_salida, nombre, precio, inventario, materiales, encargar))
		rejilla.add_child(tarjeta)
		PIXEL_UI_THEME.apply(tarjeta, false)
		botones[id] = tarjeta

	if not CATALOGO_CARPINTERIA.is_empty():
		var definicion_inicial: Dictionary = {}
		for mueble in CATALOGO_CARPINTERIA:
			if str(mueble.get("id", "")) == _mueble_seleccionado:
				definicion_inicial = mueble
				break
		if definicion_inicial.is_empty():
			definicion_inicial = CATALOGO_CARPINTERIA[0]
			_mueble_seleccionado = str(definicion_inicial.get("id", "silla"))
		if botones.has(_mueble_seleccionado):
			(botones[_mueble_seleccionado] as Button).button_pressed = true
		_mostrar_detalle_mueble(definicion_inicial, icono_salida, nombre, precio, inventario, materiales, encargar)


func _seleccionar_mueble(mueble_id: String) -> void:
	_mueble_seleccionado = mueble_id
	_actualizar()


func _mostrar_detalle_mueble(
	definicion: Dictionary,
	icono_salida: TextureRect,
	nombre: Label,
	precio: Label,
	inventario: Label,
	materiales: GridContainer,
	encargar: Button
) -> void:
	_mueble_seleccionado = str(definicion.get("id", ""))
	icono_salida.texture = ITEM_ICON_RESOLVER.obtener_icono({"nombre": str(definicion.get("nombre", ""))})
	nombre.text = str(definicion.get("nombre", "Mueble"))
	var cantidad_madera := int(definicion.get("madera", 0))
	var costo := int(definicion.get("precio", 0))
	precio.text = "%d monedas" % costo
	inventario.text = "En tu habitación: %d" % _contar_mueble_posada(_mueble_seleccionado)

	for hijo in materiales.get_children():
		materiales.remove_child(hijo)
		hijo.queue_free()
	var item_madera_id := _obtener_item_id_catalogo("Madera")
	var madera := _world_items.buscar_item_por_id(item_madera_id) if not item_madera_id.is_empty() else {"nombre": "Madera"}
	var boton_material := Button.new()
	boton_material.custom_minimum_size = Vector2(48, 48)
	boton_material.text = ""
	boton_material.disabled = true
	materiales.add_child(boton_material)
	PIXEL_UI_THEME.apply(boton_material, false)
	var contenido_material := VBoxContainer.new()
	contenido_material.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido_material.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton_material.add_child(contenido_material)
	var icono_material := TextureRect.new()
	icono_material.custom_minimum_size = Vector2(0, 26)
	icono_material.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icono_material.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_material.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_material.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_material.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_material.texture = ITEM_ICON_RESOLVER.obtener_icono(madera)
	contenido_material.add_child(icono_material)
	var cantidad := Label.new()
	cantidad.text = str(cantidad_madera)
	cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cantidad.add_theme_font_size_override("font_size", 10)
	cantidad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido_material.add_child(cantidad)
	for _i in range(3):
		var hueco := Button.new()
		hueco.custom_minimum_size = Vector2(48, 48)
		hueco.text = ""
		hueco.disabled = true
		materiales.add_child(hueco)
		PIXEL_UI_THEME.apply(hueco, false)

	encargar.disabled = not is_instance_valid(_inventario) or item_madera_id.is_empty() or _contar_item(item_madera_id) < cantidad_madera or GameState.obtener_dinero() < costo
	for conexion in encargar.pressed.get_connections():
		encargar.pressed.disconnect(conexion.callable)
	encargar.pressed.connect(_encargar_mueble.bind(_mueble_seleccionado))


func _encargar_mueble(mueble_id: String) -> void:
	var definicion: Dictionary = {}
	for mueble in CATALOGO_CARPINTERIA:
		if str(mueble.id) == mueble_id:
			definicion = mueble
			break
	if definicion.is_empty() or not is_instance_valid(_inventario):
		return
	var madera := int(definicion.get("madera", 0))
	var precio := int(definicion.get("precio", 0))
	var item_madera_id := _obtener_item_id_catalogo("Madera")
	if madera <= 0 or precio < 0 or item_madera_id.is_empty() or _contar_item(item_madera_id) < madera or GameState.obtener_dinero() < precio:
		_mostrar_estado("Te faltan madera o monedas.")
		return

	# Los muebles encargados van directamente al almacén de la habitación,
	# no ocupan una casilla de la mochila. La compra y los materiales se
	# confirman antes de aumentar las existencias del panel de la Posada.
	if not GameState.modificar_dinero(-precio):
		_mostrar_estado("No se pudo cobrar el encargo.")
		return
	if not _consumir_item_total(item_madera_id, madera):
		GameState.modificar_dinero(precio)
		_mostrar_estado("No se pudo consumir la madera; se revirtió el pago.")
		return

	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	GameState.world_state.flags["posada_estado"] = estado

	GameState.call_deferred("_ejecutar_guardado_rapido")
	_mostrar_estado("%s quedó guardado en el panel de muebles de tu habitación." % str(definicion.get("nombre", "El mueble")))
	_actualizar()


func _contar_mueble_posada(mueble_id: String) -> int:
	var total := _contar_item("carpinteria_mueble_" + mueble_id)
	var estado_variant: Variant = GameState.world_state.flags.get("posada_estado", {})
	if not estado_variant is Dictionary:
		return total
	var disponibles_variant: Variant = (estado_variant as Dictionary).get("muebles_disponibles", {})
	if disponibles_variant is Dictionary:
		total += maxi(0, int((disponibles_variant as Dictionary).get(mueble_id, 0)))
	return total


func _construir_vivero() -> void:
	_panel.custom_minimum_size = Vector2(430, 0)
	var nombres := ["BancalOeste", "BancalCentro", "BancalEste", "BancalSurOeste", "BancalSurCentro"]
	var layout := _crear_selector_edificio(184.0, 268.0)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer

	var estados_variant: Variant = GameState.world_state.flags.get("vivero_bancales", {})
	var estados: Dictionary = estados_variant if estados_variant is Dictionary else {}
	var grupo_bancales := ButtonGroup.new()
	for nombre in nombres:
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(52, 52)
		boton.toggle_mode = true
		boton.button_group = grupo_bancales
		boton.button_pressed = nombre == _bancal_seleccionado
		boton.text = str(nombres.find(nombre) + 1)
		boton.tooltip_text = nombre.replace("Bancal", "Bancal ")
		boton.pressed.connect(_seleccionar_bancal_vivero.bind(nombre, detalle))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)

	if not nombres.has(_bancal_seleccionado):
		_bancal_seleccionado = nombres[0]
	_mostrar_detalle_bancal_vivero(_bancal_seleccionado, detalle)




func _seleccionar_bancal_vivero(nombre: String, detalle: VBoxContainer) -> void:
	_bancal_seleccionado = nombre
	_mostrar_detalle_bancal_vivero(nombre, detalle)


func _mostrar_detalle_bancal_vivero(nombre: String, detalle: VBoxContainer) -> void:
	for hijo in detalle.get_children():
		hijo.queue_free()
	var estados_variant: Variant = GameState.world_state.flags.get("vivero_bancales", {})
	var estados: Dictionary = estados_variant if estados_variant is Dictionary else {}
	var registro: Variant = estados.get(nombre, {})
	var cultivo: Dictionary = registro if registro is Dictionary else {}
	var ocupado := not cultivo.is_empty() and str(cultivo.get("nombre", "")).strip_edges() != ""
	var humedo := bool(cultivo.get("humedo", false)) if not cultivo.is_empty() else bool(registro)

	if ocupado:
		var icono := TextureRect.new()
		icono.custom_minimum_size = Vector2(0, 104)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ruta_sprite := str(cultivo.get("sprite", ""))
		if not ruta_sprite.is_empty() and ResourceLoader.exists(ruta_sprite):
			icono.texture = load(ruta_sprite) as Texture2D
		if icono.texture == null:
			var item_id := str(cultivo.get("item_cosecha_id", cultivo.get("semilla_item_id", "")))
			var objeto: Dictionary = _world_items.buscar_item_por_id(item_id) if is_instance_valid(_world_items) and not item_id.is_empty() else {}
			if objeto.is_empty():
				objeto = {"nombre": str(cultivo.get("nombre", ""))}
			icono.texture = ITEM_ICON_RESOLVER.obtener_icono(objeto)
		detalle.add_child(icono)

	if ocupado:
		var titulo := Label.new()
		titulo.text = str(cultivo.get("nombre", ""))
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.add_theme_font_size_override("font_size", 17)
		detalle.add_child(titulo)

	var estado := Label.new()
	estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ocupado:
		var riegos := int(cultivo.get("riegos", 0))
		if _cultivo_esta_maduro(cultivo):
			estado.text = "Lista"
		elif humedo:
			estado.text = "Húmeda · %d/2" % riegos
		else:
			estado.text = "Necesita agua · %d/2" % riegos
	else:
		estado.text = "Húmeda" if humedo else "Vacía"
	detalle.add_child(estado)


func _cultivo_esta_maduro(cultivo: Dictionary) -> bool:
	var reloj := get_tree().root.get_node_or_null("Main/Systems/WorldAtmosphere")
	if not is_instance_valid(reloj) or not reloj.has_method("obtener_tiempo"):
		return false
	var tiempo: Variant = reloj.call("obtener_tiempo")
	if not tiempo is Dictionary:
		return false
	var datos := tiempo as Dictionary
	if not bool(datos.get("calendario_cargado", true)):
		return false
	var dia_actual := int(datos.get("anio", 0)) * 1000 + int(datos.get("dia", 1))
	var dias := dia_actual - int(cultivo.get("dia_plantado", dia_actual))
	return dias >= 2 and int(cultivo.get("riegos", 0)) >= 2


func _construir_elaboracion_herbolario() -> void:
	if not is_instance_valid(_world_items):
		_agregar_texto("No se pudo acceder al catálogo compartido.")
		return
	if not _world_items.recetas_disponibles:
		_agregar_texto("Cargando recetas…")
		if not _world_items.recetas_cargadas.is_connected(_al_recetas_herbolario_cargadas):
			_world_items.recetas_cargadas.connect(_al_recetas_herbolario_cargadas, CONNECT_ONE_SHOT)
		return
	var recetas: Array[Dictionary] = []
	for receta in _world_items.obtener_recetas():
		if _receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario"):
			recetas.append(receta)
	if recetas.is_empty():
		_agregar_texto("Sin fórmulas disponibles.")
		return
	var layout := _crear_selector_edificio(220.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer
	var grupo := ButtonGroup.new()
	var seleccion_valida := false
	for receta in recetas:
		var id := str(receta.get("id", receta.get("nombre", "")))
		var seleccionado := id == _receta_seleccionada
		seleccion_valida = seleccion_valida or seleccionado
		var resultado_variant: Variant = receta.get("resultado", {})
		var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
		var item := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
		var boton := MENU_LAYOUT.crear_boton_sprite(ITEM_ICON_RESOLVER.obtener_icono(item), seleccionado, Vector2(58, 58))
		boton.button_group = grupo
		boton.tooltip_text = str(receta.get("nombre", item.get("nombre", "Fórmula")))
		boton.pressed.connect(_seleccionar_receta_elaboracion.bind(id))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
	if not seleccion_valida:
		_receta_seleccionada = str(recetas[0].get("id", recetas[0].get("nombre", "")))
	_mostrar_detalle_receta_elaboracion(detalle)


func _seleccionar_receta_elaboracion(receta_id: String) -> void:
	_receta_seleccionada = receta_id
	_actualizar()


func _mostrar_detalle_receta_elaboracion(detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)
	for receta in _world_items.obtener_recetas():
		if not (_receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario")):
			continue
		var id := str(receta.get("id", receta.get("nombre", "")))
		if id != _receta_seleccionada:
			continue
		_agregar_tarjeta_receta_herbolario(receta, detalle)
		return


func _construir_procesamiento_herbolario() -> void:
	# Punto de entrada estable utilizado por la estación física de secado.
	_construir_procesamiento_herbolario_impl()


func _construir_procesamiento_herbolario_impl() -> void:
	if not is_instance_valid(_world_items):
		_agregar_texto("No se pudo acceder al catálogo compartido.")
		return
	if not _world_items.recetas_disponibles:
		_agregar_texto("Las recetas todavía se están cargando. Cierra y vuelve a abrir esta mesa en unos momentos.")
		if not _world_items.recetas_cargadas.is_connected(_al_recetas_herbolario_cargadas):
			_world_items.recetas_cargadas.connect(_al_recetas_herbolario_cargadas, CONNECT_ONE_SHOT)
		return

	var layout := _crear_selector_edificio(220.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer

	var vistos: Dictionary = {}
	var seleccion_inicial: Dictionary = {}
	var id_inicial := ""
	if is_instance_valid(_inventario):
		for objeto_variant in _inventario.runtime.state.items:
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			if objeto.is_empty() or not _es_muestra_botanica(objeto):
				continue
			var item_id := str(objeto.get("item_id", objeto.get("id", "")))
			if item_id.is_empty() or vistos.has(item_id):
				continue
			var item_catalogo := _world_items.buscar_item_por_id(item_id)
			if item_catalogo.is_empty():
				continue
			vistos[item_id] = true
			if seleccion_inicial.is_empty():
				seleccion_inicial = item_catalogo
				id_inicial = item_id
			var boton := MENU_LAYOUT.crear_boton_sprite(ITEM_ICON_RESOLVER.obtener_icono(item_catalogo))
			PIXEL_UI_THEME.apply(boton, false)
			MENU_LAYOUT.agregar_cantidad(boton, _contar_item(item_id))
			boton.pressed.connect(_mostrar_procesos_item_herbolario.bind(item_id, item_catalogo, detalle))
			lista.add_child(boton)

	if vistos.is_empty():
		var vacio := Label.new()
		vacio.text = "No tienes materiales botánicos."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lista.add_child(vacio)
		var instruccion := Label.new()
		instruccion.text = "Sin materiales."
		instruccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(instruccion)
	else:
		_mostrar_procesos_item_herbolario(id_inicial, seleccion_inicial, detalle)


func _receta_es_de_estacion(receta: Dictionary, estacion_buscada: String) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	return str(propiedades.get("estacion", "")).strip_edges().to_lower() == estacion_buscada

func _mostrar_procesos_item_herbolario(item_id: String, item: Dictionary, detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)
	var cabecera := HBoxContainer.new()
	cabecera.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_theme_constant_override("separation", 8)
	detalle.add_child(cabecera)
	var marco_icono := Button.new()
	marco_icono.custom_minimum_size = Vector2(76, 76)
	marco_icono.text = ""
	marco_icono.disabled = true
	cabecera.add_child(marco_icono)
	PIXEL_UI_THEME.apply(marco_icono, false)
	var icono := TextureRect.new()
	icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono.offset_left = 6
	icono.offset_top = 6
	icono.offset_right = -6
	icono.offset_bottom = -6
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)
	marco_icono.add_child(icono)
	var encabezado := VBoxContainer.new()
	encabezado.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_child(encabezado)
	var nombre := Label.new()
	nombre.text = str(item.get("nombre", "Material"))
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	encabezado.add_child(nombre)
	var cantidad := Label.new()
	cantidad.text = "x%d" % _contar_item(item_id)
	encabezado.add_child(cantidad)
	var procesos := 0
	for receta in _world_items.obtener_recetas():
		var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
		if not _receta_es_botanica(receta) or not estacion_proceso or not _receta_usa_item(receta, item_id):
			continue
		procesos += 1
		_agregar_tarjeta_receta_herbolario(receta, detalle)
	if procesos == 0:
		var sin_procesos := Label.new()
		sin_procesos.text = "Sin procesos disponibles."
		sin_procesos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(sin_procesos)


func _receta_usa_item(receta: Dictionary, item_id: String) -> bool:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array:
		return false
	for ingrediente_variant in ingredientes_variant as Array:
		if ingrediente_variant is Dictionary and str((ingrediente_variant as Dictionary).get("item_id", "")) == item_id:
			return true
	return false


func _al_recetas_herbolario_cargadas(_recetas: Array) -> void:
	if is_inside_tree() and _tipo in ["herbolario_procesamiento", "herbolario_elaboracion"]:
		_actualizar()

func _receta_es_botanica(receta: Dictionary) -> bool:
	var categoria := str(receta.get("categoria", "")).to_lower()
	if categoria.contains("botan") or categoria.contains("herbol"):
		return true
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if ingredientes_variant is Array:
		for ingrediente_variant in ingredientes_variant as Array:
			if not ingrediente_variant is Dictionary:
				continue
			var ingrediente := ingrediente_variant as Dictionary
			var item := _world_items.buscar_item_por_id(str(ingrediente.get("item_id", "")))
			if not item.is_empty() and _es_muestra_botanica(item):
				return true
	var resultado_variant: Variant = receta.get("resultado", {})
	if resultado_variant is Dictionary:
		var resultado := _world_items.buscar_item_por_id(str((resultado_variant as Dictionary).get("item_id", "")))
		if not resultado.is_empty() and _es_muestra_botanica(resultado):
			return true
	return false


func _obtener_requisitos_receta_estacion(receta: Dictionary) -> Dictionary:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return {"valida": false, "requisitos": []}
	var cantidades: Dictionary = {}
	var orden_ids: Array[String] = []
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return {"valida": false, "requisitos": []}
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return {"valida": false, "requisitos": []}
		if not cantidades.has(item_id):
			cantidades[item_id] = 0
			orden_ids.append(item_id)
		cantidades[item_id] = int(cantidades[item_id]) + cantidad
	var requisitos: Array[Dictionary] = []
	for item_id in orden_ids:
		requisitos.append({"item_id": item_id, "cantidad": int(cantidades[item_id])})
	return {"valida": true, "requisitos": requisitos}


func _agregar_tarjeta_receta_herbolario(receta: Dictionary, contenedor: VBoxContainer) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.add_child(tarjeta)
	_aplicar_fondo_seccion_boton(tarjeta)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	tarjeta.add_child(columna)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var item_resultado := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	var suficientes := bool(requisitos.get("valida", false))
	var tiene_iconos := suficientes
	var fila_visual := HBoxContainer.new()
	fila_visual.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_visual.add_theme_constant_override("separation", 6)
	columna.add_child(fila_visual)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(68, 68)
	salida.text = ""
	salida.disabled = true
	fila_visual.add_child(salida)
	PIXEL_UI_THEME.apply(salida, false)
	var icono_salida := TextureRect.new()
	icono_salida.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono_salida.offset_left = 6
	icono_salida.offset_top = 6
	icono_salida.offset_right = -6
	icono_salida.offset_bottom = -6
	icono_salida.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_salida.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_salida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_salida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_salida.texture = ITEM_ICON_RESOLVER.obtener_icono(item_resultado)
	salida.add_child(icono_salida)

	var ingredientes := GridContainer.new()
	ingredientes.columns = 2
	ingredientes.add_theme_constant_override("h_separation", 4)
	ingredientes.add_theme_constant_override("v_separation", 4)
	fila_visual.add_child(ingredientes)
	if suficientes:
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			var requisito := requisito_variant as Dictionary
			var ingrediente_id := str(requisito.get("item_id", ""))
			var requerido := int(requisito.get("cantidad", 0))
			var item_ingrediente := _world_items.buscar_item_por_id(ingrediente_id)
			var disponible := _contar_item(ingrediente_id)
			var slot := Button.new()
			slot.custom_minimum_size = Vector2(48, 48)
			slot.text = ""
			slot.disabled = true
			ingredientes.add_child(slot)
			PIXEL_UI_THEME.apply(slot, false)
			var contenido_slot := VBoxContainer.new()
			contenido_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			contenido_slot.alignment = BoxContainer.ALIGNMENT_CENTER
			contenido_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(contenido_slot)
			var icono := TextureRect.new()
			icono.custom_minimum_size = Vector2(0, 27)
			icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item_ingrediente)
			contenido_slot.add_child(icono)
			var cuenta := Label.new()
			cuenta.text = "%d/%d" % [disponible, requerido]
			cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cuenta.add_theme_font_size_override("font_size", 9)
			cuenta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contenido_slot.add_child(cuenta)
			if item_ingrediente.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_ingrediente):
				tiene_iconos = false
			if disponible < requerido:
				suficientes = false
	else:
		var invalido := Label.new()
		invalido.text = "—"
		ingredientes.add_child(invalido)

	var titulo := Label.new()
	titulo.text = str(receta.get("nombre", item_resultado.get("nombre", "Producto")))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(titulo)
	var boton := Button.new()
	boton.text = "Procesar"
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = not suficientes or not tiene_iconos or item_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_resultado)
	boton.pressed.connect(_procesar_receta_herbolario.bind(receta.duplicate(true)))
	columna.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)

func _procesar_receta_herbolario(receta: Dictionary) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		_mostrar_estado("No se pudo acceder al inventario o al catálogo.")
		return
	var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
	var estacion_elaboracion := _receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario")
	if not _receta_es_botanica(receta) or (_tipo == "herbolario_procesamiento" and not estacion_proceso) or (_tipo == "herbolario_elaboracion" and not estacion_elaboracion):
		_mostrar_estado("Esta receta no pertenece a esta mesa del Herbolario.")
		_actualizar()
		return
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	if not bool(requisitos.get("valida", false)):
		_mostrar_estado("La receta contiene ingredientes inválidos.")
		return
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		var item_id := str(requisito.get("item_id", ""))
		var requerido := int(requisito.get("cantidad", 0))
		if _contar_item(item_id) < requerido:
			_mostrar_estado("Faltan materiales para procesar esta receta.")
			return
		var item := _world_items.buscar_item_por_id(item_id)
		if item.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item):
			_mostrar_estado("Falta un objeto o sprite de ingrediente en el catálogo.")
			return
	var resultado_variant: Variant = receta.get("resultado", {})
	if not resultado_variant is Dictionary:
		_mostrar_estado("La receta no define un resultado válido.")
		return
	var resultado := resultado_variant as Dictionary
	var output_id := str(resultado.get("item_id", ""))
	var output_cantidad := maxi(1, int(resultado.get("cantidad", 1)))
	var objeto_resultado := _world_items.buscar_item_por_id(output_id)
	if objeto_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(objeto_resultado):
		_mostrar_estado("El producto no está disponible o todavía no tiene sprite.")
		return
	objeto_resultado["cantidad"] = output_cantidad
	objeto_resultado["max_stack"] = maxi(1, int(objeto_resultado.get("max_stack", 1)))
	# Ingredientes y resultado se confirman en una sola operación.
	# Si falta stock o espacio, el runtime descarta la propuesta completa.
	if not _inventario.fabricar_desde_ui(ingredientes_variant as Array, objeto_resultado):
		_mostrar_estado("No se pudo completar: revisa materiales y espacio. No se modificó el inventario.")
		return
	if is_instance_valid(GameState) and GameState.has_method("registrar_fabricacion_progresion"):
		GameState.registrar_fabricacion_progresion(receta, objeto_resultado)
	GameState.call_deferred("_ejecutar_guardado_rapido")
	var nombre_producto := str(objeto_resultado.get("nombre", "producto"))
	_mostrar_estado("Procesaste la muestra y obtuviste: " + nombre_producto + ".")
	_actualizar()


func _es_muestra_botanica(objeto: Dictionary) -> bool:
	var identidad := (str(objeto.get("nombre", "")) + " " + str(objeto.get("categoria_clave", ""))).to_lower()
	for termino in ["flor", "planta", "hoja", "hierba", "semilla", "raiz", "raíz", "botan"]:
		if identidad.contains(termino):
			return true
	return false

func _crear_selector_edificio(ancho_lista: float = 148.0, alto: float = 250.0) -> Dictionary:
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(
		minf(900.0, maxf(320.0, viewport_size.x - 48.0)),
		minf(680.0, maxf(300.0, viewport_size.y - 48.0))
	)
	var layout := MENU_LAYOUT.crear_selector_dos_paneles(_contenido, ancho_lista, alto, 8)
	_aplicar_fondo_seccion_boton(layout["list_panel"] as PanelContainer)
	_aplicar_fondo_seccion_boton(layout["detail_panel"] as PanelContainer)
	return layout


func _agregar_opcion_selector(lista: GridContainer, texto: String, seleccionado: bool, accion: Callable, grupo: ButtonGroup = null) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0.0, 48.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.toggle_mode = true
	boton.button_group = grupo
	boton.button_pressed = seleccionado
	boton.pressed.connect(accion)
	lista.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _limpiar_detalle(detalle: VBoxContainer) -> void:
	for hijo in detalle.get_children():
		detalle.remove_child(hijo)
		hijo.queue_free()


func _agregar_titulo_detalle(detalle: VBoxContainer, texto: String) -> void:
	var titulo := Label.new()
	titulo.text = texto
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.add_theme_font_size_override("font_size", 16)
	detalle.add_child(titulo)


func _agregar_boton_detalle(detalle: VBoxContainer, texto: String, accion: Callable, deshabilitado: bool = false) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0.0, 38.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = deshabilitado
	boton.pressed.connect(accion)
	detalle.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


func _construir_biblioteca() -> void:

	var layout := _crear_selector_edificio(142.0, 270.0)
	var lista := layout["list_content"] as GridContainer
	lista.columns = 1
	var grupo_selector := ButtonGroup.new()
	var detalle := layout["detail_content"] as VBoxContainer
	var categorias := [
		{"id":"criaturas", "nombre":"Criaturas", "descripcion":"Especies y seres que has encontrado."},
		{"id":"garumis", "nombre":"Garumis", "descripcion":"Linajes, especies y registros del Garudex."},
		{"id":"biomas", "nombre":"Biomas", "descripcion":"Regiones naturales registradas."},
		{"id":"ecosistemas", "nombre":"Ecosistemas", "descripcion":"Comunidades y relaciones ambientales."},
		{"id":"habitats", "nombre":"Hábitats", "descripcion":"Lugares donde viven las criaturas."},
		{"id":"diario", "nombre":"Diario de campo", "descripcion":"Evidencias y observaciones de tus expediciones."}
	]
	for categoria in categorias:
		var id := str(categoria.get("id", ""))
		var cantidad := _contar_descubrimientos(id)
		var texto_boton := str(categoria.get("nombre", id)) if id == "garumis" else "%s\n%d" % [str(categoria.get("nombre", id)), cantidad]
		var boton := _agregar_opcion_selector(lista, texto_boton, id == _seccion_biblioteca, _seleccionar_seccion_biblioteca.bind(id, detalle), grupo_selector)
		boton.custom_minimum_size = Vector2(0.0, 58.0)
	_mostrar_detalle_biblioteca(_seccion_biblioteca, detalle)



func _contar_descubrimientos(categoria: String) -> int:
	if categoria == "diario":
		return GameState.obtener_diario_campo().size()
	var registros: Dictionary = GameState.obtener_descubrimientos_mundo()
	var valor: Variant = registros.get(categoria, {})
	if valor is Dictionary:
		return (valor as Dictionary).size()
	if valor is Array:
		return (valor as Array).size()
	return 0


func _seleccionar_seccion_biblioteca(id: String, detalle: VBoxContainer) -> void:
	_seccion_biblioteca = id
	_mostrar_detalle_biblioteca(id, detalle)


func _mostrar_detalle_biblioteca(id: String, detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)
	var nombres := {"criaturas":"Criaturas", "garumis":"Garumis", "biomas":"Biomas", "ecosistemas":"Ecosistemas", "habitats":"Hábitats", "diario":"Diario de campo"}

	_agregar_titulo_detalle(detalle, str(nombres.get(id, "Archivo")))
	if id == "diario":
		_mostrar_entradas_diario_campo(detalle)
		return
	var cantidad := Label.new()
	cantidad.text = "Catálogo de linajes y especies" if id == "garumis" else "%d registros descubiertos" % _contar_descubrimientos(id)
	cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(cantidad)
	_agregar_boton_detalle(detalle, "Abrir Garudex" if id == "garumis" else "Abrir enciclopedia", _abrir_enciclopedia.bind(id))


func _mostrar_entradas_diario_campo(detalle: VBoxContainer) -> void:
	var entradas: Array[Dictionary] = GameState.obtener_diario_campo()
	var cantidad := Label.new()
	cantidad.text = "%d evidencias registradas" % entradas.size()
	cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(cantidad)
	if entradas.is_empty():
		var vacio := Label.new()
		vacio.text = "Todavía no has registrado hallazgos. Explora el mundo y observa las criaturas que encuentres."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detalle.add_child(vacio)
		return

	var nombres_tipo := {
		"bioma": "Bioma descubierto",
		"ecosistema": "Ecosistema descubierto",
		"habitat": "Hábitat descubierto",
		"criatura": "Criatura avistada",
		"estudio_criatura": "Estudio de criatura"
	}
	for entrada in entradas:
		var tipo := str(entrada.get("tipo", "hallazgo"))
		var identidad := str(entrada.get("id", ""))
		var tile_variant: Variant = entrada.get("tile", {})
		var tile: Dictionary = tile_variant if tile_variant is Dictionary else {}
		var posicion := Vector2i(int(tile.get("x", 0)), int(tile.get("y", 0)))
		var zona := str(entrada.get("zona_tipo", ""))
		var origen := str(entrada.get("origen", ""))
		var fecha := str(entrada.get("registrado_en", ""))
		var registro := VBoxContainer.new()
		registro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		registro.add_theme_constant_override("separation", 2)
		var titulo := Label.new()
		titulo.text = "%s: %s" % [str(nombres_tipo.get(tipo, "Hallazgo")), identidad]
		titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		registro.add_child(titulo)
		var contexto := Label.new()
		contexto.text = "Zona: %s  ·  Tile: %d, %d" % [zona if not zona.is_empty() else "Sin especificar", posicion.x, posicion.y]
		contexto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contexto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		registro.add_child(contexto)
		var evidencia := Label.new()
		evidencia.text = "Evidencia: %s  ·  %s" % [origen if not origen.is_empty() else "Exploración", fecha]
		evidencia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		evidencia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		registro.add_child(evidencia)
		detalle.add_child(registro)
		var separador := HSeparator.new()
		detalle.add_child(separador)


func _abrir_enciclopedia(modo: String = "criaturas") -> void:
	if get_tree().get_first_node_in_group("encyclopedia_modal") != null:
		return
	var capa := CanvasLayer.new()
	capa.name = "BibliotecaEnciclopedia"
	capa.layer = 90
	capa.add_to_group("encyclopedia_modal")
	var fondo := ColorRect.new()
	fondo.color = Color(0.025, 0.02, 0.015, 0.88)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 18)
	margen.add_theme_constant_override("margin_top", 18)
	margen.add_theme_constant_override("margin_right", 18)
	margen.add_theme_constant_override("margin_bottom", 18)
	fondo.add_child(margen)
	var columna := VBoxContainer.new()
	margen.add_child(columna)
	var barra_superior := HBoxContainer.new()
	barra_superior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_superior.alignment = BoxContainer.ALIGNMENT_END
	columna.add_child(barra_superior)
	var cerrar := Button.new()
	cerrar.text = "×"
	cerrar.custom_minimum_size = Vector2(32, 32)
	cerrar.pressed.connect(capa.queue_free)
	barra_superior.add_child(cerrar)
	PIXEL_UI_THEME.apply(cerrar, false)
	var enciclopedia := ENCYCLOPEDIA_UI_SCRIPT.new() as Control
	enciclopedia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enciclopedia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(enciclopedia)
	get_tree().root.add_child(capa)
	if modo == "garumis":
		enciclopedia.call("configurar_como_garudex")
	else:
		enciclopedia.call("configurar_modo_biblioteca", modo)


func _construir_centro_expediciones() -> void:
	var columnas := HBoxContainer.new()
	columnas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columnas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columnas.add_theme_constant_override("separation", 28)
	_contenido.add_child(columnas)

	var columna_reinos := VBoxContainer.new()
	columna_reinos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna_reinos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna_reinos.add_theme_constant_override("separation", 10)
	columnas.add_child(columna_reinos)
	_agregar_titulo_detalle(columna_reinos, "Reinos")
	_agregar_boton_detalle(columna_reinos, "Torres", _emitir_solicitud_destino_viaje.bind("torres"))
	_agregar_boton_detalle(columna_reinos, "Froslia", _emitir_solicitud_destino_viaje.bind("froslia"))

	var columna_expediciones := VBoxContainer.new()
	columna_expediciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna_expediciones.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna_expediciones.add_theme_constant_override("separation", 10)
	columnas.add_child(columna_expediciones)
	_agregar_titulo_detalle(columna_expediciones, "Expediciones")
	_agregar_boton_detalle(columna_expediciones, "Mundo abierto", _emitir_solicitud_destino_viaje.bind("mundo_abierto"))
	_agregar_boton_detalle(columna_expediciones, "Saltus", _emitir_solicitud_expedicion_saltus)
	_agregar_boton_detalle(columna_expediciones, "Expedición al Abismo", _emitir_solicitud_expedicion_abismo)
	_agregar_boton_detalle(columna_expediciones, "Desconocido (3D)", _emitir_solicitud_exploracion_3d)
	_construir_misiones_expedicion(columna_expediciones)

	var columna_biomas := VBoxContainer.new()
	columna_biomas.name = "BiomeDestinations"
	columna_biomas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna_biomas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna_biomas.add_theme_constant_override("separation", 10)
	columnas.add_child(columna_biomas)
	_agregar_titulo_detalle(columna_biomas, "Biomas")
	_agregar_boton_detalle(columna_biomas, "Bosque", _emitir_solicitud_destino_viaje.bind("bioma_bosque"))
	_agregar_boton_detalle(columna_biomas, "Iniciar Bosque con la preparación", _iniciar_bosque_con_preparacion)

	var panel_resumen := VBoxContainer.new()
	panel_resumen.name = "ExpeditionSummary"
	panel_resumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_resumen.add_theme_constant_override("separation", 4)
	_contenido.add_child(panel_resumen)
	_agregar_titulo_detalle(panel_resumen, "Última expedición")
	var estado_resumen := Label.new()
	estado_resumen.name = "ExpeditionSummaryState"
	estado_resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	estado_resumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var manager := get_tree().get_first_node_in_group("zone_manager")
	var resumen_variant: Variant = manager.call("obtener_resumen_expedicion") if is_instance_valid(manager) and manager.has_method("obtener_resumen_expedicion") else {}
	if resumen_variant is Dictionary and not (resumen_variant as Dictionary).is_empty():
		var resumen := resumen_variant as Dictionary
		var ciclo := str(resumen.get("estado_ciclo", ""))
		var estado_texto := "En curso" if ciclo == "en_curso" else "En pausa" if ciclo == "pausada" else "Completada" if ciclo == "completada" else "Sin estado"
		var hitos_variant: Variant = resumen.get("hitos", [])
		var hallazgos_variant: Variant = resumen.get("hallazgos", [])
		var hitos_cantidad := (hitos_variant as Array).size() if hitos_variant is Array else 0
		var hallazgos_cantidad := (hallazgos_variant as Array).size() if hallazgos_variant is Array else 0
		var objetivo := str(resumen.get("objetivo_id", "Sin objetivo elegido"))
		var carga_variant: Variant = resumen.get("carga_preparada", [])
		var carga_cantidad := (carga_variant as Array).size() if carga_variant is Array else 0
		estado_resumen.text = "Estado: %s\nObjetivo: %s\nHitos: %d · Hallazgos: %d\nEquipo planificado: %d tipos" % [estado_texto, objetivo, hitos_cantidad, hallazgos_cantidad, carga_cantidad]
	else:
		estado_resumen.text = "Todavía no hay expediciones registradas."
	panel_resumen.add_child(estado_resumen)
	_construir_preparacion_equipo_expedicion(panel_resumen)


## Muestra el equipo real disponible y permite guardar una selección de carga.
## No retira ni duplica objetos: registra una planificación contrastada con el inventario.
func _construir_preparacion_equipo_expedicion(contenedor: VBoxContainer) -> void:
	var separador := HSeparator.new()
	contenedor.add_child(separador)
	_agregar_titulo_detalle(contenedor, "Preparar equipo")
	_agregar_texto_detalle(contenedor, "Marca los objetos de tu inventario que planeas llevar. La selección se valida al guardarla; los objetos permanecen en tu inventario.")
	if not is_instance_valid(_inventario):
		_agregar_texto_detalle(contenedor, "No se pudo consultar el inventario del jugador.")
		return

	var equipo_actual := _inventario.obtener_equipamiento()
	if not equipo_actual.is_empty():
		_agregar_texto_detalle(contenedor, "Equipo equipado")
		for slot_variant in equipo_actual.keys():
			var slot := str(slot_variant)
			var objeto_variant: Variant = equipo_actual.get(slot_variant, {})
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			if objeto.is_empty():
				continue
			var nombre := str(objeto.get("nombre", objeto.get("item_id", objeto.get("id", "Objeto"))))
			_agregar_texto_detalle(contenedor, "%s: %s" % [slot.capitalize(), nombre])

	var disponibles := _obtener_resumen_inventario_expedicion()
	var preparados_variant: Variant = GameState.world_state.flags.get("expedicion_carga_preparada", [])
	var preparados: Dictionary = {}
	if preparados_variant is Array:
		for entrada_variant in preparados_variant as Array:
			if not entrada_variant is Dictionary:
				continue
			var entrada := entrada_variant as Dictionary
			var item_id := str(entrada.get("item_id", "")).strip_edges()
			if not item_id.is_empty():
				preparados[item_id] = int(entrada.get("cantidad", 0))
	_seleccion_equipo_expedicion.clear()
	var ids: Array[String] = []
	for clave in disponibles.keys():
		ids.append(str(clave))
	ids.sort()
	if ids.is_empty():
		_agregar_texto_detalle(contenedor, "No hay objetos disponibles en la mochila.")
	else:
		_agregar_texto_detalle(contenedor, "Objetos disponibles")
		for item_id in ids:
			var datos: Dictionary = disponibles[item_id]
			var cantidad := int(datos.get("cantidad", 0))
			var check := CheckBox.new()
			check.text = "%s · %d" % [str(datos.get("nombre", item_id)), cantidad]
			check.button_pressed = preparados.has(item_id) and int(preparados[item_id]) > 0
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			check.toggled.connect(_al_cambiar_seleccion_equipo_expedicion.bind(item_id))
			contenedor.add_child(check)
			_seleccion_equipo_expedicion[item_id] = check.button_pressed
	var boton_guardar := _agregar_boton_detalle(
		contenedor,
		"Guardar preparación de equipo",
		_guardar_preparacion_equipo_expedicion
	)
	boton_guardar.name = "SaveExpeditionLoadout"
	var estado_carga := Label.new()
	estado_carga.name = "ExpeditionLoadoutState"
	estado_carga.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cantidad_preparada := preparados.size()
	estado_carga.text = "Preparación guardada: %d tipos de objeto." % cantidad_preparada if cantidad_preparada > 0 else "Aún no has guardado una preparación."
	contenedor.add_child(estado_carga)


func _obtener_resumen_inventario_expedicion() -> Dictionary:
	var resultado: Dictionary = {}
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return resultado
	for objeto_variant in _inventario.runtime.state.items:
		if not objeto_variant is Dictionary:
			continue
		var objeto := objeto_variant as Dictionary
		if objeto.is_empty() or bool(objeto.get("es_ejemplar", false)):
			continue
		var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		if item_id.is_empty():
			continue
		var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
		if not resultado.has(item_id):
			var canonico := _world_items.buscar_item_por_id(item_id)
			var nombre := str(objeto.get("nombre", canonico.get("nombre", item_id)))
			resultado[item_id] = {"nombre": nombre, "cantidad": 0}
		var datos: Dictionary = resultado[item_id]
		datos["cantidad"] = int(datos.get("cantidad", 0)) + cantidad
		resultado[item_id] = datos
	return resultado


func _al_cambiar_seleccion_equipo_expedicion(marcado: bool, item_id: String) -> void:
	_seleccion_equipo_expedicion[item_id] = marcado


func _guardar_preparacion_equipo_expedicion() -> bool:
	if not is_instance_valid(_inventario):
		return false
	var disponibles := _obtener_resumen_inventario_expedicion()
	var carga: Array[Dictionary] = []
	for item_id_variant in _seleccion_equipo_expedicion.keys():
		var item_id := str(item_id_variant)
		if not bool(_seleccion_equipo_expedicion[item_id]):
			continue
		if not disponibles.has(item_id):
			Events.notification_pushed.emit("El inventario cambió. Revisa la preparación antes de guardarla.")
			return false
		var datos: Dictionary = disponibles[item_id]
		var cantidad := int(datos.get("cantidad", 0))
		if cantidad <= 0:
			return false
		carga.append({"item_id": item_id, "cantidad": cantidad})
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("preparar_carga_expedicion"):
		Events.notification_pushed.emit("No se pudo guardar la preparación de equipo.")
		return false
	if not bool(zone_manager.call("preparar_carga_expedicion", carga)):
		Events.notification_pushed.emit("No se pudo guardar la preparación de equipo.")
		return false
	Events.notification_pushed.emit("Preparación de equipo guardada.")
	return true


func _iniciar_bosque_con_preparacion() -> void:
	if not _guardar_preparacion_equipo_expedicion():
		return
	_emitir_solicitud_destino_viaje("bioma_bosque")


## Vincula una misión activa con la próxima salida al Bosque.
## Solo ofrece misiones con objetivos de descubrimiento o estudio aún pendientes.
func _construir_misiones_expedicion(contenedor: VBoxContainer) -> void:
	_agregar_titulo_detalle(contenedor, "Preparar según una misión")
	var mission_manager := get_tree().root.get_node_or_null("MissionManager")
	if mission_manager == null or not mission_manager.has_method("obtener_misiones_activas"):
		_agregar_texto_detalle(contenedor, "No hay misiones de exploración disponibles.")
		return

	var tipos_exploracion := [
		"descubrir_bioma",
		"descubrir_ecosistema",
		"descubrir_habitat",
		"avistar_criatura",
		"estudiar_criatura"
	]
	var disponibles := 0
	for mision_variant in mission_manager.call("obtener_misiones_activas"):
		if not mision_variant is Dictionary:
			continue
		var mision := mision_variant as Dictionary
		var mision_id := str(mision.get("id", "")).strip_edges()
		if mision_id.is_empty():
			continue
		var objetivos_variant: Variant = mision.get("objetivos", [])
		if not objetivos_variant is Array:
			continue
		var objetivos_pendientes: Array[String] = []
		for objetivo_variant in objetivos_variant as Array:
			if not objetivo_variant is Dictionary:
				continue
			var objetivo := objetivo_variant as Dictionary
			var tipo := str(objetivo.get("tipo", "")).strip_edges().to_lower()
			if tipo not in tipos_exploracion or bool(objetivo.get("completado", false)):
				continue
			var progreso := int(objetivo.get("progreso", 0))
			var requerido := maxi(1, int(objetivo.get("cantidad_requerida", 1)))
			objetivos_pendientes.append("%s (%d/%d)" % [
				str(objetivo.get("descripcion", tipo)),
				progreso,
				requerido
			])
		if objetivos_pendientes.is_empty():
			continue
		disponibles += 1
		_agregar_texto_detalle(contenedor, str(mision.get("nombre", "Misión")) + "\n" + "\n".join(objetivos_pendientes))
		_agregar_boton_detalle(
			contenedor,
			"Preparar salida con esta misión",
			_preparar_expedicion_mision.bind(mision_id)
		)
	if disponibles == 0:
		_agregar_texto_detalle(contenedor, "Acepta una misión con objetivos de descubrimiento, avistamiento o estudio para planificarla aquí.")


func _preparar_expedicion_mision(mision_id: String) -> void:
	if not _guardar_preparacion_equipo_expedicion():
		return
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("preparar_objetivo_expedicion"):
		return
	if not bool(zone_manager.call("preparar_objetivo_expedicion", "mision:" + mision_id)):
		return
	_emitir_solicitud_destino_viaje("bioma_bosque")


func _emitir_solicitud_destino_viaje(destino_id: String) -> void:
	# La navegación marítima queda desactivada temporalmente mientras se pule.
	if destino_id == "bioma_mar":
		return
	cerrar_interfaz()
	solicitar_destino_viaje.emit(destino_id)


func _construir_taberna() -> void:

	var layout := _crear_selector_edificio(142.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	lista.columns = 1
	var grupo := ButtonGroup.new()
	var detalle := layout["detail_content"] as VBoxContainer
	_agregar_opcion_selector(lista, "Sala común", true, _mostrar_detalle_taberna.bind("sala", detalle), grupo)
	_agregar_opcion_selector(lista, "Voces de Torres", false, _mostrar_detalle_taberna.bind("voces", detalle), grupo)
	_mostrar_detalle_taberna("sala", detalle)


func _mostrar_detalle_taberna(seccion: String, detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)
	if seccion == "voces":
		_agregar_titulo_detalle(detalle, "Voces de Torres")
		var conocidos := 0
		for nodo in get_tree().get_nodes_in_group("torres_game_npc"):
			if not is_instance_valid(nodo) or not nodo is Creature:
				continue
			var npc := nodo as Creature
			if not npc.is_alive:
				continue
			var nombre := npc.get_nombre_visual().strip_edges()
			if nombre.is_empty():
				continue
			var linea := Label.new()
			linea.text = nombre
			linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detalle.add_child(linea)
			conocidos += 1
		if conocidos == 0:
			_agregar_texto_detalle(detalle, "Todavía no hay viajeros conocidos para registrar.")
		else:
			_agregar_texto_detalle(detalle, "%d habitantes" % conocidos)
	else:
		_agregar_titulo_detalle(detalle, "Sala común")



func _construir_escuela() -> void:

	var layout := _crear_selector_edificio(142.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	lista.columns = 1
	var grupo := ButtonGroup.new()
	var detalle := layout["detail_content"] as VBoxContainer
	var materias := [
		{"id":"exploracion", "nombre":"Exploración"},
		{"id":"botanica", "nombre":"Botánica"},
		{"id":"oficios", "nombre":"Oficios"}
	]
	for materia in materias:
		_agregar_opcion_selector(lista, str(materia.nombre), materia.id == "exploracion", _mostrar_leccion_escuela.bind(str(materia.id), detalle), grupo)
	_mostrar_leccion_escuela("exploracion", detalle)


func _mostrar_leccion_escuela(materia: String, detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)

	match materia:
		"botanica":
			_agregar_titulo_detalle(detalle, "Botánica")
			_agregar_texto_detalle(detalle, "Siembra, riega y cosecha en el Vivero. Procesa materiales en el Herbolario.")
		"oficios":
			_agregar_titulo_detalle(detalle, "Oficios")
			_agregar_texto_detalle(detalle, "Forja: repara herramientas. Carpintería: encarga muebles.")
		_:
			_agregar_titulo_detalle(detalle, "Exploración")
			_agregar_texto_detalle(detalle, "Prepara tus Garumis y consulta rutas en el Gremio de Aventureros.")



func _agregar_texto_detalle(contenedor: VBoxContainer, texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contenedor.add_child(etiqueta)


func _construir_clinica() -> void:

	var layout := _crear_selector_edificio(150.0, 250.0)
	var lista := layout["list_content"] as GridContainer
	lista.columns = 1
	var grupo_selector := ButtonGroup.new()
	var detalle := layout["detail_content"] as VBoxContainer
	_agregar_opcion_selector(lista, "Tratamiento", _seccion_clinica == "basico", _seleccionar_tratamiento_clinica.bind("basico", detalle), grupo_selector)
	_agregar_opcion_selector(lista, "Recuperación", _seccion_clinica == "completo", _seleccionar_tratamiento_clinica.bind("completo", detalle), grupo_selector)
	_mostrar_detalle_clinica(_seccion_clinica, detalle)


func _seleccionar_tratamiento_clinica(tipo: String, detalle: VBoxContainer) -> void:
	_seccion_clinica = tipo
	_mostrar_detalle_clinica(tipo, detalle)


func _mostrar_detalle_clinica(tipo: String, detalle: VBoxContainer) -> void:
	_limpiar_detalle(detalle)
	_agregar_titulo_detalle(detalle, "Estado de salud")
	if not is_instance_valid(_jugador) or not bool(_jugador.get("is_alive")):
		var sin_jugador := Label.new()
		sin_jugador.text = "No se encontró un paciente disponible."
		detalle.add_child(sin_jugador)
		return
	var vida := int(_jugador.get("health"))
	var vida_maxima := maxi(1, int(_jugador.get("max_health")))
	var mana := int(_jugador.get("mana"))
	var mana_maximo := maxi(1, int(_jugador.get("max_mana")))
	var estado := Label.new()
	estado.text = "Salud · %d / %d\nEterium · %d / %d" % [vida, vida_maxima, mana, mana_maximo]
	estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(estado)
	var salud := ProgressBar.new()
	salud.min_value = 0
	salud.max_value = vida_maxima
	salud.value = vida
	salud.show_percentage = false
	detalle.add_child(salud)
	PIXEL_UI_THEME.apply(salud, false)
	var eterium := ProgressBar.new()
	eterium.min_value = 0
	eterium.max_value = mana_maximo
	eterium.value = mana
	eterium.show_percentage = false
	detalle.add_child(eterium)
	PIXEL_UI_THEME.apply(eterium, false)
	var costo := PRECIO_CLINICA_BASICA
	var necesita_salud := vida < vida_maxima
	var necesita_eterium := mana < mana_maximo
	if tipo == "completo":
		costo = PRECIO_CLINICA_COMPLETA
		_agregar_boton_detalle(detalle, "Completa · %d" % costo, _aplicar_tratamiento_clinica.bind(true), not (necesita_salud or necesita_eterium) or GameState.obtener_dinero() < costo)
	else:
		_agregar_boton_detalle(detalle, "Salud · %d" % costo, _aplicar_tratamiento_clinica.bind(false), not necesita_salud or GameState.obtener_dinero() < costo)


func _aplicar_tratamiento_clinica(completo: bool) -> void:
	if not is_instance_valid(_jugador) or not bool(_jugador.get("is_alive")):
		_mostrar_estado("No hay un paciente disponible.")
		return
	var vida := int(_jugador.get("health"))
	var vida_maxima := maxi(1, int(_jugador.get("max_health")))
	var mana := int(_jugador.get("mana"))
	var mana_maximo := maxi(1, int(_jugador.get("max_mana")))
	var costo := PRECIO_CLINICA_COMPLETA if completo else PRECIO_CLINICA_BASICA
	if vida >= vida_maxima and (not completo or mana >= mana_maximo):
		_mostrar_estado("No necesitas tratamiento.")
		return
	if GameState.obtener_dinero() < costo or not GameState.modificar_dinero(-costo):
		_mostrar_estado("No tienes suficientes monedas.")
		return
	if vida < vida_maxima and _jugador.has_method("heal"):
		_jugador.call("heal", vida_maxima if completo else maxi(1, ceili(float(vida_maxima - vida) * 0.5)))
	if completo and mana < mana_maximo and _jugador.has_method("restaurar_eterium"):
		_jugador.call("restaurar_eterium", mana_maximo - mana)
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_mostrar_estado("Tratamiento completado. Ya puedes volver a la aventura.")
	_actualizar()


func _emitir_solicitud_expedicion_saltus() -> void:
	cerrar_interfaz()
	solicitar_expedicion_saltus.emit()


func _emitir_solicitud_expedicion_abismo() -> void:
	cerrar_interfaz()
	solicitar_expedicion_abismo.emit()


func _emitir_solicitud_exploracion_3d() -> void:
	cerrar_interfaz()
	solicitar_exploracion_3d.emit()


func _primera_expedicion_finalizada() -> bool:
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("_primera_expedicion_finalizada"):
		return false
	return bool(zone_manager.call("_primera_expedicion_finalizada"))


func _construir_menu_cuartel() -> void:
	_agregar_opcion_menu_cuartel(
		"Licencias",
		"",
		"cuartel_licencia"
	)
	_agregar_opcion_menu_cuartel(
		"Arsenal",
		"",
		"cuartel_armas"
	)
	_agregar_opcion_menu_cuartel(
		"Entrenamiento",
		"",
		"cuartel_entrenamiento"
	)


func _agregar_opcion_menu_cuartel(titulo: String, descripcion: String, destino: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var estilo: StyleBoxTexture = PIXEL_UI_THEME.button_surface_style()
	if estilo != null:
		panel.add_theme_stylebox_override("panel", estilo)
	_contenido.add_child(panel)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 4)
	panel.add_child(columna)
	var encabezado := Label.new()
	encabezado.text = titulo
	encabezado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	encabezado.add_theme_font_size_override("font_size", 14)
	columna.add_child(encabezado)
	if not descripcion.is_empty():
		var detalle := Label.new()
		detalle.text = descripcion
		detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		columna.add_child(detalle)
	var boton := Button.new()
	boton.text = "Abrir"
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_abrir_seccion_cuartel.bind(destino))
	columna.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _abrir_seccion_cuartel(destino: String) -> void:
	_tipo = destino
	_actualizar()


func _volver_menu_cuartel() -> void:
	_tipo = "cuartel"
	_actualizar()


func _construir_cuartel_licencia() -> void:
	var licencia := bool(GameState.world_state.flags.get("licencia_espadas", false))
	if licencia:
		_agregar_texto("Licencia concedida.")
		return
	var solicitar := Button.new()
	solicitar.text = "Solicitar licencia · %d monedas" % PRECIO_LICENCIA_ESPADA
	solicitar.disabled = GameState.obtener_dinero() < PRECIO_LICENCIA_ESPADA
	solicitar.pressed.connect(_solicitar_licencia)
	_contenido.add_child(solicitar)
	PIXEL_UI_THEME.apply(solicitar, false)


func _construir_cuartel_armas() -> void:
	var layout := _crear_selector_edificio(220.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer
	lista.columns = 2
	var grupo := ButtonGroup.new()
	var armas := _obtener_catalogo_armas_cuartel()
	if armas.is_empty():
		var aviso := Label.new()
		aviso.text = "El catálogo de armas no está disponible."
		aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(aviso)
		return

	var seleccion_valida := false
	for arma in armas:
		var item_id := str(arma.get("id", ""))
		var seleccionado := item_id == _arma_seleccionada
		seleccion_valida = seleccion_valida or seleccionado
		var objeto_icono := _world_items.buscar_item_por_id(item_id) if is_instance_valid(_world_items) else {"nombre": str(arma.get("nombre", ""))}
		var boton := MENU_LAYOUT.crear_boton_sprite(ITEM_ICON_RESOLVER.obtener_icono(objeto_icono), seleccionado, Vector2(64, 64))
		boton.button_group = grupo
		boton.pressed.connect(_seleccionar_arma.bind(item_id))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
	if not seleccion_valida:
		_arma_seleccionada = str(armas[0].get("id", ""))
		if lista.get_child_count() > 0:
			(lista.get_child(0) as Button).button_pressed = true
	_mostrar_detalle_arma(detalle, armas)
func _seleccionar_arma(item_id: String) -> void:
	_arma_seleccionada = item_id
	_actualizar()


func _mostrar_detalle_arma(detalle: VBoxContainer, armas: Array[Dictionary]) -> void:
	_limpiar_detalle(detalle)
	var definicion: Dictionary = {}
	for arma in armas:
		if str(arma.get("id", "")) == _arma_seleccionada:
			definicion = arma
			break
	if definicion.is_empty():
		return
	var objeto: Dictionary = _world_items.buscar_item_por_id(_arma_seleccionada) if is_instance_valid(_world_items) else {"nombre": str(definicion.get("nombre", ""))}
	var icono := TextureRect.new()
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(objeto)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.custom_minimum_size = Vector2(0, 150)
	detalle.add_child(icono)
	_agregar_titulo_detalle(detalle, str(definicion.get("nombre", "Arma")))
	var precio := int(definicion.get("precio", 0))
	var info := Label.new()
	info.text = "%d monedas" % precio
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(info)
	var tiene_licencia := bool(GameState.world_state.flags.get("licencia_espadas", false))
	if not tiene_licencia:
		_agregar_texto_detalle_bloqueado(detalle, "Requiere licencia de espadas.")
	else:
		_agregar_boton_detalle(
			detalle,
			"Comprar",
			Callable(self, "_comprar_arma").bind(_arma_seleccionada, precio),
			GameState.obtener_dinero() < precio or not is_instance_valid(_world_items) or not is_instance_valid(_inventario)
		)


func _construir_cuartel_entrenamiento() -> void:
	if not is_instance_valid(_jugador):
		_agregar_texto("Jugador no disponible.")
		return

	var combate := _crear_seccion_entrenamiento("COMBATE")
	_agregar_opcion_entrenamiento(combate, "Zlish", _iniciar_entrenamiento_zlish)
	_agregar_opcion_entrenamiento(combate, "Flaxis", _iniciar_entrenamiento_criatura.bind("flaxis"))
	_agregar_opcion_entrenamiento(combate, "Dramarias", _iniciar_entrenamiento_criatura.bind("dramarias"))
	_agregar_opcion_entrenamiento(combate, "Maniquí", _iniciar_entrenamiento_manqui)
	_agregar_opcion_entrenamiento(combate, "Oleadas", _iniciar_entrenamiento_oleadas)

	var agilidad := _crear_seccion_entrenamiento("AGILIDAD")
	_agregar_opcion_entrenamiento(agilidad, "Básico", _iniciar_parkour.bind("basico"))
	_agregar_opcion_entrenamiento(agilidad, "Técnico", _iniciar_parkour.bind("tecnico"))
	_agregar_opcion_entrenamiento(agilidad, "Avanzado", _iniciar_parkour.bind("avanzado"))


func _crear_seccion_entrenamiento(titulo: String) -> GridContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(panel, false)
	var superficie := PIXEL_UI_THEME.floating_surface_style()
	if superficie != null:
		panel.add_theme_stylebox_override("panel", superficie)
	_contenido.add_child(panel)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 10)
	margen.add_theme_constant_override("margin_top", 8)
	margen.add_theme_constant_override("margin_right", 10)
	margen.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.add_child(columna)

	var encabezado := Label.new()
	encabezado.text = titulo
	encabezado.add_theme_font_size_override("font_size", 13)
	encabezado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.add_child(encabezado)

	var opciones := GridContainer.new()
	opciones.columns = 3
	opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opciones.add_theme_constant_override("h_separation", 8)
	opciones.add_theme_constant_override("v_separation", 6)
	columna.add_child(opciones)
	return opciones


func _agregar_opcion_entrenamiento(contenedor: GridContainer, titulo: String, accion: Callable) -> void:
	var boton := Button.new()
	boton.text = titulo
	boton.custom_minimum_size = Vector2(0, 54)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	boton.pressed.connect(accion)
	contenedor.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _iniciar_entrenamiento_zlish() -> void:
	if not is_instance_valid(_jugador):
		_mostrar_estado("Jugador no disponible.")
		return
	if get_tree().get_first_node_in_group("barracks_training_session") != null:
		_mostrar_estado("Ya hay un entrenamiento en curso.")
		return
	var sesion := BARRACKS_TRAINING_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(sesion):
		_mostrar_estado("No se pudo iniciar el combate.")
		return
	get_tree().root.add_child(sesion)
	if not bool(await sesion.call("iniciar_zlish", _jugador)):
		sesion.queue_free()
		_mostrar_estado("No se pudo preparar el combate contra el Zlish.")
		return
	cerrar_interfaz()


func _iniciar_parkour(curso_id: String) -> void:
	if not is_instance_valid(_jugador) or not _jugador is Player:
		_mostrar_estado("Jugador no disponible para el entrenamiento lateral.")
		return
	if get_tree().get_first_node_in_group("barracks_training_session") != null:
		_mostrar_estado("Ya hay un entrenamiento en curso.")
		return
	var sesion := BARRACKS_PARKOUR_SESSION_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(sesion):
		_mostrar_estado("No se pudo iniciar el circuito de agilidad.")
		return
	get_tree().root.add_child(sesion)
	if not bool(await sesion.call("iniciar_parkour", _jugador, curso_id)):
		sesion.queue_free()
		_mostrar_estado("No se pudo preparar el circuito de Saltus.")
		return
	cerrar_interfaz()


func _iniciar_entrenamiento_criatura(especie_id: String) -> void:
	if not is_instance_valid(_jugador):
		_mostrar_estado("Jugador no disponible.")
		return
	if get_tree().get_first_node_in_group("barracks_training_session") != null:
		_mostrar_estado("Ya hay un entrenamiento en curso.")
		return
	var sesion := BARRACKS_TRAINING_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(sesion):
		_mostrar_estado("No se pudo iniciar el combate.")
		return
	get_tree().root.add_child(sesion)
	if not bool(await sesion.call("iniciar_criatura", _jugador, especie_id)):
		sesion.queue_free()
		_mostrar_estado("No se pudo preparar el combate.")
		return
	cerrar_interfaz()


func _iniciar_entrenamiento_manqui() -> void:
	_iniciar_sesion_especial("iniciar_manqui", "No se pudo preparar el maniquí.")


func _iniciar_entrenamiento_oleadas() -> void:
	_iniciar_sesion_especial("iniciar_oleadas", "No se pudieron preparar las oleadas.")


func _iniciar_sesion_especial(metodo: String, error_texto: String) -> void:
	if not is_instance_valid(_jugador):
		_mostrar_estado("Jugador no disponible.")
		return
	if get_tree().get_first_node_in_group("barracks_training_session") != null:
		_mostrar_estado("Ya hay un entrenamiento en curso.")
		return
	var sesion := BARRACKS_TRAINING_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(sesion):
		_mostrar_estado("No se pudo iniciar el entrenamiento.")
		return
	get_tree().root.add_child(sesion)
	if not bool(await sesion.call(metodo, _jugador)):
		sesion.queue_free()
		_mostrar_estado(error_texto)
		return
	cerrar_interfaz()


func _solicitar_licencia() -> void:
	if not GameState.modificar_dinero(-PRECIO_LICENCIA_ESPADA):
		_mostrar_estado("No tienes suficientes monedas.")
		return
	GameState.world_state.flags["licencia_espadas"] = true
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_mostrar_estado("Licencia de espadas concedida y guardada en esta partida.")
	_actualizar()


func _agregar_boton_arma(nombre: String, item_id: String, precio: int) -> void:
	var fila := HBoxContainer.new()
	_contenido.add_child(fila)
	var etiqueta := Label.new()
	etiqueta.text = "%s · %d monedas" % [nombre, precio]
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(etiqueta)
	var boton := Button.new()
	boton.text = "Comprar"
	boton.disabled = GameState.obtener_dinero() < precio or not is_instance_valid(_world_items)
	boton.pressed.connect(_comprar_arma.bind(item_id, precio))
	fila.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _agregar_texto_detalle_bloqueado(detalle: VBoxContainer, texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle.add_child(etiqueta)


func _comprar_arma(item_id: String, precio: int) -> void:
	if not bool(GameState.world_state.flags.get("licencia_espadas", false)) or not is_instance_valid(_world_items) or not is_instance_valid(_inventario):
		return
	var objeto := _world_items.buscar_item_por_id(item_id)
	if objeto.is_empty():
		_mostrar_estado("El arma no está disponible en el catálogo.")
		return
	if not GameState.modificar_dinero(-precio):
		_mostrar_estado("No tienes suficientes monedas.")
		return
	objeto["cantidad"] = 1
	if not _inventario.agregar_objeto_desde_ui(objeto):
		GameState.modificar_dinero(precio)
		_mostrar_estado("No tienes espacio en el inventario. Se revirtió el pago.")
		return
	# La compra modifica inventario y dinero de la partida local.
	# Guardamos ambos inmediatamente para que el arma no se pierda al salir.
	GameState.call_deferred("_ejecutar_guardado_rapido")
	_mostrar_estado("Compraste %s." % str(objeto.get("nombre", "el arma")))
	_actualizar()


func _contar_item(item_id: String) -> int:
	if not is_instance_valid(_inventario):
		return 0
	var total := 0
	for objeto_variant in _inventario.runtime.state.items:
		if not objeto_variant is Dictionary:
			continue
		var objeto := objeto_variant as Dictionary
		if bool(objeto.get("es_ejemplar", false)) or not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty():
			continue
		var identidad := str(objeto.get("item_id", "")).strip_edges()
		if identidad.is_empty():
			identidad = str(objeto.get("id", "")).strip_edges()
		if identidad == item_id:
			total += maxi(1, int(objeto.get("cantidad", 1)))
	return total


func _consumir_item_total(item_id: String, cantidad: int) -> bool:
	if not is_instance_valid(_inventario) or cantidad <= 0 or _contar_item(item_id) < cantidad:
		return false
	var restante := cantidad
	for indice in range(_inventario.runtime.state.items.size()):
		if restante <= 0:
			break
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		if objeto.is_empty() or bool(objeto.get("es_ejemplar", false)) or not str(objeto.get("ejemplar_id", "")).strip_edges().is_empty():
			continue
		var identidad := str(objeto.get("item_id", "")).strip_edges()
		if identidad.is_empty():
			identidad = str(objeto.get("id", "")).strip_edges()
		if identidad != item_id:
			continue
		var disponible := maxi(1, int(objeto.get("cantidad", 1)))
		var retirar := mini(restante, disponible)
		if not _inventario.quitar_cantidad_desde_ui(indice, retirar):
			return false
		restante -= retirar
	return restante == 0


func _buscar_slot_item(item_id: String) -> int:
	if not is_instance_valid(_inventario):
		return -1
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		if str(objeto.get("item_id", objeto.get("id", ""))) == item_id and not objeto.is_empty():
			return indice
	return -1


func _agregar_texto(texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_contenido.add_child(etiqueta)


func _mostrar_estado(texto: String) -> void:
	if is_instance_valid(_estado):
		_estado.text = texto
		Events.notification_pushed.emit(texto)


func cerrar_interfaz() -> void:
	if is_instance_valid(_jugador):
		_jugador.set_physics_process(_jugador_fisica_previa)
		_jugador.set_process_input(_jugador_input_previo)
		_jugador.set_process_unhandled_input(_jugador_unhandled_previo)
	if is_in_group("modal_ui"):
		remove_from_group("modal_ui")
	if is_instance_valid(_panel) and is_instance_valid(_fondo):
		MENU_MOTION.ocultar(_panel, _fondo, null, Callable(self, "queue_free"))
	else:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cerrar_interfaz()
		get_viewport().set_input_as_handled()


func _construir_registro_riesgo() -> void:
	_estado.visible = false
	var barra := HBoxContainer.new()
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_theme_constant_override("separation", 6)
	_contenido.add_child(barra)

	var filtro := LineEdit.new()
	filtro.placeholder_text = "Buscar especie..."
	filtro.clear_button_enabled = true
	filtro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filtro.custom_minimum_size = Vector2(0, 34)
	filtro.text_changed.connect(_filtrar_catalogo_riesgo)
	barra.add_child(filtro)

	var actualizar := Button.new()
	actualizar.text = "↻"
	actualizar.tooltip_text = "Actualizar registro"
	actualizar.custom_minimum_size = Vector2(40, 34)
	actualizar.pressed.connect(_solicitar_catalogo_riesgo)
	barra.add_child(actualizar)
	PIXEL_UI_THEME.apply(actualizar, false)

	var resumen := HBoxContainer.new()
	resumen.name = "ResumenCatalogoRiesgo"
	resumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resumen.add_theme_constant_override("separation", 6)
	_contenido.add_child(resumen)

	var columnas := HBoxContainer.new()
	columnas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columnas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columnas.add_theme_constant_override("separation", 10)
	_contenido.add_child(columnas)

	var panel_catalogo := PanelContainer.new()
	panel_catalogo.custom_minimum_size = Vector2(560, 0)
	panel_catalogo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_catalogo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_aplicar_fondo_seccion_boton(panel_catalogo)
	columnas.add_child(panel_catalogo)

	var margen_catalogo := MarginContainer.new()
	margen_catalogo.add_theme_constant_override("margin_left", 8)
	margen_catalogo.add_theme_constant_override("margin_top", 8)
	margen_catalogo.add_theme_constant_override("margin_right", 8)
	margen_catalogo.add_theme_constant_override("margin_bottom", 8)
	panel_catalogo.add_child(margen_catalogo)

	var scroll_lista := ScrollContainer.new()
	scroll_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_catalogo.add_child(scroll_lista)

	_lista_riesgo = GridContainer.new()
	_lista_riesgo.columns = 3
	_lista_riesgo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_riesgo.add_theme_constant_override("h_separation", 7)
	_lista_riesgo.add_theme_constant_override("v_separation", 7)
	scroll_lista.add_child(_lista_riesgo)

	var panel_detalle := PanelContainer.new()
	panel_detalle.custom_minimum_size = Vector2(245, 0)
	panel_detalle.size_flags_horizontal = Control.SIZE_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_aplicar_fondo_seccion_boton(panel_detalle)
	columnas.add_child(panel_detalle)

	var margen_detalle := MarginContainer.new()
	margen_detalle.add_theme_constant_override("margin_left", 10)
	margen_detalle.add_theme_constant_override("margin_top", 10)
	margen_detalle.add_theme_constant_override("margin_right", 10)
	margen_detalle.add_theme_constant_override("margin_bottom", 10)
	panel_detalle.add_child(margen_detalle)

	_detalle_riesgo = VBoxContainer.new()
	_detalle_riesgo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle_riesgo.add_theme_constant_override("separation", 6)
	margen_detalle.add_child(_detalle_riesgo)

	_solicitar_catalogo_riesgo()

func _solicitar_catalogo_riesgo() -> void:
	if _request_id_riesgo_catalogo >= 0:
		return
	if not SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_riesgo):
		SupabaseClient.request_completed.connect(_al_respuesta_catalogo_riesgo)
	if _registros_riesgo.is_empty():
		_mostrar_mensaje_detalle_riesgo("Consultando el registro del Consejo...")
	_request_id_riesgo_catalogo = SupabaseClient.get_rest(
		"v_ipc_catalogo_publico",
		"select=criatura_id,nombre,descripcion,habitat,nivel,estado_clasificacion,confianza,etiquetas,resumen_publico,ultima_revision_at,nivel_denominacion,nivel_criterio,nivel_respuesta&order=nombre.asc"
	)
	if _request_id_riesgo_catalogo < 0 and _registros_riesgo.is_empty():
		_mostrar_mensaje_detalle_riesgo("No se pudo iniciar la consulta del registro de criaturas.")


func _al_respuesta_catalogo_riesgo(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if request_id != _request_id_riesgo_catalogo:
		return
	_request_id_riesgo_catalogo = -1
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		_mostrar_mensaje_detalle_riesgo("No se pudo cargar el registro de criaturas. Comprueba la conexión e inténtalo de nuevo.")
		return
	var datos: Variant = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not datos is Array:
		_mostrar_mensaje_detalle_riesgo("Supabase devolvió un registro de criaturas con formato inválido.")
		return
	_registros_riesgo.clear()
	for valor in datos:
		if valor is Dictionary:
			_registros_riesgo.append(valor)
	if _registros_riesgo.is_empty():
		_mostrar_mensaje_detalle_riesgo("No hay especies disponibles en el registro.")
		return
	_actualizar_lista_catalogo_riesgo()


func _filtrar_catalogo_riesgo(texto: String) -> void:
	_filtro_riesgo = texto.strip_edges().to_lower()
	_actualizar_lista_catalogo_riesgo()


func _actualizar_lista_catalogo_riesgo() -> void:
	if not is_instance_valid(_lista_riesgo):
		return
	for hijo in _lista_riesgo.get_children():
		hijo.queue_free()

	var grupo := ButtonGroup.new()
	var primera_id := ""
	var coincidencias := 0
	var clasificadas := 0
	var no_determinadas := 0
	var en_revision := 0

	for registro in _registros_riesgo:
		var estado_registro := str(registro.get("estado_clasificacion", "no_determinado"))
		match estado_registro:
			"clasificado": clasificadas += 1
			"en_revision": en_revision += 1
			_: no_determinadas += 1

		var nombre := str(registro.get("nombre", "Criatura"))
		if not _filtro_riesgo.is_empty() and not nombre.to_lower().contains(_filtro_riesgo):
			continue
		var id := str(registro.get("criatura_id", ""))
		if primera_id.is_empty():
			primera_id = id
		coincidencias += 1

		var nivel := str(registro.get("nivel", ""))
		var grado := nivel if estado_registro == "clasificado" and not nivel.is_empty() else "—"
		if estado_registro == "en_revision":
			grado = "REV."

		var boton := Button.new()
		boton.custom_minimum_size = Vector2(0, 132)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		boton.toggle_mode = true
		boton.button_group = grupo
		boton.button_pressed = id == _criatura_riesgo_seleccionada
		boton.pressed.connect(_seleccionar_criatura_riesgo.bind(id))
		_lista_riesgo.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)

		var tarjeta := VBoxContainer.new()
		tarjeta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tarjeta.offset_left = 5.0
		tarjeta.offset_top = 4.0
		tarjeta.offset_right = -5.0
		tarjeta.offset_bottom = -4.0
		tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tarjeta.alignment = BoxContainer.ALIGNMENT_CENTER
		tarjeta.add_theme_constant_override("separation", 2)
		boton.add_child(tarjeta)

		var imagen := TextureRect.new()
		imagen.custom_minimum_size = Vector2(0, 78)
		imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ruta_sprite := str(RIESGO_SPRITES.get(nombre, ""))
		if not ruta_sprite.is_empty() and ResourceLoader.exists(ruta_sprite):
			imagen.texture = load(ruta_sprite) as Texture2D
			tarjeta.add_child(imagen)
		else:
			var iniciales := Label.new()
			iniciales.text = nombre.left(1).to_upper()
			iniciales.custom_minimum_size = Vector2(0, 78)
			iniciales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			iniciales.add_theme_font_size_override("font_size", 34)
			iniciales.add_theme_color_override("font_color", Color("#BDA987"))
			tarjeta.add_child(iniciales)

		var etiqueta_nombre := Label.new()
		etiqueta_nombre.text = nombre
		etiqueta_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_nombre.clip_text = true
		etiqueta_nombre.add_theme_font_size_override("font_size", 13)
		tarjeta.add_child(etiqueta_nombre)

		var etiqueta_grado := Label.new()
		etiqueta_grado.text = grado
		etiqueta_grado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_grado.add_theme_font_size_override("font_size", 11)
		etiqueta_grado.add_theme_color_override("font_color", Color("#D9C39A"))
		tarjeta.add_child(etiqueta_grado)

	_actualizar_metricas_riesgo(clasificadas, no_determinadas, en_revision)

	if coincidencias == 0:
		var vacio := Label.new()
		vacio.text = "Sin resultados"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lista_riesgo.add_child(vacio)
		_mostrar_mensaje_detalle_riesgo("Sin resultados")
		return

	if _criatura_riesgo_seleccionada.is_empty() or not _existe_criatura_riesgo(_criatura_riesgo_seleccionada):
		_criatura_riesgo_seleccionada = primera_id
	_mostrar_detalle_criatura_riesgo(_criatura_riesgo_seleccionada)


func _actualizar_metricas_riesgo(clasificadas: int, no_determinadas: int, en_revision: int) -> void:
	var resumen := _contenido.get_node_or_null("ResumenCatalogoRiesgo") as HBoxContainer
	if not is_instance_valid(resumen):
		return
	for hijo in resumen.get_children():
		hijo.queue_free()
	_resumen_metrica_riesgo(resumen, str(_registros_riesgo.size()), "ESPECIES")
	_resumen_metrica_riesgo(resumen, str(clasificadas), "IPC")
	_resumen_metrica_riesgo(resumen, str(no_determinadas), "SIN GRADO")
	_resumen_metrica_riesgo(resumen, str(en_revision), "REVISIÓN")


func _resumen_metrica_riesgo(padre: HBoxContainer, valor: String, titulo: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aplicar_fondo_seccion_boton(panel)
	padre.add_child(panel)
	var columna := VBoxContainer.new()
	columna.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_theme_constant_override("separation", 0)
	panel.add_child(columna)
	var numero := Label.new()
	numero.text = valor
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.add_theme_font_size_override("font_size", 17)
	columna.add_child(numero)
	var etiqueta := Label.new()
	etiqueta.text = titulo
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 9)
	columna.add_child(etiqueta)

func _existe_criatura_riesgo(criatura_id: String) -> bool:
	for registro in _registros_riesgo:
		if str(registro.get("criatura_id", "")) == criatura_id:
			return true
	return false


func _seleccionar_criatura_riesgo(criatura_id: String) -> void:
	_criatura_riesgo_seleccionada = criatura_id
	_mostrar_detalle_criatura_riesgo(criatura_id)


func _mostrar_detalle_criatura_riesgo(criatura_id: String) -> void:
	if not is_instance_valid(_detalle_riesgo):
		return
	for hijo in _detalle_riesgo.get_children():
		hijo.queue_free()

	for registro in _registros_riesgo:
		if str(registro.get("criatura_id", "")) != criatura_id:
			continue

		var nombre_texto := str(registro.get("nombre", "Criatura"))
		var imagen := TextureRect.new()
		imagen.custom_minimum_size = Vector2(0, 160)
		imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ruta_sprite := str(RIESGO_SPRITES.get(nombre_texto, ""))
		if not ruta_sprite.is_empty() and ResourceLoader.exists(ruta_sprite):
			imagen.texture = load(ruta_sprite) as Texture2D
			_detalle_riesgo.add_child(imagen)
		else:
			var iniciales := Label.new()
			iniciales.text = nombre_texto.left(1).to_upper()
			iniciales.custom_minimum_size = Vector2(0, 160)
			iniciales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			iniciales.add_theme_font_size_override("font_size", 58)
			iniciales.add_theme_color_override("font_color", Color("#BDA987"))
			_detalle_riesgo.add_child(iniciales)

		var nombre := Label.new()
		nombre.text = nombre_texto
		nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nombre.add_theme_font_size_override("font_size", 18)
		_detalle_riesgo.add_child(nombre)

		var estado := str(registro.get("estado_clasificacion", "no_determinado"))
		var nivel := str(registro.get("nivel", ""))
		var denominacion := str(registro.get("nivel_denominacion", ""))
		var clasificacion := "RIESGO NO DETERMINADO"
		if estado == "clasificado" and not nivel.is_empty():
			clasificacion = nivel + (" · " + denominacion if not denominacion.is_empty() else "")
		elif estado == "en_revision":
			clasificacion = "EN REVISIÓN"

		var panel_grado := PanelContainer.new()
		_aplicar_fondo_seccion_boton(panel_grado)
		_detalle_riesgo.add_child(panel_grado)
		var grado := Label.new()
		grado.text = clasificacion
		grado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grado.add_theme_font_size_override("font_size", 14)
		panel_grado.add_child(grado)

		var habitat := str(registro.get("habitat", "")).strip_edges()
		if not habitat.is_empty():
			_agregar_linea_detalle_riesgo(habitat)

		var descripcion := str(registro.get("descripcion", "")).strip_edges()
		if not descripcion.is_empty():
			var texto_descripcion := Label.new()
			texto_descripcion.text = descripcion
			texto_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			texto_descripcion.max_lines_visible = 4
			_detalle_riesgo.add_child(texto_descripcion)

		var etiquetas: Variant = registro.get("etiquetas", [])
		if etiquetas is Array and not (etiquetas as Array).is_empty():
			var etiquetas_texto := PackedStringArray()
			for etiqueta in etiquetas:
				etiquetas_texto.append(str(etiqueta))
			var naturalezas := Label.new()
			naturalezas.text = " · ".join(etiquetas_texto)
			naturalezas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			naturalezas.add_theme_font_size_override("font_size", 11)
			_detalle_riesgo.add_child(naturalezas)

		if estado == "clasificado":
			var criterio := str(registro.get("nivel_criterio", "")).strip_edges()
			var respuesta := str(registro.get("nivel_respuesta", "")).strip_edges()
			if not criterio.is_empty():
				_agregar_linea_detalle_riesgo(criterio)
			if not respuesta.is_empty():
				_agregar_linea_detalle_riesgo(respuesta)
		return

func _agregar_subtitulo_detalle_riesgo(texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 14)
	_detalle_riesgo.add_child(etiqueta)


func _agregar_linea_detalle_riesgo(texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle_riesgo.add_child(etiqueta)


func _agregar_separador_detalle_riesgo() -> void:
	var separador := HSeparator.new()
	_detalle_riesgo.add_child(separador)


func _mostrar_mensaje_detalle_riesgo(texto: String) -> void:
	if not is_instance_valid(_detalle_riesgo):
		return
	for hijo in _detalle_riesgo.get_children():
		hijo.queue_free()
	var mensaje := Label.new()
	mensaje.text = texto
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle_riesgo.add_child(mensaje)


func _exit_tree() -> void:
	if SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_afiliaciones):
		SupabaseClient.request_completed.disconnect(_al_respuesta_catalogo_afiliaciones)
	if SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_riesgo):
		SupabaseClient.request_completed.disconnect(_al_respuesta_catalogo_riesgo)
