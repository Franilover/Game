extends Node2D
## ZoneManager — autoridad de las zonas del runtime.
##
## Cada zona puede ser una escena independiente, pero comparte Player, HUD,
## inventario, input y sistemas del Main. Sólo una zona está cargada a la vez.
## El mundo procedural existe únicamente dentro de MundoAbierto.

signal zona_cambiada(tipo: String, zona: Node)

const MUNDO_ABIERTO_PATH := "res://scenes/world/mundo_abierto.tscn"
const EXPEDICION_BOSQUE_PATH := "res://scenes/world/expeditions/expedicion_bosque.tscn"
const EXPEDICION_SALTUS_PATH := "res://scenes/world/expeditions/expedicion_saltus.tscn"
const EXPEDICION_ABISMO_PATH := "res://scenes/world/expeditions/expedicion_abismo.tscn"
const EXPEDICION_MAR_PATH := "res://scenes/world/expeditions/expedicion_mar.tscn"
const RESERVA_CARMESI_PATH := "res://scenes/world/reserva_carmesi.tscn"
const OMNISIA_PATH := "res://scenes/world/omnisia.tscn"
const HOGAR_PATH := "res://scenes/world/interiors/hogar.tscn"
const REINO_TORRES_ESCENA_PATH := "res://scenes/world/kingdoms/reino_torres.tscn"
const REINO_FROSLIA_ESCENA_PATH := "res://scenes/world/kingdoms/reino_froslia.tscn"
const FIRST_PERSON_SESSION_SCRIPT: Script = preload("res://scripts/world/first_person/first_person_exploration_session.gd")
const EXPEDITION_SESSION_SERVICE: Script = preload("res://scripts/world/expeditions/expedition_session_service.gd")
const EXPEDITION_REPORT_SERVICE: Script = preload("res://scripts/world/expeditions/expedition_report_service.gd")
const KINGDOM_TRAVEL_PASS_SERVICE: Script = preload("res://scripts/world/kingdom_travel_pass_service.gd")

const TIPO_REINO_TORRES := "reino_torres"
const TIPO_MUNDO_ABIERTO := "mundo_abierto"
const TIPO_EXPEDICION_BOSQUE := "expedicion:bosque"
const TIPO_EXPEDICION_SALTUS := "expedicion:saltus"
const TIPO_EXPEDICION_ABISMO := "expedicion:abismo"
const TIPO_EXPEDICION_MAR := "expedicion:mar"
const TIPO_RESERVA_CARMESI := "historia:reserva_carmesi"
const TIPO_OMNISIA := "historia:omnisia"
const TIPO_HOGAR := "hogar"

var tipo_actual: String = ""
var zona_actual: Node = null
var _transicionando: bool = false
var _salida_reino_pendiente: bool = false
var _entrada_hogar_desde_torres_pendiente: bool = false
var _retorno_hogar_a_torres_pendiente: bool = false
var _debug_registrado: bool = false
var _sesion_exploracion_3d: Node = null
var _retorno_aventura_admin_activo: bool = false
var _retorno_aventura_admin_path: String = ""
var _retorno_aventura_admin_tipo: String = ""
var _retorno_aventura_admin_posicion: Vector2 = Vector2.ZERO
var _supabase_client: GarliaSupabaseClient = null
var _jugador_principal_saltus: Node2D = null
var _saltus_player_visible_previo: bool = true
var _saltus_player_fisica_previa: bool = true
var _saltus_player_input_previo: bool = true
var _saltus_player_unhandled_previo: bool = true

# Retorno de entrenamiento aplicado por Main después de resolver cualquier spawn.
var _retorno_entrenamiento_pendiente := false
var _retorno_entrenamiento_posicion := Vector2.ZERO
var _retorno_entrenamiento_velocidad := Vector2.ZERO
var _retorno_entrenamiento_estado_zona: Dictionary = {}

# Retorno temporal de prácticas del Cuartel. Conserva la zona y posición
# exactas sin mover el Player fuera de Main/Entities.
var _entrenamiento_activo := false
var _entrenamiento_zona_path := ""
var _entrenamiento_tipo := ""
var _entrenamiento_posicion := Vector2.ZERO
var _entrenamiento_velocidad := Vector2.ZERO
var _entrenamiento_estado_zona: Dictionary = {}



static func resolver_posicion_reanudacion(
	tipo_zona: String,
	tipo_guardado: String,
	posicion_valida: bool,
	posicion_guardada: Vector2,
	spawn_inicial: Vector2
) -> Vector2:
	# Las coordenadas globales sólo son válidas dentro de la zona en que
	# fueron capturadas. Una transición normal debe conservar el spawn destino.
	if not posicion_valida or tipo_zona.is_empty() or tipo_guardado != tipo_zona:
		return spawn_inicial
	return posicion_guardada


func _ready() -> void:
	add_to_group("zone_manager")
	_registrar_debug()

func _registrar_debug() -> void:
	if _debug_registrado:
		return
	var debug: Node = get_node_or_null("/root/GarliaDebug")
	if debug == null or not debug.has_method("registrar_proveedor"):
		return
	debug.registrar_proveedor(
		"zone_manager",
		"ZoneManager",
		self,
		"Zona activa, transición de escenas y presencia del WorldGenerator."
	)
	_debug_registrado = true

func obtener_diagnostico() -> Dictionary:
	var zona_valida: bool = is_instance_valid(zona_actual)
	var world_generator: Node = null
	if zona_valida:
		world_generator = zona_actual.get_node_or_null("WorldGenerator")
	return {
		"tipo_actual": tipo_actual,
		"zona_activa": zona_valida,
		"zona_path": str(zona_actual.get_path()) if zona_valida else "",
		"zona_nombre": str(zona_actual.name) if zona_valida else "",
		"transicionando": _transicionando,
		"world_generator": is_instance_valid(world_generator),
		"salida_reino_pendiente": _salida_reino_pendiente,
		"expedicion": obtener_estado_expedicion()
	}

func configurar_dependencias(supabase_client: GarliaSupabaseClient) -> void:
	_supabase_client = supabase_client


func iniciar() -> void:
	# Los destinos locales, especialmente Torres, deben poder abrirse sin que
	# Supabase esté conectado o incluso inyectado. Los catálogos remotos se
	# consultan sólo para los destinos que realmente los necesitan.
	if not is_instance_valid(_supabase_client):
		push_warning("ZoneManager: SupabaseClient no disponible; se continuará con escenas y snapshots locales.")

	# Reanudar la última zona guardada. La regla de primera visita solo
	# se usa en partidas antiguas que todavía no tienen zona persistida.
	var zona_guardada := str(GameState.world_state.flags.get("zona_actual_tipo", "")).strip_edges()
	if bool(GameState.world_state.flags.get("historia_bosque_iniciar", false)):
		GameState.world_state.flags.erase("historia_bosque_iniciar")
		await _cambiar_zona(MUNDO_ABIERTO_PATH, TIPO_MUNDO_ABIERTO)
		call_deferred("entrar_historia_bosque")
	elif bool(GameState.world_state.flags.get("historia_iniciar_omnisia", false)):
		GameState.world_state.flags.erase("historia_iniciar_omnisia")
		if GarliaAuth.es_admin():
			entrar_omnisia()
		else:
			push_warning("ZoneManager: se canceló el inicio de Omnisia porque la cuenta no tiene rol de administrador.")
			entrar_reino("torres")
	elif bool(GameState.world_state.flags.get("historia_iniciar_reserva_carmesi", false)):
		GameState.world_state.flags.erase("historia_iniciar_reserva_carmesi")
		entrar_reserva_carmesi()
	elif zona_guardada == TIPO_RESERVA_CARMESI:
		entrar_reserva_carmesi()
	elif zona_guardada == TIPO_OMNISIA:
		if GarliaAuth.es_admin():
			entrar_omnisia()
		else:
			entrar_reino("torres")
	elif zona_guardada == TIPO_HOGAR:
		if GarliaMultiplayer.es_servidor_dedicado() or GarliaWorldNetwork.es_cliente_en_mundo_global():
			# Una sesión global nunca debe intentar reanudar una parcela local.
			entrar_mundo_abierto()
		else:
			entrar_hogar()
	elif zona_guardada == TIPO_REINO_TORRES:
		entrar_reino("torres")
	elif zona_guardada.begins_with("reino:"):
		entrar_reino(zona_guardada.trim_prefix("reino:"))
	elif zona_guardada.is_empty() and not str(GameState.world_state.flags.get("reino_inicial", "")).strip_edges().is_empty():
		entrar_reino(str(GameState.world_state.flags.get("reino_inicial", "torres")))
	elif zona_guardada == TIPO_EXPEDICION_SALTUS:
		await _reanudar_expedicion_saltus()
	elif zona_guardada == TIPO_EXPEDICION_MAR:
		await _reanudar_expedicion_mar()
	elif zona_guardada == TIPO_EXPEDICION_ABISMO:
		await _reanudar_expedicion_abismo()
	elif zona_guardada == TIPO_MUNDO_ABIERTO:
		entrar_mundo_abierto()
	elif zona_guardada == TIPO_EXPEDICION_BOSQUE:
		entrar_expedicion_bosque()
	elif GameState.debe_iniciar_en_reino_torres():
		entrar_reino("torres")
	else:
		entrar_mundo_abierto()


func entrar_reino_torres(regla: Dictionary = {}) -> void:
	entrar_reino("torres", regla)


func entrar_reino(clave_reino: String, regla: Dictionary = {}) -> void:
	var clave := clave_reino.strip_edges().to_lower()
	if clave.is_empty():
		return

	# Froslia también es una escena local fija y no depende del catálogo remoto.
	if clave == "froslia":
		if tipo_actual == "reino:froslia" and is_instance_valid(zona_actual):
			return
		_cambiar_zona(REINO_FROSLIA_ESCENA_PATH, "reino:froslia")
		return

	# Torres es una escena local fija. Su destino nunca debe depender del
	# catálogo remoto: una configuración antigua o incorrecta podía apuntar
	# al Mundo Abierto aunque el jugador hubiera elegido Torres.
	if clave == "torres":
		if esta_en_expedicion():
			salir_expedicion()
			return
		if tipo_actual == TIPO_REINO_TORRES and is_instance_valid(zona_actual):
			return
		_cambiar_zona(REINO_TORRES_ESCENA_PATH, TIPO_REINO_TORRES)
		return

	var regla_canonica := regla
	if regla_canonica.is_empty() and is_instance_valid(_supabase_client):
		regla_canonica = _supabase_client.obtener_reino_game(clave)

	# Torres es una escena fija incluida localmente y el menú la muestra como
	# destino inicial. Si el catálogo remoto todavía está cargando o no responde,
	# no debemos cerrar el menú y dejar al jugador sin viaje.
	if regla_canonica.is_empty() and clave == "torres":
		regla_canonica = {
			"clave": "torres",
			"propiedades": {
				"tipo_zona": "escena_fija",
				"escena": REINO_TORRES_ESCENA_PATH,
				"usa_world_generator": false,
				"generacion_procedural": false,
			},
		}
		push_warning("ZoneManager: catálogo de Torres no disponible; usando escena local de respaldo.")

	if regla_canonica.is_empty():
		if not is_instance_valid(_supabase_client):
			push_error("ZoneManager: falta SupabaseClient para entrar al reino '%s'." % clave)
		else:
			push_warning("ZoneManager: no existe una configuración activa para el reino '%s'." % clave)
		return

	var propiedades_variant: Variant = regla_canonica.get("propiedades", {})
	if not propiedades_variant is Dictionary:
		push_error("ZoneManager: las propiedades del reino '%s' no son un objeto JSON." % clave)
		return
	var propiedades := propiedades_variant as Dictionary
	if str(propiedades.get("tipo_zona", "")) != "escena_fija":
		push_warning("ZoneManager: el reino '%s' todavía no está configurado como escena_fija." % clave)
		return
	if bool(propiedades.get("usa_world_generator", false)) or bool(propiedades.get("generacion_procedural", false)):
		push_warning("ZoneManager: el reino '%s' requiere un WorldGenerator, pero su escena es fija." % clave)
		return

	var escena := str(propiedades.get("escena", "")).strip_edges()
	if escena.is_empty() or not ResourceLoader.exists(escena):
		push_warning("ZoneManager: la escena configurada para el reino '%s' no existe: %s" % [clave, escena])
		return
	var tipo := TIPO_REINO_TORRES if clave == "torres" else "reino:" + clave
	if tipo_actual == TIPO_REINO_TORRES and clave != "torres":
		GameState.marcar_reino_torres_visitado()
	_cambiar_zona(escena, tipo)


## Saltus puede iniciarse desde el Gremio de Aventureros de cualquiera de los dos reinos.
## La expedición conserva el reino y la posición exacta desde donde fue abierta.
func _reanudar_expedicion_saltus() -> void:
	EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(GameState.world_state.flags, "saltus", "saltus")
	var estado: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "saltus", "saltus")
	if estado.is_empty() or not bool(estado.get("activa", false)):
		entrar_reino("torres")
		return
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se pudo recuperar el jugador para reanudar Saltus.")
		entrar_reino("torres")
		return
	_jugador_principal_saltus = jugador
	_saltus_player_visible_previo = jugador.visible
	_saltus_player_fisica_previa = jugador.is_physics_processing()
	_saltus_player_input_previo = jugador.is_processing_input()
	_saltus_player_unhandled_previo = jugador.is_processing_unhandled_input()
	jugador.set_physics_process(false)
	jugador.set_process_input(false)
	jugador.set_process_unhandled_input(false)
	jugador.visible = false
	await _cambiar_zona(EXPEDICION_SALTUS_PATH, TIPO_EXPEDICION_SALTUS)
	if tipo_actual != TIPO_EXPEDICION_SALTUS:
		_restaurar_jugador_principal_saltus(jugador.global_position)
		entrar_reino("torres")

func iniciar_expedicion_saltus() -> bool:
	if _transicionando or tipo_actual not in [TIPO_REINO_TORRES, "reino:froslia"]:
		return false
	if not ResourceLoader.exists(EXPEDICION_SALTUS_PATH):
		push_error("ZoneManager: no existe la escena de la expedición Saltus.")
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		return false
	var flags: Dictionary = GameState.world_state.flags
	var estado_previo: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "saltus", "saltus")
	if bool(estado_previo.get("activa", false)):
		return false
	var origen_tipo := tipo_actual
	var origen_posicion := jugador.global_position
	var estado := estado_previo.duplicate(true)
	if str(estado.get("estado_ciclo", "")) == "completada":
		estado.clear()
	estado["id"] = "saltus"
	estado["destino_id"] = "saltus"
	estado["tipo_zona"] = TIPO_EXPEDICION_SALTUS
	estado["activa"] = true
	estado["estado_ciclo"] = "en_curso"
	estado["origen_tipo"] = origen_tipo
	estado["origen_posicion"] = {"x": origen_posicion.x, "y": origen_posicion.y}
	estado["retorno_pendiente"] = false
	if not estado.has("fecha_inicio_unix") or int(estado.get("fecha_inicio_unix", 0)) <= 0:
		estado["fecha_inicio_unix"] = int(Time.get_unix_time_from_system())
	if str(estado_previo.get("estado_ciclo", "")) == "pausada":
		estado["cantidad_reanudaciones"] = int(estado.get("cantidad_reanudaciones", 0)) + 1
	else:
		estado["cantidad_reanudaciones"] = int(estado.get("cantidad_reanudaciones", 0))
	flags["expedicion_saltus_estado"] = estado
	EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado)
	_jugador_principal_saltus = jugador
	_saltus_player_visible_previo = jugador.visible
	_saltus_player_fisica_previa = jugador.is_physics_processing()
	_saltus_player_input_previo = jugador.is_processing_input()
	_saltus_player_unhandled_previo = jugador.is_processing_unhandled_input()
	jugador.set_physics_process(false)
	jugador.set_process_input(false)
	jugador.set_process_unhandled_input(false)
	jugador.visible = false
	await _cambiar_zona(EXPEDICION_SALTUS_PATH, TIPO_EXPEDICION_SALTUS)
	if tipo_actual != TIPO_EXPEDICION_SALTUS:
		estado["activa"] = false
		estado["estado_ciclo"] = "pausada"
		estado["retorno_pendiente"] = false
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado)
		_restaurar_jugador_principal_saltus(origen_posicion)
		return false
	_guardar_partida_si_disponible()
	return true

func salir_expedicion_saltus() -> bool:
	if _transicionando or tipo_actual != TIPO_EXPEDICION_SALTUS:
		return false
	var flags: Dictionary = GameState.world_state.flags
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "saltus", "saltus")
	if sesion.is_empty() or not bool(sesion.get("activa", false)):
		return false
	var origen_tipo := str(sesion.get("origen_tipo", ""))
	var escena_origen := REINO_TORRES_ESCENA_PATH if origen_tipo == TIPO_REINO_TORRES else REINO_FROSLIA_ESCENA_PATH if origen_tipo == "reino:froslia" else ""
	if escena_origen.is_empty() or not ResourceLoader.exists(escena_origen):
		push_warning("ZoneManager: el reino de origen de Saltus no es válido.")
		return false
	var origen_variant: Variant = sesion.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		return false
	var origen := origen_variant as Dictionary
	var posicion := Vector2(float(origen.get("x", 0.0)), float(origen.get("y", 0.0)))
	EXPEDITION_SESSION_SERVICE.marcar_salida(flags, sesion, false, obtener_resumen_expedicion())
	await _cambiar_zona(escena_origen, origen_tipo)
	if tipo_actual != origen_tipo:
		sesion["activa"] = true
		sesion["estado_ciclo"] = "en_curso"
		sesion["retorno_pendiente"] = false
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, sesion)
		return false
	_restaurar_jugador_principal_saltus(posicion)
	EXPEDITION_SESSION_SERVICE.consumir_retorno(flags, "saltus")
	_guardar_partida_si_disponible()
	return true

static func preparar_metadatos_reanudacion_abismo(
	estado_run: Dictionary,
	sesion_previa: Dictionary,
	continuar_viaje: bool,
	ahora_unix: int
) -> Dictionary:
	var resultado := estado_run.duplicate(true)
	var fecha_inicio := int(resultado.get("fecha_inicio_unix", sesion_previa.get("fecha_inicio_unix", 0)))
	if not continuar_viaje or fecha_inicio <= 0:
		fecha_inicio = ahora_unix
	resultado["fecha_inicio_unix"] = fecha_inicio
	if continuar_viaje:
		var reanudaciones := int(resultado.get("cantidad_reanudaciones", sesion_previa.get("cantidad_reanudaciones", 0)))
		if str(sesion_previa.get("estado_ciclo", "")) == "pausada":
			reanudaciones += 1
		resultado["cantidad_reanudaciones"] = maxi(0, reanudaciones)
	else:
		resultado["cantidad_reanudaciones"] = 0
	return resultado


func iniciar_expedicion_abismo() -> bool:
	if _transicionando:
		push_warning("ZoneManager: Abismo rechazado porque ya hay una transición en curso. tipo_actual='%s'." % tipo_actual)
		return false
	if tipo_actual not in [TIPO_REINO_TORRES, "reino:froslia"]:
		push_warning("ZoneManager: Abismo sólo puede iniciarse desde Torres o Froslia. tipo_actual='%s'." % tipo_actual)
		return false
	if not ResourceLoader.exists(EXPEDICION_ABISMO_PATH):
		push_error("ZoneManager: no existe la escena de la expedición al Abismo: %s." % EXPEDICION_ABISMO_PATH)
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_error("ZoneManager: no se encontró un Player válido para iniciar el Abismo.")
		return false
	var flags: Dictionary = GameState.world_state.flags
	var sesion_previa: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "abismo", "abismo")
	var run_variant: Variant = flags.get("expedicion_abismo_estado", {})
	var estado_run: Dictionary = run_variant.duplicate(true) as Dictionary if run_variant is Dictionary else {}
	var resultado_variant: Variant = estado_run.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var continuar_viaje := not estado_run.is_empty() and not bool(resultado.get("completada", false)) and str(sesion_previa.get("estado_ciclo", "")) != "completada"
	if not continuar_viaje:
		estado_run.clear()
	var origen_tipo := tipo_actual
	var origen_posicion := jugador.global_position
	_jugador_principal_saltus = jugador
	_saltus_player_visible_previo = jugador.visible
	_saltus_player_fisica_previa = jugador.is_physics_processing()
	_saltus_player_input_previo = jugador.is_processing_input()
	_saltus_player_unhandled_previo = jugador.is_processing_unhandled_input()
	estado_run["id"] = "abismo"
	estado_run["destino_id"] = "abismo"
	estado_run["tipo_zona"] = TIPO_EXPEDICION_ABISMO
	estado_run["activa"] = true
	estado_run["estado_ciclo"] = "en_curso"
	estado_run["origen_tipo"] = origen_tipo
	estado_run["origen_posicion"] = {"x": origen_posicion.x, "y": origen_posicion.y}
	estado_run["retorno_pendiente"] = false
	if int(estado_run.get("semilla", 0)) == 0:
		estado_run["semilla"] = int(Time.get_unix_time_from_system()) ^ randi()
	estado_run = preparar_metadatos_reanudacion_abismo(
		estado_run,
		sesion_previa,
		continuar_viaje,
		int(Time.get_unix_time_from_system())
	)
	flags["expedicion_abismo_estado"] = estado_run
	EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado_run)
	jugador.set_physics_process(false)
	jugador.set_process_input(false)
	jugador.set_process_unhandled_input(false)
	jugador.visible = false
	await _cambiar_zona(EXPEDICION_ABISMO_PATH, TIPO_EXPEDICION_ABISMO)
	if tipo_actual != TIPO_EXPEDICION_ABISMO:
		estado_run["activa"] = false
		estado_run["estado_ciclo"] = "pausada"
		flags["expedicion_abismo_estado"] = estado_run
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado_run)
		_restaurar_jugador_principal_saltus(origen_posicion)
		return false
	_guardar_partida_si_disponible()
	return true

func salir_expedicion_abismo() -> bool:
	if _transicionando or tipo_actual != TIPO_EXPEDICION_ABISMO:
		return false
	var flags: Dictionary = GameState.world_state.flags
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "abismo", "abismo")
	if sesion.is_empty() or not bool(sesion.get("activa", false)):
		return false
	var origen_tipo := str(sesion.get("origen_tipo", ""))
	var escena_origen := REINO_TORRES_ESCENA_PATH if origen_tipo == TIPO_REINO_TORRES else REINO_FROSLIA_ESCENA_PATH if origen_tipo == "reino:froslia" else ""
	if escena_origen.is_empty() or not ResourceLoader.exists(escena_origen):
		return false
	var origen_variant: Variant = sesion.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		return false
	var origen := origen_variant as Dictionary
	var posicion := Vector2(float(origen.get("x", 0.0)), float(origen.get("y", 0.0)))
	var estado_run_variant: Variant = flags.get("expedicion_abismo_estado", {})
	var estado_run: Dictionary = estado_run_variant.duplicate(true) as Dictionary if estado_run_variant is Dictionary else {}
	var resultado_variant: Variant = estado_run.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	estado_run["activa"] = false
	estado_run["estado_ciclo"] = "completada" if bool(resultado.get("completada", false)) else "pausada"
	flags["expedicion_abismo_estado"] = estado_run
	EXPEDITION_SESSION_SERVICE.marcar_salida(flags, sesion, bool(resultado.get("completada", false)), obtener_resumen_expedicion())
	await _cambiar_zona(escena_origen, origen_tipo)
	if tipo_actual != origen_tipo:
		estado_run["activa"] = true
		estado_run["estado_ciclo"] = "en_curso"
		flags["expedicion_abismo_estado"] = estado_run
		EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "abismo", "abismo")
		_restaurar_jugador_principal_saltus(posicion)
		return false
	_restaurar_jugador_principal_saltus(posicion)
	EXPEDITION_SESSION_SERVICE.consumir_retorno(flags, "abismo")
	_guardar_partida_si_disponible()
	return true

func _reanudar_expedicion_abismo() -> void:
	EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(GameState.world_state.flags, "abismo", "abismo")
	var estado: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "abismo", "abismo")
	if estado.is_empty() or not bool(estado.get("activa", false)):
		entrar_reino("torres")
		return
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se pudo recuperar el jugador para reanudar el Abismo.")
		entrar_reino("torres")
		return
	_jugador_principal_saltus = jugador
	_saltus_player_visible_previo = jugador.visible
	_saltus_player_fisica_previa = jugador.is_physics_processing()
	_saltus_player_input_previo = jugador.is_processing_input()
	_saltus_player_unhandled_previo = jugador.is_processing_unhandled_input()
	jugador.set_physics_process(false)
	jugador.set_process_input(false)
	jugador.set_process_unhandled_input(false)
	jugador.visible = false
	await _cambiar_zona(EXPEDICION_ABISMO_PATH, TIPO_EXPEDICION_ABISMO)
	if tipo_actual != TIPO_EXPEDICION_ABISMO:
		_restaurar_jugador_principal_saltus(jugador.global_position)
		entrar_reino("torres")


func _restaurar_jugador_principal_saltus(posicion: Vector2) -> void:
	if not is_instance_valid(_jugador_principal_saltus):
		_jugador_principal_saltus = _obtener_jugador_principal()
	if is_instance_valid(_jugador_principal_saltus):
		_jugador_principal_saltus.global_position = posicion
		if _jugador_principal_saltus is CharacterBody2D:
			(_jugador_principal_saltus as CharacterBody2D).velocity = Vector2.ZERO
		_jugador_principal_saltus.visible = _saltus_player_visible_previo
		_jugador_principal_saltus.set_physics_process(_saltus_player_fisica_previa)
		_jugador_principal_saltus.set_process_input(_saltus_player_input_previo)
		_jugador_principal_saltus.set_process_unhandled_input(_saltus_player_unhandled_previo)
	_sincronizar_camara_jugador_principal()
	_jugador_principal_saltus = null


## Main llama esto cuando el runtime y el spawn del Abismo ya están listos.
## El jugador vive en Main/Entities, por eso se oculta durante la transición
## y se reactiva sólo después de que la nueva zona haya terminado de enlazarse.
func activar_jugador_principal_abismo() -> bool:
	if tipo_actual != TIPO_EXPEDICION_ABISMO:
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_error("ZoneManager: no se pudo reactivar el Player al entrar al Abismo.")
		return false
	jugador.visible = _saltus_player_visible_previo
	jugador.set_physics_process(_saltus_player_fisica_previa)
	jugador.set_process_input(_saltus_player_input_previo)
	jugador.set_process_unhandled_input(_saltus_player_unhandled_previo)
	_jugador_principal_saltus = null
	return true


func _sincronizar_camara_jugador_principal() -> void:
	var principal := get_tree().current_scene
	if is_instance_valid(principal) and principal.has_method("sincronizar_camara_con_jugador"):
		principal.call("sincronizar_camara_con_jugador")


## Primera expedición: estado local y retorno a Torres.
## El primer prototipo reutiliza MundoAbierto; P1 añadirá la zona de bosque dedicada.
func iniciar_expedicion(id_expedicion: String = "primera_expedicion") -> bool:
	if _transicionando or tipo_actual not in [TIPO_REINO_TORRES, "reino:froslia"]:
		push_warning("ZoneManager: se rechazó iniciar la expedición. tipo_actual='%s', zona='%s'." % [tipo_actual, str(zona_actual.name) if is_instance_valid(zona_actual) else "sin zona"])
		return false
	if not _id_expedicion_valido(id_expedicion):
		push_warning("ZoneManager: ID de expedición inválido.")
		return false
	if not ResourceLoader.exists(EXPEDICION_BOSQUE_PATH):
		push_error("ZoneManager: no existe la escena dedicada de la expedición.")
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se puede iniciar la expedición sin jugador.")
		return false
	var flags: Dictionary = GameState.world_state.flags
	var estado_previo: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(flags, "bosque", id_expedicion)
	if bool(estado_previo.get("activa", false)):
		push_warning("ZoneManager: ya existe una expedición activa.")
		return false
	var origen_tipo := tipo_actual
	var posicion_retorno := _obtener_posicion_retorno_segura(jugador)
	var continuar_viaje := not estado_previo.is_empty() and str(estado_previo.get("estado_ciclo", "")) == "pausada" and not _primera_expedicion_finalizada()
	var carga_variant: Variant = flags.get("expedicion_carga_preparada", [])
	var carga_inicial: Array = carga_variant.duplicate(true) if carga_variant is Array else []
	var objetivo_preparado := str(flags.get("expedicion_objetivo_preparado", "")).strip_edges()
	var estado_expedicion: Dictionary = estado_previo.duplicate(true) if continuar_viaje else {}
	if estado_expedicion.is_empty():
		estado_expedicion = {
			"id": id_expedicion,
			"destino_id": "bosque",
			"tipo_zona": TIPO_EXPEDICION_BOSQUE,
			"objetivo_id": objetivo_preparado,
			"carga_preparada": carga_inicial,
			"hitos_registrados": [],
			"fecha_inicio_unix": int(Time.get_unix_time_from_system()),
			"cantidad_reanudaciones": 0
		}
	estado_expedicion["destino_id"] = "bosque"
	estado_expedicion["tipo_zona"] = TIPO_EXPEDICION_BOSQUE
	estado_expedicion["activa"] = true
	estado_expedicion["estado_ciclo"] = "en_curso"
	estado_expedicion["origen_tipo"] = origen_tipo
	estado_expedicion["origen_posicion"] = {"x": posicion_retorno.x, "y": posicion_retorno.y}
	estado_expedicion["retorno_pendiente"] = false
	estado_expedicion["ultima_actualizacion_unix"] = int(Time.get_unix_time_from_system())
	if continuar_viaje:
		estado_expedicion["cantidad_reanudaciones"] = int(estado_expedicion.get("cantidad_reanudaciones", 0)) + 1
		estado_expedicion["resumen_final"] = {}
	flags["expedicion_estado"] = estado_expedicion
	EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado_expedicion)
	if origen_tipo == TIPO_REINO_TORRES:
		GameState.marcar_reino_torres_visitado()
	_salida_reino_pendiente = true
	await _cambiar_zona(EXPEDICION_BOSQUE_PATH, TIPO_EXPEDICION_BOSQUE)
	if tipo_actual != TIPO_EXPEDICION_BOSQUE:
		estado_expedicion["activa"] = false
		estado_expedicion["estado_ciclo"] = "pausada"
		flags["expedicion_estado"] = estado_expedicion
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado_expedicion)
		_salida_reino_pendiente = false
		return false
	flags.erase("expedicion_objetivo_preparado")
	flags.erase("expedicion_carga_preparada")
	jugador.global_position = Vector2(560.0, 120.0)
	_guardar_partida_si_disponible()
	return true

func _obtener_posicion_retorno_segura(jugador: Node2D) -> Vector2:
	var posicion := jugador.global_position
	# La entrada queda en el extremo este de Torres. Al regresar, aparecer
	# dentro del Area2D volvería a activar la expedición inmediatamente.
	if tipo_actual == TIPO_REINO_TORRES and posicion.x >= 1000.0 and absf(posicion.y) <= 100.0:
		posicion.x = 900.0
	return posicion


func salir_expedicion() -> bool:
	match tipo_actual:
		TIPO_EXPEDICION_SALTUS:
			return await salir_expedicion_saltus()
		TIPO_EXPEDICION_ABISMO:
			return await salir_expedicion_abismo()
		TIPO_EXPEDICION_MAR:
			return await salir_expedicion_mar()
	if _transicionando or tipo_actual != TIPO_EXPEDICION_BOSQUE:
		return false
	var flags: Dictionary = GameState.world_state.flags
	var estado: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "bosque")
	if estado.is_empty() or not bool(estado.get("activa", false)):
		return false
	var origen_tipo := str(estado.get("origen_tipo", ""))
	var escena_origen := REINO_TORRES_ESCENA_PATH if origen_tipo == TIPO_REINO_TORRES else REINO_FROSLIA_ESCENA_PATH if origen_tipo == "reino:froslia" else ""
	if escena_origen.is_empty() or not ResourceLoader.exists(escena_origen):
		push_warning("ZoneManager: el destino de retorno de esta expedición no es compatible: %s." % origen_tipo)
		return false
	var completada := _primera_expedicion_finalizada()
	EXPEDITION_SESSION_SERVICE.marcar_salida(flags, estado, completada, obtener_resumen_expedicion())
	await _cambiar_zona(escena_origen, origen_tipo)
	if tipo_actual != origen_tipo:
		estado["activa"] = true
		estado["estado_ciclo"] = "en_curso"
		estado["retorno_pendiente"] = false
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, estado)
		return false
	_guardar_partida_si_disponible()
	return true

func consumir_retorno_expedicion() -> Dictionary:
	return EXPEDITION_SESSION_SERVICE.consumir_retorno(GameState.world_state.flags)

func obtener_estado_expedicion() -> Dictionary:
	var destino := _destino_expedicion_por_tipo(tipo_actual)
	if not destino.is_empty():
		return EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, destino)
	var actual: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags)
	if not actual.is_empty():
		return actual
	return EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "bosque", "primera_expedicion")

func preparar_objetivo_expedicion(objetivo_id: String) -> bool:
	var identidad := objetivo_id.strip_edges()
	if identidad.is_empty() or tipo_actual not in [TIPO_REINO_TORRES, "reino:froslia"]:
		return false
	var estado_previo: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "bosque")
	if str(estado_previo.get("estado_ciclo", "")) == "pausada":
		return false
	GameState.world_state.flags["expedicion_objetivo_preparado"] = identidad
	_guardar_partida_si_disponible()
	return true

func preparar_carga_expedicion(carga: Array) -> bool:
	if tipo_actual not in [TIPO_REINO_TORRES, "reino:froslia"]:
		return false
	var estado_previo: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "bosque")
	if str(estado_previo.get("estado_ciclo", "")) == "pausada":
		return false
	var carga_normalizada: Array[Dictionary] = []
	var cantidades: Dictionary = {}
	for entrada_variant in carga:
		if not entrada_variant is Dictionary:
			return false
		var entrada := entrada_variant as Dictionary
		var item_id := str(entrada.get("item_id", "")).strip_edges()
		var cantidad := int(entrada.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return false
		cantidades[item_id] = int(cantidades.get(item_id, 0)) + cantidad
	for item_id_variant in cantidades.keys():
		carga_normalizada.append({"item_id": str(item_id_variant), "cantidad": int(cantidades[item_id_variant])})
	GameState.world_state.flags["expedicion_carga_preparada"] = carga_normalizada
	_guardar_partida_si_disponible()
	return true

func establecer_objetivo_expedicion(objetivo_id: String) -> bool:
	var identidad := objetivo_id.strip_edges()
	if identidad.is_empty() or not esta_en_expedicion():
		return false
	var destino := _destino_expedicion_por_tipo(tipo_actual)
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, destino)
	if sesion.is_empty() or str(sesion.get("objetivo_id", "")) == identidad:
		return false
	sesion["objetivo_id"] = identidad
	if not EXPEDITION_SESSION_SERVICE.guardar_sesion(GameState.world_state.flags, sesion):
		return false
	_guardar_partida_si_disponible()
	return true

func registrar_hito_expedicion(hito_id: String, detalle: Dictionary = {}, guardar: bool = true) -> bool:
	if not esta_en_expedicion():
		return false
	var destino := _destino_expedicion_por_tipo(tipo_actual)
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, destino)
	if sesion.is_empty():
		return false
	var registrado: bool = EXPEDITION_SESSION_SERVICE.registrar_hito(
		GameState.world_state.flags, destino, str(sesion.get("id", "")),
		hito_id, detalle, guardar
	)
	if registrado and guardar:
		_guardar_partida_si_disponible()
	return registrado

func obtener_resumen_expedicion(destino_id: String = "") -> Dictionary:
	var destino_solicitado := destino_id.strip_edges().to_lower()
	var destino := destino_solicitado if not destino_solicitado.is_empty() else _destino_expedicion_por_tipo(tipo_actual)
	var estado: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, destino) if not destino.is_empty() else {}
	if estado.is_empty() and destino_solicitado.is_empty():
		estado = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags)
	if estado.is_empty() and destino_solicitado.is_empty():
		estado = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "bosque", "primera_expedicion")
	if estado.is_empty():
		return {}
	var destino_resumen := str(estado.get("destino_id", ""))
	var tipo_zona := str(estado.get("tipo_zona", ""))
	var inicio_unix := int(estado.get("fecha_inicio_unix", 0))
	var hallazgos: Array[Dictionary] = []
	if is_instance_valid(GameState) and GameState.has_method("obtener_hallazgos_zona_desde"):
		hallazgos = GameState.obtener_hallazgos_zona_desde(tipo_zona, inicio_unix)
	elif is_instance_valid(GameState) and GameState.has_method("obtener_hallazgos_zona"):
		hallazgos = GameState.obtener_hallazgos_zona(tipo_zona)
	var ruta: Dictionary = {}
	var coleccionables: Dictionary = {}
	var datos_ruta: Dictionary = {}
	match destino_resumen:
		"bosque":
			var ruta_variant: Variant = GameState.world_state.flags.get("expedicion_ruta", {})
			var coleccionables_variant: Variant = GameState.world_state.flags.get("expedicion_coleccionables", {})
			ruta = ruta_variant.duplicate(true) as Dictionary if ruta_variant is Dictionary else {}
			coleccionables = coleccionables_variant.duplicate(true) as Dictionary if coleccionables_variant is Dictionary else {}
		"abismo":
			var run_variant: Variant = GameState.world_state.flags.get("expedicion_abismo_estado", {})
			var run: Dictionary = run_variant as Dictionary if run_variant is Dictionary else {}
			var visitadas_variant: Variant = run.get("salas_visitadas", [])
			var mejoras_variant: Variant = run.get("mejoras", [])
			var resultado_variant: Variant = run.get("resultado", {})
			var ruta_run_variant: Variant = run.get("ruta", [])
			var ruta_run: Array = ruta_run_variant as Array if ruta_run_variant is Array else []
			var salas_resueltas := 0
			for sala_variant in ruta_run:
				if sala_variant is Dictionary and bool((sala_variant as Dictionary).get("resuelta", false)):
					salas_resueltas += 1
			datos_ruta = {
				"semilla": int(run.get("semilla", 0)),
				"sala_actual": str(run.get("sala_actual", "")),
				"salas_visitadas": visitadas_variant.duplicate(true) if visitadas_variant is Array else [],
				"salas_totales": ruta_run.size(),
				"salas_resueltas": salas_resueltas,
				"fragmentos": int(run.get("fragmentos", 0)),
				"mejoras": mejoras_variant.duplicate(true) if mejoras_variant is Array else [],
				"resultado": resultado_variant.duplicate(true) if resultado_variant is Dictionary else {}
			}
		"saltus":
			var checkpoint_variant: Variant = estado.get("checkpoint_posicion", {})
			datos_ruta = {
				"checkpoint_posicion": checkpoint_variant.duplicate(true) if checkpoint_variant is Dictionary else {},
				"impulso_aereo": bool(estado.get("impulso_aereo", false))
			}
		_:
			var datos_variant: Variant = estado.get("datos_ruta", {})
			datos_ruta = datos_variant.duplicate(true) as Dictionary if datos_variant is Dictionary else {}
	var hitos_variant: Variant = estado.get("hitos_registrados", [])
	var hitos: Array = hitos_variant.duplicate(true) if hitos_variant is Array else []
	var carga_variant: Variant = estado.get("carga_preparada", [])
	var carga: Array = carga_variant.duplicate(true) if carga_variant is Array else []
	var resumen_resultado := {
		"id": str(estado.get("id", "")),
		"destino_id": destino_resumen,
		"tipo_zona": tipo_zona,
		"objetivo_id": str(estado.get("objetivo_id", "")),
		"estado_ciclo": str(estado.get("estado_ciclo", "")),
		"activa": bool(estado.get("activa", false)),
		"retorno_pendiente": bool(estado.get("retorno_pendiente", false)),
		"fecha_inicio_unix": inicio_unix,
		"cantidad_reanudaciones": int(estado.get("cantidad_reanudaciones", 0)),
		"carga_preparada": carga,
		"hitos": hitos,
		"ruta": ruta,
		"coleccionables": coleccionables,
		"datos_ruta": datos_ruta,
		"resumen_final": estado.get("resumen_final", {}).duplicate(true) if estado.get("resumen_final", {}) is Dictionary else {},
		"hallazgos": hallazgos
	}
	var mission_id: String = EXPEDITION_REPORT_SERVICE.extraer_id_mision(str(resumen_resultado.get("objetivo_id", "")))
	var mission_state: Dictionary = {}
	var mission_manager := get_tree().root.get_node_or_null("MissionManager")
	if not mission_id.is_empty() and is_instance_valid(mission_manager) and mission_manager.has_method("obtener_estado_mision"):
		var mission_variant: Variant = mission_manager.call("obtener_estado_mision", mission_id)
		if mission_variant is Dictionary:
			mission_state = mission_variant as Dictionary
	var informe: Dictionary = EXPEDITION_REPORT_SERVICE.crear_informe(resumen_resultado, mission_state)
	var resumen_final: Dictionary = resumen_resultado.get("resumen_final", {})
	var informe_guardado_variant: Variant = resumen_final.get("informe", {})
	if not bool(estado.get("activa", false)) and informe_guardado_variant is Dictionary and not (informe_guardado_variant as Dictionary).is_empty():
		informe = (informe_guardado_variant as Dictionary).duplicate(true)
	resumen_resultado["informe"] = informe
	var mision_variant: Variant = informe.get("mision", {})
	resumen_resultado["mision"] = mision_variant.duplicate(true) if mision_variant is Dictionary else {}
	return resumen_resultado

func esta_en_expedicion() -> bool:
	var destino := _destino_expedicion_por_tipo(tipo_actual)
	if destino.is_empty():
		return false
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, destino)
	return not sesion.is_empty() and bool(sesion.get("activa", false)) and str(sesion.get("tipo_zona", "")) == tipo_actual

func _obtener_jugador_principal() -> Node2D:
	# El grupo es la referencia estable del jugador durante los cambios de zona.
	var jugador := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador):
		return jugador
	var escena_actual := get_tree().current_scene
	if is_instance_valid(escena_actual):
		return escena_actual.get_node_or_null("Entities/Player") as Node2D
	return null


func _es_zona_torres() -> bool:
	if tipo_actual == TIPO_REINO_TORRES:
		return true
	# La salida física pertenece a la escena fija de Torres. Usar la señal
	# evita que un alias de tipo persistido mande esta salida al Mundo Abierto.
	return is_instance_valid(zona_actual) and zona_actual.has_signal("salida_solicitada")


func _destino_expedicion_por_tipo(tipo: String) -> String:
	match tipo:
		TIPO_EXPEDICION_BOSQUE:
			return "bosque"
		TIPO_EXPEDICION_SALTUS:
			return "saltus"
		TIPO_EXPEDICION_ABISMO:
			return "abismo"
		TIPO_EXPEDICION_MAR:
			return "mar"
		_:
			return ""


func _id_expedicion_valido(id_expedicion: String) -> bool:
	var id := id_expedicion.strip_edges()
	if id.is_empty():
		return false
	var regex := RegEx.new()
	regex.compile("^[a-z0-9_-]{1,64}$")
	return regex.search(id) != null


func _guardar_partida_si_disponible() -> void:
	if not GameState.guardar_progreso_actual("después del viaje"):
		push_warning("ZoneManager: no se pudo guardar el estado después del viaje.")


## Viaje regular al mundo exterior desde el Registro de la Puerta.
## El retorno se calcula con el reloj del mundo y queda persistido en la partida.
func iniciar_viaje_exterior() -> bool:
	if _transicionando or tipo_actual != TIPO_REINO_TORRES:
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		return false
	var flags: Dictionary = GameState.world_state.flags
	var estado_previo: Variant = flags.get("viaje_exterior_estado", {})
	if estado_previo is Dictionary and bool((estado_previo as Dictionary).get("activo", false)):
		return false
	var posicion_retorno := jugador.global_position
	if is_instance_valid(zona_actual) and zona_actual.has_method("obtener_posicion_exterior_para_viaje"):
		var posicion_exterior: Variant = zona_actual.call("obtener_posicion_exterior_para_viaje")
		if posicion_exterior is Vector2:
			posicion_retorno = posicion_exterior
	flags["viaje_exterior_estado"] = {
		"activo": true,
		"retorno_en_curso": false,
		"retorno_pendiente": false,
		"origen_posicion": {"x": posicion_retorno.x, "y": posicion_retorno.y}
	}
	GameState.marcar_reino_torres_visitado()
	_salida_reino_pendiente = true
	await _cambiar_zona(MUNDO_ABIERTO_PATH, TIPO_MUNDO_ABIERTO)
	if tipo_actual != TIPO_MUNDO_ABIERTO:
		flags.erase("viaje_exterior_estado")
		_salida_reino_pendiente = false
		return false
	_guardar_partida_si_disponible()
	return true


func debe_regresar_viaje_exterior() -> bool:
	var estado_variant: Variant = GameState.world_state.flags.get("viaje_exterior_estado", {})
	if not estado_variant is Dictionary:
		return false
	var estado := estado_variant as Dictionary
	return (
		bool(estado.get("activo", false))
		and not bool(estado.get("retorno_en_curso", false))
		and tipo_actual == TIPO_MUNDO_ABIERTO
		and not _transicionando
	)


func regresar_viaje_exterior() -> bool:
	if not debe_regresar_viaje_exterior():
		return false
	var flags: Dictionary = GameState.world_state.flags
	var estado_variant: Variant = flags.get("viaje_exterior_estado", {})
	var estado := (estado_variant as Dictionary).duplicate(true)
	estado["retorno_en_curso"] = true
	flags["viaje_exterior_estado"] = estado
	await _cambiar_zona(REINO_TORRES_ESCENA_PATH, TIPO_REINO_TORRES)
	if tipo_actual != TIPO_REINO_TORRES:
		estado["retorno_en_curso"] = false
		flags["viaje_exterior_estado"] = estado
		return false
	estado["activo"] = false
	estado["retorno_en_curso"] = false
	estado["retorno_pendiente"] = true
	flags["viaje_exterior_estado"] = estado
	_guardar_partida_si_disponible()
	return true


func consumir_retorno_viaje_exterior() -> Dictionary:
	var flags: Dictionary = GameState.world_state.flags
	var estado_variant: Variant = flags.get("viaje_exterior_estado", {})
	if not estado_variant is Dictionary:
		return {}
	var estado := (estado_variant as Dictionary).duplicate(true)
	if not bool(estado.get("retorno_pendiente", false)):
		return {}
	var origen_variant: Variant = estado.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		return {}
	var origen := origen_variant as Dictionary
	estado["retorno_pendiente"] = false
	flags["viaje_exterior_estado"] = estado
	return {
		"valido": true,
		"posicion": Vector2(float(origen.get("x", 0.0)), float(origen.get("y", 0.0)))
	}


func entrar_hogar() -> void:
	if _transicionando:
		return
	if GarliaMultiplayer.es_servidor_dedicado() or GarliaWorldNetwork.es_cliente_en_mundo_global():
		push_warning("ZoneManager: Hogar privado no está disponible dentro de una sesión de mundo global.")
		return
	if tipo_actual == TIPO_HOGAR and is_instance_valid(zona_actual):
		return
	_entrada_hogar_desde_torres_pendiente = tipo_actual == TIPO_REINO_TORRES
	_cambiar_zona(HOGAR_PATH, TIPO_HOGAR)


func salir_hogar_por_camino() -> void:
	if _transicionando or tipo_actual != TIPO_HOGAR:
		return
	_retorno_hogar_a_torres_pendiente = true
	_cambiar_zona(REINO_TORRES_ESCENA_PATH, TIPO_REINO_TORRES)


func consumir_entrada_hogar_desde_torres() -> bool:
	var pendiente := _entrada_hogar_desde_torres_pendiente
	_entrada_hogar_desde_torres_pendiente = false
	return pendiente


func consumir_retorno_hogar_a_torres() -> bool:
	var pendiente := _retorno_hogar_a_torres_pendiente
	_retorno_hogar_a_torres_pendiente = false
	return pendiente


func entrar_mundo_abierto() -> void:
	if tipo_actual == TIPO_REINO_TORRES:
		GameState.marcar_reino_torres_visitado()
	if tipo_actual == TIPO_REINO_TORRES or tipo_actual.begins_with("reino:"):
		_salida_reino_pendiente = true
	_cambiar_zona(MUNDO_ABIERTO_PATH, TIPO_MUNDO_ABIERTO)


func salir_de_reino_torres() -> void:
	salir_de_reino_actual()


func salir_de_reino_actual() -> void:
	if _transicionando:
		return
	if _es_zona_torres():
		# La salida física de Torres siempre conduce a la expedición, nunca al
		# Mundo Abierto genérico. El await permite registrar cualquier fallo.
		var iniciada: bool = await iniciar_expedicion()
		if not iniciada:
			push_error("ZoneManager: no se pudo iniciar la primera expedición desde la salida de Torres.")
		return
	if tipo_actual.begins_with("reino:"):
		_salida_reino_pendiente = true
	entrar_mundo_abierto()


func solicitar_destino_viaje(destino_id: String) -> void:
	await _al_solicitar_destino_viaje(destino_id)


func _al_solicitar_destino_viaje(destino_id: String) -> void:
	match destino_id:
		"torres":
			if tipo_actual != TIPO_REINO_TORRES:
				entrar_reino("torres")
		"froslia":
			if not KINGDOM_TRAVEL_PASS_SERVICE.puede_viajar("froslia"):
				Events.notification_pushed.emit("Necesitas una licencia de salida y un pasaje para Froslia.")
				return
			if tipo_actual != "reino:froslia":
				entrar_reino("froslia")
		"mundo_abierto":
			entrar_mundo_abierto()
		"expedicion_bosque":
			if not _primera_expedicion_finalizada():
				var iniciada := await iniciar_expedicion("primera_expedicion")
				if not iniciada:
					push_warning("ZoneManager: no se pudo iniciar la primera expedición.")
		"bioma_bosque":
			var iniciado := await iniciar_expedicion("primera_expedicion")
			if not iniciado:
				push_warning("ZoneManager: no se pudo acceder al bioma Bosque.")
		"bioma_mar":
			var iniciado_mar := await iniciar_expedicion_mar()
			if not iniciado_mar:
				push_warning("ZoneManager: no se pudo acceder al bioma Marino.")
		_:
			push_warning("ZoneManager: destino dinámico desconocido '%s'." % destino_id)


func _primera_expedicion_finalizada() -> bool:
	var flags: Dictionary = GameState.world_state.flags
	var ruta_variant: Variant = flags.get("expedicion_ruta", {})
	if not ruta_variant is Dictionary or not bool((ruta_variant as Dictionary).get("completada", false)):
		return false
	var coleccionables_variant: Variant = flags.get("expedicion_coleccionables", {})
	if not coleccionables_variant is Dictionary:
		return false
	var coleccionables := coleccionables_variant as Dictionary
	var requeridos_variant: Variant = coleccionables.get("requeridos", [])
	var recogidos_variant: Variant = coleccionables.get("recogidos", [])
	if not requeridos_variant is Array or not recogidos_variant is Array:
		return false
	var requeridos := requeridos_variant as Array
	var recogidos := recogidos_variant as Array
	if requeridos.is_empty():
		return false
	for id_variant in requeridos:
		if not recogidos.has(id_variant):
			return false
	return true


func registrar_coleccionable_requerido_expedicion(coleccionable_id: String) -> void:
	_registrar_estado_coleccionable_expedicion(coleccionable_id, false)


func registrar_coleccionable_recogido_expedicion(coleccionable_id: String) -> void:
	_registrar_estado_coleccionable_expedicion(coleccionable_id, true)


func _registrar_estado_coleccionable_expedicion(coleccionable_id: String, recogido: bool) -> void:
	var identificador := coleccionable_id.strip_edges()
	if identificador.is_empty():
		return
	var flags: Dictionary = GameState.world_state.flags
	var estado_variant: Variant = flags.get("expedicion_coleccionables", {})
	var estado: Dictionary = (estado_variant as Dictionary).duplicate(true) if estado_variant is Dictionary else {}
	var requeridos_variant: Variant = estado.get("requeridos", [])
	var recogidos_variant: Variant = estado.get("recogidos", [])
	var requeridos: Array = requeridos_variant.duplicate() if requeridos_variant is Array else []
	var recogidos: Array = recogidos_variant.duplicate() if recogidos_variant is Array else []
	if not requeridos.has(identificador):
		requeridos.append(identificador)
	if recogido and not recogidos.has(identificador):
		recogidos.append(identificador)
	estado["requeridos"] = requeridos
	estado["recogidos"] = recogidos
	flags["expedicion_coleccionables"] = estado
	_guardar_partida_si_disponible()


func consumir_salida_reino_pendiente() -> bool:
	var pendiente := _salida_reino_pendiente
	_salida_reino_pendiente = false
	return pendiente


func _restaurar_posicion_jugador_hogar() -> void:
	var estado_variant: Variant = GameState.world_state.flags.get("hogar_estado", {})
	if not estado_variant is Dictionary:
		return
	var jugador_variant: Variant = (estado_variant as Dictionary).get("jugador", {})
	if not jugador_variant is Dictionary:
		return
	var jugador_estado := jugador_variant as Dictionary
	if not jugador_estado.has("x") or not jugador_estado.has("y"):
		return
	var x_variant: Variant = jugador_estado.get("x")
	var y_variant: Variant = jugador_estado.get("y")
	if not (x_variant is int or x_variant is float) or not (y_variant is int or y_variant is float):
		return
	var x := float(x_variant)
	var y := float(y_variant)
	if not is_finite(x) or not is_finite(y):
		return
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se pudo restaurar la posición de Hogar porque falta Player.")
		return
	jugador.global_position = Vector2(x, y)


## Resuelve una escena de origen aunque la instancia no exponga scene_file_path.
func _resolver_ruta_escena_tipo_zona(tipo: String) -> String:
	match tipo:
		TIPO_REINO_TORRES:
			return REINO_TORRES_ESCENA_PATH
		"reino:froslia":
			return REINO_FROSLIA_ESCENA_PATH
		TIPO_MUNDO_ABIERTO:
			return MUNDO_ABIERTO_PATH
		TIPO_EXPEDICION_BOSQUE:
			return EXPEDICION_BOSQUE_PATH
		TIPO_EXPEDICION_SALTUS:
			return EXPEDICION_SALTUS_PATH
		TIPO_EXPEDICION_ABISMO:
			return EXPEDICION_ABISMO_PATH
		TIPO_EXPEDICION_MAR:
			return EXPEDICION_MAR_PATH
		TIPO_RESERVA_CARMESI:
			return RESERVA_CARMESI_PATH
		TIPO_OMNISIA:
			return OMNISIA_PATH
		TIPO_HOGAR:
			return HOGAR_PATH
		_:
			return ""

## Devuelve el runtime a su zona base antes de iniciar otro viaje desde Admin.
## Evita dejar el jugador principal suspendido al saltar desde Saltus o una sesión 3D.
func normalizar_origen_aventura_admin() -> bool:
	if not GarliaAuth.es_admin() or _transicionando:
		return false
	if is_instance_valid(_sesion_exploracion_3d):
		var sesion := _sesion_exploracion_3d
		var metodo_salida := "salir_para_viaje_admin" if sesion.has_method("salir_para_viaje_admin") else "salir"
		if not sesion.has_method(metodo_salida):
			return false
		await sesion.call(metodo_salida)
		if is_instance_valid(_sesion_exploracion_3d):
			return false
	if tipo_actual == TIPO_EXPEDICION_SALTUS:
		return await salir_expedicion_saltus()
	if esta_en_expedicion():
		return await salir_expedicion()
	return is_instance_valid(zona_actual)


## Guarda el origen únicamente cuando el viaje se inicia desde el panel administrativo.
func preparar_retorno_aventura_admin() -> bool:
	if not GarliaAuth.es_admin() or _transicionando or not is_instance_valid(zona_actual):
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se pudo guardar el retorno admin porque no hay jugador.")
		return false
	var ruta_origen := zona_actual.scene_file_path
	if ruta_origen.is_empty():
		ruta_origen = _resolver_ruta_escena_tipo_zona(tipo_actual)
	if ruta_origen.is_empty() or not ResourceLoader.exists(ruta_origen):
		push_warning("ZoneManager: no se pudo resolver la escena de origen del retorno admin (tipo='%s')." % tipo_actual)
		return false
	_retorno_aventura_admin_path = ruta_origen
	_retorno_aventura_admin_tipo = tipo_actual
	_retorno_aventura_admin_posicion = jugador.global_position
	_retorno_aventura_admin_activo = true
	return true

func cancelar_retorno_aventura_admin() -> void:
	_retorno_aventura_admin_activo = false
	_retorno_aventura_admin_path = ""
	_retorno_aventura_admin_tipo = ""

static func calcular_puede_volver_aventura_admin(
	es_admin: bool,
	retorno_activo: bool,
	transicionando: bool,
	tipo_actual: String,
	tipo_origen: String,
	sesion_3d_activa: bool
) -> bool:
	return (
		es_admin
		and retorno_activo
		and not transicionando
		and (sesion_3d_activa or tipo_actual != tipo_origen)
	)


func puede_volver_aventura_admin() -> bool:
	return calcular_puede_volver_aventura_admin(
		GarliaAuth.es_admin(),
		_retorno_aventura_admin_activo,
		_transicionando,
		tipo_actual,
		_retorno_aventura_admin_tipo,
		is_instance_valid(_sesion_exploracion_3d)
	)


func esta_transicionando() -> bool:
	return _transicionando


func tiene_sesion_exploracion_3d() -> bool:
	return is_instance_valid(_sesion_exploracion_3d)


func volver_aventura_admin() -> bool:
	if not puede_volver_aventura_admin():
		return false

	# Las experiencias 3D son overlays: el tipo de zona 2D no cambia.
	# En ese caso hay que cerrar la sesión compartida, no recargar la escena
	# original (que podía dejar el retorno bloqueado).
	if is_instance_valid(_sesion_exploracion_3d):
		var sesion := _sesion_exploracion_3d
		var metodo_salida := "salir_para_viaje_admin" if sesion.has_method("salir_para_viaje_admin") else "salir"
		if not sesion.has_method(metodo_salida):
			return false
		await sesion.call(metodo_salida)
		if is_instance_valid(_sesion_exploracion_3d):
			return false
		cancelar_retorno_aventura_admin()
		return true

	if not ResourceLoader.exists(_retorno_aventura_admin_path):
		return false
	var ruta := _retorno_aventura_admin_path
	var tipo := _retorno_aventura_admin_tipo
	var posicion := _retorno_aventura_admin_posicion
	var tipo_viaje_admin := tipo_actual
	await _cambiar_zona(ruta, tipo)
	if tipo_actual != tipo or not is_instance_valid(zona_actual):
		return false
	# En Mundo Abierto/Bosque, zona_cambiada se emite antes de que el primer
	# chunk y el runtime del jugador estén listos. Esperar evita restaurar una
	# posición sobre una escena que todavía está inicializándose.
	if not await _esperar_zona_lista_para_jugador(tipo):
		push_warning("ZoneManager: el retorno Admin agotó la espera de preparación de la zona '%s'." % tipo)
		return false

	# Los lanzamientos desde Admin son pruebas temporales: no deben dejar una
	# expedición marcada como activa al volver a la partida original.
	if tipo_viaje_admin == TIPO_EXPEDICION_BOSQUE:
		GameState.world_state.flags.erase("expedicion_estado")
	elif tipo_viaje_admin == TIPO_EXPEDICION_SALTUS:
		GameState.world_state.flags.erase("expedicion_saltus_estado")
		_restaurar_jugador_principal_saltus(posicion)
	_salida_reino_pendiente = false

	var jugador := _obtener_jugador_principal()
	if is_instance_valid(jugador):
		jugador.global_position = posicion
		if jugador is CharacterBody2D:
			(jugador as CharacterBody2D).velocity = Vector2.ZERO
	_sincronizar_camara_jugador_principal()
	cancelar_retorno_aventura_admin()
	return true

func _esperar_zona_lista_para_jugador(tipo_esperado: String) -> bool:
	for _intento in range(600):
		if tipo_actual != tipo_esperado or not is_instance_valid(zona_actual):
			return false
		if _transicionando:
			await get_tree().process_frame
			continue
		var world_generator := obtener_world_generator()
		if is_instance_valid(world_generator) and not world_generator.is_world_ready():
			await get_tree().process_frame
			continue
		return true
	return false


func obtener_tipo_actual() -> String:
	return tipo_actual


func obtener_zona_actual() -> Node:
	return zona_actual


## Abre la exploración 3D como una presentación temporal sobre la zona actual.
## La sesión vive en Main para conservar jugador, inventario y estado del reino.
func entrar_exploracion_3d() -> bool:
	if _transicionando or not is_instance_valid(zona_actual):
		return false
	if is_instance_valid(_sesion_exploracion_3d):
		return false
	var principal := get_tree().current_scene
	if not is_instance_valid(principal):
		return false
	_sesion_exploracion_3d = FIRST_PERSON_SESSION_SCRIPT.new()
	_sesion_exploracion_3d.name = "FirstPersonExplorationSession"
	_sesion_exploracion_3d.connect(
		"sesion_finalizada",
		Callable(self, "_al_finalizar_sesion_exploracion")
	)
	principal.add_child(_sesion_exploracion_3d)
	var iniciado := bool(_sesion_exploracion_3d.call("iniciar"))
	if not iniciado:
		_sesion_exploracion_3d.queue_free()
		_sesion_exploracion_3d = null
	return iniciado

func _al_finalizar_sesion_exploracion(sesion: Node, _vuelve_a_historias: bool) -> void:
	if _sesion_exploracion_3d == sesion:
		_sesion_exploracion_3d = null


## Inicia la historia de terror usando el mismo controlador y la sesión FPS compartida.
func entrar_historia_bosque(volver_a_historias: bool = true) -> bool:
	if _transicionando or not is_instance_valid(zona_actual) or is_instance_valid(_sesion_exploracion_3d):
		return false
	var principal := get_tree().current_scene
	if not is_instance_valid(principal):
		return false
	_sesion_exploracion_3d = FIRST_PERSON_SESSION_SCRIPT.new()
	_sesion_exploracion_3d.name = "HistoriaBosqueSession"
	_sesion_exploracion_3d.connect(
		"sesion_finalizada",
		Callable(self, "_al_finalizar_sesion_exploracion")
	)
	principal.add_child(_sesion_exploracion_3d)
	var iniciado := bool(_sesion_exploracion_3d.call(
		"iniciar_escena",
		"res://scenes/story/bosque_susurra.tscn",
		"EL BOSQUE QUE ESCUCHA",
		volver_a_historias
	))
	if not iniciado:
		_sesion_exploracion_3d.queue_free()
		_sesion_exploracion_3d = null
	return iniciado


func entrar_expedicion_bosque() -> void:
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(
		GameState.world_state.flags, "bosque", "primera_expedicion"
	)
	if not sesion.is_empty():
		sesion["activa"] = true
		sesion["estado_ciclo"] = "en_curso"
		sesion["retorno_pendiente"] = false
		EXPEDITION_SESSION_SERVICE.guardar_sesion(GameState.world_state.flags, sesion)
	_cambiar_zona(EXPEDICION_BOSQUE_PATH, TIPO_EXPEDICION_BOSQUE)

func entrar_expedicion_mar() -> void:
	if not ResourceLoader.exists(EXPEDICION_MAR_PATH):
		push_error("ZoneManager: no existe la escena del bioma Marino.")
		return
	await _cambiar_zona(EXPEDICION_MAR_PATH, TIPO_EXPEDICION_MAR)


func _reanudar_expedicion_mar() -> void:
	EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(GameState.world_state.flags, "mar", "mar")
	var estado: Dictionary = EXPEDITION_SESSION_SERVICE.obtener_sesion(GameState.world_state.flags, "mar", "mar")
	if estado.is_empty() or not bool(estado.get("activa", false)):
		entrar_reino("torres")
		return
	await entrar_expedicion_mar()

func iniciar_expedicion_mar() -> bool:
	# Acceso suspendido temporalmente mientras se rehace la navegación y el agua.
	return false

func salir_expedicion_mar() -> bool:
	if _transicionando or tipo_actual != TIPO_EXPEDICION_MAR:
		return false
	var flags: Dictionary = GameState.world_state.flags
	var sesion: Dictionary = EXPEDITION_SESSION_SERVICE.sincronizar_desde_legado(flags, "mar", "mar")
	if sesion.is_empty() or not bool(sesion.get("activa", false)):
		return false
	var origen_tipo := str(sesion.get("origen_tipo", ""))
	var escena_origen := REINO_TORRES_ESCENA_PATH if origen_tipo == TIPO_REINO_TORRES else REINO_FROSLIA_ESCENA_PATH if origen_tipo == "reino:froslia" else ""
	if escena_origen.is_empty() or not ResourceLoader.exists(escena_origen):
		push_warning("ZoneManager: el reino de origen del viaje marítimo no es válido.")
		return false
	var origen_variant: Variant = sesion.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		return false
	var origen := origen_variant as Dictionary
	var posicion := Vector2(float(origen.get("x", 0.0)), float(origen.get("y", 0.0)))
	EXPEDITION_SESSION_SERVICE.marcar_salida(flags, sesion, false, obtener_resumen_expedicion())
	await _cambiar_zona(escena_origen, origen_tipo)
	if tipo_actual != origen_tipo:
		sesion["activa"] = true
		sesion["estado_ciclo"] = "en_curso"
		sesion["retorno_pendiente"] = false
		EXPEDITION_SESSION_SERVICE.guardar_sesion(flags, sesion)
		return false
	var jugador := _obtener_jugador_principal()
	if is_instance_valid(jugador):
		jugador.global_position = posicion
		if jugador is CharacterBody2D:
			(jugador as CharacterBody2D).velocity = Vector2.ZERO
	EXPEDITION_SESSION_SERVICE.consumir_retorno(flags, "mar")
	_guardar_partida_si_disponible()
	return true

func entrar_reserva_carmesi() -> bool:
	await _cambiar_zona(RESERVA_CARMESI_PATH, TIPO_RESERVA_CARMESI)
	return tipo_actual == TIPO_RESERVA_CARMESI and is_instance_valid(zona_actual)


## Omnisia es una ruta narrativa fija: no usa WorldGenerator ni streaming de mundo abierto.
func entrar_omnisia() -> bool:
	if not GarliaAuth.es_admin():
		return false
	await _cambiar_zona(OMNISIA_PATH, TIPO_OMNISIA)
	return tipo_actual == TIPO_OMNISIA and is_instance_valid(zona_actual)


func obtener_world_generator() -> WorldGenerator:
	if tipo_actual not in [TIPO_MUNDO_ABIERTO, TIPO_EXPEDICION_BOSQUE, TIPO_EXPEDICION_ABISMO]:
		return null
	if zona_actual == null or not is_instance_valid(zona_actual):
		return null
	return zona_actual.get_node_or_null("WorldGenerator") as WorldGenerator


func _limpiar_vegetacion_global_bosque() -> void:
	# Los WorldProp del Bosque se registran bajo Main/Entities para ser
	# interactivos. Su ciclo de vida debe terminar al salir de esa expedición.
	# También se reconocen los nombres de instancias creadas antes de añadir
	# la etiqueta de zona, para limpiar restos de sesiones anteriores.
	for prop in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(prop):
			continue
		var nombre := str(prop.name)
		var es_vegetacion_bosque := prop.is_in_group("bioma_bosque_vegetacion_interactiva")
		var datos_prop: Dictionary = {}
		if prop is WorldProp:
			datos_prop = (prop as WorldProp).obtener_datos()
		var clave_prop := str(datos_prop.get("clave", datos_prop.get("prop_id", ""))).strip_edges()
		var nombre_de_vegetacion := nombre.begins_with("Arbol_") or nombre.begins_with("ArbolInterior_") or nombre.begins_with("Flor_")
		var es_instancia_antigua := nombre_de_vegetacion and clave_prop in [
			"arbol_bosque_humedo",
			"flor_azul_bosque_humedo",
			"flor_morada_bosque_humedo",
			"flor_verde_bosque_humedo"
		]
		if not es_vegetacion_bosque and not es_instancia_antigua:
			continue
		if es_vegetacion_bosque and str(prop.get_meta("zona_vegetacion_origen", "")) != TIPO_EXPEDICION_BOSQUE:
			continue
		# Liberación inmediata: el snapshot del WorldEntityManager se toma
		# justo después y no debe incluir los props que pertenecen al Bosque.
		prop.free()


## Abre una escena aislada de entrenamiento conservando Player, HUD e inventario en Main.
func entrar_zona_entrenamiento(path: String, tipo: String) -> bool:
	if _transicionando or _entrenamiento_activo or not is_instance_valid(zona_actual):
		return false
	if not tipo.begins_with("entrenamiento:"):
		push_warning("ZoneManager: tipo de entrenamiento inválido: %s" % tipo)
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		push_warning("ZoneManager: no se encontró Player para iniciar el entrenamiento.")
		return false
	var ruta_origen := str(zona_actual.scene_file_path)
	if ruta_origen.is_empty():
		push_warning("ZoneManager: la zona de origen no tiene una ruta de escena válida.")
		return false
	_entrenamiento_zona_path = ruta_origen
	_entrenamiento_tipo = tipo_actual
	_entrenamiento_posicion = jugador.global_position
	_entrenamiento_estado_zona.clear()
	if zona_actual.has_method("obtener_estado_guardado"):
		var estado_origen: Variant = zona_actual.call("obtener_estado_guardado")
		if estado_origen is Dictionary:
			_entrenamiento_estado_zona = (estado_origen as Dictionary).duplicate(true)
	_entrenamiento_velocidad = Vector2.ZERO
	if jugador is CharacterBody2D:
		_entrenamiento_velocidad = (jugador as CharacterBody2D).velocity
	_entrenamiento_activo = true
	await _cambiar_zona(path, tipo)
	if tipo_actual != tipo or not is_instance_valid(zona_actual):
		_entrenamiento_activo = false
		_entrenamiento_zona_path = ""
		_entrenamiento_tipo = ""
		_entrenamiento_estado_zona.clear()
		return false
	var spawn := zona_actual.get_node_or_null("PlayerSpawn") as Node2D
	if is_instance_valid(spawn):
		jugador.global_position = spawn.global_position
	if jugador is CharacterBody2D:
		(jugador as CharacterBody2D).velocity = Vector2.ZERO
	return true


## Regresa a la zona que abrió la práctica y restaura la posición del jugador.
func salir_zona_entrenamiento() -> bool:
	if not _entrenamiento_activo or _transicionando:
		return false
	var jugador := _obtener_jugador_principal()
	if not is_instance_valid(jugador):
		return false
	var ruta := _entrenamiento_zona_path
	var tipo := _entrenamiento_tipo
	var posicion := _entrenamiento_posicion
	var velocidad := _entrenamiento_velocidad
	_retorno_entrenamiento_estado_zona = _entrenamiento_estado_zona.duplicate(true)
	_entrenamiento_estado_zona.clear()
	_retorno_entrenamiento_pendiente = true
	_retorno_entrenamiento_posicion = posicion
	_retorno_entrenamiento_velocidad = velocidad
	# Main resuelve el spawn al recibir zona_cambiada. Publicar primero la
	# posición y el tipo de origen hace que use el punto exacto de entrada,
	# en lugar del spawn central por defecto de Torres.
	GameState.player_state.position = posicion
	GameState.player_state.position_valida = true
	GameState.world_state.flags["zona_actual_tipo"] = tipo
	await _cambiar_zona(ruta, tipo)
	if tipo_actual != tipo or not is_instance_valid(zona_actual):
		_retorno_entrenamiento_pendiente = false
		return false
	# La zona recién cargada puede terminar de colocar al Player durante su
	# primer frame. Reacquirirlo después de ese frame evita escribir sobre una
	# referencia anterior y dejar al jugador en el spawn central de Torres.
	# Main aplica su spawn de reino y sincroniza la cámara de forma
	# diferida. Esperar esos frames antes de imponer la posición evita que
	# su inicialización vuelva a enviar al jugador a la plaza.
	for _frame in range(3):
		await get_tree().process_frame
	var jugador_restaurado := _obtener_jugador_principal()
	if not is_instance_valid(jugador_restaurado):
		push_warning("ZoneManager: no se encontró Player al restaurar el punto de entrada del entrenamiento.")
		return false
	jugador_restaurado.global_position = posicion
	if jugador_restaurado is CharacterBody2D:
		(jugador_restaurado as CharacterBody2D).velocity = velocidad
	_entrenamiento_activo = false
	_entrenamiento_zona_path = ""
	_entrenamiento_tipo = ""
	return true


func consumir_retorno_entrenamiento() -> Dictionary:
	if not _retorno_entrenamiento_pendiente:
		return {"valido": false}
	_retorno_entrenamiento_pendiente = false
	var estado_zona := _retorno_entrenamiento_estado_zona.duplicate(true)
	_retorno_entrenamiento_estado_zona.clear()
	return {
		"valido": true,
		"posicion": _retorno_entrenamiento_posicion,
		"velocidad": _retorno_entrenamiento_velocidad,
		"estado_zona": estado_zona
	}


func _cambiar_zona(path: String, tipo: String) -> void:
	if _transicionando:
		return
	if tipo_actual == tipo and is_instance_valid(zona_actual):
		return

	var ruta_destino := path.strip_edges()
	if ruta_destino.is_empty() or not ResourceLoader.exists(ruta_destino):
		push_warning("ZoneManager: se rechazó una escena de destino inexistente: '%s'." % ruta_destino)
		return

	_transicionando = true
	# Preparar el destino antes de retirar la zona actual para que un recurso
	# inválido nunca deje al jugador dentro de un contenedor vacío.
	var packed := load(ruta_destino) as PackedScene
	if packed == null:
		push_error("ZoneManager: no se pudo cargar la zona '%s'." % path)
		_transicionando = false
		return

	# Instanciar el destino antes de retirar la zona actual. Una escena que
	# falla al construir no debe dejar al jugador dentro de un contenedor vacío.
	var zona_preparada := packed.instantiate()
	if zona_preparada == null:
		push_error("ZoneManager: no se pudo instanciar la zona '%s'." % path)
		_transicionando = false
		return

	if is_instance_valid(zona_actual):
		# El WorldEntityManager pertenece a la escena de zona y se destruye con
		# ella. Capturar el runtime antes de queue_free conserva sus cambios
		# aunque la transición no venga del menú de viaje multijugador.
		if GarliaMultiplayer.es_servidor_dedicado():
			if not GlobalWorldStore.guardar_desde_runtime():
				push_warning("ZoneManager: se canceló la transición porque no se pudo confirmar el estado global.")
				zona_preparada.free()
				_transicionando = false
				return
		# La vegetación interactiva del Bosque vive en Main/Entities, fuera de
		# la zona. Limpiarla sólo después de superar los pasos que pueden abortar
		# evita perderla si falla la confirmación del estado global.
		if tipo != TIPO_EXPEDICION_BOSQUE:
			_limpiar_vegetacion_global_bosque()
		# Las partidas locales conservan los cambios de criaturas y props por
		# zona antes de destruir el WorldEntityManager. Los servidores dedicados
		# usan GlobalWorldStore y los clientes reciben el estado del servidor.
		if (tipo_actual == TIPO_MUNDO_ABIERTO or tipo_actual == TIPO_EXPEDICION_BOSQUE or tipo_actual == TIPO_EXPEDICION_ABISMO) and not GarliaMultiplayer.es_servidor_dedicado() and not GarliaWorldNetwork.es_cliente_en_mundo_global():
			var world_generator := obtener_world_generator()
			if is_instance_valid(world_generator) and is_instance_valid(world_generator.entity_manager):
				GameState.capturar_estado_entidades_mundo_local(tipo_actual, world_generator.entity_manager)
		if tipo_actual == TIPO_HOGAR and zona_actual.has_method("obtener_estado_guardado"):
			var estado_hogar: Dictionary = zona_actual.call("obtener_estado_guardado")
			var jugador_hogar := _obtener_jugador_principal()
			if is_instance_valid(jugador_hogar):
				estado_hogar["jugador"] = {"x": jugador_hogar.global_position.x, "y": jugador_hogar.global_position.y}
			GameState.world_state.flags["hogar_estado"] = estado_hogar.duplicate(true)
		# El reloj vive dentro de WorldGenerator. Guardamos el calendario antes
		# de descargar Mundo Abierto para que Torres no reinicie día/hora.
		if tipo_actual == TIPO_MUNDO_ABIERTO or tipo_actual == TIPO_EXPEDICION_BOSQUE or tipo_actual == TIPO_EXPEDICION_ABISMO:
			var atmosfera: WorldAtmosphere = zona_actual.get_node_or_null("WorldGenerator/WorldAtmosphere") as WorldAtmosphere
			if is_instance_valid(atmosfera):
				GameState.world_state.flags["tiempo_mundo"] = atmosfera.obtener_estado_guardado().duplicate(true)
		zona_actual.queue_free()
		await zona_actual.tree_exited

	zona_actual = zona_preparada
	zona_actual.name = "ZonaActiva"
	if tipo == TIPO_HOGAR and zona_actual.has_method("cargar_estado_guardado"):
		var estado_hogar_variant: Variant = GameState.world_state.flags.get("hogar_estado", {})
		if not estado_hogar_variant is Dictionary or (estado_hogar_variant as Dictionary).is_empty():
			# En partidas guardadas mientras el jugador estaba dentro de Hogar,
			# GameState conserva la última instantánea genérica de la zona.
			if str(GameState.world_state.flags.get("zona_actual_tipo", "")) == TIPO_HOGAR:
				estado_hogar_variant = GameState.world_state.flags.get("estado_zona_actual", {})
		if estado_hogar_variant is Dictionary:
			zona_actual.call("cargar_estado_guardado", (estado_hogar_variant as Dictionary).duplicate(true))
	add_child(zona_actual)

	# Hogar conserva su propia última posición porque su snapshot también se
	# utiliza al volver desde otras zonas. Consumirla aquí evita reabrir la
	# parcela con el jugador en el spawn genérico cuando el estado global del
	# jugador no contiene una posición válida para esta zona.
	if tipo == TIPO_HOGAR:
		_restaurar_posicion_jugador_hogar()

	if tipo != TIPO_MUNDO_ABIERTO and zona_actual.has_signal("salida_solicitada"):
		var callback := Callable(self, "salir_de_reino_actual")
		if not zona_actual.salida_solicitada.is_connected(callback):
			zona_actual.salida_solicitada.connect(callback)
	if tipo == TIPO_REINO_TORRES and zona_actual.has_signal("destino_viaje_solicitado"):
		var callback_viaje := Callable(self, "_al_solicitar_destino_viaje")
		if not zona_actual.destino_viaje_solicitado.is_connected(callback_viaje):
			zona_actual.destino_viaje_solicitado.connect(callback_viaje)

	tipo_actual = tipo
	_transicionando = false

	zona_cambiada.emit(tipo_actual, zona_actual)
