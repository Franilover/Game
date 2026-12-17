extends Node
class_name NPCScheduleSystem

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const NPC_SCHEDULE_ROUTE_RETRY_SERVICE = preload("res://scripts/world/npc/npc_schedule_route_retry_service.gd")
const NPC_SCHEDULE_INVASION_RULES = preload("res://scripts/world/npc/npc_schedule_invasion_rules.gd")
const NPC_SCHEDULE_INVASION_EVACUATION_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_schedule_invasion_evacuation_service.gd")
const NPC_SCHEDULE_INTERIOR_RULES = preload("res://scripts/world/npc/npc_schedule_interior_rules.gd")
const NPC_SCHEDULE_INTERIOR_ACTIVITY_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_schedule_interior_activity_service.gd")
const NPC_FREE_TIME_DECISION_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_free_time_decision_service.gd")
const NPC_SCHEDULE_FURNITURE_RULES = preload("res://scripts/world/npc/npc_schedule_furniture_rules.gd")
const NPC_SCHEDULE_ECONOMY_SERVICE = preload("res://scripts/world/npc/npc_schedule_economy_service.gd")
const NPC_SCHEDULE_ANIMATION_PRESENTER = preload("res://scripts/world/npc/npc_schedule_animation_presenter.gd")
const NPC_SCHEDULE_OUTDOOR_LEISURE_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_schedule_outdoor_leisure_service.gd")
const NPC_SOCIAL_OBJECTIVE_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_social_objective_service.gd")
const NPC_CASTLE_GATHERING_SERVICE_SCRIPT = preload("res://scripts/world/npc/npc_schedule_castle_gathering_service.gd")
const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")

const INTERVALO_ACTUALIZACION := 0.5
const MAX_MINUTOS_MENTE_POR_TICK := 60
const RADIO_COLISION_NPC := NPC_NAVIGATION_SCRIPT.RADIO_COLISION_NPC
const DISTANCIA_LLEGADA := NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA
const MAX_REINTENTOS_RUTA_POR_RUTINA: int = 5

const METADATOS_RUTINA_TEMPORALES_MUERTE: Array[String] = [
	"acercamiento_social_activo",
	"npc_objetivo_social_reservado_por",
	"rutina_puesto_interior_reservado",
	"rutina_puesto_interior_en_uso",
	"rutina_puesto_interior_inicio_minuto",
	"rutina_puesto_interior_duracion_minutos",
	"rutina_puesto_interior_mueble_posicion",
	"rutina_puesto_interior_ultima_posicion",
	"rutina_puesto_interior_ultimo_progreso_ms",
	"rutina_paseo_interior_activo",
	"rutina_paseo_interior_actividad",
	"rutina_paseo_interior_siguiente",
	"rutina_destino_global",
	"rutina_en_transito",
	"dialogo_rutina_pausada",
	"dialogo_rutina_pausa_minuto"
]

# Coordenadas locales relativas al origen de cada edificio. El destino real
# se sitúa 28 px al sur de este punto, en el umbral de la entrada.
# Se mantienen sincronizadas con ReinoTorres.ENTRADAS y SPRITE_BUILDINGS.
const NPC_SCHEDULE_LOCATION_CATALOG = preload("res://scripts/world/npc/npc_schedule_location_catalog.gd")
const ENTRADAS_INTERIORES: Dictionary = NPC_SCHEDULE_LOCATION_CATALOG.ENTRADAS_INTERIORES
const HOGARES_NPC: Dictionary = NPC_SCHEDULE_LOCATION_CATALOG.HOGARES_NPC
const POSICIONES_PLAZA: Dictionary = NPC_SCHEDULE_LOCATION_CATALOG.POSICIONES_PLAZA
const DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT: Array[Vector2] = NPC_SCHEDULE_LOCATION_CATALOG.DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT
const DESPLAZAMIENTOS_PASEO_EXTERIOR: Dictionary = NPC_SCHEDULE_LOCATION_CATALOG.DESPLAZAMIENTOS_PASEO_EXTERIOR
const POSICIONES: Dictionary = NPC_SCHEDULE_LOCATION_CATALOG.POSICIONES
var _world_atmosphere: WorldAtmosphere = null
var _zone_manager: Node = null
var _relationship_system: RelationshipSystemService = null
var _npc_navigation_system: NPCNavigationSystem = null
var _world_items: GarliaWorldItems = null
var _economy_service: RefCounted = null
var _animation_presenter: RefCounted = null
var _free_time_decision_service: RefCounted = null
var _outdoor_leisure_service: RefCounted = null
var _interior_activity_service: RefCounted = null
var _social_objective_service: RefCounted = null
var _castle_gathering_service: RefCounted = null
var _invasion_evacuation_service: RefCounted = null
var _npc_conversation_system: Node = null
var _zona: Node2D = null
var _tiempo_actualizacion := 0.0
var _ultimo_aviso_evento_comunitario := ""
# Snapshot compartido durante un tick para evitar consultar el SceneTree por cada NPC.
var _npcs_actualizacion: Array = []
var _actualizacion_en_curso := false
var _jugador_actualizacion: Node2D = null
var _tiempo_mundo_actualizacion: Dictionary = {}


## Devuelve la instantánea estable del tick actual o consulta el grupo fuera de él.
## Los sistemas de rutina/social comparten así la misma lista durante una actualización.
static func resolver_destino_reintento(destino_guardado: Variant, destino_respaldo: Vector2) -> Vector2:
	if destino_guardado is Vector2:
		return destino_guardado
	return destino_respaldo


static func ruta_sin_progreso(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int,
	distancia_minima: float = 8.0,
	espera_ms: int = 3500
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.ruta_sin_progreso(
		posicion_actual, ultima_posicion, ahora_ms, ultimo_progreso_ms,
		distancia_minima, espera_ms
	)
static static func reintentos_ruta_agotados(intentos: int) -> bool:
	return NPC_SCHEDULE_ROUTE_RETRY_SERVICE.reintentos_ruta_agotados(intentos)

func _programar_reintento_objetivo_social(npc: Creature, ahora_ms: int) -> bool:
	return NPC_SCHEDULE_ROUTE_RETRY_SERVICE.programar_reintento_objetivo_social(npc, ahora_ms)

func _limpiar_reintento_objetivo_social(npc: Creature) -> void:
	NPC_SCHEDULE_ROUTE_RETRY_SERVICE.limpiar_reintento_objetivo_social(npc)

func _programar_reintento_ruta(npc: Creature, ahora_ms: int, firma: String) -> void:
	NPC_SCHEDULE_ROUTE_RETRY_SERVICE.programar_reintento_ruta(npc, ahora_ms, firma)

func _limpiar_reintentos_ruta(npc: Creature) -> void:
	NPC_SCHEDULE_ROUTE_RETRY_SERVICE.limpiar_reintentos_ruta(npc)

func _obtener_npcs_torres() -> Array:
	if _actualizacion_en_curso:
		return _npcs_actualizacion
	var npcs_activos: Array = []
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			npcs_activos.append(candidato)
	return npcs_activos


## Comparte el estado temporal del tick; fuera de él consulta la fuente de tiempo.
func _obtener_tiempo_actual() -> Dictionary:
	if _actualizacion_en_curso:
		return _tiempo_mundo_actualizacion
	if is_instance_valid(_world_atmosphere):
		return _world_atmosphere.obtener_tiempo()
	return {}


## Congela una rutina interior mientras el jugador conversa con el NPC.
## La ruta y el puesto reservado se conservan; sólo se pausa el reloj de la tarea.
func pausar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_detener_animacion_actividad_interior(npc)
	_detener_animacion_ocio_exterior(npc)
	_limpiar_mirada_ocio_exterior(npc, true)
	# Conserva la orientación propia del NPC para recuperarla al despedirse.
	var direccion_previa := npc.obtener_direccion_visual()
	npc.set_meta("dialogo_direccion_visual_previa", direccion_previa)
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("dialogo_rutina_pausa_minuto", minutos)
	# La conversación es una interacción cara a cara, también si el NPC estaba
	# trabajando dentro de un edificio. No se modifica su posición ni su ruta.
	var jugador := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		npc.mirar_hacia(jugador.global_position)


## Reanuda exactamente la misma tarea. El tiempo dedicado a hablar no cuenta
## como tiempo de trabajo ni hace que el NPC abandone prematuramente su puesto.
func reanudar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minuto_pausa := int(npc.get_meta("dialogo_rutina_pausa_minuto", 0))
	# Si el reloj se retiró durante el diálogo (por ejemplo, al cambiar de zona),
	# no asumir medianoche: eso desplazaría hasta casi un día los anclajes de
	# ocio y de trabajo. Sin hora fiable, la pausa no consume tiempo de rutina.
	var tiene_hora_mundo := tiempo.has("hora_del_dia")
	var minuto_actual := (
		clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
		if tiene_hora_mundo
		else minuto_pausa
	)
	var transcurrido := (
		NPC_SCHEDULE_RULES.calcular_minutos_pausa(minuto_pausa, minuto_actual)
		if tiene_hora_mundo
		else 0
	)
	# La conversación pausa también el bloque de ocio autónomo. Sin desplazar
	# estos anclajes, al despedirse el NPC podría considerar terminada su tarea
	# sólo por el tiempo que pasó hablando con el jugador.
	if npc.has_meta("npc_mind_decision_minuto_inicio"):
		var inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minuto_actual))
		npc.set_meta(
			"npc_mind_decision_minuto_inicio",
			NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(inicio_decision, transcurrido)
		)
	if npc.has_meta("npc_mind_reconsideracion_reintento_minuto"):
		var reintento_decision := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		if reintento_decision >= 0:
			npc.set_meta(
				"npc_mind_reconsideracion_reintento_minuto",
				NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(reintento_decision, transcurrido)
			)
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		var inicio := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minuto_actual))
		npc.set_meta("rutina_puesto_interior_inicio_minuto", posmod(inicio + transcurrido, 1440))
	var direccion_previa: Variant = npc.get_meta("dialogo_direccion_visual_previa", Vector2.DOWN)
	npc.remove_meta("dialogo_rutina_pausada")
	npc.remove_meta("dialogo_rutina_pausa_minuto")
	npc.remove_meta("dialogo_direccion_visual_previa")
	# DialogueSystem pausa el componente CreatureMovement al abrir. La agenda
	# debe quitar esa pausa también cuando ella es quien gestiona el diálogo.
	if npc.is_alive:
		npc.reanudar_movimiento_temporal()
	else:
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_muerto):
			movimiento_muerto.detener()
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		_actualizar_animacion_actividad_interior(npc)
	if direccion_previa is Vector2 and (direccion_previa as Vector2).length_squared() > 0.01:
		npc.mirar_hacia(npc.global_position + (direccion_previa as Vector2) * 100.0)


static func minutos_entre_instantes_dia(minuto_inicio: int, minuto_fin: int) -> int:
	return posmod(minuto_fin - minuto_inicio, 1440)


func _presentador_animacion() -> RefCounted:
	if _animation_presenter == null:
		_animation_presenter = NPC_SCHEDULE_ANIMATION_PRESENTER.new()
		_animation_presenter.call(
			"configurar",
			Callable(self, "_obtener_muebles_por_tokens"),
			Callable(self, "es_ubicacion_hogar"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_jugador_mirada_ocio")
		)
	return _animation_presenter


func _obtener_jugador_mirada_ocio() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _servicio_decision_tiempo_libre() -> RefCounted:
	if not is_instance_valid(_free_time_decision_service):
		_free_time_decision_service = NPC_FREE_TIME_DECISION_SERVICE_SCRIPT.new()
		var callbacks := {
			"resolver_contexto_ocio": Callable(self, "_calcular_contexto_decision_ocio"),
			"filtrar_opciones_alcanzables": Callable(self, "_filtrar_opciones_ocio_alcanzables"),
			"filtrar_opciones_por_tiempo": Callable(self, "_filtrar_opciones_por_tiempo_disponible"),
			"minutos_entre_instantes": Callable(self, "_resolver_minutos_entre_instantes_ocio"),
			"obtener_rasgos": Callable(self, "_resolver_rasgos_personalidad_ocio"),
			"es_ubicacion_hogar": Callable(self, "_resolver_es_ubicacion_hogar_ocio"),
			"obtener_duracion_actividad": Callable(self, "_resolver_duracion_actividad_ocio"),
			"obtener_desplazamiento": Callable(self, "_obtener_desplazamiento_ocio"),
			"obtener_npc_mind": Callable(self, "_obtener_npc_mind_para_ocio")
		}
		_free_time_decision_service.call("configurar", _relationship_system, POSICIONES, callbacks)
	return _free_time_decision_service

func _obtener_npc_mind_para_ocio() -> Node:
	return get_node_or_null("/root/NPCMind")


func _resolver_minutos_entre_instantes_ocio(inicio: int, fin: int) -> int:
	return minutos_entre_instantes_dia(inicio, fin)


func _resolver_rasgos_personalidad_ocio(personalidad: Dictionary) -> Dictionary:
	return obtener_rasgos_personalidad(personalidad)


func _resolver_es_ubicacion_hogar_ocio(ubicacion: String) -> bool:
	return es_ubicacion_hogar(ubicacion)


func _resolver_duracion_actividad_ocio(actividad: String, es_hogar: bool) -> int:
	return obtener_duracion_actividad_interior(actividad, es_hogar)


func _configurar_servicio_economico() -> void:
	if _economy_service == null:
		_economy_service = NPC_SCHEDULE_ECONOMY_SERVICE.new()
	_economy_service.configurar(
		_world_atmosphere,
		_world_items,
		Callable(self, "_clave_fecha_actual"),
		Callable(self, "es_ubicacion_hogar")
	)


func _servicio_reunion_castillo() -> RefCounted:
	if not is_instance_valid(_castle_gathering_service):
		_castle_gathering_service = NPC_CASTLE_GATHERING_SERVICE_SCRIPT.new()
		_castle_gathering_service.call("configurar", {
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"hay_zona_activa": Callable(self, "_hay_zona_activa_reunion_castillo"),
			"obtener_relacion": Callable(self, "_obtener_relacion_vinculo_castillo")
		})
	return _castle_gathering_service


func _hay_zona_activa_reunion_castillo() -> bool:
	return is_instance_valid(_zona)


func _obtener_relacion_vinculo_castillo(personaje_a: String, personaje_b: String) -> Dictionary:
	if is_instance_valid(_relationship_system):
		return _relationship_system.obtener_relacion_entre_npc(personaje_a, personaje_b)
	return RelationshipSystem.obtener_relacion_entre_npc(personaje_a, personaje_b)


func _servicio_evacuacion_invasion() -> RefCounted:
	if not is_instance_valid(_invasion_evacuation_service):
		_invasion_evacuation_service = NPC_SCHEDULE_INVASION_EVACUATION_SERVICE_SCRIPT.new()
		_invasion_evacuation_service.call("configurar", {
			"obtener_zona": Callable(self, "_obtener_zona_evacuacion"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"finalizar_actividad_social": Callable(self, "_finalizar_actividad_social"),
			"obtener_hogar": Callable(self, "_obtener_hogar_evacuacion"),
			"obtener_espera_reintento": Callable(self, "_obtener_espera_reintento_evacuacion"),
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"obtener_tipo_zona_actual": Callable(self, "_obtener_tipo_zona_actual_evacuacion"),
			"aplicar_rutina": Callable(self, "_aplicar_rutina")
		})
	return _invasion_evacuation_service


func _obtener_zona_evacuacion() -> Node:
	return _zona


func _obtener_hogar_evacuacion(nombre_npc: String) -> String:
	return candidatos_hogar_por_identidad(nombre_npc)


func _obtener_espera_reintento_evacuacion(intentos: int, identidad: String) -> int:
	return obtener_espera_reintento_ruta_ms(intentos, identidad)


func _obtener_tipo_zona_actual_evacuacion() -> String:
	if is_instance_valid(_zone_manager) and _zone_manager.has_method("obtener_tipo_actual"):
		return str(_zone_manager.call("obtener_tipo_actual"))
	return ""


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	relationship_system: RelationshipSystemService = null,
	navigation_system: NPCNavigationSystem = null,
	world_items: GarliaWorldItems = null,
	conversation_system: Node = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_relationship_system = relationship_system
	_free_time_decision_service = null
	_npc_navigation_system = navigation_system
	_world_items = world_items
	_npc_conversation_system = conversation_system
	_social_objective_service = null
	_castle_gathering_service = null
	_invasion_evacuation_service = null
	_configurar_servicio_economico()
	if is_instance_valid(_npc_navigation_system):
		if not _npc_navigation_system.malla_reconstruida.is_connected(_reiniciar_rutas_npc_tras_reconstruccion):
			_npc_navigation_system.malla_reconstruida.connect(_reiniciar_rutas_npc_tras_reconstruccion)
	add_to_group("npc_schedule_system")


static func tiene_ubicacion(clave: String) -> bool:
	return POSICIONES.has(clave.strip_edges().to_lower())


## Devuelve el punto exterior real al que debe dirigirse una rutina.
## Los edificios usan el umbral; los espacios abiertos conservan su ancla.
static func obtener_destino_local_ubicacion(clave_ubicacion: String) -> Vector2:
	var clave := clave_ubicacion.strip_edges().to_lower()
	if ENTRADAS_INTERIORES.has(clave):
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		return entrada.get("pos", POSICIONES.get(clave, Vector2.ZERO)) + Vector2(0.0, 28.0)
	return POSICIONES.get(clave, Vector2.ZERO)




static func obtener_posicion_inicial(clave: String) -> Vector2:
	var buscada := clave.strip_edges().to_lower()
	var posicion: Variant = POSICIONES.get(buscada, POSICIONES["plaza"])
	if posicion is Vector2:
		return posicion
	return Vector2.ZERO


static func obtener_clave_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> String:
	var clave := nombre_npc.strip_edges().to_lower()
	var ubicacion := str(HOGARES_NPC.get(clave, ubicacion_respaldo)).strip_edges().to_lower()
	return ubicacion if POSICIONES.has(ubicacion) else "plaza"


## En una vivienda el habitante conserva su puesto durante toda la actividad.
## En edificios públicos puede rotar de estación, pero sólo en intervalos amplios.
static func es_ubicacion_hogar(edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id)
static func obtener_indice_puesto_interior(
	nombre_npc: String,
	edificio_id: String,
	actividad: String,
	minutos: int,
	cantidad_puestos: int
) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_indice_puesto_interior(
		nombre_npc, edificio_id, actividad, minutos, cantidad_puestos
	)
static func obtener_posicion_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> Vector2:
	return obtener_posicion_inicial(obtener_clave_hogar(nombre_npc, ubicacion_respaldo))

## Identifica el lugar físico a partir de la posición local de Torres.
## Para interiores se usa el identificador real del edificio; para exteriores,
## la proximidad a una puerta o al área común. No confunde el destino planeado
## con una llegada efectiva.
static func detectar_ubicacion_cercana(
	posicion_local: Vector2,
	edificio_actual: String = "",
	radio_exterior: float = 96.0
) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		for clave in ENTRADAS_INTERIORES:
			var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
			if str(entrada.get("id", "")).strip_edges().to_lower() == edificio_id:
				return {
					"clave": str(clave),
					"tipo": "interior",
					"distancia": 0.0,
					"confianza": 1.0
				}
		return {}

	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {
			"clave": mejor_clave,
			"tipo": "exterior_edificio",
			"distancia": mejor_distancia,
			"confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)
		}

	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {
			"clave": "plaza",
			"tipo": "espacio_publico",
			"distancia": distancia_plaza,
			"confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)
		}
	return {}


## Evita que dos ubicaciones cercanas alternen por pequeñas variaciones de posición.
## La ubicación anterior sólo se conserva mientras siga dentro de su radio físico;
## nunca mantiene un lugar después de que el NPC realmente se aleja.
static func estabilizar_deteccion_ubicacion(
	posicion_local: Vector2,
	deteccion_actual: Dictionary,
	ubicacion_previa: String,
	margen: float = 18.0
) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual:
		return deteccion_actual
	if not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual

	var entrada: Dictionary = ENTRADAS_INTERIORES[anterior]
	var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
	var distancia_anterior := posicion_local.distance_to(puerta)
	var limite := 96.0
	if distancia_anterior > limite:
		return deteccion_actual
	var distancia_actual := float(deteccion_actual.get("distancia", INF))
	if distancia_anterior > distancia_actual + maxf(margen, 0.0):
		return deteccion_actual
	return {
		"clave": anterior,
		"tipo": "exterior_edificio",
		"distancia": distancia_anterior,
		"confianza": clampf(1.0 - distancia_anterior / limite, 0.0, 1.0)
	}




func actualizar(delta: float = INTERVALO_ACTUALIZACION) -> void:
	_tiempo_actualizacion += delta
	if _tiempo_actualizacion < INTERVALO_ACTUALIZACION:
		return
	_tiempo_actualizacion = 0.0

	if not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		if is_instance_valid(_npc_navigation_system):
			_npc_navigation_system.invalidar()
		_zona = null
		return
	if not is_instance_valid(_world_atmosphere):
		return

	var zona_actual := _zone_manager.obtener_zona_actual() as Node2D
	if not is_instance_valid(zona_actual):
		return
	_zona = zona_actual
	if not is_instance_valid(_npc_navigation_system):
		return
	# El servicio construye y vigila la malla; la agenda sólo continúa cuando
	# la geometría de Torres está lista para calcular rutas.
	if not _npc_navigation_system.actualizar(zona_actual, delta):
		return

	var tiempo := _world_atmosphere.obtener_tiempo()
	if not (tiempo.get("calendario_cargado", false) == true):
		return

	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)

	_npcs_actualizacion.clear()
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			_npcs_actualizacion.append(candidato)
	_registrar_importacion_diaria_harina_saira(_npcs_actualizacion)
	_actualizacion_en_curso = true
	_tiempo_mundo_actualizacion = tiempo
	_jugador_actualizacion = get_tree().get_first_node_in_group("player") as Node2D
	for npc_variant in _npcs_actualizacion:
		if not npc_variant is Creature:
			continue
		var npc := npc_variant as Creature
		if not npc_en_arbol_y_no_eliminado(npc):
			continue
		# Un NPC muerto conserva su instancia para que el estado visual no se
		# confunda con una baja del catálogo, pero nunca debe reanudar rutinas.
		if not npc.is_alive:
			_limpiar_estado_npc_muerto(npc)
			continue
		_registrar_nomina_diaria_npc(npc)
		_actualizar_deteccion_ubicacion(npc)
		_actualizar_mente_npc(npc, minutos, tiempo)
		if bool(npc.get_meta("invasion_evacuando", false)):
			_actualizar_evacuacion_invasion(npc)
			continue
		var es_hora_de_dormir := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
		if es_hora_de_dormir:
			# Las conversaciones ambientales también podían retener al NPC antes
			# de que el planificador aplicara su rutina de regreso al hogar.
			if (npc.get_meta("_conversacion_ambiental_activa", false) == true):
				npc.remove_meta("_conversacion_ambiental_activa")
				var movimiento_nocturno := npc.get_node_or_null("CreatureMovement") as CreatureMovement
				if is_instance_valid(movimiento_nocturno):
					movimiento_nocturno.detener_por_rutina()
				npc.set_meta("rutina_en_transito", false)
				npc.set_meta("rutina_firma", "")
			if (npc.get_meta("actividad_social_activa", false) == true) or (npc.get_meta("acercamiento_social_activo", false) == true):
				_finalizar_actividad_social(npc)
		if _actualizar_actividad_social(npc, delta):
			continue
		if _actualizar_objetivo_social_npc(npc, delta, minutos):
			continue
		# Los NPC exteriores pueden estar ocultos porque el jugador está dentro
		# de otro edificio. Sus horarios siguen avanzando en segundo plano.
		_aplicar_rutina(npc, dia_semana, minutos)
		_actualizar_paseo_ambiental_exterior(npc, minutos)
	_actualizacion_en_curso = false
	_npcs_actualizacion.clear()
	_jugador_actualizacion = null
	_tiempo_mundo_actualizacion.clear()
	_separar_npcs_superpuestos()
	# Si el jugador cargó una partida dentro de un edificio, algunos NPC
	# pueden materializarse después de reconstruir la habitación. Una vez que
	# sus rutinas están actualizadas, incorporar a los que trabajan allí.
	if is_instance_valid(_zona) and _zona.has_method("sincronizar_npcs_del_interior"):
		_zona.call("sincronizar_npcs_del_interior")
	_actualizar_interaccion_panaderia()
	_sincronizar_stock_pan_saira()


## Libera una sola vez las tareas temporales de un habitante que acaba de morir.
## La instancia permanece en escena para su transición visual, pero no puede
## seguir reteniendo a su compañero ni una reserva de puesto.
func _limpiar_estado_npc_muerto(npc: Creature, mind_override: Node = null) -> void:
	if not is_instance_valid(npc) or npc.get_meta("_npc_estado_muerte_limpiado", false):
		return
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if not objetivo.is_empty():
		var mind := mind_override if is_instance_valid(mind_override) else get_node_or_null("/root/NPCMind")
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if is_instance_valid(mind) and mind.has_method("completar_objetivo"):
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		else:
			_liberar_reserva_objetivo_social(npc, str(objetivo.get("objetivo_personaje", "")))
			for clave_objetivo in [
				"npc_objetivo_social", "npc_objetivo_social_tiempo",
				"npc_objetivo_social_espera", "npc_objetivo_social_en_curso",
				"npc_objetivo_social_ultima_posicion", "npc_objetivo_social_ultimo_progreso_ms"
			]:
				npc.remove_meta(clave_objetivo)
			_limpiar_reintento_objetivo_social(npc)
	_finalizar_actividad_social(npc)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		# También liberar la pausa temporal: si la instancia se recicla o revive,
		# no debe heredar el bloqueo del diálogo que precedió a la muerte.
		movimiento.reanudar_temporalmente()
		movimiento.detener()
	for clave in METADATOS_RUTINA_TEMPORALES_MUERTE:
		npc.remove_meta(clave)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("_npc_estado_muerte_limpiado", true)


## Mantiene los métodos de agenda consumidos por el administrador de invasiones.
func iniciar_evacuacion_invasion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	return bool(_servicio_evacuacion_invasion().call(
		"iniciar_evacuacion", npc, candidatos_refugio,
		hay_amenaza_interior, distancia_castillo_maxima
	))


func _actualizar_evacuacion_invasion(npc: Creature) -> void:
	_servicio_evacuacion_invasion().call("actualizar", npc)


func finalizar_evacuacion_invasion() -> void:
	_servicio_evacuacion_invasion().call("finalizar_evacuacion")


## Reserva temporalmente el movimiento de un NPC para que pueda acercarse
## al jugador usando la misma malla AStar de sus rutinas habituales.
func iniciar_acercamiento_social(npc: Creature, jugador: Node2D) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(jugador):
		return false
	if not _navegacion_lista():
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false

	var hacia_npc := jugador.global_position.direction_to(npc.global_position)
	if hacia_npc.length_squared() <= 0.001:
		hacia_npc = Vector2.RIGHT
	var direcciones: Array[Vector2] = [
		hacia_npc,
		Vector2.RIGHT,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.UP,
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized()
	]
	for direccion in direcciones:
		var destino := jugador.global_position + direccion * 48.0
		var ruta := _crear_ruta(npc.global_position, destino)
		if ruta.is_empty():
			continue
		npc.set_meta("acercamiento_social_activo", true)
		movimiento.establecer_ruta(ruta)
		return true
	return false



## Envía temporalmente a un NPC a una actividad cotidiana. Al terminar,
## recupera su rutina desde la posición alcanzada.
func iniciar_actividad_social(npc: Creature, destino_local: Vector2, duracion: float = 5.0) -> bool:
	if not is_instance_valid(npc) or not _navegacion_lista() or not is_instance_valid(_zona):
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false
	var destino_global := _zona.to_global(destino_local)
	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		return false
	npc.set_meta("actividad_social_activa", true)
	npc.set_meta("actividad_social_tiempo", maxf(duracion, 1.0))
	npc.set_meta("actividad_social_destino_global", destino_global)
	npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
	npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	movimiento.establecer_ruta(ruta)
	return true


func _actualizar_actividad_social(npc: Creature, delta: float) -> bool:
	if not (npc.get_meta("actividad_social_activa", false) == true):
		return false
	if _esta_lloviendo_en_posicion(npc.global_position):
		# La actividad al aire libre se interrumpe para que la rutina normal
		# pueda enviarlo a un edificio cercano.
		_finalizar_actividad_social(npc)
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		_finalizar_actividad_social(npc)
		return false
	if actividad_social_bloqueada(npc):
		# El reloj de la actividad se pausa mientras otro sistema controla al NPC.
		# Reiniciar la referencia evita detectar el diálogo/cinemática como atasco.
		npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
		npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
		return true
	var destino_variant: Variant = npc.get_meta("actividad_social_destino_global", null)
	if not destino_variant is Vector2:
		_finalizar_actividad_social(npc)
		return false
	if movimiento.rutina_terminada():
		# Una reconstrucción de navegación o una interrupción puede detener la
		# ruta antes de llegar. No consumir el tiempo de actividad hasta alcanzar
		# realmente el punto reservado.
		if npc.global_position.distance_to(destino_variant) > DISTANCIA_LLEGADA:
			var ruta_reanudada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_reanudada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_reanudada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
			return true
	else:
		var ahora_ms := Time.get_ticks_msec()
		var ultima_posicion_variant: Variant = npc.get_meta(
			"actividad_social_ultima_posicion", npc.global_position
		)
		var ultima_posicion: Vector2 = (
			ultima_posicion_variant if ultima_posicion_variant is Vector2 else npc.global_position
		)
		var ultimo_progreso_ms := int(
			npc.get_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		)
		if npc.global_position.distance_to(ultima_posicion) >= 8.0:
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		elif ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
			var ruta_recalculada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_recalculada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_recalculada)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		return true
	npc.set_meta("rutina_en_transito", false)
	var restante := float(npc.get_meta("actividad_social_tiempo", 5.0)) - maxf(delta, 0.0)
	npc.set_meta("actividad_social_tiempo", restante)
	if restante <= 0.0:
		_finalizar_actividad_social(npc)
	return true


func _finalizar_actividad_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.remove_meta("actividad_social_activa")
	npc.remove_meta("actividad_social_tiempo")
	npc.remove_meta("actividad_social_destino_global")
	npc.remove_meta("actividad_social_ultima_posicion")
	npc.remove_meta("actividad_social_ultimo_progreso_ms")
	npc.remove_meta("acercamiento_social_activo")
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


## Al terminar o cancelar la iniciativa, el NPC retoma su destino canónico
## desde la posición actual, sin perder su horario.
func finalizar_acercamiento_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if not npc.is_alive:
		npc.remove_meta("acercamiento_social_activo")
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_muerto != null:
			movimiento_muerto.reanudar_temporalmente()
			movimiento_muerto.detener_por_rutina()
		return
	npc.remove_meta("acercamiento_social_activo")
	# El diálogo ya reanudó el movimiento temporal. Detener primero la ruta
	# de acercamiento evita que sobreviva si falta contexto para restaurar
	# la rutina canónica (por ejemplo, durante una transición de zona).
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	if not is_instance_valid(_world_atmosphere) or not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres" or not _navegacion_lista():
		return
	var tiempo := _obtener_tiempo_actual()
	if not (tiempo.get("calendario_cargado", false) == true):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_aplicar_rutina(npc, dia_semana, minutos)


func _navegacion_lista() -> bool:
	return is_instance_valid(_npc_navigation_system) and _npc_navigation_system.esta_lista()


func _crear_ruta(origen: Vector2, destino: Vector2) -> PackedVector2Array:
	if not _navegacion_lista():
		return PackedVector2Array()
	return _npc_navigation_system.crear_ruta(origen, destino)


func _reiniciar_rutas_npc_tras_reconstruccion(celdas_modificadas: Array[Vector2] = []) -> void:
	for npc_variant in _obtener_npcs_torres():
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc.is_alive:
			continue
		if bool(npc.get_meta("acercamiento_social_activo", false)):
			continue
		# Un encuentro social que falló al calcular ruta no tiene ruta activa
		# que pueda intersectar celdas. Si la geometría cambió, liberar su
		# backoff para que el objetivo pruebe de nuevo en el siguiente tick.
		var objetivo_social: Variant = npc.get_meta("npc_objetivo_social", {})
		if (
			not celdas_modificadas.is_empty()
			and objetivo_social is Dictionary
			and not (objetivo_social as Dictionary).is_empty()
			and bool(npc.get_meta("npc_objetivo_social_ruta_fallida", false))
		):
			_limpiar_reintento_objetivo_social(npc)
		var ruta_fallida := bool(npc.get_meta("rutina_ruta_fallida", false))
		var en_transito := bool(npc.get_meta("rutina_en_transito", false))
		if not ruta_fallida and not en_transito:
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento == null:
			continue
		# Los destinos fallidos vuelven a probarse cuando cambia la geometría.
		# Una ruta activa sólo se reinicia si uno de sus waypoints pendientes
		# coincide con una celda que cambió de bloqueada a libre o viceversa.
		if en_transito and not ruta_fallida:
			if not movimiento.rutina_ruta_afectada_por_celdas(celdas_modificadas):
				continue
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		npc.remove_meta("rutina_ultima_posicion_vigilada")
		npc.remove_meta("rutina_ultimo_progreso_ms")
		npc.set_meta("rutina_firma", "")
		if bool(npc.get_meta("actividad_social_activa", false)):
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())


func _resolver_rutina_base_y_eventos(
	npc: Creature,
	dia_semana: int,
	minutos: int,
	nombre_para_descanso: String
) -> Dictionary:
	var rutinas_variant: Variant = npc.datos.get("rutinas", [])
	var rutina: Dictionary
	# Elian mantiene la panadería abierta durante la última hora de compras.
	# Es un ajuste local de la simulación: no modifica horarios canónicos en Supabase.
	if nombre_para_descanso == "elian" and rutinas_variant is Array:
		# Sólo se reemplaza el diccionario de cierre; el resto del calendario se comparte en lectura.
		var rutinas_elian: Array = (rutinas_variant as Array).duplicate()
		for indice_rutina in range(rutinas_elian.size()):
			var rutina_variant: Variant = rutinas_elian[indice_rutina]
			if rutina_variant is Dictionary and str(rutina_variant.get("clave", "")) == "cerrar_panaderia":
				var cierre: Dictionary = rutina_variant.duplicate(true)
				cierre["hora_fin"] = "17:00"
				rutinas_elian[indice_rutina] = cierre
		rutinas_variant = rutinas_elian
	# El índice 4 representa el día número 5 del calendario: descanso para
	# todos los NPC con oficio. Los habitantes sin oficio conservan sus rutinas.
	if dia_semana == 4 and (not (npc.get_meta("habitante_sin_oficio", false) == true) or nombre_para_descanso in ["mara", "ivo", "nima"]):
		rutina = _seleccionar_rutina_dia_libre(npc, minutos)
	else:
		rutina = _seleccionar_rutina(rutinas_variant, dia_semana, minutos, npc.get_nombre_visual())

	# La reunión nocturna se añade después como actividad social opcional
	# para grupos disponibles; trabajo, invitaciones y eventos conservan prioridad.
	# Las rutinas de trabajo y los horarios canónicos permanecen intactos.
	# Sólo se matizan los momentos libres con actividades propias.
	rutina = _aplicar_variacion_tiempo_libre(npc, rutina, dia_semana, minutos)

	# Una invitación aceptada ocupa únicamente una franja libre del día acordado.
	var invitacion := _obtener_rutina_invitacion(npc, rutina, minutos)
	if not invitacion.is_empty():
		rutina = invitacion

	# Los acontecimientos comunitarios sólo ocupan horas libres o días de
	# descanso. Nunca desplazan a un NPC de su trabajo, guardia o investigación.
	var evento_comunitario: Dictionary = _obtener_evento_comunitario(dia_semana, minutos)
	if not evento_comunitario.is_empty() and _puede_participar_en_evento(rutina):
		var clave_evento := str(evento_comunitario.get("clave", ""))
		var desplazamiento_evento := _obtener_desplazamiento_evento(
			npc.get_nombre_visual(), clave_evento
		)
		rutina = {
			"clave": clave_evento,
			"ubicacion_clave": "plaza",
			"actividad_clave": str(evento_comunitario.get("actividad", "participar_en_evento")),
			"variacion_posicion": desplazamiento_evento,
			"activo": true
		}
		npc.set_meta("evento_comunitario_actual", clave_evento)
		npc.set_meta("evento_comunitario_datos", evento_comunitario.duplicate(true))
		_notificar_evento_comunitario(evento_comunitario)
	else:
		npc.set_meta("evento_comunitario_actual", "")
		npc.remove_meta("evento_comunitario_datos")

	# El encuentro de tres sólo puede usar tiempo libre que no esté reservado
	# por invitaciones ni acontecimientos comunitarios.
	var encuentro_trio := _obtener_rutina_encuentro_trio(
		npc, dia_semana, minutos, rutina, evento_comunitario
	)
	if not encuentro_trio.is_empty():
		rutina = encuentro_trio

	return {
		"rutinas": rutinas_variant,
		"rutina": rutina,
		"evento_comunitario": evento_comunitario
	}


func _aplicar_rutina(npc: Creature, dia_semana: int, minutos: int) -> void:
	# La conversación con el jugador congela la agenda completa, no sólo el
	# movimiento. Evita que un cambio de horario saque al NPC de su tarea
	# mientras el diálogo sigue abierto.
	if npc.get_meta("dialogo_rutina_pausada", false):
		return
	var horario_nocturno := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
	if horario_nocturno and ((npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true)):
		# Cancela acercamientos y charlas iniciadas antes de la hora de dormir.
		_finalizar_actividad_social(npc)
	elif (npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true):
		return
	var nombre_para_descanso := npc.get_nombre_visual().strip_edges().to_lower()
	var hogar_respaldo := obtener_clave_hogar(nombre_para_descanso, "plaza")
	var seleccion_rutina := _resolver_rutina_base_y_eventos(
		npc, dia_semana, minutos, nombre_para_descanso
	)
	var rutinas_variant: Variant = seleccion_rutina.get("rutinas", [])
	var rutina: Dictionary = seleccion_rutina.get("rutina", {})
	var evento_comunitario: Dictionary = seleccion_rutina.get("evento_comunitario", {})

	# En horario comercial, algunos vecinos cubren puestos por turnos.
	# Los trabajos esenciales y los eventos comunitarios conservan prioridad.
	rutina = _aplicar_turno_comercio_rotativo(npc, rutina, dia_semana, minutos)

	var nombre_npc := nombre_para_descanso
	if nombre_npc in ["abel", "liam"] and (not rutinas_variant is Array or (rutinas_variant as Array).is_empty()) and dia_semana != 4:
		rutina = _seleccionar_rutina_respaldo_castillo(minutos)

	# Prioridad nocturna global: ninguna rutina de ocio, evento comunitario,
	# invitación o encuentro puede concentrar habitantes en la plaza/castillo.
	# Cada NPC vuelve a su hogar para dormir; los turnos laborales explícitos
	# se mantienen únicamente si están marcados como trabajo/guardia.
	if horario_nocturno:
		var actividad_previa := str(rutina.get("actividad_clave", "")).strip_edges().to_lower()
		var es_turno_esencial := (
			actividad_previa.contains("trabaj")
			or actividad_previa.contains("guard")
			or actividad_previa.contains("vigilar")
			or actividad_previa.contains("investig")
		)
		if not es_turno_esencial:
			var hogar_nocturno := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
			if not POSICIONES.has(hogar_nocturno):
				hogar_nocturno = hogar_respaldo
			rutina = {
				"clave": "dormir_en_hogar",
				"ubicacion_clave": hogar_nocturno,
				"actividad_clave": "dormir"
			}
			npc.set_meta("evento_comunitario_actual", "")
			npc.remove_meta("evento_comunitario_datos")

	# Las reuniones nocturnas automáticas están desactivadas: al llegar la noche,
	# los habitantes libres deben regresar a sus hogares para dormir.

	var ubicacion_respaldo := str(npc.datos.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	var hogar := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
	if not POSICIONES.has(hogar):
		hogar = hogar_respaldo
	var esta_en_horario := not rutina.is_empty()
	if rutinas_variant is Array and (rutinas_variant as Array).is_empty() and nombre_npc not in ["abel", "liam"] and dia_semana != 4:
		var firma_aviso := "rutinas_vacias:" + nombre_npc
		if str(npc.get_meta("rutina_error_firma", "")) != firma_aviso:
			push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no recibió rutinas desde WorldData; ubicación de trabajo=" + ubicacion_respaldo + ". No se confundirá ese campo con su hogar.")
			npc.set_meta("rutina_error_firma", firma_aviso)
	var clave_rutina := str(rutina.get("clave", "regreso_hogar")).strip_edges()
	if clave_rutina != "reunion_nocturna_castillo":
		for clave_social_castillo in [
			"grupo_social_castillo_id", "grupo_social_castillo_nombres",
			"puesto_social_castillo", "reunion_castillo_fase",
			"reunion_castillo_firma_asistentes", "reunion_castillo_dia"
		]:
			npc.remove_meta(clave_social_castillo)
	var ubicacion := str(rutina.get("ubicacion_clave", hogar)).strip_edges().to_lower()
	var actividad := str(rutina.get("actividad_clave", "volver_a_casa" if not esta_en_horario else "descansar")).strip_edges()
	if actividad.is_empty():
		actividad = "descansar"
	# Cuando termina el horario y no hay una actividad especial, cada habitante
	# regresa a su hogar al comenzar la noche. Las reuniones, invitaciones y
	# turnos activos conservan prioridad porque ya producen una rutina propia.
	if not esta_en_horario and horario_nocturno:
		clave_rutina = "dormir_en_hogar"
		ubicacion = hogar
		actividad = "dormir"
	# Ivo sólo va a comprar pan si Elian tiene turno en la panadería en
	# este mismo tramo. Si no coincide, aprovecha ese rato en la plaza.
	if nombre_npc == "ivo" and ubicacion == "panaderia" and not _el_npc_tiene_rutina_en_ubicacion("elian", "panaderia", dia_semana, minutos):
		clave_rutina = "ivo_paseo_sin_panadero"
		ubicacion = "plaza"
		actividad = "pasear_y_saludar"
		rutina["actividad_clave"] = actividad
		rutina["variacion_posicion"] = Vector2(18.0, 132.0)

	# Conserva la actividad relevante para los diálogos de la reunión nocturna.
	var tiempo_resumen: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	_actualizar_resumen_diario_reunion(npc, tiempo_resumen, clave_rutina, actividad, ubicacion)

	if ubicacion.is_empty() or ubicacion == "null" or not POSICIONES.has(ubicacion):
		ubicacion = hogar

	var contexto_clima := _ajustar_rutina_por_clima(
		npc, clave_rutina, ubicacion, actividad, hogar, esta_en_horario
	)
	clave_rutina = str(contexto_clima.get("clave_rutina", clave_rutina))
	ubicacion = str(contexto_clima.get("ubicacion", ubicacion))
	actividad = str(contexto_clima.get("actividad", actividad))
	esta_en_horario = bool(contexto_clima.get("esta_en_horario", esta_en_horario))

	var firma_anterior := str(npc.get_meta("rutina_firma", ""))
	var firma_diagnostico := str(npc.get_meta("rutina_diagnostico", ""))
	var diagnostico_actual := "%s|%s|%s|%d" % [clave_rutina, ubicacion, actividad, dia_semana]
	if firma_diagnostico != diagnostico_actual:
		npc.set_meta("rutina_diagnostico", diagnostico_actual)
	var variacion_posicion: Vector2 = rutina.get("variacion_posicion", Vector2.ZERO)
	var firma_nueva := clave_rutina + "|" + ubicacion + "|" + actividad + "|" + str(variacion_posicion)
	if firma_anterior != firma_nueva:
		if not _esperar_desfase_cambio_rutina(npc, firma_nueva):
			return
		npc.remove_meta("rutina_destino_alcanzado")
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.remove_meta("rutina_paseo_exterior_siguiente")
		_limpiar_reintentos_ruta(npc)
	var edificio_variant: Variant = ENTRADAS_INTERIORES.get(ubicacion, {})
	var edificio: Dictionary = edificio_variant if edificio_variant is Dictionary else {}
	var edificio_id := str(edificio.get("id", ""))
	var esta_dentro: bool = npc.get_meta("rutina_en_edificio", false) == true
	var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))

	# Si cambió de destino mientras estaba dentro, sale desde la puerta antes
	# de comenzar la nueva ruta. El nodo sigue siendo la misma instancia.
	if esta_dentro and edificio_id != edificio_actual:
		_salir_de_edificio_para_cambiar_rutina(npc, edificio_actual)

	# Si la actividad cambia pero sigue en el mismo edificio, permanece dentro.
	# Durante la reunión nocturna, además rota entre pequeños grupos del salón.
	if esta_dentro and edificio_id == edificio_actual:
		_actualizar_rutina_interior(npc, edificio_actual, minutos, actividad)
		npc.set_meta("actividad_actual", actividad)
		_actualizar_animacion_actividad_interior(npc)
		if clave_rutina == "reunion_nocturna_castillo":
			_actualizar_movimiento_reunion_castillo(npc, minutos)
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
			npc.set_meta("rutina_en_transito", false)
			npc.remove_meta("viajando")
		else:
			npc.datos["actividad_actual"] = actividad
		npc.set_meta("rutina_firma", firma_nueva)
		npc.set_meta("rutina_actual", clave_rutina)
		npc.set_meta("rutina_ubicacion", ubicacion)
		npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
		npc.set_meta("rutina_edificio_objetivo", edificio_id)
		return

	if firma_anterior == firma_nueva:
		_actualizar_ruta_existente(
			npc, firma_nueva, ubicacion, edificio, edificio_id, esta_dentro
		)
		return
	var destino_local := _resolver_destino_rutina_local_actual(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	var destino_global := _zona.to_global(destino_local)
	if clave_rutina.begins_with("encuentro_trio_"):
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 7 + posmod(hash(npc.get_nombre_visual()), 5), 1440))
	if ubicacion == "plaza":
		npc.set_meta("rutina_ancla_ocio", destino_global)
	else:
		npc.remove_meta("rutina_ancla_ocio")
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no tiene CreatureMovement.")
		return

	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		var ruta := _crear_ruta(npc.global_position, destino_global)
		npc.set_meta("rutina_destino_global", destino_global)
		if ruta.is_empty():
			if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
				push_warning("NPCScheduleSystem: no se encontró una ruta transitable para " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará.")
				npc.set_meta("rutina_error_firma", firma_nueva)
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_firma", firma_nueva)
			_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
			npc.set_meta("rutina_en_transito", false)
			return
		npc.set_meta("rutina_error_firma", "")
		npc.set_meta("rutina_ruta_fallida", false)
		npc.remove_meta("rutina_ruta_reintento_ms")
		npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
		npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
		movimiento.establecer_ruta(ruta)
		npc.set_meta("rutina_en_transito", true)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)

	npc.set_meta("rutina_firma", firma_nueva)
	npc.set_meta("rutina_actual", clave_rutina)
	npc.set_meta("rutina_ubicacion", ubicacion)
	npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
	npc.set_meta("rutina_edificio_objetivo", edificio_id)
	npc.datos["actividad_actual"] = actividad
	# La observación se intenta después de resolver el desplazamiento y actualizar
	# la rutina; así sólo cuenta cuando el NPC ya llegó al punto del evento.
	if (
		not evento_comunitario.is_empty()
		and str(rutina.get("clave", "")) == str(evento_comunitario.get("clave", ""))
	):
		_registrar_observacion_evento_comunitario(npc, evento_comunitario)




## Ajusta actividades exteriores y refugios según el clima actual.
func _ajustar_rutina_por_clima(
	npc: Creature,
	clave_rutina: String,
	ubicacion: String,
	actividad: String,
	hogar: String,
	esta_en_horario: bool
) -> Dictionary:
	# Los NPC que ya están dentro o cuyo trabajo ocurre en un edificio continúan allí.
	var clima_lluvioso := _esta_lloviendo_en_posicion(npc.global_position)
	var esta_en_edificio: bool = npc.get_meta("rutina_en_edificio", false) == true
	if not clima_lluvioso:
		npc.remove_meta("refugio_lluvia_clave")
		npc.remove_meta("reaccion_climatica")
	elif esta_en_edificio and clave_rutina != "reunion_nocturna_castillo":
		# Si ya encontró techo, permanece allí mientras siga lloviendo,
		# aunque su horario habitual indique una actividad exterior.
		var edificio_actual_meta := str(npc.get_meta("rutina_edificio_id", ""))
		for clave_refugio_variant in ENTRADAS_INTERIORES:
			var entrada_refugio: Dictionary = ENTRADAS_INTERIORES[clave_refugio_variant]
			if str(entrada_refugio.get("id", "")) == edificio_actual_meta:
				ubicacion = str(clave_refugio_variant)
				actividad = "resguardarse_de_la_lluvia"
				clave_rutina = "refugio_lluvia"
				esta_en_horario = true
				npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
				break
	elif clave_rutina != "reunion_nocturna_castillo" and not ENTRADAS_INTERIORES.has(ubicacion):
		var refugio_guardado := str(npc.get_meta("refugio_lluvia_clave", "")).strip_edges()
		var refugio := refugio_guardado if ENTRADAS_INTERIORES.has(refugio_guardado) else _seleccionar_refugio_lluvia(npc, hogar)
		if not refugio.is_empty():
			npc.set_meta("refugio_lluvia_clave", refugio)
			npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
			ubicacion = refugio
			actividad = "resguardarse_de_la_lluvia"
			clave_rutina = "refugio_lluvia"
			esta_en_horario = true
	return {
		"clave_rutina": clave_rutina,
		"ubicacion": ubicacion,
		"actividad": actividad,
		"esta_en_horario": esta_en_horario
	}


func _actualizar_ruta_existente(
	npc: Creature,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String,
	esta_dentro: bool
) -> void:
	if esta_dentro:
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return

	if movimiento.rutina_terminada():
		_resolver_llegada_rutina(npc, movimiento, edificio_id)
	elif movimiento.rutina_en_ejecucion():
		_vigilar_progreso_ruta_npc(npc, movimiento, firma_nueva, ubicacion)
	else:
		_reintentar_ruta_existente(
			npc, movimiento, firma_nueva, ubicacion, edificio, edificio_id
		)


func _resolver_llegada_rutina(
	npc: Creature,
	movimiento: CreatureMovement,
	edificio_id: String
) -> void:
	var destino: Variant = npc.get_meta("rutina_destino_global", null)
	if ha_llegado_a_destino(npc.global_position, destino):
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	# En exteriores basta con alcanzar el umbral; no recalcular AStar para
	# perseguir un punto exacto que ya está dentro de la tolerancia.
	movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_destino_alcanzado", true)
	_limpiar_reintentos_ruta(npc)
	for clave in [
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados"
	]:
		npc.remove_meta(clave)


func _vigilar_progreso_ruta_npc(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String
) -> void:
	npc.set_meta("rutina_en_transito", true)
	var movimiento_bloqueado: bool = (
		npc.get_meta("conversacion_npc_bloqueada", false) == true
		or npc.get_meta("dialogo_rutina_pausada", false) == true
		or npc.get_meta("_conversacion_ambiental_activa", false) == true
		or npc.get_meta("cinematica_npc_activa", false) == true
	)
	var ahora_ms := Time.get_ticks_msec()
	if movimiento_bloqueado:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return

	var cediendo_paso: bool = npc.get_meta("rutina_cediendo_paso", false) == true
	var inicio_cesion_ms := int(npc.get_meta("rutina_cediendo_paso_desde_ms", ahora_ms))
	if cediendo_paso and ahora_ms - inicio_cesion_ms < 4500:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return
	if cediendo_paso:
		npc.remove_meta("rutina_cediendo_paso")
		npc.remove_meta("rutina_cediendo_paso_desde_ms")

	var ultima_posicion_variant: Variant = npc.get_meta(
		"rutina_ultima_posicion_vigilada", npc.global_position
	)
	var ultima_posicion: Vector2 = (
		ultima_posicion_variant
		if ultima_posicion_variant is Vector2
		else npc.global_position
	)
	var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", ahora_ms))
	if ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms
	):
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_programar_reintento_ruta(npc, ahora_ms, firma_nueva)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		if str(npc.get_meta("rutina_atasco_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: ruta bloqueada para "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se recalculará."
			)
			npc.set_meta("rutina_atasco_firma", firma_nueva)
	elif npc.global_position.distance_to(ultima_posicion) >= 8.0:
		_limpiar_reintentos_ruta(npc)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)

	# Mantener el cuerpo activo permite reanudar tras diálogos y transiciones.
	npc.set_process(true)
	npc.set_physics_process(true)


func _actualizar_marca_progreso_ruta(npc: Creature, ahora_ms: int) -> void:
	npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
	npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)


func _reintentar_ruta_existente(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String
) -> void:
	var ruta_fallida: bool = npc.get_meta("rutina_ruta_fallida", false) == true
	var reintentos_agotados: bool = npc.get_meta("rutina_ruta_reintentos_agotados", false) == true
	var reintento_en := int(npc.get_meta("rutina_ruta_reintento_ms", 0))
	if ruta_fallida and reintentos_agotados:
		_reconsiderar_destino_ocio_fallido(npc)
		return
	if ruta_fallida and Time.get_ticks_msec() < reintento_en:
		return

	var destino_guardado: Variant = npc.get_meta("rutina_destino_global", null)
	var destino_reintento: Vector2 = (
		edificio.get("pos", POSICIONES[ubicacion]) + Vector2(0.0, 28.0)
	)
	var destino_respaldo := _zona.to_global(destino_reintento)
	var destino_global := resolver_destino_reintento(destino_guardado, destino_respaldo)
	if npc.global_position.distance_to(destino_global) <= DISTANCIA_LLEGADA:
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
		if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: no se pudo reanudar la ruta de "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará."
			)
			npc.set_meta("rutina_error_firma", firma_nueva)
		return

	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_ruta_fallida", false)
	npc.remove_meta("rutina_ruta_reintento_ms")
	_actualizar_marca_progreso_ruta(npc, Time.get_ticks_msec())
	npc.set_meta("rutina_error_firma", "")


func _reconsiderar_destino_ocio_fallido(npc: Creature) -> void:
	var clave_rutina := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var es_ocio := clave_rutina.begins_with("ocio_") or clave_rutina.begins_with("dia_libre")
	var actividad := str(npc.get_meta("npc_mind_actividad", "")).strip_edges()
	var destino := str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var decision_key := str(npc.get_meta("npc_mind_decision_key", ""))
	if not es_ocio or actividad.is_empty() or destino.is_empty() or decision_key.is_empty():
		return

	var ya_registrado := (
		str(npc.get_meta("npc_mind_ocio_destino_fallido", "")) == destino
		and str(npc.get_meta("npc_mind_ocio_destino_fallido_key", "")) == decision_key
	)
	if ya_registrado:
		return
	npc.set_meta("npc_mind_ocio_destino_fallido", destino)
	npc.set_meta("npc_mind_ocio_destino_fallido_key", decision_key)
	npc.set_meta("npc_mind_reconsideracion_pendiente", true)


## Resuelve el punto local de llegada sin modificar la rutina ni al NPC.
## Las posiciones de puerta y plaza se mantienen estables entre actualizaciones.
static func _resolver_destino_rutina_local(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino_local: Vector2 = obtener_destino_local_ubicacion(ubicacion)
	var hogar_variant: Variant = npc.datos.get("posicion_hogar_local", null)
	if not esta_en_horario and hogar_variant is Vector2:
		destino_local = hogar_variant
	elif not str(edificio.get("id", "")).is_empty():
		# Mantener la misma coordenada que la validación de alcanzabilidad.
		destino_local = obtener_destino_local_ubicacion(ubicacion)

	if ubicacion != "plaza":
		return destino_local
	var posicion_absoluta_variant: Variant = rutina.get("posicion_absoluta_plaza", null)
	if posicion_absoluta_variant is Vector2:
		return posicion_absoluta_variant

	var nombre_plaza := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_plaza: Vector2
	if POSICIONES_PLAZA.has(nombre_plaza):
		posicion_plaza = POSICIONES_PLAZA[nombre_plaza]
	else:
		# Los NPC adicionales se distribuyen alrededor del perímetro.
		var indice_perimetro := posmod(hash(nombre_plaza), 12)
		var angulo_perimetro := TAU * float(indice_perimetro) / 12.0
		posicion_plaza = Vector2(cos(angulo_perimetro) * 118.0, sin(angulo_perimetro) * 118.0)
	return destino_local + posicion_plaza + variacion_posicion


## Variante de runtime: la escena de Torres es la fuente de verdad de las puertas.
func _resolver_destino_rutina_local_actual(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino := _resolver_destino_rutina_local(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	if ubicacion == "plaza" or not is_instance_valid(_zona):
		return destino
	if _zona.has_method("obtener_destino_rutina_local"):
		var destino_escena: Variant = _zona.call("obtener_destino_rutina_local", ubicacion)
		if destino_escena is Vector2 and destino_escena != Vector2.ZERO:
			return destino_escena
	return destino


## Las comidas sólo usan sillas/asientos que formen parte de un comedor real.
## Se calcula al elegir puesto (no por frame) y se reutiliza el mobiliario existente.
static func _es_actividad_comida(actividad: String) -> bool:
	return NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(actividad)


static func _obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_asientos_junto_a_mesa(contenedor)


static func _obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_muebles_por_tokens(contenedor, tokens)


## Devuelve al exterior un NPC cuando su siguiente rutina apunta a otro edificio.
## Conserva el estado de interior activo: si el jugador sigue dentro, el NPC permanece oculto.
func _salir_de_edificio_para_cambiar_rutina(npc: Creature, edificio_actual: String) -> void:
	_detener_animacion_actividad_interior(npc)
	# La salida por cambio de horario invalida cualquier actividad, reserva o
	# ruta interior, aunque el indicador principal se haya perdido antes.
	_detener_paseo_interior(npc, true)
	for clave_ruta in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms"
	]:
		npc.remove_meta(clave_ruta)
	if is_instance_valid(_zona) and _zona.has_method("sacar_npc_del_interior"):
		_zona.call("sacar_npc_del_interior", npc)
	if (
		is_instance_valid(_zona)
		and not (_zona.get("_interior_activo") == true)
		and _zona.has_method("restaurar_colision_npc")
	):
		_zona.call("restaurar_colision_npc", npc)
	# ReinoTorres ya devuelve al NPC a la posición exacta de su puerta.
	# No recalcularla aquí: el catálogo de puertas del mundo es la fuente única.
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_edificio_id", "")
	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))


## Conserva la última actividad significativa para los recuerdos de la reunión.
func _actualizar_resumen_diario_reunion(
	npc: Creature,
	tiempo: Dictionary,
	clave_rutina: String,
	actividad: String,
	ubicacion: String
) -> void:
	var dia_resumen := "%s:%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	if str(npc.get_meta("resumen_dia_reunion_clave", "")) != dia_resumen:
		npc.set_meta("resumen_dia_reunion_clave", dia_resumen)
		npc.set_meta("resumen_dia_reunion_actividad", "")
		npc.set_meta("resumen_dia_reunion_rutina", "")
		npc.set_meta("resumen_dia_reunion_ubicacion", "")
	if clave_rutina != "reunion_nocturna_castillo":
		var actividad_resumen := actividad.strip_edges().to_lower()
		var es_descanso := (
			actividad_resumen.is_empty()
			or actividad_resumen.contains("descans")
			or actividad_resumen.contains("dorm")
			or actividad_resumen.contains("volver")
		)
		if not es_descanso:
			npc.set_meta("resumen_dia_reunion_actividad", actividad)
			npc.set_meta("resumen_dia_reunion_rutina", clave_rutina)
			npc.set_meta("resumen_dia_reunion_ubicacion", ubicacion)
	elif str(npc.get_meta("resumen_dia_reunion_actividad", "")).strip_edges().is_empty():
		npc.set_meta("resumen_dia_reunion_actividad", str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))))
		npc.set_meta("resumen_dia_reunion_rutina", str(npc.get_meta("rutina_actual", "")))
		npc.set_meta("resumen_dia_reunion_ubicacion", str(npc.get_meta("rutina_ubicacion", "")))


## Delega la distribución de asistentes en el servicio social del castillo.
func _actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	_servicio_reunion_castillo().call("actualizar_movimiento_reunion_castillo", npc, minutos)


func _formar_grupos_sociales_castillo(habitantes: Array[Creature]) -> Array:
	var grupos_variant: Variant = _servicio_reunion_castillo().call("formar_grupos_sociales", habitantes)
	return grupos_variant as Array if grupos_variant is Array else []


func _puntuacion_vinculo_castillo(a: Creature, b: Creature) -> float:
	return float(_servicio_reunion_castillo().call("puntuacion_vinculo", a, b))


func _esta_lloviendo_en_posicion(posicion: Vector2) -> bool:
	if not is_instance_valid(_world_atmosphere):
		return false
	var sistema := _world_atmosphere.get_node_or_null("ClimateSystem")
	if sistema == null or not sistema.has_method("obtener_estado_para_posicion"):
		return false
	var estado_variant: Variant = sistema.call("obtener_estado_para_posicion", posicion, "")
	if not estado_variant is Dictionary:
		return false
	var clima_variant: Variant = (estado_variant as Dictionary).get("clima", {})
	if not clima_variant is Dictionary:
		return false
	var clima := clima_variant as Dictionary
	var tipo := str(clima.get("tipo", "despejado"))
	return tipo in ["lluvia", "tormenta"] and float(clima.get("precipitacion", 0.0)) >= 0.18


func _seleccionar_refugio_lluvia(npc: Creature, hogar: String) -> String:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return ""
	var mejor_clave := ""
	var mejor_puntuacion := INF
	for clave_variant in ENTRADAS_INTERIORES.keys():
		var clave := str(clave_variant)
		var entrada_variant: Variant = ENTRADAS_INTERIORES.get(clave, {})
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var posicion_local: Vector2 = entrada.get("pos", Vector2.ZERO)
		var distancia := npc.global_position.distance_to(_zona.to_global(posicion_local + Vector2(0.0, 28.0)))
		# Su propia casa tiene preferencia moderada, sin obligarlo a cruzar
		# todo el pueblo cuando hay un refugio cercano.
		var puntuacion := distancia * (0.78 if clave == hogar else 1.0)
		if puntuacion < mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor_clave = clave
	return mejor_clave


func _registrar_compra_habitante(npc: Creature, edificio_id: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_compra_habitante(npc, edificio_id)
func _registrar_nomina_diaria_npc(npc: Creature) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_nomina_diaria_npc(npc)
func _registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_consumo_pan_habitante(npc, edificio_id, actividad)
func _el_npc_tiene_rutina_en_ubicacion(nombre_buscado: String, ubicacion_buscada: String, _dia_semana: int, _minutos: int) -> bool:
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato.get_nombre_visual().strip_edges().to_lower() != nombre_buscado:
			continue
		# Para sincronizar una compra compartida exigimos presencia física,
		# no basta con que el horario diga que el NPC va camino al local.
		return (candidato.get_meta("rutina_en_edificio", false) == true) and str(candidato.get_meta("rutina_edificio_id", "")) == ubicacion_buscada
	return false


func _buscar_npc_por_nombre(nombre_buscado: String) -> Creature:
	for candidato_variant in _obtener_npcs_torres():
		if candidato_variant is Creature and npc_en_arbol_y_no_eliminado(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.is_alive and candidato.get_nombre_visual().strip_edges().to_lower() == nombre_buscado:
				return candidato
	return null


## Cuando Ivo y Elian coinciden realmente dentro de la panadería, se anima
## una interacción ambiental discreta. No se crea ninguna copia ni se fuerza
## a ninguno a cambiar su horario.
## Reunión ocasional de Mara, Ivo y Nima. Sólo ocurre cuando la historia y
## los tres vínculos individuales ya justifican que compartan tiempo.
func _obtener_rutina_encuentro_trio(
	npc_actual: Creature,
	dia_semana: int,
	minutos: int,
	rutina_actual: Dictionary,
	evento_comunitario: Dictionary
) -> Dictionary:
	if minutos < 1020 or minutos >= 1140 or not is_instance_valid(_relationship_system):
		return {}
	if not evento_comunitario.is_empty():
		return {}
	var nombres: Array[String] = ["mara", "ivo", "nima"]
	if npc_actual.get_nombre_visual().strip_edges().to_lower() not in nombres:
		return {}
	var progreso: Dictionary = {}
	if GameState.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_variant is Dictionary:
			progreso = progreso_variant
	# Resuelve los tres participantes en un solo recorrido del grupo.
	# Se conserva el primer NPC válido encontrado para cada nombre, igual que
	# _buscar_npc_por_nombre(), y después se valida su estado de vida.
	var participantes: Dictionary = {}
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato in nombres and not participantes.has(nombre_candidato):
			participantes[nombre_candidato] = candidato
	for nombre in nombres:
		var participante: Creature = participantes.get(nombre) as Creature
		if not is_instance_valid(participante) or not participante.is_alive:
			return {}
	var pares: Array[Array] = [["mara", "ivo"], ["mara", "nima"], ["ivo", "nima"]]
	var relaciones: Array[Dictionary] = []
	for par in pares:
		var a := participantes[str(par[0])] as Creature
		var b := participantes[str(par[1])] as Creature
		relaciones.append(_relationship_system.obtener_relacion_entre_npc(
			a.get_personaje_game_id(), b.get_personaje_game_id()
		))
	if not NPC_SCHEDULE_RULES.cumple_requisitos_encuentro_trio(progreso, relaciones):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	var anio := int(tiempo.get("anio", 0))
	var semana := int((int(tiempo.get("dia", 1)) - 1) / 5)
	# Busca primero los días en que los tres tienen tiempo libre real. Luego
	# elige uno de forma estable para esa semana, sin interrumpir sus oficios.
	var dias_disponibles: Array[int] = []
	for dia_candidato in range(5):
		# El quinto día ya tiene mercado y comida comunitaria en esta franja;
		# no se debe elegir como fecha para una reunión privada del trío.
		if dia_candidato == 4:
			continue
		var todos_libres := true
		for nombre in nombres:
			var participante := participantes[nombre] as Creature
			var base: Dictionary
			var lista: Variant = participante.datos.get("rutinas", [])
			base = _seleccionar_rutina(lista, dia_candidato, minutos, participante.get_nombre_visual())
			if not _puede_participar_en_evento(base):
				todos_libres = false
				break
		if todos_libres:
			dias_disponibles.append(dia_candidato)
	if dias_disponibles.is_empty():
		return {}
	var indice_dia := posmod(hash("mara_ivo_nima|" + str(anio) + "|" + str(semana)), dias_disponibles.size())
	var dia_elegido := dias_disponibles[indice_dia]
	if dia_semana != dia_elegido or not _puede_participar_en_evento(rutina_actual):
		return {}
	# Comprueba las invitaciones de los tres sin aplicar efectos secundarios.
	# La evaluación de disponibilidad no debe caducar ni guardar invitaciones.
	for nombre in nombres:
		var participante := participantes[nombre] as Creature
		var resultado_invitacion := _evaluar_invitacion_personaje(
			participante.get_personaje_game_id().strip_edges(),
			anio,
			int(tiempo.get("dia", 1)),
			minutos
		)
		var evaluacion_invitacion: Dictionary = resultado_invitacion.get("evaluacion", {})
		if (evaluacion_invitacion.get("activa", false) == true):
			return {}
	var posiciones: Dictionary = {
		"mara": Vector2(-42.0, 18.0),
		"ivo": Vector2(42.0, 18.0),
		"nima": Vector2(0.0, -32.0)
	}
	var posicion: Vector2 = posiciones[npc_actual.get_nombre_visual().strip_edges().to_lower()]
	return {
		"clave": "encuentro_trio_mara_ivo_nima",
		"ubicacion_clave": "plaza",
		"actividad_clave": "reunirse_con_amigos",
		"posicion_absoluta_plaza": posicion,
		"activo": true
	}


## Escalona los cambios de horario para que los habitantes no salgan todos a la vez.
func _esperar_desfase_cambio_rutina(npc: Creature, firma: String) -> bool:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var dias_por_anio := maxi(1, int(_world_atmosphere.dias_por_anio)) if is_instance_valid(_world_atmosphere) else 365
	var dia_global := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var minuto_global := dia_global * 1440 + int(tiempo.get("hora_del_dia", 0.0) * 60.0)
	var firma_pendiente := str(npc.get_meta("rutina_cambio_pendiente", ""))
	if firma_pendiente != firma:
		npc.set_meta("rutina_cambio_pendiente", firma)
		npc.set_meta("rutina_cambio_inicio", minuto_global)
	var id := npc.get_personaje_game_id().strip_edges()
	if id.is_empty():
		id = npc.get_nombre_visual().strip_edges().to_lower()
	var espera := posmod(hash(id + "|" + firma), 9)
	var inicio := int(npc.get_meta("rutina_cambio_inicio", minuto_global))
	if minuto_global - inicio < espera:
		return false
	npc.remove_meta("rutina_cambio_pendiente")
	npc.remove_meta("rutina_cambio_inicio")
	return true


## Compatibilidad: la regla pura vive en NPCScheduleRules.
## Se conserva este punto de entrada para consumidores existentes.
static func obtener_preferencias_mueble_actividad(actividad: String) -> Array[String]:
	return NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)


## Detiene un paseo interior y limpia sólo el estado que deja de ser válido.
## Al cambiar de edificio también descarta el siguiente horario del paseo.
## Una reubicación al reconstruir un interior invalida las rutas y los puestos
## calculados en la geometría anterior. La agenda elegirá un puesto nuevo.
static func normalizar_npc_tras_reubicacion_interior(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween") if npc.has_meta("animacion_actividad_interior_tween") else null
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion") if npc.has_meta("animacion_actividad_interior_posicion") else null
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala") if npc.has_meta("animacion_actividad_interior_escala") else null
		var rotacion: Variant = npc.get_meta("animacion_actividad_interior_rotacion") if npc.has_meta("animacion_actividad_interior_rotacion") else null
		if posicion is Vector2:
			sprite.position = posicion
		if escala is Vector2:
			sprite.scale = escala
		if rotacion is float or rotacion is int:
			sprite.rotation = float(rotacion)
	for clave in [
		"rutina_paseo_interior_activo",
		"rutina_paseo_interior_actividad",
		"rutina_paseo_interior_siguiente",
		"rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_inicio_minuto",
		"rutina_puesto_interior_duracion_minutos",
		"rutina_puesto_interior_mueble_posicion",
		"rutina_puesto_interior_ultima_posicion",
		"rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_destino_global",
		"rutina_en_transito",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_reintentos_agotados",
		"rutina_ruta_fallida",
		"animacion_actividad_interior_activa",
		"animacion_actividad_interior_clave",
		"animacion_actividad_interior_posicion",
		"animacion_actividad_interior_rotacion",
		"animacion_actividad_interior_escala",
		"animacion_actividad_interior_tween"
	]:
		npc.remove_meta(clave)
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")


func _detener_paseo_interior(npc: Creature, limpiar_siguiente: bool = false) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.remove_meta("rutina_paseo_interior_activo")
	npc.remove_meta("rutina_paseo_interior_actividad")
	npc.remove_meta("rutina_puesto_interior_reservado")
	npc.remove_meta("rutina_puesto_interior_en_uso")
	npc.remove_meta("rutina_puesto_interior_inicio_minuto")
	npc.remove_meta("rutina_puesto_interior_duracion_minutos")
	npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.remove_meta("rutina_puesto_interior_ultima_posicion")
	npc.remove_meta("rutina_puesto_interior_ultimo_progreso_ms")
	if limpiar_siguiente:
		npc.remove_meta("rutina_paseo_interior_siguiente")
	npc.set_meta("rutina_en_transito", false)


## Pequeños recorridos dentro del edificio: los NPC no quedan congelados
## durante toda una franja horaria. Se activan sólo al abrir ese interior.
func _servicio_objetivos_sociales() -> RefCounted:
	if not is_instance_valid(_social_objective_service):
		_social_objective_service = NPC_SOCIAL_OBJECTIVE_SERVICE_SCRIPT.new()
		_social_objective_service.call(
			"configurar",
			_relationship_system,
			{
				"obtener_mind": Callable(self, "_obtener_mind_objetivos_sociales"),
				"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
				"fecha_actual": Callable(self, "_clave_fecha_actual"),
				"crear_ruta": Callable(self, "_crear_ruta"),
				"programar_reintento": Callable(self, "_programar_reintento_objetivo_social"),
				"limpiar_reintento": Callable(self, "_limpiar_reintento_objetivo_social"),
				"npc_en_arbol": Callable(self, "_npc_en_arbol_objetivos_sociales"),
				"actividad_social_bloqueada": Callable(self, "_actividad_social_bloqueada_objetivos_sociales"),
				"rutina_permite": Callable(self, "_rutina_permite_objetivos_sociales"),
				"ruta_sin_progreso": Callable(self, "_ruta_sin_progreso_objetivos_sociales"),
				"obtener_sistema_conversaciones": Callable(self, "_obtener_sistema_conversaciones_objetivos_sociales")
			}
		)
	return _social_objective_service


func _obtener_mind_objetivos_sociales() -> Node:
	return get_node_or_null("/root/NPCMind")


func _npc_en_arbol_objetivos_sociales(npc: Creature) -> bool:
	return npc_en_arbol_y_no_eliminado(npc)


func _actividad_social_bloqueada_objetivos_sociales(npc: Creature) -> bool:
	return actividad_social_bloqueada(npc)


func _rutina_permite_objetivos_sociales(rutina_actual: String) -> bool:
	return rutina_permite_objetivo_social(rutina_actual)


func _ruta_sin_progreso_objetivos_sociales(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int
) -> bool:
	return ruta_sin_progreso(posicion_actual, ultima_posicion, ahora_ms, ultimo_progreso_ms)


func _obtener_sistema_conversaciones_objetivos_sociales() -> Node:
	return _npc_conversation_system


func _servicio_actividad_interior() -> RefCounted:
	if not is_instance_valid(_interior_activity_service):
		_interior_activity_service = NPC_SCHEDULE_INTERIOR_ACTIVITY_SERVICE_SCRIPT.new()
		_interior_activity_service.call(
			"configurar",
			Callable(self, "_detener_animacion_actividad_interior"),
			Callable(self, "_detener_paseo_interior"),
			Callable(self, "_registrar_produccion_actividad_interior"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_crear_ruta"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_zona_actividad_interior")
		)
	return _interior_activity_service


func _obtener_zona_actividad_interior() -> Node2D:
	return _zona


func _actualizar_rutina_interior(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	_servicio_actividad_interior().call("actualizar", npc, edificio_id, minutos, actividad)
static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.resolver_actividad_animacion_interior(
		actividad_actual, actividad_reservada, puesto_en_uso
	)
static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
		actividad_guardada, actividad_programada
	)
func _registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_produccion_actividad_interior(npc, edificio_id, actividad, minutos)
func _sincronizar_stock_pan_saira() -> void:
	if is_instance_valid(_economy_service):
		_economy_service.sincronizar_stock_pan_saira()
func _registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_importacion_diaria_harina_saira(npcs)
func _actualizar_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_actividad_interior", npc)
static func _actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.actividad_usa_puesto_de_trabajo(actividad)
static func _buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.buscar_mueble_reservado(npc, muebles)
func _detener_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_actividad_interior", npc)
func _actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_ocio_exterior", npc)
func _actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_mirada_ocio_exterior", npc)
func _limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	_presentador_animacion().call("limpiar_mirada_ocio_exterior", npc, restaurar_direccion)
func _detener_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_ocio_exterior", npc)
func _separar_npcs_superpuestos() -> void:
	return


func _npc_puede_ajustar_separacion(npc: Creature) -> bool:
	if (
		not is_instance_valid(npc)
		or not npc.is_alive
		or not npc.visible
		or (npc.get_meta("rutina_en_edificio", false) == true)
		or npc.velocity.length() > 5.0
	):
		return false
	for clave in [
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"conversacion_npc_bloqueada",
		"_conversacion_ambiental_activa",
		"cinematica_npc_activa"
	]:
		if (npc.get_meta(clave, false) == true):
			return false
	return true


## Pequeños paseos alrededor del punto asignado. Mantienen al NPC en su
## zona de actividad y usan rutas reales, con pausas individuales y sin sincronía.
func _servicio_paseo_ambiental_exterior() -> RefCounted:
	if not is_instance_valid(_outdoor_leisure_service):
		_outdoor_leisure_service = NPC_SCHEDULE_OUTDOOR_LEISURE_SERVICE_SCRIPT.new()
		_outdoor_leisure_service.call(
			"configurar",
			Callable(self, "_detener_animacion_ocio_exterior"),
			Callable(self, "_limpiar_mirada_ocio_exterior"),
			Callable(self, "_obtener_tiempo_paseo_ambiental"),
			Callable(self, "_actualizar_animacion_ocio_exterior"),
			Callable(self, "_actualizar_mirada_ocio_exterior"),
			Callable(self, "_obtener_jugador_paseo_ambiental"),
			Callable(self, "_obtener_zona_paseo_ambiental"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_crear_ruta")
		)
	return _outdoor_leisure_service


func _obtener_tiempo_paseo_ambiental() -> Dictionary:
	return _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}


func _obtener_jugador_paseo_ambiental() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _obtener_zona_paseo_ambiental() -> Node2D:
	return _zona


func _actualizar_paseo_ambiental_exterior(npc: Creature, minutos: int) -> void:
	_servicio_paseo_ambiental_exterior().call("actualizar", npc, minutos)
static func debe_animar_interaccion_panaderia(
	interior_activo: bool,
	edificio_actual: String,
	ivo_en_panaderia: bool,
	elian_en_panaderia: bool,
	ambos_visibles: bool
) -> bool:
	return (
		interior_activo
		and edificio_actual.strip_edges().to_lower() == "panaderia"
		and ivo_en_panaderia
		and elian_en_panaderia
		and ambos_visibles
	)


func _actualizar_interaccion_panaderia() -> void:
	# Ambos personajes se necesitan juntos; resolverlos en un solo recorrido.
	var ivo: Creature
	var elian: Creature
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato == "ivo" and not is_instance_valid(ivo):
			ivo = candidato
		elif nombre_candidato == "elian" and not is_instance_valid(elian):
			elian = candidato
		if is_instance_valid(ivo) and is_instance_valid(elian):
			break
	var interior_activo: bool = is_instance_valid(_zona) and _zona.get("_interior_activo") == true
	var edificio_actual := str(_zona.get("_entrada_interior_id")) if is_instance_valid(_zona) else ""
	var ivo_en_panaderia: bool = (
		is_instance_valid(ivo)
		and ivo.get_meta("rutina_en_edificio", false) == true
		and str(ivo.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(ivo.get_parent().name) == "Habitacion_panaderia"
	)
	var elian_en_panaderia: bool = (
		is_instance_valid(elian)
		and elian.get_meta("rutina_en_edificio", false) == true
		and str(elian.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(elian.get_parent().name) == "Habitacion_panaderia"
	)
	var ambos_visibles := (
		is_instance_valid(ivo) and ivo.is_visible_in_tree()
		and is_instance_valid(elian) and elian.is_visible_in_tree()
	)
	var coinciden: bool = (
		debe_animar_interaccion_panaderia(
			interior_activo, edificio_actual,
			ivo_en_panaderia, elian_en_panaderia, ambos_visibles
		)
		and not (ivo.get_meta("cinematica_npc_activa", false) == true)
		and not (elian.get_meta("cinematica_npc_activa", false) == true)
		and not (ivo.get_meta("_conversacion_ambiental_activa", false) == true)
		and not (elian.get_meta("_conversacion_ambiental_activa", false) == true)
	)
	if coinciden:
		_iniciar_animacion_compartida_panaderia(ivo, "cliente")
		_iniciar_animacion_compartida_panaderia(elian, "panadero")
	else:
		_detener_animacion_compartida_panaderia(ivo)
		_detener_animacion_compartida_panaderia(elian)


func _iniciar_animacion_compartida_panaderia(npc: Creature, rol: String) -> void:
	if not is_instance_valid(npc) or (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_panaderia_activa", true)
	npc.set_meta("animacion_panaderia_rol", rol)
	npc.set_meta("animacion_panaderia_posicion", sprite.position)
	npc.set_meta("animacion_panaderia_rotacion", sprite.rotation)
	var tween := create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if rol == "cliente":
		# El cliente se inclina hacia el mostrador, espera y asiente como al recibir el pedido.
		tween.tween_property(sprite, "position:x", sprite.position.x - 2.0, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.4, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.28)
		tween.tween_property(sprite, "position:x", sprite.position.x, 0.35)
		tween.tween_interval(0.7)
	else:
		# El panadero responde con una inclinación y vuelve a su postura de trabajo.
		tween.tween_property(sprite, "rotation", 0.045, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.3)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.3)
		tween.tween_property(sprite, "rotation", -0.025, 0.35)
		tween.tween_property(sprite, "rotation", 0.0, 0.3)
		tween.tween_interval(0.65)
	npc.set_meta("animacion_panaderia_tween", tween)


func _detener_animacion_compartida_panaderia(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_panaderia_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_panaderia_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_panaderia_rotacion", sprite.rotation))
	for clave in ["animacion_panaderia_activa", "animacion_panaderia_rol", "animacion_panaderia_posicion", "animacion_panaderia_rotacion", "animacion_panaderia_tween"]:
		npc.remove_meta(clave)


func _marcar_npc_dentro_edificio(npc: Creature, edificio_id: String) -> void:
	_registrar_compra_habitante(npc, edificio_id)
	# La llegada al umbral representa que el NPC entró. Se mantiene la misma
	# instancia y se oculta del exterior hasta que se abra ese interior.
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if is_instance_valid(_zona) and _zona.has_method("desactivar_colision_npc_exterior"):
		_zona.call("desactivar_colision_npc_exterior", npc)
	# La ruta exterior terminó: no arrastrar watchdog, reintentos ni reservas
	# de puerta al interior. Se conserva la firma/actividad del horario actual.
	for clave in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms",
	]:
		npc.remove_meta(clave)
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_edificio_id", edificio_id)
	npc.visible = false
	npc.remove_from_group("interactable")
	# Si el jugador permanece dentro del mismo edificio, materializar al NPC
	# en esta habitación al alcanzar el umbral. Sin esta sincronización queda
	# oculto en el exterior hasta que el jugador vuelva a entrar.
	if (
		is_instance_valid(_zona)
		and _zona.get("_interior_activo") == true
		and str(_zona.get("_entrada_interior_id")) == edificio_id
		and _zona.has_method("sincronizar_npcs_del_interior")
	):
		_zona.call("sincronizar_npcs_del_interior")


## Añade variedad ambiental sin sustituir horarios ni destinos de trabajo.
## La elección depende del día del mundo y del tramo horario, por lo que no
## cambia en cada actualización del sistema.
## Descarta opciones mal formadas o con destinos que no existen.
## Una ubicación desconocida nunca debe convertirse silenciosamente en la plaza.
static func filtrar_opciones_ocio_validas(opciones: Array) -> Array:
	var normalizadas := NPC_SCHEDULE_RULES.normalizar_opciones_ocio(opciones)
	var validas: Array = []
	for opcion_variant in normalizadas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		if not tiene_ubicacion(ubicacion):
			continue
		validas.append(opcion)
	return validas


## Descarta ocio que no cabe en el tiempo libre restante. La duración se
## resuelve con la misma tabla que usan las tareas interiores, evitando que
## el NPC empiece un bloque largo justo antes de su siguiente obligación.
func _filtrar_opciones_por_tiempo_disponible(
	npc: Creature,
	opciones: Array,
	minutos_disponibles: int
) -> Array:
	var compatibles: Array = []
	for opcion_variant in opciones:
		if not opcion_variant is Dictionary:
			continue
		var opcion: Dictionary = opcion_variant
		var actividad := str(opcion.get("id", "")).strip_edges().to_lower()
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
		var duracion := int(opcion.get(
			"duracion_minutos",
			obtener_duracion_actividad_interior(actividad, es_ubicacion_hogar(ubicacion))
		))
		var minutos_viaje := maxi(int(opcion.get("minutos_viaje_estimados", 0)), 0)
		var tiempo_para_actividad := minutos_disponibles - minutos_viaje
		if NPC_SCHEDULE_RULES.actividad_cabe_en_intervalo(duracion, tiempo_para_actividad):
			compatibles.append(opcion)
	return compatibles


## Además de validar el catálogo, comprueba que el destino sea alcanzable
## desde la posición actual cuando la malla de navegación ya está preparada.
func _filtrar_opciones_ocio_alcanzables(npc: Creature, opciones: Array) -> Array:
	var validas := filtrar_opciones_ocio_validas(opciones)
	if not is_instance_valid(_zona):
		return validas
	var navegacion_lista := _navegacion_lista()
	var alcanzables: Array = []
	for opcion_variant in validas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		# La prueba de alcance debe usar el mismo umbral que la rutina real.
		# Comprobar el centro del edificio podía rechazar una puerta accesible
		# o aceptar un punto interior bloqueado por la fachada.
		var destino_local := obtener_destino_local_ubicacion(ubicacion)
		var destino_global := _zona.to_global(destino_local)
		var distancia_ruta := npc.global_position.distance_to(destino_global)
		var minutos_viaje := 0
		if distancia_ruta > DISTANCIA_LLEGADA:
			if navegacion_lista:
				var ruta := _crear_ruta(npc.global_position, destino_global)
				if ruta.is_empty():
					continue
				distancia_ruta = _medir_distancia_ruta(npc.global_position, ruta)
			minutos_viaje = _estimar_minutos_viaje_ocio(npc, distancia_ruta)
			if minutos_viaje < 0:
				continue
		var opcion_con_viaje: Dictionary = opcion.duplicate(true)
		opcion_con_viaje["minutos_viaje_estimados"] = minutos_viaje
		alcanzables.append(opcion_con_viaje)
	return alcanzables


## Suma los segmentos de la ruta una sola vez al tomar la decisión autónoma.
func _medir_distancia_ruta(origen: Vector2, ruta: PackedVector2Array) -> float:
	var distancia := 0.0
	var anterior := origen
	for punto in ruta:
		distancia += anterior.distance_to(punto)
		anterior = punto
	return distancia


## Usa la velocidad efectiva del NPC y la escala real del reloj mundial.
func _estimar_minutos_viaje_ocio(npc: Creature, distancia: float) -> int:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return -1
	var minutos_por_dia := 12.0
	var multiplicador := 1
	if is_instance_valid(_world_atmosphere):
		minutos_por_dia = _world_atmosphere.minutos_por_dia
		multiplicador = _world_atmosphere.obtener_multiplicador_tiempo()
	return NPC_SCHEDULE_RULES.estimar_minutos_viaje(
		distancia,
		movimiento.move_speed,
		minutos_por_dia,
		multiplicador
	)


func _aplicar_variacion_tiempo_libre(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var resultado_variant: Variant = _servicio_decision_tiempo_libre().call(
		"aplicar", npc, rutina_base, dia_semana, minutos
	)
	return resultado_variant if resultado_variant is Dictionary else rutina_base

func _obtener_minutos_hasta_siguiente_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> int:
	return NPC_SCHEDULE_RULES.obtener_minutos_hasta_siguiente_rutina(
		rutinas_variant,
		dia_semana,
		minutos
	)


func _obtener_opciones_ocio_npc(nombre: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_opciones_ocio_npc(nombre)


## Detección física usando los mismos marcadores editables que la navegación.
func _detectar_ubicacion_cercana_actual(posicion_local: Vector2, edificio_actual: String = "", radio_exterior: float = 96.0) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		return detectar_ubicacion_cercana(posicion_local, edificio_id, radio_exterior)
	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var puerta: Vector2 = obtener_destino_local_ubicacion(clave)
		if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
			var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", clave)
			if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
				puerta = puerta_escena
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {"clave": mejor_clave, "tipo": "exterior_edificio", "distancia": mejor_distancia, "confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)}
	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {"clave": "plaza", "tipo": "espacio_publico", "distancia": distancia_plaza, "confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)}
	return {}


func _estabilizar_deteccion_ubicacion_actual(posicion_local: Vector2, deteccion_actual: Dictionary, ubicacion_previa: String, margen: float = 18.0) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual or not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual
	var puerta: Vector2 = obtener_destino_local_ubicacion(anterior)
	if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
		var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", anterior)
		if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
			puerta = puerta_escena
	var distancia_anterior := posicion_local.distance_to(puerta)
	const LIMITE := 96.0
	if distancia_anterior > LIMITE or distancia_anterior > float(deteccion_actual.get("distancia", INF)) + maxf(margen, 0.0):
		return deteccion_actual
	return {"clave": anterior, "tipo": "exterior_edificio", "distancia": distancia_anterior, "confianza": clampf(1.0 - distancia_anterior / LIMITE, 0.0, 1.0)}


## Mantiene una ubicación observada independiente de la rutina asignada.
## Una estancia sólo empieza a contar cuando la posición confirma la llegada.
func _actualizar_deteccion_ubicacion(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return
	var edificio_id := ""
	if npc.get_meta("rutina_en_edificio", false) == true:
		edificio_id = str(npc.get_meta("rutina_edificio_id", ""))
	var posicion_local := _zona.to_local(npc.global_position)
	var deteccion := _detectar_ubicacion_cercana_actual(posicion_local, edificio_id)
	if edificio_id.is_empty():
		deteccion = _estabilizar_deteccion_ubicacion_actual(
			posicion_local,
			deteccion,
			str(npc.get_meta("ubicacion_real_clave", ""))
		)
	var clave := str(deteccion.get("clave", ""))
	if clave.is_empty():
		# No conservar como ubicación actual un lugar que el NPC ya abandonó.
		# La última ubicación válida queda disponible para contexto/historial,
		# pero la lectura física actual debe quedar explícitamente desconocida.
		var ultima_clave := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges()
		if not ultima_clave.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", ultima_clave)
		npc.set_meta("ubicacion_real_clave", "")
		npc.set_meta("ubicacion_real_tipo", "desconocida")
		npc.set_meta("ubicacion_real_confianza", 0.0)
		npc.set_meta("ubicacion_real_duracion_segundos", 0.0)
		npc.remove_meta("ubicacion_real_desde_ms")
		npc.remove_meta("ubicacion_real_experiencia_registrada")
		return
	var anterior := str(npc.get_meta("ubicacion_real_clave", ""))
	if anterior != clave:
		if not anterior.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", anterior)
		npc.set_meta("ubicacion_real_clave", clave)
		npc.set_meta("ubicacion_real_desde_ms", Time.get_ticks_msec())
		npc.remove_meta("ubicacion_real_experiencia_registrada")
	npc.set_meta("ubicacion_real_tipo", str(deteccion.get("tipo", "")))
	npc.set_meta("ubicacion_real_confianza", float(deteccion.get("confianza", 0.0)))
	var desde_ms := int(npc.get_meta("ubicacion_real_desde_ms", Time.get_ticks_msec()))
	npc.set_meta(
		"ubicacion_real_duracion_segundos",
		maxf(0.0, float(Time.get_ticks_msec() - desde_ms) / 1000.0)
	)


static func calcular_minuto_absoluto_mundo(
	anio: int,
	dia: int,
	minuto: int,
	dias_por_anio: int,
	minutos_por_dia: int = 1440
) -> int:
	if dias_por_anio <= 0 or minutos_por_dia <= 0 or dia < 1 or dia > dias_por_anio:
		return -1
	var dia_absoluto := anio * dias_por_anio + dia - 1
	return dia_absoluto * minutos_por_dia + clampi(minuto, 0, minutos_por_dia - 1)


## Conserva únicamente los rasgos reconocidos por NPCMind.
## No inventa valores para rasgos que el perfil canónico todavía no define.
static func obtener_rasgos_personalidad(personalidad: Dictionary) -> Dictionary:
	var rasgos: Dictionary = {}
	for rasgo in [
		"sociabilidad",
		"curiosidad",
		"prudencia",
		"generosidad",
		"agresividad",
		"independencia",
		"disciplina"
	]:
		if personalidad.has(rasgo):
			rasgos[rasgo] = float(personalidad[rasgo])
	return rasgos


func _actualizar_mente_npc(npc: Creature, minutos: int, tiempo: Dictionary) -> void:
	var mind := get_node_or_null("/root/NPCMind")
	if not is_instance_valid(mind) or not mind.has_method("procesar_intervalo"):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	var personalidad: Dictionary = {}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_personalidad"):
		personalidad = _relationship_system.obtener_personalidad(personaje_id)
	mind.call("registrar_personaje", personaje_id, {"rasgos": obtener_rasgos_personalidad(personalidad)})

	var dias_por_anio := int(_world_atmosphere.get("dias_por_anio")) if is_instance_valid(_world_atmosphere) else 0
	var minutos_por_dia := maxi(1, roundi(float(tiempo.get("horas_por_dia", 24.0)) * 60.0))
	var minuto_actual := calcular_minuto_absoluto_mundo(
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos,
		dias_por_anio,
		minutos_por_dia
	)
	if minuto_actual < 0:
		return

	var dia_absoluto_habitos := int(floor(float(minuto_actual) / float(minutos_por_dia)))
	if mind.has_method("actualizar_dia_habitos"):
		mind.call("actualizar_dia_habitos", personaje_id, str(dia_absoluto_habitos))

	if not npc.has_meta("npc_mind_minuto_absoluto_procesado"):
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	var minuto_procesado := int(npc.get_meta("npc_mind_minuto_absoluto_procesado", minuto_actual))
	var delta_minutos := minuto_actual - minuto_procesado
	if delta_minutos < 0:
		# El reloj retrocedió (por carga o ajuste manual). Reanclar evita
		# acumular necesidades desde un futuro que ya no existe.
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	if delta_minutos < 5:
		return

	# Conserva el cursor en el último minuto procesado. Si hubo un salto grande,
	# el resto queda pendiente y se consume en lotes pequeños en ticks siguientes.
	var minutos_a_procesar := mini(delta_minutos, MAX_MINUTOS_MENTE_POR_TICK)
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	var satisfacciones := _obtener_satisfaccion_actividad(actividad)
	# Si la actividad procede de una decisión autónoma, usa las necesidades
	# que motivaron esa elección. No inferirlas sólo por el nombre de la tarea.
	var actividad_decidida := str(npc.get_meta("npc_mind_actividad", "")).strip_edges().to_lower()
	var necesidades_decididas: Variant = npc.get_meta("npc_mind_necesidades_actividad", {})
	if actividad_decidida == actividad and necesidades_decididas is Dictionary:
		satisfacciones = NPC_SCHEDULE_RULES.obtener_satisfaccion_necesidades(
			necesidades_decididas as Dictionary
		)
	elif not actividad_decidida.is_empty():
		npc.remove_meta("npc_mind_necesidades_actividad")
	mind.call("procesar_intervalo", personaje_id, float(minutos_a_procesar) / 60.0, satisfacciones)
	npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_procesado + minutos_a_procesar)


## Genera y ejecuta objetivos sociales a partir de necesidades y vínculos.
## El NPC elige a quién acercarse; el objetivo no se impone desde el horario.
func _actualizar_objetivo_social_npc(npc: Creature, delta: float, minutos: int) -> bool:
	return bool(_servicio_objetivos_sociales().call("actualizar_objetivo", npc, delta, minutos))


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_motivo_encuentro_social", personaje_id, pareja_id, relacion)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_companero_social", npc, presion_social)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _obtener_sociabilidad_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_sociabilidad_social", personaje_id))


func _obtener_umbral_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_umbral_social", personaje_id))


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	return bool(_servicio_objetivos_sociales().call("_puede_iniciar_encuentro_social", personaje_id, relacion, motivo_concreto, memoria_personal))


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_motivos_sociales_concretos", personaje_id, pareja_id)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_completar_motivos_sociales_concretos", personaje_id, pareja_id, resultado)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_motivo_social_concreto", personaje_id, pareja_id))


func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_influencia_recuerdos_sociales", personaje_id, pareja_id, fecha_actual))


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_antiguedad_recuerdo_dias", momento, fecha_actual))


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	return float(_servicio_objetivos_sociales().call("_convertir_fecha_mundo_a_unix", fecha))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	_servicio_objetivos_sociales().call("_registrar_experiencia_social_npc", personaje_id, pareja_id, tipo_experiencia, objetivo_id, resultado)


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_noticia_compartible", personaje_id, pareja_id))


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_punto_encuentro_social", npc, pareja)
	return resultado_variant as Vector2 if resultado_variant is Vector2 else Vector2.INF


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_buscar_npc_por_id_social", personaje_id)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	_servicio_objetivos_sociales().call("_finalizar_objetivo_social_npc", npc, pareja, mind, personaje_id, objetivo)


func _cancelar_objetivo_social_npc(npc: Creature, mind: Node, personaje_id: String) -> void:
	_servicio_objetivos_sociales().call("cancelar_objetivo", npc, mind, personaje_id)


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	return bool(_servicio_objetivos_sociales().call("_tiene_reserva_social_activa", candidato))


func _liberar_reserva_objetivo_social(npc: Creature, pareja_id: String) -> void:
	_servicio_objetivos_sociales().call("liberar_reserva", npc, pareja_id)


func _clave_fecha_actual() -> String:
	if not is_instance_valid(_world_atmosphere):
		return ""
	var tiempo := _obtener_tiempo_actual()
	return "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", 1))
	]


func _obtener_satisfaccion_actividad(actividad: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_satisfaccion_actividad(actividad)

func _obtener_desplazamiento_ocio(nombre: String, clave_dia: String, tramo: int) -> Vector2:
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_ocio(nombre, clave_dia, tramo)


## Evalúa una invitación usando el progreso y calendario actuales.
## No modifica GameState, no guarda y no toca metadatos de NPC.
func _evaluar_invitacion_personaje(
	personaje_id: String,
	anio_actual: int,
	dia_actual: int,
	minutos: int
) -> Dictionary:
	if personaje_id.is_empty() or not is_instance_valid(_world_atmosphere):
		return {}
	var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
	if not invitaciones_variant is Dictionary:
		return {}
	var invitacion_variant: Variant = (invitaciones_variant as Dictionary).get(personaje_id, {})
	if not invitacion_variant is Dictionary:
		return {}
	var invitacion: Dictionary = (invitacion_variant as Dictionary).duplicate(true)
	return {
		"invitacion": invitacion,
		"evaluacion": NPC_SCHEDULE_RULES.evaluar_invitacion_npc(
			invitacion,
			anio_actual,
			dia_actual,
			minutos
		)
	}


## Convierte una invitación aceptada en una visita breve a la plaza.
## Sólo desplaza una rutina libre; nunca sustituye trabajo, guardia o descanso.
func _obtener_rutina_invitacion(npc: Creature, rutina_actual: Dictionary, minutos: int) -> Dictionary:
	if not is_instance_valid(npc) or not _puede_participar_en_evento(rutina_actual):
		return {}
	if minutos < 1020 or minutos >= 1140:
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var resultado_invitacion := _evaluar_invitacion_personaje(
		personaje_id,
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos
	)
	if resultado_invitacion.is_empty():
		return {}
	var invitacion: Dictionary = resultado_invitacion.get("invitacion", {})
	var evaluacion: Dictionary = resultado_invitacion.get("evaluacion", {})
	if (evaluacion.get("caducada", false) == true):
		var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
		if not invitaciones_variant is Dictionary:
			return {}
		var invitaciones: Dictionary = (invitaciones_variant as Dictionary).duplicate(true)
		invitacion["estado"] = "caducada"
		invitaciones[personaje_id] = invitacion
		GameState.world_state.flags["invitaciones_npc"] = invitaciones
		if GameState.has_method("guardar_partida"):
			GameState.call_deferred("guardar_partida")
		return {}
	if not (evaluacion.get("activa", false) == true):
		return {}
	var ubicacion := str(evaluacion.get("ubicacion_clave", "plaza"))
	if not POSICIONES.has(ubicacion):
		ubicacion = "plaza"
	npc.set_meta("invitacion_npc_activa", true)
	return {
		"clave": "invitacion_aceptada",
		"ubicacion_clave": ubicacion,
		"actividad_clave": "esperar_encuentro_con_el_jugador",
		"activo": true
	}


## Calendario comunitario local de Torres. Usa el ciclo de cinco días que
## ya emplean las rutinas y el primer día de cada estación del calendario.
func _obtener_evento_comunitario(dia_semana: int, minutos: int) -> Dictionary:
	if not is_instance_valid(_world_atmosphere):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	return NPC_SCHEDULE_RULES.obtener_evento_comunitario(
		int(tiempo.get("dia_de_estacion", 0)),
		dia_semana,
		minutos
	)


func _puede_participar_en_evento(rutina: Dictionary) -> bool:
	return NPC_SCHEDULE_RULES.puede_participar_en_evento(rutina)


func _obtener_desplazamiento_evento(
	nombre_npc: String,
	clave_evento: String
) -> Vector2:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var fecha := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(tiempo.get("estacion_id", ""))
	]
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_evento(nombre_npc, clave_evento, fecha)


func _registrar_observacion_evento_comunitario(npc: Creature, evento: Dictionary) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_relationship_system):
		return
	if not _relationship_system.has_method("registrar_observacion_evento_npc"):
		return
	var clave_evento := str(evento.get("clave", "")).strip_edges()
	# La asignación de una rutina no equivale a haber presenciado el evento.
	# Sólo se registra cuando el NPC ya llegó a su punto de reunión.
	if clave_evento.is_empty() or str(npc.get_meta("rutina_actual", "")) != clave_evento:
		return
	if (npc.get_meta("rutina_en_transito", true) == true):
		return
	var ancla_variant: Variant = npc.get_meta("rutina_ancla_ocio", null)
	if not ancla_variant is Vector2:
		return
	if npc.global_position.distance_to(ancla_variant as Vector2) > DISTANCIA_LLEGADA:
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var anio := int(tiempo.get("anio", 0))
	var dia := int(tiempo.get("dia", 0))
	if anio <= 0 or dia <= 0:
		return
	var evento_con_fecha := evento.duplicate(true)
	evento_con_fecha["evento_id"] = "%s:%d:%d" % [clave_evento, anio, dia]
	var momento := "%d:%d" % [anio, dia]
	_relationship_system.call("registrar_observacion_evento_npc", personaje_id, evento_con_fecha, momento)


func _notificar_evento_comunitario(evento: Dictionary) -> void:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var firma := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(evento.get("clave", ""))
	]
	if firma == _ultimo_aviso_evento_comunitario:
		return
	_ultimo_aviso_evento_comunitario = firma
	var nombre := str(evento.get("nombre", "Actividad comunitaria")).strip_edges()
	var ubicacion := str(evento.get("ubicacion", "la Plaza")).strip_edges()
	if nombre.is_empty():
		nombre = "Actividad comunitaria"
	if ubicacion.is_empty():
		ubicacion = "la Plaza"
	Events.community_event_started.emit("%s en %s" % [nombre, ubicacion])






func _seleccionar_rutina_respaldo_castillo(minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_respaldo_castillo(minutos)


func _aplicar_turno_comercio_rotativo(
	npc: Creature,
	rutina_actual: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	if not is_instance_valid(npc):
		return rutina_actual
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	if not NPC_SCHEDULE_RULES.debe_asignar_turno_comercio(nombre, rutina_actual, dia_semana, minutos):
		return rutina_actual

	return {
		"clave": "turno_puesto_comercio",
		"ubicacion_clave": "casa_comercio",
		"actividad_clave": "atender_puesto_comercio",
		"activo": true
	}



func _calcular_contexto_decision_ocio(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var es_intervalo_libre := false
	var minutos_hasta_compromiso := 0
	if rutina_base.is_empty():
		var rutinas_variant: Variant = npc.datos.get("rutinas", [])
		if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
			return {}
		minutos_hasta_compromiso = _obtener_minutos_hasta_siguiente_rutina(
			rutinas_variant, dia_semana, minutos
		)
		if minutos_hasta_compromiso < 60:
			return {}
		es_intervalo_libre = true
	else:
		var clave_base := str(rutina_base.get("clave", ""))
		var ubicacion_base := str(rutina_base.get("ubicacion_clave", ""))
		if not clave_base.begins_with("dia_libre") or ubicacion_base != "plaza":
			return {}

	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var actividades_por_personaje: Dictionary = _obtener_opciones_ocio_npc(nombre)
	if actividades_por_personaje.is_empty():
		return {}

	var tramo := 0
	if es_intervalo_libre:
		tramo = NPC_SCHEDULE_RULES.obtener_tramo_intervalo_libre(
			dia_semana, minutos, minutos_hasta_compromiso
		)
		if tramo < 0:
			return {}
	elif minutos >= 840 and minutos < 1020:
		tramo = 1
	elif minutos >= 1020:
		tramo = 2

	var tiempo := _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var clave_dia := "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", dia_semana))
	]
	var dias_por_anio_habito := (
		maxi(1, int(_world_atmosphere.dias_por_anio))
		if is_instance_valid(_world_atmosphere)
		else 365
	)
	var dia_habito_absoluto := (
		int(tiempo.get("anio", 0)) * dias_por_anio_habito
		+ maxi(int(tiempo.get("dia", dia_semana + 1)) - 1, 0)
	)
	var clave_decision := clave_dia + "|" + str(tramo)
	if es_intervalo_libre:
		clave_decision = NPC_SCHEDULE_RULES.obtener_clave_intervalo_libre(
			dia_habito_absoluto, minutos, minutos_hasta_compromiso, tramo
		)
		if clave_decision.is_empty():
			return {}

	return {
		"es_intervalo_libre": es_intervalo_libre,
		"minutos_hasta_compromiso": minutos_hasta_compromiso,
		"nombre": nombre,
		"actividades_por_personaje": actividades_por_personaje,
		"tramo": tramo,
		"clave_dia": clave_dia,
		"dia_habito_absoluto": dia_habito_absoluto,
		"clave_decision": clave_decision
	}


func _seleccionar_rutina_dia_libre(npc: Creature, minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_dia_libre(
		npc.get_nombre_visual(),
		minutos
	)


func _seleccionar_rutina(rutinas_variant: Variant, dia_semana: int, minutos: int, nombre_npc: String = "?") -> Dictionary:
	var resultado := NPC_SCHEDULE_RULES.seleccionar_rutina(rutinas_variant, dia_semana, minutos)
	var mejor: Dictionary = resultado.get("rutina", {})
	# No encontrar una rutina activa es normal durante los intervalos libres.
	# El diagnóstico queda disponible sólo si se habilita expresamente en runtime.
	if mejor.is_empty() and rutinas_variant is Array and bool(get_meta("debug_selector_rutina", false)):
		var vistos_variant: Variant = get_meta("diagnosticos_selector_emitidos", {})
		var vistos: Dictionary = vistos_variant if vistos_variant is Dictionary else {}
		var clave_diagnostico := "%s|%d|%d" % [nombre_npc.strip_edges().to_lower(), dia_semana, (rutinas_variant as Array).size()]
		if not vistos.has(clave_diagnostico):
			var diagnostico_rechazos: Array[String] = resultado.get("rechazos", [])
			print("NPCScheduleSystem: SELECTOR SIN COINCIDENCIA | npc=", nombre_npc, " dia=", dia_semana, " minuto=", minutos, " total=", (rutinas_variant as Array).size(), " | ", str(diagnostico_rechazos))
			vistos[clave_diagnostico] = true
			set_meta("diagnosticos_selector_emitidos", vistos)
	return mejor


## Selección determinista de refugio durante una emergencia.
## Cada candidato debe incluir clave, posicion, seguro y ruta_segura.
## Si hay criaturas dentro del reino, se prioriza el refugio seguro más cercano;
## de lo contrario se usa el castillo sólo si está cerca y el trayecto es seguro.
static func seleccionar_refugio_invasion(
	posicion_npc: Vector2,
	candidatos: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	identidad_npc: String = "",
	distancia_castillo_maxima: float = 420.0
) -> Dictionary:
	var validos: Array[Dictionary] = []
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2:
			continue
		if not bool(candidato.get("seguro", false)) or not bool(candidato.get("ruta_segura", false)):
			continue
		if str(candidato.get("clave", "")).strip_edges().is_empty():
			continue
		validos.append(candidato)
	if validos.is_empty():
		return {}

	var mejor: Dictionary = {}
	var mejor_distancia := INF
	if not hay_amenaza_interior:
		for candidato in validos:
			if str(candidato.get("tipo", "")) != "castillo":
				continue
			var distancia_castillo := posicion_npc.distance_to(candidato["posicion"])
			if distancia_castillo <= maxf(distancia_castillo_maxima, 0.0):
				return candidato.duplicate(true)

	# Si el castillo queda lejos, el NPC busca primero su propia vivienda;
	# si no está disponible, una tienda/comercio y finalmente cualquier refugio.
	if not hay_amenaza_interior:
		var hogar := str(candidatos_hogar_por_identidad(identidad_npc))
		for candidato in validos:
			var clave := str(candidato.get("clave", ""))
			if not hogar.is_empty() and clave == hogar:
				return candidato.duplicate(true)
		for candidato in validos:
			if str(candidato.get("tipo", "")) in ["comercio", "tienda"]:
				var distancia_comercio := posicion_npc.distance_to(candidato["posicion"])
				if distancia_comercio < mejor_distancia:
					mejor_distancia = distancia_comercio
					mejor = candidato
		if not mejor.is_empty():
			return mejor.duplicate(true)

	# Con amenaza dentro, no se cruza el reino hacia un refugio preferente:
	# se toma el edificio seguro más próximo a la posición física actual.
	mejor_distancia = INF
	for candidato in validos:
		var distancia := posicion_npc.distance_to(candidato["posicion"])
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = candidato
	return mejor.duplicate(true)


static func candidatos_hogar_por_identidad(identidad_npc: String) -> String:
	var nombre := identidad_npc.strip_edges().to_lower()
	if nombre.is_empty():
		return ""
	return str(HOGARES_NPC.get(nombre, ""))static func obtener_espera_reintento_ruta_ms(intentos: int, identidad: String = "") -> int:
	return NPC_SCHEDULE_ROUTE_RETRY_SERVICE.obtener_espera_reintento_ruta_ms(intentos, identidad)

func _programar_reintento_objetivo_social(npc: Creature, ahora_ms: int) -> bool:
	if not is_instance_valid(npc):
		return false
	var intentos := int(npc.get_meta("npc_objetivo_social_intentos_ruta", 0)) + 1
	npc.set_meta("npc_objetivo_social_intentos_ruta", intentos)
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta(
		"npc_objetivo_social_reintento_ms",
		ahora_ms + obtener_espera_reintento_social_ms(intentos, identidad)
	)
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	return intentos < 5


func _limpiar_reintento_objetivo_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("npc_objetivo_social_intentos_ruta")
	npc.remove_meta("npc_objetivo_social_reintento_ms")
	npc.set_meta("npc_objetivo_social_ruta_fallida", false)


func _programar_reintento_ruta(npc: Creature, ahora_ms: int, firma: String) -> void:
	if not is_instance_valid(npc):
		return
	var firma_anterior := str(npc.get_meta("rutina_reintento_firma", ""))
	var intentos := int(npc.get_meta("rutina_ruta_intentos", 0))
	if firma_anterior != firma:
		intentos = 0
	intentos += 1
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta("rutina_reintento_firma", firma)
	npc.set_meta("rutina_ruta_intentos", intentos)
	npc.set_meta("rutina_ruta_fallida", true)
	if reintentos_ruta_agotados(intentos):
		npc.set_meta("rutina_ruta_reintentos_agotados", true)
		npc.remove_meta("rutina_ruta_reintento_ms")
		return
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta(
		"rutina_ruta_reintento_ms",
		ahora_ms + obtener_espera_reintento_ruta_ms(intentos, identidad)
	)


func _limpiar_reintentos_ruta(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("rutina_ruta_intentos")
	npc.remove_meta("rutina_reintento_firma")
	npc.remove_meta("rutina_ruta_reintento_ms")
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta("rutina_ruta_fallida", false)


static func ha_llegado_a_destino(
	posicion_actual: Vector2,
	destino: Variant,
	distancia: float = DISTANCIA_LLEGADA
) -> bool:
	return destino is Vector2 and posicion_actual.distance_to(destino) <= maxf(distancia, 0.0)


static func actividad_social_bloqueada(npc: Creature) -> bool:
	if not is_instance_valid(npc):
		return true
	return (
		(npc.get_meta("_conversacion_ambiental_activa", false) == true)
		or (npc.get_meta("conversacion_npc_bloqueada", false) == true)
		or (npc.get_meta("dialogo_rutina_pausada", false) == true)
		or (npc.get_meta("cinematica_npc_activa", false) == true)
	)

static func rutina_permite_objetivo_social(rutina_actual: String) -> bool:
	return rutina_actual.strip_edges().to_lower().begins_with("dia_libre")

static func seleccionar_objetivo_mirada(
	posicion_actual: Vector2,
	candidatos: Array[Dictionary],
	radio: float = 128.0,
	distancia_minima: float = 24.0
) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_objetivo_mirada(
		posicion_actual, candidatos, radio, distancia_minima
	)
static func puesto_interior_ocupado(
	npc: Creature,
	otros_npcs: Array,
	destino_global: Vector2,
	distancia_minima: float = 38.0
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.puesto_interior_ocupado(
		npc, otros_npcs, destino_global, distancia_minima
	)


static func obtener_postura_actividad_interior(actividad: String, minutos: int) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_postura_actividad_interior(actividad, minutos)


static func obtener_duracion_actividad_interior(actividad: String, es_hogar: bool = false) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_duracion_actividad_interior(actividad, es_hogar)


static func _iniciar_actividad_puesto_interior(
	npc: Creature,
	actividad: String,
	minutos: int,
	es_hogar: bool,
	destino_global: Vector2 = Vector2(INF, INF),
	posicion_mueble: Vector2 = Vector2(INF, INF)
) -> void:
	NPC_SCHEDULE_INTERIOR_RULES.iniciar_actividad_puesto_interior(
		npc, actividad, minutos, es_hogar, destino_global, posicion_mueble
	)


static func actividad_interior_terminada(minuto_inicio: int, minuto_actual: int, duracion: int) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.actividad_interior_terminada(
		minuto_inicio, minuto_actual, duracion
	)


static func debe_completar_produccion_con_interior_cerrado(
	interior_activo: bool,
	npc_en_su_edificio: bool,
	puesto_en_uso: bool,
	actividad_terminada: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.debe_completar_produccion_con_interior_cerrado(
		interior_activo, npc_en_su_edificio, puesto_en_uso, actividad_terminada
	)


static func interior_objetivo_activo(interior_activo: bool, interior_actual: String, edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.interior_objetivo_activo(
		interior_activo, interior_actual, edificio_id
	)


static func reserva_puesto_sigue_ocupada(
	distancia_al_puesto: float,
	distancia_llegada: float,
	puesto_en_uso: bool,
	ruta_activa: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_sigue_ocupada(
		distancia_al_puesto, distancia_llegada, puesto_en_uso, ruta_activa
	)


static func reserva_puesto_interior_vigente(npc: Creature) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_interior_vigente(npc)


static func npc_en_arbol_y_no_eliminado(npc: Creature) -> bool:
	return (
		is_instance_valid(npc)
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
	)


func _obtener_npcs_torres() -> Array:
	if _actualizacion_en_curso:
		return _npcs_actualizacion
	var npcs_activos: Array = []
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			npcs_activos.append(candidato)
	return npcs_activos


## Comparte el estado temporal del tick; fuera de él consulta la fuente de tiempo.
func _obtener_tiempo_actual() -> Dictionary:
	if _actualizacion_en_curso:
		return _tiempo_mundo_actualizacion
	if is_instance_valid(_world_atmosphere):
		return _world_atmosphere.obtener_tiempo()
	return {}


## Congela una rutina interior mientras el jugador conversa con el NPC.
## La ruta y el puesto reservado se conservan; sólo se pausa el reloj de la tarea.
func pausar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_detener_animacion_actividad_interior(npc)
	_detener_animacion_ocio_exterior(npc)
	_limpiar_mirada_ocio_exterior(npc, true)
	# Conserva la orientación propia del NPC para recuperarla al despedirse.
	var direccion_previa := npc.obtener_direccion_visual()
	npc.set_meta("dialogo_direccion_visual_previa", direccion_previa)
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("dialogo_rutina_pausa_minuto", minutos)
	# La conversación es una interacción cara a cara, también si el NPC estaba
	# trabajando dentro de un edificio. No se modifica su posición ni su ruta.
	var jugador := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		npc.mirar_hacia(jugador.global_position)


## Reanuda exactamente la misma tarea. El tiempo dedicado a hablar no cuenta
## como tiempo de trabajo ni hace que el NPC abandone prematuramente su puesto.
func reanudar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minuto_pausa := int(npc.get_meta("dialogo_rutina_pausa_minuto", 0))
	# Si el reloj se retiró durante el diálogo (por ejemplo, al cambiar de zona),
	# no asumir medianoche: eso desplazaría hasta casi un día los anclajes de
	# ocio y de trabajo. Sin hora fiable, la pausa no consume tiempo de rutina.
	var tiene_hora_mundo := tiempo.has("hora_del_dia")
	var minuto_actual := (
		clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
		if tiene_hora_mundo
		else minuto_pausa
	)
	var transcurrido := (
		NPC_SCHEDULE_RULES.calcular_minutos_pausa(minuto_pausa, minuto_actual)
		if tiene_hora_mundo
		else 0
	)
	# La conversación pausa también el bloque de ocio autónomo. Sin desplazar
	# estos anclajes, al despedirse el NPC podría considerar terminada su tarea
	# sólo por el tiempo que pasó hablando con el jugador.
	if npc.has_meta("npc_mind_decision_minuto_inicio"):
		var inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minuto_actual))
		npc.set_meta(
			"npc_mind_decision_minuto_inicio",
			NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(inicio_decision, transcurrido)
		)
	if npc.has_meta("npc_mind_reconsideracion_reintento_minuto"):
		var reintento_decision := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		if reintento_decision >= 0:
			npc.set_meta(
				"npc_mind_reconsideracion_reintento_minuto",
				NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(reintento_decision, transcurrido)
			)
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		var inicio := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minuto_actual))
		npc.set_meta("rutina_puesto_interior_inicio_minuto", posmod(inicio + transcurrido, 1440))
	var direccion_previa: Variant = npc.get_meta("dialogo_direccion_visual_previa", Vector2.DOWN)
	npc.remove_meta("dialogo_rutina_pausada")
	npc.remove_meta("dialogo_rutina_pausa_minuto")
	npc.remove_meta("dialogo_direccion_visual_previa")
	# DialogueSystem pausa el componente CreatureMovement al abrir. La agenda
	# debe quitar esa pausa también cuando ella es quien gestiona el diálogo.
	if npc.is_alive:
		npc.reanudar_movimiento_temporal()
	else:
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_muerto):
			movimiento_muerto.detener()
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		_actualizar_animacion_actividad_interior(npc)
	if direccion_previa is Vector2 and (direccion_previa as Vector2).length_squared() > 0.01:
		npc.mirar_hacia(npc.global_position + (direccion_previa as Vector2) * 100.0)


static func minutos_entre_instantes_dia(minuto_inicio: int, minuto_fin: int) -> int:
	return posmod(minuto_fin - minuto_inicio, 1440)


func _presentador_animacion() -> RefCounted:
	if _animation_presenter == null:
		_animation_presenter = NPC_SCHEDULE_ANIMATION_PRESENTER.new()
		_animation_presenter.call(
			"configurar",
			Callable(self, "_obtener_muebles_por_tokens"),
			Callable(self, "es_ubicacion_hogar"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_jugador_mirada_ocio")
		)
	return _animation_presenter


func _obtener_jugador_mirada_ocio() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _servicio_decision_tiempo_libre() -> RefCounted:
	if not is_instance_valid(_free_time_decision_service):
		_free_time_decision_service = NPC_FREE_TIME_DECISION_SERVICE_SCRIPT.new()
		var callbacks := {
			"resolver_contexto_ocio": Callable(self, "_calcular_contexto_decision_ocio"),
			"filtrar_opciones_alcanzables": Callable(self, "_filtrar_opciones_ocio_alcanzables"),
			"filtrar_opciones_por_tiempo": Callable(self, "_filtrar_opciones_por_tiempo_disponible"),
			"minutos_entre_instantes": Callable(self, "_resolver_minutos_entre_instantes_ocio"),
			"obtener_rasgos": Callable(self, "_resolver_rasgos_personalidad_ocio"),
			"es_ubicacion_hogar": Callable(self, "_resolver_es_ubicacion_hogar_ocio"),
			"obtener_duracion_actividad": Callable(self, "_resolver_duracion_actividad_ocio"),
			"obtener_desplazamiento": Callable(self, "_obtener_desplazamiento_ocio"),
			"obtener_npc_mind": Callable(self, "_obtener_npc_mind_para_ocio")
		}
		_free_time_decision_service.call("configurar", _relationship_system, POSICIONES, callbacks)
	return _free_time_decision_service

func _obtener_npc_mind_para_ocio() -> Node:
	return get_node_or_null("/root/NPCMind")


func _resolver_minutos_entre_instantes_ocio(inicio: int, fin: int) -> int:
	return minutos_entre_instantes_dia(inicio, fin)


func _resolver_rasgos_personalidad_ocio(personalidad: Dictionary) -> Dictionary:
	return obtener_rasgos_personalidad(personalidad)


func _resolver_es_ubicacion_hogar_ocio(ubicacion: String) -> bool:
	return es_ubicacion_hogar(ubicacion)


func _resolver_duracion_actividad_ocio(actividad: String, es_hogar: bool) -> int:
	return obtener_duracion_actividad_interior(actividad, es_hogar)


func _configurar_servicio_economico() -> void:
	if _economy_service == null:
		_economy_service = NPC_SCHEDULE_ECONOMY_SERVICE.new()
	_economy_service.configurar(
		_world_atmosphere,
		_world_items,
		Callable(self, "_clave_fecha_actual"),
		Callable(self, "es_ubicacion_hogar")
	)


func _servicio_reunion_castillo() -> RefCounted:
	if not is_instance_valid(_castle_gathering_service):
		_castle_gathering_service = NPC_CASTLE_GATHERING_SERVICE_SCRIPT.new()
		_castle_gathering_service.call("configurar", {
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"hay_zona_activa": Callable(self, "_hay_zona_activa_reunion_castillo"),
			"obtener_relacion": Callable(self, "_obtener_relacion_vinculo_castillo")
		})
	return _castle_gathering_service


func _hay_zona_activa_reunion_castillo() -> bool:
	return is_instance_valid(_zona)


func _obtener_relacion_vinculo_castillo(personaje_a: String, personaje_b: String) -> Dictionary:
	if is_instance_valid(_relationship_system):
		return _relationship_system.obtener_relacion_entre_npc(personaje_a, personaje_b)
	return RelationshipSystem.obtener_relacion_entre_npc(personaje_a, personaje_b)


func _servicio_evacuacion_invasion() -> RefCounted:
	if not is_instance_valid(_invasion_evacuation_service):
		_invasion_evacuation_service = NPC_SCHEDULE_INVASION_EVACUATION_SERVICE_SCRIPT.new()
		_invasion_evacuation_service.call("configurar", {
			"obtener_zona": Callable(self, "_obtener_zona_evacuacion"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"finalizar_actividad_social": Callable(self, "_finalizar_actividad_social"),
			"obtener_hogar": Callable(self, "_obtener_hogar_evacuacion"),
			"obtener_espera_reintento": Callable(self, "_obtener_espera_reintento_evacuacion"),
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"obtener_tipo_zona_actual": Callable(self, "_obtener_tipo_zona_actual_evacuacion"),
			"aplicar_rutina": Callable(self, "_aplicar_rutina")
		})
	return _invasion_evacuation_service


func _obtener_zona_evacuacion() -> Node:
	return _zona


func _obtener_hogar_evacuacion(nombre_npc: String) -> String:
	return candidatos_hogar_por_identidad(nombre_npc)


func _obtener_espera_reintento_evacuacion(intentos: int, identidad: String) -> int:
	return obtener_espera_reintento_ruta_ms(intentos, identidad)


func _obtener_tipo_zona_actual_evacuacion() -> String:
	if is_instance_valid(_zone_manager) and _zone_manager.has_method("obtener_tipo_actual"):
		return str(_zone_manager.call("obtener_tipo_actual"))
	return ""


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	relationship_system: RelationshipSystemService = null,
	navigation_system: NPCNavigationSystem = null,
	world_items: GarliaWorldItems = null,
	conversation_system: Node = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_relationship_system = relationship_system
	_free_time_decision_service = null
	_npc_navigation_system = navigation_system
	_world_items = world_items
	_npc_conversation_system = conversation_system
	_social_objective_service = null
	_castle_gathering_service = null
	_invasion_evacuation_service = null
	_configurar_servicio_economico()
	if is_instance_valid(_npc_navigation_system):
		if not _npc_navigation_system.malla_reconstruida.is_connected(_reiniciar_rutas_npc_tras_reconstruccion):
			_npc_navigation_system.malla_reconstruida.connect(_reiniciar_rutas_npc_tras_reconstruccion)
	add_to_group("npc_schedule_system")


static func tiene_ubicacion(clave: String) -> bool:
	return POSICIONES.has(clave.strip_edges().to_lower())


## Devuelve el punto exterior real al que debe dirigirse una rutina.
## Los edificios usan el umbral; los espacios abiertos conservan su ancla.
static func obtener_destino_local_ubicacion(clave_ubicacion: String) -> Vector2:
	var clave := clave_ubicacion.strip_edges().to_lower()
	if ENTRADAS_INTERIORES.has(clave):
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		return entrada.get("pos", POSICIONES.get(clave, Vector2.ZERO)) + Vector2(0.0, 28.0)
	return POSICIONES.get(clave, Vector2.ZERO)




static func obtener_posicion_inicial(clave: String) -> Vector2:
	var buscada := clave.strip_edges().to_lower()
	var posicion: Variant = POSICIONES.get(buscada, POSICIONES["plaza"])
	if posicion is Vector2:
		return posicion
	return Vector2.ZERO


static func obtener_clave_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> String:
	var clave := nombre_npc.strip_edges().to_lower()
	var ubicacion := str(HOGARES_NPC.get(clave, ubicacion_respaldo)).strip_edges().to_lower()
	return ubicacion if POSICIONES.has(ubicacion) else "plaza"


## En una vivienda el habitante conserva su puesto durante toda la actividad.
## En edificios públicos puede rotar de estación, pero sólo en intervalos amplios.
static func es_ubicacion_hogar(edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id)
static func obtener_indice_puesto_interior(
	nombre_npc: String,
	edificio_id: String,
	actividad: String,
	minutos: int,
	cantidad_puestos: int
) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_indice_puesto_interior(
		nombre_npc, edificio_id, actividad, minutos, cantidad_puestos
	)
static func obtener_posicion_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> Vector2:
	return obtener_posicion_inicial(obtener_clave_hogar(nombre_npc, ubicacion_respaldo))

## Identifica el lugar físico a partir de la posición local de Torres.
## Para interiores se usa el identificador real del edificio; para exteriores,
## la proximidad a una puerta o al área común. No confunde el destino planeado
## con una llegada efectiva.
static func detectar_ubicacion_cercana(
	posicion_local: Vector2,
	edificio_actual: String = "",
	radio_exterior: float = 96.0
) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		for clave in ENTRADAS_INTERIORES:
			var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
			if str(entrada.get("id", "")).strip_edges().to_lower() == edificio_id:
				return {
					"clave": str(clave),
					"tipo": "interior",
					"distancia": 0.0,
					"confianza": 1.0
				}
		return {}

	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {
			"clave": mejor_clave,
			"tipo": "exterior_edificio",
			"distancia": mejor_distancia,
			"confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)
		}

	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {
			"clave": "plaza",
			"tipo": "espacio_publico",
			"distancia": distancia_plaza,
			"confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)
		}
	return {}


## Evita que dos ubicaciones cercanas alternen por pequeñas variaciones de posición.
## La ubicación anterior sólo se conserva mientras siga dentro de su radio físico;
## nunca mantiene un lugar después de que el NPC realmente se aleja.
static func estabilizar_deteccion_ubicacion(
	posicion_local: Vector2,
	deteccion_actual: Dictionary,
	ubicacion_previa: String,
	margen: float = 18.0
) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual:
		return deteccion_actual
	if not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual

	var entrada: Dictionary = ENTRADAS_INTERIORES[anterior]
	var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
	var distancia_anterior := posicion_local.distance_to(puerta)
	var limite := 96.0
	if distancia_anterior > limite:
		return deteccion_actual
	var distancia_actual := float(deteccion_actual.get("distancia", INF))
	if distancia_anterior > distancia_actual + maxf(margen, 0.0):
		return deteccion_actual
	return {
		"clave": anterior,
		"tipo": "exterior_edificio",
		"distancia": distancia_anterior,
		"confianza": clampf(1.0 - distancia_anterior / limite, 0.0, 1.0)
	}




func actualizar(delta: float = INTERVALO_ACTUALIZACION) -> void:
	_tiempo_actualizacion += delta
	if _tiempo_actualizacion < INTERVALO_ACTUALIZACION:
		return
	_tiempo_actualizacion = 0.0

	if not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		if is_instance_valid(_npc_navigation_system):
			_npc_navigation_system.invalidar()
		_zona = null
		return
	if not is_instance_valid(_world_atmosphere):
		return

	var zona_actual := _zone_manager.obtener_zona_actual() as Node2D
	if not is_instance_valid(zona_actual):
		return
	_zona = zona_actual
	if not is_instance_valid(_npc_navigation_system):
		return
	# El servicio construye y vigila la malla; la agenda sólo continúa cuando
	# la geometría de Torres está lista para calcular rutas.
	if not _npc_navigation_system.actualizar(zona_actual, delta):
		return

	var tiempo := _world_atmosphere.obtener_tiempo()
	if not (tiempo.get("calendario_cargado", false) == true):
		return

	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)

	_npcs_actualizacion.clear()
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			_npcs_actualizacion.append(candidato)
	_registrar_importacion_diaria_harina_saira(_npcs_actualizacion)
	_actualizacion_en_curso = true
	_tiempo_mundo_actualizacion = tiempo
	_jugador_actualizacion = get_tree().get_first_node_in_group("player") as Node2D
	for npc_variant in _npcs_actualizacion:
		if not npc_variant is Creature:
			continue
		var npc := npc_variant as Creature
		if not npc_en_arbol_y_no_eliminado(npc):
			continue
		# Un NPC muerto conserva su instancia para que el estado visual no se
		# confunda con una baja del catálogo, pero nunca debe reanudar rutinas.
		if not npc.is_alive:
			_limpiar_estado_npc_muerto(npc)
			continue
		_registrar_nomina_diaria_npc(npc)
		_actualizar_deteccion_ubicacion(npc)
		_actualizar_mente_npc(npc, minutos, tiempo)
		if bool(npc.get_meta("invasion_evacuando", false)):
			_actualizar_evacuacion_invasion(npc)
			continue
		var es_hora_de_dormir := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
		if es_hora_de_dormir:
			# Las conversaciones ambientales también podían retener al NPC antes
			# de que el planificador aplicara su rutina de regreso al hogar.
			if (npc.get_meta("_conversacion_ambiental_activa", false) == true):
				npc.remove_meta("_conversacion_ambiental_activa")
				var movimiento_nocturno := npc.get_node_or_null("CreatureMovement") as CreatureMovement
				if is_instance_valid(movimiento_nocturno):
					movimiento_nocturno.detener_por_rutina()
				npc.set_meta("rutina_en_transito", false)
				npc.set_meta("rutina_firma", "")
			if (npc.get_meta("actividad_social_activa", false) == true) or (npc.get_meta("acercamiento_social_activo", false) == true):
				_finalizar_actividad_social(npc)
		if _actualizar_actividad_social(npc, delta):
			continue
		if _actualizar_objetivo_social_npc(npc, delta, minutos):
			continue
		# Los NPC exteriores pueden estar ocultos porque el jugador está dentro
		# de otro edificio. Sus horarios siguen avanzando en segundo plano.
		_aplicar_rutina(npc, dia_semana, minutos)
		_actualizar_paseo_ambiental_exterior(npc, minutos)
	_actualizacion_en_curso = false
	_npcs_actualizacion.clear()
	_jugador_actualizacion = null
	_tiempo_mundo_actualizacion.clear()
	_separar_npcs_superpuestos()
	# Si el jugador cargó una partida dentro de un edificio, algunos NPC
	# pueden materializarse después de reconstruir la habitación. Una vez que
	# sus rutinas están actualizadas, incorporar a los que trabajan allí.
	if is_instance_valid(_zona) and _zona.has_method("sincronizar_npcs_del_interior"):
		_zona.call("sincronizar_npcs_del_interior")
	_actualizar_interaccion_panaderia()
	_sincronizar_stock_pan_saira()


## Libera una sola vez las tareas temporales de un habitante que acaba de morir.
## La instancia permanece en escena para su transición visual, pero no puede
## seguir reteniendo a su compañero ni una reserva de puesto.
func _limpiar_estado_npc_muerto(npc: Creature, mind_override: Node = null) -> void:
	if not is_instance_valid(npc) or npc.get_meta("_npc_estado_muerte_limpiado", false):
		return
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if not objetivo.is_empty():
		var mind := mind_override if is_instance_valid(mind_override) else get_node_or_null("/root/NPCMind")
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if is_instance_valid(mind) and mind.has_method("completar_objetivo"):
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		else:
			_liberar_reserva_objetivo_social(npc, str(objetivo.get("objetivo_personaje", "")))
			for clave_objetivo in [
				"npc_objetivo_social", "npc_objetivo_social_tiempo",
				"npc_objetivo_social_espera", "npc_objetivo_social_en_curso",
				"npc_objetivo_social_ultima_posicion", "npc_objetivo_social_ultimo_progreso_ms"
			]:
				npc.remove_meta(clave_objetivo)
			_limpiar_reintento_objetivo_social(npc)
	_finalizar_actividad_social(npc)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		# También liberar la pausa temporal: si la instancia se recicla o revive,
		# no debe heredar el bloqueo del diálogo que precedió a la muerte.
		movimiento.reanudar_temporalmente()
		movimiento.detener()
	for clave in METADATOS_RUTINA_TEMPORALES_MUERTE:
		npc.remove_meta(clave)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("_npc_estado_muerte_limpiado", true)


## Mantiene los métodos de agenda consumidos por el administrador de invasiones.
func iniciar_evacuacion_invasion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	return bool(_servicio_evacuacion_invasion().call(
		"iniciar_evacuacion", npc, candidatos_refugio,
		hay_amenaza_interior, distancia_castillo_maxima
	))


func _actualizar_evacuacion_invasion(npc: Creature) -> void:
	_servicio_evacuacion_invasion().call("actualizar", npc)


func finalizar_evacuacion_invasion() -> void:
	_servicio_evacuacion_invasion().call("finalizar_evacuacion")


## Reserva temporalmente el movimiento de un NPC para que pueda acercarse
## al jugador usando la misma malla AStar de sus rutinas habituales.
func iniciar_acercamiento_social(npc: Creature, jugador: Node2D) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(jugador):
		return false
	if not _navegacion_lista():
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false

	var hacia_npc := jugador.global_position.direction_to(npc.global_position)
	if hacia_npc.length_squared() <= 0.001:
		hacia_npc = Vector2.RIGHT
	var direcciones: Array[Vector2] = [
		hacia_npc,
		Vector2.RIGHT,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.UP,
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized()
	]
	for direccion in direcciones:
		var destino := jugador.global_position + direccion * 48.0
		var ruta := _crear_ruta(npc.global_position, destino)
		if ruta.is_empty():
			continue
		npc.set_meta("acercamiento_social_activo", true)
		movimiento.establecer_ruta(ruta)
		return true
	return false



## Envía temporalmente a un NPC a una actividad cotidiana. Al terminar,
## recupera su rutina desde la posición alcanzada.
func iniciar_actividad_social(npc: Creature, destino_local: Vector2, duracion: float = 5.0) -> bool:
	if not is_instance_valid(npc) or not _navegacion_lista() or not is_instance_valid(_zona):
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false
	var destino_global := _zona.to_global(destino_local)
	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		return false
	npc.set_meta("actividad_social_activa", true)
	npc.set_meta("actividad_social_tiempo", maxf(duracion, 1.0))
	npc.set_meta("actividad_social_destino_global", destino_global)
	npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
	npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	movimiento.establecer_ruta(ruta)
	return true


func _actualizar_actividad_social(npc: Creature, delta: float) -> bool:
	if not (npc.get_meta("actividad_social_activa", false) == true):
		return false
	if _esta_lloviendo_en_posicion(npc.global_position):
		# La actividad al aire libre se interrumpe para que la rutina normal
		# pueda enviarlo a un edificio cercano.
		_finalizar_actividad_social(npc)
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		_finalizar_actividad_social(npc)
		return false
	if actividad_social_bloqueada(npc):
		# El reloj de la actividad se pausa mientras otro sistema controla al NPC.
		# Reiniciar la referencia evita detectar el diálogo/cinemática como atasco.
		npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
		npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
		return true
	var destino_variant: Variant = npc.get_meta("actividad_social_destino_global", null)
	if not destino_variant is Vector2:
		_finalizar_actividad_social(npc)
		return false
	if movimiento.rutina_terminada():
		# Una reconstrucción de navegación o una interrupción puede detener la
		# ruta antes de llegar. No consumir el tiempo de actividad hasta alcanzar
		# realmente el punto reservado.
		if npc.global_position.distance_to(destino_variant) > DISTANCIA_LLEGADA:
			var ruta_reanudada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_reanudada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_reanudada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
			return true
	else:
		var ahora_ms := Time.get_ticks_msec()
		var ultima_posicion_variant: Variant = npc.get_meta(
			"actividad_social_ultima_posicion", npc.global_position
		)
		var ultima_posicion: Vector2 = (
			ultima_posicion_variant if ultima_posicion_variant is Vector2 else npc.global_position
		)
		var ultimo_progreso_ms := int(
			npc.get_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		)
		if npc.global_position.distance_to(ultima_posicion) >= 8.0:
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		elif ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
			var ruta_recalculada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_recalculada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_recalculada)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		return true
	npc.set_meta("rutina_en_transito", false)
	var restante := float(npc.get_meta("actividad_social_tiempo", 5.0)) - maxf(delta, 0.0)
	npc.set_meta("actividad_social_tiempo", restante)
	if restante <= 0.0:
		_finalizar_actividad_social(npc)
	return true


func _finalizar_actividad_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.remove_meta("actividad_social_activa")
	npc.remove_meta("actividad_social_tiempo")
	npc.remove_meta("actividad_social_destino_global")
	npc.remove_meta("actividad_social_ultima_posicion")
	npc.remove_meta("actividad_social_ultimo_progreso_ms")
	npc.remove_meta("acercamiento_social_activo")
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


## Al terminar o cancelar la iniciativa, el NPC retoma su destino canónico
## desde la posición actual, sin perder su horario.
func finalizar_acercamiento_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if not npc.is_alive:
		npc.remove_meta("acercamiento_social_activo")
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_muerto != null:
			movimiento_muerto.reanudar_temporalmente()
			movimiento_muerto.detener_por_rutina()
		return
	npc.remove_meta("acercamiento_social_activo")
	# El diálogo ya reanudó el movimiento temporal. Detener primero la ruta
	# de acercamiento evita que sobreviva si falta contexto para restaurar
	# la rutina canónica (por ejemplo, durante una transición de zona).
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	if not is_instance_valid(_world_atmosphere) or not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres" or not _navegacion_lista():
		return
	var tiempo := _obtener_tiempo_actual()
	if not (tiempo.get("calendario_cargado", false) == true):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_aplicar_rutina(npc, dia_semana, minutos)


func _navegacion_lista() -> bool:
	return is_instance_valid(_npc_navigation_system) and _npc_navigation_system.esta_lista()


func _crear_ruta(origen: Vector2, destino: Vector2) -> PackedVector2Array:
	if not _navegacion_lista():
		return PackedVector2Array()
	return _npc_navigation_system.crear_ruta(origen, destino)


func _reiniciar_rutas_npc_tras_reconstruccion(celdas_modificadas: Array[Vector2] = []) -> void:
	for npc_variant in _obtener_npcs_torres():
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc.is_alive:
			continue
		if bool(npc.get_meta("acercamiento_social_activo", false)):
			continue
		# Un encuentro social que falló al calcular ruta no tiene ruta activa
		# que pueda intersectar celdas. Si la geometría cambió, liberar su
		# backoff para que el objetivo pruebe de nuevo en el siguiente tick.
		var objetivo_social: Variant = npc.get_meta("npc_objetivo_social", {})
		if (
			not celdas_modificadas.is_empty()
			and objetivo_social is Dictionary
			and not (objetivo_social as Dictionary).is_empty()
			and bool(npc.get_meta("npc_objetivo_social_ruta_fallida", false))
		):
			_limpiar_reintento_objetivo_social(npc)
		var ruta_fallida := bool(npc.get_meta("rutina_ruta_fallida", false))
		var en_transito := bool(npc.get_meta("rutina_en_transito", false))
		if not ruta_fallida and not en_transito:
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento == null:
			continue
		# Los destinos fallidos vuelven a probarse cuando cambia la geometría.
		# Una ruta activa sólo se reinicia si uno de sus waypoints pendientes
		# coincide con una celda que cambió de bloqueada a libre o viceversa.
		if en_transito and not ruta_fallida:
			if not movimiento.rutina_ruta_afectada_por_celdas(celdas_modificadas):
				continue
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		npc.remove_meta("rutina_ultima_posicion_vigilada")
		npc.remove_meta("rutina_ultimo_progreso_ms")
		npc.set_meta("rutina_firma", "")
		if bool(npc.get_meta("actividad_social_activa", false)):
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())


func _resolver_rutina_base_y_eventos(
	npc: Creature,
	dia_semana: int,
	minutos: int,
	nombre_para_descanso: String
) -> Dictionary:
	var rutinas_variant: Variant = npc.datos.get("rutinas", [])
	var rutina: Dictionary
	# Elian mantiene la panadería abierta durante la última hora de compras.
	# Es un ajuste local de la simulación: no modifica horarios canónicos en Supabase.
	if nombre_para_descanso == "elian" and rutinas_variant is Array:
		# Sólo se reemplaza el diccionario de cierre; el resto del calendario se comparte en lectura.
		var rutinas_elian: Array = (rutinas_variant as Array).duplicate()
		for indice_rutina in range(rutinas_elian.size()):
			var rutina_variant: Variant = rutinas_elian[indice_rutina]
			if rutina_variant is Dictionary and str(rutina_variant.get("clave", "")) == "cerrar_panaderia":
				var cierre: Dictionary = rutina_variant.duplicate(true)
				cierre["hora_fin"] = "17:00"
				rutinas_elian[indice_rutina] = cierre
		rutinas_variant = rutinas_elian
	# El índice 4 representa el día número 5 del calendario: descanso para
	# todos los NPC con oficio. Los habitantes sin oficio conservan sus rutinas.
	if dia_semana == 4 and (not (npc.get_meta("habitante_sin_oficio", false) == true) or nombre_para_descanso in ["mara", "ivo", "nima"]):
		rutina = _seleccionar_rutina_dia_libre(npc, minutos)
	else:
		rutina = _seleccionar_rutina(rutinas_variant, dia_semana, minutos, npc.get_nombre_visual())

	# La reunión nocturna se añade después como actividad social opcional
	# para grupos disponibles; trabajo, invitaciones y eventos conservan prioridad.
	# Las rutinas de trabajo y los horarios canónicos permanecen intactos.
	# Sólo se matizan los momentos libres con actividades propias.
	rutina = _aplicar_variacion_tiempo_libre(npc, rutina, dia_semana, minutos)

	# Una invitación aceptada ocupa únicamente una franja libre del día acordado.
	var invitacion := _obtener_rutina_invitacion(npc, rutina, minutos)
	if not invitacion.is_empty():
		rutina = invitacion

	# Los acontecimientos comunitarios sólo ocupan horas libres o días de
	# descanso. Nunca desplazan a un NPC de su trabajo, guardia o investigación.
	var evento_comunitario: Dictionary = _obtener_evento_comunitario(dia_semana, minutos)
	if not evento_comunitario.is_empty() and _puede_participar_en_evento(rutina):
		var clave_evento := str(evento_comunitario.get("clave", ""))
		var desplazamiento_evento := _obtener_desplazamiento_evento(
			npc.get_nombre_visual(), clave_evento
		)
		rutina = {
			"clave": clave_evento,
			"ubicacion_clave": "plaza",
			"actividad_clave": str(evento_comunitario.get("actividad", "participar_en_evento")),
			"variacion_posicion": desplazamiento_evento,
			"activo": true
		}
		npc.set_meta("evento_comunitario_actual", clave_evento)
		npc.set_meta("evento_comunitario_datos", evento_comunitario.duplicate(true))
		_notificar_evento_comunitario(evento_comunitario)
	else:
		npc.set_meta("evento_comunitario_actual", "")
		npc.remove_meta("evento_comunitario_datos")

	# El encuentro de tres sólo puede usar tiempo libre que no esté reservado
	# por invitaciones ni acontecimientos comunitarios.
	var encuentro_trio := _obtener_rutina_encuentro_trio(
		npc, dia_semana, minutos, rutina, evento_comunitario
	)
	if not encuentro_trio.is_empty():
		rutina = encuentro_trio

	return {
		"rutinas": rutinas_variant,
		"rutina": rutina,
		"evento_comunitario": evento_comunitario
	}


func _aplicar_rutina(npc: Creature, dia_semana: int, minutos: int) -> void:
	# La conversación con el jugador congela la agenda completa, no sólo el
	# movimiento. Evita que un cambio de horario saque al NPC de su tarea
	# mientras el diálogo sigue abierto.
	if npc.get_meta("dialogo_rutina_pausada", false):
		return
	var horario_nocturno := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
	if horario_nocturno and ((npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true)):
		# Cancela acercamientos y charlas iniciadas antes de la hora de dormir.
		_finalizar_actividad_social(npc)
	elif (npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true):
		return
	var nombre_para_descanso := npc.get_nombre_visual().strip_edges().to_lower()
	var hogar_respaldo := obtener_clave_hogar(nombre_para_descanso, "plaza")
	var seleccion_rutina := _resolver_rutina_base_y_eventos(
		npc, dia_semana, minutos, nombre_para_descanso
	)
	var rutinas_variant: Variant = seleccion_rutina.get("rutinas", [])
	var rutina: Dictionary = seleccion_rutina.get("rutina", {})
	var evento_comunitario: Dictionary = seleccion_rutina.get("evento_comunitario", {})

	# En horario comercial, algunos vecinos cubren puestos por turnos.
	# Los trabajos esenciales y los eventos comunitarios conservan prioridad.
	rutina = _aplicar_turno_comercio_rotativo(npc, rutina, dia_semana, minutos)

	var nombre_npc := nombre_para_descanso
	if nombre_npc in ["abel", "liam"] and (not rutinas_variant is Array or (rutinas_variant as Array).is_empty()) and dia_semana != 4:
		rutina = _seleccionar_rutina_respaldo_castillo(minutos)

	# Prioridad nocturna global: ninguna rutina de ocio, evento comunitario,
	# invitación o encuentro puede concentrar habitantes en la plaza/castillo.
	# Cada NPC vuelve a su hogar para dormir; los turnos laborales explícitos
	# se mantienen únicamente si están marcados como trabajo/guardia.
	if horario_nocturno:
		var actividad_previa := str(rutina.get("actividad_clave", "")).strip_edges().to_lower()
		var es_turno_esencial := (
			actividad_previa.contains("trabaj")
			or actividad_previa.contains("guard")
			or actividad_previa.contains("vigilar")
			or actividad_previa.contains("investig")
		)
		if not es_turno_esencial:
			var hogar_nocturno := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
			if not POSICIONES.has(hogar_nocturno):
				hogar_nocturno = hogar_respaldo
			rutina = {
				"clave": "dormir_en_hogar",
				"ubicacion_clave": hogar_nocturno,
				"actividad_clave": "dormir"
			}
			npc.set_meta("evento_comunitario_actual", "")
			npc.remove_meta("evento_comunitario_datos")

	# Las reuniones nocturnas automáticas están desactivadas: al llegar la noche,
	# los habitantes libres deben regresar a sus hogares para dormir.

	var ubicacion_respaldo := str(npc.datos.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	var hogar := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
	if not POSICIONES.has(hogar):
		hogar = hogar_respaldo
	var esta_en_horario := not rutina.is_empty()
	if rutinas_variant is Array and (rutinas_variant as Array).is_empty() and nombre_npc not in ["abel", "liam"] and dia_semana != 4:
		var firma_aviso := "rutinas_vacias:" + nombre_npc
		if str(npc.get_meta("rutina_error_firma", "")) != firma_aviso:
			push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no recibió rutinas desde WorldData; ubicación de trabajo=" + ubicacion_respaldo + ". No se confundirá ese campo con su hogar.")
			npc.set_meta("rutina_error_firma", firma_aviso)
	var clave_rutina := str(rutina.get("clave", "regreso_hogar")).strip_edges()
	if clave_rutina != "reunion_nocturna_castillo":
		for clave_social_castillo in [
			"grupo_social_castillo_id", "grupo_social_castillo_nombres",
			"puesto_social_castillo", "reunion_castillo_fase",
			"reunion_castillo_firma_asistentes", "reunion_castillo_dia"
		]:
			npc.remove_meta(clave_social_castillo)
	var ubicacion := str(rutina.get("ubicacion_clave", hogar)).strip_edges().to_lower()
	var actividad := str(rutina.get("actividad_clave", "volver_a_casa" if not esta_en_horario else "descansar")).strip_edges()
	if actividad.is_empty():
		actividad = "descansar"
	# Cuando termina el horario y no hay una actividad especial, cada habitante
	# regresa a su hogar al comenzar la noche. Las reuniones, invitaciones y
	# turnos activos conservan prioridad porque ya producen una rutina propia.
	if not esta_en_horario and horario_nocturno:
		clave_rutina = "dormir_en_hogar"
		ubicacion = hogar
		actividad = "dormir"
	# Ivo sólo va a comprar pan si Elian tiene turno en la panadería en
	# este mismo tramo. Si no coincide, aprovecha ese rato en la plaza.
	if nombre_npc == "ivo" and ubicacion == "panaderia" and not _el_npc_tiene_rutina_en_ubicacion("elian", "panaderia", dia_semana, minutos):
		clave_rutina = "ivo_paseo_sin_panadero"
		ubicacion = "plaza"
		actividad = "pasear_y_saludar"
		rutina["actividad_clave"] = actividad
		rutina["variacion_posicion"] = Vector2(18.0, 132.0)

	# Conserva la actividad relevante para los diálogos de la reunión nocturna.
	var tiempo_resumen: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	_actualizar_resumen_diario_reunion(npc, tiempo_resumen, clave_rutina, actividad, ubicacion)

	if ubicacion.is_empty() or ubicacion == "null" or not POSICIONES.has(ubicacion):
		ubicacion = hogar

	var contexto_clima := _ajustar_rutina_por_clima(
		npc, clave_rutina, ubicacion, actividad, hogar, esta_en_horario
	)
	clave_rutina = str(contexto_clima.get("clave_rutina", clave_rutina))
	ubicacion = str(contexto_clima.get("ubicacion", ubicacion))
	actividad = str(contexto_clima.get("actividad", actividad))
	esta_en_horario = bool(contexto_clima.get("esta_en_horario", esta_en_horario))

	var firma_anterior := str(npc.get_meta("rutina_firma", ""))
	var firma_diagnostico := str(npc.get_meta("rutina_diagnostico", ""))
	var diagnostico_actual := "%s|%s|%s|%d" % [clave_rutina, ubicacion, actividad, dia_semana]
	if firma_diagnostico != diagnostico_actual:
		npc.set_meta("rutina_diagnostico", diagnostico_actual)
	var variacion_posicion: Vector2 = rutina.get("variacion_posicion", Vector2.ZERO)
	var firma_nueva := clave_rutina + "|" + ubicacion + "|" + actividad + "|" + str(variacion_posicion)
	if firma_anterior != firma_nueva:
		if not _esperar_desfase_cambio_rutina(npc, firma_nueva):
			return
		npc.remove_meta("rutina_destino_alcanzado")
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.remove_meta("rutina_paseo_exterior_siguiente")
		_limpiar_reintentos_ruta(npc)
	var edificio_variant: Variant = ENTRADAS_INTERIORES.get(ubicacion, {})
	var edificio: Dictionary = edificio_variant if edificio_variant is Dictionary else {}
	var edificio_id := str(edificio.get("id", ""))
	var esta_dentro: bool = npc.get_meta("rutina_en_edificio", false) == true
	var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))

	# Si cambió de destino mientras estaba dentro, sale desde la puerta antes
	# de comenzar la nueva ruta. El nodo sigue siendo la misma instancia.
	if esta_dentro and edificio_id != edificio_actual:
		_salir_de_edificio_para_cambiar_rutina(npc, edificio_actual)

	# Si la actividad cambia pero sigue en el mismo edificio, permanece dentro.
	# Durante la reunión nocturna, además rota entre pequeños grupos del salón.
	if esta_dentro and edificio_id == edificio_actual:
		_actualizar_rutina_interior(npc, edificio_actual, minutos, actividad)
		npc.set_meta("actividad_actual", actividad)
		_actualizar_animacion_actividad_interior(npc)
		if clave_rutina == "reunion_nocturna_castillo":
			_actualizar_movimiento_reunion_castillo(npc, minutos)
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
			npc.set_meta("rutina_en_transito", false)
			npc.remove_meta("viajando")
		else:
			npc.datos["actividad_actual"] = actividad
		npc.set_meta("rutina_firma", firma_nueva)
		npc.set_meta("rutina_actual", clave_rutina)
		npc.set_meta("rutina_ubicacion", ubicacion)
		npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
		npc.set_meta("rutina_edificio_objetivo", edificio_id)
		return

	if firma_anterior == firma_nueva:
		_actualizar_ruta_existente(
			npc, firma_nueva, ubicacion, edificio, edificio_id, esta_dentro
		)
		return
	var destino_local := _resolver_destino_rutina_local_actual(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	var destino_global := _zona.to_global(destino_local)
	if clave_rutina.begins_with("encuentro_trio_"):
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 7 + posmod(hash(npc.get_nombre_visual()), 5), 1440))
	if ubicacion == "plaza":
		npc.set_meta("rutina_ancla_ocio", destino_global)
	else:
		npc.remove_meta("rutina_ancla_ocio")
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no tiene CreatureMovement.")
		return

	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		var ruta := _crear_ruta(npc.global_position, destino_global)
		npc.set_meta("rutina_destino_global", destino_global)
		if ruta.is_empty():
			if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
				push_warning("NPCScheduleSystem: no se encontró una ruta transitable para " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará.")
				npc.set_meta("rutina_error_firma", firma_nueva)
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_firma", firma_nueva)
			_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
			npc.set_meta("rutina_en_transito", false)
			return
		npc.set_meta("rutina_error_firma", "")
		npc.set_meta("rutina_ruta_fallida", false)
		npc.remove_meta("rutina_ruta_reintento_ms")
		npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
		npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
		movimiento.establecer_ruta(ruta)
		npc.set_meta("rutina_en_transito", true)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)

	npc.set_meta("rutina_firma", firma_nueva)
	npc.set_meta("rutina_actual", clave_rutina)
	npc.set_meta("rutina_ubicacion", ubicacion)
	npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
	npc.set_meta("rutina_edificio_objetivo", edificio_id)
	npc.datos["actividad_actual"] = actividad
	# La observación se intenta después de resolver el desplazamiento y actualizar
	# la rutina; así sólo cuenta cuando el NPC ya llegó al punto del evento.
	if (
		not evento_comunitario.is_empty()
		and str(rutina.get("clave", "")) == str(evento_comunitario.get("clave", ""))
	):
		_registrar_observacion_evento_comunitario(npc, evento_comunitario)




## Ajusta actividades exteriores y refugios según el clima actual.
func _ajustar_rutina_por_clima(
	npc: Creature,
	clave_rutina: String,
	ubicacion: String,
	actividad: String,
	hogar: String,
	esta_en_horario: bool
) -> Dictionary:
	# Los NPC que ya están dentro o cuyo trabajo ocurre en un edificio continúan allí.
	var clima_lluvioso := _esta_lloviendo_en_posicion(npc.global_position)
	var esta_en_edificio: bool = npc.get_meta("rutina_en_edificio", false) == true
	if not clima_lluvioso:
		npc.remove_meta("refugio_lluvia_clave")
		npc.remove_meta("reaccion_climatica")
	elif esta_en_edificio and clave_rutina != "reunion_nocturna_castillo":
		# Si ya encontró techo, permanece allí mientras siga lloviendo,
		# aunque su horario habitual indique una actividad exterior.
		var edificio_actual_meta := str(npc.get_meta("rutina_edificio_id", ""))
		for clave_refugio_variant in ENTRADAS_INTERIORES:
			var entrada_refugio: Dictionary = ENTRADAS_INTERIORES[clave_refugio_variant]
			if str(entrada_refugio.get("id", "")) == edificio_actual_meta:
				ubicacion = str(clave_refugio_variant)
				actividad = "resguardarse_de_la_lluvia"
				clave_rutina = "refugio_lluvia"
				esta_en_horario = true
				npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
				break
	elif clave_rutina != "reunion_nocturna_castillo" and not ENTRADAS_INTERIORES.has(ubicacion):
		var refugio_guardado := str(npc.get_meta("refugio_lluvia_clave", "")).strip_edges()
		var refugio := refugio_guardado if ENTRADAS_INTERIORES.has(refugio_guardado) else _seleccionar_refugio_lluvia(npc, hogar)
		if not refugio.is_empty():
			npc.set_meta("refugio_lluvia_clave", refugio)
			npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
			ubicacion = refugio
			actividad = "resguardarse_de_la_lluvia"
			clave_rutina = "refugio_lluvia"
			esta_en_horario = true
	return {
		"clave_rutina": clave_rutina,
		"ubicacion": ubicacion,
		"actividad": actividad,
		"esta_en_horario": esta_en_horario
	}


func _actualizar_ruta_existente(
	npc: Creature,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String,
	esta_dentro: bool
) -> void:
	if esta_dentro:
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return

	if movimiento.rutina_terminada():
		_resolver_llegada_rutina(npc, movimiento, edificio_id)
	elif movimiento.rutina_en_ejecucion():
		_vigilar_progreso_ruta_npc(npc, movimiento, firma_nueva, ubicacion)
	else:
		_reintentar_ruta_existente(
			npc, movimiento, firma_nueva, ubicacion, edificio, edificio_id
		)


func _resolver_llegada_rutina(
	npc: Creature,
	movimiento: CreatureMovement,
	edificio_id: String
) -> void:
	var destino: Variant = npc.get_meta("rutina_destino_global", null)
	if ha_llegado_a_destino(npc.global_position, destino):
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	# En exteriores basta con alcanzar el umbral; no recalcular AStar para
	# perseguir un punto exacto que ya está dentro de la tolerancia.
	movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_destino_alcanzado", true)
	_limpiar_reintentos_ruta(npc)
	for clave in [
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados"
	]:
		npc.remove_meta(clave)


func _vigilar_progreso_ruta_npc(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String
) -> void:
	npc.set_meta("rutina_en_transito", true)
	var movimiento_bloqueado: bool = (
		npc.get_meta("conversacion_npc_bloqueada", false) == true
		or npc.get_meta("dialogo_rutina_pausada", false) == true
		or npc.get_meta("_conversacion_ambiental_activa", false) == true
		or npc.get_meta("cinematica_npc_activa", false) == true
	)
	var ahora_ms := Time.get_ticks_msec()
	if movimiento_bloqueado:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return

	var cediendo_paso: bool = npc.get_meta("rutina_cediendo_paso", false) == true
	var inicio_cesion_ms := int(npc.get_meta("rutina_cediendo_paso_desde_ms", ahora_ms))
	if cediendo_paso and ahora_ms - inicio_cesion_ms < 4500:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return
	if cediendo_paso:
		npc.remove_meta("rutina_cediendo_paso")
		npc.remove_meta("rutina_cediendo_paso_desde_ms")

	var ultima_posicion_variant: Variant = npc.get_meta(
		"rutina_ultima_posicion_vigilada", npc.global_position
	)
	var ultima_posicion: Vector2 = (
		ultima_posicion_variant
		if ultima_posicion_variant is Vector2
		else npc.global_position
	)
	var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", ahora_ms))
	if ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms
	):
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_programar_reintento_ruta(npc, ahora_ms, firma_nueva)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		if str(npc.get_meta("rutina_atasco_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: ruta bloqueada para "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se recalculará."
			)
			npc.set_meta("rutina_atasco_firma", firma_nueva)
	elif npc.global_position.distance_to(ultima_posicion) >= 8.0:
		_limpiar_reintentos_ruta(npc)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)

	# Mantener el cuerpo activo permite reanudar tras diálogos y transiciones.
	npc.set_process(true)
	npc.set_physics_process(true)


func _actualizar_marca_progreso_ruta(npc: Creature, ahora_ms: int) -> void:
	npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
	npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)


func _reintentar_ruta_existente(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String
) -> void:
	var ruta_fallida: bool = npc.get_meta("rutina_ruta_fallida", false) == true
	var reintentos_agotados: bool = npc.get_meta("rutina_ruta_reintentos_agotados", false) == true
	var reintento_en := int(npc.get_meta("rutina_ruta_reintento_ms", 0))
	if ruta_fallida and reintentos_agotados:
		_reconsiderar_destino_ocio_fallido(npc)
		return
	if ruta_fallida and Time.get_ticks_msec() < reintento_en:
		return

	var destino_guardado: Variant = npc.get_meta("rutina_destino_global", null)
	var destino_reintento: Vector2 = (
		edificio.get("pos", POSICIONES[ubicacion]) + Vector2(0.0, 28.0)
	)
	var destino_respaldo := _zona.to_global(destino_reintento)
	var destino_global := resolver_destino_reintento(destino_guardado, destino_respaldo)
	if npc.global_position.distance_to(destino_global) <= DISTANCIA_LLEGADA:
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
		if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: no se pudo reanudar la ruta de "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará."
			)
			npc.set_meta("rutina_error_firma", firma_nueva)
		return

	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_ruta_fallida", false)
	npc.remove_meta("rutina_ruta_reintento_ms")
	_actualizar_marca_progreso_ruta(npc, Time.get_ticks_msec())
	npc.set_meta("rutina_error_firma", "")


func _reconsiderar_destino_ocio_fallido(npc: Creature) -> void:
	var clave_rutina := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var es_ocio := clave_rutina.begins_with("ocio_") or clave_rutina.begins_with("dia_libre")
	var actividad := str(npc.get_meta("npc_mind_actividad", "")).strip_edges()
	var destino := str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var decision_key := str(npc.get_meta("npc_mind_decision_key", ""))
	if not es_ocio or actividad.is_empty() or destino.is_empty() or decision_key.is_empty():
		return

	var ya_registrado := (
		str(npc.get_meta("npc_mind_ocio_destino_fallido", "")) == destino
		and str(npc.get_meta("npc_mind_ocio_destino_fallido_key", "")) == decision_key
	)
	if ya_registrado:
		return
	npc.set_meta("npc_mind_ocio_destino_fallido", destino)
	npc.set_meta("npc_mind_ocio_destino_fallido_key", decision_key)
	npc.set_meta("npc_mind_reconsideracion_pendiente", true)


## Resuelve el punto local de llegada sin modificar la rutina ni al NPC.
## Las posiciones de puerta y plaza se mantienen estables entre actualizaciones.
static func _resolver_destino_rutina_local(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino_local: Vector2 = obtener_destino_local_ubicacion(ubicacion)
	var hogar_variant: Variant = npc.datos.get("posicion_hogar_local", null)
	if not esta_en_horario and hogar_variant is Vector2:
		destino_local = hogar_variant
	elif not str(edificio.get("id", "")).is_empty():
		# Mantener la misma coordenada que la validación de alcanzabilidad.
		destino_local = obtener_destino_local_ubicacion(ubicacion)

	if ubicacion != "plaza":
		return destino_local
	var posicion_absoluta_variant: Variant = rutina.get("posicion_absoluta_plaza", null)
	if posicion_absoluta_variant is Vector2:
		return posicion_absoluta_variant

	var nombre_plaza := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_plaza: Vector2
	if POSICIONES_PLAZA.has(nombre_plaza):
		posicion_plaza = POSICIONES_PLAZA[nombre_plaza]
	else:
		# Los NPC adicionales se distribuyen alrededor del perímetro.
		var indice_perimetro := posmod(hash(nombre_plaza), 12)
		var angulo_perimetro := TAU * float(indice_perimetro) / 12.0
		posicion_plaza = Vector2(cos(angulo_perimetro) * 118.0, sin(angulo_perimetro) * 118.0)
	return destino_local + posicion_plaza + variacion_posicion


## Variante de runtime: la escena de Torres es la fuente de verdad de las puertas.
func _resolver_destino_rutina_local_actual(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino := _resolver_destino_rutina_local(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	if ubicacion == "plaza" or not is_instance_valid(_zona):
		return destino
	if _zona.has_method("obtener_destino_rutina_local"):
		var destino_escena: Variant = _zona.call("obtener_destino_rutina_local", ubicacion)
		if destino_escena is Vector2 and destino_escena != Vector2.ZERO:
			return destino_escena
	return destino


## Las comidas sólo usan sillas/asientos que formen parte de un comedor real.
## Se calcula al elegir puesto (no por frame) y se reutiliza el mobiliario existente.
static func _es_actividad_comida(actividad: String) -> bool:
	return NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(actividad)


static func _obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_asientos_junto_a_mesa(contenedor)


static func _obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_muebles_por_tokens(contenedor, tokens)


## Devuelve al exterior un NPC cuando su siguiente rutina apunta a otro edificio.
## Conserva el estado de interior activo: si el jugador sigue dentro, el NPC permanece oculto.
func _salir_de_edificio_para_cambiar_rutina(npc: Creature, edificio_actual: String) -> void:
	_detener_animacion_actividad_interior(npc)
	# La salida por cambio de horario invalida cualquier actividad, reserva o
	# ruta interior, aunque el indicador principal se haya perdido antes.
	_detener_paseo_interior(npc, true)
	for clave_ruta in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms"
	]:
		npc.remove_meta(clave_ruta)
	if is_instance_valid(_zona) and _zona.has_method("sacar_npc_del_interior"):
		_zona.call("sacar_npc_del_interior", npc)
	if (
		is_instance_valid(_zona)
		and not (_zona.get("_interior_activo") == true)
		and _zona.has_method("restaurar_colision_npc")
	):
		_zona.call("restaurar_colision_npc", npc)
	# ReinoTorres ya devuelve al NPC a la posición exacta de su puerta.
	# No recalcularla aquí: el catálogo de puertas del mundo es la fuente única.
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_edificio_id", "")
	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))


## Conserva la última actividad significativa para los recuerdos de la reunión.
func _actualizar_resumen_diario_reunion(
	npc: Creature,
	tiempo: Dictionary,
	clave_rutina: String,
	actividad: String,
	ubicacion: String
) -> void:
	var dia_resumen := "%s:%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	if str(npc.get_meta("resumen_dia_reunion_clave", "")) != dia_resumen:
		npc.set_meta("resumen_dia_reunion_clave", dia_resumen)
		npc.set_meta("resumen_dia_reunion_actividad", "")
		npc.set_meta("resumen_dia_reunion_rutina", "")
		npc.set_meta("resumen_dia_reunion_ubicacion", "")
	if clave_rutina != "reunion_nocturna_castillo":
		var actividad_resumen := actividad.strip_edges().to_lower()
		var es_descanso := (
			actividad_resumen.is_empty()
			or actividad_resumen.contains("descans")
			or actividad_resumen.contains("dorm")
			or actividad_resumen.contains("volver")
		)
		if not es_descanso:
			npc.set_meta("resumen_dia_reunion_actividad", actividad)
			npc.set_meta("resumen_dia_reunion_rutina", clave_rutina)
			npc.set_meta("resumen_dia_reunion_ubicacion", ubicacion)
	elif str(npc.get_meta("resumen_dia_reunion_actividad", "")).strip_edges().is_empty():
		npc.set_meta("resumen_dia_reunion_actividad", str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))))
		npc.set_meta("resumen_dia_reunion_rutina", str(npc.get_meta("rutina_actual", "")))
		npc.set_meta("resumen_dia_reunion_ubicacion", str(npc.get_meta("rutina_ubicacion", "")))


## Delega la distribución de asistentes en el servicio social del castillo.
func _actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	_servicio_reunion_castillo().call("actualizar_movimiento_reunion_castillo", npc, minutos)


func _formar_grupos_sociales_castillo(habitantes: Array[Creature]) -> Array:
	var grupos_variant: Variant = _servicio_reunion_castillo().call("formar_grupos_sociales", habitantes)
	return grupos_variant as Array if grupos_variant is Array else []


func _puntuacion_vinculo_castillo(a: Creature, b: Creature) -> float:
	return float(_servicio_reunion_castillo().call("puntuacion_vinculo", a, b))


func _esta_lloviendo_en_posicion(posicion: Vector2) -> bool:
	if not is_instance_valid(_world_atmosphere):
		return false
	var sistema := _world_atmosphere.get_node_or_null("ClimateSystem")
	if sistema == null or not sistema.has_method("obtener_estado_para_posicion"):
		return false
	var estado_variant: Variant = sistema.call("obtener_estado_para_posicion", posicion, "")
	if not estado_variant is Dictionary:
		return false
	var clima_variant: Variant = (estado_variant as Dictionary).get("clima", {})
	if not clima_variant is Dictionary:
		return false
	var clima := clima_variant as Dictionary
	var tipo := str(clima.get("tipo", "despejado"))
	return tipo in ["lluvia", "tormenta"] and float(clima.get("precipitacion", 0.0)) >= 0.18


func _seleccionar_refugio_lluvia(npc: Creature, hogar: String) -> String:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return ""
	var mejor_clave := ""
	var mejor_puntuacion := INF
	for clave_variant in ENTRADAS_INTERIORES.keys():
		var clave := str(clave_variant)
		var entrada_variant: Variant = ENTRADAS_INTERIORES.get(clave, {})
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var posicion_local: Vector2 = entrada.get("pos", Vector2.ZERO)
		var distancia := npc.global_position.distance_to(_zona.to_global(posicion_local + Vector2(0.0, 28.0)))
		# Su propia casa tiene preferencia moderada, sin obligarlo a cruzar
		# todo el pueblo cuando hay un refugio cercano.
		var puntuacion := distancia * (0.78 if clave == hogar else 1.0)
		if puntuacion < mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor_clave = clave
	return mejor_clave


func _registrar_compra_habitante(npc: Creature, edificio_id: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_compra_habitante(npc, edificio_id)
func _registrar_nomina_diaria_npc(npc: Creature) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_nomina_diaria_npc(npc)
func _registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_consumo_pan_habitante(npc, edificio_id, actividad)
func _el_npc_tiene_rutina_en_ubicacion(nombre_buscado: String, ubicacion_buscada: String, _dia_semana: int, _minutos: int) -> bool:
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato.get_nombre_visual().strip_edges().to_lower() != nombre_buscado:
			continue
		# Para sincronizar una compra compartida exigimos presencia física,
		# no basta con que el horario diga que el NPC va camino al local.
		return (candidato.get_meta("rutina_en_edificio", false) == true) and str(candidato.get_meta("rutina_edificio_id", "")) == ubicacion_buscada
	return false


func _buscar_npc_por_nombre(nombre_buscado: String) -> Creature:
	for candidato_variant in _obtener_npcs_torres():
		if candidato_variant is Creature and npc_en_arbol_y_no_eliminado(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.is_alive and candidato.get_nombre_visual().strip_edges().to_lower() == nombre_buscado:
				return candidato
	return null


## Cuando Ivo y Elian coinciden realmente dentro de la panadería, se anima
## una interacción ambiental discreta. No se crea ninguna copia ni se fuerza
## a ninguno a cambiar su horario.
## Reunión ocasional de Mara, Ivo y Nima. Sólo ocurre cuando la historia y
## los tres vínculos individuales ya justifican que compartan tiempo.
func _obtener_rutina_encuentro_trio(
	npc_actual: Creature,
	dia_semana: int,
	minutos: int,
	rutina_actual: Dictionary,
	evento_comunitario: Dictionary
) -> Dictionary:
	if minutos < 1020 or minutos >= 1140 or not is_instance_valid(_relationship_system):
		return {}
	if not evento_comunitario.is_empty():
		return {}
	var nombres: Array[String] = ["mara", "ivo", "nima"]
	if npc_actual.get_nombre_visual().strip_edges().to_lower() not in nombres:
		return {}
	var progreso: Dictionary = {}
	if GameState.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_variant is Dictionary:
			progreso = progreso_variant
	# Resuelve los tres participantes en un solo recorrido del grupo.
	# Se conserva el primer NPC válido encontrado para cada nombre, igual que
	# _buscar_npc_por_nombre(), y después se valida su estado de vida.
	var participantes: Dictionary = {}
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato in nombres and not participantes.has(nombre_candidato):
			participantes[nombre_candidato] = candidato
	for nombre in nombres:
		var participante: Creature = participantes.get(nombre) as Creature
		if not is_instance_valid(participante) or not participante.is_alive:
			return {}
	var pares: Array[Array] = [["mara", "ivo"], ["mara", "nima"], ["ivo", "nima"]]
	var relaciones: Array[Dictionary] = []
	for par in pares:
		var a := participantes[str(par[0])] as Creature
		var b := participantes[str(par[1])] as Creature
		relaciones.append(_relationship_system.obtener_relacion_entre_npc(
			a.get_personaje_game_id(), b.get_personaje_game_id()
		))
	if not NPC_SCHEDULE_RULES.cumple_requisitos_encuentro_trio(progreso, relaciones):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	var anio := int(tiempo.get("anio", 0))
	var semana := int((int(tiempo.get("dia", 1)) - 1) / 5)
	# Busca primero los días en que los tres tienen tiempo libre real. Luego
	# elige uno de forma estable para esa semana, sin interrumpir sus oficios.
	var dias_disponibles: Array[int] = []
	for dia_candidato in range(5):
		# El quinto día ya tiene mercado y comida comunitaria en esta franja;
		# no se debe elegir como fecha para una reunión privada del trío.
		if dia_candidato == 4:
			continue
		var todos_libres := true
		for nombre in nombres:
			var participante := participantes[nombre] as Creature
			var base: Dictionary
			var lista: Variant = participante.datos.get("rutinas", [])
			base = _seleccionar_rutina(lista, dia_candidato, minutos, participante.get_nombre_visual())
			if not _puede_participar_en_evento(base):
				todos_libres = false
				break
		if todos_libres:
			dias_disponibles.append(dia_candidato)
	if dias_disponibles.is_empty():
		return {}
	var indice_dia := posmod(hash("mara_ivo_nima|" + str(anio) + "|" + str(semana)), dias_disponibles.size())
	var dia_elegido := dias_disponibles[indice_dia]
	if dia_semana != dia_elegido or not _puede_participar_en_evento(rutina_actual):
		return {}
	# Comprueba las invitaciones de los tres sin aplicar efectos secundarios.
	# La evaluación de disponibilidad no debe caducar ni guardar invitaciones.
	for nombre in nombres:
		var participante := participantes[nombre] as Creature
		var resultado_invitacion := _evaluar_invitacion_personaje(
			participante.get_personaje_game_id().strip_edges(),
			anio,
			int(tiempo.get("dia", 1)),
			minutos
		)
		var evaluacion_invitacion: Dictionary = resultado_invitacion.get("evaluacion", {})
		if (evaluacion_invitacion.get("activa", false) == true):
			return {}
	var posiciones: Dictionary = {
		"mara": Vector2(-42.0, 18.0),
		"ivo": Vector2(42.0, 18.0),
		"nima": Vector2(0.0, -32.0)
	}
	var posicion: Vector2 = posiciones[npc_actual.get_nombre_visual().strip_edges().to_lower()]
	return {
		"clave": "encuentro_trio_mara_ivo_nima",
		"ubicacion_clave": "plaza",
		"actividad_clave": "reunirse_con_amigos",
		"posicion_absoluta_plaza": posicion,
		"activo": true
	}


## Escalona los cambios de horario para que los habitantes no salgan todos a la vez.
func _esperar_desfase_cambio_rutina(npc: Creature, firma: String) -> bool:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var dias_por_anio := maxi(1, int(_world_atmosphere.dias_por_anio)) if is_instance_valid(_world_atmosphere) else 365
	var dia_global := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var minuto_global := dia_global * 1440 + int(tiempo.get("hora_del_dia", 0.0) * 60.0)
	var firma_pendiente := str(npc.get_meta("rutina_cambio_pendiente", ""))
	if firma_pendiente != firma:
		npc.set_meta("rutina_cambio_pendiente", firma)
		npc.set_meta("rutina_cambio_inicio", minuto_global)
	var id := npc.get_personaje_game_id().strip_edges()
	if id.is_empty():
		id = npc.get_nombre_visual().strip_edges().to_lower()
	var espera := posmod(hash(id + "|" + firma), 9)
	var inicio := int(npc.get_meta("rutina_cambio_inicio", minuto_global))
	if minuto_global - inicio < espera:
		return false
	npc.remove_meta("rutina_cambio_pendiente")
	npc.remove_meta("rutina_cambio_inicio")
	return true


## Compatibilidad: la regla pura vive en NPCScheduleRules.
## Se conserva este punto de entrada para consumidores existentes.
static func obtener_preferencias_mueble_actividad(actividad: String) -> Array[String]:
	return NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)


## Detiene un paseo interior y limpia sólo el estado que deja de ser válido.
## Al cambiar de edificio también descarta el siguiente horario del paseo.
## Una reubicación al reconstruir un interior invalida las rutas y los puestos
## calculados en la geometría anterior. La agenda elegirá un puesto nuevo.
static func normalizar_npc_tras_reubicacion_interior(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween") if npc.has_meta("animacion_actividad_interior_tween") else null
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion") if npc.has_meta("animacion_actividad_interior_posicion") else null
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala") if npc.has_meta("animacion_actividad_interior_escala") else null
		var rotacion: Variant = npc.get_meta("animacion_actividad_interior_rotacion") if npc.has_meta("animacion_actividad_interior_rotacion") else null
		if posicion is Vector2:
			sprite.position = posicion
		if escala is Vector2:
			sprite.scale = escala
		if rotacion is float or rotacion is int:
			sprite.rotation = float(rotacion)
	for clave in [
		"rutina_paseo_interior_activo",
		"rutina_paseo_interior_actividad",
		"rutina_paseo_interior_siguiente",
		"rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_inicio_minuto",
		"rutina_puesto_interior_duracion_minutos",
		"rutina_puesto_interior_mueble_posicion",
		"rutina_puesto_interior_ultima_posicion",
		"rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_destino_global",
		"rutina_en_transito",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_reintentos_agotados",
		"rutina_ruta_fallida",
		"animacion_actividad_interior_activa",
		"animacion_actividad_interior_clave",
		"animacion_actividad_interior_posicion",
		"animacion_actividad_interior_rotacion",
		"animacion_actividad_interior_escala",
		"animacion_actividad_interior_tween"
	]:
		npc.remove_meta(clave)
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")


func _detener_paseo_interior(npc: Creature, limpiar_siguiente: bool = false) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.remove_meta("rutina_paseo_interior_activo")
	npc.remove_meta("rutina_paseo_interior_actividad")
	npc.remove_meta("rutina_puesto_interior_reservado")
	npc.remove_meta("rutina_puesto_interior_en_uso")
	npc.remove_meta("rutina_puesto_interior_inicio_minuto")
	npc.remove_meta("rutina_puesto_interior_duracion_minutos")
	npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.remove_meta("rutina_puesto_interior_ultima_posicion")
	npc.remove_meta("rutina_puesto_interior_ultimo_progreso_ms")
	if limpiar_siguiente:
		npc.remove_meta("rutina_paseo_interior_siguiente")
	npc.set_meta("rutina_en_transito", false)


## Pequeños recorridos dentro del edificio: los NPC no quedan congelados
## durante toda una franja horaria. Se activan sólo al abrir ese interior.
func _servicio_objetivos_sociales() -> RefCounted:
	if not is_instance_valid(_social_objective_service):
		_social_objective_service = NPC_SOCIAL_OBJECTIVE_SERVICE_SCRIPT.new()
		_social_objective_service.call(
			"configurar",
			_relationship_system,
			{
				"obtener_mind": Callable(self, "_obtener_mind_objetivos_sociales"),
				"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
				"fecha_actual": Callable(self, "_clave_fecha_actual"),
				"crear_ruta": Callable(self, "_crear_ruta"),
				"programar_reintento": Callable(self, "_programar_reintento_objetivo_social"),
				"limpiar_reintento": Callable(self, "_limpiar_reintento_objetivo_social"),
				"npc_en_arbol": Callable(self, "_npc_en_arbol_objetivos_sociales"),
				"actividad_social_bloqueada": Callable(self, "_actividad_social_bloqueada_objetivos_sociales"),
				"rutina_permite": Callable(self, "_rutina_permite_objetivos_sociales"),
				"ruta_sin_progreso": Callable(self, "_ruta_sin_progreso_objetivos_sociales"),
				"obtener_sistema_conversaciones": Callable(self, "_obtener_sistema_conversaciones_objetivos_sociales")
			}
		)
	return _social_objective_service


func _obtener_mind_objetivos_sociales() -> Node:
	return get_node_or_null("/root/NPCMind")


func _npc_en_arbol_objetivos_sociales(npc: Creature) -> bool:
	return npc_en_arbol_y_no_eliminado(npc)


func _actividad_social_bloqueada_objetivos_sociales(npc: Creature) -> bool:
	return actividad_social_bloqueada(npc)


func _rutina_permite_objetivos_sociales(rutina_actual: String) -> bool:
	return rutina_permite_objetivo_social(rutina_actual)


func _ruta_sin_progreso_objetivos_sociales(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int
) -> bool:
	return ruta_sin_progreso(posicion_actual, ultima_posicion, ahora_ms, ultimo_progreso_ms)


func _obtener_sistema_conversaciones_objetivos_sociales() -> Node:
	return _npc_conversation_system


func _servicio_actividad_interior() -> RefCounted:
	if not is_instance_valid(_interior_activity_service):
		_interior_activity_service = NPC_SCHEDULE_INTERIOR_ACTIVITY_SERVICE_SCRIPT.new()
		_interior_activity_service.call(
			"configurar",
			Callable(self, "_detener_animacion_actividad_interior"),
			Callable(self, "_detener_paseo_interior"),
			Callable(self, "_registrar_produccion_actividad_interior"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_crear_ruta"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_zona_actividad_interior")
		)
	return _interior_activity_service


func _obtener_zona_actividad_interior() -> Node2D:
	return _zona


func _actualizar_rutina_interior(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	_servicio_actividad_interior().call("actualizar", npc, edificio_id, minutos, actividad)
static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.resolver_actividad_animacion_interior(
		actividad_actual, actividad_reservada, puesto_en_uso
	)
static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
		actividad_guardada, actividad_programada
	)
func _registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_produccion_actividad_interior(npc, edificio_id, actividad, minutos)
func _sincronizar_stock_pan_saira() -> void:
	if is_instance_valid(_economy_service):
		_economy_service.sincronizar_stock_pan_saira()
func _registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_importacion_diaria_harina_saira(npcs)
func _actualizar_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_actividad_interior", npc)
static func _actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.actividad_usa_puesto_de_trabajo(actividad)
static func _buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.buscar_mueble_reservado(npc, muebles)
func _detener_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_actividad_interior", npc)
func _actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_ocio_exterior", npc)
func _actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_mirada_ocio_exterior", npc)
func _limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	_presentador_animacion().call("limpiar_mirada_ocio_exterior", npc, restaurar_direccion)
func _detener_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_ocio_exterior", npc)
func _separar_npcs_superpuestos() -> void:
	return


func _npc_puede_ajustar_separacion(npc: Creature) -> bool:
	if (
		not is_instance_valid(npc)
		or not npc.is_alive
		or not npc.visible
		or (npc.get_meta("rutina_en_edificio", false) == true)
		or npc.velocity.length() > 5.0
	):
		return false
	for clave in [
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"conversacion_npc_bloqueada",
		"_conversacion_ambiental_activa",
		"cinematica_npc_activa"
	]:
		if (npc.get_meta(clave, false) == true):
			return false
	return true


## Pequeños paseos alrededor del punto asignado. Mantienen al NPC en su
## zona de actividad y usan rutas reales, con pausas individuales y sin sincronía.
func _servicio_paseo_ambiental_exterior() -> RefCounted:
	if not is_instance_valid(_outdoor_leisure_service):
		_outdoor_leisure_service = NPC_SCHEDULE_OUTDOOR_LEISURE_SERVICE_SCRIPT.new()
		_outdoor_leisure_service.call(
			"configurar",
			Callable(self, "_detener_animacion_ocio_exterior"),
			Callable(self, "_limpiar_mirada_ocio_exterior"),
			Callable(self, "_obtener_tiempo_paseo_ambiental"),
			Callable(self, "_actualizar_animacion_ocio_exterior"),
			Callable(self, "_actualizar_mirada_ocio_exterior"),
			Callable(self, "_obtener_jugador_paseo_ambiental"),
			Callable(self, "_obtener_zona_paseo_ambiental"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_crear_ruta")
		)
	return _outdoor_leisure_service


func _obtener_tiempo_paseo_ambiental() -> Dictionary:
	return _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}


func _obtener_jugador_paseo_ambiental() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _obtener_zona_paseo_ambiental() -> Node2D:
	return _zona


func _actualizar_paseo_ambiental_exterior(npc: Creature, minutos: int) -> void:
	_servicio_paseo_ambiental_exterior().call("actualizar", npc, minutos)
static func debe_animar_interaccion_panaderia(
	interior_activo: bool,
	edificio_actual: String,
	ivo_en_panaderia: bool,
	elian_en_panaderia: bool,
	ambos_visibles: bool
) -> bool:
	return (
		interior_activo
		and edificio_actual.strip_edges().to_lower() == "panaderia"
		and ivo_en_panaderia
		and elian_en_panaderia
		and ambos_visibles
	)


func _actualizar_interaccion_panaderia() -> void:
	# Ambos personajes se necesitan juntos; resolverlos en un solo recorrido.
	var ivo: Creature
	var elian: Creature
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato == "ivo" and not is_instance_valid(ivo):
			ivo = candidato
		elif nombre_candidato == "elian" and not is_instance_valid(elian):
			elian = candidato
		if is_instance_valid(ivo) and is_instance_valid(elian):
			break
	var interior_activo: bool = is_instance_valid(_zona) and _zona.get("_interior_activo") == true
	var edificio_actual := str(_zona.get("_entrada_interior_id")) if is_instance_valid(_zona) else ""
	var ivo_en_panaderia: bool = (
		is_instance_valid(ivo)
		and ivo.get_meta("rutina_en_edificio", false) == true
		and str(ivo.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(ivo.get_parent().name) == "Habitacion_panaderia"
	)
	var elian_en_panaderia: bool = (
		is_instance_valid(elian)
		and elian.get_meta("rutina_en_edificio", false) == true
		and str(elian.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(elian.get_parent().name) == "Habitacion_panaderia"
	)
	var ambos_visibles := (
		is_instance_valid(ivo) and ivo.is_visible_in_tree()
		and is_instance_valid(elian) and elian.is_visible_in_tree()
	)
	var coinciden: bool = (
		debe_animar_interaccion_panaderia(
			interior_activo, edificio_actual,
			ivo_en_panaderia, elian_en_panaderia, ambos_visibles
		)
		and not (ivo.get_meta("cinematica_npc_activa", false) == true)
		and not (elian.get_meta("cinematica_npc_activa", false) == true)
		and not (ivo.get_meta("_conversacion_ambiental_activa", false) == true)
		and not (elian.get_meta("_conversacion_ambiental_activa", false) == true)
	)
	if coinciden:
		_iniciar_animacion_compartida_panaderia(ivo, "cliente")
		_iniciar_animacion_compartida_panaderia(elian, "panadero")
	else:
		_detener_animacion_compartida_panaderia(ivo)
		_detener_animacion_compartida_panaderia(elian)


func _iniciar_animacion_compartida_panaderia(npc: Creature, rol: String) -> void:
	if not is_instance_valid(npc) or (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_panaderia_activa", true)
	npc.set_meta("animacion_panaderia_rol", rol)
	npc.set_meta("animacion_panaderia_posicion", sprite.position)
	npc.set_meta("animacion_panaderia_rotacion", sprite.rotation)
	var tween := create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if rol == "cliente":
		# El cliente se inclina hacia el mostrador, espera y asiente como al recibir el pedido.
		tween.tween_property(sprite, "position:x", sprite.position.x - 2.0, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.4, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.28)
		tween.tween_property(sprite, "position:x", sprite.position.x, 0.35)
		tween.tween_interval(0.7)
	else:
		# El panadero responde con una inclinación y vuelve a su postura de trabajo.
		tween.tween_property(sprite, "rotation", 0.045, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.3)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.3)
		tween.tween_property(sprite, "rotation", -0.025, 0.35)
		tween.tween_property(sprite, "rotation", 0.0, 0.3)
		tween.tween_interval(0.65)
	npc.set_meta("animacion_panaderia_tween", tween)


func _detener_animacion_compartida_panaderia(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_panaderia_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_panaderia_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_panaderia_rotacion", sprite.rotation))
	for clave in ["animacion_panaderia_activa", "animacion_panaderia_rol", "animacion_panaderia_posicion", "animacion_panaderia_rotacion", "animacion_panaderia_tween"]:
		npc.remove_meta(clave)


func _marcar_npc_dentro_edificio(npc: Creature, edificio_id: String) -> void:
	_registrar_compra_habitante(npc, edificio_id)
	# La llegada al umbral representa que el NPC entró. Se mantiene la misma
	# instancia y se oculta del exterior hasta que se abra ese interior.
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if is_instance_valid(_zona) and _zona.has_method("desactivar_colision_npc_exterior"):
		_zona.call("desactivar_colision_npc_exterior", npc)
	# La ruta exterior terminó: no arrastrar watchdog, reintentos ni reservas
	# de puerta al interior. Se conserva la firma/actividad del horario actual.
	for clave in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms",
	]:
		npc.remove_meta(clave)
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_edificio_id", edificio_id)
	npc.visible = false
	npc.remove_from_group("interactable")
	# Si el jugador permanece dentro del mismo edificio, materializar al NPC
	# en esta habitación al alcanzar el umbral. Sin esta sincronización queda
	# oculto en el exterior hasta que el jugador vuelva a entrar.
	if (
		is_instance_valid(_zona)
		and _zona.get("_interior_activo") == true
		and str(_zona.get("_entrada_interior_id")) == edificio_id
		and _zona.has_method("sincronizar_npcs_del_interior")
	):
		_zona.call("sincronizar_npcs_del_interior")


## Añade variedad ambiental sin sustituir horarios ni destinos de trabajo.
## La elección depende del día del mundo y del tramo horario, por lo que no
## cambia en cada actualización del sistema.
## Descarta opciones mal formadas o con destinos que no existen.
## Una ubicación desconocida nunca debe convertirse silenciosamente en la plaza.
static func filtrar_opciones_ocio_validas(opciones: Array) -> Array:
	var normalizadas := NPC_SCHEDULE_RULES.normalizar_opciones_ocio(opciones)
	var validas: Array = []
	for opcion_variant in normalizadas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		if not tiene_ubicacion(ubicacion):
			continue
		validas.append(opcion)
	return validas


## Descarta ocio que no cabe en el tiempo libre restante. La duración se
## resuelve con la misma tabla que usan las tareas interiores, evitando que
## el NPC empiece un bloque largo justo antes de su siguiente obligación.
func _filtrar_opciones_por_tiempo_disponible(
	npc: Creature,
	opciones: Array,
	minutos_disponibles: int
) -> Array:
	var compatibles: Array = []
	for opcion_variant in opciones:
		if not opcion_variant is Dictionary:
			continue
		var opcion: Dictionary = opcion_variant
		var actividad := str(opcion.get("id", "")).strip_edges().to_lower()
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
		var duracion := int(opcion.get(
			"duracion_minutos",
			obtener_duracion_actividad_interior(actividad, es_ubicacion_hogar(ubicacion))
		))
		var minutos_viaje := maxi(int(opcion.get("minutos_viaje_estimados", 0)), 0)
		var tiempo_para_actividad := minutos_disponibles - minutos_viaje
		if NPC_SCHEDULE_RULES.actividad_cabe_en_intervalo(duracion, tiempo_para_actividad):
			compatibles.append(opcion)
	return compatibles


## Además de validar el catálogo, comprueba que el destino sea alcanzable
## desde la posición actual cuando la malla de navegación ya está preparada.
func _filtrar_opciones_ocio_alcanzables(npc: Creature, opciones: Array) -> Array:
	var validas := filtrar_opciones_ocio_validas(opciones)
	if not is_instance_valid(_zona):
		return validas
	var navegacion_lista := _navegacion_lista()
	var alcanzables: Array = []
	for opcion_variant in validas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		# La prueba de alcance debe usar el mismo umbral que la rutina real.
		# Comprobar el centro del edificio podía rechazar una puerta accesible
		# o aceptar un punto interior bloqueado por la fachada.
		var destino_local := obtener_destino_local_ubicacion(ubicacion)
		var destino_global := _zona.to_global(destino_local)
		var distancia_ruta := npc.global_position.distance_to(destino_global)
		var minutos_viaje := 0
		if distancia_ruta > DISTANCIA_LLEGADA:
			if navegacion_lista:
				var ruta := _crear_ruta(npc.global_position, destino_global)
				if ruta.is_empty():
					continue
				distancia_ruta = _medir_distancia_ruta(npc.global_position, ruta)
			minutos_viaje = _estimar_minutos_viaje_ocio(npc, distancia_ruta)
			if minutos_viaje < 0:
				continue
		var opcion_con_viaje: Dictionary = opcion.duplicate(true)
		opcion_con_viaje["minutos_viaje_estimados"] = minutos_viaje
		alcanzables.append(opcion_con_viaje)
	return alcanzables


## Suma los segmentos de la ruta una sola vez al tomar la decisión autónoma.
func _medir_distancia_ruta(origen: Vector2, ruta: PackedVector2Array) -> float:
	var distancia := 0.0
	var anterior := origen
	for punto in ruta:
		distancia += anterior.distance_to(punto)
		anterior = punto
	return distancia


## Usa la velocidad efectiva del NPC y la escala real del reloj mundial.
func _estimar_minutos_viaje_ocio(npc: Creature, distancia: float) -> int:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return -1
	var minutos_por_dia := 12.0
	var multiplicador := 1
	if is_instance_valid(_world_atmosphere):
		minutos_por_dia = _world_atmosphere.minutos_por_dia
		multiplicador = _world_atmosphere.obtener_multiplicador_tiempo()
	return NPC_SCHEDULE_RULES.estimar_minutos_viaje(
		distancia,
		movimiento.move_speed,
		minutos_por_dia,
		multiplicador
	)


func _aplicar_variacion_tiempo_libre(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var resultado_variant: Variant = _servicio_decision_tiempo_libre().call(
		"aplicar", npc, rutina_base, dia_semana, minutos
	)
	return resultado_variant if resultado_variant is Dictionary else rutina_base

func _obtener_minutos_hasta_siguiente_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> int:
	return NPC_SCHEDULE_RULES.obtener_minutos_hasta_siguiente_rutina(
		rutinas_variant,
		dia_semana,
		minutos
	)


func _obtener_opciones_ocio_npc(nombre: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_opciones_ocio_npc(nombre)


## Detección física usando los mismos marcadores editables que la navegación.
func _detectar_ubicacion_cercana_actual(posicion_local: Vector2, edificio_actual: String = "", radio_exterior: float = 96.0) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		return detectar_ubicacion_cercana(posicion_local, edificio_id, radio_exterior)
	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var puerta: Vector2 = obtener_destino_local_ubicacion(clave)
		if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
			var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", clave)
			if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
				puerta = puerta_escena
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {"clave": mejor_clave, "tipo": "exterior_edificio", "distancia": mejor_distancia, "confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)}
	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {"clave": "plaza", "tipo": "espacio_publico", "distancia": distancia_plaza, "confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)}
	return {}


func _estabilizar_deteccion_ubicacion_actual(posicion_local: Vector2, deteccion_actual: Dictionary, ubicacion_previa: String, margen: float = 18.0) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual or not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual
	var puerta: Vector2 = obtener_destino_local_ubicacion(anterior)
	if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
		var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", anterior)
		if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
			puerta = puerta_escena
	var distancia_anterior := posicion_local.distance_to(puerta)
	const LIMITE := 96.0
	if distancia_anterior > LIMITE or distancia_anterior > float(deteccion_actual.get("distancia", INF)) + maxf(margen, 0.0):
		return deteccion_actual
	return {"clave": anterior, "tipo": "exterior_edificio", "distancia": distancia_anterior, "confianza": clampf(1.0 - distancia_anterior / LIMITE, 0.0, 1.0)}


## Mantiene una ubicación observada independiente de la rutina asignada.
## Una estancia sólo empieza a contar cuando la posición confirma la llegada.
func _actualizar_deteccion_ubicacion(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return
	var edificio_id := ""
	if npc.get_meta("rutina_en_edificio", false) == true:
		edificio_id = str(npc.get_meta("rutina_edificio_id", ""))
	var posicion_local := _zona.to_local(npc.global_position)
	var deteccion := _detectar_ubicacion_cercana_actual(posicion_local, edificio_id)
	if edificio_id.is_empty():
		deteccion = _estabilizar_deteccion_ubicacion_actual(
			posicion_local,
			deteccion,
			str(npc.get_meta("ubicacion_real_clave", ""))
		)
	var clave := str(deteccion.get("clave", ""))
	if clave.is_empty():
		# No conservar como ubicación actual un lugar que el NPC ya abandonó.
		# La última ubicación válida queda disponible para contexto/historial,
		# pero la lectura física actual debe quedar explícitamente desconocida.
		var ultima_clave := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges()
		if not ultima_clave.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", ultima_clave)
		npc.set_meta("ubicacion_real_clave", "")
		npc.set_meta("ubicacion_real_tipo", "desconocida")
		npc.set_meta("ubicacion_real_confianza", 0.0)
		npc.set_meta("ubicacion_real_duracion_segundos", 0.0)
		npc.remove_meta("ubicacion_real_desde_ms")
		npc.remove_meta("ubicacion_real_experiencia_registrada")
		return
	var anterior := str(npc.get_meta("ubicacion_real_clave", ""))
	if anterior != clave:
		if not anterior.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", anterior)
		npc.set_meta("ubicacion_real_clave", clave)
		npc.set_meta("ubicacion_real_desde_ms", Time.get_ticks_msec())
		npc.remove_meta("ubicacion_real_experiencia_registrada")
	npc.set_meta("ubicacion_real_tipo", str(deteccion.get("tipo", "")))
	npc.set_meta("ubicacion_real_confianza", float(deteccion.get("confianza", 0.0)))
	var desde_ms := int(npc.get_meta("ubicacion_real_desde_ms", Time.get_ticks_msec()))
	npc.set_meta(
		"ubicacion_real_duracion_segundos",
		maxf(0.0, float(Time.get_ticks_msec() - desde_ms) / 1000.0)
	)


static func calcular_minuto_absoluto_mundo(
	anio: int,
	dia: int,
	minuto: int,
	dias_por_anio: int,
	minutos_por_dia: int = 1440
) -> int:
	if dias_por_anio <= 0 or minutos_por_dia <= 0 or dia < 1 or dia > dias_por_anio:
		return -1
	var dia_absoluto := anio * dias_por_anio + dia - 1
	return dia_absoluto * minutos_por_dia + clampi(minuto, 0, minutos_por_dia - 1)


## Conserva únicamente los rasgos reconocidos por NPCMind.
## No inventa valores para rasgos que el perfil canónico todavía no define.
static func obtener_rasgos_personalidad(personalidad: Dictionary) -> Dictionary:
	var rasgos: Dictionary = {}
	for rasgo in [
		"sociabilidad",
		"curiosidad",
		"prudencia",
		"generosidad",
		"agresividad",
		"independencia",
		"disciplina"
	]:
		if personalidad.has(rasgo):
			rasgos[rasgo] = float(personalidad[rasgo])
	return rasgos


func _actualizar_mente_npc(npc: Creature, minutos: int, tiempo: Dictionary) -> void:
	var mind := get_node_or_null("/root/NPCMind")
	if not is_instance_valid(mind) or not mind.has_method("procesar_intervalo"):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	var personalidad: Dictionary = {}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_personalidad"):
		personalidad = _relationship_system.obtener_personalidad(personaje_id)
	mind.call("registrar_personaje", personaje_id, {"rasgos": obtener_rasgos_personalidad(personalidad)})

	var dias_por_anio := int(_world_atmosphere.get("dias_por_anio")) if is_instance_valid(_world_atmosphere) else 0
	var minutos_por_dia := maxi(1, roundi(float(tiempo.get("horas_por_dia", 24.0)) * 60.0))
	var minuto_actual := calcular_minuto_absoluto_mundo(
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos,
		dias_por_anio,
		minutos_por_dia
	)
	if minuto_actual < 0:
		return

	var dia_absoluto_habitos := int(floor(float(minuto_actual) / float(minutos_por_dia)))
	if mind.has_method("actualizar_dia_habitos"):
		mind.call("actualizar_dia_habitos", personaje_id, str(dia_absoluto_habitos))

	if not npc.has_meta("npc_mind_minuto_absoluto_procesado"):
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	var minuto_procesado := int(npc.get_meta("npc_mind_minuto_absoluto_procesado", minuto_actual))
	var delta_minutos := minuto_actual - minuto_procesado
	if delta_minutos < 0:
		# El reloj retrocedió (por carga o ajuste manual). Reanclar evita
		# acumular necesidades desde un futuro que ya no existe.
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	if delta_minutos < 5:
		return

	# Conserva el cursor en el último minuto procesado. Si hubo un salto grande,
	# el resto queda pendiente y se consume en lotes pequeños en ticks siguientes.
	var minutos_a_procesar := mini(delta_minutos, MAX_MINUTOS_MENTE_POR_TICK)
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	var satisfacciones := _obtener_satisfaccion_actividad(actividad)
	# Si la actividad procede de una decisión autónoma, usa las necesidades
	# que motivaron esa elección. No inferirlas sólo por el nombre de la tarea.
	var actividad_decidida := str(npc.get_meta("npc_mind_actividad", "")).strip_edges().to_lower()
	var necesidades_decididas: Variant = npc.get_meta("npc_mind_necesidades_actividad", {})
	if actividad_decidida == actividad and necesidades_decididas is Dictionary:
		satisfacciones = NPC_SCHEDULE_RULES.obtener_satisfaccion_necesidades(
			necesidades_decididas as Dictionary
		)
	elif not actividad_decidida.is_empty():
		npc.remove_meta("npc_mind_necesidades_actividad")
	mind.call("procesar_intervalo", personaje_id, float(minutos_a_procesar) / 60.0, satisfacciones)
	npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_procesado + minutos_a_procesar)


## Genera y ejecuta objetivos sociales a partir de necesidades y vínculos.
## El NPC elige a quién acercarse; el objetivo no se impone desde el horario.
func _actualizar_objetivo_social_npc(npc: Creature, delta: float, minutos: int) -> bool:
	return bool(_servicio_objetivos_sociales().call("actualizar_objetivo", npc, delta, minutos))


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_motivo_encuentro_social", personaje_id, pareja_id, relacion)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_companero_social", npc, presion_social)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _obtener_sociabilidad_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_sociabilidad_social", personaje_id))


func _obtener_umbral_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_umbral_social", personaje_id))


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	return bool(_servicio_objetivos_sociales().call("_puede_iniciar_encuentro_social", personaje_id, relacion, motivo_concreto, memoria_personal))


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_motivos_sociales_concretos", personaje_id, pareja_id)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_completar_motivos_sociales_concretos", personaje_id, pareja_id, resultado)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_motivo_social_concreto", personaje_id, pareja_id))


func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_influencia_recuerdos_sociales", personaje_id, pareja_id, fecha_actual))


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_antiguedad_recuerdo_dias", momento, fecha_actual))


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	return float(_servicio_objetivos_sociales().call("_convertir_fecha_mundo_a_unix", fecha))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	_servicio_objetivos_sociales().call("_registrar_experiencia_social_npc", personaje_id, pareja_id, tipo_experiencia, objetivo_id, resultado)


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_noticia_compartible", personaje_id, pareja_id))


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_punto_encuentro_social", npc, pareja)
	return resultado_variant as Vector2 if resultado_variant is Vector2 else Vector2.INF


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_buscar_npc_por_id_social", personaje_id)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	_servicio_objetivos_sociales().call("_finalizar_objetivo_social_npc", npc, pareja, mind, personaje_id, objetivo)


func _cancelar_objetivo_social_npc(npc: Creature, mind: Node, personaje_id: String) -> void:
	_servicio_objetivos_sociales().call("cancelar_objetivo", npc, mind, personaje_id)


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	return bool(_servicio_objetivos_sociales().call("_tiene_reserva_social_activa", candidato))


func _liberar_reserva_objetivo_social(npc: Creature, pareja_id: String) -> void:
	_servicio_objetivos_sociales().call("liberar_reserva", npc, pareja_id)


func _clave_fecha_actual() -> String:
	if not is_instance_valid(_world_atmosphere):
		return ""
	var tiempo := _obtener_tiempo_actual()
	return "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", 1))
	]


func _obtener_satisfaccion_actividad(actividad: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_satisfaccion_actividad(actividad)

func _obtener_desplazamiento_ocio(nombre: String, clave_dia: String, tramo: int) -> Vector2:
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_ocio(nombre, clave_dia, tramo)


## Evalúa una invitación usando el progreso y calendario actuales.
## No modifica GameState, no guarda y no toca metadatos de NPC.
func _evaluar_invitacion_personaje(
	personaje_id: String,
	anio_actual: int,
	dia_actual: int,
	minutos: int
) -> Dictionary:
	if personaje_id.is_empty() or not is_instance_valid(_world_atmosphere):
		return {}
	var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
	if not invitaciones_variant is Dictionary:
		return {}
	var invitacion_variant: Variant = (invitaciones_variant as Dictionary).get(personaje_id, {})
	if not invitacion_variant is Dictionary:
		return {}
	var invitacion: Dictionary = (invitacion_variant as Dictionary).duplicate(true)
	return {
		"invitacion": invitacion,
		"evaluacion": NPC_SCHEDULE_RULES.evaluar_invitacion_npc(
			invitacion,
			anio_actual,
			dia_actual,
			minutos
		)
	}


## Convierte una invitación aceptada en una visita breve a la plaza.
## Sólo desplaza una rutina libre; nunca sustituye trabajo, guardia o descanso.
func _obtener_rutina_invitacion(npc: Creature, rutina_actual: Dictionary, minutos: int) -> Dictionary:
	if not is_instance_valid(npc) or not _puede_participar_en_evento(rutina_actual):
		return {}
	if minutos < 1020 or minutos >= 1140:
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var resultado_invitacion := _evaluar_invitacion_personaje(
		personaje_id,
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos
	)
	if resultado_invitacion.is_empty():
		return {}
	var invitacion: Dictionary = resultado_invitacion.get("invitacion", {})
	var evaluacion: Dictionary = resultado_invitacion.get("evaluacion", {})
	if (evaluacion.get("caducada", false) == true):
		var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
		if not invitaciones_variant is Dictionary:
			return {}
		var invitaciones: Dictionary = (invitaciones_variant as Dictionary).duplicate(true)
		invitacion["estado"] = "caducada"
		invitaciones[personaje_id] = invitacion
		GameState.world_state.flags["invitaciones_npc"] = invitaciones
		if GameState.has_method("guardar_partida"):
			GameState.call_deferred("guardar_partida")
		return {}
	if not (evaluacion.get("activa", false) == true):
		return {}
	var ubicacion := str(evaluacion.get("ubicacion_clave", "plaza"))
	if not POSICIONES.has(ubicacion):
		ubicacion = "plaza"
	npc.set_meta("invitacion_npc_activa", true)
	return {
		"clave": "invitacion_aceptada",
		"ubicacion_clave": ubicacion,
		"actividad_clave": "esperar_encuentro_con_el_jugador",
		"activo": true
	}


## Calendario comunitario local de Torres. Usa el ciclo de cinco días que
## ya emplean las rutinas y el primer día de cada estación del calendario.
func _obtener_evento_comunitario(dia_semana: int, minutos: int) -> Dictionary:
	if not is_instance_valid(_world_atmosphere):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	return NPC_SCHEDULE_RULES.obtener_evento_comunitario(
		int(tiempo.get("dia_de_estacion", 0)),
		dia_semana,
		minutos
	)


func _puede_participar_en_evento(rutina: Dictionary) -> bool:
	return NPC_SCHEDULE_RULES.puede_participar_en_evento(rutina)


func _obtener_desplazamiento_evento(
	nombre_npc: String,
	clave_evento: String
) -> Vector2:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var fecha := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(tiempo.get("estacion_id", ""))
	]
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_evento(nombre_npc, clave_evento, fecha)


func _registrar_observacion_evento_comunitario(npc: Creature, evento: Dictionary) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_relationship_system):
		return
	if not _relationship_system.has_method("registrar_observacion_evento_npc"):
		return
	var clave_evento := str(evento.get("clave", "")).strip_edges()
	# La asignación de una rutina no equivale a haber presenciado el evento.
	# Sólo se registra cuando el NPC ya llegó a su punto de reunión.
	if clave_evento.is_empty() or str(npc.get_meta("rutina_actual", "")) != clave_evento:
		return
	if (npc.get_meta("rutina_en_transito", true) == true):
		return
	var ancla_variant: Variant = npc.get_meta("rutina_ancla_ocio", null)
	if not ancla_variant is Vector2:
		return
	if npc.global_position.distance_to(ancla_variant as Vector2) > DISTANCIA_LLEGADA:
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var anio := int(tiempo.get("anio", 0))
	var dia := int(tiempo.get("dia", 0))
	if anio <= 0 or dia <= 0:
		return
	var evento_con_fecha := evento.duplicate(true)
	evento_con_fecha["evento_id"] = "%s:%d:%d" % [clave_evento, anio, dia]
	var momento := "%d:%d" % [anio, dia]
	_relationship_system.call("registrar_observacion_evento_npc", personaje_id, evento_con_fecha, momento)


func _notificar_evento_comunitario(evento: Dictionary) -> void:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var firma := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(evento.get("clave", ""))
	]
	if firma == _ultimo_aviso_evento_comunitario:
		return
	_ultimo_aviso_evento_comunitario = firma
	var nombre := str(evento.get("nombre", "Actividad comunitaria")).strip_edges()
	var ubicacion := str(evento.get("ubicacion", "la Plaza")).strip_edges()
	if nombre.is_empty():
		nombre = "Actividad comunitaria"
	if ubicacion.is_empty():
		ubicacion = "la Plaza"
	Events.community_event_started.emit("%s en %s" % [nombre, ubicacion])






func _seleccionar_rutina_respaldo_castillo(minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_respaldo_castillo(minutos)


func _aplicar_turno_comercio_rotativo(
	npc: Creature,
	rutina_actual: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	if not is_instance_valid(npc):
		return rutina_actual
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	if not NPC_SCHEDULE_RULES.debe_asignar_turno_comercio(nombre, rutina_actual, dia_semana, minutos):
		return rutina_actual

	return {
		"clave": "turno_puesto_comercio",
		"ubicacion_clave": "casa_comercio",
		"actividad_clave": "atender_puesto_comercio",
		"activo": true
	}



func _calcular_contexto_decision_ocio(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var es_intervalo_libre := false
	var minutos_hasta_compromiso := 0
	if rutina_base.is_empty():
		var rutinas_variant: Variant = npc.datos.get("rutinas", [])
		if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
			return {}
		minutos_hasta_compromiso = _obtener_minutos_hasta_siguiente_rutina(
			rutinas_variant, dia_semana, minutos
		)
		if minutos_hasta_compromiso < 60:
			return {}
		es_intervalo_libre = true
	else:
		var clave_base := str(rutina_base.get("clave", ""))
		var ubicacion_base := str(rutina_base.get("ubicacion_clave", ""))
		if not clave_base.begins_with("dia_libre") or ubicacion_base != "plaza":
			return {}

	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var actividades_por_personaje: Dictionary = _obtener_opciones_ocio_npc(nombre)
	if actividades_por_personaje.is_empty():
		return {}

	var tramo := 0
	if es_intervalo_libre:
		tramo = NPC_SCHEDULE_RULES.obtener_tramo_intervalo_libre(
			dia_semana, minutos, minutos_hasta_compromiso
		)
		if tramo < 0:
			return {}
	elif minutos >= 840 and minutos < 1020:
		tramo = 1
	elif minutos >= 1020:
		tramo = 2

	var tiempo := _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var clave_dia := "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", dia_semana))
	]
	var dias_por_anio_habito := (
		maxi(1, int(_world_atmosphere.dias_por_anio))
		if is_instance_valid(_world_atmosphere)
		else 365
	)
	var dia_habito_absoluto := (
		int(tiempo.get("anio", 0)) * dias_por_anio_habito
		+ maxi(int(tiempo.get("dia", dia_semana + 1)) - 1, 0)
	)
	var clave_decision := clave_dia + "|" + str(tramo)
	if es_intervalo_libre:
		clave_decision = NPC_SCHEDULE_RULES.obtener_clave_intervalo_libre(
			dia_habito_absoluto, minutos, minutos_hasta_compromiso, tramo
		)
		if clave_decision.is_empty():
			return {}

	return {
		"es_intervalo_libre": es_intervalo_libre,
		"minutos_hasta_compromiso": minutos_hasta_compromiso,
		"nombre": nombre,
		"actividades_por_personaje": actividades_por_personaje,
		"tramo": tramo,
		"clave_dia": clave_dia,
		"dia_habito_absoluto": dia_habito_absoluto,
		"clave_decision": clave_decision
	}


func _seleccionar_rutina_dia_libre(npc: Creature, minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_dia_libre(
		npc.get_nombre_visual(),
		minutos
	)


func _seleccionar_rutina(rutinas_variant: Variant, dia_semana: int, minutos: int, nombre_npc: String = "?") -> Dictionary:
	var resultado := NPC_SCHEDULE_RULES.seleccionar_rutina(rutinas_variant, dia_semana, minutos)
	var mejor: Dictionary = resultado.get("rutina", {})
	# No encontrar una rutina activa es normal durante los intervalos libres.
	# El diagnóstico queda disponible sólo si se habilita expresamente en runtime.
	if mejor.is_empty() and rutinas_variant is Array and bool(get_meta("debug_selector_rutina", false)):
		var vistos_variant: Variant = get_meta("diagnosticos_selector_emitidos", {})
		var vistos: Dictionary = vistos_variant if vistos_variant is Dictionary else {}
		var clave_diagnostico := "%s|%d|%d" % [nombre_npc.strip_edges().to_lower(), dia_semana, (rutinas_variant as Array).size()]
		if not vistos.has(clave_diagnostico):
			var diagnostico_rechazos: Array[String] = resultado.get("rechazos", [])
			print("NPCScheduleSystem: SELECTOR SIN COINCIDENCIA | npc=", nombre_npc, " dia=", dia_semana, " minuto=", minutos, " total=", (rutinas_variant as Array).size(), " | ", str(diagnostico_rechazos))
			vistos[clave_diagnostico] = true
			set_meta("diagnosticos_selector_emitidos", vistos)
	return mejor


## Selección determinista de refugio durante una emergencia.
## Cada candidato debe incluir clave, posicion, seguro y ruta_segura.
## Si hay criaturas dentro del reino, se prioriza el refugio seguro más cercano;
## de lo contrario se usa el castillo sólo si está cerca y el trayecto es seguro.
static func seleccionar_refugio_invasion(
	posicion_npc: Vector2,
	candidatos: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	identidad_npc: String = "",
	distancia_castillo_maxima: float = 420.0
) -> Dictionary:
	var validos: Array[Dictionary] = []
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2:
			continue
		if not bool(candidato.get("seguro", false)) or not bool(candidato.get("ruta_segura", false)):
			continue
		if str(candidato.get("clave", "")).strip_edges().is_empty():
			continue
		validos.append(candidato)
	if validos.is_empty():
		return {}

	var mejor: Dictionary = {}
	var mejor_distancia := INF
	if not hay_amenaza_interior:
		for candidato in validos:
			if str(candidato.get("tipo", "")) != "castillo":
				continue
			var distancia_castillo := posicion_npc.distance_to(candidato["posicion"])
			if distancia_castillo <= maxf(distancia_castillo_maxima, 0.0):
				return candidato.duplicate(true)

	# Si el castillo queda lejos, el NPC busca primero su propia vivienda;
	# si no está disponible, una tienda/comercio y finalmente cualquier refugio.
	if not hay_amenaza_interior:
		var hogar := str(candidatos_hogar_por_identidad(identidad_npc))
		for candidato in validos:
			var clave := str(candidato.get("clave", ""))
			if not hogar.is_empty() and clave == hogar:
				return candidato.duplicate(true)
		for candidato in validos:
			if str(candidato.get("tipo", "")) in ["comercio", "tienda"]:
				var distancia_comercio := posicion_npc.distance_to(candidato["posicion"])
				if distancia_comercio < mejor_distancia:
					mejor_distancia = distancia_comercio
					mejor = candidato
		if not mejor.is_empty():
			return mejor.duplicate(true)

	# Con amenaza dentro, no se cruza el reino hacia un refugio preferente:
	# se toma el edificio seguro más próximo a la posición física actual.
	mejor_distancia = INF
	for candidato in validos:
		var distancia := posicion_npc.distance_to(candidato["posicion"])
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = candidato
	return mejor.duplicate(true)


static func candidatos_hogar_por_identidad(identidad_npc: String) -> String:
	var nombre := identidad_npc.strip_edges().to_lower()
	if nombre.is_empty():
		return ""
	return str(HOGARES_NPC.get(nombre, ""))static func obtener_espera_reintento_social_ms(intentos: int, identidad: String = "") -> int:
	return NPC_SCHEDULE_ROUTE_RETRY_SERVICE.obtener_espera_reintento_social_ms(intentos, identidad)

func _programar_reintento_objetivo_social(npc: Creature, ahora_ms: int) -> bool:
	if not is_instance_valid(npc):
		return false
	var intentos := int(npc.get_meta("npc_objetivo_social_intentos_ruta", 0)) + 1
	npc.set_meta("npc_objetivo_social_intentos_ruta", intentos)
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta(
		"npc_objetivo_social_reintento_ms",
		ahora_ms + obtener_espera_reintento_social_ms(intentos, identidad)
	)
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	return intentos < 5


func _limpiar_reintento_objetivo_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("npc_objetivo_social_intentos_ruta")
	npc.remove_meta("npc_objetivo_social_reintento_ms")
	npc.set_meta("npc_objetivo_social_ruta_fallida", false)


func _programar_reintento_ruta(npc: Creature, ahora_ms: int, firma: String) -> void:
	if not is_instance_valid(npc):
		return
	var firma_anterior := str(npc.get_meta("rutina_reintento_firma", ""))
	var intentos := int(npc.get_meta("rutina_ruta_intentos", 0))
	if firma_anterior != firma:
		intentos = 0
	intentos += 1
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta("rutina_reintento_firma", firma)
	npc.set_meta("rutina_ruta_intentos", intentos)
	npc.set_meta("rutina_ruta_fallida", true)
	if reintentos_ruta_agotados(intentos):
		npc.set_meta("rutina_ruta_reintentos_agotados", true)
		npc.remove_meta("rutina_ruta_reintento_ms")
		return
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta(
		"rutina_ruta_reintento_ms",
		ahora_ms + obtener_espera_reintento_ruta_ms(intentos, identidad)
	)


func _limpiar_reintentos_ruta(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("rutina_ruta_intentos")
	npc.remove_meta("rutina_reintento_firma")
	npc.remove_meta("rutina_ruta_reintento_ms")
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta("rutina_ruta_fallida", false)


static func ha_llegado_a_destino(
	posicion_actual: Vector2,
	destino: Variant,
	distancia: float = DISTANCIA_LLEGADA
) -> bool:
	return destino is Vector2 and posicion_actual.distance_to(destino) <= maxf(distancia, 0.0)


static func actividad_social_bloqueada(npc: Creature) -> bool:
	if not is_instance_valid(npc):
		return true
	return (
		(npc.get_meta("_conversacion_ambiental_activa", false) == true)
		or (npc.get_meta("conversacion_npc_bloqueada", false) == true)
		or (npc.get_meta("dialogo_rutina_pausada", false) == true)
		or (npc.get_meta("cinematica_npc_activa", false) == true)
	)

static func rutina_permite_objetivo_social(rutina_actual: String) -> bool:
	return rutina_actual.strip_edges().to_lower().begins_with("dia_libre")

static func seleccionar_objetivo_mirada(
	posicion_actual: Vector2,
	candidatos: Array[Dictionary],
	radio: float = 128.0,
	distancia_minima: float = 24.0
) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_objetivo_mirada(
		posicion_actual, candidatos, radio, distancia_minima
	)
static func puesto_interior_ocupado(
	npc: Creature,
	otros_npcs: Array,
	destino_global: Vector2,
	distancia_minima: float = 38.0
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.puesto_interior_ocupado(
		npc, otros_npcs, destino_global, distancia_minima
	)


static func obtener_postura_actividad_interior(actividad: String, minutos: int) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_postura_actividad_interior(actividad, minutos)


static func obtener_duracion_actividad_interior(actividad: String, es_hogar: bool = false) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_duracion_actividad_interior(actividad, es_hogar)


static func _iniciar_actividad_puesto_interior(
	npc: Creature,
	actividad: String,
	minutos: int,
	es_hogar: bool,
	destino_global: Vector2 = Vector2(INF, INF),
	posicion_mueble: Vector2 = Vector2(INF, INF)
) -> void:
	NPC_SCHEDULE_INTERIOR_RULES.iniciar_actividad_puesto_interior(
		npc, actividad, minutos, es_hogar, destino_global, posicion_mueble
	)


static func actividad_interior_terminada(minuto_inicio: int, minuto_actual: int, duracion: int) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.actividad_interior_terminada(
		minuto_inicio, minuto_actual, duracion
	)


static func debe_completar_produccion_con_interior_cerrado(
	interior_activo: bool,
	npc_en_su_edificio: bool,
	puesto_en_uso: bool,
	actividad_terminada: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.debe_completar_produccion_con_interior_cerrado(
		interior_activo, npc_en_su_edificio, puesto_en_uso, actividad_terminada
	)


static func interior_objetivo_activo(interior_activo: bool, interior_actual: String, edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.interior_objetivo_activo(
		interior_activo, interior_actual, edificio_id
	)


static func reserva_puesto_sigue_ocupada(
	distancia_al_puesto: float,
	distancia_llegada: float,
	puesto_en_uso: bool,
	ruta_activa: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_sigue_ocupada(
		distancia_al_puesto, distancia_llegada, puesto_en_uso, ruta_activa
	)


static func reserva_puesto_interior_vigente(npc: Creature) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_interior_vigente(npc)


static func npc_en_arbol_y_no_eliminado(npc: Creature) -> bool:
	return (
		is_instance_valid(npc)
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
	)


func _obtener_npcs_torres() -> Array:
	if _actualizacion_en_curso:
		return _npcs_actualizacion
	var npcs_activos: Array = []
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			npcs_activos.append(candidato)
	return npcs_activos


## Comparte el estado temporal del tick; fuera de él consulta la fuente de tiempo.
func _obtener_tiempo_actual() -> Dictionary:
	if _actualizacion_en_curso:
		return _tiempo_mundo_actualizacion
	if is_instance_valid(_world_atmosphere):
		return _world_atmosphere.obtener_tiempo()
	return {}


## Congela una rutina interior mientras el jugador conversa con el NPC.
## La ruta y el puesto reservado se conservan; sólo se pausa el reloj de la tarea.
func pausar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_detener_animacion_actividad_interior(npc)
	_detener_animacion_ocio_exterior(npc)
	_limpiar_mirada_ocio_exterior(npc, true)
	# Conserva la orientación propia del NPC para recuperarla al despedirse.
	var direccion_previa := npc.obtener_direccion_visual()
	npc.set_meta("dialogo_direccion_visual_previa", direccion_previa)
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("dialogo_rutina_pausa_minuto", minutos)
	# La conversación es una interacción cara a cara, también si el NPC estaba
	# trabajando dentro de un edificio. No se modifica su posición ni su ruta.
	var jugador := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		npc.mirar_hacia(jugador.global_position)


## Reanuda exactamente la misma tarea. El tiempo dedicado a hablar no cuenta
## como tiempo de trabajo ni hace que el NPC abandone prematuramente su puesto.
func reanudar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minuto_pausa := int(npc.get_meta("dialogo_rutina_pausa_minuto", 0))
	# Si el reloj se retiró durante el diálogo (por ejemplo, al cambiar de zona),
	# no asumir medianoche: eso desplazaría hasta casi un día los anclajes de
	# ocio y de trabajo. Sin hora fiable, la pausa no consume tiempo de rutina.
	var tiene_hora_mundo := tiempo.has("hora_del_dia")
	var minuto_actual := (
		clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
		if tiene_hora_mundo
		else minuto_pausa
	)
	var transcurrido := (
		NPC_SCHEDULE_RULES.calcular_minutos_pausa(minuto_pausa, minuto_actual)
		if tiene_hora_mundo
		else 0
	)
	# La conversación pausa también el bloque de ocio autónomo. Sin desplazar
	# estos anclajes, al despedirse el NPC podría considerar terminada su tarea
	# sólo por el tiempo que pasó hablando con el jugador.
	if npc.has_meta("npc_mind_decision_minuto_inicio"):
		var inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minuto_actual))
		npc.set_meta(
			"npc_mind_decision_minuto_inicio",
			NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(inicio_decision, transcurrido)
		)
	if npc.has_meta("npc_mind_reconsideracion_reintento_minuto"):
		var reintento_decision := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		if reintento_decision >= 0:
			npc.set_meta(
				"npc_mind_reconsideracion_reintento_minuto",
				NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(reintento_decision, transcurrido)
			)
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		var inicio := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minuto_actual))
		npc.set_meta("rutina_puesto_interior_inicio_minuto", posmod(inicio + transcurrido, 1440))
	var direccion_previa: Variant = npc.get_meta("dialogo_direccion_visual_previa", Vector2.DOWN)
	npc.remove_meta("dialogo_rutina_pausada")
	npc.remove_meta("dialogo_rutina_pausa_minuto")
	npc.remove_meta("dialogo_direccion_visual_previa")
	# DialogueSystem pausa el componente CreatureMovement al abrir. La agenda
	# debe quitar esa pausa también cuando ella es quien gestiona el diálogo.
	if npc.is_alive:
		npc.reanudar_movimiento_temporal()
	else:
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_muerto):
			movimiento_muerto.detener()
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		_actualizar_animacion_actividad_interior(npc)
	if direccion_previa is Vector2 and (direccion_previa as Vector2).length_squared() > 0.01:
		npc.mirar_hacia(npc.global_position + (direccion_previa as Vector2) * 100.0)


static func minutos_entre_instantes_dia(minuto_inicio: int, minuto_fin: int) -> int:
	return posmod(minuto_fin - minuto_inicio, 1440)


func _presentador_animacion() -> RefCounted:
	if _animation_presenter == null:
		_animation_presenter = NPC_SCHEDULE_ANIMATION_PRESENTER.new()
		_animation_presenter.call(
			"configurar",
			Callable(self, "_obtener_muebles_por_tokens"),
			Callable(self, "es_ubicacion_hogar"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_jugador_mirada_ocio")
		)
	return _animation_presenter


func _obtener_jugador_mirada_ocio() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _servicio_decision_tiempo_libre() -> RefCounted:
	if not is_instance_valid(_free_time_decision_service):
		_free_time_decision_service = NPC_FREE_TIME_DECISION_SERVICE_SCRIPT.new()
		var callbacks := {
			"resolver_contexto_ocio": Callable(self, "_calcular_contexto_decision_ocio"),
			"filtrar_opciones_alcanzables": Callable(self, "_filtrar_opciones_ocio_alcanzables"),
			"filtrar_opciones_por_tiempo": Callable(self, "_filtrar_opciones_por_tiempo_disponible"),
			"minutos_entre_instantes": Callable(self, "_resolver_minutos_entre_instantes_ocio"),
			"obtener_rasgos": Callable(self, "_resolver_rasgos_personalidad_ocio"),
			"es_ubicacion_hogar": Callable(self, "_resolver_es_ubicacion_hogar_ocio"),
			"obtener_duracion_actividad": Callable(self, "_resolver_duracion_actividad_ocio"),
			"obtener_desplazamiento": Callable(self, "_obtener_desplazamiento_ocio"),
			"obtener_npc_mind": Callable(self, "_obtener_npc_mind_para_ocio")
		}
		_free_time_decision_service.call("configurar", _relationship_system, POSICIONES, callbacks)
	return _free_time_decision_service

func _obtener_npc_mind_para_ocio() -> Node:
	return get_node_or_null("/root/NPCMind")


func _resolver_minutos_entre_instantes_ocio(inicio: int, fin: int) -> int:
	return minutos_entre_instantes_dia(inicio, fin)


func _resolver_rasgos_personalidad_ocio(personalidad: Dictionary) -> Dictionary:
	return obtener_rasgos_personalidad(personalidad)


func _resolver_es_ubicacion_hogar_ocio(ubicacion: String) -> bool:
	return es_ubicacion_hogar(ubicacion)


func _resolver_duracion_actividad_ocio(actividad: String, es_hogar: bool) -> int:
	return obtener_duracion_actividad_interior(actividad, es_hogar)


func _configurar_servicio_economico() -> void:
	if _economy_service == null:
		_economy_service = NPC_SCHEDULE_ECONOMY_SERVICE.new()
	_economy_service.configurar(
		_world_atmosphere,
		_world_items,
		Callable(self, "_clave_fecha_actual"),
		Callable(self, "es_ubicacion_hogar")
	)


func _servicio_reunion_castillo() -> RefCounted:
	if not is_instance_valid(_castle_gathering_service):
		_castle_gathering_service = NPC_CASTLE_GATHERING_SERVICE_SCRIPT.new()
		_castle_gathering_service.call("configurar", {
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"hay_zona_activa": Callable(self, "_hay_zona_activa_reunion_castillo"),
			"obtener_relacion": Callable(self, "_obtener_relacion_vinculo_castillo")
		})
	return _castle_gathering_service


func _hay_zona_activa_reunion_castillo() -> bool:
	return is_instance_valid(_zona)


func _obtener_relacion_vinculo_castillo(personaje_a: String, personaje_b: String) -> Dictionary:
	if is_instance_valid(_relationship_system):
		return _relationship_system.obtener_relacion_entre_npc(personaje_a, personaje_b)
	return RelationshipSystem.obtener_relacion_entre_npc(personaje_a, personaje_b)


func _servicio_evacuacion_invasion() -> RefCounted:
	if not is_instance_valid(_invasion_evacuation_service):
		_invasion_evacuation_service = NPC_SCHEDULE_INVASION_EVACUATION_SERVICE_SCRIPT.new()
		_invasion_evacuation_service.call("configurar", {
			"obtener_zona": Callable(self, "_obtener_zona_evacuacion"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"finalizar_actividad_social": Callable(self, "_finalizar_actividad_social"),
			"obtener_hogar": Callable(self, "_obtener_hogar_evacuacion"),
			"obtener_espera_reintento": Callable(self, "_obtener_espera_reintento_evacuacion"),
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"obtener_tipo_zona_actual": Callable(self, "_obtener_tipo_zona_actual_evacuacion"),
			"aplicar_rutina": Callable(self, "_aplicar_rutina")
		})
	return _invasion_evacuation_service


func _obtener_zona_evacuacion() -> Node:
	return _zona


func _obtener_hogar_evacuacion(nombre_npc: String) -> String:
	return candidatos_hogar_por_identidad(nombre_npc)


func _obtener_espera_reintento_evacuacion(intentos: int, identidad: String) -> int:
	return obtener_espera_reintento_ruta_ms(intentos, identidad)


func _obtener_tipo_zona_actual_evacuacion() -> String:
	if is_instance_valid(_zone_manager) and _zone_manager.has_method("obtener_tipo_actual"):
		return str(_zone_manager.call("obtener_tipo_actual"))
	return ""


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	relationship_system: RelationshipSystemService = null,
	navigation_system: NPCNavigationSystem = null,
	world_items: GarliaWorldItems = null,
	conversation_system: Node = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_relationship_system = relationship_system
	_free_time_decision_service = null
	_npc_navigation_system = navigation_system
	_world_items = world_items
	_npc_conversation_system = conversation_system
	_social_objective_service = null
	_castle_gathering_service = null
	_invasion_evacuation_service = null
	_configurar_servicio_economico()
	if is_instance_valid(_npc_navigation_system):
		if not _npc_navigation_system.malla_reconstruida.is_connected(_reiniciar_rutas_npc_tras_reconstruccion):
			_npc_navigation_system.malla_reconstruida.connect(_reiniciar_rutas_npc_tras_reconstruccion)
	add_to_group("npc_schedule_system")


static func tiene_ubicacion(clave: String) -> bool:
	return POSICIONES.has(clave.strip_edges().to_lower())


## Devuelve el punto exterior real al que debe dirigirse una rutina.
## Los edificios usan el umbral; los espacios abiertos conservan su ancla.
static func obtener_destino_local_ubicacion(clave_ubicacion: String) -> Vector2:
	var clave := clave_ubicacion.strip_edges().to_lower()
	if ENTRADAS_INTERIORES.has(clave):
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		return entrada.get("pos", POSICIONES.get(clave, Vector2.ZERO)) + Vector2(0.0, 28.0)
	return POSICIONES.get(clave, Vector2.ZERO)




static func obtener_posicion_inicial(clave: String) -> Vector2:
	var buscada := clave.strip_edges().to_lower()
	var posicion: Variant = POSICIONES.get(buscada, POSICIONES["plaza"])
	if posicion is Vector2:
		return posicion
	return Vector2.ZERO


static func obtener_clave_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> String:
	var clave := nombre_npc.strip_edges().to_lower()
	var ubicacion := str(HOGARES_NPC.get(clave, ubicacion_respaldo)).strip_edges().to_lower()
	return ubicacion if POSICIONES.has(ubicacion) else "plaza"


## En una vivienda el habitante conserva su puesto durante toda la actividad.
## En edificios públicos puede rotar de estación, pero sólo en intervalos amplios.
static func es_ubicacion_hogar(edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id)
static func obtener_indice_puesto_interior(
	nombre_npc: String,
	edificio_id: String,
	actividad: String,
	minutos: int,
	cantidad_puestos: int
) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_indice_puesto_interior(
		nombre_npc, edificio_id, actividad, minutos, cantidad_puestos
	)
static func obtener_posicion_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> Vector2:
	return obtener_posicion_inicial(obtener_clave_hogar(nombre_npc, ubicacion_respaldo))

## Identifica el lugar físico a partir de la posición local de Torres.
## Para interiores se usa el identificador real del edificio; para exteriores,
## la proximidad a una puerta o al área común. No confunde el destino planeado
## con una llegada efectiva.
static func detectar_ubicacion_cercana(
	posicion_local: Vector2,
	edificio_actual: String = "",
	radio_exterior: float = 96.0
) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		for clave in ENTRADAS_INTERIORES:
			var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
			if str(entrada.get("id", "")).strip_edges().to_lower() == edificio_id:
				return {
					"clave": str(clave),
					"tipo": "interior",
					"distancia": 0.0,
					"confianza": 1.0
				}
		return {}

	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {
			"clave": mejor_clave,
			"tipo": "exterior_edificio",
			"distancia": mejor_distancia,
			"confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)
		}

	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {
			"clave": "plaza",
			"tipo": "espacio_publico",
			"distancia": distancia_plaza,
			"confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)
		}
	return {}


## Evita que dos ubicaciones cercanas alternen por pequeñas variaciones de posición.
## La ubicación anterior sólo se conserva mientras siga dentro de su radio físico;
## nunca mantiene un lugar después de que el NPC realmente se aleja.
static func estabilizar_deteccion_ubicacion(
	posicion_local: Vector2,
	deteccion_actual: Dictionary,
	ubicacion_previa: String,
	margen: float = 18.0
) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual:
		return deteccion_actual
	if not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual

	var entrada: Dictionary = ENTRADAS_INTERIORES[anterior]
	var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
	var distancia_anterior := posicion_local.distance_to(puerta)
	var limite := 96.0
	if distancia_anterior > limite:
		return deteccion_actual
	var distancia_actual := float(deteccion_actual.get("distancia", INF))
	if distancia_anterior > distancia_actual + maxf(margen, 0.0):
		return deteccion_actual
	return {
		"clave": anterior,
		"tipo": "exterior_edificio",
		"distancia": distancia_anterior,
		"confianza": clampf(1.0 - distancia_anterior / limite, 0.0, 1.0)
	}




func actualizar(delta: float = INTERVALO_ACTUALIZACION) -> void:
	_tiempo_actualizacion += delta
	if _tiempo_actualizacion < INTERVALO_ACTUALIZACION:
		return
	_tiempo_actualizacion = 0.0

	if not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		if is_instance_valid(_npc_navigation_system):
			_npc_navigation_system.invalidar()
		_zona = null
		return
	if not is_instance_valid(_world_atmosphere):
		return

	var zona_actual := _zone_manager.obtener_zona_actual() as Node2D
	if not is_instance_valid(zona_actual):
		return
	_zona = zona_actual
	if not is_instance_valid(_npc_navigation_system):
		return
	# El servicio construye y vigila la malla; la agenda sólo continúa cuando
	# la geometría de Torres está lista para calcular rutas.
	if not _npc_navigation_system.actualizar(zona_actual, delta):
		return

	var tiempo := _world_atmosphere.obtener_tiempo()
	if not (tiempo.get("calendario_cargado", false) == true):
		return

	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)

	_npcs_actualizacion.clear()
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			_npcs_actualizacion.append(candidato)
	_registrar_importacion_diaria_harina_saira(_npcs_actualizacion)
	_actualizacion_en_curso = true
	_tiempo_mundo_actualizacion = tiempo
	_jugador_actualizacion = get_tree().get_first_node_in_group("player") as Node2D
	for npc_variant in _npcs_actualizacion:
		if not npc_variant is Creature:
			continue
		var npc := npc_variant as Creature
		if not npc_en_arbol_y_no_eliminado(npc):
			continue
		# Un NPC muerto conserva su instancia para que el estado visual no se
		# confunda con una baja del catálogo, pero nunca debe reanudar rutinas.
		if not npc.is_alive:
			_limpiar_estado_npc_muerto(npc)
			continue
		_registrar_nomina_diaria_npc(npc)
		_actualizar_deteccion_ubicacion(npc)
		_actualizar_mente_npc(npc, minutos, tiempo)
		if bool(npc.get_meta("invasion_evacuando", false)):
			_actualizar_evacuacion_invasion(npc)
			continue
		var es_hora_de_dormir := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
		if es_hora_de_dormir:
			# Las conversaciones ambientales también podían retener al NPC antes
			# de que el planificador aplicara su rutina de regreso al hogar.
			if (npc.get_meta("_conversacion_ambiental_activa", false) == true):
				npc.remove_meta("_conversacion_ambiental_activa")
				var movimiento_nocturno := npc.get_node_or_null("CreatureMovement") as CreatureMovement
				if is_instance_valid(movimiento_nocturno):
					movimiento_nocturno.detener_por_rutina()
				npc.set_meta("rutina_en_transito", false)
				npc.set_meta("rutina_firma", "")
			if (npc.get_meta("actividad_social_activa", false) == true) or (npc.get_meta("acercamiento_social_activo", false) == true):
				_finalizar_actividad_social(npc)
		if _actualizar_actividad_social(npc, delta):
			continue
		if _actualizar_objetivo_social_npc(npc, delta, minutos):
			continue
		# Los NPC exteriores pueden estar ocultos porque el jugador está dentro
		# de otro edificio. Sus horarios siguen avanzando en segundo plano.
		_aplicar_rutina(npc, dia_semana, minutos)
		_actualizar_paseo_ambiental_exterior(npc, minutos)
	_actualizacion_en_curso = false
	_npcs_actualizacion.clear()
	_jugador_actualizacion = null
	_tiempo_mundo_actualizacion.clear()
	_separar_npcs_superpuestos()
	# Si el jugador cargó una partida dentro de un edificio, algunos NPC
	# pueden materializarse después de reconstruir la habitación. Una vez que
	# sus rutinas están actualizadas, incorporar a los que trabajan allí.
	if is_instance_valid(_zona) and _zona.has_method("sincronizar_npcs_del_interior"):
		_zona.call("sincronizar_npcs_del_interior")
	_actualizar_interaccion_panaderia()
	_sincronizar_stock_pan_saira()


## Libera una sola vez las tareas temporales de un habitante que acaba de morir.
## La instancia permanece en escena para su transición visual, pero no puede
## seguir reteniendo a su compañero ni una reserva de puesto.
func _limpiar_estado_npc_muerto(npc: Creature, mind_override: Node = null) -> void:
	if not is_instance_valid(npc) or npc.get_meta("_npc_estado_muerte_limpiado", false):
		return
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if not objetivo.is_empty():
		var mind := mind_override if is_instance_valid(mind_override) else get_node_or_null("/root/NPCMind")
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if is_instance_valid(mind) and mind.has_method("completar_objetivo"):
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		else:
			_liberar_reserva_objetivo_social(npc, str(objetivo.get("objetivo_personaje", "")))
			for clave_objetivo in [
				"npc_objetivo_social", "npc_objetivo_social_tiempo",
				"npc_objetivo_social_espera", "npc_objetivo_social_en_curso",
				"npc_objetivo_social_ultima_posicion", "npc_objetivo_social_ultimo_progreso_ms"
			]:
				npc.remove_meta(clave_objetivo)
			_limpiar_reintento_objetivo_social(npc)
	_finalizar_actividad_social(npc)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		# También liberar la pausa temporal: si la instancia se recicla o revive,
		# no debe heredar el bloqueo del diálogo que precedió a la muerte.
		movimiento.reanudar_temporalmente()
		movimiento.detener()
	for clave in METADATOS_RUTINA_TEMPORALES_MUERTE:
		npc.remove_meta(clave)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("_npc_estado_muerte_limpiado", true)


## Mantiene los métodos de agenda consumidos por el administrador de invasiones.
func iniciar_evacuacion_invasion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	return bool(_servicio_evacuacion_invasion().call(
		"iniciar_evacuacion", npc, candidatos_refugio,
		hay_amenaza_interior, distancia_castillo_maxima
	))


func _actualizar_evacuacion_invasion(npc: Creature) -> void:
	_servicio_evacuacion_invasion().call("actualizar", npc)


func finalizar_evacuacion_invasion() -> void:
	_servicio_evacuacion_invasion().call("finalizar_evacuacion")


## Reserva temporalmente el movimiento de un NPC para que pueda acercarse
## al jugador usando la misma malla AStar de sus rutinas habituales.
func iniciar_acercamiento_social(npc: Creature, jugador: Node2D) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(jugador):
		return false
	if not _navegacion_lista():
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false

	var hacia_npc := jugador.global_position.direction_to(npc.global_position)
	if hacia_npc.length_squared() <= 0.001:
		hacia_npc = Vector2.RIGHT
	var direcciones: Array[Vector2] = [
		hacia_npc,
		Vector2.RIGHT,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.UP,
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized()
	]
	for direccion in direcciones:
		var destino := jugador.global_position + direccion * 48.0
		var ruta := _crear_ruta(npc.global_position, destino)
		if ruta.is_empty():
			continue
		npc.set_meta("acercamiento_social_activo", true)
		movimiento.establecer_ruta(ruta)
		return true
	return false



## Envía temporalmente a un NPC a una actividad cotidiana. Al terminar,
## recupera su rutina desde la posición alcanzada.
func iniciar_actividad_social(npc: Creature, destino_local: Vector2, duracion: float = 5.0) -> bool:
	if not is_instance_valid(npc) or not _navegacion_lista() or not is_instance_valid(_zona):
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false
	var destino_global := _zona.to_global(destino_local)
	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		return false
	npc.set_meta("actividad_social_activa", true)
	npc.set_meta("actividad_social_tiempo", maxf(duracion, 1.0))
	npc.set_meta("actividad_social_destino_global", destino_global)
	npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
	npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	movimiento.establecer_ruta(ruta)
	return true


func _actualizar_actividad_social(npc: Creature, delta: float) -> bool:
	if not (npc.get_meta("actividad_social_activa", false) == true):
		return false
	if _esta_lloviendo_en_posicion(npc.global_position):
		# La actividad al aire libre se interrumpe para que la rutina normal
		# pueda enviarlo a un edificio cercano.
		_finalizar_actividad_social(npc)
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		_finalizar_actividad_social(npc)
		return false
	if actividad_social_bloqueada(npc):
		# El reloj de la actividad se pausa mientras otro sistema controla al NPC.
		# Reiniciar la referencia evita detectar el diálogo/cinemática como atasco.
		npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
		npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
		return true
	var destino_variant: Variant = npc.get_meta("actividad_social_destino_global", null)
	if not destino_variant is Vector2:
		_finalizar_actividad_social(npc)
		return false
	if movimiento.rutina_terminada():
		# Una reconstrucción de navegación o una interrupción puede detener la
		# ruta antes de llegar. No consumir el tiempo de actividad hasta alcanzar
		# realmente el punto reservado.
		if npc.global_position.distance_to(destino_variant) > DISTANCIA_LLEGADA:
			var ruta_reanudada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_reanudada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_reanudada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
			return true
	else:
		var ahora_ms := Time.get_ticks_msec()
		var ultima_posicion_variant: Variant = npc.get_meta(
			"actividad_social_ultima_posicion", npc.global_position
		)
		var ultima_posicion: Vector2 = (
			ultima_posicion_variant if ultima_posicion_variant is Vector2 else npc.global_position
		)
		var ultimo_progreso_ms := int(
			npc.get_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		)
		if npc.global_position.distance_to(ultima_posicion) >= 8.0:
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		elif ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
			var ruta_recalculada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_recalculada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_recalculada)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		return true
	npc.set_meta("rutina_en_transito", false)
	var restante := float(npc.get_meta("actividad_social_tiempo", 5.0)) - maxf(delta, 0.0)
	npc.set_meta("actividad_social_tiempo", restante)
	if restante <= 0.0:
		_finalizar_actividad_social(npc)
	return true


func _finalizar_actividad_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.remove_meta("actividad_social_activa")
	npc.remove_meta("actividad_social_tiempo")
	npc.remove_meta("actividad_social_destino_global")
	npc.remove_meta("actividad_social_ultima_posicion")
	npc.remove_meta("actividad_social_ultimo_progreso_ms")
	npc.remove_meta("acercamiento_social_activo")
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


## Al terminar o cancelar la iniciativa, el NPC retoma su destino canónico
## desde la posición actual, sin perder su horario.
func finalizar_acercamiento_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if not npc.is_alive:
		npc.remove_meta("acercamiento_social_activo")
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_muerto != null:
			movimiento_muerto.reanudar_temporalmente()
			movimiento_muerto.detener_por_rutina()
		return
	npc.remove_meta("acercamiento_social_activo")
	# El diálogo ya reanudó el movimiento temporal. Detener primero la ruta
	# de acercamiento evita que sobreviva si falta contexto para restaurar
	# la rutina canónica (por ejemplo, durante una transición de zona).
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	if not is_instance_valid(_world_atmosphere) or not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres" or not _navegacion_lista():
		return
	var tiempo := _obtener_tiempo_actual()
	if not (tiempo.get("calendario_cargado", false) == true):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_aplicar_rutina(npc, dia_semana, minutos)


func _navegacion_lista() -> bool:
	return is_instance_valid(_npc_navigation_system) and _npc_navigation_system.esta_lista()


func _crear_ruta(origen: Vector2, destino: Vector2) -> PackedVector2Array:
	if not _navegacion_lista():
		return PackedVector2Array()
	return _npc_navigation_system.crear_ruta(origen, destino)


func _reiniciar_rutas_npc_tras_reconstruccion(celdas_modificadas: Array[Vector2] = []) -> void:
	for npc_variant in _obtener_npcs_torres():
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc.is_alive:
			continue
		if bool(npc.get_meta("acercamiento_social_activo", false)):
			continue
		# Un encuentro social que falló al calcular ruta no tiene ruta activa
		# que pueda intersectar celdas. Si la geometría cambió, liberar su
		# backoff para que el objetivo pruebe de nuevo en el siguiente tick.
		var objetivo_social: Variant = npc.get_meta("npc_objetivo_social", {})
		if (
			not celdas_modificadas.is_empty()
			and objetivo_social is Dictionary
			and not (objetivo_social as Dictionary).is_empty()
			and bool(npc.get_meta("npc_objetivo_social_ruta_fallida", false))
		):
			_limpiar_reintento_objetivo_social(npc)
		var ruta_fallida := bool(npc.get_meta("rutina_ruta_fallida", false))
		var en_transito := bool(npc.get_meta("rutina_en_transito", false))
		if not ruta_fallida and not en_transito:
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento == null:
			continue
		# Los destinos fallidos vuelven a probarse cuando cambia la geometría.
		# Una ruta activa sólo se reinicia si uno de sus waypoints pendientes
		# coincide con una celda que cambió de bloqueada a libre o viceversa.
		if en_transito and not ruta_fallida:
			if not movimiento.rutina_ruta_afectada_por_celdas(celdas_modificadas):
				continue
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		npc.remove_meta("rutina_ultima_posicion_vigilada")
		npc.remove_meta("rutina_ultimo_progreso_ms")
		npc.set_meta("rutina_firma", "")
		if bool(npc.get_meta("actividad_social_activa", false)):
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())


func _resolver_rutina_base_y_eventos(
	npc: Creature,
	dia_semana: int,
	minutos: int,
	nombre_para_descanso: String
) -> Dictionary:
	var rutinas_variant: Variant = npc.datos.get("rutinas", [])
	var rutina: Dictionary
	# Elian mantiene la panadería abierta durante la última hora de compras.
	# Es un ajuste local de la simulación: no modifica horarios canónicos en Supabase.
	if nombre_para_descanso == "elian" and rutinas_variant is Array:
		# Sólo se reemplaza el diccionario de cierre; el resto del calendario se comparte en lectura.
		var rutinas_elian: Array = (rutinas_variant as Array).duplicate()
		for indice_rutina in range(rutinas_elian.size()):
			var rutina_variant: Variant = rutinas_elian[indice_rutina]
			if rutina_variant is Dictionary and str(rutina_variant.get("clave", "")) == "cerrar_panaderia":
				var cierre: Dictionary = rutina_variant.duplicate(true)
				cierre["hora_fin"] = "17:00"
				rutinas_elian[indice_rutina] = cierre
		rutinas_variant = rutinas_elian
	# El índice 4 representa el día número 5 del calendario: descanso para
	# todos los NPC con oficio. Los habitantes sin oficio conservan sus rutinas.
	if dia_semana == 4 and (not (npc.get_meta("habitante_sin_oficio", false) == true) or nombre_para_descanso in ["mara", "ivo", "nima"]):
		rutina = _seleccionar_rutina_dia_libre(npc, minutos)
	else:
		rutina = _seleccionar_rutina(rutinas_variant, dia_semana, minutos, npc.get_nombre_visual())

	# La reunión nocturna se añade después como actividad social opcional
	# para grupos disponibles; trabajo, invitaciones y eventos conservan prioridad.
	# Las rutinas de trabajo y los horarios canónicos permanecen intactos.
	# Sólo se matizan los momentos libres con actividades propias.
	rutina = _aplicar_variacion_tiempo_libre(npc, rutina, dia_semana, minutos)

	# Una invitación aceptada ocupa únicamente una franja libre del día acordado.
	var invitacion := _obtener_rutina_invitacion(npc, rutina, minutos)
	if not invitacion.is_empty():
		rutina = invitacion

	# Los acontecimientos comunitarios sólo ocupan horas libres o días de
	# descanso. Nunca desplazan a un NPC de su trabajo, guardia o investigación.
	var evento_comunitario: Dictionary = _obtener_evento_comunitario(dia_semana, minutos)
	if not evento_comunitario.is_empty() and _puede_participar_en_evento(rutina):
		var clave_evento := str(evento_comunitario.get("clave", ""))
		var desplazamiento_evento := _obtener_desplazamiento_evento(
			npc.get_nombre_visual(), clave_evento
		)
		rutina = {
			"clave": clave_evento,
			"ubicacion_clave": "plaza",
			"actividad_clave": str(evento_comunitario.get("actividad", "participar_en_evento")),
			"variacion_posicion": desplazamiento_evento,
			"activo": true
		}
		npc.set_meta("evento_comunitario_actual", clave_evento)
		npc.set_meta("evento_comunitario_datos", evento_comunitario.duplicate(true))
		_notificar_evento_comunitario(evento_comunitario)
	else:
		npc.set_meta("evento_comunitario_actual", "")
		npc.remove_meta("evento_comunitario_datos")

	# El encuentro de tres sólo puede usar tiempo libre que no esté reservado
	# por invitaciones ni acontecimientos comunitarios.
	var encuentro_trio := _obtener_rutina_encuentro_trio(
		npc, dia_semana, minutos, rutina, evento_comunitario
	)
	if not encuentro_trio.is_empty():
		rutina = encuentro_trio

	return {
		"rutinas": rutinas_variant,
		"rutina": rutina,
		"evento_comunitario": evento_comunitario
	}


func _aplicar_rutina(npc: Creature, dia_semana: int, minutos: int) -> void:
	# La conversación con el jugador congela la agenda completa, no sólo el
	# movimiento. Evita que un cambio de horario saque al NPC de su tarea
	# mientras el diálogo sigue abierto.
	if npc.get_meta("dialogo_rutina_pausada", false):
		return
	var horario_nocturno := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
	if horario_nocturno and ((npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true)):
		# Cancela acercamientos y charlas iniciadas antes de la hora de dormir.
		_finalizar_actividad_social(npc)
	elif (npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true):
		return
	var nombre_para_descanso := npc.get_nombre_visual().strip_edges().to_lower()
	var hogar_respaldo := obtener_clave_hogar(nombre_para_descanso, "plaza")
	var seleccion_rutina := _resolver_rutina_base_y_eventos(
		npc, dia_semana, minutos, nombre_para_descanso
	)
	var rutinas_variant: Variant = seleccion_rutina.get("rutinas", [])
	var rutina: Dictionary = seleccion_rutina.get("rutina", {})
	var evento_comunitario: Dictionary = seleccion_rutina.get("evento_comunitario", {})

	# En horario comercial, algunos vecinos cubren puestos por turnos.
	# Los trabajos esenciales y los eventos comunitarios conservan prioridad.
	rutina = _aplicar_turno_comercio_rotativo(npc, rutina, dia_semana, minutos)

	var nombre_npc := nombre_para_descanso
	if nombre_npc in ["abel", "liam"] and (not rutinas_variant is Array or (rutinas_variant as Array).is_empty()) and dia_semana != 4:
		rutina = _seleccionar_rutina_respaldo_castillo(minutos)

	# Prioridad nocturna global: ninguna rutina de ocio, evento comunitario,
	# invitación o encuentro puede concentrar habitantes en la plaza/castillo.
	# Cada NPC vuelve a su hogar para dormir; los turnos laborales explícitos
	# se mantienen únicamente si están marcados como trabajo/guardia.
	if horario_nocturno:
		var actividad_previa := str(rutina.get("actividad_clave", "")).strip_edges().to_lower()
		var es_turno_esencial := (
			actividad_previa.contains("trabaj")
			or actividad_previa.contains("guard")
			or actividad_previa.contains("vigilar")
			or actividad_previa.contains("investig")
		)
		if not es_turno_esencial:
			var hogar_nocturno := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
			if not POSICIONES.has(hogar_nocturno):
				hogar_nocturno = hogar_respaldo
			rutina = {
				"clave": "dormir_en_hogar",
				"ubicacion_clave": hogar_nocturno,
				"actividad_clave": "dormir"
			}
			npc.set_meta("evento_comunitario_actual", "")
			npc.remove_meta("evento_comunitario_datos")

	# Las reuniones nocturnas automáticas están desactivadas: al llegar la noche,
	# los habitantes libres deben regresar a sus hogares para dormir.

	var ubicacion_respaldo := str(npc.datos.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	var hogar := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
	if not POSICIONES.has(hogar):
		hogar = hogar_respaldo
	var esta_en_horario := not rutina.is_empty()
	if rutinas_variant is Array and (rutinas_variant as Array).is_empty() and nombre_npc not in ["abel", "liam"] and dia_semana != 4:
		var firma_aviso := "rutinas_vacias:" + nombre_npc
		if str(npc.get_meta("rutina_error_firma", "")) != firma_aviso:
			push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no recibió rutinas desde WorldData; ubicación de trabajo=" + ubicacion_respaldo + ". No se confundirá ese campo con su hogar.")
			npc.set_meta("rutina_error_firma", firma_aviso)
	var clave_rutina := str(rutina.get("clave", "regreso_hogar")).strip_edges()
	if clave_rutina != "reunion_nocturna_castillo":
		for clave_social_castillo in [
			"grupo_social_castillo_id", "grupo_social_castillo_nombres",
			"puesto_social_castillo", "reunion_castillo_fase",
			"reunion_castillo_firma_asistentes", "reunion_castillo_dia"
		]:
			npc.remove_meta(clave_social_castillo)
	var ubicacion := str(rutina.get("ubicacion_clave", hogar)).strip_edges().to_lower()
	var actividad := str(rutina.get("actividad_clave", "volver_a_casa" if not esta_en_horario else "descansar")).strip_edges()
	if actividad.is_empty():
		actividad = "descansar"
	# Cuando termina el horario y no hay una actividad especial, cada habitante
	# regresa a su hogar al comenzar la noche. Las reuniones, invitaciones y
	# turnos activos conservan prioridad porque ya producen una rutina propia.
	if not esta_en_horario and horario_nocturno:
		clave_rutina = "dormir_en_hogar"
		ubicacion = hogar
		actividad = "dormir"
	# Ivo sólo va a comprar pan si Elian tiene turno en la panadería en
	# este mismo tramo. Si no coincide, aprovecha ese rato en la plaza.
	if nombre_npc == "ivo" and ubicacion == "panaderia" and not _el_npc_tiene_rutina_en_ubicacion("elian", "panaderia", dia_semana, minutos):
		clave_rutina = "ivo_paseo_sin_panadero"
		ubicacion = "plaza"
		actividad = "pasear_y_saludar"
		rutina["actividad_clave"] = actividad
		rutina["variacion_posicion"] = Vector2(18.0, 132.0)

	# Conserva la actividad relevante para los diálogos de la reunión nocturna.
	var tiempo_resumen: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	_actualizar_resumen_diario_reunion(npc, tiempo_resumen, clave_rutina, actividad, ubicacion)

	if ubicacion.is_empty() or ubicacion == "null" or not POSICIONES.has(ubicacion):
		ubicacion = hogar

	var contexto_clima := _ajustar_rutina_por_clima(
		npc, clave_rutina, ubicacion, actividad, hogar, esta_en_horario
	)
	clave_rutina = str(contexto_clima.get("clave_rutina", clave_rutina))
	ubicacion = str(contexto_clima.get("ubicacion", ubicacion))
	actividad = str(contexto_clima.get("actividad", actividad))
	esta_en_horario = bool(contexto_clima.get("esta_en_horario", esta_en_horario))

	var firma_anterior := str(npc.get_meta("rutina_firma", ""))
	var firma_diagnostico := str(npc.get_meta("rutina_diagnostico", ""))
	var diagnostico_actual := "%s|%s|%s|%d" % [clave_rutina, ubicacion, actividad, dia_semana]
	if firma_diagnostico != diagnostico_actual:
		npc.set_meta("rutina_diagnostico", diagnostico_actual)
	var variacion_posicion: Vector2 = rutina.get("variacion_posicion", Vector2.ZERO)
	var firma_nueva := clave_rutina + "|" + ubicacion + "|" + actividad + "|" + str(variacion_posicion)
	if firma_anterior != firma_nueva:
		if not _esperar_desfase_cambio_rutina(npc, firma_nueva):
			return
		npc.remove_meta("rutina_destino_alcanzado")
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.remove_meta("rutina_paseo_exterior_siguiente")
		_limpiar_reintentos_ruta(npc)
	var edificio_variant: Variant = ENTRADAS_INTERIORES.get(ubicacion, {})
	var edificio: Dictionary = edificio_variant if edificio_variant is Dictionary else {}
	var edificio_id := str(edificio.get("id", ""))
	var esta_dentro: bool = npc.get_meta("rutina_en_edificio", false) == true
	var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))

	# Si cambió de destino mientras estaba dentro, sale desde la puerta antes
	# de comenzar la nueva ruta. El nodo sigue siendo la misma instancia.
	if esta_dentro and edificio_id != edificio_actual:
		_salir_de_edificio_para_cambiar_rutina(npc, edificio_actual)

	# Si la actividad cambia pero sigue en el mismo edificio, permanece dentro.
	# Durante la reunión nocturna, además rota entre pequeños grupos del salón.
	if esta_dentro and edificio_id == edificio_actual:
		_actualizar_rutina_interior(npc, edificio_actual, minutos, actividad)
		npc.set_meta("actividad_actual", actividad)
		_actualizar_animacion_actividad_interior(npc)
		if clave_rutina == "reunion_nocturna_castillo":
			_actualizar_movimiento_reunion_castillo(npc, minutos)
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
			npc.set_meta("rutina_en_transito", false)
			npc.remove_meta("viajando")
		else:
			npc.datos["actividad_actual"] = actividad
		npc.set_meta("rutina_firma", firma_nueva)
		npc.set_meta("rutina_actual", clave_rutina)
		npc.set_meta("rutina_ubicacion", ubicacion)
		npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
		npc.set_meta("rutina_edificio_objetivo", edificio_id)
		return

	if firma_anterior == firma_nueva:
		_actualizar_ruta_existente(
			npc, firma_nueva, ubicacion, edificio, edificio_id, esta_dentro
		)
		return
	var destino_local := _resolver_destino_rutina_local_actual(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	var destino_global := _zona.to_global(destino_local)
	if clave_rutina.begins_with("encuentro_trio_"):
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 7 + posmod(hash(npc.get_nombre_visual()), 5), 1440))
	if ubicacion == "plaza":
		npc.set_meta("rutina_ancla_ocio", destino_global)
	else:
		npc.remove_meta("rutina_ancla_ocio")
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no tiene CreatureMovement.")
		return

	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		var ruta := _crear_ruta(npc.global_position, destino_global)
		npc.set_meta("rutina_destino_global", destino_global)
		if ruta.is_empty():
			if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
				push_warning("NPCScheduleSystem: no se encontró una ruta transitable para " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará.")
				npc.set_meta("rutina_error_firma", firma_nueva)
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_firma", firma_nueva)
			_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
			npc.set_meta("rutina_en_transito", false)
			return
		npc.set_meta("rutina_error_firma", "")
		npc.set_meta("rutina_ruta_fallida", false)
		npc.remove_meta("rutina_ruta_reintento_ms")
		npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
		npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
		movimiento.establecer_ruta(ruta)
		npc.set_meta("rutina_en_transito", true)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)

	npc.set_meta("rutina_firma", firma_nueva)
	npc.set_meta("rutina_actual", clave_rutina)
	npc.set_meta("rutina_ubicacion", ubicacion)
	npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
	npc.set_meta("rutina_edificio_objetivo", edificio_id)
	npc.datos["actividad_actual"] = actividad
	# La observación se intenta después de resolver el desplazamiento y actualizar
	# la rutina; así sólo cuenta cuando el NPC ya llegó al punto del evento.
	if (
		not evento_comunitario.is_empty()
		and str(rutina.get("clave", "")) == str(evento_comunitario.get("clave", ""))
	):
		_registrar_observacion_evento_comunitario(npc, evento_comunitario)




## Ajusta actividades exteriores y refugios según el clima actual.
func _ajustar_rutina_por_clima(
	npc: Creature,
	clave_rutina: String,
	ubicacion: String,
	actividad: String,
	hogar: String,
	esta_en_horario: bool
) -> Dictionary:
	# Los NPC que ya están dentro o cuyo trabajo ocurre en un edificio continúan allí.
	var clima_lluvioso := _esta_lloviendo_en_posicion(npc.global_position)
	var esta_en_edificio: bool = npc.get_meta("rutina_en_edificio", false) == true
	if not clima_lluvioso:
		npc.remove_meta("refugio_lluvia_clave")
		npc.remove_meta("reaccion_climatica")
	elif esta_en_edificio and clave_rutina != "reunion_nocturna_castillo":
		# Si ya encontró techo, permanece allí mientras siga lloviendo,
		# aunque su horario habitual indique una actividad exterior.
		var edificio_actual_meta := str(npc.get_meta("rutina_edificio_id", ""))
		for clave_refugio_variant in ENTRADAS_INTERIORES:
			var entrada_refugio: Dictionary = ENTRADAS_INTERIORES[clave_refugio_variant]
			if str(entrada_refugio.get("id", "")) == edificio_actual_meta:
				ubicacion = str(clave_refugio_variant)
				actividad = "resguardarse_de_la_lluvia"
				clave_rutina = "refugio_lluvia"
				esta_en_horario = true
				npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
				break
	elif clave_rutina != "reunion_nocturna_castillo" and not ENTRADAS_INTERIORES.has(ubicacion):
		var refugio_guardado := str(npc.get_meta("refugio_lluvia_clave", "")).strip_edges()
		var refugio := refugio_guardado if ENTRADAS_INTERIORES.has(refugio_guardado) else _seleccionar_refugio_lluvia(npc, hogar)
		if not refugio.is_empty():
			npc.set_meta("refugio_lluvia_clave", refugio)
			npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
			ubicacion = refugio
			actividad = "resguardarse_de_la_lluvia"
			clave_rutina = "refugio_lluvia"
			esta_en_horario = true
	return {
		"clave_rutina": clave_rutina,
		"ubicacion": ubicacion,
		"actividad": actividad,
		"esta_en_horario": esta_en_horario
	}


func _actualizar_ruta_existente(
	npc: Creature,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String,
	esta_dentro: bool
) -> void:
	if esta_dentro:
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return

	if movimiento.rutina_terminada():
		_resolver_llegada_rutina(npc, movimiento, edificio_id)
	elif movimiento.rutina_en_ejecucion():
		_vigilar_progreso_ruta_npc(npc, movimiento, firma_nueva, ubicacion)
	else:
		_reintentar_ruta_existente(
			npc, movimiento, firma_nueva, ubicacion, edificio, edificio_id
		)


func _resolver_llegada_rutina(
	npc: Creature,
	movimiento: CreatureMovement,
	edificio_id: String
) -> void:
	var destino: Variant = npc.get_meta("rutina_destino_global", null)
	if ha_llegado_a_destino(npc.global_position, destino):
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	# En exteriores basta con alcanzar el umbral; no recalcular AStar para
	# perseguir un punto exacto que ya está dentro de la tolerancia.
	movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_destino_alcanzado", true)
	_limpiar_reintentos_ruta(npc)
	for clave in [
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados"
	]:
		npc.remove_meta(clave)


func _vigilar_progreso_ruta_npc(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String
) -> void:
	npc.set_meta("rutina_en_transito", true)
	var movimiento_bloqueado: bool = (
		npc.get_meta("conversacion_npc_bloqueada", false) == true
		or npc.get_meta("dialogo_rutina_pausada", false) == true
		or npc.get_meta("_conversacion_ambiental_activa", false) == true
		or npc.get_meta("cinematica_npc_activa", false) == true
	)
	var ahora_ms := Time.get_ticks_msec()
	if movimiento_bloqueado:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return

	var cediendo_paso: bool = npc.get_meta("rutina_cediendo_paso", false) == true
	var inicio_cesion_ms := int(npc.get_meta("rutina_cediendo_paso_desde_ms", ahora_ms))
	if cediendo_paso and ahora_ms - inicio_cesion_ms < 4500:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return
	if cediendo_paso:
		npc.remove_meta("rutina_cediendo_paso")
		npc.remove_meta("rutina_cediendo_paso_desde_ms")

	var ultima_posicion_variant: Variant = npc.get_meta(
		"rutina_ultima_posicion_vigilada", npc.global_position
	)
	var ultima_posicion: Vector2 = (
		ultima_posicion_variant
		if ultima_posicion_variant is Vector2
		else npc.global_position
	)
	var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", ahora_ms))
	if ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms
	):
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_programar_reintento_ruta(npc, ahora_ms, firma_nueva)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		if str(npc.get_meta("rutina_atasco_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: ruta bloqueada para "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se recalculará."
			)
			npc.set_meta("rutina_atasco_firma", firma_nueva)
	elif npc.global_position.distance_to(ultima_posicion) >= 8.0:
		_limpiar_reintentos_ruta(npc)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)

	# Mantener el cuerpo activo permite reanudar tras diálogos y transiciones.
	npc.set_process(true)
	npc.set_physics_process(true)


func _actualizar_marca_progreso_ruta(npc: Creature, ahora_ms: int) -> void:
	npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
	npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)


func _reintentar_ruta_existente(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String
) -> void:
	var ruta_fallida: bool = npc.get_meta("rutina_ruta_fallida", false) == true
	var reintentos_agotados: bool = npc.get_meta("rutina_ruta_reintentos_agotados", false) == true
	var reintento_en := int(npc.get_meta("rutina_ruta_reintento_ms", 0))
	if ruta_fallida and reintentos_agotados:
		_reconsiderar_destino_ocio_fallido(npc)
		return
	if ruta_fallida and Time.get_ticks_msec() < reintento_en:
		return

	var destino_guardado: Variant = npc.get_meta("rutina_destino_global", null)
	var destino_reintento: Vector2 = (
		edificio.get("pos", POSICIONES[ubicacion]) + Vector2(0.0, 28.0)
	)
	var destino_respaldo := _zona.to_global(destino_reintento)
	var destino_global := resolver_destino_reintento(destino_guardado, destino_respaldo)
	if npc.global_position.distance_to(destino_global) <= DISTANCIA_LLEGADA:
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
		if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: no se pudo reanudar la ruta de "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará."
			)
			npc.set_meta("rutina_error_firma", firma_nueva)
		return

	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_ruta_fallida", false)
	npc.remove_meta("rutina_ruta_reintento_ms")
	_actualizar_marca_progreso_ruta(npc, Time.get_ticks_msec())
	npc.set_meta("rutina_error_firma", "")


func _reconsiderar_destino_ocio_fallido(npc: Creature) -> void:
	var clave_rutina := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var es_ocio := clave_rutina.begins_with("ocio_") or clave_rutina.begins_with("dia_libre")
	var actividad := str(npc.get_meta("npc_mind_actividad", "")).strip_edges()
	var destino := str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var decision_key := str(npc.get_meta("npc_mind_decision_key", ""))
	if not es_ocio or actividad.is_empty() or destino.is_empty() or decision_key.is_empty():
		return

	var ya_registrado := (
		str(npc.get_meta("npc_mind_ocio_destino_fallido", "")) == destino
		and str(npc.get_meta("npc_mind_ocio_destino_fallido_key", "")) == decision_key
	)
	if ya_registrado:
		return
	npc.set_meta("npc_mind_ocio_destino_fallido", destino)
	npc.set_meta("npc_mind_ocio_destino_fallido_key", decision_key)
	npc.set_meta("npc_mind_reconsideracion_pendiente", true)


## Resuelve el punto local de llegada sin modificar la rutina ni al NPC.
## Las posiciones de puerta y plaza se mantienen estables entre actualizaciones.
static func _resolver_destino_rutina_local(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino_local: Vector2 = obtener_destino_local_ubicacion(ubicacion)
	var hogar_variant: Variant = npc.datos.get("posicion_hogar_local", null)
	if not esta_en_horario and hogar_variant is Vector2:
		destino_local = hogar_variant
	elif not str(edificio.get("id", "")).is_empty():
		# Mantener la misma coordenada que la validación de alcanzabilidad.
		destino_local = obtener_destino_local_ubicacion(ubicacion)

	if ubicacion != "plaza":
		return destino_local
	var posicion_absoluta_variant: Variant = rutina.get("posicion_absoluta_plaza", null)
	if posicion_absoluta_variant is Vector2:
		return posicion_absoluta_variant

	var nombre_plaza := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_plaza: Vector2
	if POSICIONES_PLAZA.has(nombre_plaza):
		posicion_plaza = POSICIONES_PLAZA[nombre_plaza]
	else:
		# Los NPC adicionales se distribuyen alrededor del perímetro.
		var indice_perimetro := posmod(hash(nombre_plaza), 12)
		var angulo_perimetro := TAU * float(indice_perimetro) / 12.0
		posicion_plaza = Vector2(cos(angulo_perimetro) * 118.0, sin(angulo_perimetro) * 118.0)
	return destino_local + posicion_plaza + variacion_posicion


## Variante de runtime: la escena de Torres es la fuente de verdad de las puertas.
func _resolver_destino_rutina_local_actual(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino := _resolver_destino_rutina_local(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	if ubicacion == "plaza" or not is_instance_valid(_zona):
		return destino
	if _zona.has_method("obtener_destino_rutina_local"):
		var destino_escena: Variant = _zona.call("obtener_destino_rutina_local", ubicacion)
		if destino_escena is Vector2 and destino_escena != Vector2.ZERO:
			return destino_escena
	return destino


## Las comidas sólo usan sillas/asientos que formen parte de un comedor real.
## Se calcula al elegir puesto (no por frame) y se reutiliza el mobiliario existente.
static func _es_actividad_comida(actividad: String) -> bool:
	return NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(actividad)


static func _obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_asientos_junto_a_mesa(contenedor)


static func _obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_muebles_por_tokens(contenedor, tokens)


## Devuelve al exterior un NPC cuando su siguiente rutina apunta a otro edificio.
## Conserva el estado de interior activo: si el jugador sigue dentro, el NPC permanece oculto.
func _salir_de_edificio_para_cambiar_rutina(npc: Creature, edificio_actual: String) -> void:
	_detener_animacion_actividad_interior(npc)
	# La salida por cambio de horario invalida cualquier actividad, reserva o
	# ruta interior, aunque el indicador principal se haya perdido antes.
	_detener_paseo_interior(npc, true)
	for clave_ruta in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms"
	]:
		npc.remove_meta(clave_ruta)
	if is_instance_valid(_zona) and _zona.has_method("sacar_npc_del_interior"):
		_zona.call("sacar_npc_del_interior", npc)
	if (
		is_instance_valid(_zona)
		and not (_zona.get("_interior_activo") == true)
		and _zona.has_method("restaurar_colision_npc")
	):
		_zona.call("restaurar_colision_npc", npc)
	# ReinoTorres ya devuelve al NPC a la posición exacta de su puerta.
	# No recalcularla aquí: el catálogo de puertas del mundo es la fuente única.
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_edificio_id", "")
	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))


## Conserva la última actividad significativa para los recuerdos de la reunión.
func _actualizar_resumen_diario_reunion(
	npc: Creature,
	tiempo: Dictionary,
	clave_rutina: String,
	actividad: String,
	ubicacion: String
) -> void:
	var dia_resumen := "%s:%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	if str(npc.get_meta("resumen_dia_reunion_clave", "")) != dia_resumen:
		npc.set_meta("resumen_dia_reunion_clave", dia_resumen)
		npc.set_meta("resumen_dia_reunion_actividad", "")
		npc.set_meta("resumen_dia_reunion_rutina", "")
		npc.set_meta("resumen_dia_reunion_ubicacion", "")
	if clave_rutina != "reunion_nocturna_castillo":
		var actividad_resumen := actividad.strip_edges().to_lower()
		var es_descanso := (
			actividad_resumen.is_empty()
			or actividad_resumen.contains("descans")
			or actividad_resumen.contains("dorm")
			or actividad_resumen.contains("volver")
		)
		if not es_descanso:
			npc.set_meta("resumen_dia_reunion_actividad", actividad)
			npc.set_meta("resumen_dia_reunion_rutina", clave_rutina)
			npc.set_meta("resumen_dia_reunion_ubicacion", ubicacion)
	elif str(npc.get_meta("resumen_dia_reunion_actividad", "")).strip_edges().is_empty():
		npc.set_meta("resumen_dia_reunion_actividad", str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))))
		npc.set_meta("resumen_dia_reunion_rutina", str(npc.get_meta("rutina_actual", "")))
		npc.set_meta("resumen_dia_reunion_ubicacion", str(npc.get_meta("rutina_ubicacion", "")))


## Delega la distribución de asistentes en el servicio social del castillo.
func _actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	_servicio_reunion_castillo().call("actualizar_movimiento_reunion_castillo", npc, minutos)


func _formar_grupos_sociales_castillo(habitantes: Array[Creature]) -> Array:
	var grupos_variant: Variant = _servicio_reunion_castillo().call("formar_grupos_sociales", habitantes)
	return grupos_variant as Array if grupos_variant is Array else []


func _puntuacion_vinculo_castillo(a: Creature, b: Creature) -> float:
	return float(_servicio_reunion_castillo().call("puntuacion_vinculo", a, b))


func _esta_lloviendo_en_posicion(posicion: Vector2) -> bool:
	if not is_instance_valid(_world_atmosphere):
		return false
	var sistema := _world_atmosphere.get_node_or_null("ClimateSystem")
	if sistema == null or not sistema.has_method("obtener_estado_para_posicion"):
		return false
	var estado_variant: Variant = sistema.call("obtener_estado_para_posicion", posicion, "")
	if not estado_variant is Dictionary:
		return false
	var clima_variant: Variant = (estado_variant as Dictionary).get("clima", {})
	if not clima_variant is Dictionary:
		return false
	var clima := clima_variant as Dictionary
	var tipo := str(clima.get("tipo", "despejado"))
	return tipo in ["lluvia", "tormenta"] and float(clima.get("precipitacion", 0.0)) >= 0.18


func _seleccionar_refugio_lluvia(npc: Creature, hogar: String) -> String:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return ""
	var mejor_clave := ""
	var mejor_puntuacion := INF
	for clave_variant in ENTRADAS_INTERIORES.keys():
		var clave := str(clave_variant)
		var entrada_variant: Variant = ENTRADAS_INTERIORES.get(clave, {})
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var posicion_local: Vector2 = entrada.get("pos", Vector2.ZERO)
		var distancia := npc.global_position.distance_to(_zona.to_global(posicion_local + Vector2(0.0, 28.0)))
		# Su propia casa tiene preferencia moderada, sin obligarlo a cruzar
		# todo el pueblo cuando hay un refugio cercano.
		var puntuacion := distancia * (0.78 if clave == hogar else 1.0)
		if puntuacion < mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor_clave = clave
	return mejor_clave


func _registrar_compra_habitante(npc: Creature, edificio_id: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_compra_habitante(npc, edificio_id)
func _registrar_nomina_diaria_npc(npc: Creature) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_nomina_diaria_npc(npc)
func _registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_consumo_pan_habitante(npc, edificio_id, actividad)
func _el_npc_tiene_rutina_en_ubicacion(nombre_buscado: String, ubicacion_buscada: String, _dia_semana: int, _minutos: int) -> bool:
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato.get_nombre_visual().strip_edges().to_lower() != nombre_buscado:
			continue
		# Para sincronizar una compra compartida exigimos presencia física,
		# no basta con que el horario diga que el NPC va camino al local.
		return (candidato.get_meta("rutina_en_edificio", false) == true) and str(candidato.get_meta("rutina_edificio_id", "")) == ubicacion_buscada
	return false


func _buscar_npc_por_nombre(nombre_buscado: String) -> Creature:
	for candidato_variant in _obtener_npcs_torres():
		if candidato_variant is Creature and npc_en_arbol_y_no_eliminado(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.is_alive and candidato.get_nombre_visual().strip_edges().to_lower() == nombre_buscado:
				return candidato
	return null


## Cuando Ivo y Elian coinciden realmente dentro de la panadería, se anima
## una interacción ambiental discreta. No se crea ninguna copia ni se fuerza
## a ninguno a cambiar su horario.
## Reunión ocasional de Mara, Ivo y Nima. Sólo ocurre cuando la historia y
## los tres vínculos individuales ya justifican que compartan tiempo.
func _obtener_rutina_encuentro_trio(
	npc_actual: Creature,
	dia_semana: int,
	minutos: int,
	rutina_actual: Dictionary,
	evento_comunitario: Dictionary
) -> Dictionary:
	if minutos < 1020 or minutos >= 1140 or not is_instance_valid(_relationship_system):
		return {}
	if not evento_comunitario.is_empty():
		return {}
	var nombres: Array[String] = ["mara", "ivo", "nima"]
	if npc_actual.get_nombre_visual().strip_edges().to_lower() not in nombres:
		return {}
	var progreso: Dictionary = {}
	if GameState.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_variant is Dictionary:
			progreso = progreso_variant
	# Resuelve los tres participantes en un solo recorrido del grupo.
	# Se conserva el primer NPC válido encontrado para cada nombre, igual que
	# _buscar_npc_por_nombre(), y después se valida su estado de vida.
	var participantes: Dictionary = {}
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato in nombres and not participantes.has(nombre_candidato):
			participantes[nombre_candidato] = candidato
	for nombre in nombres:
		var participante: Creature = participantes.get(nombre) as Creature
		if not is_instance_valid(participante) or not participante.is_alive:
			return {}
	var pares: Array[Array] = [["mara", "ivo"], ["mara", "nima"], ["ivo", "nima"]]
	var relaciones: Array[Dictionary] = []
	for par in pares:
		var a := participantes[str(par[0])] as Creature
		var b := participantes[str(par[1])] as Creature
		relaciones.append(_relationship_system.obtener_relacion_entre_npc(
			a.get_personaje_game_id(), b.get_personaje_game_id()
		))
	if not NPC_SCHEDULE_RULES.cumple_requisitos_encuentro_trio(progreso, relaciones):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	var anio := int(tiempo.get("anio", 0))
	var semana := int((int(tiempo.get("dia", 1)) - 1) / 5)
	# Busca primero los días en que los tres tienen tiempo libre real. Luego
	# elige uno de forma estable para esa semana, sin interrumpir sus oficios.
	var dias_disponibles: Array[int] = []
	for dia_candidato in range(5):
		# El quinto día ya tiene mercado y comida comunitaria en esta franja;
		# no se debe elegir como fecha para una reunión privada del trío.
		if dia_candidato == 4:
			continue
		var todos_libres := true
		for nombre in nombres:
			var participante := participantes[nombre] as Creature
			var base: Dictionary
			var lista: Variant = participante.datos.get("rutinas", [])
			base = _seleccionar_rutina(lista, dia_candidato, minutos, participante.get_nombre_visual())
			if not _puede_participar_en_evento(base):
				todos_libres = false
				break
		if todos_libres:
			dias_disponibles.append(dia_candidato)
	if dias_disponibles.is_empty():
		return {}
	var indice_dia := posmod(hash("mara_ivo_nima|" + str(anio) + "|" + str(semana)), dias_disponibles.size())
	var dia_elegido := dias_disponibles[indice_dia]
	if dia_semana != dia_elegido or not _puede_participar_en_evento(rutina_actual):
		return {}
	# Comprueba las invitaciones de los tres sin aplicar efectos secundarios.
	# La evaluación de disponibilidad no debe caducar ni guardar invitaciones.
	for nombre in nombres:
		var participante := participantes[nombre] as Creature
		var resultado_invitacion := _evaluar_invitacion_personaje(
			participante.get_personaje_game_id().strip_edges(),
			anio,
			int(tiempo.get("dia", 1)),
			minutos
		)
		var evaluacion_invitacion: Dictionary = resultado_invitacion.get("evaluacion", {})
		if (evaluacion_invitacion.get("activa", false) == true):
			return {}
	var posiciones: Dictionary = {
		"mara": Vector2(-42.0, 18.0),
		"ivo": Vector2(42.0, 18.0),
		"nima": Vector2(0.0, -32.0)
	}
	var posicion: Vector2 = posiciones[npc_actual.get_nombre_visual().strip_edges().to_lower()]
	return {
		"clave": "encuentro_trio_mara_ivo_nima",
		"ubicacion_clave": "plaza",
		"actividad_clave": "reunirse_con_amigos",
		"posicion_absoluta_plaza": posicion,
		"activo": true
	}


## Escalona los cambios de horario para que los habitantes no salgan todos a la vez.
func _esperar_desfase_cambio_rutina(npc: Creature, firma: String) -> bool:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var dias_por_anio := maxi(1, int(_world_atmosphere.dias_por_anio)) if is_instance_valid(_world_atmosphere) else 365
	var dia_global := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var minuto_global := dia_global * 1440 + int(tiempo.get("hora_del_dia", 0.0) * 60.0)
	var firma_pendiente := str(npc.get_meta("rutina_cambio_pendiente", ""))
	if firma_pendiente != firma:
		npc.set_meta("rutina_cambio_pendiente", firma)
		npc.set_meta("rutina_cambio_inicio", minuto_global)
	var id := npc.get_personaje_game_id().strip_edges()
	if id.is_empty():
		id = npc.get_nombre_visual().strip_edges().to_lower()
	var espera := posmod(hash(id + "|" + firma), 9)
	var inicio := int(npc.get_meta("rutina_cambio_inicio", minuto_global))
	if minuto_global - inicio < espera:
		return false
	npc.remove_meta("rutina_cambio_pendiente")
	npc.remove_meta("rutina_cambio_inicio")
	return true


## Compatibilidad: la regla pura vive en NPCScheduleRules.
## Se conserva este punto de entrada para consumidores existentes.
static func obtener_preferencias_mueble_actividad(actividad: String) -> Array[String]:
	return NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)


## Detiene un paseo interior y limpia sólo el estado que deja de ser válido.
## Al cambiar de edificio también descarta el siguiente horario del paseo.
## Una reubicación al reconstruir un interior invalida las rutas y los puestos
## calculados en la geometría anterior. La agenda elegirá un puesto nuevo.
static func normalizar_npc_tras_reubicacion_interior(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween") if npc.has_meta("animacion_actividad_interior_tween") else null
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion") if npc.has_meta("animacion_actividad_interior_posicion") else null
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala") if npc.has_meta("animacion_actividad_interior_escala") else null
		var rotacion: Variant = npc.get_meta("animacion_actividad_interior_rotacion") if npc.has_meta("animacion_actividad_interior_rotacion") else null
		if posicion is Vector2:
			sprite.position = posicion
		if escala is Vector2:
			sprite.scale = escala
		if rotacion is float or rotacion is int:
			sprite.rotation = float(rotacion)
	for clave in [
		"rutina_paseo_interior_activo",
		"rutina_paseo_interior_actividad",
		"rutina_paseo_interior_siguiente",
		"rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_inicio_minuto",
		"rutina_puesto_interior_duracion_minutos",
		"rutina_puesto_interior_mueble_posicion",
		"rutina_puesto_interior_ultima_posicion",
		"rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_destino_global",
		"rutina_en_transito",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_reintentos_agotados",
		"rutina_ruta_fallida",
		"animacion_actividad_interior_activa",
		"animacion_actividad_interior_clave",
		"animacion_actividad_interior_posicion",
		"animacion_actividad_interior_rotacion",
		"animacion_actividad_interior_escala",
		"animacion_actividad_interior_tween"
	]:
		npc.remove_meta(clave)
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")


func _detener_paseo_interior(npc: Creature, limpiar_siguiente: bool = false) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.remove_meta("rutina_paseo_interior_activo")
	npc.remove_meta("rutina_paseo_interior_actividad")
	npc.remove_meta("rutina_puesto_interior_reservado")
	npc.remove_meta("rutina_puesto_interior_en_uso")
	npc.remove_meta("rutina_puesto_interior_inicio_minuto")
	npc.remove_meta("rutina_puesto_interior_duracion_minutos")
	npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.remove_meta("rutina_puesto_interior_ultima_posicion")
	npc.remove_meta("rutina_puesto_interior_ultimo_progreso_ms")
	if limpiar_siguiente:
		npc.remove_meta("rutina_paseo_interior_siguiente")
	npc.set_meta("rutina_en_transito", false)


## Pequeños recorridos dentro del edificio: los NPC no quedan congelados
## durante toda una franja horaria. Se activan sólo al abrir ese interior.
func _servicio_objetivos_sociales() -> RefCounted:
	if not is_instance_valid(_social_objective_service):
		_social_objective_service = NPC_SOCIAL_OBJECTIVE_SERVICE_SCRIPT.new()
		_social_objective_service.call(
			"configurar",
			_relationship_system,
			{
				"obtener_mind": Callable(self, "_obtener_mind_objetivos_sociales"),
				"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
				"fecha_actual": Callable(self, "_clave_fecha_actual"),
				"crear_ruta": Callable(self, "_crear_ruta"),
				"programar_reintento": Callable(self, "_programar_reintento_objetivo_social"),
				"limpiar_reintento": Callable(self, "_limpiar_reintento_objetivo_social"),
				"npc_en_arbol": Callable(self, "_npc_en_arbol_objetivos_sociales"),
				"actividad_social_bloqueada": Callable(self, "_actividad_social_bloqueada_objetivos_sociales"),
				"rutina_permite": Callable(self, "_rutina_permite_objetivos_sociales"),
				"ruta_sin_progreso": Callable(self, "_ruta_sin_progreso_objetivos_sociales"),
				"obtener_sistema_conversaciones": Callable(self, "_obtener_sistema_conversaciones_objetivos_sociales")
			}
		)
	return _social_objective_service


func _obtener_mind_objetivos_sociales() -> Node:
	return get_node_or_null("/root/NPCMind")


func _npc_en_arbol_objetivos_sociales(npc: Creature) -> bool:
	return npc_en_arbol_y_no_eliminado(npc)


func _actividad_social_bloqueada_objetivos_sociales(npc: Creature) -> bool:
	return actividad_social_bloqueada(npc)


func _rutina_permite_objetivos_sociales(rutina_actual: String) -> bool:
	return rutina_permite_objetivo_social(rutina_actual)


func _ruta_sin_progreso_objetivos_sociales(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int
) -> bool:
	return ruta_sin_progreso(posicion_actual, ultima_posicion, ahora_ms, ultimo_progreso_ms)


func _obtener_sistema_conversaciones_objetivos_sociales() -> Node:
	return _npc_conversation_system


func _servicio_actividad_interior() -> RefCounted:
	if not is_instance_valid(_interior_activity_service):
		_interior_activity_service = NPC_SCHEDULE_INTERIOR_ACTIVITY_SERVICE_SCRIPT.new()
		_interior_activity_service.call(
			"configurar",
			Callable(self, "_detener_animacion_actividad_interior"),
			Callable(self, "_detener_paseo_interior"),
			Callable(self, "_registrar_produccion_actividad_interior"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_crear_ruta"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_zona_actividad_interior")
		)
	return _interior_activity_service


func _obtener_zona_actividad_interior() -> Node2D:
	return _zona


func _actualizar_rutina_interior(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	_servicio_actividad_interior().call("actualizar", npc, edificio_id, minutos, actividad)
static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.resolver_actividad_animacion_interior(
		actividad_actual, actividad_reservada, puesto_en_uso
	)
static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
		actividad_guardada, actividad_programada
	)
func _registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_produccion_actividad_interior(npc, edificio_id, actividad, minutos)
func _sincronizar_stock_pan_saira() -> void:
	if is_instance_valid(_economy_service):
		_economy_service.sincronizar_stock_pan_saira()
func _registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_importacion_diaria_harina_saira(npcs)
func _actualizar_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_actividad_interior", npc)
static func _actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.actividad_usa_puesto_de_trabajo(actividad)
static func _buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.buscar_mueble_reservado(npc, muebles)
func _detener_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_actividad_interior", npc)
func _actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_ocio_exterior", npc)
func _actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_mirada_ocio_exterior", npc)
func _limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	_presentador_animacion().call("limpiar_mirada_ocio_exterior", npc, restaurar_direccion)
func _detener_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_ocio_exterior", npc)
func _separar_npcs_superpuestos() -> void:
	return


func _npc_puede_ajustar_separacion(npc: Creature) -> bool:
	if (
		not is_instance_valid(npc)
		or not npc.is_alive
		or not npc.visible
		or (npc.get_meta("rutina_en_edificio", false) == true)
		or npc.velocity.length() > 5.0
	):
		return false
	for clave in [
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"conversacion_npc_bloqueada",
		"_conversacion_ambiental_activa",
		"cinematica_npc_activa"
	]:
		if (npc.get_meta(clave, false) == true):
			return false
	return true


## Pequeños paseos alrededor del punto asignado. Mantienen al NPC en su
## zona de actividad y usan rutas reales, con pausas individuales y sin sincronía.
func _servicio_paseo_ambiental_exterior() -> RefCounted:
	if not is_instance_valid(_outdoor_leisure_service):
		_outdoor_leisure_service = NPC_SCHEDULE_OUTDOOR_LEISURE_SERVICE_SCRIPT.new()
		_outdoor_leisure_service.call(
			"configurar",
			Callable(self, "_detener_animacion_ocio_exterior"),
			Callable(self, "_limpiar_mirada_ocio_exterior"),
			Callable(self, "_obtener_tiempo_paseo_ambiental"),
			Callable(self, "_actualizar_animacion_ocio_exterior"),
			Callable(self, "_actualizar_mirada_ocio_exterior"),
			Callable(self, "_obtener_jugador_paseo_ambiental"),
			Callable(self, "_obtener_zona_paseo_ambiental"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_crear_ruta")
		)
	return _outdoor_leisure_service


func _obtener_tiempo_paseo_ambiental() -> Dictionary:
	return _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}


func _obtener_jugador_paseo_ambiental() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _obtener_zona_paseo_ambiental() -> Node2D:
	return _zona


func _actualizar_paseo_ambiental_exterior(npc: Creature, minutos: int) -> void:
	_servicio_paseo_ambiental_exterior().call("actualizar", npc, minutos)
static func debe_animar_interaccion_panaderia(
	interior_activo: bool,
	edificio_actual: String,
	ivo_en_panaderia: bool,
	elian_en_panaderia: bool,
	ambos_visibles: bool
) -> bool:
	return (
		interior_activo
		and edificio_actual.strip_edges().to_lower() == "panaderia"
		and ivo_en_panaderia
		and elian_en_panaderia
		and ambos_visibles
	)


func _actualizar_interaccion_panaderia() -> void:
	# Ambos personajes se necesitan juntos; resolverlos en un solo recorrido.
	var ivo: Creature
	var elian: Creature
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato == "ivo" and not is_instance_valid(ivo):
			ivo = candidato
		elif nombre_candidato == "elian" and not is_instance_valid(elian):
			elian = candidato
		if is_instance_valid(ivo) and is_instance_valid(elian):
			break
	var interior_activo: bool = is_instance_valid(_zona) and _zona.get("_interior_activo") == true
	var edificio_actual := str(_zona.get("_entrada_interior_id")) if is_instance_valid(_zona) else ""
	var ivo_en_panaderia: bool = (
		is_instance_valid(ivo)
		and ivo.get_meta("rutina_en_edificio", false) == true
		and str(ivo.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(ivo.get_parent().name) == "Habitacion_panaderia"
	)
	var elian_en_panaderia: bool = (
		is_instance_valid(elian)
		and elian.get_meta("rutina_en_edificio", false) == true
		and str(elian.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(elian.get_parent().name) == "Habitacion_panaderia"
	)
	var ambos_visibles := (
		is_instance_valid(ivo) and ivo.is_visible_in_tree()
		and is_instance_valid(elian) and elian.is_visible_in_tree()
	)
	var coinciden: bool = (
		debe_animar_interaccion_panaderia(
			interior_activo, edificio_actual,
			ivo_en_panaderia, elian_en_panaderia, ambos_visibles
		)
		and not (ivo.get_meta("cinematica_npc_activa", false) == true)
		and not (elian.get_meta("cinematica_npc_activa", false) == true)
		and not (ivo.get_meta("_conversacion_ambiental_activa", false) == true)
		and not (elian.get_meta("_conversacion_ambiental_activa", false) == true)
	)
	if coinciden:
		_iniciar_animacion_compartida_panaderia(ivo, "cliente")
		_iniciar_animacion_compartida_panaderia(elian, "panadero")
	else:
		_detener_animacion_compartida_panaderia(ivo)
		_detener_animacion_compartida_panaderia(elian)


func _iniciar_animacion_compartida_panaderia(npc: Creature, rol: String) -> void:
	if not is_instance_valid(npc) or (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_panaderia_activa", true)
	npc.set_meta("animacion_panaderia_rol", rol)
	npc.set_meta("animacion_panaderia_posicion", sprite.position)
	npc.set_meta("animacion_panaderia_rotacion", sprite.rotation)
	var tween := create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if rol == "cliente":
		# El cliente se inclina hacia el mostrador, espera y asiente como al recibir el pedido.
		tween.tween_property(sprite, "position:x", sprite.position.x - 2.0, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.4, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.28)
		tween.tween_property(sprite, "position:x", sprite.position.x, 0.35)
		tween.tween_interval(0.7)
	else:
		# El panadero responde con una inclinación y vuelve a su postura de trabajo.
		tween.tween_property(sprite, "rotation", 0.045, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.3)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.3)
		tween.tween_property(sprite, "rotation", -0.025, 0.35)
		tween.tween_property(sprite, "rotation", 0.0, 0.3)
		tween.tween_interval(0.65)
	npc.set_meta("animacion_panaderia_tween", tween)


func _detener_animacion_compartida_panaderia(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_panaderia_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_panaderia_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_panaderia_rotacion", sprite.rotation))
	for clave in ["animacion_panaderia_activa", "animacion_panaderia_rol", "animacion_panaderia_posicion", "animacion_panaderia_rotacion", "animacion_panaderia_tween"]:
		npc.remove_meta(clave)


func _marcar_npc_dentro_edificio(npc: Creature, edificio_id: String) -> void:
	_registrar_compra_habitante(npc, edificio_id)
	# La llegada al umbral representa que el NPC entró. Se mantiene la misma
	# instancia y se oculta del exterior hasta que se abra ese interior.
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if is_instance_valid(_zona) and _zona.has_method("desactivar_colision_npc_exterior"):
		_zona.call("desactivar_colision_npc_exterior", npc)
	# La ruta exterior terminó: no arrastrar watchdog, reintentos ni reservas
	# de puerta al interior. Se conserva la firma/actividad del horario actual.
	for clave in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms",
	]:
		npc.remove_meta(clave)
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_edificio_id", edificio_id)
	npc.visible = false
	npc.remove_from_group("interactable")
	# Si el jugador permanece dentro del mismo edificio, materializar al NPC
	# en esta habitación al alcanzar el umbral. Sin esta sincronización queda
	# oculto en el exterior hasta que el jugador vuelva a entrar.
	if (
		is_instance_valid(_zona)
		and _zona.get("_interior_activo") == true
		and str(_zona.get("_entrada_interior_id")) == edificio_id
		and _zona.has_method("sincronizar_npcs_del_interior")
	):
		_zona.call("sincronizar_npcs_del_interior")


## Añade variedad ambiental sin sustituir horarios ni destinos de trabajo.
## La elección depende del día del mundo y del tramo horario, por lo que no
## cambia en cada actualización del sistema.
## Descarta opciones mal formadas o con destinos que no existen.
## Una ubicación desconocida nunca debe convertirse silenciosamente en la plaza.
static func filtrar_opciones_ocio_validas(opciones: Array) -> Array:
	var normalizadas := NPC_SCHEDULE_RULES.normalizar_opciones_ocio(opciones)
	var validas: Array = []
	for opcion_variant in normalizadas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		if not tiene_ubicacion(ubicacion):
			continue
		validas.append(opcion)
	return validas


## Descarta ocio que no cabe en el tiempo libre restante. La duración se
## resuelve con la misma tabla que usan las tareas interiores, evitando que
## el NPC empiece un bloque largo justo antes de su siguiente obligación.
func _filtrar_opciones_por_tiempo_disponible(
	npc: Creature,
	opciones: Array,
	minutos_disponibles: int
) -> Array:
	var compatibles: Array = []
	for opcion_variant in opciones:
		if not opcion_variant is Dictionary:
			continue
		var opcion: Dictionary = opcion_variant
		var actividad := str(opcion.get("id", "")).strip_edges().to_lower()
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
		var duracion := int(opcion.get(
			"duracion_minutos",
			obtener_duracion_actividad_interior(actividad, es_ubicacion_hogar(ubicacion))
		))
		var minutos_viaje := maxi(int(opcion.get("minutos_viaje_estimados", 0)), 0)
		var tiempo_para_actividad := minutos_disponibles - minutos_viaje
		if NPC_SCHEDULE_RULES.actividad_cabe_en_intervalo(duracion, tiempo_para_actividad):
			compatibles.append(opcion)
	return compatibles


## Además de validar el catálogo, comprueba que el destino sea alcanzable
## desde la posición actual cuando la malla de navegación ya está preparada.
func _filtrar_opciones_ocio_alcanzables(npc: Creature, opciones: Array) -> Array:
	var validas := filtrar_opciones_ocio_validas(opciones)
	if not is_instance_valid(_zona):
		return validas
	var navegacion_lista := _navegacion_lista()
	var alcanzables: Array = []
	for opcion_variant in validas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		# La prueba de alcance debe usar el mismo umbral que la rutina real.
		# Comprobar el centro del edificio podía rechazar una puerta accesible
		# o aceptar un punto interior bloqueado por la fachada.
		var destino_local := obtener_destino_local_ubicacion(ubicacion)
		var destino_global := _zona.to_global(destino_local)
		var distancia_ruta := npc.global_position.distance_to(destino_global)
		var minutos_viaje := 0
		if distancia_ruta > DISTANCIA_LLEGADA:
			if navegacion_lista:
				var ruta := _crear_ruta(npc.global_position, destino_global)
				if ruta.is_empty():
					continue
				distancia_ruta = _medir_distancia_ruta(npc.global_position, ruta)
			minutos_viaje = _estimar_minutos_viaje_ocio(npc, distancia_ruta)
			if minutos_viaje < 0:
				continue
		var opcion_con_viaje: Dictionary = opcion.duplicate(true)
		opcion_con_viaje["minutos_viaje_estimados"] = minutos_viaje
		alcanzables.append(opcion_con_viaje)
	return alcanzables


## Suma los segmentos de la ruta una sola vez al tomar la decisión autónoma.
func _medir_distancia_ruta(origen: Vector2, ruta: PackedVector2Array) -> float:
	var distancia := 0.0
	var anterior := origen
	for punto in ruta:
		distancia += anterior.distance_to(punto)
		anterior = punto
	return distancia


## Usa la velocidad efectiva del NPC y la escala real del reloj mundial.
func _estimar_minutos_viaje_ocio(npc: Creature, distancia: float) -> int:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return -1
	var minutos_por_dia := 12.0
	var multiplicador := 1
	if is_instance_valid(_world_atmosphere):
		minutos_por_dia = _world_atmosphere.minutos_por_dia
		multiplicador = _world_atmosphere.obtener_multiplicador_tiempo()
	return NPC_SCHEDULE_RULES.estimar_minutos_viaje(
		distancia,
		movimiento.move_speed,
		minutos_por_dia,
		multiplicador
	)


func _aplicar_variacion_tiempo_libre(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var resultado_variant: Variant = _servicio_decision_tiempo_libre().call(
		"aplicar", npc, rutina_base, dia_semana, minutos
	)
	return resultado_variant if resultado_variant is Dictionary else rutina_base

func _obtener_minutos_hasta_siguiente_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> int:
	return NPC_SCHEDULE_RULES.obtener_minutos_hasta_siguiente_rutina(
		rutinas_variant,
		dia_semana,
		minutos
	)


func _obtener_opciones_ocio_npc(nombre: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_opciones_ocio_npc(nombre)


## Detección física usando los mismos marcadores editables que la navegación.
func _detectar_ubicacion_cercana_actual(posicion_local: Vector2, edificio_actual: String = "", radio_exterior: float = 96.0) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		return detectar_ubicacion_cercana(posicion_local, edificio_id, radio_exterior)
	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var puerta: Vector2 = obtener_destino_local_ubicacion(clave)
		if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
			var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", clave)
			if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
				puerta = puerta_escena
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {"clave": mejor_clave, "tipo": "exterior_edificio", "distancia": mejor_distancia, "confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)}
	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {"clave": "plaza", "tipo": "espacio_publico", "distancia": distancia_plaza, "confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)}
	return {}


func _estabilizar_deteccion_ubicacion_actual(posicion_local: Vector2, deteccion_actual: Dictionary, ubicacion_previa: String, margen: float = 18.0) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual or not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual
	var puerta: Vector2 = obtener_destino_local_ubicacion(anterior)
	if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
		var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", anterior)
		if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
			puerta = puerta_escena
	var distancia_anterior := posicion_local.distance_to(puerta)
	const LIMITE := 96.0
	if distancia_anterior > LIMITE or distancia_anterior > float(deteccion_actual.get("distancia", INF)) + maxf(margen, 0.0):
		return deteccion_actual
	return {"clave": anterior, "tipo": "exterior_edificio", "distancia": distancia_anterior, "confianza": clampf(1.0 - distancia_anterior / LIMITE, 0.0, 1.0)}


## Mantiene una ubicación observada independiente de la rutina asignada.
## Una estancia sólo empieza a contar cuando la posición confirma la llegada.
func _actualizar_deteccion_ubicacion(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return
	var edificio_id := ""
	if npc.get_meta("rutina_en_edificio", false) == true:
		edificio_id = str(npc.get_meta("rutina_edificio_id", ""))
	var posicion_local := _zona.to_local(npc.global_position)
	var deteccion := _detectar_ubicacion_cercana_actual(posicion_local, edificio_id)
	if edificio_id.is_empty():
		deteccion = _estabilizar_deteccion_ubicacion_actual(
			posicion_local,
			deteccion,
			str(npc.get_meta("ubicacion_real_clave", ""))
		)
	var clave := str(deteccion.get("clave", ""))
	if clave.is_empty():
		# No conservar como ubicación actual un lugar que el NPC ya abandonó.
		# La última ubicación válida queda disponible para contexto/historial,
		# pero la lectura física actual debe quedar explícitamente desconocida.
		var ultima_clave := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges()
		if not ultima_clave.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", ultima_clave)
		npc.set_meta("ubicacion_real_clave", "")
		npc.set_meta("ubicacion_real_tipo", "desconocida")
		npc.set_meta("ubicacion_real_confianza", 0.0)
		npc.set_meta("ubicacion_real_duracion_segundos", 0.0)
		npc.remove_meta("ubicacion_real_desde_ms")
		npc.remove_meta("ubicacion_real_experiencia_registrada")
		return
	var anterior := str(npc.get_meta("ubicacion_real_clave", ""))
	if anterior != clave:
		if not anterior.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", anterior)
		npc.set_meta("ubicacion_real_clave", clave)
		npc.set_meta("ubicacion_real_desde_ms", Time.get_ticks_msec())
		npc.remove_meta("ubicacion_real_experiencia_registrada")
	npc.set_meta("ubicacion_real_tipo", str(deteccion.get("tipo", "")))
	npc.set_meta("ubicacion_real_confianza", float(deteccion.get("confianza", 0.0)))
	var desde_ms := int(npc.get_meta("ubicacion_real_desde_ms", Time.get_ticks_msec()))
	npc.set_meta(
		"ubicacion_real_duracion_segundos",
		maxf(0.0, float(Time.get_ticks_msec() - desde_ms) / 1000.0)
	)


static func calcular_minuto_absoluto_mundo(
	anio: int,
	dia: int,
	minuto: int,
	dias_por_anio: int,
	minutos_por_dia: int = 1440
) -> int:
	if dias_por_anio <= 0 or minutos_por_dia <= 0 or dia < 1 or dia > dias_por_anio:
		return -1
	var dia_absoluto := anio * dias_por_anio + dia - 1
	return dia_absoluto * minutos_por_dia + clampi(minuto, 0, minutos_por_dia - 1)


## Conserva únicamente los rasgos reconocidos por NPCMind.
## No inventa valores para rasgos que el perfil canónico todavía no define.
static func obtener_rasgos_personalidad(personalidad: Dictionary) -> Dictionary:
	var rasgos: Dictionary = {}
	for rasgo in [
		"sociabilidad",
		"curiosidad",
		"prudencia",
		"generosidad",
		"agresividad",
		"independencia",
		"disciplina"
	]:
		if personalidad.has(rasgo):
			rasgos[rasgo] = float(personalidad[rasgo])
	return rasgos


func _actualizar_mente_npc(npc: Creature, minutos: int, tiempo: Dictionary) -> void:
	var mind := get_node_or_null("/root/NPCMind")
	if not is_instance_valid(mind) or not mind.has_method("procesar_intervalo"):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	var personalidad: Dictionary = {}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_personalidad"):
		personalidad = _relationship_system.obtener_personalidad(personaje_id)
	mind.call("registrar_personaje", personaje_id, {"rasgos": obtener_rasgos_personalidad(personalidad)})

	var dias_por_anio := int(_world_atmosphere.get("dias_por_anio")) if is_instance_valid(_world_atmosphere) else 0
	var minutos_por_dia := maxi(1, roundi(float(tiempo.get("horas_por_dia", 24.0)) * 60.0))
	var minuto_actual := calcular_minuto_absoluto_mundo(
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos,
		dias_por_anio,
		minutos_por_dia
	)
	if minuto_actual < 0:
		return

	var dia_absoluto_habitos := int(floor(float(minuto_actual) / float(minutos_por_dia)))
	if mind.has_method("actualizar_dia_habitos"):
		mind.call("actualizar_dia_habitos", personaje_id, str(dia_absoluto_habitos))

	if not npc.has_meta("npc_mind_minuto_absoluto_procesado"):
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	var minuto_procesado := int(npc.get_meta("npc_mind_minuto_absoluto_procesado", minuto_actual))
	var delta_minutos := minuto_actual - minuto_procesado
	if delta_minutos < 0:
		# El reloj retrocedió (por carga o ajuste manual). Reanclar evita
		# acumular necesidades desde un futuro que ya no existe.
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	if delta_minutos < 5:
		return

	# Conserva el cursor en el último minuto procesado. Si hubo un salto grande,
	# el resto queda pendiente y se consume en lotes pequeños en ticks siguientes.
	var minutos_a_procesar := mini(delta_minutos, MAX_MINUTOS_MENTE_POR_TICK)
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	var satisfacciones := _obtener_satisfaccion_actividad(actividad)
	# Si la actividad procede de una decisión autónoma, usa las necesidades
	# que motivaron esa elección. No inferirlas sólo por el nombre de la tarea.
	var actividad_decidida := str(npc.get_meta("npc_mind_actividad", "")).strip_edges().to_lower()
	var necesidades_decididas: Variant = npc.get_meta("npc_mind_necesidades_actividad", {})
	if actividad_decidida == actividad and necesidades_decididas is Dictionary:
		satisfacciones = NPC_SCHEDULE_RULES.obtener_satisfaccion_necesidades(
			necesidades_decididas as Dictionary
		)
	elif not actividad_decidida.is_empty():
		npc.remove_meta("npc_mind_necesidades_actividad")
	mind.call("procesar_intervalo", personaje_id, float(minutos_a_procesar) / 60.0, satisfacciones)
	npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_procesado + minutos_a_procesar)


## Genera y ejecuta objetivos sociales a partir de necesidades y vínculos.
## El NPC elige a quién acercarse; el objetivo no se impone desde el horario.
func _actualizar_objetivo_social_npc(npc: Creature, delta: float, minutos: int) -> bool:
	return bool(_servicio_objetivos_sociales().call("actualizar_objetivo", npc, delta, minutos))


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_motivo_encuentro_social", personaje_id, pareja_id, relacion)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_companero_social", npc, presion_social)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _obtener_sociabilidad_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_sociabilidad_social", personaje_id))


func _obtener_umbral_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_umbral_social", personaje_id))


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	return bool(_servicio_objetivos_sociales().call("_puede_iniciar_encuentro_social", personaje_id, relacion, motivo_concreto, memoria_personal))


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_motivos_sociales_concretos", personaje_id, pareja_id)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_completar_motivos_sociales_concretos", personaje_id, pareja_id, resultado)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_motivo_social_concreto", personaje_id, pareja_id))


func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_influencia_recuerdos_sociales", personaje_id, pareja_id, fecha_actual))


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_antiguedad_recuerdo_dias", momento, fecha_actual))


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	return float(_servicio_objetivos_sociales().call("_convertir_fecha_mundo_a_unix", fecha))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	_servicio_objetivos_sociales().call("_registrar_experiencia_social_npc", personaje_id, pareja_id, tipo_experiencia, objetivo_id, resultado)


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_noticia_compartible", personaje_id, pareja_id))


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_punto_encuentro_social", npc, pareja)
	return resultado_variant as Vector2 if resultado_variant is Vector2 else Vector2.INF


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_buscar_npc_por_id_social", personaje_id)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	_servicio_objetivos_sociales().call("_finalizar_objetivo_social_npc", npc, pareja, mind, personaje_id, objetivo)


func _cancelar_objetivo_social_npc(npc: Creature, mind: Node, personaje_id: String) -> void:
	_servicio_objetivos_sociales().call("cancelar_objetivo", npc, mind, personaje_id)


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	return bool(_servicio_objetivos_sociales().call("_tiene_reserva_social_activa", candidato))


func _liberar_reserva_objetivo_social(npc: Creature, pareja_id: String) -> void:
	_servicio_objetivos_sociales().call("liberar_reserva", npc, pareja_id)


func _clave_fecha_actual() -> String:
	if not is_instance_valid(_world_atmosphere):
		return ""
	var tiempo := _obtener_tiempo_actual()
	return "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", 1))
	]


func _obtener_satisfaccion_actividad(actividad: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_satisfaccion_actividad(actividad)

func _obtener_desplazamiento_ocio(nombre: String, clave_dia: String, tramo: int) -> Vector2:
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_ocio(nombre, clave_dia, tramo)


## Evalúa una invitación usando el progreso y calendario actuales.
## No modifica GameState, no guarda y no toca metadatos de NPC.
func _evaluar_invitacion_personaje(
	personaje_id: String,
	anio_actual: int,
	dia_actual: int,
	minutos: int
) -> Dictionary:
	if personaje_id.is_empty() or not is_instance_valid(_world_atmosphere):
		return {}
	var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
	if not invitaciones_variant is Dictionary:
		return {}
	var invitacion_variant: Variant = (invitaciones_variant as Dictionary).get(personaje_id, {})
	if not invitacion_variant is Dictionary:
		return {}
	var invitacion: Dictionary = (invitacion_variant as Dictionary).duplicate(true)
	return {
		"invitacion": invitacion,
		"evaluacion": NPC_SCHEDULE_RULES.evaluar_invitacion_npc(
			invitacion,
			anio_actual,
			dia_actual,
			minutos
		)
	}


## Convierte una invitación aceptada en una visita breve a la plaza.
## Sólo desplaza una rutina libre; nunca sustituye trabajo, guardia o descanso.
func _obtener_rutina_invitacion(npc: Creature, rutina_actual: Dictionary, minutos: int) -> Dictionary:
	if not is_instance_valid(npc) or not _puede_participar_en_evento(rutina_actual):
		return {}
	if minutos < 1020 or minutos >= 1140:
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var resultado_invitacion := _evaluar_invitacion_personaje(
		personaje_id,
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos
	)
	if resultado_invitacion.is_empty():
		return {}
	var invitacion: Dictionary = resultado_invitacion.get("invitacion", {})
	var evaluacion: Dictionary = resultado_invitacion.get("evaluacion", {})
	if (evaluacion.get("caducada", false) == true):
		var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
		if not invitaciones_variant is Dictionary:
			return {}
		var invitaciones: Dictionary = (invitaciones_variant as Dictionary).duplicate(true)
		invitacion["estado"] = "caducada"
		invitaciones[personaje_id] = invitacion
		GameState.world_state.flags["invitaciones_npc"] = invitaciones
		if GameState.has_method("guardar_partida"):
			GameState.call_deferred("guardar_partida")
		return {}
	if not (evaluacion.get("activa", false) == true):
		return {}
	var ubicacion := str(evaluacion.get("ubicacion_clave", "plaza"))
	if not POSICIONES.has(ubicacion):
		ubicacion = "plaza"
	npc.set_meta("invitacion_npc_activa", true)
	return {
		"clave": "invitacion_aceptada",
		"ubicacion_clave": ubicacion,
		"actividad_clave": "esperar_encuentro_con_el_jugador",
		"activo": true
	}


## Calendario comunitario local de Torres. Usa el ciclo de cinco días que
## ya emplean las rutinas y el primer día de cada estación del calendario.
func _obtener_evento_comunitario(dia_semana: int, minutos: int) -> Dictionary:
	if not is_instance_valid(_world_atmosphere):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	return NPC_SCHEDULE_RULES.obtener_evento_comunitario(
		int(tiempo.get("dia_de_estacion", 0)),
		dia_semana,
		minutos
	)


func _puede_participar_en_evento(rutina: Dictionary) -> bool:
	return NPC_SCHEDULE_RULES.puede_participar_en_evento(rutina)


func _obtener_desplazamiento_evento(
	nombre_npc: String,
	clave_evento: String
) -> Vector2:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var fecha := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(tiempo.get("estacion_id", ""))
	]
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_evento(nombre_npc, clave_evento, fecha)


func _registrar_observacion_evento_comunitario(npc: Creature, evento: Dictionary) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_relationship_system):
		return
	if not _relationship_system.has_method("registrar_observacion_evento_npc"):
		return
	var clave_evento := str(evento.get("clave", "")).strip_edges()
	# La asignación de una rutina no equivale a haber presenciado el evento.
	# Sólo se registra cuando el NPC ya llegó a su punto de reunión.
	if clave_evento.is_empty() or str(npc.get_meta("rutina_actual", "")) != clave_evento:
		return
	if (npc.get_meta("rutina_en_transito", true) == true):
		return
	var ancla_variant: Variant = npc.get_meta("rutina_ancla_ocio", null)
	if not ancla_variant is Vector2:
		return
	if npc.global_position.distance_to(ancla_variant as Vector2) > DISTANCIA_LLEGADA:
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var anio := int(tiempo.get("anio", 0))
	var dia := int(tiempo.get("dia", 0))
	if anio <= 0 or dia <= 0:
		return
	var evento_con_fecha := evento.duplicate(true)
	evento_con_fecha["evento_id"] = "%s:%d:%d" % [clave_evento, anio, dia]
	var momento := "%d:%d" % [anio, dia]
	_relationship_system.call("registrar_observacion_evento_npc", personaje_id, evento_con_fecha, momento)


func _notificar_evento_comunitario(evento: Dictionary) -> void:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var firma := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(evento.get("clave", ""))
	]
	if firma == _ultimo_aviso_evento_comunitario:
		return
	_ultimo_aviso_evento_comunitario = firma
	var nombre := str(evento.get("nombre", "Actividad comunitaria")).strip_edges()
	var ubicacion := str(evento.get("ubicacion", "la Plaza")).strip_edges()
	if nombre.is_empty():
		nombre = "Actividad comunitaria"
	if ubicacion.is_empty():
		ubicacion = "la Plaza"
	Events.community_event_started.emit("%s en %s" % [nombre, ubicacion])






func _seleccionar_rutina_respaldo_castillo(minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_respaldo_castillo(minutos)


func _aplicar_turno_comercio_rotativo(
	npc: Creature,
	rutina_actual: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	if not is_instance_valid(npc):
		return rutina_actual
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	if not NPC_SCHEDULE_RULES.debe_asignar_turno_comercio(nombre, rutina_actual, dia_semana, minutos):
		return rutina_actual

	return {
		"clave": "turno_puesto_comercio",
		"ubicacion_clave": "casa_comercio",
		"actividad_clave": "atender_puesto_comercio",
		"activo": true
	}



func _calcular_contexto_decision_ocio(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var es_intervalo_libre := false
	var minutos_hasta_compromiso := 0
	if rutina_base.is_empty():
		var rutinas_variant: Variant = npc.datos.get("rutinas", [])
		if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
			return {}
		minutos_hasta_compromiso = _obtener_minutos_hasta_siguiente_rutina(
			rutinas_variant, dia_semana, minutos
		)
		if minutos_hasta_compromiso < 60:
			return {}
		es_intervalo_libre = true
	else:
		var clave_base := str(rutina_base.get("clave", ""))
		var ubicacion_base := str(rutina_base.get("ubicacion_clave", ""))
		if not clave_base.begins_with("dia_libre") or ubicacion_base != "plaza":
			return {}

	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var actividades_por_personaje: Dictionary = _obtener_opciones_ocio_npc(nombre)
	if actividades_por_personaje.is_empty():
		return {}

	var tramo := 0
	if es_intervalo_libre:
		tramo = NPC_SCHEDULE_RULES.obtener_tramo_intervalo_libre(
			dia_semana, minutos, minutos_hasta_compromiso
		)
		if tramo < 0:
			return {}
	elif minutos >= 840 and minutos < 1020:
		tramo = 1
	elif minutos >= 1020:
		tramo = 2

	var tiempo := _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var clave_dia := "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", dia_semana))
	]
	var dias_por_anio_habito := (
		maxi(1, int(_world_atmosphere.dias_por_anio))
		if is_instance_valid(_world_atmosphere)
		else 365
	)
	var dia_habito_absoluto := (
		int(tiempo.get("anio", 0)) * dias_por_anio_habito
		+ maxi(int(tiempo.get("dia", dia_semana + 1)) - 1, 0)
	)
	var clave_decision := clave_dia + "|" + str(tramo)
	if es_intervalo_libre:
		clave_decision = NPC_SCHEDULE_RULES.obtener_clave_intervalo_libre(
			dia_habito_absoluto, minutos, minutos_hasta_compromiso, tramo
		)
		if clave_decision.is_empty():
			return {}

	return {
		"es_intervalo_libre": es_intervalo_libre,
		"minutos_hasta_compromiso": minutos_hasta_compromiso,
		"nombre": nombre,
		"actividades_por_personaje": actividades_por_personaje,
		"tramo": tramo,
		"clave_dia": clave_dia,
		"dia_habito_absoluto": dia_habito_absoluto,
		"clave_decision": clave_decision
	}


func _seleccionar_rutina_dia_libre(npc: Creature, minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_dia_libre(
		npc.get_nombre_visual(),
		minutos
	)


func _seleccionar_rutina(rutinas_variant: Variant, dia_semana: int, minutos: int, nombre_npc: String = "?") -> Dictionary:
	var resultado := NPC_SCHEDULE_RULES.seleccionar_rutina(rutinas_variant, dia_semana, minutos)
	var mejor: Dictionary = resultado.get("rutina", {})
	# No encontrar una rutina activa es normal durante los intervalos libres.
	# El diagnóstico queda disponible sólo si se habilita expresamente en runtime.
	if mejor.is_empty() and rutinas_variant is Array and bool(get_meta("debug_selector_rutina", false)):
		var vistos_variant: Variant = get_meta("diagnosticos_selector_emitidos", {})
		var vistos: Dictionary = vistos_variant if vistos_variant is Dictionary else {}
		var clave_diagnostico := "%s|%d|%d" % [nombre_npc.strip_edges().to_lower(), dia_semana, (rutinas_variant as Array).size()]
		if not vistos.has(clave_diagnostico):
			var diagnostico_rechazos: Array[String] = resultado.get("rechazos", [])
			print("NPCScheduleSystem: SELECTOR SIN COINCIDENCIA | npc=", nombre_npc, " dia=", dia_semana, " minuto=", minutos, " total=", (rutinas_variant as Array).size(), " | ", str(diagnostico_rechazos))
			vistos[clave_diagnostico] = true
			set_meta("diagnosticos_selector_emitidos", vistos)
	return mejor


## Selección determinista de refugio durante una emergencia.
## Cada candidato debe incluir clave, posicion, seguro y ruta_segura.
## Si hay criaturas dentro del reino, se prioriza el refugio seguro más cercano;
## de lo contrario se usa el castillo sólo si está cerca y el trayecto es seguro.
static func seleccionar_refugio_invasion(
	posicion_npc: Vector2,
	candidatos: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	identidad_npc: String = "",
	distancia_castillo_maxima: float = 420.0
) -> Dictionary:
	var validos: Array[Dictionary] = []
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2:
			continue
		if not bool(candidato.get("seguro", false)) or not bool(candidato.get("ruta_segura", false)):
			continue
		if str(candidato.get("clave", "")).strip_edges().is_empty():
			continue
		validos.append(candidato)
	if validos.is_empty():
		return {}

	var mejor: Dictionary = {}
	var mejor_distancia := INF
	if not hay_amenaza_interior:
		for candidato in validos:
			if str(candidato.get("tipo", "")) != "castillo":
				continue
			var distancia_castillo := posicion_npc.distance_to(candidato["posicion"])
			if distancia_castillo <= maxf(distancia_castillo_maxima, 0.0):
				return candidato.duplicate(true)

	# Si el castillo queda lejos, el NPC busca primero su propia vivienda;
	# si no está disponible, una tienda/comercio y finalmente cualquier refugio.
	if not hay_amenaza_interior:
		var hogar := str(candidatos_hogar_por_identidad(identidad_npc))
		for candidato in validos:
			var clave := str(candidato.get("clave", ""))
			if not hogar.is_empty() and clave == hogar:
				return candidato.duplicate(true)
		for candidato in validos:
			if str(candidato.get("tipo", "")) in ["comercio", "tienda"]:
				var distancia_comercio := posicion_npc.distance_to(candidato["posicion"])
				if distancia_comercio < mejor_distancia:
					mejor_distancia = distancia_comercio
					mejor = candidato
		if not mejor.is_empty():
			return mejor.duplicate(true)

	# Con amenaza dentro, no se cruza el reino hacia un refugio preferente:
	# se toma el edificio seguro más próximo a la posición física actual.
	mejor_distancia = INF
	for candidato in validos:
		var distancia := posicion_npc.distance_to(candidato["posicion"])
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = candidato
	return mejor.duplicate(true)


static func candidatos_hogar_por_identidad(identidad_npc: String) -> String:
	var nombre := identidad_npc.strip_edges().to_lower()
	if nombre.is_empty():
		return ""
	return str(HOGARES_NPC.get(nombre, ""))static func obtener_espera_reintento_ruta_ms(intentos: int, identidad: String = "") -> int:
	return NPC_SCHEDULE_ROUTE_RETRY_SERVICE.obtener_espera_reintento_ruta_ms(intentos, identidad)

func _programar_reintento_objetivo_social(npc: Creature, ahora_ms: int) -> bool:
	if not is_instance_valid(npc):
		return false
	var intentos := int(npc.get_meta("npc_objetivo_social_intentos_ruta", 0)) + 1
	npc.set_meta("npc_objetivo_social_intentos_ruta", intentos)
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta(
		"npc_objetivo_social_reintento_ms",
		ahora_ms + obtener_espera_reintento_social_ms(intentos, identidad)
	)
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	return intentos < 5


func _limpiar_reintento_objetivo_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("npc_objetivo_social_intentos_ruta")
	npc.remove_meta("npc_objetivo_social_reintento_ms")
	npc.set_meta("npc_objetivo_social_ruta_fallida", false)


func _programar_reintento_ruta(npc: Creature, ahora_ms: int, firma: String) -> void:
	if not is_instance_valid(npc):
		return
	var firma_anterior := str(npc.get_meta("rutina_reintento_firma", ""))
	var intentos := int(npc.get_meta("rutina_ruta_intentos", 0))
	if firma_anterior != firma:
		intentos = 0
	intentos += 1
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta("rutina_reintento_firma", firma)
	npc.set_meta("rutina_ruta_intentos", intentos)
	npc.set_meta("rutina_ruta_fallida", true)
	if reintentos_ruta_agotados(intentos):
		npc.set_meta("rutina_ruta_reintentos_agotados", true)
		npc.remove_meta("rutina_ruta_reintento_ms")
		return
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta(
		"rutina_ruta_reintento_ms",
		ahora_ms + obtener_espera_reintento_ruta_ms(intentos, identidad)
	)


func _limpiar_reintentos_ruta(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("rutina_ruta_intentos")
	npc.remove_meta("rutina_reintento_firma")
	npc.remove_meta("rutina_ruta_reintento_ms")
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta("rutina_ruta_fallida", false)


static func ha_llegado_a_destino(
	posicion_actual: Vector2,
	destino: Variant,
	distancia: float = DISTANCIA_LLEGADA
) -> bool:
	return destino is Vector2 and posicion_actual.distance_to(destino) <= maxf(distancia, 0.0)


static func actividad_social_bloqueada(npc: Creature) -> bool:
	if not is_instance_valid(npc):
		return true
	return (
		(npc.get_meta("_conversacion_ambiental_activa", false) == true)
		or (npc.get_meta("conversacion_npc_bloqueada", false) == true)
		or (npc.get_meta("dialogo_rutina_pausada", false) == true)
		or (npc.get_meta("cinematica_npc_activa", false) == true)
	)

static func rutina_permite_objetivo_social(rutina_actual: String) -> bool:
	return rutina_actual.strip_edges().to_lower().begins_with("dia_libre")

static func seleccionar_objetivo_mirada(
	posicion_actual: Vector2,
	candidatos: Array[Dictionary],
	radio: float = 128.0,
	distancia_minima: float = 24.0
) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_objetivo_mirada(
		posicion_actual, candidatos, radio, distancia_minima
	)
static func puesto_interior_ocupado(
	npc: Creature,
	otros_npcs: Array,
	destino_global: Vector2,
	distancia_minima: float = 38.0
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.puesto_interior_ocupado(
		npc, otros_npcs, destino_global, distancia_minima
	)


static func obtener_postura_actividad_interior(actividad: String, minutos: int) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_postura_actividad_interior(actividad, minutos)


static func obtener_duracion_actividad_interior(actividad: String, es_hogar: bool = false) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_duracion_actividad_interior(actividad, es_hogar)


static func _iniciar_actividad_puesto_interior(
	npc: Creature,
	actividad: String,
	minutos: int,
	es_hogar: bool,
	destino_global: Vector2 = Vector2(INF, INF),
	posicion_mueble: Vector2 = Vector2(INF, INF)
) -> void:
	NPC_SCHEDULE_INTERIOR_RULES.iniciar_actividad_puesto_interior(
		npc, actividad, minutos, es_hogar, destino_global, posicion_mueble
	)


static func actividad_interior_terminada(minuto_inicio: int, minuto_actual: int, duracion: int) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.actividad_interior_terminada(
		minuto_inicio, minuto_actual, duracion
	)


static func debe_completar_produccion_con_interior_cerrado(
	interior_activo: bool,
	npc_en_su_edificio: bool,
	puesto_en_uso: bool,
	actividad_terminada: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.debe_completar_produccion_con_interior_cerrado(
		interior_activo, npc_en_su_edificio, puesto_en_uso, actividad_terminada
	)


static func interior_objetivo_activo(interior_activo: bool, interior_actual: String, edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.interior_objetivo_activo(
		interior_activo, interior_actual, edificio_id
	)


static func reserva_puesto_sigue_ocupada(
	distancia_al_puesto: float,
	distancia_llegada: float,
	puesto_en_uso: bool,
	ruta_activa: bool
) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_sigue_ocupada(
		distancia_al_puesto, distancia_llegada, puesto_en_uso, ruta_activa
	)


static func reserva_puesto_interior_vigente(npc: Creature) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.reserva_puesto_interior_vigente(npc)


static func npc_en_arbol_y_no_eliminado(npc: Creature) -> bool:
	return (
		is_instance_valid(npc)
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
	)


func _obtener_npcs_torres() -> Array:
	if _actualizacion_en_curso:
		return _npcs_actualizacion
	var npcs_activos: Array = []
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			npcs_activos.append(candidato)
	return npcs_activos


## Comparte el estado temporal del tick; fuera de él consulta la fuente de tiempo.
func _obtener_tiempo_actual() -> Dictionary:
	if _actualizacion_en_curso:
		return _tiempo_mundo_actualizacion
	if is_instance_valid(_world_atmosphere):
		return _world_atmosphere.obtener_tiempo()
	return {}


## Congela una rutina interior mientras el jugador conversa con el NPC.
## La ruta y el puesto reservado se conservan; sólo se pausa el reloj de la tarea.
func pausar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_detener_animacion_actividad_interior(npc)
	_detener_animacion_ocio_exterior(npc)
	_limpiar_mirada_ocio_exterior(npc, true)
	# Conserva la orientación propia del NPC para recuperarla al despedirse.
	var direccion_previa := npc.obtener_direccion_visual()
	npc.set_meta("dialogo_direccion_visual_previa", direccion_previa)
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("dialogo_rutina_pausa_minuto", minutos)
	# La conversación es una interacción cara a cara, también si el NPC estaba
	# trabajando dentro de un edificio. No se modifica su posición ni su ruta.
	var jugador := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		npc.mirar_hacia(jugador.global_position)


## Reanuda exactamente la misma tarea. El tiempo dedicado a hablar no cuenta
## como tiempo de trabajo ni hace que el NPC abandone prematuramente su puesto.
func reanudar_npc_por_dialogo(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.get_meta("dialogo_rutina_pausada", false):
		return
	var tiempo := _obtener_tiempo_actual()
	var minuto_pausa := int(npc.get_meta("dialogo_rutina_pausa_minuto", 0))
	# Si el reloj se retiró durante el diálogo (por ejemplo, al cambiar de zona),
	# no asumir medianoche: eso desplazaría hasta casi un día los anclajes de
	# ocio y de trabajo. Sin hora fiable, la pausa no consume tiempo de rutina.
	var tiene_hora_mundo := tiempo.has("hora_del_dia")
	var minuto_actual := (
		clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
		if tiene_hora_mundo
		else minuto_pausa
	)
	var transcurrido := (
		NPC_SCHEDULE_RULES.calcular_minutos_pausa(minuto_pausa, minuto_actual)
		if tiene_hora_mundo
		else 0
	)
	# La conversación pausa también el bloque de ocio autónomo. Sin desplazar
	# estos anclajes, al despedirse el NPC podría considerar terminada su tarea
	# sólo por el tiempo que pasó hablando con el jugador.
	if npc.has_meta("npc_mind_decision_minuto_inicio"):
		var inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minuto_actual))
		npc.set_meta(
			"npc_mind_decision_minuto_inicio",
			NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(inicio_decision, transcurrido)
		)
	if npc.has_meta("npc_mind_reconsideracion_reintento_minuto"):
		var reintento_decision := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		if reintento_decision >= 0:
			npc.set_meta(
				"npc_mind_reconsideracion_reintento_minuto",
				NPC_SCHEDULE_RULES.desplazar_minuto_por_pausa(reintento_decision, transcurrido)
			)
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		var inicio := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minuto_actual))
		npc.set_meta("rutina_puesto_interior_inicio_minuto", posmod(inicio + transcurrido, 1440))
	var direccion_previa: Variant = npc.get_meta("dialogo_direccion_visual_previa", Vector2.DOWN)
	npc.remove_meta("dialogo_rutina_pausada")
	npc.remove_meta("dialogo_rutina_pausa_minuto")
	npc.remove_meta("dialogo_direccion_visual_previa")
	# DialogueSystem pausa el componente CreatureMovement al abrir. La agenda
	# debe quitar esa pausa también cuando ella es quien gestiona el diálogo.
	if npc.is_alive:
		npc.reanudar_movimiento_temporal()
	else:
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_muerto):
			movimiento_muerto.detener()
	if npc.get_meta("rutina_puesto_interior_en_uso", false):
		_actualizar_animacion_actividad_interior(npc)
	if direccion_previa is Vector2 and (direccion_previa as Vector2).length_squared() > 0.01:
		npc.mirar_hacia(npc.global_position + (direccion_previa as Vector2) * 100.0)


static func minutos_entre_instantes_dia(minuto_inicio: int, minuto_fin: int) -> int:
	return posmod(minuto_fin - minuto_inicio, 1440)


func _presentador_animacion() -> RefCounted:
	if _animation_presenter == null:
		_animation_presenter = NPC_SCHEDULE_ANIMATION_PRESENTER.new()
		_animation_presenter.call(
			"configurar",
			Callable(self, "_obtener_muebles_por_tokens"),
			Callable(self, "es_ubicacion_hogar"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_jugador_mirada_ocio")
		)
	return _animation_presenter


func _obtener_jugador_mirada_ocio() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _servicio_decision_tiempo_libre() -> RefCounted:
	if not is_instance_valid(_free_time_decision_service):
		_free_time_decision_service = NPC_FREE_TIME_DECISION_SERVICE_SCRIPT.new()
		var callbacks := {
			"resolver_contexto_ocio": Callable(self, "_calcular_contexto_decision_ocio"),
			"filtrar_opciones_alcanzables": Callable(self, "_filtrar_opciones_ocio_alcanzables"),
			"filtrar_opciones_por_tiempo": Callable(self, "_filtrar_opciones_por_tiempo_disponible"),
			"minutos_entre_instantes": Callable(self, "_resolver_minutos_entre_instantes_ocio"),
			"obtener_rasgos": Callable(self, "_resolver_rasgos_personalidad_ocio"),
			"es_ubicacion_hogar": Callable(self, "_resolver_es_ubicacion_hogar_ocio"),
			"obtener_duracion_actividad": Callable(self, "_resolver_duracion_actividad_ocio"),
			"obtener_desplazamiento": Callable(self, "_obtener_desplazamiento_ocio"),
			"obtener_npc_mind": Callable(self, "_obtener_npc_mind_para_ocio")
		}
		_free_time_decision_service.call("configurar", _relationship_system, POSICIONES, callbacks)
	return _free_time_decision_service

func _obtener_npc_mind_para_ocio() -> Node:
	return get_node_or_null("/root/NPCMind")


func _resolver_minutos_entre_instantes_ocio(inicio: int, fin: int) -> int:
	return minutos_entre_instantes_dia(inicio, fin)


func _resolver_rasgos_personalidad_ocio(personalidad: Dictionary) -> Dictionary:
	return obtener_rasgos_personalidad(personalidad)


func _resolver_es_ubicacion_hogar_ocio(ubicacion: String) -> bool:
	return es_ubicacion_hogar(ubicacion)


func _resolver_duracion_actividad_ocio(actividad: String, es_hogar: bool) -> int:
	return obtener_duracion_actividad_interior(actividad, es_hogar)


func _configurar_servicio_economico() -> void:
	if _economy_service == null:
		_economy_service = NPC_SCHEDULE_ECONOMY_SERVICE.new()
	_economy_service.configurar(
		_world_atmosphere,
		_world_items,
		Callable(self, "_clave_fecha_actual"),
		Callable(self, "es_ubicacion_hogar")
	)


func _servicio_reunion_castillo() -> RefCounted:
	if not is_instance_valid(_castle_gathering_service):
		_castle_gathering_service = NPC_CASTLE_GATHERING_SERVICE_SCRIPT.new()
		_castle_gathering_service.call("configurar", {
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"hay_zona_activa": Callable(self, "_hay_zona_activa_reunion_castillo"),
			"obtener_relacion": Callable(self, "_obtener_relacion_vinculo_castillo")
		})
	return _castle_gathering_service


func _hay_zona_activa_reunion_castillo() -> bool:
	return is_instance_valid(_zona)


func _obtener_relacion_vinculo_castillo(personaje_a: String, personaje_b: String) -> Dictionary:
	if is_instance_valid(_relationship_system):
		return _relationship_system.obtener_relacion_entre_npc(personaje_a, personaje_b)
	return RelationshipSystem.obtener_relacion_entre_npc(personaje_a, personaje_b)


func _servicio_evacuacion_invasion() -> RefCounted:
	if not is_instance_valid(_invasion_evacuation_service):
		_invasion_evacuation_service = NPC_SCHEDULE_INVASION_EVACUATION_SERVICE_SCRIPT.new()
		_invasion_evacuation_service.call("configurar", {
			"obtener_zona": Callable(self, "_obtener_zona_evacuacion"),
			"navegacion_lista": Callable(self, "_navegacion_lista"),
			"crear_ruta": Callable(self, "_crear_ruta"),
			"finalizar_actividad_social": Callable(self, "_finalizar_actividad_social"),
			"obtener_hogar": Callable(self, "_obtener_hogar_evacuacion"),
			"obtener_espera_reintento": Callable(self, "_obtener_espera_reintento_evacuacion"),
			"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
			"obtener_tiempo_actual": Callable(self, "_obtener_tiempo_actual"),
			"obtener_tipo_zona_actual": Callable(self, "_obtener_tipo_zona_actual_evacuacion"),
			"aplicar_rutina": Callable(self, "_aplicar_rutina")
		})
	return _invasion_evacuation_service


func _obtener_zona_evacuacion() -> Node:
	return _zona


func _obtener_hogar_evacuacion(nombre_npc: String) -> String:
	return candidatos_hogar_por_identidad(nombre_npc)


func _obtener_espera_reintento_evacuacion(intentos: int, identidad: String) -> int:
	return obtener_espera_reintento_ruta_ms(intentos, identidad)


func _obtener_tipo_zona_actual_evacuacion() -> String:
	if is_instance_valid(_zone_manager) and _zone_manager.has_method("obtener_tipo_actual"):
		return str(_zone_manager.call("obtener_tipo_actual"))
	return ""


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	relationship_system: RelationshipSystemService = null,
	navigation_system: NPCNavigationSystem = null,
	world_items: GarliaWorldItems = null,
	conversation_system: Node = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_relationship_system = relationship_system
	_free_time_decision_service = null
	_npc_navigation_system = navigation_system
	_world_items = world_items
	_npc_conversation_system = conversation_system
	_social_objective_service = null
	_castle_gathering_service = null
	_invasion_evacuation_service = null
	_configurar_servicio_economico()
	if is_instance_valid(_npc_navigation_system):
		if not _npc_navigation_system.malla_reconstruida.is_connected(_reiniciar_rutas_npc_tras_reconstruccion):
			_npc_navigation_system.malla_reconstruida.connect(_reiniciar_rutas_npc_tras_reconstruccion)
	add_to_group("npc_schedule_system")


static func tiene_ubicacion(clave: String) -> bool:
	return POSICIONES.has(clave.strip_edges().to_lower())


## Devuelve el punto exterior real al que debe dirigirse una rutina.
## Los edificios usan el umbral; los espacios abiertos conservan su ancla.
static func obtener_destino_local_ubicacion(clave_ubicacion: String) -> Vector2:
	var clave := clave_ubicacion.strip_edges().to_lower()
	if ENTRADAS_INTERIORES.has(clave):
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		return entrada.get("pos", POSICIONES.get(clave, Vector2.ZERO)) + Vector2(0.0, 28.0)
	return POSICIONES.get(clave, Vector2.ZERO)




static func obtener_posicion_inicial(clave: String) -> Vector2:
	var buscada := clave.strip_edges().to_lower()
	var posicion: Variant = POSICIONES.get(buscada, POSICIONES["plaza"])
	if posicion is Vector2:
		return posicion
	return Vector2.ZERO


static func obtener_clave_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> String:
	var clave := nombre_npc.strip_edges().to_lower()
	var ubicacion := str(HOGARES_NPC.get(clave, ubicacion_respaldo)).strip_edges().to_lower()
	return ubicacion if POSICIONES.has(ubicacion) else "plaza"


## En una vivienda el habitante conserva su puesto durante toda la actividad.
## En edificios públicos puede rotar de estación, pero sólo en intervalos amplios.
static func es_ubicacion_hogar(edificio_id: String) -> bool:
	return NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id)
static func obtener_indice_puesto_interior(
	nombre_npc: String,
	edificio_id: String,
	actividad: String,
	minutos: int,
	cantidad_puestos: int
) -> int:
	return NPC_SCHEDULE_INTERIOR_RULES.obtener_indice_puesto_interior(
		nombre_npc, edificio_id, actividad, minutos, cantidad_puestos
	)
static func obtener_posicion_hogar(nombre_npc: String, ubicacion_respaldo: String = "plaza") -> Vector2:
	return obtener_posicion_inicial(obtener_clave_hogar(nombre_npc, ubicacion_respaldo))

## Identifica el lugar físico a partir de la posición local de Torres.
## Para interiores se usa el identificador real del edificio; para exteriores,
## la proximidad a una puerta o al área común. No confunde el destino planeado
## con una llegada efectiva.
static func detectar_ubicacion_cercana(
	posicion_local: Vector2,
	edificio_actual: String = "",
	radio_exterior: float = 96.0
) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		for clave in ENTRADAS_INTERIORES:
			var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
			if str(entrada.get("id", "")).strip_edges().to_lower() == edificio_id:
				return {
					"clave": str(clave),
					"tipo": "interior",
					"distancia": 0.0,
					"confianza": 1.0
				}
		return {}

	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var entrada: Dictionary = ENTRADAS_INTERIORES[clave]
		var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {
			"clave": mejor_clave,
			"tipo": "exterior_edificio",
			"distancia": mejor_distancia,
			"confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)
		}

	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {
			"clave": "plaza",
			"tipo": "espacio_publico",
			"distancia": distancia_plaza,
			"confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)
		}
	return {}


## Evita que dos ubicaciones cercanas alternen por pequeñas variaciones de posición.
## La ubicación anterior sólo se conserva mientras siga dentro de su radio físico;
## nunca mantiene un lugar después de que el NPC realmente se aleja.
static func estabilizar_deteccion_ubicacion(
	posicion_local: Vector2,
	deteccion_actual: Dictionary,
	ubicacion_previa: String,
	margen: float = 18.0
) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual:
		return deteccion_actual
	if not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual

	var entrada: Dictionary = ENTRADAS_INTERIORES[anterior]
	var puerta: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
	var distancia_anterior := posicion_local.distance_to(puerta)
	var limite := 96.0
	if distancia_anterior > limite:
		return deteccion_actual
	var distancia_actual := float(deteccion_actual.get("distancia", INF))
	if distancia_anterior > distancia_actual + maxf(margen, 0.0):
		return deteccion_actual
	return {
		"clave": anterior,
		"tipo": "exterior_edificio",
		"distancia": distancia_anterior,
		"confianza": clampf(1.0 - distancia_anterior / limite, 0.0, 1.0)
	}




func actualizar(delta: float = INTERVALO_ACTUALIZACION) -> void:
	_tiempo_actualizacion += delta
	if _tiempo_actualizacion < INTERVALO_ACTUALIZACION:
		return
	_tiempo_actualizacion = 0.0

	if not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		if is_instance_valid(_npc_navigation_system):
			_npc_navigation_system.invalidar()
		_zona = null
		return
	if not is_instance_valid(_world_atmosphere):
		return

	var zona_actual := _zone_manager.obtener_zona_actual() as Node2D
	if not is_instance_valid(zona_actual):
		return
	_zona = zona_actual
	if not is_instance_valid(_npc_navigation_system):
		return
	# El servicio construye y vigila la malla; la agenda sólo continúa cuando
	# la geometría de Torres está lista para calcular rutas.
	if not _npc_navigation_system.actualizar(zona_actual, delta):
		return

	var tiempo := _world_atmosphere.obtener_tiempo()
	if not (tiempo.get("calendario_cargado", false) == true):
		return

	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)

	_npcs_actualizacion.clear()
	for candidato in get_tree().get_nodes_in_group("torres_game_npc"):
		if candidato is Creature and npc_en_arbol_y_no_eliminado(candidato):
			_npcs_actualizacion.append(candidato)
	_registrar_importacion_diaria_harina_saira(_npcs_actualizacion)
	_actualizacion_en_curso = true
	_tiempo_mundo_actualizacion = tiempo
	_jugador_actualizacion = get_tree().get_first_node_in_group("player") as Node2D
	for npc_variant in _npcs_actualizacion:
		if not npc_variant is Creature:
			continue
		var npc := npc_variant as Creature
		if not npc_en_arbol_y_no_eliminado(npc):
			continue
		# Un NPC muerto conserva su instancia para que el estado visual no se
		# confunda con una baja del catálogo, pero nunca debe reanudar rutinas.
		if not npc.is_alive:
			_limpiar_estado_npc_muerto(npc)
			continue
		_registrar_nomina_diaria_npc(npc)
		_actualizar_deteccion_ubicacion(npc)
		_actualizar_mente_npc(npc, minutos, tiempo)
		if bool(npc.get_meta("invasion_evacuando", false)):
			_actualizar_evacuacion_invasion(npc)
			continue
		var es_hora_de_dormir := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
		if es_hora_de_dormir:
			# Las conversaciones ambientales también podían retener al NPC antes
			# de que el planificador aplicara su rutina de regreso al hogar.
			if (npc.get_meta("_conversacion_ambiental_activa", false) == true):
				npc.remove_meta("_conversacion_ambiental_activa")
				var movimiento_nocturno := npc.get_node_or_null("CreatureMovement") as CreatureMovement
				if is_instance_valid(movimiento_nocturno):
					movimiento_nocturno.detener_por_rutina()
				npc.set_meta("rutina_en_transito", false)
				npc.set_meta("rutina_firma", "")
			if (npc.get_meta("actividad_social_activa", false) == true) or (npc.get_meta("acercamiento_social_activo", false) == true):
				_finalizar_actividad_social(npc)
		if _actualizar_actividad_social(npc, delta):
			continue
		if _actualizar_objetivo_social_npc(npc, delta, minutos):
			continue
		# Los NPC exteriores pueden estar ocultos porque el jugador está dentro
		# de otro edificio. Sus horarios siguen avanzando en segundo plano.
		_aplicar_rutina(npc, dia_semana, minutos)
		_actualizar_paseo_ambiental_exterior(npc, minutos)
	_actualizacion_en_curso = false
	_npcs_actualizacion.clear()
	_jugador_actualizacion = null
	_tiempo_mundo_actualizacion.clear()
	_separar_npcs_superpuestos()
	# Si el jugador cargó una partida dentro de un edificio, algunos NPC
	# pueden materializarse después de reconstruir la habitación. Una vez que
	# sus rutinas están actualizadas, incorporar a los que trabajan allí.
	if is_instance_valid(_zona) and _zona.has_method("sincronizar_npcs_del_interior"):
		_zona.call("sincronizar_npcs_del_interior")
	_actualizar_interaccion_panaderia()
	_sincronizar_stock_pan_saira()


## Libera una sola vez las tareas temporales de un habitante que acaba de morir.
## La instancia permanece en escena para su transición visual, pero no puede
## seguir reteniendo a su compañero ni una reserva de puesto.
func _limpiar_estado_npc_muerto(npc: Creature, mind_override: Node = null) -> void:
	if not is_instance_valid(npc) or npc.get_meta("_npc_estado_muerte_limpiado", false):
		return
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if not objetivo.is_empty():
		var mind := mind_override if is_instance_valid(mind_override) else get_node_or_null("/root/NPCMind")
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if is_instance_valid(mind) and mind.has_method("completar_objetivo"):
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		else:
			_liberar_reserva_objetivo_social(npc, str(objetivo.get("objetivo_personaje", "")))
			for clave_objetivo in [
				"npc_objetivo_social", "npc_objetivo_social_tiempo",
				"npc_objetivo_social_espera", "npc_objetivo_social_en_curso",
				"npc_objetivo_social_ultima_posicion", "npc_objetivo_social_ultimo_progreso_ms"
			]:
				npc.remove_meta(clave_objetivo)
			_limpiar_reintento_objetivo_social(npc)
	_finalizar_actividad_social(npc)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		# También liberar la pausa temporal: si la instancia se recicla o revive,
		# no debe heredar el bloqueo del diálogo que precedió a la muerte.
		movimiento.reanudar_temporalmente()
		movimiento.detener()
	for clave in METADATOS_RUTINA_TEMPORALES_MUERTE:
		npc.remove_meta(clave)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("_npc_estado_muerte_limpiado", true)


## Mantiene los métodos de agenda consumidos por el administrador de invasiones.
func iniciar_evacuacion_invasion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	return bool(_servicio_evacuacion_invasion().call(
		"iniciar_evacuacion", npc, candidatos_refugio,
		hay_amenaza_interior, distancia_castillo_maxima
	))


func _actualizar_evacuacion_invasion(npc: Creature) -> void:
	_servicio_evacuacion_invasion().call("actualizar", npc)


func finalizar_evacuacion_invasion() -> void:
	_servicio_evacuacion_invasion().call("finalizar_evacuacion")


## Reserva temporalmente el movimiento de un NPC para que pueda acercarse
## al jugador usando la misma malla AStar de sus rutinas habituales.
func iniciar_acercamiento_social(npc: Creature, jugador: Node2D) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(jugador):
		return false
	if not _navegacion_lista():
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false

	var hacia_npc := jugador.global_position.direction_to(npc.global_position)
	if hacia_npc.length_squared() <= 0.001:
		hacia_npc = Vector2.RIGHT
	var direcciones: Array[Vector2] = [
		hacia_npc,
		Vector2.RIGHT,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.UP,
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized()
	]
	for direccion in direcciones:
		var destino := jugador.global_position + direccion * 48.0
		var ruta := _crear_ruta(npc.global_position, destino)
		if ruta.is_empty():
			continue
		npc.set_meta("acercamiento_social_activo", true)
		movimiento.establecer_ruta(ruta)
		return true
	return false



## Envía temporalmente a un NPC a una actividad cotidiana. Al terminar,
## recupera su rutina desde la posición alcanzada.
func iniciar_actividad_social(npc: Creature, destino_local: Vector2, duracion: float = 5.0) -> bool:
	if not is_instance_valid(npc) or not _navegacion_lista() or not is_instance_valid(_zona):
		return false
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("rutina_en_edificio", false) == true):
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return false
	var destino_global := _zona.to_global(destino_local)
	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		return false
	npc.set_meta("actividad_social_activa", true)
	npc.set_meta("actividad_social_tiempo", maxf(duracion, 1.0))
	npc.set_meta("actividad_social_destino_global", destino_global)
	npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
	npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	movimiento.establecer_ruta(ruta)
	return true


func _actualizar_actividad_social(npc: Creature, delta: float) -> bool:
	if not (npc.get_meta("actividad_social_activa", false) == true):
		return false
	if _esta_lloviendo_en_posicion(npc.global_position):
		# La actividad al aire libre se interrumpe para que la rutina normal
		# pueda enviarlo a un edificio cercano.
		_finalizar_actividad_social(npc)
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		_finalizar_actividad_social(npc)
		return false
	if actividad_social_bloqueada(npc):
		# El reloj de la actividad se pausa mientras otro sistema controla al NPC.
		# Reiniciar la referencia evita detectar el diálogo/cinemática como atasco.
		npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
		npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
		return true
	var destino_variant: Variant = npc.get_meta("actividad_social_destino_global", null)
	if not destino_variant is Vector2:
		_finalizar_actividad_social(npc)
		return false
	if movimiento.rutina_terminada():
		# Una reconstrucción de navegación o una interrupción puede detener la
		# ruta antes de llegar. No consumir el tiempo de actividad hasta alcanzar
		# realmente el punto reservado.
		if npc.global_position.distance_to(destino_variant) > DISTANCIA_LLEGADA:
			var ruta_reanudada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_reanudada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_reanudada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())
			return true
	else:
		var ahora_ms := Time.get_ticks_msec()
		var ultima_posicion_variant: Variant = npc.get_meta(
			"actividad_social_ultima_posicion", npc.global_position
		)
		var ultima_posicion: Vector2 = (
			ultima_posicion_variant if ultima_posicion_variant is Vector2 else npc.global_position
		)
		var ultimo_progreso_ms := int(
			npc.get_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		)
		if npc.global_position.distance_to(ultima_posicion) >= 8.0:
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		elif ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
			var ruta_recalculada := _crear_ruta(npc.global_position, destino_variant)
			if ruta_recalculada.is_empty():
				_finalizar_actividad_social(npc)
				return false
			movimiento.establecer_ruta(ruta_recalculada)
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", ahora_ms)
		return true
	npc.set_meta("rutina_en_transito", false)
	var restante := float(npc.get_meta("actividad_social_tiempo", 5.0)) - maxf(delta, 0.0)
	npc.set_meta("actividad_social_tiempo", restante)
	if restante <= 0.0:
		_finalizar_actividad_social(npc)
	return true


func _finalizar_actividad_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.remove_meta("actividad_social_activa")
	npc.remove_meta("actividad_social_tiempo")
	npc.remove_meta("actividad_social_destino_global")
	npc.remove_meta("actividad_social_ultima_posicion")
	npc.remove_meta("actividad_social_ultimo_progreso_ms")
	npc.remove_meta("acercamiento_social_activo")
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


## Al terminar o cancelar la iniciativa, el NPC retoma su destino canónico
## desde la posición actual, sin perder su horario.
func finalizar_acercamiento_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if not npc.is_alive:
		npc.remove_meta("acercamiento_social_activo")
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")
		var movimiento_muerto := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_muerto != null:
			movimiento_muerto.reanudar_temporalmente()
			movimiento_muerto.detener_por_rutina()
		return
	npc.remove_meta("acercamiento_social_activo")
	# El diálogo ya reanudó el movimiento temporal. Detener primero la ruta
	# de acercamiento evita que sobreviva si falta contexto para restaurar
	# la rutina canónica (por ejemplo, durante una transición de zona).
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	if not is_instance_valid(_world_atmosphere) or not is_instance_valid(_zone_manager):
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres" or not _navegacion_lista():
		return
	var tiempo := _obtener_tiempo_actual()
	if not (tiempo.get("calendario_cargado", false) == true):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	_aplicar_rutina(npc, dia_semana, minutos)


func _navegacion_lista() -> bool:
	return is_instance_valid(_npc_navigation_system) and _npc_navigation_system.esta_lista()


func _crear_ruta(origen: Vector2, destino: Vector2) -> PackedVector2Array:
	if not _navegacion_lista():
		return PackedVector2Array()
	return _npc_navigation_system.crear_ruta(origen, destino)


func _reiniciar_rutas_npc_tras_reconstruccion(celdas_modificadas: Array[Vector2] = []) -> void:
	for npc_variant in _obtener_npcs_torres():
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc.is_alive:
			continue
		if bool(npc.get_meta("acercamiento_social_activo", false)):
			continue
		# Un encuentro social que falló al calcular ruta no tiene ruta activa
		# que pueda intersectar celdas. Si la geometría cambió, liberar su
		# backoff para que el objetivo pruebe de nuevo en el siguiente tick.
		var objetivo_social: Variant = npc.get_meta("npc_objetivo_social", {})
		if (
			not celdas_modificadas.is_empty()
			and objetivo_social is Dictionary
			and not (objetivo_social as Dictionary).is_empty()
			and bool(npc.get_meta("npc_objetivo_social_ruta_fallida", false))
		):
			_limpiar_reintento_objetivo_social(npc)
		var ruta_fallida := bool(npc.get_meta("rutina_ruta_fallida", false))
		var en_transito := bool(npc.get_meta("rutina_en_transito", false))
		if not ruta_fallida and not en_transito:
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento == null:
			continue
		# Los destinos fallidos vuelven a probarse cuando cambia la geometría.
		# Una ruta activa sólo se reinicia si uno de sus waypoints pendientes
		# coincide con una celda que cambió de bloqueada a libre o viceversa.
		if en_transito and not ruta_fallida:
			if not movimiento.rutina_ruta_afectada_por_celdas(celdas_modificadas):
				continue
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		npc.remove_meta("rutina_ultima_posicion_vigilada")
		npc.remove_meta("rutina_ultimo_progreso_ms")
		npc.set_meta("rutina_firma", "")
		if bool(npc.get_meta("actividad_social_activa", false)):
			npc.set_meta("actividad_social_ultima_posicion", npc.global_position)
			npc.set_meta("actividad_social_ultimo_progreso_ms", Time.get_ticks_msec())


func _resolver_rutina_base_y_eventos(
	npc: Creature,
	dia_semana: int,
	minutos: int,
	nombre_para_descanso: String
) -> Dictionary:
	var rutinas_variant: Variant = npc.datos.get("rutinas", [])
	var rutina: Dictionary
	# Elian mantiene la panadería abierta durante la última hora de compras.
	# Es un ajuste local de la simulación: no modifica horarios canónicos en Supabase.
	if nombre_para_descanso == "elian" and rutinas_variant is Array:
		# Sólo se reemplaza el diccionario de cierre; el resto del calendario se comparte en lectura.
		var rutinas_elian: Array = (rutinas_variant as Array).duplicate()
		for indice_rutina in range(rutinas_elian.size()):
			var rutina_variant: Variant = rutinas_elian[indice_rutina]
			if rutina_variant is Dictionary and str(rutina_variant.get("clave", "")) == "cerrar_panaderia":
				var cierre: Dictionary = rutina_variant.duplicate(true)
				cierre["hora_fin"] = "17:00"
				rutinas_elian[indice_rutina] = cierre
		rutinas_variant = rutinas_elian
	# El índice 4 representa el día número 5 del calendario: descanso para
	# todos los NPC con oficio. Los habitantes sin oficio conservan sus rutinas.
	if dia_semana == 4 and (not (npc.get_meta("habitante_sin_oficio", false) == true) or nombre_para_descanso in ["mara", "ivo", "nima"]):
		rutina = _seleccionar_rutina_dia_libre(npc, minutos)
	else:
		rutina = _seleccionar_rutina(rutinas_variant, dia_semana, minutos, npc.get_nombre_visual())

	# La reunión nocturna se añade después como actividad social opcional
	# para grupos disponibles; trabajo, invitaciones y eventos conservan prioridad.
	# Las rutinas de trabajo y los horarios canónicos permanecen intactos.
	# Sólo se matizan los momentos libres con actividades propias.
	rutina = _aplicar_variacion_tiempo_libre(npc, rutina, dia_semana, minutos)

	# Una invitación aceptada ocupa únicamente una franja libre del día acordado.
	var invitacion := _obtener_rutina_invitacion(npc, rutina, minutos)
	if not invitacion.is_empty():
		rutina = invitacion

	# Los acontecimientos comunitarios sólo ocupan horas libres o días de
	# descanso. Nunca desplazan a un NPC de su trabajo, guardia o investigación.
	var evento_comunitario: Dictionary = _obtener_evento_comunitario(dia_semana, minutos)
	if not evento_comunitario.is_empty() and _puede_participar_en_evento(rutina):
		var clave_evento := str(evento_comunitario.get("clave", ""))
		var desplazamiento_evento := _obtener_desplazamiento_evento(
			npc.get_nombre_visual(), clave_evento
		)
		rutina = {
			"clave": clave_evento,
			"ubicacion_clave": "plaza",
			"actividad_clave": str(evento_comunitario.get("actividad", "participar_en_evento")),
			"variacion_posicion": desplazamiento_evento,
			"activo": true
		}
		npc.set_meta("evento_comunitario_actual", clave_evento)
		npc.set_meta("evento_comunitario_datos", evento_comunitario.duplicate(true))
		_notificar_evento_comunitario(evento_comunitario)
	else:
		npc.set_meta("evento_comunitario_actual", "")
		npc.remove_meta("evento_comunitario_datos")

	# El encuentro de tres sólo puede usar tiempo libre que no esté reservado
	# por invitaciones ni acontecimientos comunitarios.
	var encuentro_trio := _obtener_rutina_encuentro_trio(
		npc, dia_semana, minutos, rutina, evento_comunitario
	)
	if not encuentro_trio.is_empty():
		rutina = encuentro_trio

	return {
		"rutinas": rutinas_variant,
		"rutina": rutina,
		"evento_comunitario": evento_comunitario
	}


func _aplicar_rutina(npc: Creature, dia_semana: int, minutos: int) -> void:
	# La conversación con el jugador congela la agenda completa, no sólo el
	# movimiento. Evita que un cambio de horario saque al NPC de su tarea
	# mientras el diálogo sigue abierto.
	if npc.get_meta("dialogo_rutina_pausada", false):
		return
	var horario_nocturno := NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)
	if horario_nocturno and ((npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true)):
		# Cancela acercamientos y charlas iniciadas antes de la hora de dormir.
		_finalizar_actividad_social(npc)
	elif (npc.get_meta("acercamiento_social_activo", false) == true) or (npc.get_meta("actividad_social_activa", false) == true):
		return
	var nombre_para_descanso := npc.get_nombre_visual().strip_edges().to_lower()
	var hogar_respaldo := obtener_clave_hogar(nombre_para_descanso, "plaza")
	var seleccion_rutina := _resolver_rutina_base_y_eventos(
		npc, dia_semana, minutos, nombre_para_descanso
	)
	var rutinas_variant: Variant = seleccion_rutina.get("rutinas", [])
	var rutina: Dictionary = seleccion_rutina.get("rutina", {})
	var evento_comunitario: Dictionary = seleccion_rutina.get("evento_comunitario", {})

	# En horario comercial, algunos vecinos cubren puestos por turnos.
	# Los trabajos esenciales y los eventos comunitarios conservan prioridad.
	rutina = _aplicar_turno_comercio_rotativo(npc, rutina, dia_semana, minutos)

	var nombre_npc := nombre_para_descanso
	if nombre_npc in ["abel", "liam"] and (not rutinas_variant is Array or (rutinas_variant as Array).is_empty()) and dia_semana != 4:
		rutina = _seleccionar_rutina_respaldo_castillo(minutos)

	# Prioridad nocturna global: ninguna rutina de ocio, evento comunitario,
	# invitación o encuentro puede concentrar habitantes en la plaza/castillo.
	# Cada NPC vuelve a su hogar para dormir; los turnos laborales explícitos
	# se mantienen únicamente si están marcados como trabajo/guardia.
	if horario_nocturno:
		var actividad_previa := str(rutina.get("actividad_clave", "")).strip_edges().to_lower()
		var es_turno_esencial := (
			actividad_previa.contains("trabaj")
			or actividad_previa.contains("guard")
			or actividad_previa.contains("vigilar")
			or actividad_previa.contains("investig")
		)
		if not es_turno_esencial:
			var hogar_nocturno := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
			if not POSICIONES.has(hogar_nocturno):
				hogar_nocturno = hogar_respaldo
			rutina = {
				"clave": "dormir_en_hogar",
				"ubicacion_clave": hogar_nocturno,
				"actividad_clave": "dormir"
			}
			npc.set_meta("evento_comunitario_actual", "")
			npc.remove_meta("evento_comunitario_datos")

	# Las reuniones nocturnas automáticas están desactivadas: al llegar la noche,
	# los habitantes libres deben regresar a sus hogares para dormir.

	var ubicacion_respaldo := str(npc.datos.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	var hogar := str(npc.datos.get("hogar_clave", hogar_respaldo)).strip_edges().to_lower()
	if not POSICIONES.has(hogar):
		hogar = hogar_respaldo
	var esta_en_horario := not rutina.is_empty()
	if rutinas_variant is Array and (rutinas_variant as Array).is_empty() and nombre_npc not in ["abel", "liam"] and dia_semana != 4:
		var firma_aviso := "rutinas_vacias:" + nombre_npc
		if str(npc.get_meta("rutina_error_firma", "")) != firma_aviso:
			push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no recibió rutinas desde WorldData; ubicación de trabajo=" + ubicacion_respaldo + ". No se confundirá ese campo con su hogar.")
			npc.set_meta("rutina_error_firma", firma_aviso)
	var clave_rutina := str(rutina.get("clave", "regreso_hogar")).strip_edges()
	if clave_rutina != "reunion_nocturna_castillo":
		for clave_social_castillo in [
			"grupo_social_castillo_id", "grupo_social_castillo_nombres",
			"puesto_social_castillo", "reunion_castillo_fase",
			"reunion_castillo_firma_asistentes", "reunion_castillo_dia"
		]:
			npc.remove_meta(clave_social_castillo)
	var ubicacion := str(rutina.get("ubicacion_clave", hogar)).strip_edges().to_lower()
	var actividad := str(rutina.get("actividad_clave", "volver_a_casa" if not esta_en_horario else "descansar")).strip_edges()
	if actividad.is_empty():
		actividad = "descansar"
	# Cuando termina el horario y no hay una actividad especial, cada habitante
	# regresa a su hogar al comenzar la noche. Las reuniones, invitaciones y
	# turnos activos conservan prioridad porque ya producen una rutina propia.
	if not esta_en_horario and horario_nocturno:
		clave_rutina = "dormir_en_hogar"
		ubicacion = hogar
		actividad = "dormir"
	# Ivo sólo va a comprar pan si Elian tiene turno en la panadería en
	# este mismo tramo. Si no coincide, aprovecha ese rato en la plaza.
	if nombre_npc == "ivo" and ubicacion == "panaderia" and not _el_npc_tiene_rutina_en_ubicacion("elian", "panaderia", dia_semana, minutos):
		clave_rutina = "ivo_paseo_sin_panadero"
		ubicacion = "plaza"
		actividad = "pasear_y_saludar"
		rutina["actividad_clave"] = actividad
		rutina["variacion_posicion"] = Vector2(18.0, 132.0)

	# Conserva la actividad relevante para los diálogos de la reunión nocturna.
	var tiempo_resumen: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	_actualizar_resumen_diario_reunion(npc, tiempo_resumen, clave_rutina, actividad, ubicacion)

	if ubicacion.is_empty() or ubicacion == "null" or not POSICIONES.has(ubicacion):
		ubicacion = hogar

	var contexto_clima := _ajustar_rutina_por_clima(
		npc, clave_rutina, ubicacion, actividad, hogar, esta_en_horario
	)
	clave_rutina = str(contexto_clima.get("clave_rutina", clave_rutina))
	ubicacion = str(contexto_clima.get("ubicacion", ubicacion))
	actividad = str(contexto_clima.get("actividad", actividad))
	esta_en_horario = bool(contexto_clima.get("esta_en_horario", esta_en_horario))

	var firma_anterior := str(npc.get_meta("rutina_firma", ""))
	var firma_diagnostico := str(npc.get_meta("rutina_diagnostico", ""))
	var diagnostico_actual := "%s|%s|%s|%d" % [clave_rutina, ubicacion, actividad, dia_semana]
	if firma_diagnostico != diagnostico_actual:
		npc.set_meta("rutina_diagnostico", diagnostico_actual)
	var variacion_posicion: Vector2 = rutina.get("variacion_posicion", Vector2.ZERO)
	var firma_nueva := clave_rutina + "|" + ubicacion + "|" + actividad + "|" + str(variacion_posicion)
	if firma_anterior != firma_nueva:
		if not _esperar_desfase_cambio_rutina(npc, firma_nueva):
			return
		npc.remove_meta("rutina_destino_alcanzado")
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.remove_meta("rutina_paseo_exterior_siguiente")
		_limpiar_reintentos_ruta(npc)
	var edificio_variant: Variant = ENTRADAS_INTERIORES.get(ubicacion, {})
	var edificio: Dictionary = edificio_variant if edificio_variant is Dictionary else {}
	var edificio_id := str(edificio.get("id", ""))
	var esta_dentro: bool = npc.get_meta("rutina_en_edificio", false) == true
	var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))

	# Si cambió de destino mientras estaba dentro, sale desde la puerta antes
	# de comenzar la nueva ruta. El nodo sigue siendo la misma instancia.
	if esta_dentro and edificio_id != edificio_actual:
		_salir_de_edificio_para_cambiar_rutina(npc, edificio_actual)

	# Si la actividad cambia pero sigue en el mismo edificio, permanece dentro.
	# Durante la reunión nocturna, además rota entre pequeños grupos del salón.
	if esta_dentro and edificio_id == edificio_actual:
		_actualizar_rutina_interior(npc, edificio_actual, minutos, actividad)
		npc.set_meta("actividad_actual", actividad)
		_actualizar_animacion_actividad_interior(npc)
		if clave_rutina == "reunion_nocturna_castillo":
			_actualizar_movimiento_reunion_castillo(npc, minutos)
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
			npc.set_meta("rutina_en_transito", false)
			npc.remove_meta("viajando")
		else:
			npc.datos["actividad_actual"] = actividad
		npc.set_meta("rutina_firma", firma_nueva)
		npc.set_meta("rutina_actual", clave_rutina)
		npc.set_meta("rutina_ubicacion", ubicacion)
		npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
		npc.set_meta("rutina_edificio_objetivo", edificio_id)
		return

	if firma_anterior == firma_nueva:
		_actualizar_ruta_existente(
			npc, firma_nueva, ubicacion, edificio, edificio_id, esta_dentro
		)
		return
	var destino_local := _resolver_destino_rutina_local_actual(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	var destino_global := _zona.to_global(destino_local)
	if clave_rutina.begins_with("encuentro_trio_"):
		npc.remove_meta("rutina_paseo_exterior_activo")
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 7 + posmod(hash(npc.get_nombre_visual()), 5), 1440))
	if ubicacion == "plaza":
		npc.set_meta("rutina_ancla_ocio", destino_global)
	else:
		npc.remove_meta("rutina_ancla_ocio")
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		push_warning("NPCScheduleSystem: " + npc.get_nombre_visual() + " no tiene CreatureMovement.")
		return

	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		var ruta := _crear_ruta(npc.global_position, destino_global)
		npc.set_meta("rutina_destino_global", destino_global)
		if ruta.is_empty():
			if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
				push_warning("NPCScheduleSystem: no se encontró una ruta transitable para " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará.")
				npc.set_meta("rutina_error_firma", firma_nueva)
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_firma", firma_nueva)
			_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
			npc.set_meta("rutina_en_transito", false)
			return
		npc.set_meta("rutina_error_firma", "")
		npc.set_meta("rutina_ruta_fallida", false)
		npc.remove_meta("rutina_ruta_reintento_ms")
		npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
		npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
		movimiento.establecer_ruta(ruta)
		npc.set_meta("rutina_en_transito", true)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)

	npc.set_meta("rutina_firma", firma_nueva)
	npc.set_meta("rutina_actual", clave_rutina)
	npc.set_meta("rutina_ubicacion", ubicacion)
	npc.set_meta("rutina_destino_es_edificio", not edificio_id.is_empty())
	npc.set_meta("rutina_edificio_objetivo", edificio_id)
	npc.datos["actividad_actual"] = actividad
	# La observación se intenta después de resolver el desplazamiento y actualizar
	# la rutina; así sólo cuenta cuando el NPC ya llegó al punto del evento.
	if (
		not evento_comunitario.is_empty()
		and str(rutina.get("clave", "")) == str(evento_comunitario.get("clave", ""))
	):
		_registrar_observacion_evento_comunitario(npc, evento_comunitario)




## Ajusta actividades exteriores y refugios según el clima actual.
func _ajustar_rutina_por_clima(
	npc: Creature,
	clave_rutina: String,
	ubicacion: String,
	actividad: String,
	hogar: String,
	esta_en_horario: bool
) -> Dictionary:
	# Los NPC que ya están dentro o cuyo trabajo ocurre en un edificio continúan allí.
	var clima_lluvioso := _esta_lloviendo_en_posicion(npc.global_position)
	var esta_en_edificio: bool = npc.get_meta("rutina_en_edificio", false) == true
	if not clima_lluvioso:
		npc.remove_meta("refugio_lluvia_clave")
		npc.remove_meta("reaccion_climatica")
	elif esta_en_edificio and clave_rutina != "reunion_nocturna_castillo":
		# Si ya encontró techo, permanece allí mientras siga lloviendo,
		# aunque su horario habitual indique una actividad exterior.
		var edificio_actual_meta := str(npc.get_meta("rutina_edificio_id", ""))
		for clave_refugio_variant in ENTRADAS_INTERIORES:
			var entrada_refugio: Dictionary = ENTRADAS_INTERIORES[clave_refugio_variant]
			if str(entrada_refugio.get("id", "")) == edificio_actual_meta:
				ubicacion = str(clave_refugio_variant)
				actividad = "resguardarse_de_la_lluvia"
				clave_rutina = "refugio_lluvia"
				esta_en_horario = true
				npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
				break
	elif clave_rutina != "reunion_nocturna_castillo" and not ENTRADAS_INTERIORES.has(ubicacion):
		var refugio_guardado := str(npc.get_meta("refugio_lluvia_clave", "")).strip_edges()
		var refugio := refugio_guardado if ENTRADAS_INTERIORES.has(refugio_guardado) else _seleccionar_refugio_lluvia(npc, hogar)
		if not refugio.is_empty():
			npc.set_meta("refugio_lluvia_clave", refugio)
			npc.set_meta("reaccion_climatica", "resguardarse_de_la_lluvia")
			ubicacion = refugio
			actividad = "resguardarse_de_la_lluvia"
			clave_rutina = "refugio_lluvia"
			esta_en_horario = true
	return {
		"clave_rutina": clave_rutina,
		"ubicacion": ubicacion,
		"actividad": actividad,
		"esta_en_horario": esta_en_horario
	}


func _actualizar_ruta_existente(
	npc: Creature,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String,
	esta_dentro: bool
) -> void:
	if esta_dentro:
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return

	if movimiento.rutina_terminada():
		_resolver_llegada_rutina(npc, movimiento, edificio_id)
	elif movimiento.rutina_en_ejecucion():
		_vigilar_progreso_ruta_npc(npc, movimiento, firma_nueva, ubicacion)
	else:
		_reintentar_ruta_existente(
			npc, movimiento, firma_nueva, ubicacion, edificio, edificio_id
		)


func _resolver_llegada_rutina(
	npc: Creature,
	movimiento: CreatureMovement,
	edificio_id: String
) -> void:
	var destino: Variant = npc.get_meta("rutina_destino_global", null)
	if ha_llegado_a_destino(npc.global_position, destino):
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	# En exteriores basta con alcanzar el umbral; no recalcular AStar para
	# perseguir un punto exacto que ya está dentro de la tolerancia.
	movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_destino_alcanzado", true)
	_limpiar_reintentos_ruta(npc)
	for clave in [
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados"
	]:
		npc.remove_meta(clave)


func _vigilar_progreso_ruta_npc(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String
) -> void:
	npc.set_meta("rutina_en_transito", true)
	var movimiento_bloqueado: bool = (
		npc.get_meta("conversacion_npc_bloqueada", false) == true
		or npc.get_meta("dialogo_rutina_pausada", false) == true
		or npc.get_meta("_conversacion_ambiental_activa", false) == true
		or npc.get_meta("cinematica_npc_activa", false) == true
	)
	var ahora_ms := Time.get_ticks_msec()
	if movimiento_bloqueado:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return

	var cediendo_paso: bool = npc.get_meta("rutina_cediendo_paso", false) == true
	var inicio_cesion_ms := int(npc.get_meta("rutina_cediendo_paso_desde_ms", ahora_ms))
	if cediendo_paso and ahora_ms - inicio_cesion_ms < 4500:
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		return
	if cediendo_paso:
		npc.remove_meta("rutina_cediendo_paso")
		npc.remove_meta("rutina_cediendo_paso_desde_ms")

	var ultima_posicion_variant: Variant = npc.get_meta(
		"rutina_ultima_posicion_vigilada", npc.global_position
	)
	var ultima_posicion: Vector2 = (
		ultima_posicion_variant
		if ultima_posicion_variant is Vector2
		else npc.global_position
	)
	var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", ahora_ms))
	if ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms
	):
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		_programar_reintento_ruta(npc, ahora_ms, firma_nueva)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)
		if str(npc.get_meta("rutina_atasco_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: ruta bloqueada para "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se recalculará."
			)
			npc.set_meta("rutina_atasco_firma", firma_nueva)
	elif npc.global_position.distance_to(ultima_posicion) >= 8.0:
		_limpiar_reintentos_ruta(npc)
		_actualizar_marca_progreso_ruta(npc, ahora_ms)

	# Mantener el cuerpo activo permite reanudar tras diálogos y transiciones.
	npc.set_process(true)
	npc.set_physics_process(true)


func _actualizar_marca_progreso_ruta(npc: Creature, ahora_ms: int) -> void:
	npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
	npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)


func _reintentar_ruta_existente(
	npc: Creature,
	movimiento: CreatureMovement,
	firma_nueva: String,
	ubicacion: String,
	edificio: Dictionary,
	edificio_id: String
) -> void:
	var ruta_fallida: bool = npc.get_meta("rutina_ruta_fallida", false) == true
	var reintentos_agotados: bool = npc.get_meta("rutina_ruta_reintentos_agotados", false) == true
	var reintento_en := int(npc.get_meta("rutina_ruta_reintento_ms", 0))
	if ruta_fallida and reintentos_agotados:
		_reconsiderar_destino_ocio_fallido(npc)
		return
	if ruta_fallida and Time.get_ticks_msec() < reintento_en:
		return

	var destino_guardado: Variant = npc.get_meta("rutina_destino_global", null)
	var destino_reintento: Vector2 = (
		edificio.get("pos", POSICIONES[ubicacion]) + Vector2(0.0, 28.0)
	)
	var destino_respaldo := _zona.to_global(destino_reintento)
	var destino_global := resolver_destino_reintento(destino_guardado, destino_respaldo)
	if npc.global_position.distance_to(destino_global) <= DISTANCIA_LLEGADA:
		npc.set_meta("rutina_en_transito", false)
		_limpiar_reintentos_ruta(npc)
		if not edificio_id.is_empty():
			_marcar_npc_dentro_edificio(npc, edificio_id)
		return

	var ruta := _crear_ruta(npc.global_position, destino_global)
	if ruta.is_empty():
		_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
		if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
			push_warning(
				"NPCScheduleSystem: no se pudo reanudar la ruta de "
				+ npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará."
			)
			npc.set_meta("rutina_error_firma", firma_nueva)
		return

	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_ruta_fallida", false)
	npc.remove_meta("rutina_ruta_reintento_ms")
	_actualizar_marca_progreso_ruta(npc, Time.get_ticks_msec())
	npc.set_meta("rutina_error_firma", "")


func _reconsiderar_destino_ocio_fallido(npc: Creature) -> void:
	var clave_rutina := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	var es_ocio := clave_rutina.begins_with("ocio_") or clave_rutina.begins_with("dia_libre")
	var actividad := str(npc.get_meta("npc_mind_actividad", "")).strip_edges()
	var destino := str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
	var decision_key := str(npc.get_meta("npc_mind_decision_key", ""))
	if not es_ocio or actividad.is_empty() or destino.is_empty() or decision_key.is_empty():
		return

	var ya_registrado := (
		str(npc.get_meta("npc_mind_ocio_destino_fallido", "")) == destino
		and str(npc.get_meta("npc_mind_ocio_destino_fallido_key", "")) == decision_key
	)
	if ya_registrado:
		return
	npc.set_meta("npc_mind_ocio_destino_fallido", destino)
	npc.set_meta("npc_mind_ocio_destino_fallido_key", decision_key)
	npc.set_meta("npc_mind_reconsideracion_pendiente", true)


## Resuelve el punto local de llegada sin modificar la rutina ni al NPC.
## Las posiciones de puerta y plaza se mantienen estables entre actualizaciones.
static func _resolver_destino_rutina_local(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino_local: Vector2 = obtener_destino_local_ubicacion(ubicacion)
	var hogar_variant: Variant = npc.datos.get("posicion_hogar_local", null)
	if not esta_en_horario and hogar_variant is Vector2:
		destino_local = hogar_variant
	elif not str(edificio.get("id", "")).is_empty():
		# Mantener la misma coordenada que la validación de alcanzabilidad.
		destino_local = obtener_destino_local_ubicacion(ubicacion)

	if ubicacion != "plaza":
		return destino_local
	var posicion_absoluta_variant: Variant = rutina.get("posicion_absoluta_plaza", null)
	if posicion_absoluta_variant is Vector2:
		return posicion_absoluta_variant

	var nombre_plaza := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_plaza: Vector2
	if POSICIONES_PLAZA.has(nombre_plaza):
		posicion_plaza = POSICIONES_PLAZA[nombre_plaza]
	else:
		# Los NPC adicionales se distribuyen alrededor del perímetro.
		var indice_perimetro := posmod(hash(nombre_plaza), 12)
		var angulo_perimetro := TAU * float(indice_perimetro) / 12.0
		posicion_plaza = Vector2(cos(angulo_perimetro) * 118.0, sin(angulo_perimetro) * 118.0)
	return destino_local + posicion_plaza + variacion_posicion


## Variante de runtime: la escena de Torres es la fuente de verdad de las puertas.
func _resolver_destino_rutina_local_actual(
	npc: Creature,
	rutina: Dictionary,
	ubicacion: String,
	esta_en_horario: bool,
	edificio: Dictionary,
	variacion_posicion: Vector2
) -> Vector2:
	var destino := _resolver_destino_rutina_local(
		npc, rutina, ubicacion, esta_en_horario, edificio, variacion_posicion
	)
	if ubicacion == "plaza" or not is_instance_valid(_zona):
		return destino
	if _zona.has_method("obtener_destino_rutina_local"):
		var destino_escena: Variant = _zona.call("obtener_destino_rutina_local", ubicacion)
		if destino_escena is Vector2 and destino_escena != Vector2.ZERO:
			return destino_escena
	return destino


## Las comidas sólo usan sillas/asientos que formen parte de un comedor real.
## Se calcula al elegir puesto (no por frame) y se reutiliza el mobiliario existente.
static func _es_actividad_comida(actividad: String) -> bool:
	return NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(actividad)


static func _obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_asientos_junto_a_mesa(contenedor)


static func _obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	return NPC_SCHEDULE_FURNITURE_RULES.obtener_muebles_por_tokens(contenedor, tokens)


## Devuelve al exterior un NPC cuando su siguiente rutina apunta a otro edificio.
## Conserva el estado de interior activo: si el jugador sigue dentro, el NPC permanece oculto.
func _salir_de_edificio_para_cambiar_rutina(npc: Creature, edificio_actual: String) -> void:
	_detener_animacion_actividad_interior(npc)
	# La salida por cambio de horario invalida cualquier actividad, reserva o
	# ruta interior, aunque el indicador principal se haya perdido antes.
	_detener_paseo_interior(npc, true)
	for clave_ruta in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms"
	]:
		npc.remove_meta(clave_ruta)
	if is_instance_valid(_zona) and _zona.has_method("sacar_npc_del_interior"):
		_zona.call("sacar_npc_del_interior", npc)
	if (
		is_instance_valid(_zona)
		and not (_zona.get("_interior_activo") == true)
		and _zona.has_method("restaurar_colision_npc")
	):
		_zona.call("restaurar_colision_npc", npc)
	# ReinoTorres ya devuelve al NPC a la posición exacta de su puerta.
	# No recalcularla aquí: el catálogo de puertas del mundo es la fuente única.
	npc.set_meta("rutina_en_edificio", false)
	npc.set_meta("rutina_edificio_id", "")
	npc.visible = not (is_instance_valid(_zona) and (_zona.get("_interior_activo") == true))


## Conserva la última actividad significativa para los recuerdos de la reunión.
func _actualizar_resumen_diario_reunion(
	npc: Creature,
	tiempo: Dictionary,
	clave_rutina: String,
	actividad: String,
	ubicacion: String
) -> void:
	var dia_resumen := "%s:%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	if str(npc.get_meta("resumen_dia_reunion_clave", "")) != dia_resumen:
		npc.set_meta("resumen_dia_reunion_clave", dia_resumen)
		npc.set_meta("resumen_dia_reunion_actividad", "")
		npc.set_meta("resumen_dia_reunion_rutina", "")
		npc.set_meta("resumen_dia_reunion_ubicacion", "")
	if clave_rutina != "reunion_nocturna_castillo":
		var actividad_resumen := actividad.strip_edges().to_lower()
		var es_descanso := (
			actividad_resumen.is_empty()
			or actividad_resumen.contains("descans")
			or actividad_resumen.contains("dorm")
			or actividad_resumen.contains("volver")
		)
		if not es_descanso:
			npc.set_meta("resumen_dia_reunion_actividad", actividad)
			npc.set_meta("resumen_dia_reunion_rutina", clave_rutina)
			npc.set_meta("resumen_dia_reunion_ubicacion", ubicacion)
	elif str(npc.get_meta("resumen_dia_reunion_actividad", "")).strip_edges().is_empty():
		npc.set_meta("resumen_dia_reunion_actividad", str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))))
		npc.set_meta("resumen_dia_reunion_rutina", str(npc.get_meta("rutina_actual", "")))
		npc.set_meta("resumen_dia_reunion_ubicacion", str(npc.get_meta("rutina_ubicacion", "")))


## Delega la distribución de asistentes en el servicio social del castillo.
func _actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	_servicio_reunion_castillo().call("actualizar_movimiento_reunion_castillo", npc, minutos)


func _formar_grupos_sociales_castillo(habitantes: Array[Creature]) -> Array:
	var grupos_variant: Variant = _servicio_reunion_castillo().call("formar_grupos_sociales", habitantes)
	return grupos_variant as Array if grupos_variant is Array else []


func _puntuacion_vinculo_castillo(a: Creature, b: Creature) -> float:
	return float(_servicio_reunion_castillo().call("puntuacion_vinculo", a, b))


func _esta_lloviendo_en_posicion(posicion: Vector2) -> bool:
	if not is_instance_valid(_world_atmosphere):
		return false
	var sistema := _world_atmosphere.get_node_or_null("ClimateSystem")
	if sistema == null or not sistema.has_method("obtener_estado_para_posicion"):
		return false
	var estado_variant: Variant = sistema.call("obtener_estado_para_posicion", posicion, "")
	if not estado_variant is Dictionary:
		return false
	var clima_variant: Variant = (estado_variant as Dictionary).get("clima", {})
	if not clima_variant is Dictionary:
		return false
	var clima := clima_variant as Dictionary
	var tipo := str(clima.get("tipo", "despejado"))
	return tipo in ["lluvia", "tormenta"] and float(clima.get("precipitacion", 0.0)) >= 0.18


func _seleccionar_refugio_lluvia(npc: Creature, hogar: String) -> String:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return ""
	var mejor_clave := ""
	var mejor_puntuacion := INF
	for clave_variant in ENTRADAS_INTERIORES.keys():
		var clave := str(clave_variant)
		var entrada_variant: Variant = ENTRADAS_INTERIORES.get(clave, {})
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var posicion_local: Vector2 = entrada.get("pos", Vector2.ZERO)
		var distancia := npc.global_position.distance_to(_zona.to_global(posicion_local + Vector2(0.0, 28.0)))
		# Su propia casa tiene preferencia moderada, sin obligarlo a cruzar
		# todo el pueblo cuando hay un refugio cercano.
		var puntuacion := distancia * (0.78 if clave == hogar else 1.0)
		if puntuacion < mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor_clave = clave
	return mejor_clave


func _registrar_compra_habitante(npc: Creature, edificio_id: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_compra_habitante(npc, edificio_id)
func _registrar_nomina_diaria_npc(npc: Creature) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_nomina_diaria_npc(npc)
func _registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_consumo_pan_habitante(npc, edificio_id, actividad)
func _el_npc_tiene_rutina_en_ubicacion(nombre_buscado: String, ubicacion_buscada: String, _dia_semana: int, _minutos: int) -> bool:
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato.get_nombre_visual().strip_edges().to_lower() != nombre_buscado:
			continue
		# Para sincronizar una compra compartida exigimos presencia física,
		# no basta con que el horario diga que el NPC va camino al local.
		return (candidato.get_meta("rutina_en_edificio", false) == true) and str(candidato.get_meta("rutina_edificio_id", "")) == ubicacion_buscada
	return false


func _buscar_npc_por_nombre(nombre_buscado: String) -> Creature:
	for candidato_variant in _obtener_npcs_torres():
		if candidato_variant is Creature and npc_en_arbol_y_no_eliminado(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.is_alive and candidato.get_nombre_visual().strip_edges().to_lower() == nombre_buscado:
				return candidato
	return null


## Cuando Ivo y Elian coinciden realmente dentro de la panadería, se anima
## una interacción ambiental discreta. No se crea ninguna copia ni se fuerza
## a ninguno a cambiar su horario.
## Reunión ocasional de Mara, Ivo y Nima. Sólo ocurre cuando la historia y
## los tres vínculos individuales ya justifican que compartan tiempo.
func _obtener_rutina_encuentro_trio(
	npc_actual: Creature,
	dia_semana: int,
	minutos: int,
	rutina_actual: Dictionary,
	evento_comunitario: Dictionary
) -> Dictionary:
	if minutos < 1020 or minutos >= 1140 or not is_instance_valid(_relationship_system):
		return {}
	if not evento_comunitario.is_empty():
		return {}
	var nombres: Array[String] = ["mara", "ivo", "nima"]
	if npc_actual.get_nombre_visual().strip_edges().to_lower() not in nombres:
		return {}
	var progreso: Dictionary = {}
	if GameState.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_variant is Dictionary:
			progreso = progreso_variant
	# Resuelve los tres participantes en un solo recorrido del grupo.
	# Se conserva el primer NPC válido encontrado para cada nombre, igual que
	# _buscar_npc_por_nombre(), y después se valida su estado de vida.
	var participantes: Dictionary = {}
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato in nombres and not participantes.has(nombre_candidato):
			participantes[nombre_candidato] = candidato
	for nombre in nombres:
		var participante: Creature = participantes.get(nombre) as Creature
		if not is_instance_valid(participante) or not participante.is_alive:
			return {}
	var pares: Array[Array] = [["mara", "ivo"], ["mara", "nima"], ["ivo", "nima"]]
	var relaciones: Array[Dictionary] = []
	for par in pares:
		var a := participantes[str(par[0])] as Creature
		var b := participantes[str(par[1])] as Creature
		relaciones.append(_relationship_system.obtener_relacion_entre_npc(
			a.get_personaje_game_id(), b.get_personaje_game_id()
		))
	if not NPC_SCHEDULE_RULES.cumple_requisitos_encuentro_trio(progreso, relaciones):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	var anio := int(tiempo.get("anio", 0))
	var semana := int((int(tiempo.get("dia", 1)) - 1) / 5)
	# Busca primero los días en que los tres tienen tiempo libre real. Luego
	# elige uno de forma estable para esa semana, sin interrumpir sus oficios.
	var dias_disponibles: Array[int] = []
	for dia_candidato in range(5):
		# El quinto día ya tiene mercado y comida comunitaria en esta franja;
		# no se debe elegir como fecha para una reunión privada del trío.
		if dia_candidato == 4:
			continue
		var todos_libres := true
		for nombre in nombres:
			var participante := participantes[nombre] as Creature
			var base: Dictionary
			var lista: Variant = participante.datos.get("rutinas", [])
			base = _seleccionar_rutina(lista, dia_candidato, minutos, participante.get_nombre_visual())
			if not _puede_participar_en_evento(base):
				todos_libres = false
				break
		if todos_libres:
			dias_disponibles.append(dia_candidato)
	if dias_disponibles.is_empty():
		return {}
	var indice_dia := posmod(hash("mara_ivo_nima|" + str(anio) + "|" + str(semana)), dias_disponibles.size())
	var dia_elegido := dias_disponibles[indice_dia]
	if dia_semana != dia_elegido or not _puede_participar_en_evento(rutina_actual):
		return {}
	# Comprueba las invitaciones de los tres sin aplicar efectos secundarios.
	# La evaluación de disponibilidad no debe caducar ni guardar invitaciones.
	for nombre in nombres:
		var participante := participantes[nombre] as Creature
		var resultado_invitacion := _evaluar_invitacion_personaje(
			participante.get_personaje_game_id().strip_edges(),
			anio,
			int(tiempo.get("dia", 1)),
			minutos
		)
		var evaluacion_invitacion: Dictionary = resultado_invitacion.get("evaluacion", {})
		if (evaluacion_invitacion.get("activa", false) == true):
			return {}
	var posiciones: Dictionary = {
		"mara": Vector2(-42.0, 18.0),
		"ivo": Vector2(42.0, 18.0),
		"nima": Vector2(0.0, -32.0)
	}
	var posicion: Vector2 = posiciones[npc_actual.get_nombre_visual().strip_edges().to_lower()]
	return {
		"clave": "encuentro_trio_mara_ivo_nima",
		"ubicacion_clave": "plaza",
		"actividad_clave": "reunirse_con_amigos",
		"posicion_absoluta_plaza": posicion,
		"activo": true
	}


## Escalona los cambios de horario para que los habitantes no salgan todos a la vez.
func _esperar_desfase_cambio_rutina(npc: Creature, firma: String) -> bool:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var dias_por_anio := maxi(1, int(_world_atmosphere.dias_por_anio)) if is_instance_valid(_world_atmosphere) else 365
	var dia_global := int(tiempo.get("anio", 0)) * dias_por_anio + int(tiempo.get("dia", 1))
	var minuto_global := dia_global * 1440 + int(tiempo.get("hora_del_dia", 0.0) * 60.0)
	var firma_pendiente := str(npc.get_meta("rutina_cambio_pendiente", ""))
	if firma_pendiente != firma:
		npc.set_meta("rutina_cambio_pendiente", firma)
		npc.set_meta("rutina_cambio_inicio", minuto_global)
	var id := npc.get_personaje_game_id().strip_edges()
	if id.is_empty():
		id = npc.get_nombre_visual().strip_edges().to_lower()
	var espera := posmod(hash(id + "|" + firma), 9)
	var inicio := int(npc.get_meta("rutina_cambio_inicio", minuto_global))
	if minuto_global - inicio < espera:
		return false
	npc.remove_meta("rutina_cambio_pendiente")
	npc.remove_meta("rutina_cambio_inicio")
	return true


## Compatibilidad: la regla pura vive en NPCScheduleRules.
## Se conserva este punto de entrada para consumidores existentes.
static func obtener_preferencias_mueble_actividad(actividad: String) -> Array[String]:
	return NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)


## Detiene un paseo interior y limpia sólo el estado que deja de ser válido.
## Al cambiar de edificio también descarta el siguiente horario del paseo.
## Una reubicación al reconstruir un interior invalida las rutas y los puestos
## calculados en la geometría anterior. La agenda elegirá un puesto nuevo.
static func normalizar_npc_tras_reubicacion_interior(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween") if npc.has_meta("animacion_actividad_interior_tween") else null
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion") if npc.has_meta("animacion_actividad_interior_posicion") else null
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala") if npc.has_meta("animacion_actividad_interior_escala") else null
		var rotacion: Variant = npc.get_meta("animacion_actividad_interior_rotacion") if npc.has_meta("animacion_actividad_interior_rotacion") else null
		if posicion is Vector2:
			sprite.position = posicion
		if escala is Vector2:
			sprite.scale = escala
		if rotacion is float or rotacion is int:
			sprite.rotation = float(rotacion)
	for clave in [
		"rutina_paseo_interior_activo",
		"rutina_paseo_interior_actividad",
		"rutina_paseo_interior_siguiente",
		"rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_inicio_minuto",
		"rutina_puesto_interior_duracion_minutos",
		"rutina_puesto_interior_mueble_posicion",
		"rutina_puesto_interior_ultima_posicion",
		"rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_destino_global",
		"rutina_en_transito",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_reintentos_agotados",
		"rutina_ruta_fallida",
		"animacion_actividad_interior_activa",
		"animacion_actividad_interior_clave",
		"animacion_actividad_interior_posicion",
		"animacion_actividad_interior_rotacion",
		"animacion_actividad_interior_escala",
		"animacion_actividad_interior_tween"
	]:
		npc.remove_meta(clave)
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")


func _detener_paseo_interior(npc: Creature, limpiar_siguiente: bool = false) -> void:
	if not is_instance_valid(npc):
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.remove_meta("rutina_paseo_interior_activo")
	npc.remove_meta("rutina_paseo_interior_actividad")
	npc.remove_meta("rutina_puesto_interior_reservado")
	npc.remove_meta("rutina_puesto_interior_en_uso")
	npc.remove_meta("rutina_puesto_interior_inicio_minuto")
	npc.remove_meta("rutina_puesto_interior_duracion_minutos")
	npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.remove_meta("rutina_puesto_interior_ultima_posicion")
	npc.remove_meta("rutina_puesto_interior_ultimo_progreso_ms")
	if limpiar_siguiente:
		npc.remove_meta("rutina_paseo_interior_siguiente")
	npc.set_meta("rutina_en_transito", false)


## Pequeños recorridos dentro del edificio: los NPC no quedan congelados
## durante toda una franja horaria. Se activan sólo al abrir ese interior.
func _servicio_objetivos_sociales() -> RefCounted:
	if not is_instance_valid(_social_objective_service):
		_social_objective_service = NPC_SOCIAL_OBJECTIVE_SERVICE_SCRIPT.new()
		_social_objective_service.call(
			"configurar",
			_relationship_system,
			{
				"obtener_mind": Callable(self, "_obtener_mind_objetivos_sociales"),
				"obtener_npcs": Callable(self, "_obtener_npcs_torres"),
				"fecha_actual": Callable(self, "_clave_fecha_actual"),
				"crear_ruta": Callable(self, "_crear_ruta"),
				"programar_reintento": Callable(self, "_programar_reintento_objetivo_social"),
				"limpiar_reintento": Callable(self, "_limpiar_reintento_objetivo_social"),
				"npc_en_arbol": Callable(self, "_npc_en_arbol_objetivos_sociales"),
				"actividad_social_bloqueada": Callable(self, "_actividad_social_bloqueada_objetivos_sociales"),
				"rutina_permite": Callable(self, "_rutina_permite_objetivos_sociales"),
				"ruta_sin_progreso": Callable(self, "_ruta_sin_progreso_objetivos_sociales"),
				"obtener_sistema_conversaciones": Callable(self, "_obtener_sistema_conversaciones_objetivos_sociales")
			}
		)
	return _social_objective_service


func _obtener_mind_objetivos_sociales() -> Node:
	return get_node_or_null("/root/NPCMind")


func _npc_en_arbol_objetivos_sociales(npc: Creature) -> bool:
	return npc_en_arbol_y_no_eliminado(npc)


func _actividad_social_bloqueada_objetivos_sociales(npc: Creature) -> bool:
	return actividad_social_bloqueada(npc)


func _rutina_permite_objetivos_sociales(rutina_actual: String) -> bool:
	return rutina_permite_objetivo_social(rutina_actual)


func _ruta_sin_progreso_objetivos_sociales(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int
) -> bool:
	return ruta_sin_progreso(posicion_actual, ultima_posicion, ahora_ms, ultimo_progreso_ms)


func _obtener_sistema_conversaciones_objetivos_sociales() -> Node:
	return _npc_conversation_system


func _servicio_actividad_interior() -> RefCounted:
	if not is_instance_valid(_interior_activity_service):
		_interior_activity_service = NPC_SCHEDULE_INTERIOR_ACTIVITY_SERVICE_SCRIPT.new()
		_interior_activity_service.call(
			"configurar",
			Callable(self, "_detener_animacion_actividad_interior"),
			Callable(self, "_detener_paseo_interior"),
			Callable(self, "_registrar_produccion_actividad_interior"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_crear_ruta"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_obtener_zona_actividad_interior")
		)
	return _interior_activity_service


func _obtener_zona_actividad_interior() -> Node2D:
	return _zona


func _actualizar_rutina_interior(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	_servicio_actividad_interior().call("actualizar", npc, edificio_id, minutos, actividad)
static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.resolver_actividad_animacion_interior(
		actividad_actual, actividad_reservada, puesto_en_uso
	)
static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	return NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
		actividad_guardada, actividad_programada
	)
func _registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_produccion_actividad_interior(npc, edificio_id, actividad, minutos)
func _sincronizar_stock_pan_saira() -> void:
	if is_instance_valid(_economy_service):
		_economy_service.sincronizar_stock_pan_saira()
func _registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	if is_instance_valid(_economy_service):
		_economy_service.registrar_importacion_diaria_harina_saira(npcs)
func _actualizar_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_actividad_interior", npc)
static func _actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.actividad_usa_puesto_de_trabajo(actividad)
static func _buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	return NPC_SCHEDULE_ANIMATION_PRESENTER.buscar_mueble_reservado(npc, muebles)
func _detener_animacion_actividad_interior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_actividad_interior", npc)
func _actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_animacion_ocio_exterior", npc)
func _actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("actualizar_mirada_ocio_exterior", npc)
func _limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	_presentador_animacion().call("limpiar_mirada_ocio_exterior", npc, restaurar_direccion)
func _detener_animacion_ocio_exterior(npc: Creature) -> void:
	_presentador_animacion().call("detener_animacion_ocio_exterior", npc)
func _separar_npcs_superpuestos() -> void:
	return


func _npc_puede_ajustar_separacion(npc: Creature) -> bool:
	if (
		not is_instance_valid(npc)
		or not npc.is_alive
		or not npc.visible
		or (npc.get_meta("rutina_en_edificio", false) == true)
		or npc.velocity.length() > 5.0
	):
		return false
	for clave in [
		"rutina_en_transito",
		"actividad_social_activa",
		"acercamiento_social_activo",
		"conversacion_npc_bloqueada",
		"_conversacion_ambiental_activa",
		"cinematica_npc_activa"
	]:
		if (npc.get_meta(clave, false) == true):
			return false
	return true


## Pequeños paseos alrededor del punto asignado. Mantienen al NPC en su
## zona de actividad y usan rutas reales, con pausas individuales y sin sincronía.
func _servicio_paseo_ambiental_exterior() -> RefCounted:
	if not is_instance_valid(_outdoor_leisure_service):
		_outdoor_leisure_service = NPC_SCHEDULE_OUTDOOR_LEISURE_SERVICE_SCRIPT.new()
		_outdoor_leisure_service.call(
			"configurar",
			Callable(self, "_detener_animacion_ocio_exterior"),
			Callable(self, "_limpiar_mirada_ocio_exterior"),
			Callable(self, "_obtener_tiempo_paseo_ambiental"),
			Callable(self, "_actualizar_animacion_ocio_exterior"),
			Callable(self, "_actualizar_mirada_ocio_exterior"),
			Callable(self, "_obtener_jugador_paseo_ambiental"),
			Callable(self, "_obtener_zona_paseo_ambiental"),
			Callable(self, "_navegacion_lista"),
			Callable(self, "_obtener_npcs_torres"),
			Callable(self, "_crear_ruta")
		)
	return _outdoor_leisure_service


func _obtener_tiempo_paseo_ambiental() -> Dictionary:
	return _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}


func _obtener_jugador_paseo_ambiental() -> Node2D:
	if _actualizacion_en_curso:
		return _jugador_actualizacion
	return get_tree().get_first_node_in_group("player") as Node2D


func _obtener_zona_paseo_ambiental() -> Node2D:
	return _zona


func _actualizar_paseo_ambiental_exterior(npc: Creature, minutos: int) -> void:
	_servicio_paseo_ambiental_exterior().call("actualizar", npc, minutos)
static func debe_animar_interaccion_panaderia(
	interior_activo: bool,
	edificio_actual: String,
	ivo_en_panaderia: bool,
	elian_en_panaderia: bool,
	ambos_visibles: bool
) -> bool:
	return (
		interior_activo
		and edificio_actual.strip_edges().to_lower() == "panaderia"
		and ivo_en_panaderia
		and elian_en_panaderia
		and ambos_visibles
	)


func _actualizar_interaccion_panaderia() -> void:
	# Ambos personajes se necesitan juntos; resolverlos en un solo recorrido.
	var ivo: Creature
	var elian: Creature
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre_candidato == "ivo" and not is_instance_valid(ivo):
			ivo = candidato
		elif nombre_candidato == "elian" and not is_instance_valid(elian):
			elian = candidato
		if is_instance_valid(ivo) and is_instance_valid(elian):
			break
	var interior_activo: bool = is_instance_valid(_zona) and _zona.get("_interior_activo") == true
	var edificio_actual := str(_zona.get("_entrada_interior_id")) if is_instance_valid(_zona) else ""
	var ivo_en_panaderia: bool = (
		is_instance_valid(ivo)
		and ivo.get_meta("rutina_en_edificio", false) == true
		and str(ivo.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(ivo.get_parent().name) == "Habitacion_panaderia"
	)
	var elian_en_panaderia: bool = (
		is_instance_valid(elian)
		and elian.get_meta("rutina_en_edificio", false) == true
		and str(elian.get_meta("rutina_edificio_id", "")) == "panaderia"
		and str(elian.get_parent().name) == "Habitacion_panaderia"
	)
	var ambos_visibles := (
		is_instance_valid(ivo) and ivo.is_visible_in_tree()
		and is_instance_valid(elian) and elian.is_visible_in_tree()
	)
	var coinciden: bool = (
		debe_animar_interaccion_panaderia(
			interior_activo, edificio_actual,
			ivo_en_panaderia, elian_en_panaderia, ambos_visibles
		)
		and not (ivo.get_meta("cinematica_npc_activa", false) == true)
		and not (elian.get_meta("cinematica_npc_activa", false) == true)
		and not (ivo.get_meta("_conversacion_ambiental_activa", false) == true)
		and not (elian.get_meta("_conversacion_ambiental_activa", false) == true)
	)
	if coinciden:
		_iniciar_animacion_compartida_panaderia(ivo, "cliente")
		_iniciar_animacion_compartida_panaderia(elian, "panadero")
	else:
		_detener_animacion_compartida_panaderia(ivo)
		_detener_animacion_compartida_panaderia(elian)


func _iniciar_animacion_compartida_panaderia(npc: Creature, rol: String) -> void:
	if not is_instance_valid(npc) or (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_panaderia_activa", true)
	npc.set_meta("animacion_panaderia_rol", rol)
	npc.set_meta("animacion_panaderia_posicion", sprite.position)
	npc.set_meta("animacion_panaderia_rotacion", sprite.rotation)
	var tween := create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if rol == "cliente":
		# El cliente se inclina hacia el mostrador, espera y asiente como al recibir el pedido.
		tween.tween_property(sprite, "position:x", sprite.position.x - 2.0, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.4, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.28)
		tween.tween_property(sprite, "position:x", sprite.position.x, 0.35)
		tween.tween_interval(0.7)
	else:
		# El panadero responde con una inclinación y vuelve a su postura de trabajo.
		tween.tween_property(sprite, "rotation", 0.045, 0.35)
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.3)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.3)
		tween.tween_property(sprite, "rotation", -0.025, 0.35)
		tween.tween_property(sprite, "rotation", 0.0, 0.3)
		tween.tween_interval(0.65)
	npc.set_meta("animacion_panaderia_tween", tween)


func _detener_animacion_compartida_panaderia(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_panaderia_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_panaderia_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_panaderia_rotacion", sprite.rotation))
	for clave in ["animacion_panaderia_activa", "animacion_panaderia_rol", "animacion_panaderia_posicion", "animacion_panaderia_rotacion", "animacion_panaderia_tween"]:
		npc.remove_meta(clave)


func _marcar_npc_dentro_edificio(npc: Creature, edificio_id: String) -> void:
	_registrar_compra_habitante(npc, edificio_id)
	# La llegada al umbral representa que el NPC entró. Se mantiene la misma
	# instancia y se oculta del exterior hasta que se abra ese interior.
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if is_instance_valid(_zona) and _zona.has_method("desactivar_colision_npc_exterior"):
		_zona.call("desactivar_colision_npc_exterior", npc)
	# La ruta exterior terminó: no arrastrar watchdog, reintentos ni reservas
	# de puerta al interior. Se conserva la firma/actividad del horario actual.
	for clave in [
		"rutina_destino_global",
		"rutina_ultima_posicion_vigilada",
		"rutina_ultimo_progreso_ms",
		"rutina_ruta_fallida",
		"rutina_ruta_reintento_ms",
		"rutina_ruta_intentos",
		"rutina_reintento_firma",
		"rutina_ruta_reintentos_agotados",
		"rutina_error_firma",
		"rutina_atasco_firma",
		"rutina_cediendo_paso",
		"rutina_cediendo_paso_desde_ms",
	]:
		npc.remove_meta(clave)
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_edificio_id", edificio_id)
	npc.visible = false
	npc.remove_from_group("interactable")
	# Si el jugador permanece dentro del mismo edificio, materializar al NPC
	# en esta habitación al alcanzar el umbral. Sin esta sincronización queda
	# oculto en el exterior hasta que el jugador vuelva a entrar.
	if (
		is_instance_valid(_zona)
		and _zona.get("_interior_activo") == true
		and str(_zona.get("_entrada_interior_id")) == edificio_id
		and _zona.has_method("sincronizar_npcs_del_interior")
	):
		_zona.call("sincronizar_npcs_del_interior")


## Añade variedad ambiental sin sustituir horarios ni destinos de trabajo.
## La elección depende del día del mundo y del tramo horario, por lo que no
## cambia en cada actualización del sistema.
## Descarta opciones mal formadas o con destinos que no existen.
## Una ubicación desconocida nunca debe convertirse silenciosamente en la plaza.
static func filtrar_opciones_ocio_validas(opciones: Array) -> Array:
	var normalizadas := NPC_SCHEDULE_RULES.normalizar_opciones_ocio(opciones)
	var validas: Array = []
	for opcion_variant in normalizadas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		if not tiene_ubicacion(ubicacion):
			continue
		validas.append(opcion)
	return validas


## Descarta ocio que no cabe en el tiempo libre restante. La duración se
## resuelve con la misma tabla que usan las tareas interiores, evitando que
## el NPC empiece un bloque largo justo antes de su siguiente obligación.
func _filtrar_opciones_por_tiempo_disponible(
	npc: Creature,
	opciones: Array,
	minutos_disponibles: int
) -> Array:
	var compatibles: Array = []
	for opcion_variant in opciones:
		if not opcion_variant is Dictionary:
			continue
		var opcion: Dictionary = opcion_variant
		var actividad := str(opcion.get("id", "")).strip_edges().to_lower()
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
		var duracion := int(opcion.get(
			"duracion_minutos",
			obtener_duracion_actividad_interior(actividad, es_ubicacion_hogar(ubicacion))
		))
		var minutos_viaje := maxi(int(opcion.get("minutos_viaje_estimados", 0)), 0)
		var tiempo_para_actividad := minutos_disponibles - minutos_viaje
		if NPC_SCHEDULE_RULES.actividad_cabe_en_intervalo(duracion, tiempo_para_actividad):
			compatibles.append(opcion)
	return compatibles


## Además de validar el catálogo, comprueba que el destino sea alcanzable
## desde la posición actual cuando la malla de navegación ya está preparada.
func _filtrar_opciones_ocio_alcanzables(npc: Creature, opciones: Array) -> Array:
	var validas := filtrar_opciones_ocio_validas(opciones)
	if not is_instance_valid(_zona):
		return validas
	var navegacion_lista := _navegacion_lista()
	var alcanzables: Array = []
	for opcion_variant in validas:
		var opcion: Dictionary = opcion_variant
		var ubicacion := str(opcion.get("ubicacion_clave", "plaza"))
		# La prueba de alcance debe usar el mismo umbral que la rutina real.
		# Comprobar el centro del edificio podía rechazar una puerta accesible
		# o aceptar un punto interior bloqueado por la fachada.
		var destino_local := obtener_destino_local_ubicacion(ubicacion)
		var destino_global := _zona.to_global(destino_local)
		var distancia_ruta := npc.global_position.distance_to(destino_global)
		var minutos_viaje := 0
		if distancia_ruta > DISTANCIA_LLEGADA:
			if navegacion_lista:
				var ruta := _crear_ruta(npc.global_position, destino_global)
				if ruta.is_empty():
					continue
				distancia_ruta = _medir_distancia_ruta(npc.global_position, ruta)
			minutos_viaje = _estimar_minutos_viaje_ocio(npc, distancia_ruta)
			if minutos_viaje < 0:
				continue
		var opcion_con_viaje: Dictionary = opcion.duplicate(true)
		opcion_con_viaje["minutos_viaje_estimados"] = minutos_viaje
		alcanzables.append(opcion_con_viaje)
	return alcanzables


## Suma los segmentos de la ruta una sola vez al tomar la decisión autónoma.
func _medir_distancia_ruta(origen: Vector2, ruta: PackedVector2Array) -> float:
	var distancia := 0.0
	var anterior := origen
	for punto in ruta:
		distancia += anterior.distance_to(punto)
		anterior = punto
	return distancia


## Usa la velocidad efectiva del NPC y la escala real del reloj mundial.
func _estimar_minutos_viaje_ocio(npc: Creature, distancia: float) -> int:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return -1
	var minutos_por_dia := 12.0
	var multiplicador := 1
	if is_instance_valid(_world_atmosphere):
		minutos_por_dia = _world_atmosphere.minutos_por_dia
		multiplicador = _world_atmosphere.obtener_multiplicador_tiempo()
	return NPC_SCHEDULE_RULES.estimar_minutos_viaje(
		distancia,
		movimiento.move_speed,
		minutos_por_dia,
		multiplicador
	)


func _aplicar_variacion_tiempo_libre(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var resultado_variant: Variant = _servicio_decision_tiempo_libre().call(
		"aplicar", npc, rutina_base, dia_semana, minutos
	)
	return resultado_variant if resultado_variant is Dictionary else rutina_base

func _obtener_minutos_hasta_siguiente_rutina(
	rutinas_variant: Variant,
	dia_semana: int,
	minutos: int
) -> int:
	return NPC_SCHEDULE_RULES.obtener_minutos_hasta_siguiente_rutina(
		rutinas_variant,
		dia_semana,
		minutos
	)


func _obtener_opciones_ocio_npc(nombre: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_opciones_ocio_npc(nombre)


## Detección física usando los mismos marcadores editables que la navegación.
func _detectar_ubicacion_cercana_actual(posicion_local: Vector2, edificio_actual: String = "", radio_exterior: float = 96.0) -> Dictionary:
	var edificio_id := edificio_actual.strip_edges().to_lower()
	if not edificio_id.is_empty():
		return detectar_ubicacion_cercana(posicion_local, edificio_id, radio_exterior)
	var mejor_clave := ""
	var mejor_distancia := INF
	for clave_variant in ENTRADAS_INTERIORES:
		var clave := str(clave_variant)
		var puerta: Vector2 = obtener_destino_local_ubicacion(clave)
		if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
			var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", clave)
			if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
				puerta = puerta_escena
		var distancia := posicion_local.distance_to(puerta)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor_clave = clave
	var limite := maxf(radio_exterior, 24.0)
	if mejor_distancia <= limite:
		return {"clave": mejor_clave, "tipo": "exterior_edificio", "distancia": mejor_distancia, "confianza": clampf(1.0 - mejor_distancia / limite, 0.0, 1.0)}
	var distancia_plaza := posicion_local.distance_to(POSICIONES["plaza"])
	var limite_plaza := maxf(limite, 190.0)
	if distancia_plaza <= limite_plaza:
		return {"clave": "plaza", "tipo": "espacio_publico", "distancia": distancia_plaza, "confianza": clampf(1.0 - distancia_plaza / limite_plaza, 0.0, 1.0)}
	return {}


func _estabilizar_deteccion_ubicacion_actual(posicion_local: Vector2, deteccion_actual: Dictionary, ubicacion_previa: String, margen: float = 18.0) -> Dictionary:
	if deteccion_actual.is_empty():
		return {}
	var anterior := ubicacion_previa.strip_edges().to_lower()
	var actual := str(deteccion_actual.get("clave", "")).strip_edges().to_lower()
	if anterior.is_empty() or anterior == actual or not ENTRADAS_INTERIORES.has(anterior):
		return deteccion_actual
	var puerta: Vector2 = obtener_destino_local_ubicacion(anterior)
	if is_instance_valid(_zona) and _zona.has_method("obtener_destino_rutina_local"):
		var puerta_escena: Variant = _zona.call("obtener_destino_rutina_local", anterior)
		if puerta_escena is Vector2 and puerta_escena != Vector2.ZERO:
			puerta = puerta_escena
	var distancia_anterior := posicion_local.distance_to(puerta)
	const LIMITE := 96.0
	if distancia_anterior > LIMITE or distancia_anterior > float(deteccion_actual.get("distancia", INF)) + maxf(margen, 0.0):
		return deteccion_actual
	return {"clave": anterior, "tipo": "exterior_edificio", "distancia": distancia_anterior, "confianza": clampf(1.0 - distancia_anterior / LIMITE, 0.0, 1.0)}


## Mantiene una ubicación observada independiente de la rutina asignada.
## Una estancia sólo empieza a contar cuando la posición confirma la llegada.
func _actualizar_deteccion_ubicacion(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_zona):
		return
	var edificio_id := ""
	if npc.get_meta("rutina_en_edificio", false) == true:
		edificio_id = str(npc.get_meta("rutina_edificio_id", ""))
	var posicion_local := _zona.to_local(npc.global_position)
	var deteccion := _detectar_ubicacion_cercana_actual(posicion_local, edificio_id)
	if edificio_id.is_empty():
		deteccion = _estabilizar_deteccion_ubicacion_actual(
			posicion_local,
			deteccion,
			str(npc.get_meta("ubicacion_real_clave", ""))
		)
	var clave := str(deteccion.get("clave", ""))
	if clave.is_empty():
		# No conservar como ubicación actual un lugar que el NPC ya abandonó.
		# La última ubicación válida queda disponible para contexto/historial,
		# pero la lectura física actual debe quedar explícitamente desconocida.
		var ultima_clave := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges()
		if not ultima_clave.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", ultima_clave)
		npc.set_meta("ubicacion_real_clave", "")
		npc.set_meta("ubicacion_real_tipo", "desconocida")
		npc.set_meta("ubicacion_real_confianza", 0.0)
		npc.set_meta("ubicacion_real_duracion_segundos", 0.0)
		npc.remove_meta("ubicacion_real_desde_ms")
		npc.remove_meta("ubicacion_real_experiencia_registrada")
		return
	var anterior := str(npc.get_meta("ubicacion_real_clave", ""))
	if anterior != clave:
		if not anterior.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", anterior)
		npc.set_meta("ubicacion_real_clave", clave)
		npc.set_meta("ubicacion_real_desde_ms", Time.get_ticks_msec())
		npc.remove_meta("ubicacion_real_experiencia_registrada")
	npc.set_meta("ubicacion_real_tipo", str(deteccion.get("tipo", "")))
	npc.set_meta("ubicacion_real_confianza", float(deteccion.get("confianza", 0.0)))
	var desde_ms := int(npc.get_meta("ubicacion_real_desde_ms", Time.get_ticks_msec()))
	npc.set_meta(
		"ubicacion_real_duracion_segundos",
		maxf(0.0, float(Time.get_ticks_msec() - desde_ms) / 1000.0)
	)


static func calcular_minuto_absoluto_mundo(
	anio: int,
	dia: int,
	minuto: int,
	dias_por_anio: int,
	minutos_por_dia: int = 1440
) -> int:
	if dias_por_anio <= 0 or minutos_por_dia <= 0 or dia < 1 or dia > dias_por_anio:
		return -1
	var dia_absoluto := anio * dias_por_anio + dia - 1
	return dia_absoluto * minutos_por_dia + clampi(minuto, 0, minutos_por_dia - 1)


## Conserva únicamente los rasgos reconocidos por NPCMind.
## No inventa valores para rasgos que el perfil canónico todavía no define.
static func obtener_rasgos_personalidad(personalidad: Dictionary) -> Dictionary:
	var rasgos: Dictionary = {}
	for rasgo in [
		"sociabilidad",
		"curiosidad",
		"prudencia",
		"generosidad",
		"agresividad",
		"independencia",
		"disciplina"
	]:
		if personalidad.has(rasgo):
			rasgos[rasgo] = float(personalidad[rasgo])
	return rasgos


func _actualizar_mente_npc(npc: Creature, minutos: int, tiempo: Dictionary) -> void:
	var mind := get_node_or_null("/root/NPCMind")
	if not is_instance_valid(mind) or not mind.has_method("procesar_intervalo"):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	var personalidad: Dictionary = {}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_personalidad"):
		personalidad = _relationship_system.obtener_personalidad(personaje_id)
	mind.call("registrar_personaje", personaje_id, {"rasgos": obtener_rasgos_personalidad(personalidad)})

	var dias_por_anio := int(_world_atmosphere.get("dias_por_anio")) if is_instance_valid(_world_atmosphere) else 0
	var minutos_por_dia := maxi(1, roundi(float(tiempo.get("horas_por_dia", 24.0)) * 60.0))
	var minuto_actual := calcular_minuto_absoluto_mundo(
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos,
		dias_por_anio,
		minutos_por_dia
	)
	if minuto_actual < 0:
		return

	var dia_absoluto_habitos := int(floor(float(minuto_actual) / float(minutos_por_dia)))
	if mind.has_method("actualizar_dia_habitos"):
		mind.call("actualizar_dia_habitos", personaje_id, str(dia_absoluto_habitos))

	if not npc.has_meta("npc_mind_minuto_absoluto_procesado"):
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	var minuto_procesado := int(npc.get_meta("npc_mind_minuto_absoluto_procesado", minuto_actual))
	var delta_minutos := minuto_actual - minuto_procesado
	if delta_minutos < 0:
		# El reloj retrocedió (por carga o ajuste manual). Reanclar evita
		# acumular necesidades desde un futuro que ya no existe.
		npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_actual)
		return
	if delta_minutos < 5:
		return

	# Conserva el cursor en el último minuto procesado. Si hubo un salto grande,
	# el resto queda pendiente y se consume en lotes pequeños en ticks siguientes.
	var minutos_a_procesar := mini(delta_minutos, MAX_MINUTOS_MENTE_POR_TICK)
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).strip_edges().to_lower()
	var satisfacciones := _obtener_satisfaccion_actividad(actividad)
	# Si la actividad procede de una decisión autónoma, usa las necesidades
	# que motivaron esa elección. No inferirlas sólo por el nombre de la tarea.
	var actividad_decidida := str(npc.get_meta("npc_mind_actividad", "")).strip_edges().to_lower()
	var necesidades_decididas: Variant = npc.get_meta("npc_mind_necesidades_actividad", {})
	if actividad_decidida == actividad and necesidades_decididas is Dictionary:
		satisfacciones = NPC_SCHEDULE_RULES.obtener_satisfaccion_necesidades(
			necesidades_decididas as Dictionary
		)
	elif not actividad_decidida.is_empty():
		npc.remove_meta("npc_mind_necesidades_actividad")
	mind.call("procesar_intervalo", personaje_id, float(minutos_a_procesar) / 60.0, satisfacciones)
	npc.set_meta("npc_mind_minuto_absoluto_procesado", minuto_procesado + minutos_a_procesar)


## Genera y ejecuta objetivos sociales a partir de necesidades y vínculos.
## El NPC elige a quién acercarse; el objetivo no se impone desde el horario.
func _actualizar_objetivo_social_npc(npc: Creature, delta: float, minutos: int) -> bool:
	return bool(_servicio_objetivos_sociales().call("actualizar_objetivo", npc, delta, minutos))


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_motivo_encuentro_social", personaje_id, pareja_id, relacion)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_seleccionar_companero_social", npc, presion_social)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _obtener_sociabilidad_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_sociabilidad_social", personaje_id))


func _obtener_umbral_social(personaje_id: String) -> float:
	return float(_servicio_objetivos_sociales().call("_obtener_umbral_social", personaje_id))


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	return bool(_servicio_objetivos_sociales().call("_puede_iniciar_encuentro_social", personaje_id, relacion, motivo_concreto, memoria_personal))


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_motivos_sociales_concretos", personaje_id, pareja_id)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_completar_motivos_sociales_concretos", personaje_id, pareja_id, resultado)
	return resultado_variant as Dictionary if resultado_variant is Dictionary else {}


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_motivo_social_concreto", personaje_id, pareja_id))


func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_influencia_recuerdos_sociales", personaje_id, pareja_id, fecha_actual))


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	return float(_servicio_objetivos_sociales().call("_calcular_antiguedad_recuerdo_dias", momento, fecha_actual))


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	return float(_servicio_objetivos_sociales().call("_convertir_fecha_mundo_a_unix", fecha))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	_servicio_objetivos_sociales().call("_registrar_experiencia_social_npc", personaje_id, pareja_id, tipo_experiencia, objetivo_id, resultado)


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	return bool(_servicio_objetivos_sociales().call("_hay_noticia_compartible", personaje_id, pareja_id))


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_obtener_punto_encuentro_social", npc, pareja)
	return resultado_variant as Vector2 if resultado_variant is Vector2 else Vector2.INF


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var resultado_variant: Variant = _servicio_objetivos_sociales().call("_buscar_npc_por_id_social", personaje_id)
	return resultado_variant as Creature if resultado_variant is Creature else null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	_servicio_objetivos_sociales().call("_finalizar_objetivo_social_npc", npc, pareja, mind, personaje_id, objetivo)


func _cancelar_objetivo_social_npc(npc: Creature, mind: Node, personaje_id: String) -> void:
	_servicio_objetivos_sociales().call("cancelar_objetivo", npc, mind, personaje_id)


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	return bool(_servicio_objetivos_sociales().call("_tiene_reserva_social_activa", candidato))


func _liberar_reserva_objetivo_social(npc: Creature, pareja_id: String) -> void:
	_servicio_objetivos_sociales().call("liberar_reserva", npc, pareja_id)


func _clave_fecha_actual() -> String:
	if not is_instance_valid(_world_atmosphere):
		return ""
	var tiempo := _obtener_tiempo_actual()
	return "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", 1))
	]


func _obtener_satisfaccion_actividad(actividad: String) -> Dictionary:
	return NPC_SCHEDULE_RULES.obtener_satisfaccion_actividad(actividad)

func _obtener_desplazamiento_ocio(nombre: String, clave_dia: String, tramo: int) -> Vector2:
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_ocio(nombre, clave_dia, tramo)


## Evalúa una invitación usando el progreso y calendario actuales.
## No modifica GameState, no guarda y no toca metadatos de NPC.
func _evaluar_invitacion_personaje(
	personaje_id: String,
	anio_actual: int,
	dia_actual: int,
	minutos: int
) -> Dictionary:
	if personaje_id.is_empty() or not is_instance_valid(_world_atmosphere):
		return {}
	var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
	if not invitaciones_variant is Dictionary:
		return {}
	var invitacion_variant: Variant = (invitaciones_variant as Dictionary).get(personaje_id, {})
	if not invitacion_variant is Dictionary:
		return {}
	var invitacion: Dictionary = (invitacion_variant as Dictionary).duplicate(true)
	return {
		"invitacion": invitacion,
		"evaluacion": NPC_SCHEDULE_RULES.evaluar_invitacion_npc(
			invitacion,
			anio_actual,
			dia_actual,
			minutos
		)
	}


## Convierte una invitación aceptada en una visita breve a la plaza.
## Sólo desplaza una rutina libre; nunca sustituye trabajo, guardia o descanso.
func _obtener_rutina_invitacion(npc: Creature, rutina_actual: Dictionary, minutos: int) -> Dictionary:
	if not is_instance_valid(npc) or not _puede_participar_en_evento(rutina_actual):
		return {}
	if minutos < 1020 or minutos >= 1140:
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var resultado_invitacion := _evaluar_invitacion_personaje(
		personaje_id,
		int(tiempo.get("anio", 0)),
		int(tiempo.get("dia", 1)),
		minutos
	)
	if resultado_invitacion.is_empty():
		return {}
	var invitacion: Dictionary = resultado_invitacion.get("invitacion", {})
	var evaluacion: Dictionary = resultado_invitacion.get("evaluacion", {})
	if (evaluacion.get("caducada", false) == true):
		var invitaciones_variant: Variant = GameState.world_state.flags.get("invitaciones_npc", {})
		if not invitaciones_variant is Dictionary:
			return {}
		var invitaciones: Dictionary = (invitaciones_variant as Dictionary).duplicate(true)
		invitacion["estado"] = "caducada"
		invitaciones[personaje_id] = invitacion
		GameState.world_state.flags["invitaciones_npc"] = invitaciones
		if GameState.has_method("guardar_partida"):
			GameState.call_deferred("guardar_partida")
		return {}
	if not (evaluacion.get("activa", false) == true):
		return {}
	var ubicacion := str(evaluacion.get("ubicacion_clave", "plaza"))
	if not POSICIONES.has(ubicacion):
		ubicacion = "plaza"
	npc.set_meta("invitacion_npc_activa", true)
	return {
		"clave": "invitacion_aceptada",
		"ubicacion_clave": ubicacion,
		"actividad_clave": "esperar_encuentro_con_el_jugador",
		"activo": true
	}


## Calendario comunitario local de Torres. Usa el ciclo de cinco días que
## ya emplean las rutinas y el primer día de cada estación del calendario.
func _obtener_evento_comunitario(dia_semana: int, minutos: int) -> Dictionary:
	if not is_instance_valid(_world_atmosphere):
		return {}
	var tiempo: Dictionary = _obtener_tiempo_actual()
	return NPC_SCHEDULE_RULES.obtener_evento_comunitario(
		int(tiempo.get("dia_de_estacion", 0)),
		dia_semana,
		minutos
	)


func _puede_participar_en_evento(rutina: Dictionary) -> bool:
	return NPC_SCHEDULE_RULES.puede_participar_en_evento(rutina)


func _obtener_desplazamiento_evento(
	nombre_npc: String,
	clave_evento: String
) -> Vector2:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var fecha := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(tiempo.get("estacion_id", ""))
	]
	return NPC_SCHEDULE_RULES.obtener_desplazamiento_evento(nombre_npc, clave_evento, fecha)


func _registrar_observacion_evento_comunitario(npc: Creature, evento: Dictionary) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_relationship_system):
		return
	if not _relationship_system.has_method("registrar_observacion_evento_npc"):
		return
	var clave_evento := str(evento.get("clave", "")).strip_edges()
	# La asignación de una rutina no equivale a haber presenciado el evento.
	# Sólo se registra cuando el NPC ya llegó a su punto de reunión.
	if clave_evento.is_empty() or str(npc.get_meta("rutina_actual", "")) != clave_evento:
		return
	if (npc.get_meta("rutina_en_transito", true) == true):
		return
	var ancla_variant: Variant = npc.get_meta("rutina_ancla_ocio", null)
	if not ancla_variant is Vector2:
		return
	if npc.global_position.distance_to(ancla_variant as Vector2) > DISTANCIA_LLEGADA:
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var anio := int(tiempo.get("anio", 0))
	var dia := int(tiempo.get("dia", 0))
	if anio <= 0 or dia <= 0:
		return
	var evento_con_fecha := evento.duplicate(true)
	evento_con_fecha["evento_id"] = "%s:%d:%d" % [clave_evento, anio, dia]
	var momento := "%d:%d" % [anio, dia]
	_relationship_system.call("registrar_observacion_evento_npc", personaje_id, evento_con_fecha, momento)


func _notificar_evento_comunitario(evento: Dictionary) -> void:
	var tiempo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var firma := "%s|%s|%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("dia", 0)),
		str(evento.get("clave", ""))
	]
	if firma == _ultimo_aviso_evento_comunitario:
		return
	_ultimo_aviso_evento_comunitario = firma
	var nombre := str(evento.get("nombre", "Actividad comunitaria")).strip_edges()
	var ubicacion := str(evento.get("ubicacion", "la Plaza")).strip_edges()
	if nombre.is_empty():
		nombre = "Actividad comunitaria"
	if ubicacion.is_empty():
		ubicacion = "la Plaza"
	Events.community_event_started.emit("%s en %s" % [nombre, ubicacion])






func _seleccionar_rutina_respaldo_castillo(minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_respaldo_castillo(minutos)


func _aplicar_turno_comercio_rotativo(
	npc: Creature,
	rutina_actual: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	if not is_instance_valid(npc):
		return rutina_actual
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	if not NPC_SCHEDULE_RULES.debe_asignar_turno_comercio(nombre, rutina_actual, dia_semana, minutos):
		return rutina_actual

	return {
		"clave": "turno_puesto_comercio",
		"ubicacion_clave": "casa_comercio",
		"actividad_clave": "atender_puesto_comercio",
		"activo": true
	}



func _calcular_contexto_decision_ocio(
	npc: Creature,
	rutina_base: Dictionary,
	dia_semana: int,
	minutos: int
) -> Dictionary:
	var es_intervalo_libre := false
	var minutos_hasta_compromiso := 0
	if rutina_base.is_empty():
		var rutinas_variant: Variant = npc.datos.get("rutinas", [])
		if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
			return {}
		minutos_hasta_compromiso = _obtener_minutos_hasta_siguiente_rutina(
			rutinas_variant, dia_semana, minutos
		)
		if minutos_hasta_compromiso < 60:
			return {}
		es_intervalo_libre = true
	else:
		var clave_base := str(rutina_base.get("clave", ""))
		var ubicacion_base := str(rutina_base.get("ubicacion_clave", ""))
		if not clave_base.begins_with("dia_libre") or ubicacion_base != "plaza":
			return {}

	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var actividades_por_personaje: Dictionary = _obtener_opciones_ocio_npc(nombre)
	if actividades_por_personaje.is_empty():
		return {}

	var tramo := 0
	if es_intervalo_libre:
		tramo = NPC_SCHEDULE_RULES.obtener_tramo_intervalo_libre(
			dia_semana, minutos, minutos_hasta_compromiso
		)
		if tramo < 0:
			return {}
	elif minutos >= 840 and minutos < 1020:
		tramo = 1
	elif minutos >= 1020:
		tramo = 2

	var tiempo := _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
	var clave_dia := "%s:%s:%s" % [
		str(tiempo.get("anio", 0)),
		str(tiempo.get("mes", 0)),
		str(tiempo.get("dia", dia_semana))
	]
	var dias_por_anio_habito := (
		maxi(1, int(_world_atmosphere.dias_por_anio))
		if is_instance_valid(_world_atmosphere)
		else 365
	)
	var dia_habito_absoluto := (
		int(tiempo.get("anio", 0)) * dias_por_anio_habito
		+ maxi(int(tiempo.get("dia", dia_semana + 1)) - 1, 0)
	)
	var clave_decision := clave_dia + "|" + str(tramo)
	if es_intervalo_libre:
		clave_decision = NPC_SCHEDULE_RULES.obtener_clave_intervalo_libre(
			dia_habito_absoluto, minutos, minutos_hasta_compromiso, tramo
		)
		if clave_decision.is_empty():
			return {}

	return {
		"es_intervalo_libre": es_intervalo_libre,
		"minutos_hasta_compromiso": minutos_hasta_compromiso,
		"nombre": nombre,
		"actividades_por_personaje": actividades_por_personaje,
		"tramo": tramo,
		"clave_dia": clave_dia,
		"dia_habito_absoluto": dia_habito_absoluto,
		"clave_decision": clave_decision
	}


func _seleccionar_rutina_dia_libre(npc: Creature, minutos: int) -> Dictionary:
	return NPC_SCHEDULE_RULES.seleccionar_rutina_dia_libre(
		npc.get_nombre_visual(),
		minutos
	)


func _seleccionar_rutina(rutinas_variant: Variant, dia_semana: int, minutos: int, nombre_npc: String = "?") -> Dictionary:
	var resultado := NPC_SCHEDULE_RULES.seleccionar_rutina(rutinas_variant, dia_semana, minutos)
	var mejor: Dictionary = resultado.get("rutina", {})
	# No encontrar una rutina activa es normal durante los intervalos libres.
	# El diagnóstico queda disponible sólo si se habilita expresamente en runtime.
	if mejor.is_empty() and rutinas_variant is Array and bool(get_meta("debug_selector_rutina", false)):
		var vistos_variant: Variant = get_meta("diagnosticos_selector_emitidos", {})
		var vistos: Dictionary = vistos_variant if vistos_variant is Dictionary else {}
		var clave_diagnostico := "%s|%d|%d" % [nombre_npc.strip_edges().to_lower(), dia_semana, (rutinas_variant as Array).size()]
		if not vistos.has(clave_diagnostico):
			var diagnostico_rechazos: Array[String] = resultado.get("rechazos", [])
			print("NPCScheduleSystem: SELECTOR SIN COINCIDENCIA | npc=", nombre_npc, " dia=", dia_semana, " minuto=", minutos, " total=", (rutinas_variant as Array).size(), " | ", str(diagnostico_rechazos))
			vistos[clave_diagnostico] = true
			set_meta("diagnosticos_selector_emitidos", vistos)
	return mejor


## Selección determinista de refugio durante una emergencia.
## Cada candidato debe incluir clave, posicion, seguro y ruta_segura.
## Si hay criaturas dentro del reino, se prioriza el refugio seguro más cercano;
## de lo contrario se usa el castillo sólo si está cerca y el trayecto es seguro.
static func seleccionar_refugio_invasion(
	posicion_npc: Vector2,
	candidatos: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	identidad_npc: String = "",
	distancia_castillo_maxima: float = 420.0
) -> Dictionary:
	var validos: Array[Dictionary] = []
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2:
			continue
		if not bool(candidato.get("seguro", false)) or not bool(candidato.get("ruta_segura", false)):
			continue
		if str(candidato.get("clave", "")).strip_edges().is_empty():
			continue
		validos.append(candidato)
	if validos.is_empty():
		return {}

	var mejor: Dictionary = {}
	var mejor_distancia := INF
	if not hay_amenaza_interior:
		for candidato in validos:
			if str(candidato.get("tipo", "")) != "castillo":
				continue
			var distancia_castillo := posicion_npc.distance_to(candidato["posicion"])
			if distancia_castillo <= maxf(distancia_castillo_maxima, 0.0):
				return candidato.duplicate(true)

	# Si el castillo queda lejos, el NPC busca primero su propia vivienda;
	# si no está disponible, una tienda/comercio y finalmente cualquier refugio.
	if not hay_amenaza_interior:
		var hogar := str(candidatos_hogar_por_identidad(identidad_npc))
		for candidato in validos:
			var clave := str(candidato.get("clave", ""))
			if not hogar.is_empty() and clave == hogar:
				return candidato.duplicate(true)
		for candidato in validos:
			if str(candidato.get("tipo", "")) in ["comercio", "tienda"]:
				var distancia_comercio := posicion_npc.distance_to(candidato["posicion"])
				if distancia_comercio < mejor_distancia:
					mejor_distancia = distancia_comercio
					mejor = candidato
		if not mejor.is_empty():
			return mejor.duplicate(true)

	# Con amenaza dentro, no se cruza el reino hacia un refugio preferente:
	# se toma el edificio seguro más próximo a la posición física actual.
	mejor_distancia = INF
	for candidato in validos:
		var distancia := posicion_npc.distance_to(candidato["posicion"])
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = candidato
	return mejor.duplicate(true)


static func candidatos_hogar_por_identidad(identidad_npc: String) -> String:
	var nombre := identidad_npc.strip_edges().to_lower()
	if nombre.is_empty():
		return ""
	return str(HOGARES_NPC.get(nombre, ""))
