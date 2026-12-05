extends CanvasLayer
class_name AdminConsole

signal admin_mode_activated

func _garlia_debug() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("GarliaDebug")





var _panel: PanelContainer
var _historial: RichTextLabel
var _entrada: LineEdit

var _sugerencias_panel: PanelContainer
var _sugerencias_scroll: ScrollContainer
var _sugerencias_lista: VBoxContainer

var _abierto: bool = false
var _pauso_al_abrir := false
var _sugerencias: Array[String] = []
var _historial_comandos: Array[String] = []
var _indice_historial_comandos: int = -1
var _borrador_historial: String = ""
const MAX_HISTORIAL_COMANDOS: int = 100
var world_context: WorldContext = null
var world_entity_spawner: WorldEntitySpawner = null
var world_atmosphere: WorldAtmosphere = null
var player: Player = null
var inventory: GarliaInventory = null
var entity_manager: WorldEntityManager = null
var admin_player_editor: AdminPlayerEditor = null
var world_items: GarliaWorldItems = null


const COMANDO_SUMMON: String = "/summon"
const COMANDO_GIVE: String = "/give"
const COMANDO_TIME: String = "/time"
const COMANDO_TP: String = "/tp"
const COMANDO_PLAYER: String = "/player"
const MAX_SUGERENCIAS_VISIBLES: int = 8
const ANCHO_SUGERENCIAS: float = 320.0
const ALTURA_SUGERENCIAS_POR_FILA: float = 22.0


func configurar(
	nuevo_world_context: WorldContext,
	nuevo_entity_spawner: WorldEntitySpawner,
	nuevo_world_atmosphere: WorldAtmosphere,
	nuevo_player: Player,
	nuevo_inventory: GarliaInventory,
	nuevo_entity_manager: WorldEntityManager,
	nuevo_admin_player_editor: AdminPlayerEditor,
	nuevo_world_items: GarliaWorldItems = null
) -> void:
	world_context = nuevo_world_context
	world_entity_spawner = nuevo_entity_spawner
	world_atmosphere = nuevo_world_atmosphere
	player = nuevo_player
	inventory = nuevo_inventory
	entity_manager = nuevo_entity_manager
	admin_player_editor = nuevo_admin_player_editor
	world_items = nuevo_world_items
	_conectar_catalogo_objetos()


func _conectar_catalogo_objetos() -> void:
	if world_items == null or not is_instance_valid(world_items):
		return
	if not world_items.catalogo_cargado.is_connected(_al_datos_disponibles):
		world_items.catalogo_cargado.connect(_al_datos_disponibles)
	if world_items.catalogo_disponible:
		call_deferred("_al_datos_disponibles", world_items.obtener_catalogo())


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	add_to_group("admin_console")

	_crear_interfaz()
	visible = false
	if not GarliaWorldNetwork.mensaje_chat_recibido.is_connected(_al_recibir_mensaje_chat):
		GarliaWorldNetwork.mensaje_chat_recibido.connect(_al_recibir_mensaje_chat)

	if WorldData.has_signal("mundo_listo"):
		WorldData.mundo_listo.connect(
			_al_datos_disponibles
		)

	_conectar_catalogo_objetos()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var tecla: InputEventKey = event as InputEventKey
	if _esta_en_modo_historia():
		if tecla.pressed and not tecla.echo:
			var codigo := tecla.keycode if tecla.keycode != KEY_NONE else tecla.physical_keycode
			var es_barra := codigo == KEY_SLASH or codigo == KEY_KP_DIVIDE or tecla.unicode == 47
			if es_barra and GarliaAuth.es_admin():
				abrir()
				_entrada.text = "/"
				_entrada.caret_column = 1
				get_viewport().set_input_as_handled()
				return
			if codigo in [KEY_T, KEY_SLASH, KEY_KP_DIVIDE]:
				get_viewport().set_input_as_handled()
		return

	if not tecla.pressed or tecla.echo:
		return

	if not _abierto:
		# Abrir directamente con / y dejarlo listo para escribir el comando.
		# Unicode también cubre distribuciones donde / se obtiene con Shift.
		if tecla.keycode == KEY_T:
			abrir()
			get_viewport().set_input_as_handled()
			return
		if tecla.keycode == KEY_SLASH or tecla.keycode == KEY_KP_DIVIDE or tecla.unicode == 47:
			abrir()
			_entrada.text = "/"
			_entrada.caret_column = 1
			get_viewport().set_input_as_handled()
		return

	if tecla.keycode == KEY_ESCAPE:
		cerrar()
		get_viewport().set_input_as_handled()



func _esta_en_modo_historia() -> bool:
	var escena_actual := get_tree().current_scene
	if not is_instance_valid(escena_actual):
		return false
	var gestor := escena_actual.get_node_or_null("World/ZoneManager")
	return is_instance_valid(gestor) and gestor.has_method("obtener_tipo_actual") and gestor.call("obtener_tipo_actual") == "historia:reserva_carmesi"


func _shortcut_input(_event: InputEvent) -> void:
	if not _abierto:
		return

	get_viewport().set_input_as_handled()


func abrir() -> void:
	if _abierto:
		return

	_abierto = true
	visible = true

	_pauso_al_abrir = not GarliaWorldNetwork.es_cliente_en_mundo_global() and not get_tree().paused
	if _pauso_al_abrir:
		get_tree().paused = true

	_entrada.clear()
	_indice_historial_comandos = -1
	_borrador_historial = ""
	_entrada.grab_focus()
	_ocultar_sugerencias()

	# La consola abre sin mensajes preinsertados.


func cerrar() -> void:
	if not _abierto:
		return

	_abierto = false
	visible = false

	_entrada.release_focus()
	_ocultar_sugerencias()

	if _pauso_al_abrir:
		get_tree().paused = false
	_pauso_al_abrir = false


func esta_abierta() -> bool:
	return _abierto


func _crear_interfaz() -> void:
	_panel = PanelContainer.new()
	_panel.name = "AdminPanel"
	_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_panel.offset_left = 12.0
	_panel.offset_top = 12.0
	_panel.offset_right = -12.0
	_panel.offset_bottom = 120.0

	add_child(_panel)

	var columna: VBoxContainer = VBoxContainer.new()
	columna.name = "Column"
	_panel.add_child(columna)

	_historial = RichTextLabel.new()
	_historial.name = "Historial"
	_historial.bbcode_enabled = true
	_historial.fit_content = true
	_historial.custom_minimum_size = Vector2(
		0.0,
		48.0
	)

	_historial.clear()

	columna.add_child(_historial)

	_entrada = LineEdit.new()
	_entrada.name = "CommandInput"
	_entrada.placeholder_text = ""
	_entrada.clear_button_enabled = true
	_entrada.text_submitted.connect(
		_al_enviar_comando
	)
	_entrada.text_changed.connect(
		_al_texto_cambiado
	)
	_entrada.gui_input.connect(
		_al_input_entrada
	)

	columna.add_child(_entrada)

	_crear_panel_sugerencias()


func _crear_panel_sugerencias() -> void:
	_sugerencias_panel = PanelContainer.new()
	_sugerencias_panel.name = "CommandSuggestions"
	_sugerencias_panel.visible = false
	_sugerencias_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sugerencias_panel.custom_minimum_size = Vector2(
		ANCHO_SUGERENCIAS,
		0.0
	)
	_sugerencias_panel.z_index = 10

	add_child(_sugerencias_panel)

	_sugerencias_scroll = ScrollContainer.new()
	_sugerencias_scroll.name = "Scroll"
	_sugerencias_scroll.custom_minimum_size = Vector2(
		ANCHO_SUGERENCIAS,
		ALTURA_SUGERENCIAS_POR_FILA * MAX_SUGERENCIAS_VISIBLES
	)
	_sugerencias_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sugerencias_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sugerencias_panel.add_child(_sugerencias_scroll)

	_sugerencias_lista = VBoxContainer.new()
	_sugerencias_lista.name = "List"
	_sugerencias_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sugerencias_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sugerencias_scroll.add_child(_sugerencias_lista)


func _al_texto_cambiado(_texto: String) -> void:
	if not _abierto:
		return

	_actualizar_sugerencias()


func _al_input_entrada(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var tecla: InputEventKey = event as InputEventKey
	if not tecla.pressed or tecla.echo:
		return

	if tecla.keycode == KEY_UP:
		_navegar_historial_comandos(-1)
		get_viewport().set_input_as_handled()
		return
	if tecla.keycode == KEY_DOWN:
		_navegar_historial_comandos(1)
		get_viewport().set_input_as_handled()
		return

	if tecla.keycode != KEY_TAB:
		return
	if _sugerencias.is_empty():
		return
	_completar_sugerencia(_sugerencias[0])
	get_viewport().set_input_as_handled()


func _navegar_historial_comandos(direccion: int) -> void:
	if not _abierto or not is_instance_valid(_entrada) or _historial_comandos.is_empty():
		return

	if direccion < 0:
		if _indice_historial_comandos == -1:
			_borrador_historial = _entrada.text
			_indice_historial_comandos = _historial_comandos.size() - 1
		else:
			_indice_historial_comandos = maxi(0, _indice_historial_comandos - 1)
	else:
		if _indice_historial_comandos == -1:
			return
		if _indice_historial_comandos >= _historial_comandos.size() - 1:
			_indice_historial_comandos = -1
			_entrada.text = _borrador_historial
			_entrada.caret_column = _entrada.text.length()
			_actualizar_sugerencias()
			return
		_indice_historial_comandos += 1

	_entrada.text = _historial_comandos[_indice_historial_comandos]
	_entrada.caret_column = _entrada.text.length()
	_actualizar_sugerencias()


func _actualizar_sugerencias() -> void:
	var texto: String = _entrada.text

	if _es_comando_con_sugerencias(texto, COMANDO_SUMMON):
		_mostrar_sugerencias_summon(texto)
		return

	if _es_comando_con_sugerencias(texto, COMANDO_TP):
		_mostrar_sugerencias_tp(texto)
		return

	if _es_comando_con_sugerencias(texto, COMANDO_PLAYER):
		_mostrar_sugerencias(_obtener_nombres_jugadores(), COMANDO_PLAYER)
		return

	if _es_comando_con_sugerencias(texto, COMANDO_GIVE):
		if world_items == null or not is_instance_valid(world_items):
			_ocultar_sugerencias()
			return
		if not world_items.catalogo_disponible:
			world_items.cargar_catalogo()

		var nombre_parcial: String = _extraer_argumento(texto, COMANDO_GIVE)
		_mostrar_sugerencias(
			_filtrar_nombres(
				_obtener_nombres_objetos(),
				nombre_parcial
			),
			COMANDO_GIVE
		)
		return

	_ocultar_sugerencias()


func _mostrar_sugerencias_tp(texto: String) -> void:
	var argumento := _extraer_argumento(texto, COMANDO_TP)
	var partes := argumento.split(" ", false)
	var tipos: Array[String] = ["criatura", "reino", "jugador", "humano"]

	if partes.is_empty():
		_mostrar_sugerencias(tipos, COMANDO_TP)
		return

	if partes.size() == 1 and not texto.ends_with(" "):
		_mostrar_sugerencias(_filtrar_nombres(tipos, partes[0]), COMANDO_TP)
		return

	var tipo := partes[0].to_lower()
	var parcial := ""
	if partes.size() >= 2:
		parcial = partes[1]

	var nombres: Array[String] = []
	match tipo:
		"criatura":
			nombres = _obtener_nombres_criaturas()
		"humano":
			nombres = _obtener_nombres_personajes_game()
		"reino":
			for reino in WorldData.obtener_reinos_game():
				var nombre := str(reino.get("nombre", "")).strip_edges()
				if not nombre.is_empty():
					nombres.append(nombre)
		"jugador":
			var jugador: Player = player
			if jugador != null:
				nombres.append(jugador.name)
		_:
			_mostrar_sugerencias([], COMANDO_TP)
			return

	_mostrar_sugerencias(_filtrar_nombres(nombres, parcial), COMANDO_TP)

func _mostrar_sugerencias_summon(
	texto: String
) -> void:
	var argumento_crudo: String = texto.substr(COMANDO_SUMMON.length())
	var argumento: String = argumento_crudo.strip_edges()
	var partes: PackedStringArray = PackedStringArray()
	if not argumento.is_empty():
		partes = argumento.split(" ", false)

	# Primero se autocompleta el tipo; los catálogos aparecen después
	# de elegirlo y escribir un espacio.
	if partes.size() == 1 and not texto.ends_with(" "):
		var tipo_parcial := partes[0].to_lower()
		var tipos: Array[String] = ["Garumi", "Humano"]
		var tipos_filtrados: Array[String] = []
		for tipo in tipos:
			if tipo.to_lower().begins_with(tipo_parcial):
				tipos_filtrados.append(tipo)
		if not tipos_filtrados.is_empty():
			_mostrar_sugerencias(tipos_filtrados, COMANDO_SUMMON)
			return

	# Garumis: catálogo independiente, solo tras /summon Garumi .
	var es_garumi: bool = (
		not partes.is_empty()
		and partes[0].to_lower() == "garumi"
		and (partes.size() >= 2 or texto.ends_with(" "))
	)
	if es_garumi:
		var nombre_parcial_garumi := ""
		if partes.size() >= 2:
			nombre_parcial_garumi = " ".join(partes.slice(1)).strip_edges()
			if nombre_parcial_garumi.begins_with('"'):
				nombre_parcial_garumi = nombre_parcial_garumi.substr(1)
			if nombre_parcial_garumi.ends_with('"'):
				nombre_parcial_garumi = nombre_parcial_garumi.substr(0, nombre_parcial_garumi.length() - 1)
		_mostrar_sugerencias(
			_filtrar_nombres(_obtener_nombres_garumis_visibles(), nombre_parcial_garumi),
			COMANDO_SUMMON
		)
		return

	# Personajes humanos: solo aparecen después de /summon Humano .
	var es_humano: bool = (
		not partes.is_empty()
		and partes[0].to_lower() == "humano"
		and (partes.size() >= 2 or texto.ends_with(" "))
	)
	if es_humano:
		var nombre_parcial_humano := ""
		if partes.size() >= 2:
			nombre_parcial_humano = " ".join(partes.slice(1)).strip_edges()
			if nombre_parcial_humano.begins_with('"'):
				nombre_parcial_humano = nombre_parcial_humano.substr(1)
			if nombre_parcial_humano.ends_with('"'):
				nombre_parcial_humano = nombre_parcial_humano.substr(0, nombre_parcial_humano.length() - 1)

		var criatura_humana: Dictionary = WorldData.buscar_criatura_por_nombre("Humano")
		var nombres_personajes: Array[String] = []
		if not criatura_humana.is_empty():
			var personajes: Array[Dictionary] = WorldData.obtener_personajes_game_de_criatura(
				str(criatura_humana.get("id", ""))
			)
			for personaje in personajes:
				var nombre_personaje := str(personaje.get("nombre", "")).strip_edges()
				if not nombre_personaje.is_empty() and nombre_personaje not in nombres_personajes:
					nombres_personajes.append(nombre_personaje)
		_mostrar_sugerencias(
			_filtrar_nombres(nombres_personajes, nombre_parcial_humano),
			COMANDO_SUMMON
		)
		return

	# El autocompletado normal contiene solo criaturas; los humanos
	# pertenecen exclusivamente a la ruta explícita /summon Humano .
	var nombres_summon: Array[String] = _obtener_nombres_criaturas()
	_mostrar_sugerencias(
		_filtrar_nombres(nombres_summon, _extraer_argumento(texto, COMANDO_SUMMON)),
		COMANDO_SUMMON
	)


func _mostrar_sugerencias(
	nombres: Array[String],
	_comando: String
) -> void:
	_sugerencias = nombres

	for hijo in _sugerencias_lista.get_children():
		hijo.queue_free()

	if _sugerencias.is_empty():
		_ocultar_sugerencias()
		return

	for nombre in _sugerencias:
		var fila: Label = Label.new()
		fila.text = nombre
		fila.custom_minimum_size = Vector2(
			ANCHO_SUGERENCIAS - 12.0,
			ALTURA_SUGERENCIAS_POR_FILA
		)
		fila.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_theme_font_size_override(
			"font_size",
			11
		)
		_sugerencias_lista.add_child(fila)

	_sugerencias_panel.visible = true
	_actualizar_posicion_sugerencias()


func _ocultar_sugerencias() -> void:
	_sugerencias.clear()

	if is_instance_valid(_sugerencias_panel):
		_sugerencias_panel.visible = false


func _actualizar_posicion_sugerencias() -> void:
	if not is_instance_valid(_sugerencias_panel):
		return

	if not is_instance_valid(_entrada):
		return

	var posicion: Vector2 = _entrada.global_position
	posicion.y += _entrada.size.y + 4.0

	_sugerencias_panel.global_position = posicion


func _obtener_nombres_criaturas() -> Array[String]:
	var nombres: Array[String] = []


	var criaturas: Array[Dictionary] = WorldData.obtener_criaturas()

	for criatura in criaturas:
		var nombre: String = str(
			criatura.get("nombre", "")
		).strip_edges()

		if nombre.is_empty():
			continue

		if nombre in nombres:
			continue

		nombres.append(nombre)

	nombres.sort()
	return nombres


const GARUMIS_ACTUALES_IDS: Array[String] = [
	"4a409bba-fc4a-4b58-931f-9af1a6831710", # Plava
	"98e5cae8-8eec-4cd8-ad9d-d84a1c691889", # Desello
	"73c7e40b-942a-44cb-a9ad-76c37ca3fe30", # Velki
	"3f947957-d6ff-4297-a7f4-6ff5e979327f", # Daruka
	"84831011-0275-449a-9b78-cd3e809861e9", # Asterun
	"95703c3b-95bf-4fc3-b7a1-0540efb55450"  # Vemil
]


func _obtener_nombres_garumis_visibles() -> Array[String]:
	var nombres: Array[String] = []
	for garumi in WorldData.obtener_garumis_game():
		var garumi_id := str(garumi.get("id", "")).strip_edges()
		if garumi_id not in GARUMIS_ACTUALES_IDS:
			continue
		var nombre := str(garumi.get("nombre", "")).strip_edges()
		if nombre.is_empty() or nombre in nombres:
			continue
		nombres.append(nombre)
	nombres.sort()
	return nombres


func _obtener_nombres_personajes_game() -> Array[String]:
	var nombres: Array[String] = []


	var personajes: Array[Dictionary] = (
		WorldData.obtener_personajes_game()
	)

	for personaje in personajes:
		var nombre: String = str(
			personaje.get(
				"nombre",
				""
			)
		).strip_edges()

		if nombre.is_empty():
			continue

		nombres.append(nombre)

	nombres.sort()
	return nombres


func _deduplicar_nombres(
	nombres: Array[String]
) -> Array[String]:
	var resultado: Array[String] = []

	for nombre in nombres:
		if nombre.is_empty():
			continue

		if nombre in resultado:
			continue

		resultado.append(nombre)

	resultado.sort()
	return resultado


func _obtener_nombres_objetos() -> Array[String]:
	var nombres: Array[String] = []
	if world_items == null or not is_instance_valid(world_items):
		return nombres
	var catalogo: Array[Dictionary] = world_items.obtener_catalogo()

	for item in catalogo:
		var nombre: String = str(
			item.get("nombre", "")
		).strip_edges()

		if nombre.is_empty():
			continue

		if nombre in nombres:
			continue

		nombres.append(nombre)

	nombres.sort()
	return nombres


func _filtrar_nombres(
	nombres: Array[String],
	filtro: String
) -> Array[String]:
	var resultado: Array[String] = []
	var coincidencias_parciales: Array[String] = []
	var buscado: String = filtro.to_lower().strip_edges()

	for nombre in nombres:
		var nombre_lower: String = nombre.to_lower()

		if buscado.is_empty() or nombre_lower.begins_with(buscado):
			resultado.append(nombre)
		elif nombre_lower.contains(buscado):
			coincidencias_parciales.append(nombre)

	resultado.append_array(coincidencias_parciales)
	return resultado


func _es_comando_con_sugerencias(
	texto: String,
	comando: String
) -> bool:
	var limpio: String = texto.strip_edges().to_lower()
	var comando_minusculas: String = comando.to_lower()

	return (
		limpio == comando_minusculas
		or limpio.begins_with(comando_minusculas + " ")
	)


func _extraer_argumento(
	texto: String,
	comando: String
) -> String:
	if not _es_comando_con_sugerencias(texto, comando):
		return ""

	var limpio: String = texto.strip_edges()

	if limpio.to_lower() == comando.to_lower():
		return ""

	return texto.substr(comando.length()).strip_edges()


func _completar_sugerencia(nombre: String) -> void:
	var comando: String = _comando_actual()

	if comando.is_empty():
		return

	var prefijo: String = comando + " "

	if comando == COMANDO_SUMMON:
		var argumento_crudo: String = _entrada.text.substr(COMANDO_SUMMON.length())
		var argumento: String = argumento_crudo.strip_edges()
		var partes: PackedStringArray = PackedStringArray()
		if not argumento.is_empty():
			partes = argumento.split(" ", false)

		# Seleccionar el tipo abre su catálogo; no confundir "Garumi"
		# con el nombre de un Garumi.
		if nombre in ["Garumi", "Humano"] and (
			partes.is_empty()
			or (partes.size() == 1 and not _entrada.text.ends_with(" "))
		):
			_entrada.text = COMANDO_SUMMON + " " + nombre + " "
			_entrada.caret_column = _entrada.text.length()
			_actualizar_sugerencias()
			_entrada.grab_focus()
			return

		if not partes.is_empty() and partes[0].to_lower() == "garumi" and (
			partes.size() >= 2 or _entrada.text.ends_with(" ")
		):
			prefijo = COMANDO_SUMMON + " Garumi " + '"'
			_entrada.text = prefijo + nombre + '"'
			_entrada.caret_column = _entrada.text.length() - 1
			_actualizar_sugerencias()
			_entrada.grab_focus()
			return

		if not partes.is_empty() and partes[0].to_lower() == "humano" and (
			partes.size() >= 2 or _entrada.text.ends_with(" ")
		):
			prefijo = COMANDO_SUMMON + " Humano "

	elif comando == COMANDO_TP:
		var argumento_crudo: String = _entrada.text.substr(
			COMANDO_TP.length()
		)
		var partes: PackedStringArray = PackedStringArray()

		if not argumento_crudo.strip_edges().is_empty():
			partes = argumento_crudo.strip_edges().split(
				" ",
				false
			)

		if not partes.is_empty():
			var tipo: String = partes[0]
			if partes.size() >= 2 or _entrada.text.ends_with(" "):
				prefijo = COMANDO_TP + " " + tipo + " "

	_entrada.text = prefijo + nombre
	_entrada.caret_column = _entrada.text.length()
	_actualizar_sugerencias()
	_entrada.grab_focus()


func _comando_actual() -> String:
	var texto: String = _entrada.text

	if _es_comando_con_sugerencias(texto, COMANDO_SUMMON):
		return COMANDO_SUMMON

	if _es_comando_con_sugerencias(texto, COMANDO_GIVE):
		return COMANDO_GIVE

	if _es_comando_con_sugerencias(texto, COMANDO_TP):
		return COMANDO_TP

	if _es_comando_con_sugerencias(texto, COMANDO_PLAYER):
		return COMANDO_PLAYER

	return ""


func _al_datos_disponibles(_datos: Variant = null) -> void:
	if not _abierto:
		return

	_actualizar_sugerencias()


func _al_enviar_comando(texto: String) -> void:
	var comando: String = texto.strip_edges()

	if comando.is_empty():
		return

	if _historial_comandos.is_empty() or _historial_comandos.back() != comando:
		_historial_comandos.append(comando)
		if _historial_comandos.size() > MAX_HISTORIAL_COMANDOS:
			_historial_comandos.pop_front()
	_indice_historial_comandos = -1
	_borrador_historial = ""

	_entrada.clear()
	_ocultar_sugerencias()

	if comando.begins_with("/"):
		_agregar_linea("[color=#888888]> " + _escapar_bbcode(comando) + "[/color]")
		_ejecutar_comando(comando)
	else:
		GarliaWorldNetwork.enviar_mensaje_chat(comando)

	if _abierto:
		_entrada.grab_focus()


func _ejecutar_comando(comando: String) -> void:
	if not comando.begins_with("/"):
		_agregar_linea(
			"[color=#d88]"
			+ "Los comandos deben comenzar con /"
			+ "[/color]"
		)
		return

	var separador: int = comando.find(" ")
	var nombre_comando: String
	var argumentos: String

	if separador < 0:
		nombre_comando = comando.to_lower()
		argumentos = ""
	else:
		nombre_comando = comando.substr(0, separador).to_lower()
		argumentos = comando.substr(separador + 1).strip_edges()

	match nombre_comando:
		"/admin":
			if argumentos.is_empty():
				_comando_admin()
			else:
				_agregar_linea("[color=#d88]/admin no acepta argumentos.[/color]")

		"/help":
			_comando_help()

		"/summon":
			if _puede_usar_capacidad("invocar"):
				_comando_summon(argumentos)

		"/give":
			if _puede_usar_capacidad("dar_objetos"):
				_comando_give(argumentos)

		"/time":
			if _puede_usar_capacidad("controlar_tiempo"):
				_comando_time(argumentos)

		"/tp":
			if _puede_usar_capacidad("teletransportar"):
				_comando_tp(argumentos)

		"/player":
			_comando_player(argumentos)

		_:
			_agregar_linea(
				"[color=#d88]"
				+ "Comando desconocido: "
				+ nombre_comando
				+ "[/color]"
			)


func _comando_admin() -> void:
	if not GarliaAuth.es_admin():
		_agregar_linea("[color=#d88]Necesitas una cuenta con rol Admin para habilitar esta pestaña.[/color]")
		return
	admin_mode_activated.emit()
	_agregar_linea("[color=#9c9]Panel administrativo habilitado. Ya puedes abrir la pestaña Admin del inventario.[/color]")


func _puede_usar_capacidad(clave: String) -> bool:
	var datos_variant: Variant = GameState.obtener_configuracion_personaje_admin()
	if not datos_variant is Dictionary:
		_agregar_linea("[color=#d88]Necesitas rol Admin para usar este comando.[/color]")
		return false

	var datos := datos_variant as Dictionary
	if str(datos.get("rol", "explorador")).to_lower() != "admin":
		_agregar_linea("[color=#d88]Necesitas rol Admin para usar este comando.[/color]")
		return false

	var capacidades_variant: Variant = datos.get("capacidades", [])
	if capacidades_variant is Array and clave in (capacidades_variant as Array):
		return true

	_agregar_linea("[color=#d88]Tu rol Admin no tiene la capacidad: " + clave + ".[/color]")
	return false


func _comando_help() -> void:
	_agregar_linea(
		"[color=#b4befe]"
		+ "/summon <criatura>"
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/summon Garumi \"<nombre del Garumi>\""
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/summon Garumi \"<nombre del Garumi>\""
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/give <objeto>"
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/time <lock|day|night|restart>"
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/tp <criatura|reino|jugador|humano> <nombre>"
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/player <nombre> — editar jugador"
		+ "[/color]"
	)

	_agregar_linea(
		"[color=#b4befe]"
		+ "/help"
		+ "[/color]"
	)


func _comando_summon(nombre: String) -> void:
	var nombre_solicitado: String = nombre.strip_edges()

	if nombre_solicitado.is_empty():
		_agregar_linea(
			"[color=#d88]"
			+ "Uso: /summon <criatura> o /summon Humano <personaje>"
			+ "[/color]"
		)
		return

	var world_generator: WorldEntitySpawner = world_entity_spawner

	if world_generator == null:
		_agregar_linea(
			"[color=#d88]"
			+ "No se encontró el spawner de entidades."
			+ "[/color]"
		)
		return

	# Primero intentamos  el texto completo. Esto permite criaturas
	# cuyos nombres tienen espacios y evita interpretar sus nombres
	# como si fueran argumentos especiales de Humano.
	if player == null or not is_instance_valid(player):
		_agregar_linea("[color=#d88]No se encontró el jugador para calcular dónde invocar.[/color]")
		return

	# Invocar cerca del jugador, sin buscarlo globalmente.
	var posicion_invocacion: Vector2 = player.global_position + Vector2(32.0, 0.0)

	# Sintaxis explícita para invocar una especie de Garumi por su nombre.
	# Se respetan las comillas para nombres compuestos.
	if nombre_solicitado.to_lower().begins_with("garumi "):
		var nombre_garumi := nombre_solicitado.substr("Garumi".length()).strip_edges()
		if nombre_garumi.length() >= 2 and nombre_garumi.begins_with("\"") and nombre_garumi.ends_with("\""):
			nombre_garumi = nombre_garumi.substr(1, nombre_garumi.length() - 2).strip_edges()
		if nombre_garumi.is_empty():
			_agregar_linea("[color=#d88]Uso: /summon Garumi \"<nombre del Garumi>\"[/color]")
			return

		var nombre_garumi_actual := false
		for nombre_actual in _obtener_nombres_garumis_visibles():
			if nombre_actual.to_lower() == nombre_garumi.to_lower():
				nombre_garumi_actual = true
				break
		if not nombre_garumi_actual:
			_agregar_linea("[color=#d88]Ese Garumi ya no forma parte del catálogo actual.[/color]")
			return

		var resultado_garumi: Dictionary = world_generator.summon_garumi(nombre_garumi, posicion_invocacion)
		if bool(resultado_garumi.get("ok", false)):
			_agregar_linea("[color=#9fd18b]Garumi invocado: " + str(resultado_garumi.get("nombre", nombre_garumi)) + "[/color]")
			_publicar_accion_chat("invocó a Garumi " + str(resultado_garumi.get("nombre", nombre_garumi)) + ".")
		else:
			_agregar_linea("[color=#d88]" + str(resultado_garumi.get("mensaje", "No se pudo invocar el Garumi.")) + "[/color]")
		return

	var resultado: Dictionary = world_generator.summon_criatura(nombre_solicitado, posicion_invocacion)

	if resultado is Dictionary:
		var datos: Dictionary = resultado as Dictionary

		if bool(datos.get("ok", false)):
			_agregar_linea(
				"[color=#9fd18b]"
				+ "Invocada: "
				+ str(datos.get("nombre", nombre_solicitado))
				+ "[/color]"
			)
			_publicar_accion_chat("invocó a " + str(datos.get("nombre", nombre_solicitado)) + ".")
			return

		# Si no era una criatura/personaje directo, probamos la sintaxis
		# explícita /summon Humano <personaje>.
		var partes: PackedStringArray = nombre_solicitado.split(" ", false)

		if partes.size() >= 2 and partes[0].to_lower() == "humano":
			var nombre_personaje := " ".join(
				partes.slice(1)
			).strip_edges()

			if not nombre_personaje.is_empty():
				resultado = world_generator.summon_criatura(
nombre_personaje,
					posicion_invocacion
				)

				if resultado is Dictionary:
					datos = resultado as Dictionary

					if bool(datos.get("ok", false)):
						_agregar_linea(
							"[color=#9fd18b]"
							+ "Invocado: "
							+ str(datos.get(
								"nombre",
								nombre_personaje
							))
							+ "[/color]"
						)
						_publicar_accion_chat("invocó a " + str(datos.get("nombre", nombre_personaje)) + ".")
						return

		_agregar_linea(
			"[color=#d88]"
			+ str(
				datos.get(
					"mensaje",
					"No se pudo invocar."
				)
			)
			+ "[/color]"
		)
		return

	_agregar_linea(
		"[color=#d88]"
		+ "No se pudo ejecutar /summon."
		+ "[/color]"
	)

func _obtener_entidades_activas() -> Array:
	if entity_manager == null:
		return []
	return entity_manager.obtener_entidades_activas()

func _obtener_nombres_jugadores() -> Array[String]:
	var nombres: Array[String] = []
	var jugador: Node = player
	if jugador != null:
		var nombre := str(jugador.get("personaje_nombre")).strip_edges()
		if nombre.is_empty():
			nombre = jugador.name
		nombres.append(nombre)
	return nombres


func _comando_player(argumentos: String) -> void:
	var texto := argumentos.strip_edges()
	if texto.is_empty():
		_agregar_linea("[color=#d88]Uso: /player <nombre> [Explorador|Admin][/color]")
		return

	var jugador: Node = player
	if jugador == null:
		_agregar_linea("[color=#d88]No se encontró el jugador.[/color]")
		return

	var nombre_actual := str(jugador.get("personaje_nombre")).strip_edges()
	if nombre_actual.is_empty():
		nombre_actual = jugador.name

	var partes := texto.split(" ", false)
	var rol := ""
	if partes.size() >= 2:
		var posible_rol := partes[partes.size() - 1].to_lower()
		if posible_rol in ["admin", "explorador"]:
			rol = posible_rol
			partes.remove_at(partes.size() - 1)

	var nombre_solicitado := " ".join(partes).strip_edges()
	if nombre_solicitado.is_empty():
		nombre_solicitado = nombre_actual

	if nombre_solicitado.to_lower() != nombre_actual.to_lower() and nombre_solicitado.to_lower() not in ["player", "jugador"]:
		_agregar_linea("[color=#d88]No encontré al jugador: " + nombre_solicitado + ".[/color]")
		return

	if not rol.is_empty():
		var capacidades: Array[String] = []
		if rol == "admin":
			capacidades = [
				"teletransportar",
				"invocar",
				"editar_jugadores",
				"controlar_tiempo",
				"dar_objetos",
				"modo_dios"
			]

		GameState.establecer_configuracion_personaje_admin({
			"rol": rol,
			"capacidades": capacidades
		})
		GameState.guardar_progreso_actual("cambio de personaje desde consola")

		_agregar_linea(
			"[color=#9fd18b]Jugador "
			+ nombre_actual
			+ " → "
			+ ("Admin" if rol == "admin" else "Explorador")
			+ ".[/color]"
		)
		return

	var editor := admin_player_editor
	if editor == null or not is_instance_valid(editor):
		_agregar_linea("[color=#d88]El editor de jugador no está configurado en Main.[/color]")
		return

		get_tree().paused = false
	_abierto = false
	visible = false
	editor.abrir(jugador)



func _comando_tp(argumentos: String) -> void:
	var partes := argumentos.split(" ", false)
	if partes.size() < 2:
		_agregar_linea("[color=#d88]Uso: /tp <criatura|reino|jugador|humano> <nombre>[/color]")
		return

	var tipo := partes[0].strip_edges().to_lower()
	var nombre := " ".join(partes.slice(1)).strip_edges()
	var jugador: Node2D = player as Node2D
	if jugador == null:
		_agregar_linea("[color=#d88]No se encontró el jugador.[/color]")
		return

	var posicion := Vector2.INF

	match tipo:
		"criatura":
			for nodo in _obtener_entidades_activas():
				if nodo is Creature:
					var criatura := nodo as Creature
					if criatura.get_nombre_visual().to_lower() == nombre.to_lower() or criatura.get_nombre().to_lower() == nombre.to_lower():
						posicion = criatura.global_position
						break

		"humano":
			for nodo in _obtener_entidades_activas():
				if nodo is Creature:
					var humano := nodo as Creature
					if humano.get_nombre().to_lower() == "humano" and humano.get_nombre_visual().to_lower() == nombre.to_lower():
						posicion = humano.global_position
						break

		"jugador":
			if jugador.name.to_lower() == nombre.to_lower() or nombre.to_lower() == "player" or nombre.to_lower() == "jugador":
				posicion = jugador.global_position

		"reino":
			var world_generator: WorldContext = world_context
			if world_generator != null:
				posicion = world_generator.buscar_posicion_reino(nombre, player.global_position)

		_:
			_agregar_linea("[color=#d88]Tipo desconocido. Usa criatura, reino, jugador o humano.[/color]")
			return

	if posicion.is_equal_approx(Vector2.INF):
		_agregar_linea("[color=#d88]No encontré " + tipo + ": " + nombre + ".[/color]")
		return

	jugador.global_position = posicion
	_agregar_linea("[color=#9fd18b]Teletransportado a " + tipo + ": " + nombre + ".[/color]")
	_publicar_accion_chat("se teletransportó a " + tipo + " " + nombre + ".")

func _comando_give(nombre: String) -> void:
	_garlia_debug().call("registrar", "COMMAND", "/give " + nombre)
	_garlia_debug().call("flujo_inicio", "/give", {"argumento": nombre})
	var nombre_objeto: String = nombre.strip_edges()

	if nombre_objeto.is_empty():
		_garlia_debug().call("flujo_error", "/give sin objeto.")
		_agregar_linea(
			"[color=#d88]"
			+ "Uso: /give <objeto>"
			+ "[/color]"
		)
		return

	_garlia_debug().call("flujo_paso", "Buscando objeto canónico.", {"nombre": nombre_objeto})
	var item: Dictionary = (
		world_items.buscar_item_por_nombre(
			nombre_objeto
		)
	)

	if item.is_empty():
		_garlia_debug().call("flujo_error", "Objeto no encontrado.", {"nombre": nombre_objeto})
		_agregar_linea(
			"[color=#d88]"
			+ "No existe un objeto llamado "
			+ nombre_objeto
			+ "."
			+ "[/color]"
		)
		return

	var inventario: GarliaInventory = inventory

	if inventario == null:
		_garlia_debug().call("flujo_error", "Inventario no configurado.")
		_agregar_linea(
			"[color=#d88]"
			+ "No se encontró el inventario."
			+ "[/color]"
		)
		return

	item["cantidad"] = 1
	_garlia_debug().call("flujo_paso", "Objeto resuelto; enviando al inventario canónico.", {
		"item_id": str(item.get("item_id", item.get("id", ""))),
		"nombre": str(item.get("nombre", nombre_objeto)),
		"max_stack": int(item.get("max_stack", 1))
	})

	var agregado: bool = inventario.agregar_objeto(item)

	if not agregado:
		_garlia_debug().call("flujo_error", "Inventory rechazó /give.", {
			"slots": inventario.items.size(),
			"item_id": str(item.get("item_id", item.get("id", "")))
		})
		_agregar_linea(
			"[color=#d88]"
			+ "No hay espacio en el inventario."
			+ "[/color]"
		)
		return

	_garlia_debug().call("flujo_ok", "/give completado.", {"item_id": str(item.get("item_id", item.get("id", "")))})
	_agregar_linea(
		"[color=#9fd18b]"
		+ "Obtenido: "
		+ str(item.get("nombre", nombre_objeto))
		+ "[/color]"
	)
	_publicar_accion_chat("obtuvo " + str(item.get("nombre", nombre_objeto)) + ".")


func _comando_time(argumentos: String) -> void:
	var subcomando: String = argumentos.strip_edges().to_lower()

	if subcomando.is_empty():
		_agregar_linea(
			"[color=#d88]"
			+ "Uso: /time <lock|day|night|restart>"
			+ "[/color]"
		)
		return

	var atmosfera: WorldAtmosphere = world_atmosphere

	if atmosfera == null:
		_agregar_linea(
			"[color=#d88]"
			+ "No se encontró WorldAtmosphere."
			+ "[/color]"
		)
		return

	match subcomando:
		"lock":
			atmosfera.bloquear_tiempo()
			_publicar_accion_chat("bloqueó el paso del tiempo.")
			_agregar_linea(
				"[color=#9fd18b]"
				+ "Tiempo bloqueado."
				+ "[/color]"
			)

		"day":
			if atmosfera.establecer_dia():
				_publicar_accion_chat("hizo de día.")
				_agregar_linea(
					"[color=#9fd18b]"
					+ "Hora establecida: 12:00."
					+ "[/color]"
				)
			else:
				_agregar_linea(
					"[color=#d88]"
					+ "El calendario todavía no está cargado."
					+ "[/color]"
				)

		"night":
			if atmosfera.establecer_noche():
				_publicar_accion_chat("hizo de noche.")
				_agregar_linea(
					"[color=#9fd18b]"
					+ "Hora establecida: 00:00."
					+ "[/color]"
				)
			else:
				_agregar_linea(
					"[color=#d88]"
					+ "El calendario todavía no está cargado."
					+ "[/color]"
				)

		"restart":
			if atmosfera.reiniciar_tiempo():
				_publicar_accion_chat("reinició el tiempo del mundo.")
				_agregar_linea(
					"[color=#9fd18b]"
					+ "Tiempo reiniciado al inicio del calendario y desbloqueado."
					+ "[/color]"
				)
			else:
				_agregar_linea(
					"[color=#d88]"
					+ "El calendario todavía no está cargado."
					+ "[/color]"
				)

		_:
			_agregar_linea(
				"[color=#d88]"
				+ "Subcomando desconocido. Usa /time lock, /time day, /time night o /time restart."
				+ "[/color]"
			)


func _agregar_linea(texto: String) -> void:
	if not is_instance_valid(_historial):
		return

	_historial.append_text(
		"\n" + texto
	)


func _al_recibir_mensaje_chat(nombre: String, mensaje: String, es_accion: bool) -> void:
	var nombre_seguro := _escapar_bbcode(nombre)
	var mensaje_seguro := _escapar_bbcode(mensaje)
	if es_accion:
		_agregar_linea("[color=#d6b58c]" + nombre_seguro + " " + mensaje_seguro + "[/color]")
	else:
		_agregar_linea("[color=#b4befe]" + nombre_seguro + ":[/color] " + mensaje_seguro)


func _escapar_bbcode(texto: String) -> String:
	return texto.replace("[", "[lb]")


func _publicar_accion_chat(mensaje: String) -> void:
	GarliaWorldNetwork.enviar_mensaje_chat(mensaje, true)
