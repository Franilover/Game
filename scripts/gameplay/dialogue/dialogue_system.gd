extends Node
class_name DialogueSystem

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const NPC_MARKET_SHOP_SCRIPT = preload("res://scripts/ui/commerce/npc_market_shop.gd")
const GARLIA_SHOP_UI_SCRIPT = preload("res://scripts/ui/commerce/shop_ui.gd")
const NPC_VOICE_PROFILE = preload("res://scripts/gameplay/dialogue/npc_voice_profile.gd")
const DIALOGUE_PORTRAIT_RESOLVER = preload("res://scripts/gameplay/dialogue/dialogue_portrait_resolver.gd")
const DIALOGUE_PERSONALITY_RESOLVER = preload("res://scripts/gameplay/dialogue/dialogue_personality_resolver.gd")


signal dialogue_started(speaker: String)
signal dialogue_finished


var player: Player = null
var ui_root: HUD = null
var mission_manager: MissionManagerService = null
var relationship_system: RelationshipSystemService = null

var dialogue_panel: PanelContainer = null
var speaker_label: Label = null
var portrait_rect: TextureRect = null
var _portrait_frame: PanelContainer = null
var _dialogue_background: TextureRect = null
var _dialogue_compacto: bool = false
var text_label: Label = null
var hint_label: Label = null
var action_button: Button = null
var cancel_button: Button = null
var _botones_accion: HBoxContainer = null

var _acciones: Array[Dictionary] = []
var _respuestas: Array[Dictionary] = []
var _respuestas_container: GridContainer = null
var _inventario: InventoryController = null
var _boton_regalo: Button = null
var _boton_preguntar_item: Button = null
var _boton_tienda_mercado: Button = null
var _tienda_mercado: PanelContainer = null
var _dialogue_content_row: HBoxContainer = null
var _dialogue_margin: MarginContainer = null
var _dialogue_text_column: VBoxContainer = null
var _dialogue_social_column: VBoxContainer = null
var _selector_conversacion: PanelContainer = null
var _selector_conversacion_grid: GridContainer = null
var _selector_conversacion_titulo: Label = null
var _menu_social_actual: String = ""
var _usa_menu_social: bool = false
var _selector_items: PanelContainer = null
var _selector_items_grid: GridContainer = null
var _selector_items_titulo: Label = null
var _modo_selector_items: String = ""

var _abierto: bool = false
var _dialogo_en_transito: bool = false
var _lineas: Array[Dictionary] = []
var _indice_linea: int = 0
var _fuente: Creature = null

var _texto_completo: String = ""
var _indice_caracter: int = 0
var _temporizador_texto: float = 0.0
var _intervalo_caracter: float = 0.006
var _temporizador_lectura_transito: float = 0.0
var _temporizador_cierre_automatico: float = 0.0
const INTERVALO_CARACTER_NORMAL: float = 0.003
const INTERVALO_CARACTER_CAMINANDO: float = 0.009
const INTERVALO_CARACTER_CINEMATICA: float = 0.0015
const TIEMPO_LECTURA_TRANSITO: float = 2.5
const TIEMPO_LECTURA_CIERRE_MINIMO: float = 1.35
const TIEMPO_LECTURA_CIERRE_MAXIMO: float = 4.0
const FACTOR_LECTURA_CIERRE: float = 0.025
var _ultimo_toque_dialogo_msec: int = -1000
var _recuerdo_pendiente_mostrar: Dictionary = {}
var _personaje_recuerdo_pendiente: String = ""
var _variante_pendiente_mostrar: Dictionary = {}
var _personaje_variante_pendiente: String = ""
var _ciclo_variante_pendiente: String = ""
var _contexto_rutina_conversacion: Dictionary = {}
var _estilo_panel_dialogo_normal: StyleBox = null
var _estilo_cinematica_activo: bool = false


## Las escenas usan la misma tipografía y color de texto del diálogo habitual,
## pero una superficie de botón para distinguir el cuadro sin perder legibilidad.
func _aplicar_superficie_button(panel: PanelContainer) -> void:
	if not is_instance_valid(panel):
		return
	var superficie := PIXEL_UI_THEME.button_surface_style()
	if superficie != null:
		panel.add_theme_stylebox_override("panel", superficie.duplicate())


func configurar_estilo_cinematica(activar: bool) -> void:
	_estilo_cinematica_activo = activar
	if not is_instance_valid(dialogue_panel):
		_crear_interfaz()
	if not is_instance_valid(dialogue_panel):
		return
	if activar:
		if _estilo_panel_dialogo_normal == null:
			_estilo_panel_dialogo_normal = dialogue_panel.get_theme_stylebox("panel")
		dialogue_panel.add_theme_stylebox_override("panel", PIXEL_UI_THEME.button_surface_style().duplicate())
	else:
		if _estilo_panel_dialogo_normal != null:
			dialogue_panel.add_theme_stylebox_override("panel", _estilo_panel_dialogo_normal)
		else:
			dialogue_panel.remove_theme_stylebox_override("panel")


func _ready() -> void:
	add_to_group("dialogue_system")

func _crear_estilo_fondo(
	textura: Texture2D,
	margen_textura: float = 0.0,
	margen_contenido: float = 10.0
) -> StyleBoxTexture:
	var estilo := StyleBoxTexture.new()
	estilo.texture = textura
	estilo.texture_margin_left = margen_textura
	estilo.texture_margin_top = margen_textura
	estilo.texture_margin_right = margen_textura
	estilo.texture_margin_bottom = margen_textura
	estilo.content_margin_left = margen_contenido
	estilo.content_margin_top = margen_contenido
	estilo.content_margin_right = margen_contenido
	estilo.content_margin_bottom = margen_contenido
	return estilo


func _crear_estilo_fondo_flotante() -> StyleBoxTexture:
	return _crear_estilo_fondo(PIXEL_UI_THEME.theme_texture("background_flotante.png"), 8.0, 10.0)


func _crear_estilo_fondo_button() -> StyleBox:
	return PIXEL_UI_THEME.button_surface_style().duplicate()


func _crear_estilo_fondo_button_selector() -> StyleBox:
	return PIXEL_UI_THEME.button_surface_style().duplicate()



func configurar(
	nuevo_player: Player,
	nuevo_ui_root: HUD,
	nuevo_mission_manager: MissionManagerService = null,
	nuevo_relationship_system: RelationshipSystemService = null
) -> void:
	player = nuevo_player
	ui_root = nuevo_ui_root
	mission_manager = nuevo_mission_manager
	relationship_system = nuevo_relationship_system
	_crear_interfaz()


func configurar_inventario(nuevo_inventario: InventoryController) -> void:
	_inventario = nuevo_inventario


func _process(delta: float) -> void:
	if not _abierto:
		return

	if _indice_caracter >= _texto_completo.length():
		if _dialogo_en_transito and _indice_linea >= _lineas.size() - 1:
			_temporizador_lectura_transito += delta
			if _temporizador_lectura_transito >= TIEMPO_LECTURA_TRANSITO:
				cerrar()
			return
		if _puede_cerrar_automaticamente():
			_temporizador_cierre_automatico += delta
			if _temporizador_cierre_automatico >= _obtener_tiempo_lectura_cierre():
				cerrar()
		else:
			_temporizador_cierre_automatico = 0.0
		return

	# Acumula tiempo y revela varios caracteres por fotograma cuando hace falta.
	# Así la velocidad no queda limitada a un carácter por frame.
	_temporizador_texto += delta
	var caracteres_a_revelar := int(_temporizador_texto / _intervalo_caracter)
	if caracteres_a_revelar <= 0:
		return

	_temporizador_texto -= float(caracteres_a_revelar) * _intervalo_caracter
	_indice_caracter = mini(_indice_caracter + caracteres_a_revelar, _texto_completo.length())
	text_label.text = _texto_completo.substr(0, _indice_caracter)
	_actualizar_boton_accion()
	if _indice_caracter >= _texto_completo.length():
		_marcar_recuerdo_pendiente_mostrado()
		_marcar_variante_pendiente_mostrada()
		# El cierre de una línea de tránsito se aplaza en _process para dejarla visible.


func _input(event: InputEvent) -> void:
	if not _abierto:
		return

	# Android/iOS envían InputEventScreenTouch, que no necesariamente activa
	# primary_action. Se procesa aquí antes de que el evento llegue al mundo.
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		if toque.pressed:
			if dialogue_panel == null or not is_instance_valid(dialogue_panel) or not dialogue_panel.get_global_rect().has_point(toque.position):
				get_viewport().set_input_as_handled()
				return
			# También se registra si el toque cae sobre un botón: así no se
			# procesa dos veces cuando Godot emite el clic de ratón equivalente.
			_ultimo_toque_dialogo_msec = Time.get_ticks_msec()
			if _procesar_toque_dialogo(toque.position):
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("primary_action"):
		# Godot puede emular el toque como clic de ratón. Evita que un mismo
		# toque avance dos líneas al llegar también como InputEventMouseButton.
		if event is InputEventMouseButton and Time.get_ticks_msec() - _ultimo_toque_dialogo_msec < 250:
			get_viewport().set_input_as_handled()
			return
		# Los clics sobre controles de diálogo pertenecen a la interfaz.
		if event is InputEventMouseButton:
			var posicion_mouse := get_viewport().get_mouse_position()
			if dialogue_panel == null or not is_instance_valid(dialogue_panel) or not dialogue_panel.get_global_rect().has_point(posicion_mouse):
				get_viewport().set_input_as_handled()
				return
			if _tienda_mercado != null and is_instance_valid(_tienda_mercado) and _tienda_mercado.visible and _tienda_mercado.get_global_rect().has_point(posicion_mouse):
				return
			if _selector_items != null and _selector_items.visible and _selector_items.get_global_rect().has_point(posicion_mouse):
				return
			if _selector_conversacion != null and _selector_conversacion.visible and _selector_conversacion.get_global_rect().has_point(posicion_mouse):
				return
			# Las respuestas también son controles interactivos: el clic no debe
			# convertirse en un avance del diálogo antes de llegar al Button.
			if _respuestas_container != null and _respuestas_container.visible and _respuestas_container.get_global_rect().has_point(posicion_mouse):
				return
			if action_button != null and action_button.visible and action_button.get_global_rect().has_point(posicion_mouse):
				return
			if cancel_button != null and cancel_button.visible and cancel_button.get_global_rect().has_point(posicion_mouse):
				return
			if _boton_tienda_mercado != null and _boton_tienda_mercado.visible and _boton_tienda_mercado.get_global_rect().has_point(posicion_mouse):
				return
			if _boton_regalo != null and _boton_regalo.visible and _boton_regalo.get_global_rect().has_point(posicion_mouse):
				return
			if _boton_preguntar_item != null and _boton_preguntar_item.visible and _boton_preguntar_item.get_global_rect().has_point(posicion_mouse):
				return
			# Si el diálogo está esperando una respuesta relevante, los clics
			# fuera de los botones no pueden avanzar ni cerrar esa decisión.
			if not _respuestas.is_empty():
				get_viewport().set_input_as_handled()
				return
		_avanzar()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey

		if not key_event.pressed or key_event.echo:
			return

		if key_event.keycode == KEY_ESCAPE:
			if _tienda_mercado != null and is_instance_valid(_tienda_mercado) and _tienda_mercado.visible:
				_cerrar_tienda_mercado()
			elif _selector_items != null and _selector_items.visible:
				_cerrar_selector_items()
			elif _selector_conversacion != null and _selector_conversacion.visible:
				_cerrar_selector_conversacion()
			else:
				# Cierre de emergencia: nunca dejar al jugador atrapado en un
				# diálogo si una opción o interfaz secundaria quedó bloqueada.
				cerrar()
			get_viewport().set_input_as_handled()
			return

		if event.is_action_pressed("inventory"):
			# El inventario no se superpone a una conversación. Se consume la
			# tecla para evitar que se abra detrás del panel de diálogo.
			get_viewport().set_input_as_handled()
			return


func _procesar_toque_dialogo(posicion: Vector2) -> bool:
	if dialogue_panel == null or not is_instance_valid(dialogue_panel):
		return false
	if not dialogue_panel.get_global_rect().has_point(posicion):
		return false

	# Los paneles secundarios y sus botones conservan su propia interacción.
	var controles_interactivos: Array[Control] = [
		_tienda_mercado,
		_selector_items,
		_selector_conversacion,
		action_button,
		cancel_button,
		_boton_regalo,
		_boton_preguntar_item,
		_boton_tienda_mercado
	]
	for control in controles_interactivos:
		if _toque_sobre_control(control, posicion):
			return false

	# Las respuestas son decisiones explícitas: tocar el resto del panel no
	# debe seleccionar una opción ni saltarse la espera.
	if not _respuestas.is_empty():
		if _toque_sobre_control(_respuestas_container, posicion):
			return false
		return true

	# Primer toque: completar la línea. Segundo toque: avanzar.
	_avanzar()
	return true


func _toque_sobre_control(control: Control, posicion: Vector2) -> bool:
	return (
		control != null
		and is_instance_valid(control)
		and control.is_visible_in_tree()
		and control.get_global_rect().has_point(posicion)
	)


func _cerrar_inventarios_activos() -> void:
	for inventario in get_tree().get_nodes_in_group("inventory"):
		if is_instance_valid(inventario) and inventario.has_method("esta_abierto") and bool(inventario.call("esta_abierto")):
			inventario.call("cerrar")


func esta_abierto() -> bool:
	return _abierto


## Revierte el estado provisional si el contenido no permite iniciar la charla.
## Evita conservar una referencia al NPC cuando la apertura devuelve false.
func _limpiar_apertura_fallida() -> void:
	_fuente = null
	_contexto_rutina_conversacion.clear()
	_lineas.clear()
	_acciones.clear()
	_respuestas.clear()
	_dialogo_en_transito = false
	_usa_menu_social = false
	_recuerdo_pendiente_mostrar.clear()
	_personaje_recuerdo_pendiente = ""
	_variante_pendiente_mostrar.clear()
	_personaje_variante_pendiente = ""
	_ciclo_variante_pendiente = ""
	if is_instance_valid(_dialogue_background):
		_dialogue_background.visible = false


func abrir_desde(fuente: Creature) -> bool:

	if fuente == null or not is_instance_valid(fuente):
		
		return false

	if not fuente is Creature:
		
		return false

	var datos_variant: Variant = fuente.get_dialogue_data()

	if not datos_variant is Dictionary:
		return false

	return abrir(datos_variant as Dictionary, fuente)


func abrir(datos: Dictionary, fuente: Creature = null, iniciativa_directa: bool = false) -> bool:
	# No reemplazar una conversación activa: hacerlo dejaría al NPC anterior
	# pausado y perdería las opciones y el progreso del diálogo abierto.
	if _abierto:
		return false
	_recuerdo_pendiente_mostrar.clear()
	_usa_menu_social = false
	_personaje_recuerdo_pendiente = ""
	_variante_pendiente_mostrar.clear()
	_personaje_variante_pendiente = ""
	_ciclo_variante_pendiente = ""
	_fuente = fuente
	_contexto_rutina_conversacion = _capturar_contexto_rutina_actual()

	var datos_seleccionados := datos.duplicate(true) if iniciativa_directa else _seleccionar_dialogo(datos)
	var lineas := _normalizar_lineas(datos_seleccionados)
	if lineas.is_empty():
		_limpiar_apertura_fallida()
		return false

	if dialogue_panel == null:
		_crear_interfaz()

	if dialogue_panel == null:
		_limpiar_apertura_fallida()
		return false

	_fuente = fuente
	_actualizar_fondo_dialogo(datos_seleccionados)

	if is_instance_valid(_fuente):
		var personaje_id := _fuente.get_personaje_game_id().strip_edges()
		if not personaje_id.is_empty():
			if mission_manager != null:
				mission_manager.registrar_dialogo_desde_fuente(personaje_id, str(datos_seleccionados.get("clave", "principal")), _fuente)
			if not iniciativa_directa and mission_manager != null:
				# Sólo hay que volver a seleccionar si el registro de misión pudo
				# cambiar requisitos. Sin gestor, repetir la selección puede sortear
				# otra variante social aunque el estado del mundo no haya cambiado.
				var datos_actualizados := _seleccionar_dialogo(datos)
				if datos_actualizados != datos_seleccionados:
					datos_seleccionados = datos_actualizados
					lineas = _normalizar_lineas(datos_seleccionados)
					if lineas.is_empty():
						_limpiar_apertura_fallida()
						return false

	var recuerdo_para_mencionar: Dictionary = {}
	if not iniciativa_directa and _es_dialogo_cotidiano(datos_seleccionados) and relationship_system != null and is_instance_valid(_fuente):
		var id_recuerdo := _fuente.get_personaje_game_id().strip_edges()
		if not id_recuerdo.is_empty():
			var recuerdo_candidato: Dictionary = relationship_system.obtener_recuerdo_pendiente_mencionar(id_recuerdo)
			var dialogo_recuerdo := _crear_dialogo_recuerdo_social(recuerdo_candidato)
			if not dialogo_recuerdo.is_empty():
				recuerdo_para_mencionar = recuerdo_candidato
				datos_seleccionados = dialogo_recuerdo
				lineas = _normalizar_lineas(datos_seleccionados)

	if not iniciativa_directa:
		_anexar_estado_actividad_dialogo(datos_seleccionados, lineas)

	_preparar_registro_variante(datos_seleccionados)
	_lineas = lineas
	_acciones.clear()
	_respuestas.clear()
	var respuestas_variant: Variant = datos_seleccionados.get("respuestas", datos_seleccionados.get("choices", []))
	if respuestas_variant is Array:
		for respuesta_variant in respuestas_variant as Array:
			if respuesta_variant is Dictionary and _respuestas.size() < 4:
				_respuestas.append((respuesta_variant as Dictionary).duplicate(true))
	# Registrar el origen incluso si el jugador rechaza el encargo. Así puede
	# volver a encontrarlo al preguntar si el NPC necesita ayuda.
	if mission_manager != null and is_instance_valid(_fuente):
		var acciones_oferta_variant: Variant = datos_seleccionados.get("acciones", [])
		if acciones_oferta_variant is Array:
			for accion_oferta_variant in acciones_oferta_variant as Array:
				if not accion_oferta_variant is Dictionary:
					continue
				var accion_oferta := accion_oferta_variant as Dictionary
				if str(accion_oferta.get("tipo", "")).strip_edges().to_lower() == "aceptar_mision":
					mission_manager.registrar_origen_mision(
						str(accion_oferta.get("mision_clave", "")).strip_edges(),
						_fuente.get_personaje_game_id().strip_edges()
					)
	_dialogo_en_transito = _es_dialogo_en_transito(datos_seleccionados)
	var acciones_final_variant: Variant = datos_seleccionados.get("acciones", [])
	var tiene_accion_exclusiva := _dialogo_tiene_accion_final_exclusiva(acciones_final_variant)
	_usa_menu_social = _debe_usar_menu_social(datos_seleccionados, iniciativa_directa, tiene_accion_exclusiva)
	if _usa_menu_social:
		# Las opciones propias del diálogo se conservan. El menú general sólo
		# se usa como alternativa cuando el contenido no declara decisiones.
		if _respuestas.is_empty():
			_respuestas = _crear_menu_principal_social()
		_acciones.clear()
	_limpiar_botones_respuesta()

	if is_instance_valid(_fuente):
		var personaje_id_social := _fuente.get_personaje_game_id().strip_edges()
		if not personaje_id_social.is_empty():
			var social: RelationshipSystemService = relationship_system
			if social != null:
				social.registrar_dialogo(personaje_id_social, str(datos_seleccionados.get("clave", "principal")))

	var acciones_variant: Variant = datos_seleccionados.get("acciones", [])
	if acciones_variant is Array:
		for accion_variant in acciones_variant as Array:
			if accion_variant is Dictionary:
				_acciones.append((accion_variant as Dictionary).duplicate(true))
	if _usa_menu_social:
		_acciones.clear()

	_indice_linea = 0
	_cerrar_inventarios_activos()
	_abierto = true

	if is_instance_valid(_fuente):
		_fuente.pausar_movimiento_temporal()
		var sistema_rutinas := get_tree().get_first_node_in_group("npc_schedule_system")
		if is_instance_valid(sistema_rutinas) and sistema_rutinas.has_method("pausar_npc_por_dialogo"):
			sistema_rutinas.call("pausar_npc_por_dialogo", _fuente)
		else:
			_fuente.set_meta("dialogo_rutina_pausada", true)

	dialogue_panel.visible = true
	if _boton_regalo != null:
		_boton_regalo.visible = not _dialogo_en_transito
	if _boton_preguntar_item != null:
		_boton_preguntar_item.visible = not _dialogo_en_transito
	if _boton_tienda_mercado != null:
		_boton_tienda_mercado.visible = not _dialogo_en_transito and _puede_abrir_tienda_con_npc()
	if not recuerdo_para_mencionar.is_empty() and relationship_system != null:
		_recuerdo_pendiente_mostrar = recuerdo_para_mencionar.duplicate(true)
		_personaje_recuerdo_pendiente = _fuente.get_personaje_game_id().strip_edges() if is_instance_valid(_fuente) else ""
	_mostrar_linea_actual()

	var hablante := str(_lineas[0].get("hablante", "")).strip_edges()
	if hablante.is_empty() and is_instance_valid(_fuente):
		hablante = _fuente.get_nombre()

	speaker_label.text = hablante
	dialogue_started.emit(hablante)
	Events.dialog_opened.emit(hablante, _texto_completo)

	return true


## Abre una iniciativa social del NPC sin que las variantes cotidianas
## del diálogo normal sustituyan la pregunta contextual.
func abrir_iniciativa_npc(datos: Dictionary, fuente: Creature) -> bool:
	if not is_instance_valid(fuente) or _abierto:
		return false
	# Toda iniciativa dirigida al jugador entra al mismo flujo social. Las
	# opciones individuales deciden si la conversación continúa o se despide.
	var datos_unificados := datos.duplicate(true)
	if not datos_unificados.has("_continuar_menu_social"):
		datos_unificados["_continuar_menu_social"] = true
	return abrir(datos_unificados, fuente, true)


func _debe_usar_menu_social(
	datos_dialogo: Dictionary,
	_iniciativa_directa: bool,
	tiene_accion_exclusiva: bool
) -> bool:
	if not is_instance_valid(_fuente) or _dialogo_en_transito or tiene_accion_exclusiva:
		return false
	if bool(datos_dialogo.get("_sin_menu_social", false)):
		return false
	# Una iniciativa explícita debe conservar sus opciones aunque el contenido
	# reutilice una etiqueta lineal para describir el saludo inicial.
	if bool(datos_dialogo.get("_continuar_menu_social", false)):
		return true
	var tipo_contenido := str(datos_dialogo.get("tipo_contenido", "")).strip_edges().to_lower()
	if tipo_contenido in ["historia", "story", "cinematica", "lineal"]:
		return false
	# Todo diálogo cotidiano puede terminar con opciones sociales. Las escenas
	# lineales, las cinemáticas y los casos sin menú ya quedaron filtrados arriba.
	return true


## Estas acciones requieren una resolución propia y no deben mezclarse con
## las opciones habituales de conversación.
func _dialogo_tiene_accion_final_exclusiva(acciones_variant: Variant) -> bool:
	if not acciones_variant is Array:
		return false
	for accion_variant in acciones_variant as Array:
		if not accion_variant is Dictionary:
			continue
		var tipo := str((accion_variant as Dictionary).get("tipo", "")).strip_edges().to_lower()
		if tipo in ["aceptar_mision", "seguir_jugador", "evento_social"]:
			return true
	return false


func cerrar() -> void:
	if not _abierto:
		return

	_abierto = false
	_lineas.clear()
	_respuestas.clear()
	_usa_menu_social = false
	_menu_social_actual = ""
	_limpiar_botones_respuesta()
	_indice_linea = 0
	_texto_completo = ""
	_indice_caracter = 0
	_temporizador_texto = 0.0
	_temporizador_cierre_automatico = 0.0

	if is_instance_valid(_fuente):
		var sistema_rutinas := get_tree().get_first_node_in_group("npc_schedule_system")
		if is_instance_valid(sistema_rutinas) and sistema_rutinas.has_method("reanudar_npc_por_dialogo"):
			sistema_rutinas.call("reanudar_npc_por_dialogo", _fuente)
		else:
			_fuente.remove_meta("dialogo_rutina_pausada")
		_fuente.remove_meta("dialogo_rutina_pausa_minuto")
		_fuente.reanudar_movimiento_temporal()

	_fuente = null
	_dialogo_en_transito = false
	_contexto_rutina_conversacion.clear()
	_acciones.clear()
	_recuerdo_pendiente_mostrar.clear()
	_personaje_recuerdo_pendiente = ""
	_variante_pendiente_mostrar.clear()
	_personaje_variante_pendiente = ""
	_ciclo_variante_pendiente = ""

	if action_button != null:
		action_button.visible = false
	if cancel_button != null:
		cancel_button.visible = false
	_cerrar_tienda_mercado()
	_cerrar_selector_items()
	_cerrar_selector_conversacion()
	if dialogue_panel != null:
		dialogue_panel.visible = false
	if is_instance_valid(_dialogue_background):
		_dialogue_background.visible = false

	dialogue_finished.emit()
	Events.dialog_closed.emit()


func _avanzar() -> void:
	# El avance del teclado nunca debe saltarse un selector, inventario de
	# interacción o tienda que esté abierto sobre la conversación.
	for panel_secundario in [_selector_conversacion, _selector_items, _tienda_mercado]:
		if panel_secundario != null and is_instance_valid(panel_secundario) and panel_secundario.visible:
			return
	if _indice_caracter < _texto_completo.length():
		_indice_caracter = _texto_completo.length()
		text_label.text = _texto_completo
		_marcar_recuerdo_pendiente_mostrado()
		_marcar_variante_pendiente_mostrada()
		# Completar la línea manualmente debe actualizar también el estado de
		# las respuestas y acciones finales. Sin esto, _process ya no vuelve a
		# entrar en el revelado y el diálogo puede quedarse bloqueado al final.
		_actualizar_boton_accion()
		return

	if _indice_linea >= _lineas.size() - 1 and not _respuestas.is_empty():
		_actualizar_boton_accion()
		if (
			_respuestas_container != null
			and is_instance_valid(_respuestas_container)
			and _respuestas_container.visible
			and _respuestas_container.get_child_count() > 0
		):
			return
		# Si las respuestas no pudieron materializarse, nunca dejar el diálogo
		# esperando una selección invisible.
		_respuestas.clear()

	# La acción final debe poder ejecutarse también con la tecla de avanzar.
	# De lo contrario, el botón funciona con ratón pero el teclado cierra la
	# conversación y omite la misión, evento o seguimiento pendiente.
	if _indice_linea >= _lineas.size() - 1 and not _acciones.is_empty():
		_ejecutar_accion_dialogo()
		return

	_indice_linea += 1

	if _indice_linea >= _lineas.size():
		cerrar()
		return

	_mostrar_linea_actual()


## Consume el recuerdo sólo cuando el jugador ha podido ver la primera línea completa.
## Cerrar el diálogo durante el texto progresivo no lo marca como mencionado.
func _marcar_recuerdo_pendiente_mostrado() -> void:
	if _recuerdo_pendiente_mostrar.is_empty() or relationship_system == null:
		return
	if _personaje_recuerdo_pendiente.is_empty():
		return
	var indice := int(_recuerdo_pendiente_mostrar.get("_indice_recuerdo", -1))
	var uid := str(_recuerdo_pendiente_mostrar.get("recuerdo_uid", ""))
	if indice < 0:
		return
	if relationship_system.marcar_recuerdo_mencionado(_personaje_recuerdo_pendiente, indice, uid):
		_recuerdo_pendiente_mostrar.clear()
		_personaje_recuerdo_pendiente = ""


## Prepara el registro de una variante que debe dejar de repetirse tras verla.
func _preparar_registro_variante(datos_dialogo: Dictionary) -> void:
	_variante_pendiente_mostrar.clear()
	_personaje_variante_pendiente = ""
	_ciclo_variante_pendiente = ""
	if relationship_system == null or not is_instance_valid(_fuente):
		return
	var clave := str(datos_dialogo.get("clave", "")).strip_edges()
	var ciclo := _obtener_ciclo_variante(datos_dialogo)
	if clave.is_empty() or ciclo.is_empty():
		return
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	_variante_pendiente_mostrar = datos_dialogo.duplicate(true)
	_personaje_variante_pendiente = personaje_id
	_ciclo_variante_pendiente = ciclo


## Las variantes sociales y de misión son únicas; las estacionales reaparecen
## sólo en el siguiente año del calendario del mundo.
func _obtener_ciclo_variante(variante: Dictionary) -> String:
	var repeticion := str(variante.get("repeticion", "")).strip_edges().to_lower()
	var contexto: Dictionary = {}
	if relationship_system != null and relationship_system.has_method("obtener_contexto_temporal"):
		var contexto_variant: Variant = relationship_system.call("obtener_contexto_temporal")
		if contexto_variant is Dictionary:
			contexto = contexto_variant
	var anio := int(contexto.get("anio", 0))
	var dia := int(contexto.get("dia", 0))
	var calendario_cargado := bool(contexto.get("calendario_cargado", false))
	var estacion_id := str(contexto.get("estacion_id", "")).strip_edges()
	var requisito_social_variant: Variant = variante.get("requisito_social", {})
	var requisito_mision_variant: Variant = variante.get("requisito", {})
	var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
	if repeticion == "siempre":
		return ""
	if repeticion == "unica":
		return "unica"
	if repeticion in ["diaria", "diario", "semanal", "semanalmente", "estacional", "por_estacion", "anual", "anualmente"] and not calendario_cargado:
		return ""
	if repeticion == "diaria" or repeticion == "diario":
		return "dia:%d:%d" % [anio, dia]
	if repeticion == "semanal" or repeticion == "semanalmente":
		var semana := int(floor(float(maxi(dia, 1) - 1) / 7.0))
		return "semana:%d:%d" % [anio, semana]
	if repeticion == "estacional" or repeticion == "por_estacion":
		if estacion_id.is_empty():
			return ""
		return "estacion:%d:%s" % [anio, estacion_id]
	if repeticion == "anual" or repeticion == "anualmente":
		return "anio:%d" % anio
	if repeticion == "social" or (requisito_social_variant is Dictionary and not (requisito_social_variant as Dictionary).is_empty()):
		return "unica"
	if requisito_mision_variant is Dictionary and not (requisito_mision_variant as Dictionary).is_empty():
		return "unica"
	if requisito_contextual_variant is Dictionary and not (requisito_contextual_variant as Dictionary).is_empty():
		var requisito_contextual := requisito_contextual_variant as Dictionary
		if requisito_contextual.has("dias_del_anio") or requisito_contextual.has("dias_de_estacion") or requisito_contextual.has("dia_de_estacion_min") or requisito_contextual.has("dia_de_estacion_max"):
			return "anio:%d" % anio
		if requisito_contextual.has("estaciones"):
			return "estacion:%d:%s" % [anio, str(contexto.get("estacion_id", ""))]
		if requisito_contextual.has("periodos"):
			return "periodo:%d:%s" % [anio, str(contexto.get("periodo", ""))]
		return "dia:%d:%d" % [anio, dia]
	return ""


func _variante_ya_mostrada(variante: Dictionary, personaje_id: String) -> bool:
	var clave := str(variante.get("clave", "")).strip_edges()
	var ciclo := _obtener_ciclo_variante(variante)
	if clave.is_empty() or ciclo.is_empty() or relationship_system == null:
		return false
	return relationship_system.variante_dialogo_ya_mostrada(personaje_id, clave, ciclo)


func _marcar_variante_pendiente_mostrada() -> void:
	if _variante_pendiente_mostrar.is_empty() or relationship_system == null:
		return
	if _personaje_variante_pendiente.is_empty() or _ciclo_variante_pendiente.is_empty():
		return
	var clave := str(_variante_pendiente_mostrar.get("clave", "")).strip_edges()
	if relationship_system.registrar_variante_dialogo_mostrada(
		_personaje_variante_pendiente,
		clave,
		_ciclo_variante_pendiente
	):
		_variante_pendiente_mostrar.clear()
		_personaje_variante_pendiente = ""
		_ciclo_variante_pendiente = ""


func _mostrar_linea_actual() -> void:
	if _lineas.is_empty() or _indice_linea < 0 or _indice_linea >= _lineas.size():
		return

	var linea: Dictionary = _lineas[_indice_linea]

	var hablante := str(linea.get("hablante", "")).strip_edges()
	if hablante.is_empty() and is_instance_valid(_fuente):
		hablante = _fuente.get_nombre()

	var texto_base := str(
		linea.get(
			"texto",
			linea.get("text", "")
		)
	).strip_edges()
	var npc_hablante := _buscar_npc_hablante(hablante)
	var texto := _resolver_texto_por_personalidad(
		texto_base,
		linea.get("variantes_personalidad", {}),
		linea.get("variantes_relacion", {}),
		npc_hablante
	)
	var nombre_voz := hablante
	if nombre_voz.is_empty() and is_instance_valid(_fuente):
		nombre_voz = _fuente.get_nombre_visual()
	texto = NPC_VOICE_PROFILE.adaptar(texto, nombre_voz)

	speaker_label.text = hablante
	_actualizar_retrato(hablante)
	_texto_completo = texto
	_indice_caracter = 0
	_temporizador_texto = 0.0
	_temporizador_lectura_transito = 0.0
	_temporizador_cierre_automatico = 0.0
	_intervalo_caracter = INTERVALO_CARACTER_CINEMATICA if _estilo_cinematica_activo else (INTERVALO_CARACTER_CAMINANDO if _dialogo_requiere_lectura_lenta() else INTERVALO_CARACTER_NORMAL)
	text_label.text = ""
	_actualizar_boton_accion()


## Resuelve variantes declaradas en los datos narrativos usando el perfil social
## de Supabase y la relación guardada en la partida. Las claves son deterministas.
## Los NPC que están caminando hablan con un ritmo más pausado para que el
## jugador pueda leer el saludo sin que el diálogo desaparezca enseguida.
func _dialogo_requiere_lectura_lenta() -> bool:
	if _dialogo_en_transito:
		return true
	var actividad := str(_contexto_rutina_conversacion.get("actividad", "")).strip_edges()
	return _actividad_es_desplazamiento(actividad)


func _buscar_npc_hablante(nombre_hablante: String) -> Creature:
	return DIALOGUE_PORTRAIT_RESOLVER.buscar_npc_hablante(
		get_tree(),
		_fuente,
		nombre_hablante
	)


func _resolver_texto_por_personalidad(
	texto_base: String,
	variantes_personalidad_variant: Variant,
	variantes_relacion_variant: Variant,
	npc_hablante: Creature = null
) -> String:
	return DIALOGUE_PERSONALITY_RESOLVER.resolver_texto_por_personalidad(
		relationship_system,
		texto_base,
		variantes_personalidad_variant,
		variantes_relacion_variant,
		npc_hablante
	)


func _actualizar_fondo_dialogo(datos_dialogo: Dictionary) -> void:
	if not is_instance_valid(_dialogue_background):
		return
	var ruta := str(datos_dialogo.get("fondo", datos_dialogo.get("imagen_fondo", ""))).strip_edges()
	if ruta.is_empty() or not ruta.begins_with("res://") or not ResourceLoader.exists(ruta):
		_dialogue_background.texture = null
		_dialogue_background.visible = false
		return
	var textura := ResourceLoader.load(ruta) as Texture2D
	_dialogue_background.texture = textura
	_dialogue_background.visible = textura != null


func _actualizar_retrato(hablante: String) -> void:
	if portrait_rect == null:
		return

	var textura: Texture2D = DIALOGUE_PORTRAIT_RESOLVER.resolver_textura(
		get_tree(),
		_fuente,
		hablante
	)
	portrait_rect.texture = textura
	var mostrar_retrato := textura != null and not _dialogue_compacto
	portrait_rect.visible = mostrar_retrato
	if is_instance_valid(_portrait_frame):
		_portrait_frame.visible = mostrar_retrato



## Los encuentros durante un desplazamiento son breves: el NPC no se detiene a conversar.
func _es_dialogo_en_transito(dialogo: Dictionary) -> bool:
	# El tránsito físico no debe convertir una conversación normal en un saludo
	# que desaparece solo. El modo breve requiere una declaración explícita del dato.
	return bool(dialogo.get("_dialogo_breve_sin_opciones", false))


func _es_dialogo_cotidiano(dialogo: Dictionary) -> bool:
	var clave := str(dialogo.get("clave", "")).strip_edges().to_lower()
	return clave == "principal" or clave.begins_with("rutina_")


func _crear_dialogo_recuerdo_social(recuerdo: Dictionary) -> Dictionary:
	if recuerdo.is_empty() or not is_instance_valid(_fuente):
		return {}
	var nombre := _fuente.get_nombre_visual().strip_edges()
	var clave_nombre := nombre.to_lower()
	var tipo := str(recuerdo.get("tipo", "")).strip_edges()
	var texto := ""
	if tipo == "regalo":
		var item_nombre := str(recuerdo.get("item_nombre", "")).strip_edges()
		if item_nombre.is_empty():
			return {}
		var reaccion := str(recuerdo.get("reaccion", "neutral")).strip_edges().to_lower()
		match clave_nombre:
			"elian":
				texto = "Por cierto, todavía tengo presente el %s que me regalaste. Me ha alegrado tener ese detalle cerca." % item_nombre if reaccion in ["encanta", "gusta"] else "He estado pensando en el %s que me diste. Gracias por acordarte de mí." % item_nombre
			"bruna":
				texto = "Le encontré utilidad al %s que me trajiste. No suelo decirlo, pero fue un buen regalo." % item_nombre if reaccion in ["encanta", "gusta"] else "Sobre el %s que me diste: gracias por el gesto. Lo tengo presente." % item_nombre
			"darven":
				texto = "El %s que me entregaste me ha resultado útil. Aprecio que hayas pensado en ello." % item_nombre if reaccion in ["encanta", "gusta"] else "Quería agradecerte de nuevo el %s. Fue un gesto considerado." % item_nombre
			"saira":
				texto = "Me acordé del %s que me regalaste. Me hizo ilusión; fue un detalle bonito." % item_nombre if reaccion in ["encanta", "gusta"] else "Me acuerdo del %s que me diste. Gracias por el detalle." % item_nombre
			"narel":
				texto = "He conservado el %s que me diste. Es interesante cómo un objeto puede adquirir significado por su contexto." % item_nombre if reaccion in ["encanta", "gusta"] else "Recuerdo el %s que me entregaste. Gracias por el detalle." % item_nombre
			"ivo":
				texto = "Sigo usando el %s que me regalaste. Gracias, me gustó que te acordaras de mí." % item_nombre
			"nima":
				texto = "Todavía tengo el %s que me regalaste. Me hizo ilusión que pensaras en mí." % item_nombre
			"mara":
				texto = "Quería agradecerte otra vez el %s. Fue un detalle considerado." % item_nombre
			_:
				texto = "Quería agradecerte otra vez el %s." % item_nombre
	elif tipo == "tema_conversacion":
		var titulo_tema := str(recuerdo.get("titulo", "aquella conversación")).strip_edges()
		var frase_jugador := str(recuerdo.get("frase_jugador", "")).strip_edges()
		if frase_jugador.is_empty():
			return {}
		match clave_nombre:
			"elian":
				texto = "Oye, me acordé de lo que hablamos sobre %s. ¿Has pensado algo más desde entonces?" % titulo_tema
			"bruna":
				texto = "Volví a pensar en lo que hablamos de %s. ¿Llegaste a alguna conclusión?" % titulo_tema
			"darven":
				texto = "Quería retomar nuestra charla sobre %s. ¿Has observado algo nuevo?" % titulo_tema
			"saira":
				texto = "Me acordé de nuestra conversación sobre %s. ¿Supiste algo más?" % titulo_tema
			"narel":
				texto = "He seguido dándole vueltas a lo que hablamos sobre %s. ¿Encontraste algo que cambie tu idea?" % titulo_tema
			"ivo":
				texto = "Oye, la otra vez hablamos de %s. ¿Cómo te fue con eso al final?" % titulo_tema
			"nima":
				texto = "Me quedé pensando en lo que comentaste sobre %s. ¿Averiguaste algo más?" % titulo_tema
			"mara":
				texto = "Me acordé de nuestra charla sobre %s. Si todavía quieres hablar de eso, te escucho." % titulo_tema
			_:
				texto = "Me acordé de lo que hablamos sobre %s. ¿Ha cambiado algo desde entonces?" % titulo_tema
	elif tipo == "evento_social":
		var evento := str(recuerdo.get("evento", "")).strip_edges().to_lower()
		var contexto_variant: Variant = recuerdo.get("contexto", {})
		var contexto: Dictionary = contexto_variant if contexto_variant is Dictionary else {}
		var detalle := str(contexto.get("asunto", contexto.get("descripcion", ""))).strip_edges()
		var frase_jugador := str(contexto.get("respuesta_jugador", "")).strip_edges()
		var frase := ""
		match evento:
			"promesa_cumplida":
				frase = "Cumpliste lo que me prometiste. No lo he olvidado."
			"promesa_rota":
				frase = "Sigo recordando que no cumpliste lo que me prometiste. Me cuesta dejarlo atrás."
			"mentir":
				frase = "Todavía tengo presente aquella mentira. Necesitaré tiempo para recuperar la confianza."
			"decir_verdad":
				frase = "He pensado en lo que me dijiste. Aprecio que hayas sido sincero conmigo."
			"traicionar":
				frase = "Lo que ocurrió entre nosotros fue importante. No puedo fingir que la confianza sigue igual."
			"faltar_respeto":
				frase = "No he olvidado cómo me hablaste aquella vez. Espero que podamos tratarnos con más consideración."
			"ayudar":
				frase = "Recuerdo que estuviste ahí para ayudarme. No doy ese gesto por sentado."
			"apoyar":
				frase = "Me acuerdo de que me apoyaste cuando lo necesitaba. Significó bastante."
			"compartir_conocimiento":
				frase = "He seguido pensando en lo que compartiste conmigo. Me resultó útil escucharte."
			"demostrar_habilidad":
				frase = "Recuerdo lo que me demostraste. Has dejado una buena impresión."
			_:
				return {}
		if not detalle.is_empty():
			frase = detalle + ": " + frase
		if not frase_jugador.is_empty() and evento in ["mentir", "decir_verdad", "compartir_conocimiento"]:
			frase += " También recuerdo lo que me dijiste."
		match clave_nombre:
			"elian":
				texto = "Quería hablarte de algo que todavía recuerdo. " + frase
			"bruna":
				texto = frase + " Prefiero ser clara contigo."
			"darven":
				texto = "Hay algo que considero importante dejar claro. " + frase
			"saira":
				texto = "Oye, hay algo de lo que pasó que todavía me ronda. " + frase
			"narel":
				texto = "He estado pensando en lo ocurrido. " + frase
			"ivo":
				texto = "Oye, quería decirte algo sobre lo que pasó. " + frase
			"nima":
				texto = "Hay algo de lo que pasó que sigo teniendo presente. " + frase
			"mara":
				texto = "Quería decirte que recuerdo lo que pasó entre nosotros. " + frase
			_:
				texto = frase
	else:
		return {}
	if texto.is_empty():
		return {}
	return {
		"clave": "recuerdo_social",
		"lineas": [{"hablante": nombre, "texto": texto}]
	}

func _seleccionar_dialogo(datos: Dictionary) -> Dictionary:
	var variantes_variant: Variant = datos.get("variantes", [])
	var personaje_id := _obtener_personaje_id_actual()

	if not variantes_variant is Array:
		# Aunque el registro no tenga variantes, la primera conversación debe
		# conservar sus líneas de presentación antes de usar texto de rutina.
		if not personaje_id.is_empty() and relationship_system != null:
			var estado_inicial := relationship_system.obtener_estado_dialogo(personaje_id)
			if (
				bool(estado_inicial.get("primera_vez", false))
				and (datos.has("lineas") or datos.has("texto"))
				and _variante_tiene_lineas_validas(datos)
			):
				return datos.duplicate(true)
		var dialogo_rutina_sin_variantes := _crear_dialogo_rutina_contextual()
		return dialogo_rutina_sin_variantes if not dialogo_rutina_sin_variantes.is_empty() else datos.duplicate(true)

	var principal: Dictionary = {}
	var mejor_mision: Dictionary = {}
	var prioridad_mision := -2147483648
	var especificidad_mision := -1
	var mission_manager_local: MissionManagerService = mission_manager
	for variante_variant in variantes_variant as Array:
		if not variante_variant is Dictionary:
			continue

		var variante := (variante_variant as Dictionary).duplicate(true)
		if not _variante_cumple_condiciones(variante) or not _variante_tiene_lineas_validas(variante):
			continue
		var requisito_variant: Variant = variante.get("requisito", {})
		if requisito_variant is Dictionary:
			var requisito := requisito_variant as Dictionary
			if not requisito.is_empty():
				if (
					mission_manager_local != null
					and mission_manager_local.cumple_requisito_dialogo(requisito)
					and not _variante_ya_mostrada(variante, personaje_id)
				):
					var prioridad := int(variante.get("prioridad", 0))
					var especificidad := _obtener_especificidad_variante(variante)
					if (
						mejor_mision.is_empty()
						or prioridad > prioridad_mision
						or (
							prioridad == prioridad_mision
							and (
								especificidad > especificidad_mision
								or (
									especificidad == especificidad_mision
									and str(variante.get("clave", "")) < str(mejor_mision.get("clave", ""))
								)
							)
						)
					):
						mejor_mision = variante
						prioridad_mision = prioridad
						especificidad_mision = especificidad
				continue

		if str(variante.get("clave", "")).strip_edges().to_lower() == "principal":
			principal = variante

	# Las variantes de misión elegibles conservan prioridad; si coinciden varias,
	# se selecciona la de mayor prioridad y no la primera según el orden del JSON.
	if not mejor_mision.is_empty():
		return mejor_mision

	# La presentación inicial no debe quedar desplazada por una frase de rutina
	# ni por una variante social.
	if not personaje_id.is_empty():
		var estado_inicial := relationship_system.obtener_estado_dialogo(personaje_id) if relationship_system != null else {}
		if bool(estado_inicial.get("primera_vez", false)):
			if not principal.is_empty():
				return principal.duplicate(true)
			if (datos.has("lineas") or datos.has("texto")) and _variante_tiene_lineas_validas(datos):
				return datos.duplicate(true)

		var condicionada := _seleccionar_variante_condicionada(variantes_variant as Array, personaje_id)
		if not condicionada.is_empty():
			return condicionada

		var contextual := _seleccionar_variante_contextual(variantes_variant as Array, personaje_id)
		if not contextual.is_empty():
			return contextual

		var social: RelationshipSystemService = relationship_system
		if social != null:
			var variantes_sociales_disponibles: Array = []
			for variante_social_variant in variantes_variant as Array:
				if not variante_social_variant is Dictionary:
					continue
				var variante_social := variante_social_variant as Dictionary
				if (
					_variante_cumple_condiciones(variante_social)
					and _variante_tiene_lineas_validas(variante_social)
					and not _variante_ya_mostrada(variante_social, personaje_id)
				):
					variantes_sociales_disponibles.append(variante_social)
			var seleccion: Dictionary = social.seleccionar_variante_dialogo(variantes_sociales_disponibles, personaje_id)
			if not seleccion.is_empty() and str(seleccion.get("clave", "")).strip_edges().to_lower() != "principal":
				return seleccion.duplicate(true)

	var dialogo_rutina := _crear_dialogo_rutina_contextual()
	if not dialogo_rutina.is_empty():
		return dialogo_rutina

	if not principal.is_empty():
		return principal
	if _variante_tiene_lineas_validas(datos):
		return datos.duplicate(true)
	return {}

## Desempata variantes de igual prioridad favoreciendo la condición más concreta.
## Así el resultado no depende del orden en que Supabase entregue el JSON.
func _obtener_especificidad_variante(variante: Dictionary) -> int:
	var especificidad := 0
	for campo in ["requisito", "requisito_contextual", "requisito_social"]:
		var requisito_variant: Variant = variante.get(campo, {})
		if requisito_variant is Dictionary:
			especificidad += (requisito_variant as Dictionary).size()
	return especificidad


func _obtener_personaje_id_actual() -> String:
	if not is_instance_valid(_fuente):
		return ""
	return _fuente.get_personaje_game_id().strip_edges()


## Selecciona variantes del constructor visual aunque no tengan un requisito
## contextual o social heredado. La prioridad y especificidad hacen el resultado
## determinista, sin depender del orden del JSON recibido desde Supabase.
func _seleccionar_variante_condicionada(variantes: Array, personaje_id: String) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_prioridad := -2147483648
	var mejor_especificidad := -1
	for variante_variant in variantes:
		if not variante_variant is Dictionary:
			continue
		var variante := variante_variant as Dictionary
		var condiciones_variant: Variant = variante.get("_condiciones", [])
		if not condiciones_variant is Array or (condiciones_variant as Array).is_empty():
			continue
		if not _variante_cumple_condiciones(variante) or not _variante_tiene_lineas_validas(variante):
			continue
		if str(variante.get("clave", "")).strip_edges().to_lower() == "principal":
			continue
		if _variante_ya_mostrada(variante, personaje_id):
			continue
		var prioridad := int(variante.get("prioridad", 0))
		var especificidad := _obtener_especificidad_variante(variante)
		if (
			mejor.is_empty()
			or prioridad > mejor_prioridad
			or (
				prioridad == mejor_prioridad
				and especificidad > mejor_especificidad
			)
			or (
				prioridad == mejor_prioridad
				and especificidad == mejor_especificidad
				and str(variante.get("clave", "")) < str(mejor.get("clave", ""))
			)
		):
			mejor = variante.duplicate(true)
			mejor_prioridad = prioridad
			mejor_especificidad = especificidad
	return mejor


## Selecciona variantes condicionadas por el calendario del mundo.
## Una variante contextual puede combinar estación/día con requisitos sociales.
func _seleccionar_variante_contextual(variantes: Array, personaje_id: String) -> Dictionary:
	var social: RelationshipSystemService = relationship_system
	if social == null or not social.has_method("obtener_contexto_temporal"):
		return {}

	var contexto_variant: Variant = social.call("obtener_contexto_temporal")
	if not contexto_variant is Dictionary:
		return {}
	var contexto := contexto_variant as Dictionary
	if not bool(contexto.get("calendario_cargado", false)):
		return {}

	var relacion := social.obtener_relacion(personaje_id)
	var mejor: Dictionary = {}
	var mejor_prioridad := -2147483648
	var mejor_especificidad := -1

	for variante_variant in variantes:
		if not variante_variant is Dictionary:
			continue
		var variante := variante_variant as Dictionary
		if not _variante_cumple_condiciones(variante) or not _variante_tiene_lineas_validas(variante):
			continue
		var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
		if not requisito_contextual_variant is Dictionary:
			continue
		var requisito_contextual := requisito_contextual_variant as Dictionary
		if requisito_contextual.is_empty() or not _cumple_requisito_contextual(requisito_contextual, contexto):
			continue
		if _variante_ya_mostrada(variante, personaje_id):
			continue

		var requisito_social_variant: Variant = variante_variant.get("requisito_social", {})
		if requisito_social_variant is Dictionary:
			var requisito_social := requisito_social_variant as Dictionary
			if not requisito_social.is_empty() and not _cumple_requisito_social_contextual(requisito_social, relacion):
				continue

		var prioridad := int(variante.get("prioridad", 0))
		var especificidad := _obtener_especificidad_variante(variante)
		if (
			mejor.is_empty()
			or prioridad > mejor_prioridad
			or (
				prioridad == mejor_prioridad
				and (
					especificidad > mejor_especificidad
					or (
						especificidad == mejor_especificidad
						and str(variante.get("clave", "")) < str(mejor.get("clave", ""))
					)
				)
			)
		):
			mejor = variante.duplicate(true)
			mejor_prioridad = prioridad
			mejor_especificidad = especificidad

	return mejor


func _crear_dialogo_rutina_en_transito() -> Dictionary:
	return _crear_dialogo_rutina_contextual()


## Construye una respuesta desde el estado real que publica NPCScheduleSystem.
## El horario y la ubicación siguen siendo responsabilidad del sistema de rutinas;
## aquí sólo se adapta la conversación a ese estado.
func _crear_dialogo_rutina_contextual() -> Dictionary:
	if not is_instance_valid(_fuente):
		return {}

	var rutina_clave := str(_fuente.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var actividad := str(_fuente.datos.get("actividad_actual", "")).strip_edges().to_lower()
	var en_transito := bool(_fuente.get_meta("rutina_en_transito", false))
	var dentro_edificio := bool(_fuente.get_meta("rutina_en_edificio", false))
	if rutina_clave.is_empty() and ubicacion.is_empty() and actividad.is_empty() and not en_transito:
		return {}

	var nombre := _fuente.get_nombre_visual().strip_edges().to_lower()
	var destino := _nombre_ubicacion_rutina(ubicacion)
	var amable := _relacion_amable_actual()
	var texto := _obtener_saludo_contextual_supabase(
		en_transito,
		dentro_edificio,
		actividad,
		amable
	)
	if texto.is_empty():
		texto = _obtener_texto_rutina_supabase(
			nombre,
			rutina_clave,
			actividad,
			ubicacion,
			destino,
			amable
		)
	if texto.is_empty():
		texto = _obtener_texto_rutina_personaje(
			nombre,
			rutina_clave,
			actividad,
			destino,
			en_transito,
			dentro_edificio,
			amable
		)
	if texto.is_empty():
		return {}

	var clave_dialogo := "rutina_en_transito" if en_transito else "rutina_contextual"
	return {
		"clave": clave_dialogo,
		"lineas": [{"hablante": _fuente.get_nombre_visual(), "texto": texto}]
	}


## Obtiene variantes contextuales desde Supabase; Godot decide el estado.
func _obtener_saludo_contextual_supabase(
	en_transito: bool,
	dentro_edificio: bool,
	actividad: String,
	amable: bool
) -> String:
	if not is_instance_valid(_fuente):
		return ""
	# Ivo tiene condiciones de tránsito que dependen de Elian y de la compra de pan.
	# Se conserva esa selección específica en el motor hasta migrarla aparte.
	if _fuente.get_nombre_visual().strip_edges().to_lower() == "ivo":
		return ""
	if dentro_edificio and not _actividad_es_desplazamiento(actividad):
		return ""
	if not en_transito and not (dentro_edificio and _actividad_es_desplazamiento(actividad)):
		return ""
	var datos_dialogo: Dictionary = _fuente.get_dialogue_data()
	var saludos_variant: Variant = datos_dialogo.get("saludos_contextuales", {})
	if not saludos_variant is Dictionary:
		return ""
	var saludos := saludos_variant as Dictionary
	var clave := "dentro_edificio" if dentro_edificio else "transito"
	var contexto_variant: Variant = saludos.get(clave, {})
	if not contexto_variant is Dictionary:
		return ""
	var contexto := contexto_variant as Dictionary
	var tono := "amable" if amable else "formal"
	var plantilla := str(contexto.get(tono, contexto.get("formal", ""))).strip_edges()
	return _reemplazar_variables_dialogo(plantilla) if not plantilla.is_empty() else ""


## Selecciona textos de rutina almacenados en Supabase.
## Las condiciones y el estado del NPC siguen siendo calculados por Godot.
func _obtener_texto_rutina_supabase(
	nombre: String,
	rutina_clave: String,
	actividad: String,
	ubicacion: String,
	destino: String,
	amable: bool
) -> String:
	if not is_instance_valid(_fuente):
		return ""
	var datos_dialogo: Dictionary = _fuente.get_dialogue_data()
	var rutina_variant: Variant = datos_dialogo.get("rutina_contextual", {})
	if not rutina_variant is Dictionary:
		return ""
	var rutina := rutina_variant as Dictionary
	if nombre == "ivo":
		var especiales_variant: Variant = rutina.get("casos_especiales", {})
		if especiales_variant is Dictionary:
			var especiales := especiales_variant as Dictionary
			var clave_especial := ""
			if rutina_clave == "ivo_paseo_sin_panadero":
				clave_especial = "paseo_sin_panadero"
			elif actividad == "comprar_pan" and ubicacion == "panaderia":
				if bool(_fuente.get_meta("rutina_en_edificio", false)):
					var elian_presente := false
					for candidato_variant in get_tree().get_nodes_in_group("torres_game_npc"):
						if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
							continue
						var candidato := candidato_variant as Creature
						if candidato.get_nombre_visual().strip_edges().to_lower() == "elian":
							elian_presente = bool(candidato.get_meta("rutina_en_edificio", false)) and str(candidato.get_meta("rutina_edificio_id", "")) == "panaderia"
							break
					clave_especial = "comprar_pan_presente" if elian_presente else "comprar_pan_ausente"
				else:
					clave_especial = "comprar_pan_transito"
			if not clave_especial.is_empty():
				var lineas_especiales: Variant = especiales.get(clave_especial, [])
				if lineas_especiales is Array and (lineas_especiales as Array).size() >= 2:
					return str((lineas_especiales as Array)[1 if amable else 0])
	var es_dia_libre := rutina_clave.begins_with("dia_libre")
	var ubicaciones_hogar: Array[String] = [
		"casa_elian", "casa_bruna", "casa_darven", "casa_saira", "casa_narel",
		"castillo", "vivienda_oeste_01", "vivienda_oeste_02", "vivienda_oeste_03"
	]
	var esta_en_hogar := ubicaciones_hogar.has(ubicacion)
	var clave := ""
	if es_dia_libre:
		clave = "dia_libre_casa" if esta_en_hogar else "dia_libre_fuera"
	elif esta_en_hogar:
		clave = "hogar"
	else:
		var actividades_variant: Variant = rutina.get("actividades", {})
		if actividades_variant is Dictionary:
			var actividades := actividades_variant as Dictionary
			var lineas_actividad: Variant = actividades.get(actividad, [])
			if lineas_actividad is Array and (lineas_actividad as Array).size() >= 2:
				return str((lineas_actividad as Array)[1 if amable else 0])
		if rutina.has("general"):
			clave = "general"
	if clave.is_empty():
		var plantillas_variant: Variant = rutina.get("plantillas_generales", {})
		if not plantillas_variant is Dictionary:
			return ""
		var plantillas := plantillas_variant as Dictionary
		var clave_plantilla := ""
		if _actividad_es_desplazamiento(actividad):
			clave_plantilla = "desplazamiento_local" if bool(_fuente.get_meta("rutina_en_edificio", false)) else "desplazamiento"
		elif bool(_fuente.get_meta("rutina_en_edificio", false)):
			clave_plantilla = "respaldo_edificio"
		else:
			clave_plantilla = "respaldo_exterior"
		var lineas_plantilla: Variant = plantillas.get(clave_plantilla, [])
		if not lineas_plantilla is Array or (lineas_plantilla as Array).size() < 2:
			return ""
		var texto_plantilla := str((lineas_plantilla as Array)[1 if amable else 0])
		var verbo := actividad.replace("_", " ").strip_edges()
		if verbo.is_empty():
			verbo = "atender mis asuntos"
		texto_plantilla = texto_plantilla.replace("{actividad}", verbo).replace("{destino}", destino)
		return texto_plantilla
	var lineas_variant: Variant = rutina.get(clave, [])
	if not lineas_variant is Array or (lineas_variant as Array).size() < 2:
		return ""
	return str((lineas_variant as Array)[1 if amable else 0]).strip_edges()


func _relacion_amable_actual() -> bool:
	if not is_instance_valid(_fuente) or relationship_system == null:
		return false
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return false
	var relacion_actual := relationship_system.obtener_relacion(personaje_id)
	# La confianza y el respeto no equivalen por sí solos a cercanía afectiva.
	# Un NPC puede confiar en el jugador o respetarlo y mantener un trato formal.
	return (
		float(relacion_actual.get("amistad", 0.0)) >= 20.0
		or float(relacion_actual.get("afecto", 0.0)) >= 15.0
	)


func _nombre_ubicacion_rutina(ubicacion: String) -> String:
	var destinos := {
		"plaza": "la plaza",
		"panaderia": "la panadería",
		"posada": "la posada",
		"forja": "la forja",
		"herbolario": "el herbolario",
		"vivero": "el vivero",
		"cuartel": "el cuartel de la guardia",
		"registro": "el registro",
		"casa_comercio": "la casa de comercio",
		"archivo_real": "el archivo real",
		"sala_consejo": "la sala del consejo",
		"casa_estudio": "la casa de estudio",
		"casa_elian": "su casa",
		"casa_bruna": "su casa",
		"casa_darven": "su casa",
		"casa_saira": "su casa",
		"casa_narel": "su casa",
		"castillo": "el castillo",
		"vivienda_oeste_01": "su casa",
		"vivienda_oeste_02": "su casa",
		"vivienda_oeste_03": "su casa",
		"vivienda_oeste_04": "una casa del barrio oeste",
		"vivienda_oeste_05": "una casa del barrio oeste",
		"vivienda_oeste_06": "una casa del barrio oeste",
		"vivienda_oeste_07": "una casa del barrio oeste",
		"vivienda_oeste_08": "una casa del barrio oeste",
		"vivienda_oeste_10": "una casa del barrio oeste",
		"vivienda_oeste_11": "una casa del barrio oeste",
		"casa_granjeros": "la casa de los granjeros",
		"biblioteca": "la biblioteca",
		"centro_expediciones": "el centro de expediciones",
		"taberna": "la taberna",
		"escuela": "la escuela",
		"clinica": "la clínica",
		"casa_comun": "una vivienda",
		"reparaciones": "el taller de reparaciones",
		"carpinteria": "la carpintería",
		"granero": "el granero",
		"molino": "el molino",
		"corrales": "los corrales"
	}
	return str(destinos.get(ubicacion.strip_edges().to_lower(), "un lugar de Torres"))


func _obtener_texto_rutina_personaje(
	nombre: String,
	rutina_clave: String,
	actividad: String,
	destino: String,
	en_transito: bool,
	dentro_edificio: bool,
	amable: bool
) -> String:
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	# El movimiento dentro de un edificio es desplazamiento local, no un viaje
	# hacia la ubicación siguiente de la rutina. Nunca anunciar un destino exterior.
	if dentro_edificio and _actividad_es_desplazamiento(actividad):
		match nombre:
			"elian":
				return "Estoy dando una vuelta por aquí. ¿Qué necesitabas?" if amable else "Daba una vuelta por aquí. ¿Qué pasa?"
			"bruna":
				return "Solo estoy dando una vuelta por aquí. ¿Qué se te ofrece?" if amable else "Daba una vuelta por aquí. ¿Necesitas algo?"
			"darven":
				return "Estoy revisando que todo esté en orden por aquí. ¿Ocurrió algo?"
			_:
				return "Estoy dando una vuelta por aquí. ¿Qué necesitabas?"

	# Los diálogos de tránsito aprobados conservan la voz individual de cada NPC.
	if en_transito and not dentro_edificio:
		match nombre:
			"elian":
				return ("¡Qué bueno verte! Voy hacia %s a dejar algo listo. ¿Qué necesitabas?" if amable else "Voy hacia %s. ¿Necesitas algo antes de que siga?") % destino
			"bruna":
				return ("¡Eh, me alegra encontrarte! Voy a %s a terminar un encargo. ¿Qué necesitas?" if amable else "Tengo que llegar a %s para terminar un encargo. Dime, ¿qué pasa?") % destino
			"darven":
				return ("Me alegra verte. Sigo mi ronda hacia %s. ¿Ocurrió algo?" if amable else "Sigo mi ronda hacia %s. Dime, ¿hay algún problema?") % destino
			"saira":
				return ("¡Qué casualidad verte! Voy hacia %s a revisar unas cuentas. ¿Qué se te ofrece?" if amable else "Tengo que atender un asunto en %s. ¿Necesitas algo antes de que siga?") % destino
			"narel":
				return ("¡Ah, hola! Voy hacia %s a consultar unas notas. ¿Qué querías contarme?" if amable else "Voy hacia %s a ordenar unas notas. Dime, ¿qué necesitas?") % destino
			"abel":
				return ("Me alegra que hayas venido. Voy hacia %s. ¿Hay algo que quieras comentarme?" if amable else "Tengo que continuar hacia %s, pero dime qué necesitas.") % destino
			"liam":
				return ("¡Hola! Voy camino a %s. ¿Qué pasa?" if amable else "Voy hacia %s. ¿Necesitas algo antes de que continúe?") % destino
			"ivo":
				if rutina_clave == "ivo_paseo_sin_panadero":
					return "Mejor doy una vuelta por la plaza; Elian no está atendiendo ahora." if amable else "No voy a la panadería si Elian no está. Seguiré por la plaza."
				if actividad == "comprar_pan" and ubicacion == "panaderia":
					return "Voy hacia la panadería. Si Elian sigue atendiendo cuando llegue, compraré algo de pan." if amable else "Voy a la panadería, pero primero comprobaré si Elian está atendiendo."
			_:
				return ("Me alegra verte, pero tengo que llegar a %s. Allí podremos conversar." if amable else "Ahora debo continuar hacia %s. Puedes encontrarme allí cuando termine.") % destino

	var es_dia_libre := rutina_clave.begins_with("dia_libre")
	var ubicaciones_hogar: Array[String] = ["casa_elian", "casa_bruna", "casa_darven", "casa_saira", "casa_narel", "castillo", "vivienda_oeste_01", "vivienda_oeste_02", "vivienda_oeste_03"]
	var esta_en_hogar := ubicaciones_hogar.has(ubicacion)

	# Los días libres tienen pequeñas actividades propias, incluso cuando el NPC se queda en casa.
	if es_dia_libre:
		if esta_en_hogar:
			match nombre:
				"elian":
					return "Hoy dejé el horno apagado. Estoy en casa disfrutando de una mañana sin pedidos." if not amable else "Hoy no hay hornadas pendientes. Quédate un rato; me alegra compartir contigo un día tranquilo."
				"bruna":
					return "Hoy no hay encargos ni herramientas que revisar. Me quedaré en casa un rato." if not amable else "Me tomé el día libre y estoy descansando en casa. Podemos conversar sin prisas."
				"darven":
					return "Hoy no estoy de guardia. Me quedaré cerca de casa y descansaré antes del siguiente turno." if not amable else "Incluso un guardia necesita un día tranquilo. Me alegra que hayas venido a conversar."
				"saira":
					return "Hoy mantengo el comercio cerrado. Estoy aprovechando para revisar mis asuntos personales." if not amable else "Hoy no hay cuentas del comercio que atender. Quédate un momento, podemos hablar con calma."
				"narel":
					return "Intento no convertir mi día libre en otra jornada de estudio. Por ahora me quedaré en casa." if not amable else "He dejado los documentos a un lado por hoy. Me vendrá bien conversar de algo distinto."
				"abel":
					return "Hoy tengo menos obligaciones y permaneceré en el castillo." if not amable else "He reservado parte del día para descansar aquí. Será agradable conversar sin reuniones pendientes."
				"liam":
					return "Hoy no tengo que salir del castillo. Aprovecharé para descansar." if not amable else "Estoy disfrutando de un día tranquilo en el castillo. Me alegra que hayas pasado."
				"mara":
					return "Hoy prefiero quedarme en casa. No todo el tiempo libre tiene que compartirse." if not amable else "Me tomé el día con calma y me quedaré aquí un rato. Gracias por pasar."
				"ivo":
					return "Hoy voy a descansar en casa. Si salgo, será sólo un rato y a mi ritmo." if not amable else "Hoy necesito una mañana tranquila en casa. Más tarde quizá salga un poco."
				"nima":
					return "Hoy me quedaré en casa un rato. Puedo revisar mis apuntes después; ahora quiero descansar." if not amable else "He dejado las notas a un lado por ahora. Me vendrá bien una mañana tranquila."
				_:
					return "Hoy estoy descansando en casa. No tengo prisa por volver a mis obligaciones."
		match nombre:
			"elian":
				return "Hoy no hay hornadas pendientes. Salí a tomar aire y ver qué se cuenta por la plaza." if not amable else "Hoy dejé descansar el horno. Me alegra encontrarte fuera de la rutina; ¿cómo te ha ido?"
			"bruna":
				return "Hoy no tengo encargos. Estoy aprovechando para despejarme y mirar el pueblo con calma." if not amable else "Me tomé el día para mí. Es bueno salir de la forja de vez en cuando; podemos caminar y conversar."
			"darven":
				return "Hoy no estoy de guardia. Aun así, me gusta mantenerme cerca de los accesos." if not amable else "Estoy libre por hoy. Cuesta dejar la costumbre de observarlo todo, pero puedo dedicarte un momento."
			"saira":
				return "Hoy no abrí el comercio. Estoy visitando algunos puestos y viendo qué novedades llegaron." if not amable else "Me concedí un día sin mostrador ni cuentas. Ven, cuéntame qué has descubierto últimamente."
			"narel":
				return "Intento que un día libre no termine convertido en otra jornada de investigación." if not amable else "Hoy quería despejar la cabeza, aunque ya encontré algo interesante que observar. ¿Me acompañas?"
			"abel":
				return "Hoy mis obligaciones son menores, pero sigo pendiente del castillo." if not amable else "Tengo algo más de tiempo libre hoy. Será agradable conversar sin atender una reunión."
			"liam":
				return "Aproveché el día libre para salir un rato del castillo." if not amable else "Hoy no tengo tantas obligaciones. ¿Te apetece dar una vuelta por la plaza?"
			_:
				return "Hoy llevo un ritmo más tranquilo. No tengo prisa por volver a mis obligaciones." if not amable else "Hoy estoy libre y puedo conversar un rato contigo."

	# En días laborables, la casa también tiene conversaciones propias.
	if esta_en_hogar:
		match nombre:
			"elian":
				return "Ya terminé con el horno por hoy. En casa puedo dejar de mirar el reloj y pensar en la próxima tanda." if not amable else "Pasa si quieres. Ya no tengo que vigilar el horno; me viene bien descansar y conversar un rato."
			"bruna":
				return "Por fin puedo dejar las herramientas. Mañana revisaré el trabajo con la cabeza más despejada." if not amable else "Estoy guardando mis cosas. Siéntate un momento; aquí no hace falta hablar por encima del ruido de la forja."
			"darven":
				return "La guardia también necesita descanso. Ya entregué el turno y no estoy de servicio ahora." if not amable else "El turno terminó. Me alegra tener un rato tranquilo; podemos hablar sin que esté pendiente de cada movimiento."
			"saira":
				return "Estoy haciendo cuentas y ordenando algunas notas. No todo el comercio ocurre detrás de un mostrador." if not amable else "Justo estaba cerrando mis cuentas. Quédate un momento; siempre es agradable conversar sin tener clientes esperando."
			"narel":
				return "Estoy intentando ordenar mis apuntes antes de olvidar por qué los escribí." if not amable else "He apartado los documentos por un rato. Si quieres, podemos conversar; quizá una pregunta tuya me ayude a ver algo de otra manera."
			"abel":
				return "Mis responsabilidades en el castillo no terminan cuando cae la noche. Ahora debo atender asuntos internos." if not amable else "He reservado este momento para los asuntos del castillo. Aun así, podemos conversar un poco."
			"liam":
				return "Estoy descansando en el castillo. Si necesitas algo, procura no interrumpir los asuntos de los demás." if not amable else "Aquí estoy tomando un respiro. Me alegra que hayas venido; podemos hablar un rato."
			"mara":
				return "Estoy en casa por ahora. Prefiero tener un rato tranquilo antes de volver a salir." if not amable else "Pasa si quieres. Aquí puedo descansar sin tener que estar pendiente de la plaza."
			"ivo":
				return "Estoy descansando en casa. No tengo prisa por salir ni por seguir el ritmo de nadie." if not amable else "Me quedé en casa para recuperar fuerzas. Podemos conversar un rato si quieres."
			"nima":
				return "Estoy ordenando algunas notas en casa, pero no pienso pasarme el día estudiando." if not amable else "He dejado un espacio para descansar entre mis apuntes. Me alegra que hayas venido."
			_:
				return "Estoy en casa por ahora. Cuando termine lo que tengo entre manos, podremos conversar." if not amable else "Estoy descansando un momento en casa. Quédate si quieres, podemos conversar."

	# La compra de pan sólo se anuncia si Elian está realmente en la panadería.
	if nombre == "ivo" and ubicacion == "panaderia" and actividad == "comprar_pan":
		var elian_presente := false
		for candidato_variant in get_tree().get_nodes_in_group("torres_game_npc"):
			if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
				continue
			var candidato := candidato_variant as Creature
			if candidato.get_nombre_visual().strip_edges().to_lower() == "elian":
				elian_presente = bool(candidato.get_meta("rutina_en_edificio", false)) and str(candidato.get_meta("rutina_edificio_id", "")) == "panaderia"
				break
		if dentro_edificio and elian_presente:
			return "Vine por pan y Elian está atendiendo. Siempre sabe qué tanda acaba de salir; voy a esperar un momento." if amable else "Estoy aquí para comprar pan. Elian está atendiendo, así que esperaré mi turno."
		if dentro_edificio:
			return "Vine a comprobar si Elian estaba atendiendo, pero aún no ha llegado. Esperaré un poco o volveré luego." if amable else "Elian no está atendiendo todavía. Esperaré un momento o regresaré más tarde."
		return "Voy hacia la panadería; si Elian está atendiendo cuando llegue, compraré algo." if amable else "Me dirijo a la panadería, pero primero comprobaré si Elian está atendiendo."

	# Diálogos de trabajo: cada actividad tiene una respuesta propia, no sólo un cambio de destino.
	match nombre:
		"elian":
			match actividad:
				"hornear":
					return "Estoy preparando la masa para la primera tanda. Si el horno mantiene bien el calor, tendremos pan listo a tiempo." if not amable else "Llegaste justo cuando empieza lo interesante. Mira cómo cambia la masa antes de entrar al horno."
				"atender":
					return "Estoy atendiendo los pedidos. Si buscas pan, dime qué necesitas y revisaré lo que queda." if not amable else "¡Qué bueno verte! Estoy atendiendo, pero puedo reservarte algo de la tanda que acaba de salir."
				"limpiar":
					return "Estoy limpiando la panadería antes de cerrar. No quiero dejar restos para la mañana." if not amable else "Ya casi termino de ordenar. Cuando acabe, te cuento cómo salió la última hornada."
		"bruna":
			match actividad:
				"forjar":
					return "Estoy trabajando el metal. ¿Necesitabas algo?" if not amable else "Observa el color del metal. No golpeo hasta que está en el punto correcto; es cuestión de paciencia."
				"revisar_herramientas":
					return "Estoy comprobando las herramientas. Una pieza desgastada puede arruinar un trabajo entero." if not amable else "Estoy revisando mis herramientas. Si quieres, puedo enseñarte qué señales busco antes de volver a usarlas."
		"darven":
			match actividad:
				"vigilar_acceso":
					return "Estoy controlando el acceso al registro. Si vienes por un trámite, espera a que termine la inspección." if not amable else "Estoy revisando quién entra y sale. Ya conozco tu rostro, pero debo mantener el procedimiento."
				"vigilar":
					return "Estoy vigilando este puesto. ¿Vienes por algo relacionado con la guardia?" if not amable else "Todo está tranquilo por ahora. Aun así, no debo descuidar el puesto; podemos hablar mientras mantengo la vigilancia."
				"patrullar":
					return "Estoy recorriendo el camino. Si detecto algo fuera de lugar, debo informar al cuartel." if not amable else "La ronda está tranquila. Puedes acompañarme un tramo, pero mantente atento a los alrededores."
				"recorrer_alrededores":
					return "Aunque hoy esté libre, prefiero conocer bien los alrededores." if not amable else "Estoy dando una vuelta por costumbre. Si quieres, caminamos juntos un trecho."
		"saira":
			match actividad:
				"comerciar":
					return "Estoy atendiendo el comercio. Si buscas algo, dime qué es y revisaré las existencias." if not amable else "¡Llegaste! Estoy atendiendo, pero puedo mostrarte primero algunas mercancías que acaban de llegar."
				"ordenar_mercancia":
					return "Estoy ordenando el inventario. Si no registro bien cada pieza, luego no sabré qué puedo ofrecer." if not amable else "Estoy poniendo en orden las mercancías. Siempre aparece algo interesante entre los cargamentos."
				"visitar_comerciantes":
					return "Estoy visitando a otros comerciantes para conocer sus precios y novedades." if not amable else "Acompáñame si quieres. Siempre se aprende algo escuchando cómo negocian los demás."
		"narel":
			match actividad:
				"investigar_oris":
					return "Estoy comparando observaciones sobre Oris. ¿Qué querías comentarme?" if not amable else "Encontré una diferencia interesante en estas observaciones de Oris. Quiero enseñártela cuando termine de comprobarla."
				"consultar_archivos":
					return "Estoy consultando registros antiguos. Prefiero verificar las fuentes antes de aceptar una conclusión." if not amable else "He encontrado una referencia que podría aclarar una de mis observaciones. ¿Quieres ayudarme a revisarla?"
				"registrar_observaciones":
					return "Estoy pasando mis observaciones al registro. Si no las anoto ahora, los detalles se perderán." if not amable else "Estoy dejando constancia de lo que observé hoy. Después podemos revisar juntos qué significan los resultados."
				"leer":
					return "Estoy leyendo un documento que puede servirme para la investigación." if not amable else "Este texto tiene una referencia curiosa. Cuando termine este apartado, me gustaría comentártela."
				"visitar_estudio":
					return "Estoy pasando por la casa de estudio para consultar unas notas." if not amable else "Voy a revisar unas notas en la casa de estudio. Si te interesa, puedes acompañarme."
		"abel":
			match actividad:
				"recorrer_torres":
					return "Estoy recorriendo Torres para conocer de primera mano cómo marcha el reino." if not amable else "Me gusta escuchar a quienes viven aquí. Si tienes algo que contarme, este recorrido es un buen momento."
				"dormir":
					return "El castillo está en calma. Debo recuperar fuerzas para las responsabilidades de mañana." if not amable else "Por hoy he terminado. Podemos conversar un momento antes de que descanse."
		"liam":
			match actividad:
				"recorrer_torres":
					return "Estoy dando una vuelta por Torres. No quiero pasar todo el día dentro del castillo." if not amable else "Salí a recorrer el pueblo. Si quieres, podemos ver qué está pasando en la plaza."
				"dormir":
					return "Ya es hora de descansar. Mañana habrá más que hacer." if not amable else "Voy a descansar. Me alegra haberte visto antes de terminar el día."

	# Mara, Ivo y Nima también tienen una respuesta propia cuando su
	# actividad concreta no necesita una línea especial.
	match nombre:
		"mara":
			return "Estaba tomando un rato para mí. ¿Qué pasó?" if not amable else "Me estaba dando un respiro. Qué bueno que pasaste, ¿cómo va tu día?"
		"ivo":
			return "Voy a mi ritmo, como siempre. ¿Qué necesitas?" if not amable else "Estoy aprovechando el día sin apurarme. ¿Tú cómo vas?"
		"nima":
			return "Estoy ordenando unas ideas antes de seguir. ¿Qué querías preguntarme?" if not amable else "Estaba pensando en algo que vi hoy. Si tienes un momento, te cuento."

	# Caminar o desplazarse no es estar ocupado: el NPC puede responder sin
	# describir una acción cotidiana como si fuera una obligación laboral.
	if _actividad_es_desplazamiento(actividad):
		if destino == "su próximo destino":
			return "Voy dando una vuelta por aquí. ¿Qué necesitabas?" if not amable else "Estoy dando una vuelta por aquí. ¿Qué pasa?"
		return ("Voy camino a %s. ¿Necesitabas algo?" if amable else "Voy hacia %s. Si no es urgente, hablamos cuando llegue.") % destino

	# Respaldo contextual para actividades nuevas que lleguen desde datos sin
	# necesidad de cambiar el motor de diálogo cada vez.
	var verbo := actividad.replace("_", " ").strip_edges()
	if verbo.is_empty():
		verbo = "atender mis asuntos"
	if dentro_edificio:
		return ("Estoy con %s aquí. ¿Qué necesitabas?" if not amable else "Estoy con %s, pero me alegra que hayas venido. Cuéntame, ¿qué pasa?") % verbo
	return ("Estoy en %s con %s. ¿Necesitabas algo?" if not amable else "Voy por %s mientras me ocupo de %s. ¿Qué pasa?") % [destino, verbo]


## Evalúa las condiciones del constructor de diálogos.
## _condiciones es la fuente de verdad cuando existe; los requisitos antiguos
## siguen funcionando para los registros que todavía no usan el constructor.
func _variante_cumple_condiciones(variante: Dictionary) -> bool:
	var condiciones_variant: Variant = variante.get("_condiciones", [])
	if condiciones_variant is Array and not (condiciones_variant as Array).is_empty():
		return _evaluar_lista_condiciones_dialogo(
			condiciones_variant as Array,
			str(variante.get("_operador_logico", "AND"))
		)

	var requisito_variant: Variant = variante.get("requisito", {})
	if requisito_variant is Dictionary and not (requisito_variant as Dictionary).is_empty():
		if mission_manager == null or not mission_manager.cumple_requisito_dialogo(requisito_variant as Dictionary):
			return false

	var personaje_id := _obtener_personaje_id_actual()
	var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id) if relationship_system != null and not personaje_id.is_empty() else {}
	var requisito_social_variant: Variant = variante.get("requisito_social", {})
	if requisito_social_variant is Dictionary and not (requisito_social_variant as Dictionary).is_empty():
		if not _cumple_requisito_social_contextual(requisito_social_variant as Dictionary, relacion):
			return false

	var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
	if requisito_contextual_variant is Dictionary and not (requisito_contextual_variant as Dictionary).is_empty():
		var contexto := _obtener_contexto_condiciones_dialogo()
		if contexto.is_empty() or not _cumple_requisito_contextual(requisito_contextual_variant as Dictionary, contexto):
			return false
	return true


func _variante_tiene_lineas_validas(variante: Dictionary) -> bool:
	var lineas_variant: Variant = variante.get("lineas", variante.get("lines", []))
	if not lineas_variant is Array:
		return not str(variante.get("texto", variante.get("text", ""))).strip_edges().is_empty()
	for linea_variant in lineas_variant as Array:
		if linea_variant is String:
			if not str(linea_variant).strip_edges().is_empty():
				return true
			continue
		if not linea_variant is Dictionary:
			continue
		var linea := linea_variant as Dictionary
		if str(linea.get("texto", linea.get("text", ""))).strip_edges().is_empty():
			continue
		var condiciones_variant: Variant = linea.get("_condiciones", [])
		if not condiciones_variant is Array or (condiciones_variant as Array).is_empty():
			return true
		if _evaluar_lista_condiciones_dialogo(condiciones_variant as Array, str(linea.get("_operador_logico", "AND"))):
			return true
	return false


func _evaluar_lista_condiciones_dialogo(condiciones: Array, operador: String) -> bool:
	var resultados: Array[bool] = []
	for condicion_variant in condiciones:
		if not condicion_variant is Dictionary:
			resultados.append(false)
			continue
		resultados.append(_evaluar_condicion_dialogo(condicion_variant as Dictionary))
	if resultados.is_empty():
		return true
	if operador.strip_edges().to_upper() == "OR":
		for resultado in resultados:
			if resultado:
				return true
		return false
	for resultado in resultados:
		if not resultado:
			return false
	return true


func _obtener_contexto_condiciones_dialogo() -> Dictionary:
	if relationship_system != null and relationship_system.has_method("obtener_contexto_temporal"):
		var contexto_variant: Variant = relationship_system.call("obtener_contexto_temporal")
		if contexto_variant is Dictionary and not (contexto_variant as Dictionary).is_empty():
			return (contexto_variant as Dictionary).duplicate(true)
	var atmosfera := get_tree().root.find_child("WorldAtmosphere", true, false)
	if is_instance_valid(atmosfera) and atmosfera.has_method("obtener_tiempo"):
		var tiempo_variant: Variant = atmosfera.call("obtener_tiempo")
		if tiempo_variant is Dictionary:
			return (tiempo_variant as Dictionary).duplicate(true)
	return {}


func _evaluar_condicion_dialogo(condicion: Dictionary) -> bool:
	var tipo := str(condicion.get("tipo", "")).strip_edges().to_lower()
	var campo := str(condicion.get("campo", "")).strip_edges()
	var operador := str(condicion.get("operador", "==")).strip_edges()
	var valor_texto := str(condicion.get("valor", "")).strip_edges()
	var personaje_id := _obtener_personaje_id_actual()
	var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id) if relationship_system != null and not personaje_id.is_empty() else {}
	var contexto := _obtener_contexto_condiciones_dialogo()

	match tipo:
		"social":
			if not relacion.has(campo) or not ["amistad", "confianza", "respeto", "afecto"].has(campo) or valor_texto.is_empty():
				return false
			return _comparar_condicion_dialogo(float(relacion.get(campo, 0.0)), operador, float(valor_texto))
		"estacion":
			if campo.is_empty():
				return false
			var estacion_actual := str(contexto.get("estacion_id", "")).strip_edges()
			return not estacion_actual.is_empty() and estacion_actual.to_lower() == campo.to_lower()
		"hora":
			if campo.is_empty():
				return false
			var hora := float(contexto.get("hora_del_dia", contexto.get("hora", -1.0)))
			if hora < 0.0:
				return false
			var periodo := ""
			if hora >= 5.0 and hora < 11.0:
				periodo = "mañana"
			elif hora >= 11.0 and hora < 14.0:
				periodo = "mediodía"
			elif hora >= 14.0 and hora < 19.0:
				periodo = "tarde"
			else:
				periodo = "noche"
			return periodo.to_lower() == campo.to_lower()
		"mision":
			if mission_manager == null or campo.is_empty():
				return false
			var mision := mission_manager.buscar_mision_por_clave(campo)
			if mision.is_empty():
				return false
			var mision_id := str(mision.get("id", "")).strip_edges()
			if mision_id.is_empty():
				return false
			var estado_mision := mission_manager.obtener_estado_mision(mision_id)
			if estado_mision.is_empty():
				return false
			var estado_actual := str(estado_mision.get("estado", "disponible")).strip_edges().to_lower()
			if valor_texto.is_empty():
				return estado_actual in ["activa", "completada"]
			return estado_actual == valor_texto.to_lower()
		"tema_conversado":
			if relationship_system == null or personaje_id.is_empty() or campo.is_empty():
				return false
			if not relationship_system.has_method("obtener_recuerdos"):
				return false
			var recuerdos_variant: Variant = relationship_system.call("obtener_recuerdos", personaje_id)
			if not recuerdos_variant is Array:
				return false
			for recuerdo_variant in recuerdos_variant as Array:
				if not recuerdo_variant is Dictionary:
					continue
				var recuerdo := recuerdo_variant as Dictionary
				if str(recuerdo.get("tipo", "")).to_lower() == "dialogo" and str(recuerdo.get("clave", "")).to_lower() == campo.to_lower():
					return true
			return false
		"objeto":
			if not is_instance_valid(_inventario) or campo.is_empty():
				return false
			if not _inventario.has_method("serializar"):
				return false
			var inventario_variant: Variant = _inventario.call("serializar")
			if not inventario_variant is Dictionary:
				return false
			var items_variant: Variant = (inventario_variant as Dictionary).get("items", [])
			if not items_variant is Array:
				return false
			for item_variant in items_variant as Array:
				if not item_variant is Dictionary:
					continue
				var item := item_variant as Dictionary
				var identificador := str(item.get("item_id", item.get("id", item.get("clave", "")))).strip_edges()
				var nombre_item := str(item.get("nombre", item.get("name", ""))).strip_edges()
				if identificador.to_lower() == campo.to_lower() or nombre_item.to_lower() == campo.to_lower():
					return true
			return false
		_:
			return false


func _comparar_condicion_dialogo(actual: float, operador: String, esperado: float) -> bool:
	match operador:
		">=":
			return actual >= esperado
		"<=":
			return actual <= esperado
		"==":
			return is_equal_approx(actual, esperado)
		"!=":
			return not is_equal_approx(actual, esperado)
		_:
			return false


func _cumple_requisito_contextual(requisito: Dictionary, contexto: Dictionary) -> bool:
	var tiene_condicion := false

	if requisito.has("estaciones"):
		tiene_condicion = true
		var estaciones_variant: Variant = requisito.get("estaciones", [])
		var estaciones: Array = estaciones_variant if estaciones_variant is Array else [estaciones_variant]
		if not estaciones.has(str(contexto.get("estacion_id", ""))):
			return false

	if requisito.has("dias_de_estacion"):
		tiene_condicion = true
		var dias_variant: Variant = requisito.get("dias_de_estacion", [])
		var dias: Array = dias_variant if dias_variant is Array else [dias_variant]
		if not dias.has(int(contexto.get("dia_de_estacion", 0))):
			return false

	if requisito.has("dia_de_estacion_min"):
		tiene_condicion = true
		if int(contexto.get("dia_de_estacion", 0)) < int(requisito.get("dia_de_estacion_min", 0)):
			return false

	if requisito.has("dia_de_estacion_max"):
		tiene_condicion = true
		if int(contexto.get("dia_de_estacion", 0)) > int(requisito.get("dia_de_estacion_max", 0)):
			return false

	if requisito.has("dias_del_anio"):
		tiene_condicion = true
		var dias_anio_variant: Variant = requisito.get("dias_del_anio", [])
		var dias_anio: Array = dias_anio_variant if dias_anio_variant is Array else [dias_anio_variant]
		if not dias_anio.has(int(contexto.get("dia", 0))):
			return false

	if requisito.has("periodos"):
		tiene_condicion = true
		var periodos_variant: Variant = requisito.get("periodos", [])
		var periodos: Array = periodos_variant if periodos_variant is Array else [periodos_variant]
		if not periodos.has(str(contexto.get("periodo", ""))):
			return false

	return tiene_condicion


func _cumple_requisito_social_contextual(requisito: Dictionary, relacion: Dictionary) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		var valor := float(relacion.get(eje, 0.0))
		if requisito.has(eje + "_min") and valor < float(requisito.get(eje + "_min")):
			return false
		if requisito.has(eje + "_max") and valor > float(requisito.get(eje + "_max")):
			return false
	return true


func _actualizar_boton_accion() -> void:
	var boton_accion_valido := action_button != null and is_instance_valid(action_button)
	if _respuestas_container != null and not is_instance_valid(_respuestas_container):
		_respuestas_container = null

	var texto_terminado := _indice_caracter >= _texto_completo.length()
	var es_ultima_linea := _indice_linea >= _lineas.size() - 1
	var mostrar_respuestas := not _respuestas.is_empty() and es_ultima_linea and texto_terminado
	if _respuestas_container != null:
		_respuestas_container.visible = mostrar_respuestas
	if mostrar_respuestas:
		if _respuestas_container != null and is_instance_valid(_respuestas_container):
			if _respuestas_container.get_child_count() == 0:
				_crear_botones_respuesta()
			if _respuestas_container.get_child_count() > 0:
				if boton_accion_valido:
					action_button.visible = false
				if cancel_button != null and is_instance_valid(cancel_button):
					cancel_button.visible = false
				return
		# Un conjunto vacío o sin contenedor no puede bloquear el avance.
		_respuestas.clear()
	if _respuestas_container != null:
		_respuestas_container.visible = false

	if not boton_accion_valido:
		if cancel_button != null and is_instance_valid(cancel_button):
			cancel_button.visible = false
		return

	if _acciones.is_empty():
		if not es_ultima_linea or not texto_terminado:
			action_button.visible = false
			if cancel_button != null and is_instance_valid(cancel_button):
				cancel_button.visible = false
			return
		# Sin decisiones pendientes, el cierre se realiza tras un breve tiempo
		# de lectura. Así la última frase no desaparece en el mismo fotograma.
		action_button.visible = false
		if cancel_button != null and is_instance_valid(cancel_button):
			cancel_button.visible = false
		return

	# La elección se presenta al terminar la conversación, no entre líneas.
	if _indice_linea < _lineas.size() - 1:
		action_button.visible = false
		if cancel_button != null:
			cancel_button.visible = false
		return

	var texto_completo := _texto_completo.length()
	if _indice_caracter < texto_completo:
		action_button.visible = false
		if cancel_button != null:
			cancel_button.visible = false
		return

	var accion: Dictionary = _acciones[0]
	action_button.text = str(accion.get("texto", "Aceptar"))
	action_button.visible = true
	if cancel_button != null:
		cancel_button.visible = false


func _mostrar_cierre_dialogo() -> void:
	_acciones.clear()
	_respuestas.clear()
	_limpiar_botones_respuesta()
	cerrar()


## Las líneas finales sin decisiones permanecen visibles el tiempo suficiente
## para leerse. Los menús y selectores activos nunca se cierran por temporizador.
func _puede_cerrar_automaticamente() -> bool:
	if _lineas.is_empty() or _indice_linea < _lineas.size() - 1:
		return false
	if not _respuestas.is_empty() or not _acciones.is_empty() or not _menu_social_actual.is_empty():
		return false
	for control in [_selector_conversacion, _selector_items, _tienda_mercado]:
		if control != null and is_instance_valid(control) and control.visible:
			return false
	return true


func _obtener_tiempo_lectura_cierre() -> float:
	var duracion := float(_texto_completo.length()) * FACTOR_LECTURA_CIERRE
	return clampf(duracion, TIEMPO_LECTURA_CIERRE_MINIMO, TIEMPO_LECTURA_CIERRE_MAXIMO)


func _ejecutar_accion_dialogo() -> void:
	if _acciones.is_empty():
		cerrar()
		return

	var accion: Dictionary = _acciones[0]
	var tipo := str(accion.get("tipo", "")).strip_edges().to_lower()

	match tipo:
		"evento_social":
			if not is_instance_valid(_fuente) or relationship_system == null:
				_mostrar_cierre_dialogo()
				return
			var personaje_id := _fuente.get_personaje_game_id().strip_edges()
			var evento := str(accion.get("evento", "")).strip_edges()
			var evento_id := str(accion.get("evento_id", "")).strip_edges()
			var contexto_variant: Variant = accion.get("contexto", {})
			var contexto: Dictionary = contexto_variant.duplicate(true) if contexto_variant is Dictionary else {}
			var resultado: Dictionary = relationship_system.registrar_evento_social(personaje_id, evento, evento_id, contexto)
			if resultado.is_empty():
				_mostrar_cierre_dialogo()
				return
			_acciones.clear()
			Events.notification_pushed.emit(_obtener_mensaje_reaccion_social(evento, _fuente.get_nombre()))
			_mostrar_cierre_dialogo()
			return

		"aceptar_mision":
			var clave := str(accion.get("mision_clave", "")).strip_edges()
			if clave.is_empty():
				_mostrar_cierre_dialogo()
				return

			var mission_manager_local: MissionManagerService = mission_manager
			if mission_manager_local != null and mission_manager_local.aceptar_mision(clave, _fuente.get_personaje_game_id() if is_instance_valid(_fuente) else ""):
				_acciones.clear()
				Events.notification_pushed.emit(
					"Misión aceptada: "
					+ str(mission_manager_local.buscar_mision_por_clave(clave).get("nombre", clave))
				)
				_mostrar_cierre_dialogo()
				return

		"seguir_jugador":
			if is_instance_valid(_fuente):
				if _fuente.iniciar_seguimiento_jugador(player):
					_acciones.clear()
					_mostrar_cierre_dialogo()
					return


	# Cualquier acción no resuelta debe dejar una salida explícita.
	_mostrar_cierre_dialogo()


func _reemplazar_variables_dialogo(plantilla: String) -> String:
	var resultado := plantilla
	var contexto := _contexto_rutina_conversacion
	var variables := {
		"actividad": str(contexto.get("actividad", "")).replace("_", " "),
		"destino": str(contexto.get("destino", "el pueblo")),
		"ubicacion": str(contexto.get("ubicacion", ""))
	}
	for clave in variables:
		resultado = resultado.replace("{" + clave + "}", str(variables[clave]))
	return resultado


func _crear_respuestas_rutina() -> Array[Dictionary]:
	var respuestas: Array[Dictionary] = []
	var datos_dialogo: Dictionary = _fuente.get_dialogue_data() if is_instance_valid(_fuente) else {}
	var contenido_variant: Variant = datos_dialogo.get("respuestas_rutina", {})
	if not contenido_variant is Dictionary:
		return respuestas
	var contenido := contenido_variant as Dictionary

	var definiciones: Array[Dictionary] = [
		{"clave": "preguntar", "evento": "interesarse"},
		{"clave": "apoyar", "evento": "apoyar"},
		{"clave": "compartir_conocimiento", "evento": "compartir_conocimiento"}
	]
	for definicion in definiciones:
		var entrada_variant: Variant = contenido.get(str(definicion["clave"]), {})
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var texto := str(entrada.get("texto", "")).strip_edges()
		var jugador := str(entrada.get("jugador", "")).strip_edges()
		var respuesta := str(entrada.get("respuesta", "")).strip_edges()
		if texto.is_empty() or jugador.is_empty() or respuesta.is_empty():
			continue
		respuestas.append({
			"texto": texto,
			"jugador": jugador,
			"respuesta": respuesta,
			"evento": str(entrada.get("evento", definicion["evento"]))
		})

	var despedida_variant: Variant = contenido.get("despedida_jugador", {})
	if despedida_variant is Dictionary:
		var despedida := despedida_variant as Dictionary
		var clave_despedida := "normal"
		var actividad := str(_contexto_rutina_conversacion.get("actividad", "")).strip_edges()
		if bool(_contexto_rutina_conversacion.get("dentro_edificio", false)) and _actividad_es_desplazamiento(actividad):
			clave_despedida = "dentro_edificio"
		elif _actividad_es_desplazamiento(actividad):
			clave_despedida = "desplazamiento"
		elif _actividad_impide_una_conversacion_larga(actividad):
			clave_despedida = "ocupado"
		var frase := str(despedida.get(clave_despedida, despedida.get("normal", ""))).strip_edges()
		if not frase.is_empty():
			respuestas.append({
				"texto": "Despedirme con amabilidad",
				"jugador": _reemplazar_variables_dialogo(frase),
				"respuesta": _obtener_reaccion_despedida_rutina(),
				"evento": "despedirse",
				"despedida": true
			})
	return respuestas



func _obtener_contexto_actividad_dialogo() -> Dictionary:
	if not is_instance_valid(_fuente):
		return {}
	var ubicacion := str(_fuente.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var actividad := str(_fuente.get_meta("actividad_actual", _fuente.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	if bool(_fuente.get_meta("rutina_puesto_interior_en_uso", false)):
		actividad = str(_fuente.get_meta("rutina_paseo_interior_actividad", actividad)).strip_edges().to_lower()
	return {
		"rutina_clave": str(_fuente.get_meta("rutina_actual", "")).strip_edges().to_lower(),
		"ubicacion": ubicacion,
		"destino": _nombre_ubicacion_rutina(ubicacion),
		"actividad": actividad,
		"puesto": _obtener_nombre_puesto_interior_actual(),
		"en_transito": bool(_fuente.get_meta("rutina_en_transito", false)),
		"dentro_edificio": bool(_fuente.get_meta("rutina_en_edificio", false)),
		"amable": _relacion_amable_actual()
	}


func _obtener_nombre_puesto_interior_actual() -> String:
	if not is_instance_valid(_fuente):
		return ""
	var posicion_variant: Variant = _fuente.get_meta("rutina_puesto_interior_mueble_posicion", null)
	if not posicion_variant is Vector2:
		return ""
	var contenedor := _fuente.get_parent()
	if not is_instance_valid(contenedor):
		return ""
	for hijo in contenedor.get_children():
		if hijo is Sprite2D:
			var mueble := hijo as Sprite2D
			if mueble.position.distance_to(posicion_variant as Vector2) <= 1.0:
				return str(mueble.name).strip_edges().to_lower()
	return ""


func _capturar_contexto_rutina_actual() -> Dictionary:
	return _obtener_contexto_actividad_dialogo()


## Convierte la actividad y el puesto físico en una frase breve y natural.
## No expone claves internas ni inventa una tarea cuando el NPC está de paso.
func _obtener_descripcion_actividad_dialogo(
	actividad: String,
	ubicacion: String = "",
	puesto: String = ""
) -> String:
	var clave := actividad.strip_edges().to_lower()
	var lugar := ubicacion.strip_edges().to_lower()
	var mueble := puesto.strip_edges().to_lower()
	var es_hogar := lugar.begins_with("casa_") or lugar.begins_with("vivienda_") or lugar == "castillo"
	if (clave.contains("forj") or clave.contains("herramient") or clave.contains("trabaj")) and (mueble.contains("yunque") or lugar == "forja"):
		return "trabajando en el yunque" if mueble.contains("yunque") else "trabajando en la forja"
	if clave.contains("hornear") or clave.contains("hornada"):
		return "preparando una hornada"
	if clave.contains("revisar_herramient") or clave.contains("herramient"):
		return "revisando mis herramientas en casa" if es_hogar else "revisando las herramientas"
	if clave.contains("revisar_su_equipo") or clave.contains("equipo"):
		return "revisando mi equipo y dejándolo preparado"
	if clave.contains("organizar_sus_registros"):
		return "organizando mis registros y cuentas"
	if clave.contains("organizar_asuntos_internos"):
		return "revisando los asuntos de la casa" if es_hogar else "organizando los asuntos del castillo"
	if clave.contains("ordenar") or clave.contains("limpiar"):
		if es_hogar:
			return "ordenando un poco la casa"
		if lugar in ["panaderia", "posada", "casa_comercio"]:
			return "ordenando la mercancía"
		return "poniendo todo en orden"
	if clave.contains("cocinar") or clave.contains("preparar_comida"):
		return "preparando algo para comer"
	if clave == "comer" or clave.contains("comiendo"):
		return "comiendo algo"
	if clave.contains("descans") or clave.contains("reposar"):
		return "tomándome un descanso en casa" if es_hogar else "tomándome un descanso"
	if clave.contains("dorm"):
		return "descansando en casa" if es_hogar else "descansando"
	if clave.contains("leer"):
		return "leyendo un rato"
	if clave.contains("estudi") or clave.contains("apuntes"):
		return "revisando mis apuntes"
	if clave.contains("investigar_oris"):
		return "investigando fenómenos Oris"
	if clave.contains("consultar_archivos"):
		return "consultando los archivos"
	if clave.contains("registrar_observaciones"):
		return "registrando mis observaciones"
	if clave.contains("vigilar_acceso"):
		return "controlando el acceso"
	if clave.contains("vigilar"):
		return "de guardia"
	if clave.contains("patrullar") or clave.contains("recorrer_alrededores"):
		return "haciendo una ronda"
	if clave.contains("comerciar") or clave.contains("atender_comercio"):
		return "atendiendo el comercio"
	if clave.contains("visitar_comerciantes"):
		return "visitando a otros comerciantes"
	if clave.contains("atender") and lugar == "panaderia":
		return "atendiendo la panadería"
	if clave.contains("pasear") or clave.contains("caminar") or clave.contains("volver") or clave.contains("regresar"):
		return ""
	if _actividad_impide_una_conversacion_larga(clave):
		return "ocupándome de una tarea"
	return ""


func _anexar_estado_actividad_dialogo(datos_dialogo: Dictionary, lineas: Array[Dictionary]) -> void:
	if not _es_dialogo_cotidiano(datos_dialogo) or lineas.is_empty() or not is_instance_valid(_fuente):
		return
	if str(datos_dialogo.get("tipo_contenido", "")).strip_edges().to_lower() in ["historia", "story", "cinematica", "lineal"]:
		return
	if relationship_system != null:
		var personaje_id := _fuente.get_personaje_game_id().strip_edges()
		if not personaje_id.is_empty():
			var estado := relationship_system.obtener_estado_dialogo(personaje_id)
			if bool(estado.get("primera_vez", false)):
				return
	var contexto := _obtener_contexto_actividad_dialogo()
	if bool(contexto.get("en_transito", false)):
		return
	var descripcion := _obtener_descripcion_actividad_dialogo(
		str(contexto.get("actividad", "")),
		str(contexto.get("ubicacion", "")),
		str(contexto.get("puesto", ""))
	)
	if descripcion.is_empty():
		return
	var linea := lineas[0]
	var texto_actual := str(linea.get("texto", linea.get("text", ""))).strip_edges()
	var texto_normalizado := texto_actual.to_lower()
	if texto_normalizado.contains("ahora mismo") or texto_normalizado.contains(descripcion.to_lower()):
		return
	var cierre := "¿Qué tal, cómo te va?" if bool(contexto.get("amable", false)) else "¿Necesitabas algo?"
	linea["texto"] = (texto_actual + " Ahora mismo estoy " + descripcion + ". " + cierre).strip_edges()
	lineas[0] = linea


func _actividad_es_desplazamiento(actividad: String) -> bool:
	var clave := actividad.strip_edges().to_lower()
	for termino in ["camin", "pase", "recorr", "desplaz", "dirig", "ir_a", "volv", "regres", "viaj", "andar"]:
		if clave.contains(termino):
			return true
	return false


func _actividad_impide_una_conversacion_larga(actividad: String) -> bool:
	var clave := actividad.strip_edges().to_lower()
	for termino in ["trabaj", "estudi", "investig", "repar", "vigilar", "atend", "forj", "horne", "comerci", "ordenar", "consult", "leer", "registrar", "inspeccion"]:
		if clave.contains(termino):
			return true
	return false


func _obtener_reaccion_despedida_rutina() -> String:
	var nombre := _fuente.get_nombre_visual().strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	var contexto := _contexto_rutina_conversacion
	var actividad_contextual := str(contexto.get("actividad", "")).strip_edges().to_lower()
	var destino_contextual := str(contexto.get("destino", "el pueblo"))
	if bool(contexto.get("dentro_edificio", false)) and _actividad_es_desplazamiento(actividad_contextual):
		return "Voy a seguir dando una vuelta por aquí. Nos vemos luego."
	if _actividad_es_desplazamiento(actividad_contextual):
		if destino_contextual == "su próximo destino":
			return "Voy a seguir con mi recorrido. Nos vemos luego."
		return "Voy a seguir hacia %s. Nos vemos luego." % destino_contextual
	if bool(contexto.get("en_transito", false)):
		match nombre:
			"elian":
				return "Tengo que llegar a %s. Nos vemos allí." % destino_contextual
			"bruna":
				return "Tengo que terminar mi encargo. Hablamos luego."
			"darven":
				return "Tengo que seguir con la ronda. Nos vemos luego."
			"saira":
				return "Tengo que atender ese asunto. Ya nos pondremos al día."
			"narel":
				return "Voy a ordenar mis notas antes de que se me olvide lo que estaba revisando. Hablamos después."
			_:
				return "Tengo que seguir con lo que iba a hacer. Hablamos después."
	if _actividad_impide_una_conversacion_larga(actividad_contextual):
		match nombre:
			"elian":
				return "Tengo que seguir con la panadería. Nos vemos luego."
			"bruna":
				return "Tengo que terminar esta pieza. Hablamos luego."
			"darven":
				return "Tengo que seguir atento a la guardia. Nos vemos luego."
			"saira":
				return "Tengo que seguir atendiendo el comercio. Nos vemos luego."
			"narel":
				return "Voy a terminar estas notas. Hablamos cuando pueda apartar la vista de ellas."
			_:
				return "Tengo que seguir con lo que estaba haciendo. Hablamos luego."
	var relacion: Dictionary = {}
	if relationship_system != null and is_instance_valid(_fuente):
		relacion = relationship_system.obtener_relacion(_fuente.get_personaje_game_id())
	var amistad := float(relacion.get("amistad", 0.0))
	var confianza := float(relacion.get("confianza", 0.0))
	var afecto := float(relacion.get("afecto", 0.0))
	var cercania := amistad >= 20.0 or confianza >= 20.0 or afecto >= 15.0
	var mucha_cercania := amistad >= 45.0 or confianza >= 45.0 or afecto >= 35.0
	var actividad := str(_fuente.datos.get("actividad_actual", "")).strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	var esta_ocupado := false
	for palabra in ["trabaj", "estudi", "investig", "repar", "vigilar", "atend", "forj", "horne", "comerci", "ordenar", "consult", "leer", "registrar", "inspeccion"]:
		if actividad.contains(palabra):
			esta_ocupado = true
			break

	match nombre:
		"mara":
			if mucha_cercania:
				return "Me alegra que hayas venido. Gracias por hacerme compañía; la próxima vez podremos hablar con más calma."
			if cercania:
				return "Gracias por la charla. Me alegra que podamos conversar así. Nos vemos por Torres."
			return "Está bien. Cuídate y procura no llamar demasiado la atención. Yo volveré a lo mío."
		"nima":
			if mucha_cercania:
				return "Me gustó mucho esta conversación. Cuando nos encontremos otra vez te contaré si descubrí algo nuevo."
			if esta_ocupado:
				return "Voy a volver a mis notas antes de perder el hilo, pero me gustó que pasaras. ¡Hablamos luego!"
			return "Voy a seguir con mis cosas un rato. Luego quizá salga a conversar con los demás. ¡Nos vemos!"
		"ivo":
			if mucha_cercania:
				return "Me alegró verte. Voy a tomarme un descanso, pero espero que volvamos a encontrarnos pronto."
			if esta_ocupado:
				return "Voy a sentarme un rato antes de seguir recorriendo Torres. ¡Gracias por pasar!"
			return "Ha sido bueno conversar. Me quedaré un rato por aquí; seguro que nos vemos de nuevo."
		"elian":
			return "Me alegra que hayas pasado. Cuando volvamos a encontrarnos, seguimos hablando."
		"bruna":
			return "Me gustó conversar contigo. Nos vemos luego."
		"darven":
			return "De acuerdo. Mantente a salvo y avísame si ocurre algo que deba saber."
		"saira":
			return "Hasta luego. Si vuelves a pasar, quizá tenga alguna novedad que contarte."
		"narel":
			return "Gracias por entenderlo. No olvides lo que querías contarme; me interesa escucharlo después."
		"abel":
			return "Hasta pronto. Agradezco que te hayas tomado el tiempo de conversar conmigo."
		"liam":
			return "¡Nos vemos! Espero que volvamos a encontrarnos pronto."
	return "Hasta luego. Me ha gustado conversar contigo."



func _abrir_selector_conversacion() -> void:
	_abrir_submenu_social("hablar")


func _abrir_submenu_social(categoria: String) -> void:
	if not _abierto or not is_instance_valid(_fuente):
		return
	if (
		_selector_conversacion == null
		or not is_instance_valid(_selector_conversacion)
		or _selector_conversacion_grid == null
		or not is_instance_valid(_selector_conversacion_grid)
	):
		_recuperar_menu_social_o_cerrar()
		return
	_menu_social_actual = categoria
	for hijo in _selector_conversacion_grid.get_children():
		_selector_conversacion_grid.remove_child(hijo)
		hijo.queue_free()
	var opciones := _crear_opciones_submenu_social(categoria)
	if opciones.is_empty():
		_recuperar_menu_social_o_cerrar()
		return
	for opcion in opciones:
		var boton := Button.new()
		boton.text = str(opcion.get("texto", "Conversar"))
		boton.custom_minimum_size = Vector2(0, 42)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.add_theme_font_size_override("font_size", 11)
		boton.pressed.connect(_seleccionar_tema_conversacion.bind(opcion))
		_selector_conversacion_grid.add_child(boton)
	_respuestas.clear()
	_limpiar_botones_respuesta()
	if _dialogue_content_row != null:
		_dialogue_content_row.visible = false
	if _selector_conversacion_titulo != null:
		_selector_conversacion_titulo.text = "¿Qué quieres preguntar?" if categoria == "preguntar" else "¿De qué quieres hablar?"
	_selector_conversacion.visible = true
	PIXEL_UI_THEME.apply(_selector_conversacion)


func _cerrar_selector_conversacion() -> void:
	_menu_social_actual = ""
	if _selector_conversacion != null and is_instance_valid(_selector_conversacion):
		_selector_conversacion.visible = false
	if _dialogue_content_row != null and is_instance_valid(_dialogue_content_row):
		_dialogue_content_row.visible = true
	if _abierto and is_instance_valid(_fuente) and _usa_menu_social:
		_respuestas = _crear_menu_principal_social()
		_limpiar_botones_respuesta()
		_actualizar_boton_accion()


func _crear_menu_principal_social() -> Array[Dictionary]:
	var opciones: Array[Dictionary] = []
	# Preguntar permanece visible desde el primer encuentro, pero sólo se
	# habilita cuando el sistema social confirma al menos un hito personal.
	var preguntar_desbloqueado := not _crear_opciones_submenu_social("preguntar").is_empty()
	opciones.append({
		"clave": "menu_preguntar",
		"texto": "Preguntar" if preguntar_desbloqueado else "Preguntar · Bloqueado",
		"tipo_menu": "preguntar",
		"bloqueado": not preguntar_desbloqueado
	})
	# Hablar siempre está disponible; su contenido procede de Supabase.
	opciones.append({"clave":"menu_hablar","texto":"Hablar","tipo_menu":"hablar"})
	opciones.append({"clave":"menu_cumplido","texto":"Dar cumplido","tipo_menu":"cumplido"})
	opciones.append({"clave":"menu_despedirse","texto":"Despedirse","tipo_menu":"despedirse"})
	return opciones


func _establecer_menu_principal_social(mostrar: bool) -> void:
	_respuestas.clear()
	if not mostrar:
		return
	for opcion in _crear_menu_principal_social():
		_respuestas.append(opcion)


func _crear_opciones_submenu_social(categoria: String) -> Array[Dictionary]:
	var opciones: Array[Dictionary] = []
	var categoria_normalizada := categoria.strip_edges().to_lower()
	if not is_instance_valid(_fuente):
		return opciones

	# Las opciones visibles proceden exclusivamente de dialogos_game.
	# No generar preguntas/respuestas alternativas desde GDScript: el editor
	# de Supabase determina el contenido, clasificación y requisitos.
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	var datos_dialogo := _fuente.get_dialogue_data()

	# La estructura v1 de Supabase separa los temas por categoria:
	# contenido_narrativo.temas.preguntas y contenido_narrativo.temas.hablar.
	# Si existe la estructura nueva, es la fuente prioritaria incluso cuando
	# una categoria esta vacia. El formato antiguo solo sirve como compatibilidad
	# para registros que aun no tengan contenido_narrativo.
	var temas_variant: Variant = []
	var estructura_narrativa_nueva := false
	var contenido_narrativo_variant: Variant = datos_dialogo.get("contenido_narrativo", {})
	if contenido_narrativo_variant is Dictionary:
		var contenido_narrativo := contenido_narrativo_variant as Dictionary
		var temas_nuevos_variant: Variant = contenido_narrativo.get("temas", {})
		if temas_nuevos_variant is Dictionary:
			estructura_narrativa_nueva = true
			var temas_nuevos := temas_nuevos_variant as Dictionary
			var clave_categoria := "preguntas" if categoria_normalizada == "preguntar" else categoria_normalizada
			var categoria_variant: Variant = temas_nuevos.get(clave_categoria, [])
			if categoria_variant is Array:
				temas_variant = categoria_variant

	if not estructura_narrativa_nueva:
		temas_variant = datos_dialogo.get("temas_conversacion", [])
	if not temas_variant is Array:
		return opciones

	var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id) if relationship_system != null else {}
	var recuerdos: Array = relationship_system.obtener_recuerdos(personaje_id) if relationship_system != null else []
	var hitos_preguntar_agregados: Dictionary = {}
	if categoria_normalizada == "preguntar" and relationship_system != null:
		relationship_system.preparar_hitos_preguntas(personaje_id, temas_variant as Array)

	for tema_variant in temas_variant as Array:
		if not tema_variant is Dictionary:
			continue
		var tema := tema_variant as Dictionary
		var tipo_tema := str(tema.get("tipo", "")).strip_edges().to_lower()
		if not estructura_narrativa_nueva and categoria_normalizada == "preguntar":
			if tipo_tema not in ["preguntar", "pregunta", "preguntas"]:
				continue
			# Las cuatro preguntas personales nuevas deben declarar un hito.
			if relationship_system == null or not relationship_system.esta_hito_pregunta_desbloqueado(personaje_id, tema):
				continue
			var clave_hito := str(int(tema.get("hito", tema.get("hito_id", 0))))
			if hitos_preguntar_agregados.has(clave_hito):
				continue
		elif not estructura_narrativa_nueva and tipo_tema != categoria_normalizada:
			continue
		if not _cumple_requisitos_tema_conversacion(tema, relacion, recuerdos):
			continue

		var clave_tema := str(tema.get("clave", "")).strip_edges()
		var titulo := str(tema.get("texto", "")).strip_edges()
		var texto_jugador := str(tema.get("jugador", "")).strip_edges()
		var respuesta := _obtener_respuesta_tema(tema, clave_tema, recuerdos, relacion)
		if clave_tema.is_empty() or titulo.is_empty() or texto_jugador.is_empty() or respuesta.is_empty():
			continue

		var opcion := {
			"clave": clave_tema,
			"tipo": categoria_normalizada,
			"texto": titulo,
			"jugador": texto_jugador,
			"respuesta": respuesta,
			"respuesta_variantes_personalidad": tema.get("respuesta_variantes_personalidad", tema.get("variantes_personalidad", {})),
			"respuesta_variantes_relacion": tema.get("respuesta_variantes_relacion", tema.get("variantes_relacion", {})),
			"evento": str(tema.get("evento", "interesarse")),
			"importancia": _obtener_importancia_tema(tema)
		}
		var acciones_variant: Variant = tema.get("acciones", [])
		if acciones_variant is Array:
			opcion["acciones"] = (acciones_variant as Array).duplicate(true)
		opciones.append(opcion)
		if categoria_normalizada == "preguntar":
			hitos_preguntar_agregados[str(int(tema.get("hito", tema.get("hito_id", 0))))] = true

	return opciones


func _crear_opcion_social(clave: String, titulo: String, frase_jugador: String, respuesta: String, evento: String = "interesarse", importancia: float = 1.0) -> Dictionary:
	return {
		"clave": clave,
		"texto": titulo,
		"jugador": frase_jugador,
		"respuesta": respuesta,
		"evento": evento,
		"importancia": importancia
	}


func _nombre_social_actual() -> String:
	return _fuente.get_nombre_visual().strip_edges().to_lower() if is_instance_valid(_fuente) else ""


func _crear_opcion_dia_social() -> Dictionary:
	var contexto: Dictionary = {}
	if relationship_system != null and relationship_system.has_method("obtener_contexto_temporal"):
		var contexto_variant: Variant = relationship_system.obtener_contexto_temporal()
		if contexto_variant is Dictionary:
			contexto = contexto_variant
	var hora := float(contexto.get("hora_del_dia", 12.0))
	var periodo := str(contexto.get("periodo", "")).strip_edges().to_lower()
	var es_manana := periodo in ["amanecer", "manana", "mañana"] or (hora >= 5.0 and hora < 12.0)
	var es_noche := periodo == "noche" or hora >= 18.0 or hora < 5.0
	var frase := "¿Cómo va tu mañana?" if es_manana else ("¿Cómo te ha ido hoy?" if es_noche else "¿Cómo va tu día?")
	var nombre := _nombre_social_actual()
	var respuesta := "La mañana va bastante bien. He podido avanzar con mis cosas y todavía queda tiempo para lo que falta." if es_manana else "Ha sido un día bastante normal. He tenido mis cosas que hacer, pero nada fuera de lo común."
	match nombre:
		"elian":
			respuesta = "La mañana va bien. Ya he adelantado parte del trabajo de la panadería; espero que el resto salga igual de tranquilo." if es_manana else "Ha sido un día movido en la panadería, pero todo ha salido bastante bien. Ahora agradezco poder tomarme un respiro."
		"bruna":
			respuesta = "Bien, por ahora. He podido avanzar con algunas piezas y todavía tengo tiempo para revisar lo que queda." if es_manana else "Ha sido un día largo entre herramientas y encargos. Por suerte, he podido dejar varias cosas terminadas."
		"darven":
			respuesta = "La mañana está tranquila. He revisado los caminos y no he visto nada fuera de lo normal." if es_manana else "El día ha transcurrido sin incidentes importantes. Eso siempre es una buena noticia para el reino."
		"saira":
			respuesta = "Bastante bien. Ya han pasado algunas personas por el comercio y todavía espero recibir más movimiento." if es_manana else "Ha sido un día entretenido. Han pasado clientes y también han llegado algunas noticias interesantes."
		"narel":
			respuesta = "La mañana ha sido productiva. He podido revisar algunas notas antes de que empiecen las demás tareas." if es_manana else "He tenido un día lleno de ideas y documentos. Todavía estoy ordenando algunas cosas, pero avancé bastante."
	match nombre:
		"mara":
			respuesta = "Tranquila. Salí a hacer unas compras y luego di una vuelta por la plaza. No suelo quedarme mucho rato fuera."
		"ivo":
			respuesta = "Bien, aunque hoy tuve que parar un par de veces para descansar. Igual alcancé a saludar a medio reino, así que no fue un mal día."
		"nima":
			respuesta = "Bastante bien. Avancé con unas notas sobre fenómenos Oris y después fui a conversar un rato. Necesitaba despejarme."
	# Las respuestas no deben afirmar que sigue siendo de mañana cuando ya
	# cambió el periodo, ni ignorar la actividad real del personaje.
	if not es_manana:
		respuesta = respuesta.replace("La mañana", "El día")
	var contexto_actividad := _obtener_contexto_actividad_dialogo()
	var descripcion_actividad := _obtener_descripcion_actividad_dialogo(
		str(contexto_actividad.get("actividad", "")),
		str(contexto_actividad.get("ubicacion", "")),
		str(contexto_actividad.get("puesto", ""))
	)
	if not descripcion_actividad.is_empty() and not respuesta.to_lower().contains(descripcion_actividad.to_lower()):
		respuesta += " Ahora mismo estoy " + descripcion_actividad + "."
	return _crear_opcion_social("preguntar_dia", "Preguntar por su día", frase, respuesta)


func _crear_opcion_gustos_social() -> Dictionary:
	var nombre := _nombre_social_actual()
	var respuesta := "Me gusta tener un rato libre para descansar, pasear y hacer algo que me interese."
	match nombre:
		"elian":
			respuesta = "Me gusta caminar por el reino, probar recetas nuevas y compartir algo rico con los demás. También disfruto los ratos tranquilos."
		"bruna":
			respuesta = "Me gusta reparar cosas por gusto y trabajar en proyectos propios. Aunque intento que mis días libres no se conviertan en otra jornada de trabajo."
		"darven":
			respuesta = "Disfruto los paseos tranquilos. Cuando tengo tiempo libre suelo recorrer los alrededores, aunque me cuesta dejar de estar atento."
		"saira":
			respuesta = "Me gusta recorrer los puestos, descubrir mercancías curiosas y escuchar historias de quienes vienen de otros lugares."
		"narel":
			respuesta = "Me gusta leer y observar cosas que normalmente pasan desapercibidas. A veces empiezo por curiosidad y termino investigando durante horas."
	match nombre:
		"mara":
			respuesta = "Me gustan los paseos tranquilos, cocinar algo sencillo y escuchar a la gente cuando no hay demasiada prisa. También agradezco tener tiempo para mí."
		"ivo":
			respuesta = "Me gusta conversar, enterarme de las novedades y sentarme a escuchar historias. Si hay comida de por medio, mejor todavía."
		"nima":
			respuesta = "Me gusta investigar, pero también salir con amigos, probar comidas nuevas y recorrer lugares. Si sólo estudiara, me perdería demasiadas cosas."
	return _crear_opcion_social("gustos", "Preguntar qué le gusta hacer", "¿Qué te gusta hacer cuando tienes tiempo libre?", respuesta)


func _crear_opcion_consejo_social() -> Dictionary:
	var respuesta := "Mi consejo sería que observes bien la situación, preguntes cuando tengas dudas y no te apresures a decidir."
	match _nombre_social_actual():
		"elian":
			respuesta = "No intentes terminarlo todo de una vez. Haz las cosas con calma y deja un poco de tiempo para descansar; hasta una buena receta necesita su tiempo."
		"bruna":
			respuesta = "Asegúrate de entender el problema antes de empezar a arreglarlo. Trabajar dos veces por falta de atención es perder el tiempo."
		"darven":
			respuesta = "No tomes una decisión con información incompleta. Comprueba lo importante y piensa quién podría verse afectado."
		"saira":
			respuesta = "Pregunta, compara y escucha más de una versión. La primera historia rara vez cuenta todo."
		"narel":
			respuesta = "Separa los hechos de tus interpretaciones. Después podrás decidir qué pregunta merece investigarse."
	match _nombre_social_actual():
		"mara":
			respuesta = "No tienes que contarle todo a todo el mundo. Está bien tomarte tu tiempo y decidir con quién te sientes a salvo."
		"ivo":
			respuesta = "No gastes todas tus fuerzas intentando seguirle el ritmo a los demás. A veces descansar un rato te permite disfrutar mucho más del día."
		"nima":
			respuesta = "Ten curiosidad por muchas cosas. Investigar algo en serio está bien, pero también conviene salir, conocer gente y escuchar otras experiencias."
	return _crear_opcion_social("consejo_personal", "Pedirle un consejo", "¿Qué consejo me darías?", respuesta, "compartir_conocimiento")


func _crear_opcion_ayuda_social() -> Dictionary:
	var respuesta := _obtener_respuesta_ayuda_npc()
	var opcion := _crear_opcion_social(
		"preguntar_ayuda",
		"Preguntar si necesita ayuda",
		"¿Necesitas ayuda con algo?",
		respuesta,
		"interesarse",
		1.5
	)
	var mision_disponible := _obtener_mision_disponible_para_npc()
	if not mision_disponible.is_empty():
		opcion["respuesta"] = "Sí, todavía tengo ese encargo pendiente. Si sigues dispuesto a ayudarme, puedo explicártelo otra vez. " + str(mision_disponible.get("descripcion", ""))
		opcion["acciones"] = [{
			"tipo": "aceptar_mision",
			"mision_clave": str(mision_disponible.get("clave", "")),
			"texto": "Aceptar el encargo"
		}]
	return opcion


func _obtener_mision_disponible_para_npc() -> Dictionary:
	if mission_manager == null or not is_instance_valid(_fuente):
		return {}
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return {}
	for mision_variant in mission_manager.obtener_misiones():
		if not mision_variant is Dictionary:
			continue
		var mision := mision_variant as Dictionary
		var mision_id := str(mision.get("id", "")).strip_edges()
		if mision_id.is_empty():
			continue
		var estado := mission_manager.obtener_estado_mision(mision_id)
		if str(estado.get("estado", "disponible")) != "disponible":
			continue
		var origen := str(estado.get(
			"npc_origen_personaje_game_id",
			mision.get("npc_origen_personaje_game_id", mision.get("personaje_origen_id", ""))
		)).strip_edges()
		if origen != personaje_id:
			continue
		return mision.duplicate(true)
	return {}


func _crear_opcion_trabajo_social() -> Dictionary:
	var nombre := _nombre_social_actual()
	if nombre == "saira" and GameState.has_method("obtener_conversaciones_npc"):
		var progreso_historias: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_historias is Dictionary:
			var investigacion_variant: Variant = (progreso_historias as Dictionary).get("nima_ivo_investigacion", {})
			if investigacion_variant is Dictionary and int((investigacion_variant as Dictionary).get("etapa", 0)) >= 1:
				return _crear_opcion_social(
					"hablar_trabajo",
					"Hablar sobre su trabajo",
					"¿Cómo van tus responsabilidades últimamente?",
					"Estoy intentando localizar a un vendedor itinerante que trae preparados medicinales. Si averiguo cuándo vuelve, quizá pueda ayudar a Ivo."
				)
	var actividad := str(_fuente.datos.get("actividad_actual", "")).strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	var respuesta := "Tengo algunas tareas pendientes, como cualquiera. Intento organizarme para que no se me acumulen."
	match nombre:
		"elian":
			respuesta = "La panadería siempre tiene algo que hacer: preparar la masa, vigilar el horno y atender a quienes vienen. Me gusta que el trabajo termine siendo algo que podemos compartir."
		"bruna":
			respuesta = "Casi siempre estoy reparando o fabricando algo. Lo importante es entender para qué servirá cada pieza antes de ponerse a trabajar."
		"darven":
			respuesta = "Mi trabajo consiste en mantener los caminos seguros y estar atento a cualquier problema. A veces parece rutinario, pero conviene no confiarse."
		"saira":
			respuesta = "El comercio nunca se queda quieto. Hay que revisar cuentas, atender a la gente y estar pendiente de lo que llega desde fuera."
		"narel":
			respuesta = "Paso bastante tiempo revisando documentos y comparando observaciones. Una investigación rara vez avanza en línea recta."
	var descripcion_actividad := _obtener_descripcion_actividad_dialogo(actividad)
	if not descripcion_actividad.is_empty():
		respuesta += " Ahora mismo estoy " + descripcion_actividad + "."
	match nombre:
		"mara":
			respuesta = "No tengo un trabajo aquí. Me ocupo de mis cosas y procuro pasar desapercibida. Por ahora eso me basta."
		"ivo":
			respuesta = "No trabajo. Entre mis descansos y las vueltas que doy por el pueblo ya tengo el día bastante ocupado."
		"nima":
			var actividad_nima := _obtener_descripcion_actividad_dialogo(actividad)
			if not actividad_nima.is_empty():
				respuesta = "Estudio por mi cuenta. Ahora mismo estoy " + actividad_nima + "."
			else:
				respuesta = "Estudio por mi cuenta. También leo sobre otras materias cuando encuentro algo interesante."
	return _crear_opcion_social("hablar_trabajo", "Hablar sobre su trabajo", "¿Cómo van tus responsabilidades últimamente?", respuesta)


func _crear_opcion_reino_social() -> Dictionary:
	var respuesta := "Creo que el reino se construye con el trabajo cotidiano de quienes viven aquí. Siempre hay algo que se puede mejorar."
	match _nombre_social_actual():
		"elian":
			respuesta = "Me gusta que la gente se reúna en la plaza y pase por la panadería. Esas pequeñas costumbres hacen que el reino se sienta como un hogar."
		"bruna":
			respuesta = "El reino necesita que cuidemos sus caminos, herramientas y edificios. Si cada cual mantiene su parte, todos vivimos mejor."
		"darven":
			respuesta = "Un reino tranquilo depende de que sus habitantes puedan trabajar y descansar sin miedo. Eso es lo que intento proteger."
		"saira":
			respuesta = "Por aquí pasan mercancías y noticias de muchos lugares. A veces basta escuchar a los viajeros para saber qué ocurre más allá."
		"narel":
			respuesta = "El reino reúne oficios, conocimientos y vidas distintas. Creo que entender cómo se relacionan es tan importante como estudiar cada parte."
	match _nombre_social_actual():
		"mara":
			respuesta = "Me gusta que aquí cada quien pueda hacer su vida. Mientras pueda vivir tranquila y nadie se meta demasiado en mis asuntos, estoy bien."
		"ivo":
			respuesta = "Me gusta este lugar. Siempre encuentro a alguien con quien hablar, y si me canso sé que puedo sentarme un rato en la posada o en la plaza."
		"nima":
			respuesta = "Hay muchas cosas que todavía no entiendo del reino. Me gusta estudiar sus fenómenos, pero también conocer a quienes viven aquí; cada persona sabe algo distinto."
	return _crear_opcion_social("hablar_reino", "Hablar sobre el reino", "¿Qué piensas del lugar en el que vivimos?", respuesta)


func _crear_opcion_novedades_social() -> Dictionary:
	var respuesta := "Últimamente no ha ocurrido nada extraordinario, aunque siempre aparece alguna pequeña novedad."
	match _nombre_social_actual():
		"elian":
			respuesta = "He estado probando una receta nueva. Todavía estoy ajustando algunos detalles, pero creo que pronto podré compartirla."
		"bruna":
			respuesta = "Estoy pensando en mejorar algunas herramientas del taller. Si encuentro una forma sencilla de hacerlo, quizá pueda ahorrar bastante trabajo."
		"darven":
			respuesta = "He estado revisando algunos tramos de los caminos. Por ahora todo parece en orden, pero prefiero comprobarlo personalmente."
		"saira":
			respuesta = "Han llegado algunos productos y rumores de fuera. Todavía no sé cuáles merecen atención, pero seguro que algo interesante sale de ahí."
		"narel":
			respuesta = "He encontrado una referencia curiosa en unos documentos. Aún no puedo asegurar qué significa, pero merece la pena seguir revisándola."
	match _nombre_social_actual():
		"mara":
			respuesta = "Nada importante. Aunque creo que ya estoy empezando a reconocer algunas caras de la plaza. Supongo que eso es bueno."
		"ivo":
			respuesta = "Me encontré con varias personas hoy. Todos parecen empeñados en que no me quede encerrado en casa. Es difícil aburrirse así."
		"nima":
			respuesta = "Estoy comparando unas observaciones sobre fenómenos Oris. También quedé con unos amigos para comer; no todo puede ser apuntar y medir."
	return _crear_opcion_social("hablar_novedades", "Compartir novedades", "¿Ha ocurrido algo interesante últimamente?", respuesta)


func _crear_opcion_preocupacion_social() -> Dictionary:
	var respuesta := "Hay algunas cosas que me preocupan, pero intento ocuparme de ellas con calma."
	match _nombre_social_actual():
		"elian":
			respuesta = "A veces me preocupa no llegar a todos los pedidos sin descuidar la calidad. Prefiero hacer menos y hacerlo bien."
		"bruna":
			respuesta = "Me preocupa que una pieza falle cuando alguien dependa de ella. Por eso reviso cada detalle antes de darla por terminada."
		"darven":
			respuesta = "Me preocupa pasar por alto una señal importante. La tranquilidad del pueblo depende de prestar atención."
		"saira":
			respuesta = "Me preocupa que un mal cálculo afecte al comercio y a quienes dependen de él."
		"narel":
			respuesta = "Me preocupa confundir una hipótesis convincente con una conclusión verdadera. Hay que saber cuándo todavía faltan pruebas."
	match _nombre_social_actual():
		"mara":
			var confianza_mara := int(_fuente.get_meta("confianza_local", 0))
			if confianza_mara >= 5:
				respuesta = "Tuve que dejar mi hogar por motivos políticos. No puedo contarte todos los detalles todavía, pero aquí intento empezar de nuevo sin que me encuentren. Gracias por no presionarme."
			elif confianza_mara >= 3:
				respuesta = "Hay cosas de mi pasado que prefiero no contar todavía. Tu compañía me ha ayudado a sentirme un poco más tranquila, pero necesito ir despacio."
			else:
				respuesta = "A veces me cuesta acostumbrarme a vivir en un lugar nuevo. Prefiero no hablar mucho de eso, pero agradezco poder estar tranquila."
		"ivo":
			respuesta = "A veces me frustra cansarme tan rápido. Quiero acompañar a mis amigos a todas partes, pero hay días en que el cuerpo no me sigue el ritmo."
		"nima":
			respuesta = "Me preocupa dedicar tanto tiempo a investigar que termine dejando de lado a mis amigos. Estoy intentando organizarme mejor."
	return _crear_opcion_social("hablar_preocupacion", "Hablar de lo que le preocupa", "¿Hay algo que te preocupe últimamente?", respuesta, "interesarse", 1.5)


func _obtener_respuesta_ayuda_npc() -> String:
	if not is_instance_valid(_fuente):
		return "Gracias por ofrecerte. Ahora mismo no tengo nada que pedirte."
	var nombre_npc := _fuente.get_nombre_visual()
	var nombre_local := str(_fuente.get_meta("habitante_local_clave", ""))
	if nombre_local == "mara":
		if int(_fuente.get_meta("confianza_local", 0)) >= 3:
			return "Te agradezco que preguntes. Por ahora sólo necesito que respetes mi tranquilidad y no hagas preguntas sobre dónde vivía antes."
		return "Gracias por ofrecerte. Por ahora estoy bien; prefiero ocuparme de mis cosas con discreción."
	if nombre_local == "ivo":
		return "No tengo un encargo concreto. Me gustaría poder acompañar a mis amigos sin tener que parar tanto, pero hoy prefiero descansar un poco."
	if nombre_local == "nima":
		return "Por ahora sigo reuniendo observaciones sobre algunos fenómenos Oris. Si encuentro algo que podamos comprobar juntos, te lo diré."
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	var lineas_activas: Array[String] = []
	var lineas_disponibles: Array[String] = []
	if mission_manager != null:
		for mision_variant in mission_manager.obtener_misiones_activas():
			if not mision_variant is Dictionary:
				continue
			var mision := mision_variant as Dictionary
			var origen := str(mision.get("npc_origen_personaje_game_id", mision.get("personaje_origen_id", ""))).strip_edges()
			if origen != personaje_id:
				continue
			var nombre_mision := str(mision.get("nombre", "un encargo")).strip_edges()
			var detalle := ""
			var objetivos_variant: Variant = mision.get("objetivos", [])
			if objetivos_variant is Array:
				for objetivo_variant in objetivos_variant as Array:
					if not objetivo_variant is Dictionary:
						continue
					var objetivo := objetivo_variant as Dictionary
					if bool(objetivo.get("completado", false)):
						continue
					detalle = str(objetivo.get("descripcion", objetivo.get("nombre", ""))).strip_edges()
					if detalle.is_empty():
						detalle = "progreso %d/%d" % [int(objetivo.get("progreso", 0)), int(objetivo.get("cantidad_requerida", 1))]
					else:
						detalle += " (%d/%d)" % [int(objetivo.get("progreso", 0)), int(objetivo.get("cantidad_requerida", 1))]
					break
			lineas_activas.append(nombre_mision + (": " + detalle if not detalle.is_empty() else " sigue en marcha"))
		for mision_base_variant in mission_manager.obtener_misiones():
			if not mision_base_variant is Dictionary:
				continue
			var mision_base := mision_base_variant as Dictionary
			var id_mision := str(mision_base.get("id", "")).strip_edges()
			if id_mision.is_empty():
				continue
			var estado := mission_manager.obtener_estado_mision(id_mision)
			var origen_base := str(estado.get(
				"npc_origen_personaje_game_id",
				mision_base.get("npc_origen_personaje_game_id", mision_base.get("personaje_origen_id", ""))
			)).strip_edges()
			if origen_base != personaje_id:
				continue
			if str(estado.get("estado", "disponible")) != "disponible":
				continue
			var nombre_mision_base := str(mision_base.get("nombre", "un encargo")).strip_edges()
			var descripcion := str(mision_base.get("descripcion", "")).strip_edges()
			lineas_disponibles.append(nombre_mision_base + (": " + descripcion if not descripcion.is_empty() else ""))
	if not lineas_activas.is_empty() or not lineas_disponibles.is_empty():
		var texto := ""
		if not lineas_activas.is_empty():
			texto += "Sí, hay algo que seguimos teniendo pendiente. "
			for detalle_activo in lineas_activas:
				texto += detalle_activo + ". "
		if not lineas_disponibles.is_empty():
			texto += "También podría ofrecerte estos encargos: "
			for detalle_disponible in lineas_disponibles:
				texto += detalle_disponible + ". "
		return texto.strip_edges()
	var actividad := str(_fuente.datos.get("actividad_actual", "")).strip_edges().to_lower()
	var descripcion_actividad := _obtener_descripcion_actividad_dialogo(actividad)
	if not descripcion_actividad.is_empty():
		return "Gracias por ofrecerte. Ahora mismo estoy " + descripcion_actividad + ", pero puedo arreglármelas por mi cuenta."
	match _nombre_social_actual():
		"elian":
			return "Gracias por ofrecerte. Por ahora tengo la panadería bajo control, pero si surge algún encargo te lo diré."
		"bruna":
			return "Se agradece. De momento puedo ocuparme de mis reparaciones, aunque siempre viene bien tener a alguien dispuesto a echar una mano."
		"darven":
			return "Gracias. Por ahora no necesito apoyo, pero si surge algún problema en los caminos te avisaré."
		"saira":
			return "Qué amable. De momento puedo atender el comercio, pero nunca está de más contar con alguien de confianza."
		"narel":
			return "Gracias por ofrecerte. Por ahora puedo continuar con mis investigaciones, aunque quizá necesite ayuda más adelante."
	return "Gracias por ofrecerte. Si necesito algo, te lo haré saber."


func _crear_opcion_cumplido_social() -> Dictionary:
	var respuesta := "Gracias. Es agradable que alguien se haya fijado en el esfuerzo que pongo."
	match _nombre_social_actual():
		"elian":
			respuesta = "¡Gracias! A veces uno pasa tantas horas entre harina y hornos que olvida que su trabajo también alegra a los demás."
		"bruna":
			respuesta = "Lo aprecio. No busco reconocimiento, pero se agradece que notes el cuidado que pongo en cada pieza."
		"darven":
			respuesta = "Gracias. Cumplir con mi deber es lo esperado, aunque escuchar eso hace que la guardia pese menos."
		"saira":
			respuesta = "¡Qué amable! En el comercio una escucha muchas opiniones; no todas son tan agradables como la tuya."
		"narel":
			respuesta = "Gracias. A veces me concentro tanto en investigar que olvido que alguien puede valorar el esfuerzo."
		"mara":
			respuesta = "Gracias. No siempre sé qué decir cuando me hacen un cumplido, pero me alegra que lo pienses."
		"ivo":
			respuesta = "Gracias. A veces me cuesta seguir el ritmo, así que se agradece que también veas lo que sí puedo hacer."
		"nima":
			respuesta = "Gracias. Me gusta que valores el esfuerzo, aunque todavía prefiero esperar a tener resultados antes de dar algo por terminado."
	return _crear_opcion_social("cumplido", "Dar cumplido", "Quería decirte que valoro lo que haces. Se nota el esfuerzo que pones.", respuesta, "apoyar")


func _crear_opcion_despedida_social() -> Dictionary:
	return {
		"clave":"despedirse",
		"texto":"Despedirse",
		"jugador":"Ha sido bueno hablar contigo. Nos vemos.",
		"respuesta":_obtener_reaccion_despedida_rutina(),
		"despedida":true,
		"importancia":1.0
	}


func _crear_opciones_conversacion() -> Array[Dictionary]:
	# Los temas narrativos proceden de dialogos_game. El fallback mantiene
	# compatibilidad con NPC que todavía no tienen temas propios en Supabase.
	if is_instance_valid(_fuente):
		var personaje_id := _fuente.get_personaje_game_id().strip_edges()
		var datos_dialogo := _fuente.get_dialogue_data()
		var temas_variant: Variant = datos_dialogo.get("temas_conversacion", [])
		if temas_variant is Array and not (temas_variant as Array).is_empty():
			var opciones_datos: Array[Dictionary] = []
			var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id) if relationship_system != null else {}
			var recuerdos: Array = relationship_system.obtener_recuerdos(personaje_id) if relationship_system != null else []
			for tema_variant in temas_variant as Array:
				if not tema_variant is Dictionary:
					continue
				var tema := tema_variant as Dictionary
				if not _cumple_requisitos_tema_conversacion(tema, relacion, recuerdos):
					continue
				var clave_tema := str(tema.get("clave", "")).strip_edges()
				var respuesta := _obtener_respuesta_tema(tema, clave_tema, recuerdos, relacion)
				var texto_jugador := str(tema.get("jugador", "")).strip_edges()
				var titulo := str(tema.get("texto", "")).strip_edges()
				if clave_tema.is_empty() or texto_jugador.is_empty() or respuesta.is_empty() or titulo.is_empty():
					continue
				opciones_datos.append({
					"clave": clave_tema,
					"texto": titulo,
					"jugador": texto_jugador,
					"respuesta": respuesta,
					"respuesta_variantes_personalidad": tema.get("respuesta_variantes_personalidad", tema.get("variantes_personalidad", {})),
					"respuesta_variantes_relacion": tema.get("respuesta_variantes_relacion", tema.get("variantes_relacion", {})),
					"evento": str(tema.get("evento", "interesarse")),
					"importancia": _obtener_importancia_tema(tema)
				})
			_agregar_opciones_conocimiento_npc(opciones_datos, personaje_id)
			_agregar_opcion_acontecimiento_actual(opciones_datos)
			_agregar_opcion_consecuencia_social(opciones_datos, personaje_id)
			return _completar_opciones_conversacion(opciones_datos, relacion)

	var nombre := _fuente.get_nombre_visual().strip_edges().to_lower()
	var actividad := str(_fuente.datos.get("actividad_actual", "")).replace("_", " ").strip_edges()
	var planes := "Hoy quiero cumplir con mis responsabilidades y reservar algo de tiempo para descansar."
	var cumplido := "Gracias. Es agradable que alguien se fije en el esfuerzo que pongo."
	var aficiones := "Cuando tengo tiempo libre, intento descansar y hacer algo distinto a mis obligaciones."
	var preocupacion := "Hay asuntos que prefiero ordenar con calma. Gracias por interesarte."
	var consejo := "Mi consejo es que no intentes resolverlo todo de una vez. Da un paso y observa qué cambia."
	var opinion_torres := "Torres es un lugar con personas distintas. Si uno presta atención, siempre descubre algo nuevo."
	match nombre:
		"elian":
			planes = "Quiero terminar la hornada y atender la panadería. Después espero tener un rato tranquilo."
			cumplido = "¡Gracias! A veces uno pasa tantas horas entre harina y hornos que olvida que su trabajo también alegra a los demás."
			aficiones = "Me gusta caminar y probar recetas nuevas. No todo tiene que terminar convertido en pan para vender."
			preocupacion = "A veces me preocupa no llegar a todos los pedidos sin descuidar la calidad."
			consejo = "No apures una buena receta. Es mejor preparar algo bien y a tiempo que entregar cualquier cosa por terminar antes."
			opinion_torres = "Torres tiene buen movimiento. La gente necesita un lugar donde reunirse y compartir algo recién hecho."
		"bruna":
			planes = "Tengo trabajo pendiente con las herramientas y las piezas. Después quiero revisar mis propios proyectos."
			cumplido = "Lo aprecio. No busco reconocimiento, pero se agradece que notes el cuidado que pongo en cada pieza."
			aficiones = "Me gusta reparar cosas por gusto, aunque intento que mis días libres no se conviertan en otra jornada de trabajo."
			preocupacion = "Me preocupa que una pieza falle cuando alguien dependa de ella. Por eso reviso cada detalle."
			consejo = "Antes de dar algo por terminado, comprueba los detalles. La paciencia evita muchos problemas."
			opinion_torres = "Torres necesita buenos caminos, edificios firmes y gente dispuesta a cuidar lo que construye."
		"darven":
			planes = "Hoy seguiré atento a la seguridad de Torres. Cuando acabe mi turno, revisaré los alrededores."
			cumplido = "Gracias. Cumplir con mi deber es lo esperado, aunque escuchar eso hace que la guardia pese menos."
			aficiones = "Disfruto los paseos tranquilos. Incluso fuera de servicio me cuesta dejar de observar los caminos."
			preocupacion = "Me preocupa pasar por alto una señal importante. La tranquilidad del pueblo depende de prestar atención."
			consejo = "Mantén la calma y observa antes de actuar. Una decisión apresurada puede poner a otros en peligro."
			opinion_torres = "Un pueblo seguro permite que todos trabajen y descansen sin miedo. Eso es lo que intento proteger."
		"saira":
			planes = "Tengo que atender el comercio y revisar algunas cuentas. También quiero enterarme de las novedades."
			cumplido = "¡Qué amable! En el comercio una escucha muchas opiniones; no todas son tan agradables como la tuya."
			aficiones = "Me gusta recorrer los puestos y descubrir mercancías curiosas sin tener que pensar en los precios."
			preocupacion = "Me preocupa que un mal cálculo afecte al comercio y a quienes dependen de él."
			consejo = "Escucha, compara y no te quedes con la primera impresión. Siempre conviene conocer varias versiones."
			opinion_torres = "Torres es un punto de encuentro. Las mercancías y las noticias que llegan dicen mucho de lo que ocurre fuera."
		"narel":
			planes = "Quiero avanzar con mis observaciones y consultar algunos documentos. Quizá encuentre algo interesante."
			cumplido = "Gracias. A veces me concentro tanto en investigar que olvido que alguien puede valorar el esfuerzo."
			aficiones = "Leo por placer, aunque a veces termino investigando algo sin darme cuenta."
			preocupacion = "Me preocupa confundir una hipótesis convincente con una conclusión verdadera."
			consejo = "Distingue lo que sabes de lo que supones. Una buena pregunta puede valer más que una respuesta apresurada."
			opinion_torres = "Torres reúne oficios, conocimientos y vidas distintas. Su mayor fortaleza está en sus habitantes."
		"abel":
			planes = "Hoy debo atender varios asuntos del reino. Espero escuchar a los habitantes y dejar un momento para descansar."
			cumplido = "Te agradezco el comentario. Las responsabilidades no suelen venir acompañadas de elogios."
			aficiones = "Aprecio los momentos tranquilos, conversar con los habitantes y conocer el reino sin reuniones."
			preocupacion = "Me preocupa tomar decisiones sin escuchar a quienes vivirán con sus consecuencias."
			consejo = "Antes de decidir, escucha a quienes se verán afectados. La responsabilidad empieza por comprenderlos."
			opinion_torres = "Torres es importante por su gente. Quiero que sea un lugar donde todos puedan construir una vida tranquila."
		"liam":
			planes = "Quiero terminar mis obligaciones y salir un rato del castillo. Siempre ocurre algo interesante en Torres."
			cumplido = "¡Gracias! No sabía que te habías fijado. Me has alegrado el día."
			aficiones = "Me gusta salir del castillo, caminar por la plaza y escuchar las historias de la gente."
			preocupacion = "A veces siento que todavía tengo mucho que aprender. Quiero encontrar una forma de ayudar."
			consejo = "No esperes a saberlo todo para intentar algo bueno. Aprende de cada paso y no tengas miedo de preguntar."
			opinion_torres = "Me gusta que en Torres siempre haya alguien haciendo algo. A veces sólo hace falta salir y conocer mejor el lugar."
		"mara":
			planes = "Hoy quiero hacer mis cosas con calma. Si después me apetece, saldré a ver qué hay por la plaza."
			cumplido = "Gracias. No siempre sé qué responder cuando me dicen algo así, pero lo aprecio."
			aficiones = "Me gusta caminar sin tener que llegar a ninguna parte y encontrar algún rincón tranquilo."
			preocupacion = "A veces me cuesta saber cuánto contar de mí. Prefiero conocer bien a alguien antes de confiar."
			consejo = "No tienes que responder de inmediato. Date tiempo para pensar qué quieres hacer."
			opinion_torres = "Torres puede ser un lugar tranquilo si uno encuentra su espacio. No todos necesitamos estar rodeados de gente."
		"ivo":
			planes = "Quiero pasar por la plaza y quizá comprar algo en la panadería. Si me canso, haré una pausa."
			cumplido = "¡Gracias! Me alegra que lo digas. A veces uno necesita escuchar algo bueno en medio del día."
			aficiones = "Me gusta conversar, probar algo rico y salir a pasear. No hace falta ir muy lejos para pasarlo bien."
			preocupacion = "Me frustra tener que calcular cuánto puedo caminar algunos días. Igual intento no dejar de hacer mis planes."
			consejo = "No te compares con el ritmo de los demás. Encuentra uno que puedas mantener y disfruta el camino."
			opinion_torres = "Me gusta Torres porque siempre hay alguien con quien conversar. Hasta un paseo corto puede terminar siendo un buen día."
		"nima":
			planes = "Quiero revisar unas notas y después salir un rato. Llevo demasiado tiempo mirando los mismos apuntes."
			cumplido = "Gracias. Me cuesta dejar de pensar en lo que falta, así que viene bien que alguien note lo que ya hice."
			aficiones = "Me gusta investigar cosas que despiertan mi curiosidad, pero también disfruto conversar y salir con mis amigos."
			preocupacion = "Me preocupa entusiasmarme con una idea y pasar por alto algo que la contradiga."
			consejo = "Haz preguntas, pero escucha también las respuestas. A veces un detalle pequeño cambia lo que creías saber."
			opinion_torres = "En Torres hay muchas cosas que todavía no entiendo. Lo mejor es que siempre encuentro a alguien dispuesto a contarme algo."

	# La actividad ya aparece en el saludo contextual. No concatenar aquí
	# claves internas del horario como "estoy con pasear" o "estoy con hornear".
	var opciones_generales: Array[Dictionary] = [
		{"clave": "planes_hoy", "texto": "Preguntar por sus planes de hoy", "jugador": "¿Qué planes tienes para hoy?", "respuesta": planes, "evento": "interesarse", "importancia": 1.0},
		{"clave": "cumplido", "texto": "Dar un cumplido", "jugador": "Quería decirte que haces un buen trabajo. Se nota el esfuerzo que pones.", "respuesta": cumplido, "evento": "apoyar", "importancia": 1.0},
		{"clave": "aficiones", "texto": "Preguntar por sus aficiones", "jugador": "¿Qué te gusta hacer cuando tienes tiempo libre?", "respuesta": aficiones, "evento": "interesarse", "importancia": 1.0},
		{"clave": "preocupaciones", "texto": "Preguntar qué le preocupa", "jugador": "¿Hay algo que te preocupe últimamente?", "respuesta": preocupacion, "evento": "interesarse", "importancia": 1.5},
		{"clave": "consejo", "texto": "Pedirle un consejo", "jugador": "¿Qué consejo me darías?", "respuesta": consejo, "evento": "compartir_conocimiento", "importancia": 1.0},
		{"clave": "opinion_torres", "texto": "Hablar sobre Torres", "jugador": "¿Qué opinas de vivir en Torres?", "respuesta": opinion_torres, "evento": "interesarse", "importancia": 1.0}
	]
	var estado := "Bien, gracias. ¿Y tú? Hoy ha sido un día bastante normal."
	match nombre:
		"elian":
			estado = "Estoy bien, gracias. Ha sido un día tranquilo y eso me permite llevar el trabajo sin apuros."
		"bruna":
			estado = "Estoy bien. Algo cansada, quizá, pero nada que no se solucione terminando el trabajo pendiente."
		"darven":
			estado = "Me encuentro bien. Mientras todo siga tranquilo y no haya incidentes, puedo decir que es un buen día."
		"saira":
			estado = "Bastante bien. Un poco ocupada, pero siempre aparece algo interesante que anima el día."
		"narel":
			estado = "Diría que bien. He tenido algunas ideas dando vueltas y todavía estoy ordenándolas."
		"mara":
			estado = "Estoy bien. Hoy necesitaba un poco de tranquilidad, nada más."
		"ivo":
			estado = "Bien, aunque hoy voy a tomarme las cosas con calma. ¿Y tú?"
		"nima":
			estado = "Bien. Tengo varias cosas en la cabeza, pero por ahora puedo dejarlas a un lado."
	opciones_generales.append({
		"clave": "estado_animo",
		"texto": "Preguntar cómo se siente",
		"jugador": "¿Cómo te has sentido últimamente?",
		"respuesta": estado,
		"evento": "interesarse",
		"importancia": 2.0
	})
	_agregar_opciones_conocimiento_npc(opciones_generales, _fuente.get_personaje_game_id())
	_agregar_opcion_acontecimiento_actual(opciones_generales)
	_agregar_opcion_consecuencia_social(opciones_generales, _fuente.get_personaje_game_id())
	return _completar_opciones_conversacion(opciones_generales, relationship_system.obtener_relacion(_fuente.get_personaje_game_id()) if relationship_system != null else {})


## Los conocimientos que llegaron por conversaciones entre habitantes pueden
## convertirse en temas del diálogo individual, conservando su procedencia.
## Los acontecimientos comunitarios actuales generan temas temporales para
## quienes realmente están participando en ellos.
func _agregar_opcion_acontecimiento_actual(opciones: Array[Dictionary]) -> void:
	if not is_instance_valid(_fuente):
		return
	var clave_evento := str(_fuente.get_meta("evento_comunitario_actual", "")).strip_edges()
	if clave_evento.is_empty():
		return
	var titulo := ""
	var respuesta := ""
	match clave_evento:
		"mercado_vecinal":
			titulo = "el mercado de hoy"
			respuesta = "Hoy hay bastante movimiento en la plaza. Me gusta encontrarme con los demás sin tener que organizarlo todo de antemano."
		"comida_comunitaria":
			titulo = "la comida comunitaria"
			respuesta = "Es agradable compartir un rato con los vecinos. No siempre tenemos tiempo para sentarnos todos juntos."
		"celebracion_estacional":
			titulo = "el cambio de estación"
			respuesta = "El cambio de estación siempre modifica el ritmo del reino. Hoy parece que todos han encontrado un momento para reunirse."
		_:
			titulo = str(_fuente.get_meta("actividad_actual", "la actividad de hoy")).replace("_", " ")
			respuesta = "Hoy hay una actividad comunitaria en Torres. Es una buena ocasión para encontrarse con otros habitantes."
	if titulo.is_empty():
		return
	var clave := "acontecimiento_" + clave_evento
	for existente in opciones:
		if str(existente.get("clave", "")) == clave:
			return
	opciones.append({
		"clave": clave,
		"texto": "Hablar sobre " + titulo,
		"jugador": "¿Qué te parece " + titulo + "?",
		"respuesta": respuesta,
		"evento": "interesarse",
		"importancia": 2.0
	})


## Los patrones se forman a partir de acciones repetidas y persistentes,
## no de una sola respuesta aislada.
func _agregar_opcion_consecuencia_social(opciones: Array[Dictionary], personaje_id: String) -> void:
	if relationship_system == null or not is_instance_valid(relationship_system):
		return
	if not relationship_system.has_method("obtener_tendencias_sociales"):
		return
	var tendencias: Dictionary = relationship_system.call("obtener_tendencias_sociales", personaje_id)
	var texto := ""
	var respuesta := ""
	var clave := ""
	if int(tendencias.get("promesas_cumplidas", 0)) >= 2:
		clave = "consecuencia_constancia"
		texto = "tu constancia"
		respuesta = "He notado que sueles cumplir lo que dices. Con el tiempo, eso hace más fácil confiar en alguien."
	elif int(tendencias.get("promesas_rotas", 0)) >= 2:
		clave = "consecuencia_promesas_rotas"
		texto = "las promesas"
		respuesta = "Recuerdo que algunas cosas que prometiste no llegaron a ocurrir. No voy a fingir que no pasó; la confianza necesita tiempo para recuperarse."
	elif int(tendencias.get("traiciones", 0)) >= 1 or int(tendencias.get("mentiras", 0)) >= 2:
		clave = "consecuencia_confianza"
		texto = "la confianza entre nosotros"
		respuesta = "Algunas cosas que ocurrieron cambiaron la forma en que confío en ti. No voy a ignorarlas, pero tampoco cerraré la puerta a que las cosas mejoren con el tiempo."
	elif int(tendencias.get("faltas_respeto", 0)) >= 2:
		clave = "consecuencia_limites"
		texto = "el respeto"
		respuesta = "Algunas conversaciones anteriores me hicieron sentir que no estabas escuchando mis límites. Prefiero que podamos hablar con más cuidado."
	elif int(tendencias.get("apoyos", 0)) >= 4 or int(tendencias.get("ayudas", 0)) >= 3:
		clave = "consecuencia_apoyo"
		texto = "la ayuda que has ofrecido"
		respuesta = "Has estado presente en varias ocasiones. No olvido esos gestos, aunque a veces no encuentre la forma de agradecértelos."
	elif int(tendencias.get("conocimientos_compartidos", 0)) >= 3:
		clave = "consecuencia_intereses_compartidos"
		texto = "lo que hemos aprendido juntos"
		respuesta = "Hemos compartido varias ideas y conocimientos. Me gusta que nuestras conversaciones no se queden siempre en lo superficial."
	if clave.is_empty():
		return
	for existente in opciones:
		if str(existente.get("clave", "")) == clave:
			return
	opciones.append({
		"clave": clave,
		"texto": "Hablar sobre " + texto,
		"jugador": "Quería hablar sobre cómo han sido nuestras últimas interacciones.",
		"respuesta": respuesta,
		"evento": "interesarse",
		"importancia": 3.5
	})


func _agregar_opciones_conocimiento_npc(opciones: Array[Dictionary], personaje_id: String) -> void:
	if relationship_system == null or not is_instance_valid(relationship_system):
		return
	for conocimiento_variant in relationship_system.obtener_conocimientos_npc(personaje_id):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		var clave_conocimiento := str(conocimiento.get("clave", "")).strip_edges()
		var titulo := str(conocimiento.get("titulo", conocimiento.get("tema", "un asunto"))).replace("_", " ").strip_edges()
		var detalle := str(conocimiento.get("detalle", "")).strip_edges()
		if clave_conocimiento.is_empty() or detalle.is_empty():
			continue
		var clave_opcion := "conocimiento_" + clave_conocimiento
		var ya_existe := false
		for opcion_existente in opciones:
			if str(opcion_existente.get("clave", "")) == clave_opcion:
				ya_existe = true
				break
		if ya_existe:
			continue
		var fuente := str(conocimiento.get("transmitido_por", conocimiento.get("fuente", ""))).strip_edges()
		var respuesta := ""
		if fuente == "viajeros":
			respuesta = "Escuché este relato de unos viajeros. "
		elif not fuente.is_empty():
			respuesta = "Me llegó por " + fuente.capitalize() + ". "
		else:
			respuesta = "Esto es lo que sé hasta ahora. "
		respuesta += detalle
		var verificacion := str(conocimiento.get("verificacion", "")).strip_edges()
		if verificacion in ["testimonio_no_verificado", "rumor_no_verificado"]:
			respuesta += " Por ahora no está verificado y prefiero no presentarlo como un hecho."
		opciones.append({
			"clave": clave_opcion,
			"texto": "Preguntar por " + titulo,
			"jugador": "¿Qué sabes sobre " + titulo + "?",
			"respuesta": respuesta,
			"evento": "interesarse",
			"importancia": 2.5
		})


func _completar_opciones_conversacion(opciones: Array[Dictionary], relacion: Dictionary) -> Array[Dictionary]:
	var candidatas := opciones.duplicate(true)
	var elegidas: Array[Dictionary] = []
	var usadas: Array[String] = []
	var actividad := str(_fuente.datos.get("actividad_actual", "")).replace("_", " ").strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	var nombre := _fuente.get_nombre_visual().strip_edges().to_lower() if is_instance_valid(_fuente) else ""
	var confianza := float(relacion.get("confianza", 0.0))
	var amistad := float(relacion.get("amistad", 0.0))
	var afecto := float(relacion.get("afecto", 0.0))
	var respeto := float(relacion.get("respeto", 0.0))

	var respuesta_estado := "He estado bien, aunque algunos días se hacen más largos que otros."
	var respuesta_consejo := "Te diría que observes bien la situación antes de decidir. A veces ayuda escuchar otra perspectiva."
	var respuesta_cumplido := "Gracias. Es agradable que alguien se haya fijado en el esfuerzo que pongo."
	var respuesta_planes := "Hoy quiero cumplir con mis responsabilidades y reservar algo de tiempo para descansar."
	var respuesta_aficiones := "Cuando tengo tiempo libre, intento descansar y hacer algo distinto a mis obligaciones."
	match nombre:
		"elian":
			respuesta_estado = "Estoy bien. A veces termino cansado, pero me gusta tener una rutina y saber que mi trabajo sirve para alguien."
			respuesta_consejo = "No te exijas terminar todo hoy. Haz las cosas con calma y deja un poco de tiempo para descansar."
			respuesta_cumplido = "Gracias. A veces uno sólo ve el pan terminado y no todo el trabajo que hay detrás. Me alegra que lo valores."
			respuesta_planes = "Quiero terminar la hornada y atender la panadería. Después espero tener un rato tranquilo."
			respuesta_aficiones = "Me gusta caminar y probar recetas nuevas. No todo tiene que terminar convertido en pan para vender."
		"bruna":
			respuesta_estado = "Estoy bien. Si algo me preocupa, prefiero ocuparme de ello en vez de darle vueltas."
			respuesta_consejo = "Asegúrate de entender el problema antes de empezar a arreglarlo. Trabajar dos veces por falta de atención es perder el tiempo."
			respuesta_cumplido = "Lo aprecio. No busco reconocimiento, pero se agradece que notes el cuidado que pongo en cada pieza."
			respuesta_planes = "Tengo trabajo pendiente con las herramientas y las piezas. Después quiero revisar mis propios proyectos."
			respuesta_aficiones = "Me gusta reparar cosas por gusto, aunque intento que mis días libres no se conviertan en otra jornada de trabajo."
		"darven":
			respuesta_estado = "Estoy bien, gracias. Ha sido un día tranquilo, y espero que siga así."
			respuesta_consejo = "No tomes una decisión con información incompleta. Comprueba lo importante y piensa quién podría verse afectado."
			respuesta_cumplido = "Gracias. Cumplir con mi deber es lo esperado, aunque escuchar eso hace que la guardia pese menos."
			respuesta_planes = "Hoy seguiré atento a la seguridad de Torres. Cuando acabe mi turno, revisaré los alrededores."
			respuesta_aficiones = "Disfruto los paseos tranquilos. Incluso fuera de servicio me cuesta dejar de observar los caminos."
		"saira":
			respuesta_estado = "Bastante bien. Hay días agotadores, pero siempre aparece una conversación o una noticia que los vuelve interesantes."
			respuesta_consejo = "Pregunta, compara y escucha más de una versión. La primera historia rara vez cuenta todo."
			respuesta_cumplido = "¡Qué amable! En el comercio una escucha muchas opiniones; no todas son tan agradables como la tuya."
			respuesta_planes = "Tengo que atender el comercio y revisar algunas cuentas. También quiero enterarme de las novedades."
			respuesta_aficiones = "Me gusta recorrer los puestos y descubrir mercancías curiosas sin tener que pensar en los precios."
		"narel":
			respuesta_estado = "Me encuentro bien. He tenido bastante en qué pensar, aunque todavía estoy intentando ordenar algunas ideas."
			respuesta_consejo = "Separa los hechos de tus interpretaciones. Después podrás decidir qué pregunta merece investigarse."
			respuesta_cumplido = "Gracias. A veces me concentro tanto en investigar que olvido que alguien puede valorar el esfuerzo."
			respuesta_planes = "Quiero avanzar con mis observaciones y consultar algunos documentos. Quizá encuentre algo interesante."
			respuesta_aficiones = "Leo por placer, aunque a veces termino investigando algo sin darme cuenta."
	var opciones_generales: Array[Dictionary] = [
		{"clave": "planes_hoy", "texto": "Preguntar por sus planes de hoy", "jugador": "¿Qué planes tienes para hoy?", "respuesta": respuesta_planes, "evento": "interesarse", "importancia": 1.0},
		{"clave": "aficiones", "texto": "Preguntar por sus aficiones", "jugador": "¿Qué te gusta hacer cuando tienes tiempo libre?", "respuesta": respuesta_aficiones, "evento": "interesarse", "importancia": 1.0},
		{"clave": "estado_animo", "texto": "Preguntar cómo se siente", "jugador": "¿Cómo te has sentido últimamente?", "respuesta": respuesta_estado, "evento": "interesarse", "importancia": 2.0},
		{"clave": "consejo_personal", "texto": "Pedir un consejo", "jugador": "¿Qué consejo me darías?", "respuesta": respuesta_consejo, "evento": "compartir_conocimiento", "importancia": 1.0},
		{"clave": "cumplido_personal", "texto": "Dar un cumplido", "jugador": "Quería decirte que valoro lo que haces. Se nota el esfuerzo que pones.", "respuesta": respuesta_cumplido, "evento": "apoyar", "importancia": 1.0}
	]
	for general in opciones_generales:
		var ya_existe := false
		for candidata in candidatas:
			if str(candidata.get("clave", "")) == str(general.get("clave", "")):
				ya_existe = true
				break
		if not ya_existe:
			candidatas.append(general)

	while elegidas.size() < 3 and not candidatas.is_empty():
		var mejor_indice := -1
		var mejor_puntuacion := -INF
		for i in range(candidatas.size()):
			var opcion: Dictionary = candidatas[i]
			var clave := str(opcion.get("clave", "")).strip_edges()
			if clave.is_empty() or usadas.has(clave):
				continue
			var texto := (clave + " " + str(opcion.get("texto", "")) + " " + str(opcion.get("jugador", "")) + " " + str(opcion.get("respuesta", ""))).to_lower()
			var puntuacion := float(opcion.get("importancia", 1.0)) * 1.5
			if not actividad.is_empty():
				for palabra in actividad.split(" ", false):
					if palabra.length() >= 4 and texto.contains(palabra):
						puntuacion += 5.0
			if (confianza >= 20.0 or amistad >= 25.0 or afecto >= 15.0) and (texto.contains("preocup") or texto.contains("siente") or texto.contains("personal") or texto.contains("proyecto")):
				puntuacion += 2.0
			if respeto >= 20.0 and (texto.contains("consejo") or texto.contains("trabajo") or texto.contains("conocimiento")):
				puntuacion += 1.5
			if clave == "estado_animo" and confianza < 10.0:
				puntuacion -= 1.0
			if clave == "cumplido_personal" and (amistad >= 15.0 or afecto >= 10.0):
				puntuacion += 1.5
			if relationship_system != null and is_instance_valid(_fuente):
				puntuacion -= float(_contar_veces_tema(relationship_system.obtener_recuerdos(_fuente.get_personaje_game_id()), clave)) * 2.0
			var dia_rotacion := int(Time.get_unix_time_from_system() / 86400.0)
			if relationship_system != null:
				var tiempo_variant: Variant = relationship_system.obtener_contexto_temporal()
				if tiempo_variant is Dictionary and bool((tiempo_variant as Dictionary).get("calendario_cargado", false)):
					dia_rotacion = int((tiempo_variant as Dictionary).get("anio", 0)) * 1000 + int((tiempo_variant as Dictionary).get("dia", 1))
			puntuacion += float(posmod(hash(clave + str(dia_rotacion)), 100)) / 20.0
			if puntuacion > mejor_puntuacion:
				mejor_puntuacion = puntuacion
				mejor_indice = i
		if mejor_indice < 0:
			break
		var seleccionada: Dictionary = candidatas[mejor_indice]
		elegidas.append(seleccionada)
		usadas.append(str(seleccionada.get("clave", "")))

	elegidas.append({
		"clave": "despedirse",
		"texto": "Despedirse",
		"jugador": "Ha sido bueno hablar contigo. Nos vemos.",
		"respuesta": _obtener_reaccion_despedida_rutina(),
		"despedida": true,
		"importancia": 1.0
	})
	return elegidas



## Los temas bloqueados por confianza, amistad o conversaciones previas
## representan avances personales y deben poder reaparecer como recuerdos.
func _obtener_importancia_tema(tema: Dictionary) -> float:
	if tema.has("importancia"):
		return clampf(float(tema.get("importancia", 1.0)), 1.0, 5.0)
	var requisito_social_variant: Variant = tema.get("requisito_social", {})
	if requisito_social_variant is Dictionary and not (requisito_social_variant as Dictionary).is_empty():
		return 3.0
	if not str(tema.get("requiere_tema", "")).strip_edges().is_empty():
		return 3.0
	return 1.0


func _cumple_requisitos_tema_conversacion(tema: Dictionary, relacion: Dictionary, recuerdos: Array) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		if tema.has(eje + "_min") and float(relacion.get(eje, 0.0)) < float(tema.get(eje + "_min", 0.0)):
			return false
		if tema.has(eje + "_max") and float(relacion.get(eje, 0.0)) > float(tema.get(eje + "_max", 0.0)):
			return false
	# Mara no recibe preguntas sobre su pasado antes de que exista confianza.
	var clave_tema := str(tema.get("clave", "")).strip_edges().to_lower()
	if _nombre_social_actual() == "mara" and (clave_tema.contains("pasado") or clave_tema.contains("historia_personal")) and float(relacion.get("confianza", 0.0)) < 35.0:
		return false
	# Ivo no convierte su cansancio en tema público; primero debe existir confianza.
	if _nombre_social_actual() == "ivo" and (clave_tema == "descanso" or clave_tema.contains("fatiga") or clave_tema.contains("cansancio") or clave_tema.contains("salud")) and float(relacion.get("confianza", 0.0)) < 25.0:
		return false
	var limite_variant: Variant = tema.get("limite_personal", {})
	if limite_variant is Dictionary:
		var limite := limite_variant as Dictionary
		for eje in ["amistad", "confianza", "respeto", "afecto"]:
			if limite.has(eje + "_min") and float(relacion.get(eje, 0.0)) < float(limite.get(eje + "_min", 0.0)):
				return false
			if limite.has(eje + "_max") and float(relacion.get(eje, 0.0)) > float(limite.get(eje + "_max", 0.0)):
				return false
		var requiere_recuerdo := str(limite.get("requiere_tema", "")).strip_edges()
		if not requiere_recuerdo.is_empty() and not _recuerdos_contienen_tema(recuerdos, requiere_recuerdo):
			return false
	var requisito_social_variant: Variant = tema.get("requisito_social", {})
	if requisito_social_variant is Dictionary:
		var requisito_social := requisito_social_variant as Dictionary
		for eje in ["amistad", "confianza", "respeto", "afecto"]:
			var valor := float(relacion.get(eje, 0.0))
			if requisito_social.has(eje + "_min") and valor < float(requisito_social.get(eje + "_min", 0.0)):
				return false
			if requisito_social.has(eje + "_max") and valor > float(requisito_social.get(eje + "_max", 0.0)):
				return false
	var requiere_tema := str(tema.get("requiere_tema", "")).strip_edges()
	if not requiere_tema.is_empty() and not _recuerdos_contienen_tema(recuerdos, requiere_tema):
		return false
	return true


func _recuerdos_contienen_tema(recuerdos: Array, clave_tema: String) -> bool:
	return _contar_veces_tema(recuerdos, clave_tema) > 0


func _contar_veces_tema(recuerdos: Array, clave_tema: String) -> int:
	if clave_tema.is_empty():
		return 0
	var cantidad := 0
	for recuerdo_variant in recuerdos:
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := recuerdo_variant as Dictionary
		if (
			str(recuerdo.get("tipo", "")) == "tema_conversacion"
			and str(recuerdo.get("clave", "")).strip_edges() == clave_tema
		):
			cantidad += maxi(1, int(recuerdo.get("veces_conversado", 1)))
	return cantidad


## Las conversaciones repetidas pueden rotar entre varias respuestas.
## Se aceptan tanto respuestas_repetidas como una respuesta_repetida única
## para conservar compatibilidad con los temas ya guardados.
## Selecciona una respuesta según la relación actual y rota sus respuestas posteriores.
## Las variantes no alteran el desbloqueo del tema: sólo cambian la actitud con que
## el personaje responde una vez que el jugador ha llegado a esa conversación.
func _obtener_respuesta_tema(
	tema: Dictionary,
	clave_tema: String,
	recuerdos: Array,
	relacion: Dictionary = {}
) -> String:
	var veces_conversado := _contar_veces_tema(recuerdos, clave_tema)
	var respuesta_fuente: Dictionary = tema
	var variantes_variant: Variant = tema.get("variantes_actitud", [])
	var mejor_prioridad := -2147483648
	if variantes_variant is Array:
		for variante_variant in variantes_variant as Array:
			if not variante_variant is Dictionary:
				continue
			var variante := variante_variant as Dictionary
			var requisito_variant: Variant = variante.get("requisito_social", {})
			if not requisito_variant is Dictionary:
				continue
			var requisito := requisito_variant as Dictionary
			if requisito.is_empty() or not _cumple_requisito_social_contextual(requisito, relacion):
				continue
			var prioridad := int(variante.get("prioridad", 0))
			if prioridad > mejor_prioridad:
				mejor_prioridad = prioridad
				respuesta_fuente = variante

	var respuesta_inicial := str(
		respuesta_fuente.get("respuesta", tema.get("respuesta", ""))
	).strip_edges()
	if veces_conversado <= 0:
		return respuesta_inicial

	var repetidas_variant: Variant = respuesta_fuente.get(
		"respuestas_repetidas",
		respuesta_fuente.get(
			"respuesta_repetida",
			tema.get("respuestas_repetidas", tema.get("respuesta_repetida", []))
		)
	)
	if repetidas_variant is Array:
		var opciones_validas: Array[String] = []
		for respuesta_variant in repetidas_variant as Array:
			var texto := str(respuesta_variant).strip_edges()
			if not texto.is_empty():
				opciones_validas.append(texto)
		if not opciones_validas.is_empty():
			var indice := posmod(veces_conversado - 1, opciones_validas.size())
			return opciones_validas[indice]

	var repetida := str(repetidas_variant).strip_edges()
	return repetida if not repetida.is_empty() else respuesta_inicial


func _recuperar_menu_social_o_cerrar() -> void:
	_menu_social_actual = ""
	if _selector_conversacion != null and is_instance_valid(_selector_conversacion):
		_selector_conversacion.visible = false
	if _dialogue_content_row != null and is_instance_valid(_dialogue_content_row):
		_dialogue_content_row.visible = true
	if _abierto and _usa_menu_social and is_instance_valid(_fuente):
		_respuestas = _crear_menu_principal_social()
		_limpiar_botones_respuesta()
		_actualizar_boton_accion()
		return
	_mostrar_cierre_dialogo()
	_actualizar_boton_accion()


func _seleccionar_tema_conversacion(opcion: Dictionary) -> void:
	if not _abierto:
		return
	if not is_instance_valid(_fuente):
		_mostrar_cierre_dialogo()
		_actualizar_boton_accion()
		return
	var jugador := str(opcion.get("jugador", "")).strip_edges()
	var respuesta_base := str(opcion.get("respuesta", "")).strip_edges()
	if jugador.is_empty() or respuesta_base.is_empty():
		_recuperar_menu_social_o_cerrar()
		return
	var respuesta := _resolver_respuesta_npc(opcion, respuesta_base)
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	var clave_tema := str(opcion.get("clave", "")).strip_edges()
	if str(_fuente.get_meta("habitante_local_clave", "")) == "mara" and not bool(opcion.get("despedida", false)) and not clave_tema.is_empty():
		var temas_variant: Variant = GameState.world_state.flags.get("mara_temas_confianza", {})
		var temas_confianza: Dictionary = temas_variant.duplicate(true) if temas_variant is Dictionary else {}
		if not temas_confianza.has(clave_tema):
			temas_confianza[clave_tema] = true
			var confianza_mara := int(GameState.world_state.flags.get("confianza_mara", _fuente.get_meta("confianza_local", 0)))
			confianza_mara = mini(confianza_mara + 1, 5)
			GameState.world_state.flags["mara_temas_confianza"] = temas_confianza
			GameState.world_state.flags["confianza_mara"] = confianza_mara
			_fuente.set_meta("confianza_local", confianza_mara)
			if GameState.has_method("guardar_partida"):
				GameState.call_deferred("guardar_partida")

	var evento := str(opcion.get("evento", "interesarse")).strip_edges()
	var es_despedida := bool(opcion.get("despedida", false))
	if relationship_system != null and not personaje_id.is_empty():
		if not clave_tema.is_empty() and not es_despedida:
			relationship_system.registrar_recuerdo(personaje_id, {
				"tipo": "tema_conversacion",
				"clave": clave_tema,
				"titulo": str(opcion.get("texto", "")),
				"frase_jugador": jugador,
				"respuesta_npc": respuesta,
				"importancia": float(opcion.get("importancia", 1.0)),
				"momento": Time.get_datetime_string_from_system(true)
			})
		if not evento.is_empty():
			var contexto := {"origen": "menu_social", "tema": str(opcion.get("texto", "")), "clave_tema": clave_tema, "respuesta_jugador": jugador}
			relationship_system.registrar_evento_social(personaje_id, evento, _crear_id_evento_respuesta(personaje_id, evento, clave_tema), contexto)
	_menu_social_actual = ""
	if _selector_conversacion != null:
		_selector_conversacion.visible = false
	if _dialogue_content_row != null:
		_dialogue_content_row.visible = true
	_acciones.clear()
	var acciones_tema_variant: Variant = opcion.get("acciones", [])
	if acciones_tema_variant is Array:
		for accion_tema_variant in acciones_tema_variant as Array:
			if accion_tema_variant is Dictionary:
				_acciones.append((accion_tema_variant as Dictionary).duplicate(true))
	_establecer_menu_principal_social(
		_usa_menu_social and not es_despedida and _acciones.is_empty()
	)
	_limpiar_botones_respuesta()
	_lineas = [{"hablante": _fuente.get_nombre_visual(), "texto": respuesta}]
	_indice_linea = 0
	_mostrar_linea_actual()
	_actualizar_boton_accion()


## Todas las respuestas que pronuncia un NPC pasan por la misma resolución:
## variantes sociales/personales y, al final, su perfil de voz propio.
func _resolver_respuesta_npc(opcion: Dictionary, texto_base: String) -> String:
	var npc_hablante: Creature = _fuente if is_instance_valid(_fuente) else null
	var texto := _resolver_texto_por_personalidad(
		texto_base,
		opcion.get("respuesta_variantes_personalidad", {}),
		opcion.get("respuesta_variantes_relacion", {}),
		npc_hablante
	)
	var nombre := npc_hablante.get_nombre_visual() if is_instance_valid(npc_hablante) else ""
	return NPC_VOICE_PROFILE.adaptar(texto, nombre)


func _respuesta_es_utilizable(opcion: Dictionary) -> bool:
	var tipo_menu := str(opcion.get("tipo_menu", "")).strip_edges()
	if tipo_menu in ["preguntar", "hablar", "cumplido", "despedirse"]:
		return not str(opcion.get("texto", "")).strip_edges().is_empty()
	var texto_jugador := str(opcion.get("jugador", opcion.get("texto_jugador", opcion.get("texto", "")))).strip_edges()
	var texto_npc := str(opcion.get("respuesta", opcion.get("reaccion", ""))).strip_edges()
	return not texto_jugador.is_empty() and not texto_npc.is_empty()


func _crear_botones_respuesta() -> void:
	if _respuestas_container == null or not is_instance_valid(_respuestas_container):
		return
	for indice in range(_respuestas.size()):
		var opcion: Dictionary = _respuestas[indice]
		if not _respuesta_es_utilizable(opcion):
			continue
		var boton := Button.new()
		boton.text = str(opcion.get("texto", "Responder"))
		# Las respuestas deben seguir siendo cómodas al tacto, incluso
		# cuando el diálogo se muestra en modo compacto.
		boton.custom_minimum_size = Vector2(0, 42 if _dialogue_compacto else 36)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.add_theme_font_size_override("font_size", 11)
		var bloqueado := bool(opcion.get("bloqueado", false))
		boton.disabled = bloqueado
		if bloqueado:
			boton.tooltip_text = "Desbloquea al menos un hito personal para poder preguntar."
		boton.pressed.connect(_seleccionar_respuesta.bind(indice))
		_respuestas_container.add_child(boton)
	PIXEL_UI_THEME.apply(_respuestas_container)


func _limpiar_botones_respuesta() -> void:
	if _respuestas_container == null or not is_instance_valid(_respuestas_container):
		_respuestas_container = null
		return
	for hijo in _respuestas_container.get_children():
		_respuestas_container.remove_child(hijo)
		hijo.queue_free()
	_respuestas_container.visible = false


func _seleccionar_respuesta(indice: int) -> void:
	if not _abierto:
		return
	if not is_instance_valid(_fuente):
		_mostrar_cierre_dialogo()
		_actualizar_boton_accion()
		return
	if indice < 0 or indice >= _respuestas.size():
		return
	var opcion: Dictionary = _respuestas[indice]
	# Protección adicional: una opción bloqueada no puede ejecutarse aunque
	# se invoque el callback desde otro punto de la interfaz.
	if bool(opcion.get("bloqueado", false)):
		return
	if not _respuesta_es_utilizable(opcion):
		_respuestas.remove_at(indice)
		_limpiar_botones_respuesta()
		if _respuestas.is_empty():
			_recuperar_menu_social_o_cerrar()
		else:
			_actualizar_boton_accion()
		return
	var invitacion_variant: Variant = opcion.get("invitacion", {})
	if invitacion_variant is Dictionary and not (invitacion_variant as Dictionary).is_empty():
		var invitacion := (invitacion_variant as Dictionary).duplicate(true)
		var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
		var invitaciones: Dictionary = invitaciones_variant.duplicate(true) if invitaciones_variant is Dictionary else {}
		var personaje_invitado := str(invitacion.get("personaje_id", "")).strip_edges()
		if not personaje_invitado.is_empty():
			invitaciones[personaje_invitado] = invitacion
			GameState.world_state.flags["invitaciones_npc"] = invitaciones
			if GameState.has_method("guardar_partida"):
				GameState.call_deferred("guardar_partida")
			Events.notification_pushed.emit("Aceptaste la invitación de " + str(invitacion.get("nombre", "tu amistad")) + ". Quedaron para mañana en la plaza.")
	var tipo_menu := str(opcion.get("tipo_menu", "")).strip_edges()
	if tipo_menu == "preguntar" or tipo_menu == "hablar":
		_abrir_submenu_social(tipo_menu)
		return
	if tipo_menu == "cumplido":
		_seleccionar_tema_conversacion(_crear_opcion_cumplido_social())
		return
	if tipo_menu == "despedirse":
		_seleccionar_tema_conversacion(_crear_opcion_despedida_social())
		return
	var texto_jugador := str(opcion.get("jugador", opcion.get("texto_jugador", opcion.get("texto", "")))).strip_edges()
	var texto_npc_base := str(opcion.get("respuesta", opcion.get("reaccion", ""))).strip_edges()
	var texto_npc := _resolver_respuesta_npc(opcion, texto_npc_base)
	if texto_jugador.is_empty() or texto_npc.is_empty():
		_respuestas.remove_at(indice)
		_limpiar_botones_respuesta()
		if _respuestas.is_empty():
			_recuperar_menu_social_o_cerrar()
		else:
			_actualizar_boton_accion()
		return

	var personaje_id := _fuente.get_personaje_game_id().strip_edges() if is_instance_valid(_fuente) else ""
	var evento := str(opcion.get("evento", "")).strip_edges().to_lower()
	var clave_opcion := str(opcion.get("clave", texto_jugador)).strip_edges()
	if not personaje_id.is_empty() and relationship_system != null:
		if not evento.is_empty():
			var contexto := {
				"origen": "respuesta_dialogo",
				"clave_dialogo": str(_lineas[0].get("texto", "")) if not _lineas.is_empty() else "",
				"respuesta_jugador": texto_jugador,
				"clave_opcion": clave_opcion
			}
			var evento_id := _crear_id_evento_respuesta(personaje_id, evento, clave_opcion)
			relationship_system.registrar_evento_social(personaje_id, evento, evento_id, contexto)
		if not clave_opcion.is_empty() and not bool(opcion.get("despedida", false)):
			relationship_system.registrar_recuerdo(personaje_id, {
				"tipo": "tema_conversacion",
				"clave": clave_opcion,
				"titulo": str(opcion.get("texto", "")),
				"frase_jugador": texto_jugador,
				"respuesta_npc": texto_npc,
				"importancia": float(opcion.get("importancia", 1.0)),
				"momento": Time.get_datetime_string_from_system(true)
			})

	var es_despedida := bool(opcion.get("despedida", false))
	_establecer_menu_principal_social(_usa_menu_social and not es_despedida and is_instance_valid(_fuente))
	_limpiar_botones_respuesta()
	# La elección del jugador ya queda registrada en el sistema social.
	# Sólo mostramos la reacción del NPC para evitar repetir literalmente
	# la opción seleccionada como otra línea de diálogo.
	_lineas.append({
		"hablante": _fuente.get_nombre_visual() if is_instance_valid(_fuente) else "",
		"texto": texto_npc
	})
	_indice_linea = _lineas.size() - 1
	_mostrar_linea_actual()
	_actualizar_boton_accion()


func _crear_id_evento_respuesta(
	personaje_id: String,
	evento: String,
	identificador_opcion: String = ""
) -> String:
	var dia_clave := Time.get_date_string_from_system()
	if relationship_system != null and relationship_system.has_method("obtener_contexto_temporal"):
		var contexto_temporal_variant: Variant = relationship_system.call("obtener_contexto_temporal")
		if contexto_temporal_variant is Dictionary:
			var contexto_temporal := contexto_temporal_variant as Dictionary
			if bool(contexto_temporal.get("calendario_cargado", false)):
				dia_clave = "mundo:%d:%d" % [
					int(contexto_temporal.get("anio", 0)),
					int(contexto_temporal.get("dia", 1))
				]
	var sufijo_opcion := ""
	if not identificador_opcion.strip_edges().is_empty():
		sufijo_opcion = ":%s" % str(hash(identificador_opcion.strip_edges()))
	return "%s:dialogo:%s:%s%s" % [personaje_id, evento, dia_clave, sufijo_opcion]


func _obtener_mensaje_reaccion_social(evento: String, nombre: String) -> String:
	var mensajes := {
		"ayudar": "Agradece tu ayuda.",
		"apoyar": "Valora que lo hayas apoyado.",
		"promesa_cumplida": "Recuerda que cumpliste tu promesa.",
		"promesa_rota": "No olvidará que rompiste tu promesa.",
		"decir_verdad": "Valora tu sinceridad.",
		"mentir": "Tu mentira ha afectado su confianza.",
		"demostrar_habilidad": "Ha tomado nota de tu habilidad.",
		"compartir_conocimiento": "Aprecia lo que compartiste.",
		"faltar_respeto": "Se ha sentido ofendido.",
		"traicionar": "La traición ha dañado vuestra relación."
	}
	return nombre + ": " + str(mensajes.get(evento, "Recordará lo ocurrido."))


func _normalizar_lineas(datos: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []

	var lineas_variant: Variant = datos.get(
		"lineas",
		datos.get("lines", [])
	)

	if not lineas_variant is Array:
		var texto := str(
			datos.get(
				"texto",
				datos.get("text", "")
			)
		).strip_edges()

		if not texto.is_empty():
			resultado.append({
				"texto": texto,
				"hablante": str(
					datos.get(
						"hablante",
						datos.get("speaker", "")
					)
				)
			})

		return resultado

	for linea_variant in lineas_variant as Array:
		if linea_variant is String:
			var texto_linea := str(linea_variant).strip_edges()
			if not texto_linea.is_empty():
				resultado.append({
					"texto": texto_linea,
					"hablante": ""
				})
			continue

		if not linea_variant is Dictionary:
			continue

		var linea := (linea_variant as Dictionary).duplicate(true)
		var texto := str(
			linea.get(
				"texto",
				linea.get("text", "")
			)
		).strip_edges()

		if texto.is_empty():
			continue

		var condiciones_linea_variant: Variant = linea.get("_condiciones", [])
		if (
			condiciones_linea_variant is Array
			and not (condiciones_linea_variant as Array).is_empty()
			and not _evaluar_lista_condiciones_dialogo(
				condiciones_linea_variant as Array,
				str(linea.get("_operador_logico", "AND"))
			)
		):
			continue

		# Conservar metadatos narrativos (variantes de personalidad/relación,
		# condiciones y presentación) para que el motor pueda resolverlos al mostrar.
		linea["texto"] = texto
		linea["hablante"] = str(
			linea.get(
				"hablante",
				linea.get("speaker", "")
			)
		).strip_edges()
		resultado.append(linea)

	return resultado



func _es_horario_mercado() -> bool:
	var atmosfera := get_tree().root.find_child("WorldAtmosphere", true, false)
	if not is_instance_valid(atmosfera) or not atmosfera.has_method("obtener_tiempo"):
		return false
	var tiempo: Dictionary = atmosfera.call("obtener_tiempo")
	if not bool(tiempo.get("calendario_cargado", false)):
		return false
	var dia := int(tiempo.get("dia", 1))
	var hora := float(tiempo.get("hora_del_dia", 0.0))
	var minutos := int(floor(hora * 60.0))
	return posmod(dia - 1, 5) == 4 and minutos >= 540 and minutos < 1020


func _puede_abrir_tienda_con_npc() -> bool:
	if _es_horario_mercado():
		return true
	if not is_instance_valid(_fuente):
		return false
	return not GARLIA_SHOP_UI_SCRIPT.tienda_para_npc(_fuente).is_empty()


func _abrir_tienda_mercado() -> void:
	if not _abierto or _dialogo_en_transito or not _puede_abrir_tienda_con_npc() or not is_instance_valid(_fuente):
		return
	if not is_instance_valid(_inventario):
		return
	var encontrados := get_tree().root.find_children("*", "GarliaWorldItems", true, false)
	var world_items: GarliaWorldItems = null
	for nodo in encontrados:
		if nodo is GarliaWorldItems:
			world_items = nodo as GarliaWorldItems
			break
	if world_items == null or world_items.obtener_catalogo().is_empty():
		Events.notification_pushed.emit("El catálogo de mercancías todavía no está disponible.")
		return
	_cerrar_selector_items()
	_cerrar_selector_conversacion()
	if is_instance_valid(_tienda_mercado):
		_tienda_mercado.queue_free()
	_tienda_mercado = NPC_MARKET_SHOP_SCRIPT.new() as PanelContainer
	if _tienda_mercado == null:
		return
	_tienda_mercado.name = "NPCMarketShop"
	_tienda_mercado.z_index = 40
	_tienda_mercado.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tienda_edificio := GARLIA_SHOP_UI_SCRIPT.tienda_para_npc(_fuente)
	_tienda_mercado.configurar(_fuente, _inventario, world_items, tienda_edificio)
	_tienda_mercado.solicitar_cierre.connect(_cerrar_tienda_mercado)
	dialogue_panel.add_child(_tienda_mercado)
	_aplicar_superficie_button(_tienda_mercado)
	if _dialogue_content_row != null:
		_dialogue_content_row.visible = false


func _cerrar_tienda_mercado() -> void:
	if is_instance_valid(_tienda_mercado):
		_tienda_mercado.queue_free()
	_tienda_mercado = null
	if _abierto and is_instance_valid(_dialogue_content_row):
		_dialogue_content_row.visible = true


func _crear_icono_interaccion(tipo: String) -> Texture2D:
	var svg := ""
	if tipo == "regalo":
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#FFF3D6" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="M7 21h34v21H7zM4 14h40v8H4zM24 14v28"/><path d="M24 14c-2-11-16-11-16-4 0 6 8 6 16 4Zm0 0c2-11 16-11 16-4 0 6-8 6-16 4Z"/></g></svg>"""
	elif tipo == "dialogo":
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="28" height="28" viewBox="0 0 48 48"><g fill="none" stroke="#FFF3D6" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="M7 9h34v25H22l-10 8v-8H7z"/><path d="M15 18h18M15 25h12"/></g></svg>"""
	else:
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="28" height="28" viewBox="0 0 48 48"><g fill="none" stroke="#FFF3D6" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M17 17a7.5 7.5 0 1 1 12.8 5.3c-3.2 3.1-5.8 4-5.8 9.2"/><path d="M24 39h.02"/></g></svg>"""
	var imagen := Image.new()
	var error_svg := imagen.load_svg_from_string(svg)
	if error_svg != OK or imagen.is_empty():
		return null
	imagen.resize(28, 28, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(imagen)


func _abrir_selector_items(modo: String) -> void:
	if not _abierto or _selector_items == null or _inventario == null:
		if _inventario == null:
			Events.notification_pushed.emit("No se pudo acceder al inventario.")
		return
	if not is_instance_valid(_fuente):
		return
	_modo_selector_items = modo
	_selector_items_titulo.text = "Regalar un objeto" if modo == "regalo" else "¿Qué objeto quieres consultar?"
	for hijo in _selector_items_grid.get_children():
		_selector_items_grid.remove_child(hijo)
		hijo.queue_free()

	var items: Array[Dictionary] = _inventario.runtime.state.items
	var cantidad_items := 0
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	for indice in range(items.size()):
		var objeto: Dictionary = items[indice]
		if objeto.is_empty():
			continue
		cantidad_items += 1
		var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		var nombre := str(objeto.get("nombre", "Objeto")).strip_edges()
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(138, 48)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.icon = ItemIconResolver.obtener_icono(objeto)
		boton.text = nombre + "  x" + str(maxi(1, int(objeto.get("cantidad", 1))))
		boton.tooltip_text = ""
		if modo == "regalo":
			boton.set_meta("indice_inventario", indice)
		boton.pressed.connect(_seleccionar_item_interaccion.bind(indice, item_id, modo))
		_selector_items_grid.add_child(boton)

	if cantidad_items == 0:
		var vacio := Label.new()
		vacio.text = "No tienes objetos disponibles."
		vacio.custom_minimum_size = Vector2(420, 44)
		_selector_items_grid.add_child(vacio)
	PIXEL_UI_THEME.apply(_selector_items)
	# El brillo se aplica después del tema para conservar el borde dorado.
	if modo == "pregunta":
		for indice in range(items.size()):
			var objeto: Dictionary = items[indice]
			if objeto.is_empty():
				continue
			var item_id_brillo := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
			if not _npc_ya_consulto_item(personaje_id, item_id_brillo):
				continue
			var boton_conocido := _buscar_boton_item(indice)
			if boton_conocido != null:
				var brillo := StyleBoxFlat.new()
				brillo.bg_color = Color("#4B3924")
				brillo.border_color = Color("#F2D18A")
				brillo.set_border_width_all(2)
				brillo.shadow_color = Color(0.95, 0.72, 0.30, 0.72)
				brillo.shadow_size = 7
				brillo.corner_radius_top_left = 4
				brillo.corner_radius_top_right = 4
				brillo.corner_radius_bottom_left = 4
				brillo.corner_radius_bottom_right = 4
				boton_conocido.add_theme_stylebox_override("normal", brillo)
				boton_conocido.add_theme_stylebox_override("hover", brillo)
				boton_conocido.add_theme_stylebox_override("pressed", brillo)
	_selector_items.visible = true


func _buscar_boton_item(indice_inventario: int) -> Button:
	for boton_variant in _selector_items_grid.get_children():
		if not boton_variant is Button:
			continue
		var boton := boton_variant as Button
		if boton.has_meta("indice_inventario") and int(boton.get_meta("indice_inventario")) == indice_inventario:
			return boton
	return null


func _cerrar_selector_items() -> void:
	if _selector_items != null:
		_selector_items.visible = false
	_modo_selector_items = ""


func _seleccionar_item_interaccion(indice: int, item_id_esperado: String, modo: String) -> void:
	if not _abierto or _inventario == null or not is_instance_valid(_fuente):
		return
	var objeto := _inventario.obtener_item(indice)
	if objeto.is_empty():
		_cerrar_selector_items()
		return
	var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
	if item_id != item_id_esperado:
		_cerrar_selector_items()
		Events.notification_pushed.emit("El inventario cambió. Vuelve a seleccionar el objeto.")
		return
	var personaje_id := _fuente.get_personaje_game_id().strip_edges()
	var nombre_item := str(objeto.get("nombre", "objeto")).strip_edges()
	var respuesta_npc := ""

	if modo == "regalo":
		if relationship_system == null or relationship_system.obtener_relacion(personaje_id).is_empty():
			Events.notification_pushed.emit("No se pudo registrar el regalo.")
			return
		if not _inventario.quitar_cantidad_desde_ui(indice, 1):
			Events.notification_pushed.emit("No se pudo retirar el objeto del inventario.")
			return
		var relacion_resultado: Dictionary = relationship_system.registrar_regalo(personaje_id, item_id, nombre_item)
		if relacion_resultado.is_empty():
			_inventario.agregar_objeto_desde_ui(objeto)
			Events.notification_pushed.emit("No se pudo registrar el regalo; el objeto volvió a tu inventario.")
			return
		var datos_regalo := relationship_system.evaluar_regalo(personaje_id, item_id)
		respuesta_npc = _crear_reaccion_regalo(nombre_item, datos_regalo, _fuente.get_nombre_visual())
	else:
		respuesta_npc = _crear_respuesta_pregunta_item(objeto, personaje_id, item_id)
		_registrar_consulta_investigacion(personaje_id, item_id, nombre_item, respuesta_npc)

	_cerrar_selector_items()
	var texto_jugador := "Quiero darte esto: " + nombre_item + "." if modo == "regalo" else "¿Qué puedes contarme sobre " + nombre_item + "?"
	_mostrar_intercambio_item(texto_jugador, respuesta_npc)
	if modo == "regalo":
		Events.notification_pushed.emit(_fuente.get_nombre() + " recibió " + nombre_item + ".")


func _obtener_etiqueta_preferencia_regalo(personaje_id: String, item_id: String) -> String:
	if relationship_system == null or not relationship_system.conoce_item(personaje_id, item_id):
		return "Todavía no sabe qué piensa de este objeto"
	var reaccion := str(relationship_system.evaluar_regalo(personaje_id, item_id).get("reaccion", "neutral")).strip_edges().to_lower()
	match reaccion:
		"encanta":
			return "Le encanta"
		"gusta":
			return "Le gusta"
		"no_gusta":
			return "No le gusta"
		"detesta":
			return "Lo detesta"
		_:
			return "Le resulta indiferente"


func _crear_reaccion_regalo(nombre_item: String, datos_regalo: Dictionary, personaje_nombre: String = "") -> String:
	var reaccion := str(datos_regalo.get("reaccion", "neutral")).strip_edges().to_lower()
	var respuestas_por_personaje := {
		"elian": {
			"encanta": "¡Muchas gracias! {item} me viene perfecto. Me gusta poder guardar un detalle así para disfrutarlo con calma.",
			"gusta": "Gracias por {item}. Es un detalle sencillo, pero de esos que alegran el día.",
			"neutral": "Gracias por pensar en mí. No es algo que suela buscar, pero aprecio el gesto.",
			"no_gusta": "Gracias por el detalle. No es algo que necesite, aunque valoro que te hayas acordado de mí.",
			"detesta": "Prefiero ser sincero: {item} no es algo que me agrade. Aun así, gracias por la intención."
		},
		"bruna": {
			"encanta": "Esto sí que me sirve. Gracias por {item}; voy a encontrarle un buen uso.",
			"gusta": "Gracias por {item}. Es útil y eso ya es bastante más de lo que puedo decir de muchos regalos.",
			"neutral": "Gracias. No es algo que hubiera elegido, pero no voy a despreciar el gesto.",
			"no_gusta": "No es de mi gusto, pero entiendo la intención. Gracias.",
			"detesta": "No voy a fingir que me gusta {item}. Aun así, agradezco que hayas pensado en mí."
		},
		"darven": {
			"encanta": "Gracias. {item} me será de mucha utilidad; aprecio que hayas pensado en algo práctico.",
			"gusta": "Gracias por {item}. Seguro que puedo darle un buen uso.",
			"neutral": "Te agradezco el detalle. No es algo que necesite ahora mismo, pero lo tendré en cuenta.",
			"no_gusta": "Gracias por la intención. No es algo que vaya a utilizar mucho, pero aprecio el gesto.",
			"detesta": "No es un objeto que me agrade, pero no quiero que confundas eso con despreciar tu intención."
		},
		"saira": {
			"encanta": "¡Qué buen hallazgo! {item} tiene justo esa clase de encanto que me gusta encontrar en los caminos.",
			"gusta": "¡Gracias! Me gusta {item}; seguro que terminaré contándote de dónde viene o qué me recuerda.",
			"neutral": "Gracias por el detalle. No es algo que hubiera buscado, pero siempre es interesante recibir algo inesperado.",
			"no_gusta": "No termina de convencerme, pero no voy a rechazarlo sin más. Gracias por acordarte de mí.",
			"detesta": "No es precisamente lo que me gusta encontrar en mis viajes. Aun así, agradezco el gesto."
		},
		"narel": {
			"encanta": "Interesante elección. Gracias por {item}; me gustaría observarlo con más detenimiento.",
			"gusta": "Gracias por {item}. Puede que encuentre algún detalle que merezca la pena estudiar.",
			"neutral": "Gracias. No tengo una opinión formada sobre este objeto, pero aprecio que lo compartas conmigo.",
			"no_gusta": "No es un objeto que me interese especialmente, aunque agradezco la consideración.",
			"detesta": "Debo admitir que {item} no me agrada. Eso no quita que valore tu intención."
		}
	}
	var personaje := personaje_nombre.strip_edges().to_lower()
	var respuestas: Dictionary = respuestas_por_personaje.get(personaje, {})
	var respuesta := str(respuestas.get(reaccion, "")).replace("{item}", nombre_item)
	if not respuesta.is_empty():
		return respuesta
	if reaccion == "encanta":
		return "¡Muchas gracias! " + nombre_item + " es uno de mis objetos favoritos. Me alegra que pensaras en mí."
	if reaccion == "gusta":
		return "Gracias por " + nombre_item + ". Es un detalle que aprecio."
	if reaccion == "no_gusta":
		return "Gracias por el gesto, aunque " + nombre_item + " no es algo que suela apreciar."
	if reaccion == "detesta":
		return "No debiste traerme " + nombre_item + ". No es algo que me agrade."
	return "Gracias por el regalo. Recordaré que pensaste en mí."


func _crear_respuesta_pregunta_item(objeto: Dictionary, personaje_id: String, item_id: String) -> String:
	var nombre_item := str(objeto.get("nombre", "ese objeto")).strip_edges()
	var consultas := _obtener_consultas_investigacion()
	var por_personaje_variant: Variant = consultas.get(personaje_id, {})
	if por_personaje_variant is Dictionary:
		var consulta_previa: Variant = (por_personaje_variant as Dictionary).get(item_id, {})
		if consulta_previa is Dictionary:
			var respuesta_previa := str((consulta_previa as Dictionary).get("respuesta", "")).strip_edges()
			if not respuesta_previa.is_empty():
				return "Ya habíamos hablado de " + nombre_item + ". " + respuesta_previa

	var claves := _obtener_claves_conocimiento_item(objeto)
	var es_arma := _contiene_clave_conocimiento(claves, ["arma", "armas", "combate", "espada", "arco", "hacha", "lanza", "herramienta", "herramientas", "armadura", "equipo"])
	var es_material := _contiene_clave_conocimiento(claves, ["material", "materiales", "mineral", "minerales", "metal", "metales", "recurso", "recursos", "planta", "plantas", "alimento", "bebida", "sustancia", "ingrediente", "componente"])
	var es_oris := _contiene_clave_conocimiento(claves, ["oris", "eterium", "ium", "fenomeno", "fenomenos", "poder", "poderes", "don", "emision", "recepcion"])
	var es_documento := _contiene_clave_conocimiento(claves, ["documento", "libro", "registro", "carta", "nota", "manuscrito", "archivo"])
	var es_artefacto := _contiene_clave_conocimiento(claves, ["artefacto", "reliquia", "antiguo", "ruina"])

	var nombre_npc := _nombre_social_actual()
	if nombre_npc.is_empty():
		nombre_npc = personaje_id.strip_edges().to_lower()
	var respuesta := "No tengo experiencia suficiente con " + nombre_item + " para decirte algo fiable. Quizá otra persona pueda reconocerlo."

	match nombre_npc:
		"saira":
			if es_material or _contiene_clave_conocimiento(claves, ["comercio", "mercancia", "producto", "consumible", "alimentos_bebidas"]):
				respuesta = "He visto mercancías de este tipo en los puestos y durante los viajes de los comerciantes. Puedo orientarte sobre su procedencia y dónde suele encontrarse, aunque no sabría explicar todas sus propiedades."
			elif es_arma:
				respuesta = "He visto herramientas y armas parecidas entre las mercancías que llegan al reino. Para revisar cómo está fabricada, Bruna seguramente podrá ayudarte mejor."
			else:
				respuesta = "No lo reconozco a primera vista. Si averiguo algo entre los comerciantes que pasan por aquí, te lo comentaré."
		"nima":
			if es_oris:
				respuesta = "Hay algo en ese objeto que merece observarse desde el estudio de los fenómenos Oris. Por ahora sólo puedo plantear una hipótesis; habría que probar cómo responde antes de sacar conclusiones."
			elif es_arma:
				respuesta = "Puedo examinar su estructura y buscar indicios de alguna aplicación de Oris, aunque no asumiría que la tiene. Si encontramos una reacción, podríamos estudiarla en el laboratorio."
			else:
				respuesta = "No parece relacionado con lo que estoy estudiando ahora. Aun así, podríamos observarlo y comprobar si presenta algún comportamiento fuera de lo común."
		"narel":
			if es_documento or es_artefacto or es_oris:
				respuesta = "Podría compararlo con referencias y observaciones anteriores. No tengo una identificación segura todavía, pero hay detalles que convendría contrastar antes de atribuirle un origen."
			elif es_arma or es_material:
				respuesta = "Puedo ayudarte a ordenar lo que se sabe de sus materiales y procedencia. Para evaluar su fabricación o funcionamiento, convendría consultar también a alguien especializado."
		"bruna":
			if es_arma or es_material:
				respuesta = "Puedo revisar cómo está hecho, qué materiales utiliza y qué señales de desgaste tiene. Si quieres saber si puede repararse o modificarse, tendría que examinarlo con más detalle."
			else:
				respuesta = "No es un objeto que trabaje habitualmente. Si tiene piezas, materiales o mecanismos que pueda revisar, quizá pueda orientarte."
		"darven":
			if es_arma:
				respuesta = "He visto equipo de este tipo durante mis rondas. Puedo comentarte su uso práctico y qué conviene revisar para mantenerlo en buen estado, aunque no conozco necesariamente su origen."
			else:
				respuesta = "No reconozco ese objeto por mi trabajo. Si lo encontraste fuera del reino, recuerda dónde estaba; la procedencia puede ser importante."
		"ivo":
			if _contiene_clave_conocimiento(claves, ["alimento", "bebida", "alimentos_bebidas"]):
				respuesta = "He probado cosas parecidas. Puedo contarte cómo me sentaron, aunque no soy precisamente un experto en sus ingredientes."
		"mara":
			respuesta = "No conozco bien ese objeto. Si me cuentas dónde lo encontraste, quizá pueda ayudarte a pensar quién tendría experiencia con algo así."

	return respuesta


func _obtener_claves_conocimiento_item(objeto: Dictionary) -> Array[String]:
	var claves: Array[String] = []
	for campo in ["nombre", "categoria_clave", "categoria_nombre", "tipo", "subcategoria", "familia", "origen", "grupo", "clase", "tipo_objeto"]:
		var valor := str(objeto.get(campo, "")).strip_edges()
		if not valor.is_empty():
			claves.append(_normalizar_clave_conocimiento(valor))

	var categoria: Variant = objeto.get("categoria", {})
	if categoria is Dictionary:
		var datos_categoria := categoria as Dictionary
		for campo in ["clave", "nombre", "tipo"]:
			var valor := str(datos_categoria.get(campo, "")).strip_edges()
			if not valor.is_empty():
				claves.append(_normalizar_clave_conocimiento(valor))
	elif categoria is String and not str(categoria).strip_edges().is_empty():
		claves.append(_normalizar_clave_conocimiento(str(categoria)))

	var propiedades: Variant = objeto.get("propiedades_game", {})
	if propiedades is Dictionary:
		var datos_propiedades := propiedades as Dictionary
		for campo in ["tipo", "familia", "origen", "afinidad", "categoria", "efecto", "poder"]:
			var valor := str(datos_propiedades.get(campo, "")).strip_edges()
			if not valor.is_empty():
				claves.append(_normalizar_clave_conocimiento(valor))
		for campo in ["tags", "etiquetas"]:
			var etiquetas: Variant = datos_propiedades.get(campo, [])
			if etiquetas is Array:
				for etiqueta in etiquetas:
					claves.append(_normalizar_clave_conocimiento(str(etiqueta)))
	var tags: Variant = objeto.get("tags", objeto.get("etiquetas", []))
	if tags is Array:
		for tag in tags:
			claves.append(_normalizar_clave_conocimiento(str(tag)))
	return claves


func _normalizar_clave_conocimiento(valor: String) -> String:
	return valor.strip_edges().to_lower().replace("á", "a").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ú", "u").replace("ñ", "n").replace(" ", "_").replace("-", "_")


func _contiene_clave_conocimiento(claves: Array[String], terminos: Array) -> bool:
	for clave in claves:
		for termino in terminos:
			if clave == termino or clave.contains(termino):
				return true
	return false


func _obtener_consultas_investigacion() -> Dictionary:
	if not GameState.has_method("obtener_conversaciones_npc"):
		return {}
	var progreso: Dictionary = GameState.call("obtener_conversaciones_npc")
	var consultas: Variant = progreso.get("consultas_investigacion", {})
	return (consultas as Dictionary).duplicate(true) if consultas is Dictionary else {}


func _npc_ya_consulto_item(personaje_id: String, item_id: String) -> bool:
	var consultas := _obtener_consultas_investigacion()
	var npc_variant: Variant = consultas.get(personaje_id, {})
	return npc_variant is Dictionary and (npc_variant as Dictionary).has(item_id)


func _registrar_consulta_investigacion(personaje_id: String, item_id: String, nombre_item: String, respuesta: String) -> void:
	if personaje_id.is_empty() or item_id.is_empty() or not GameState.has_method("obtener_conversaciones_npc") or not GameState.has_method("guardar_conversaciones_npc"):
		return
	var progreso: Dictionary = GameState.call("obtener_conversaciones_npc")
	var consultas_variant: Variant = progreso.get("consultas_investigacion", {})
	var consultas: Dictionary = (consultas_variant as Dictionary).duplicate(true) if consultas_variant is Dictionary else {}
	var npc_variant: Variant = consultas.get(personaje_id, {})
	var por_personaje: Dictionary = (npc_variant as Dictionary).duplicate(true) if npc_variant is Dictionary else {}
	por_personaje[item_id] = {
		"nombre": nombre_item,
		"respuesta": respuesta
	}
	consultas[personaje_id] = por_personaje
	progreso["consultas_investigacion"] = consultas
	GameState.call("guardar_conversaciones_npc", progreso)


func _mostrar_intercambio_item(texto_jugador: String, texto_npc: String) -> void:
	if texto_jugador.is_empty() or texto_npc.is_empty():
		return
	_respuestas.clear()
	_limpiar_botones_respuesta()
	_acciones.clear()
	if action_button != null:
		action_button.visible = false
	if cancel_button != null:
		cancel_button.visible = false
	_lineas.append({"hablante": "Tú", "texto": texto_jugador})
	_lineas.append({
		"hablante": _fuente.get_nombre_visual() if is_instance_valid(_fuente) else "",
		"texto": texto_npc
	})
	_indice_linea = _lineas.size() - 2
	_mostrar_linea_actual()


func _crear_interfaz() -> void:
	if ui_root == null:
		return

	if dialogue_panel != null and is_instance_valid(dialogue_panel):
		return

	if not is_instance_valid(_dialogue_background):
		_dialogue_background = TextureRect.new()
		_dialogue_background.name = "DialogueBackgroundImage"
		_dialogue_background.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dialogue_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_dialogue_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_dialogue_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dialogue_background.z_index = 2999
		_dialogue_background.visible = false
		ui_root.add_child(_dialogue_background)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.name = "DialoguePanel"
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.z_index = 3000
	# El tamaño final se adapta al viewport para evitar recortes en móviles.
	dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_panel.clip_contents = false
	dialogue_panel.z_as_relative = false


	var margin := MarginContainer.new()
	_dialogue_margin = margin
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 14)
	dialogue_panel.add_child(margin)

	var content_row := HBoxContainer.new()
	_dialogue_content_row = content_row
	content_row.name = "DialogueContent"
	content_row.add_theme_constant_override("separation", 14)
	content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(content_row)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.name = "SpeakerPortraitFrame"
	_portrait_frame.custom_minimum_size = Vector2(188, 188)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", _crear_estilo_fondo_flotante())
	content_row.add_child(_portrait_frame)

	var margen_retrato := MarginContainer.new()
	margen_retrato.add_theme_constant_override("margin_left", 5)
	margen_retrato.add_theme_constant_override("margin_top", 5)
	margen_retrato.add_theme_constant_override("margin_right", 5)
	margen_retrato.add_theme_constant_override("margin_bottom", 5)
	_portrait_frame.add_child(margen_retrato)

	portrait_rect = TextureRect.new()
	portrait_rect.name = "SpeakerPortrait"
	# El sprite conserva su proporción dentro de un marco con el mismo diseño de Button.
	portrait_rect.custom_minimum_size = Vector2(176, 176)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen_retrato.add_child(portrait_rect)

	var column := VBoxContainer.new()
	_dialogue_text_column = column
	column.name = "DialogueText"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	content_row.add_child(column)

	# Nombre y parlamento comparten una única superficie Button, colocada
	# junto al retrato y centrada verticalmente respecto a su marco.
	var panel_texto := PanelContainer.new()
	panel_texto.name = "SpeakerTextButtonSurface"
	panel_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_texto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel_texto.add_theme_stylebox_override("panel", _crear_estilo_fondo_flotante())
	column.add_child(panel_texto)

	var margen_texto := MarginContainer.new()
	margen_texto.add_theme_constant_override("margin_left", 12)
	margen_texto.add_theme_constant_override("margin_top", 10)
	margen_texto.add_theme_constant_override("margin_right", 12)
	margen_texto.add_theme_constant_override("margin_bottom", 10)
	panel_texto.add_child(margen_texto)

	var contenido_texto := VBoxContainer.new()
	contenido_texto.name = "SpeakerTextContent"
	contenido_texto.add_theme_constant_override("separation", 6)
	margen_texto.add_child(contenido_texto)

	speaker_label = Label.new()
	speaker_label.name = "Speaker"
	speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker_label.add_theme_color_override(
		"font_color",
		Color(0.93, 0.84, 0.65, 1.0)
	)
	speaker_label.add_theme_font_size_override("font_size", 14)
	contenido_texto.add_child(speaker_label)

	text_label = Label.new()
	text_label.name = "Text"
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(0, 76)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_label.add_theme_color_override(
		"font_color",
		Color(0.82, 0.75, 0.63, 1.0)
	)
	text_label.add_theme_font_size_override("font_size", 13)
	contenido_texto.add_child(text_label)

	# La continuación se realiza con los controles habituales; no se muestra
	# texto auxiliar que compita visualmente con el diálogo.
	hint_label = null

	_botones_accion = HBoxContainer.new()
	_botones_accion.name = "DialogueActions"
	_botones_accion.alignment = BoxContainer.ALIGNMENT_CENTER
	_botones_accion.add_theme_constant_override("separation", 10)
	column.add_child(_botones_accion)

	action_button = Button.new()
	action_button.name = "DialogueAction"
	action_button.visible = false
	action_button.custom_minimum_size = Vector2(180, 34)
	action_button.add_theme_font_size_override("font_size", 11)
	action_button.pressed.connect(_ejecutar_accion_dialogo)
	_botones_accion.add_child(action_button)

	cancel_button = Button.new()
	cancel_button.name = "DialogueCancel"
	cancel_button.text = ""
	cancel_button.visible = false
	cancel_button.custom_minimum_size = Vector2(120, 34)
	cancel_button.add_theme_font_size_override("font_size", 11)
	cancel_button.pressed.connect(cerrar)
	_botones_accion.add_child(cancel_button)

	_respuestas_container = GridContainer.new()
	_respuestas_container.name = "DialogueResponses"
	_respuestas_container.columns = 2
	_respuestas_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_respuestas_container.visible = false
	_respuestas_container.add_theme_constant_override("h_separation", 8)
	_respuestas_container.add_theme_constant_override("v_separation", 6)
	column.add_child(_respuestas_container)

	var columna_social := VBoxContainer.new()
	_dialogue_social_column = columna_social
	columna_social.name = "DialogueSocialActions"
	columna_social.custom_minimum_size = Vector2(48, 0)
	columna_social.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columna_social.add_theme_constant_override("separation", 8)
	content_row.add_child(columna_social)

	_boton_regalo = Button.new()
	_boton_regalo.name = "DialogueGiftButton"
	_boton_regalo.custom_minimum_size = Vector2(48, 48)
	_boton_regalo.icon = _crear_icono_interaccion("regalo")
	_boton_regalo.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boton_regalo.tooltip_text = ""
	_boton_regalo.pressed.connect(_abrir_selector_items.bind("regalo"))
	columna_social.add_child(_boton_regalo)

	_boton_preguntar_item = Button.new()
	_boton_preguntar_item.name = "DialogueAskItemButton"
	_boton_preguntar_item.custom_minimum_size = Vector2(48, 48)
	_boton_preguntar_item.icon = _crear_icono_interaccion("pregunta")
	_boton_preguntar_item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boton_preguntar_item.tooltip_text = ""
	_boton_preguntar_item.pressed.connect(_abrir_selector_items.bind("pregunta"))
	columna_social.add_child(_boton_preguntar_item)

	_boton_tienda_mercado = Button.new()
	_boton_tienda_mercado.name = "DialogueMarketShopButton"
	_boton_tienda_mercado.custom_minimum_size = Vector2(48, 48)
	_boton_tienda_mercado.text = "$"
	_boton_tienda_mercado.tooltip_text = ""
	_boton_tienda_mercado.visible = false
	_boton_tienda_mercado.pressed.connect(_abrir_tienda_mercado)
	columna_social.add_child(_boton_tienda_mercado)

	_selector_conversacion = PanelContainer.new()
	_selector_conversacion.name = "DialogueTopicSelector"
	_selector_conversacion.visible = false
	_selector_conversacion.mouse_filter = Control.MOUSE_FILTER_STOP
	_selector_conversacion.z_index = 30
	_selector_conversacion.set_anchors_preset(Control.PRESET_FULL_RECT)
	_selector_conversacion.offset_left = 12.0
	_selector_conversacion.offset_top = 12.0
	_selector_conversacion.offset_right = -12.0
	_selector_conversacion.offset_bottom = -12.0
	dialogue_panel.add_child(_selector_conversacion)
	var topic_margin := MarginContainer.new()
	topic_margin.add_theme_constant_override("margin_left", 18)
	topic_margin.add_theme_constant_override("margin_top", 14)
	topic_margin.add_theme_constant_override("margin_right", 18)
	topic_margin.add_theme_constant_override("margin_bottom", 14)
	_selector_conversacion.add_child(topic_margin)
	var topic_column := VBoxContainer.new()
	topic_column.add_theme_constant_override("separation", 10)
	topic_margin.add_child(topic_column)
	var topic_header := HBoxContainer.new()
	topic_column.add_child(topic_header)
	var topic_title := Label.new()
	_selector_conversacion_titulo = topic_title
	topic_title.text = "¿De qué te gustaría hablar?"
	topic_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topic_title.add_theme_font_size_override("font_size", 14)
	topic_header.add_child(topic_title)
	var topic_back := Button.new()
	topic_back.text = "Volver"
	topic_back.custom_minimum_size = Vector2(72, 30)
	topic_back.pressed.connect(_cerrar_selector_conversacion)
	topic_header.add_child(topic_back)
	_selector_conversacion_grid = GridContainer.new()
	_selector_conversacion_grid.columns = 2
	_selector_conversacion_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selector_conversacion_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_selector_conversacion_grid.add_theme_constant_override("h_separation", 8)
	_selector_conversacion_grid.add_theme_constant_override("v_separation", 8)
	topic_column.add_child(_selector_conversacion_grid)

	_selector_items = PanelContainer.new()
	_selector_items.name = "DialogueItemSelector"
	_selector_items.visible = false
	_selector_items.mouse_filter = Control.MOUSE_FILTER_STOP
	_selector_items.z_index = 20
	_selector_items.set_anchors_preset(Control.PRESET_CENTER)
	_selector_items.offset_left = -238.0
	_selector_items.offset_top = -112.0
	_selector_items.offset_right = 238.0
	_selector_items.offset_bottom = 112.0
	_selector_items.custom_minimum_size = Vector2(476, 224)
	dialogue_panel.add_child(_selector_items)

	var selector_margin := MarginContainer.new()
	selector_margin.add_theme_constant_override("margin_left", 12)
	selector_margin.add_theme_constant_override("margin_top", 10)
	selector_margin.add_theme_constant_override("margin_right", 12)
	selector_margin.add_theme_constant_override("margin_bottom", 10)
	_selector_items.add_child(selector_margin)

	var selector_column := VBoxContainer.new()
	selector_column.add_theme_constant_override("separation", 8)
	selector_margin.add_child(selector_column)

	var selector_header := HBoxContainer.new()
	selector_column.add_child(selector_header)
	_selector_items_titulo = Label.new()
	_selector_items_titulo.name = "ItemSelectorTitle"
	_selector_items_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selector_items_titulo.add_theme_font_size_override("font_size", 13)
	selector_header.add_child(_selector_items_titulo)

	var selector_close := Button.new()
	selector_close.text = "X"
	selector_close.custom_minimum_size = Vector2(28, 28)
	selector_close.pressed.connect(_cerrar_selector_items)
	selector_header.add_child(selector_close)

	var selector_scroll := ScrollContainer.new()
	selector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	selector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	selector_column.add_child(selector_scroll)

	_selector_items_grid = GridContainer.new()
	_selector_items_grid.columns = 3
	_selector_items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selector_items_grid.add_theme_constant_override("h_separation", 6)
	_selector_items_grid.add_theme_constant_override("v_separation", 6)
	selector_scroll.add_child(_selector_items_grid)

	ui_root.add_child(dialogue_panel)
	PIXEL_UI_THEME.apply(dialogue_panel, false)
	# Solo se usan button_normal y background_flotante en esta interfaz.
	dialogue_panel.add_theme_stylebox_override("panel", _crear_estilo_fondo_button())
	_portrait_frame.add_theme_stylebox_override("panel", _crear_estilo_fondo_flotante())
	panel_texto.add_theme_stylebox_override("panel", _crear_estilo_fondo_flotante())
	_selector_conversacion.add_theme_stylebox_override("panel", _crear_estilo_fondo_button_selector())
	_selector_items.add_theme_stylebox_override("panel", _crear_estilo_fondo_button_selector())
	dialogue_panel.visible = false
	if not get_viewport().size_changed.is_connected(_adaptar_panel_dialogo):
		get_viewport().size_changed.connect(_adaptar_panel_dialogo)
	_adaptar_panel_dialogo()


func _adaptar_panel_dialogo(tamano_viewport: Vector2 = Vector2.ZERO) -> void:
	if dialogue_panel == null or not is_instance_valid(dialogue_panel):
		return
	var viewport_size := tamano_viewport
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var ancho := maxf(240.0, minf(720.0, viewport_size.x - 24.0))
	var alto := maxf(180.0, minf(260.0, viewport_size.y - 24.0))
	dialogue_panel.offset_left = -ancho * 0.5
	dialogue_panel.offset_top = -alto - 12.0
	dialogue_panel.offset_right = ancho * 0.5
	dialogue_panel.offset_bottom = -12.0
	dialogue_panel.custom_minimum_size = Vector2(ancho, alto)
	dialogue_panel.size = Vector2(ancho, alto)

	var compacto := viewport_size.x < 520.0
	_dialogue_compacto = compacto
	var movil := viewport_size.x < 720.0
	if _dialogue_margin != null:
		var margen := 8 if compacto else (12 if movil else 22)
		for lado in ["margin_left", "margin_right"]:
			_dialogue_margin.add_theme_constant_override(lado, margen)
		_dialogue_margin.add_theme_constant_override("margin_top", 10 if movil else 18)
		_dialogue_margin.add_theme_constant_override("margin_bottom", 8 if movil else 14)
	if _dialogue_content_row != null:
		_dialogue_content_row.add_theme_constant_override("separation", 6 if compacto else (10 if movil else 14))
	if portrait_rect != null:
		portrait_rect.visible = not compacto
		var retrato := 80.0 if compacto else (120.0 if movil else 176.0)
		portrait_rect.custom_minimum_size = Vector2(retrato, retrato)
	if is_instance_valid(_portrait_frame):
		_portrait_frame.visible = not compacto and portrait_rect != null and portrait_rect.texture != null
		var marco_retrato := 92.0 if compacto else (132.0 if movil else 188.0)
		_portrait_frame.custom_minimum_size = Vector2(marco_retrato, marco_retrato)
	if _dialogue_social_column != null:
		# Mantener un área táctil útil sin agrandar los controles de escritorio.
		var social_size := 44.0 if compacto else (44.0 if movil else 48.0)
		_dialogue_social_column.custom_minimum_size = Vector2(social_size, 0.0)
		for boton in [_boton_regalo, _boton_preguntar_item, _boton_tienda_mercado]:
			if boton != null:
				boton.custom_minimum_size = Vector2(social_size, social_size)
	if _dialogue_text_column != null:
		_dialogue_text_column.add_theme_constant_override("separation", 6 if movil else 8)
	if speaker_label != null:
		speaker_label.add_theme_font_size_override("font_size", 13 if movil else 14)
	if text_label != null:
		text_label.add_theme_font_size_override("font_size", 12 if compacto else 13)
	if action_button != null:
		action_button.custom_minimum_size = Vector2(110 if compacto else (140 if movil else 180), 32 if movil else 34)
	if cancel_button != null:
		cancel_button.custom_minimum_size = Vector2(76 if compacto else (100 if movil else 120), 32 if movil else 34)
	if _selector_items != null:
		var selector_ancho := minf(476.0, maxf(220.0, ancho - 24.0))
		var selector_alto := minf(224.0, maxf(160.0, alto - 24.0))
		_selector_items.offset_left = -selector_ancho * 0.5
		_selector_items.offset_top = -selector_alto * 0.5
		_selector_items.offset_right = selector_ancho * 0.5
		_selector_items.offset_bottom = selector_alto * 0.5
		_selector_items.custom_minimum_size = Vector2(selector_ancho, selector_alto)
	if _respuestas_container != null:
		_respuestas_container.columns = 1 if compacto else 2
		_respuestas_container.add_theme_constant_override("h_separation", 6 if movil else 8)
		_respuestas_container.add_theme_constant_override("v_separation", 8 if movil else 6)
	if _selector_items_grid != null:
		_selector_items_grid.columns = 1 if compacto else (2 if ancho < 620.0 else 3)
	if _selector_conversacion_grid != null:
		_selector_conversacion_grid.columns = 1 if ancho < 520.0 else 2
