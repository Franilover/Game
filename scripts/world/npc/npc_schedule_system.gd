extends Node
class_name NPCScheduleSystem

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")
const COMMERCE_SERVICE = preload("res://scripts/ui/commerce/commerce_service.gd")

const INTERVALO_ACTUALIZACION := 0.5
const MAX_MINUTOS_MENTE_POR_TICK := 60
const RADIO_COLISION_NPC := NPC_NAVIGATION_SCRIPT.RADIO_COLISION_NPC
const DISTANCIA_LLEGADA := NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA
const MAX_REINTENTOS_RUTA_POR_RUTINA := 5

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
const ENTRADAS_INTERIORES: Dictionary = {
	"panaderia": {"id": "panaderia", "pos": Vector2(-360.0, -86.0)},
	"posada": {"id": "posada", "pos": Vector2(360.0, -81.0)},
	"forja": {"id": "forja", "pos": Vector2(-500.0, 214.0)},
	"cuartel": {"id": "cuartel", "pos": Vector2(520.0, -390.0)},
	"registro": {"id": "registro", "pos": Vector2(1480.0, 33.0)},
	"casa_comercio": {"id": "casa_comercio", "pos": Vector2(500.0, 218.0)},
	"archivo_real": {"id": "archivo_real", "pos": Vector2(-170.0, -245.0)},
	"sala_consejo": {"id": "sala_consejo", "pos": Vector2(170.0, -240.0)},
	"casa_estudio": {"id": "casa_estudio", "pos": Vector2(-520.0, -393.0)},
	"casa_elian": {"id": "casa_elian", "pos": Vector2(700.0, -324.0)},
	"casa_bruna": {"id": "casa_bruna", "pos": Vector2(-1000.0, -324.0)},
	"casa_darven": {"id": "casa_darven", "pos": Vector2(850.0, -324.0)},
	"casa_saira": {"id": "casa_saira", "pos": Vector2(1000.0, -324.0)},
	"casa_narel": {"id": "casa_narel", "pos": Vector2(-850.0, -324.0)},
	"castillo": {"id": "castillo", "pos": Vector2(0.0, -766.0)},
	"vivienda_oeste_01": {"id": "casa_vacia_01", "pos": Vector2(-700.0, -324.0)},
	"vivienda_oeste_02": {"id": "casa_vacia_02", "pos": Vector2(-1000.0, -74.0)},
	"vivienda_oeste_03": {"id": "casa_vacia_03", "pos": Vector2(-850.0, -74.0)},
	"vivienda_oeste_04": {"id": "casa_vacia_04", "pos": Vector2(-700.0, -74.0)},
	"vivienda_oeste_05": {"id": "casa_vacia_05", "pos": Vector2(-1000.0, 176.0)},
	"vivienda_oeste_06": {"id": "casa_vacia_06", "pos": Vector2(-850.0, 176.0)},
	"vivienda_oeste_07": {"id": "casa_vacia_07", "pos": Vector2(700.0, -74.0)},
	"vivienda_oeste_08": {"id": "casa_vacia_08", "pos": Vector2(850.0, -74.0)},
	"vivienda_oeste_10": {"id": "casa_vacia_10", "pos": Vector2(1000.0, -74.0)},
	"vivienda_oeste_11": {"id": "casa_vacia_11", "pos": Vector2(850.0, 176.0)},
	"casa_granjeros": {"id": "casa_granjeros", "pos": Vector2(950.0, 870.0)}
}

# Catálogo estático: evita reconstruir el mismo diccionario en cada consulta de hogar.
const HOGARES_NPC: Dictionary = {
	"elian": "casa_elian",
	"bruna": "casa_bruna",
	"darven": "casa_darven",
	"saira": "casa_saira",
	"narel": "casa_narel",
	"abel": "castillo",
	"liam": "castillo",
	"mara": "vivienda_oeste_01",
	"ivo": "vivienda_oeste_02",
	"nima": "vivienda_oeste_03"
}

# Posiciones estables de los residentes en la plaza; se reutilizan en cada rutina.
const POSICIONES_PLAZA: Dictionary = {
	"elian": Vector2(-72.0, 24.0),
	"bruna": Vector2(64.0, 32.0),
	"darven": Vector2(-24.0, -64.0),
	"saira": Vector2(76.0, -52.0),
	"narel": Vector2(-88.0, -48.0),
	"abel": Vector2(12.0, 76.0),
	"liam": Vector2(104.0, 20.0),
	"mara": Vector2(-132.0, -28.0),
	"ivo": Vector2(18.0, 132.0),
	"nima": Vector2(132.0, -18.0)
}

const DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT: Array[Vector2] = [
	Vector2(-28.0, -12.0), Vector2(24.0, -18.0),
	Vector2(32.0, 10.0), Vector2(-18.0, 28.0),
	Vector2(4.0, -34.0), Vector2(18.0, 32.0),
	Vector2(-34.0, 12.0)
]

const DESPLAZAMIENTOS_PASEO_EXTERIOR: Dictionary = {
	# Elian suele volver hacia el acceso de la panadería y detenerse a saludar.
	"elian": [Vector2(-24.0, -8.0), Vector2(-12.0, 22.0), Vector2(18.0, 12.0), Vector2(8.0, -24.0)],
	# Bruna hace recorridos cortos; no suele alejarse demasiado de su punto.
	"bruna": [Vector2(-14.0, 8.0), Vector2(12.0, -10.0), Vector2(18.0, 18.0)],
	# Darven mantiene una vuelta más amplia y ordenada por el perímetro.
	"darven": [Vector2(-30.0, -18.0), Vector2(28.0, -16.0), Vector2(30.0, 20.0), Vector2(-26.0, 24.0)],
	# Saira se mueve entre distintos sectores, como si revisara puestos y saludara.
	"saira": [Vector2(26.0, -22.0), Vector2(34.0, 8.0), Vector2(-18.0, 26.0), Vector2(-30.0, -8.0)],
	# Narel se detiene cerca de puntos de observación y cambia de dirección.
	"narel": [Vector2(-22.0, -26.0), Vector2(8.0, -34.0), Vector2(24.0, 6.0)],
	# Mara prefiere bordear la plaza y evitar el centro.
	"mara": [Vector2(-34.0, -12.0), Vector2(-26.0, 22.0), Vector2(12.0, 32.0)],
	# Ivo recorre distancias menores y descansa más entre paseos.
	"ivo": [Vector2(-12.0, 8.0), Vector2(12.0, -8.0), Vector2(18.0, 12.0)],
	# Nima alterna observación y pequeños cambios de posición.
	"nima": [Vector2(0.0, -30.0), Vector2(24.0, -18.0), Vector2(-18.0, -20.0), Vector2(12.0, 24.0)]
}

const POSICIONES: Dictionary = {
	"plaza": Vector2(0.0, 0.0),
	"panaderia": Vector2(-360.0, -86.0),
	"posada": Vector2(360.0, -81.0),
	"forja": Vector2(-500.0, 214.0),
	"cuartel": Vector2(520.0, -390.0),
	"registro": Vector2(1480.0, 33.0),
	"casa_comercio": Vector2(500.0, 218.0),
	"archivo_real": Vector2(-170.0, -245.0),
	"sala_consejo": Vector2(170.0, -240.0),
	"casa_estudio": Vector2(-520.0, -393.0),
	"casa_elian": Vector2(700.0, -324.0),
	"casa_bruna": Vector2(-1000.0, -324.0),
	"casa_darven": Vector2(850.0, -324.0),
	"casa_saira": Vector2(1000.0, -324.0),
	"casa_narel": Vector2(-850.0, -324.0),
	"castillo": Vector2(0.0, -766.0),
	"vivienda_oeste_01": Vector2(-700.0, -324.0),
	"vivienda_oeste_02": Vector2(-1000.0, -74.0),
	"vivienda_oeste_03": Vector2(-850.0, -74.0),
	"vivienda_oeste_04": Vector2(-700.0, -74.0),
	"vivienda_oeste_05": Vector2(-1000.0, 176.0),
	"vivienda_oeste_06": Vector2(-850.0, 176.0),
	"vivienda_oeste_07": Vector2(700.0, -74.0),
	"vivienda_oeste_08": Vector2(850.0, -74.0),
	"vivienda_oeste_10": Vector2(1000.0, -74.0),
	"vivienda_oeste_11": Vector2(850.0, 176.0),
	"casa_granjeros": Vector2(950.0, 870.0)
}
var _world_atmosphere: WorldAtmosphere = null
var _zone_manager: Node = null
var _relationship_system: RelationshipSystemService = null
var _npc_navigation_system: NPCNavigationSystem = null
var _world_items: GarliaWorldItems = null
var _zona: Node2D = null
var _tiempo_actualizacion := 0.0
var _ultimo_aviso_evento_comunitario := ""
# Snapshot compartido durante un tick para evitar consultar el SceneTree por cada NPC.
var _npcs_actualizacion: Array = []
var _actualizacion_en_curso := false
var _jugador_actualizacion: Node2D = null
var _tiempo_mundo_actualizacion: Dictionary = {}
var _ultima_importacion_harina_dia := ""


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
	return (
		posicion_actual.distance_to(ultima_posicion) < maxf(distancia_minima, 0.0)
		and ahora_ms - ultimo_progreso_ms >= maxi(espera_ms, 0)
	)

## Una ruta estructuralmente imposible no debe reintentarse durante toda la rutina.
## La malla reconstruida o el cambio de horario habilitan una nueva serie de intentos.
static func reintentos_ruta_agotados(intentos: int) -> bool:
	return intentos >= MAX_REINTENTOS_RUTA_POR_RUTINA


## Backoff determinista: una puerta bloqueada no debe provocar cálculos AStar
## cada pocos segundos para siempre. El pequeño desfase evita que varios NPC
## vuelvan a intentar el mismo destino en el mismo tick.
static func obtener_espera_reintento_ruta_ms(intentos: int, identidad: String = "") -> int:
	var esperas: Array[int] = [1200, 2400, 4800, 8000, 12000]
	var indice := clampi(intentos - 1, 0, esperas.size() - 1)
	var desfase := posmod(hash(identidad + "|ruta|" + str(intentos)), 601)
	return esperas[indice] + desfase

## Los encuentros sociales pueden esperar un obstáculo temporal, pero no deben
## reservar indefinidamente a la otra persona si el trayecto es imposible.
static func obtener_espera_reintento_social_ms(intentos: int, identidad: String = "") -> int:
	var esperas: Array[int] = [1800, 3600, 6000, 9000]
	var indice := clampi(intentos - 1, 0, esperas.size() - 1)
	var desfase := posmod(hash(identidad + "|social|" + str(intentos)), 701)
	return esperas[indice] + desfase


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
	var mejor: Dictionary = {}
	var mejor_distancia := maxf(radio, distancia_minima)
	for candidato in candidatos:
		var posicion: Variant = candidato.get("posicion", null)
		if not posicion is Vector2 or not bool(candidato.get("moviendo", false)):
			continue
		var distancia := posicion_actual.distance_to(posicion)
		if distancia < maxf(distancia_minima, 0.0) or distancia > mejor_distancia:
			continue
		mejor_distancia = distancia
		mejor = candidato
	return mejor


static func puesto_interior_ocupado(
	npc: Creature,
	otros_npcs: Array,
	destino_global: Vector2,
	distancia_minima: float = 38.0
) -> bool:
	if not is_instance_valid(npc):
		return true
	var limite := maxf(distancia_minima, 0.0)
	for otro_variant in otros_npcs:
		if not otro_variant is Creature or otro_variant == npc:
			continue
		var otro := otro_variant as Creature
		if not is_instance_valid(otro) or otro.get_parent() != npc.get_parent():
			continue
		# Un NPC muerto ya no puede retener un mueble compartido. La reserva
		# se limpia aquí, junto con la comprobación normal de disponibilidad.
		if not otro.is_alive:
			otro.remove_meta("rutina_puesto_interior_reservado")
			continue
		if otro.global_position.distance_to(destino_global) < limite:
			return true
		if otro.has_meta("rutina_puesto_interior_reservado"):
			if not reserva_puesto_interior_vigente(otro):
				# Una ruta cancelada fuera de los puntos de actividad no debe
				# dejar una reserva fantasma bloqueando el mueble indefinidamente.
				otro.remove_meta("rutina_puesto_interior_reservado")
				continue
			var reserva_variant: Variant = otro.get_meta("rutina_puesto_interior_reservado")
			if reserva_variant is Vector2 and (reserva_variant as Vector2).distance_to(destino_global) < limite:
				return true
	return false


## Resuelve la postura de la tarea sin confundir comer con comerciar.
static func obtener_postura_actividad_interior(actividad: String, minutos: int) -> String:
	var texto := actividad.strip_edges().to_lower()
	if texto.contains("dorm") or (texto.contains("descans") and NPC_SCHEDULE_RULES.es_horario_nocturno(minutos)):
		return "dormir"
	if texto.contains("sentar") or texto.contains("descans"):
		return "sentado"
	# Las comidas son actividades sentadas; "comerciar" no debe activar esta postura.
	if texto == "comer" or texto.begins_with("comer_") or texto == "almorzar" or texto == "cenar" or texto == "desayunar":
		return "sentado"
	return ""


static func obtener_duracion_actividad_interior(actividad: String, es_hogar: bool = false) -> int:
	var texto := actividad.strip_edges().to_lower()
	if texto.contains("dorm"):
		return 180
	if texto.contains("descans"):
		return 30
	if _es_actividad_comida(texto) or texto.contains("servir"):
		return 12
	if es_hogar and (
		texto.contains("leer") or texto.contains("estudi") or texto.contains("investig")
		or texto.contains("observar") or texto.contains("ordenar") or texto.contains("limpiar")
		or texto.contains("herramient") or texto.contains("equipo") or texto.contains("registro")
		or texto.contains("preparar") or texto.contains("apuntes")
	):
		# Una tarea doméstica ocupa un bloque largo y reconocible; evita que el
		# NPC cambie de puesto varias veces durante la hora previa a dormir.
		return 42
	if texto.contains("leer") or texto.contains("estudi") or texto.contains("investig") or texto.contains("observar"):
		return 18
	if texto.contains("forj") or texto.contains("hornear") or texto.contains("trabaj") or texto.contains("repar") or texto.contains("preparar"):
		return 24
	return 15


## Comienza el uso del puesto tanto si el NPC acaba de llegar como si ya estaba allí.
static func _iniciar_actividad_puesto_interior(
	npc: Creature,
	actividad: String,
	minutos: int,
	es_hogar: bool,
	destino_global: Vector2 = Vector2(INF, INF),
	posicion_mueble: Vector2 = Vector2(INF, INF)
) -> void:
	if not is_instance_valid(npc):
		return
	var clave_actividad := actividad.strip_edges().to_lower()
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_paseo_interior_activo", true)
	npc.set_meta("rutina_paseo_interior_actividad", clave_actividad)
	npc.set_meta("rutina_puesto_interior_en_uso", true)
	npc.set_meta("rutina_puesto_interior_inicio_minuto", posmod(minutos, 1440))
	npc.set_meta(
		"rutina_puesto_interior_duracion_minutos",
		obtener_duracion_actividad_interior(clave_actividad, es_hogar)
	)
	if destino_global.is_finite():
		npc.set_meta("rutina_puesto_interior_reservado", destino_global)
	if posicion_mueble.is_finite():
		npc.set_meta("rutina_puesto_interior_mueble_posicion", posicion_mueble)


static func actividad_interior_terminada(minuto_inicio: int, minuto_actual: int, duracion: int) -> bool:
	if minuto_inicio < 0 or minuto_inicio >= 1440 or minuto_actual < 0 or minuto_actual >= 1440:
		return false
	return posmod(minuto_actual - minuto_inicio, 1440) >= maxi(duracion, 1)

## El trabajo ya reservado sigue avanzando aunque el jugador no tenga abierto
## el interior. Sólo cuenta si el NPC permanece dentro, ocupa el puesto y
## terminó su bloque programado.
static func debe_completar_produccion_con_interior_cerrado(
	interior_activo: bool,
	npc_en_su_edificio: bool,
	puesto_en_uso: bool,
	actividad_terminada: bool
) -> bool:
	return not interior_activo and npc_en_su_edificio and puesto_en_uso and actividad_terminada


## El estado global del mapa no debe bloquear el trabajo en otros edificios.
static func interior_objetivo_activo(interior_activo: bool, interior_actual: String, edificio_id: String) -> bool:
	return interior_activo and interior_actual.strip_edges().to_lower() == edificio_id.strip_edges().to_lower()


## Una reserva en uso exige que el NPC siga físicamente en el puesto.
## Durante el trayecto basta con conservar una ruta activa hacia ese destino.
static func reserva_puesto_sigue_ocupada(
	distancia_al_puesto: float,
	distancia_llegada: float,
	puesto_en_uso: bool,
	ruta_activa: bool
) -> bool:
	if distancia_al_puesto <= maxf(distancia_llegada, 0.0):
		return true
	return not puesto_en_uso and ruta_activa


static func reserva_puesto_interior_vigente(npc: Creature) -> bool:
	if not is_instance_valid(npc) or npc.is_queued_for_deletion() or not npc.is_alive:
		return false
	if npc.get_meta("rutina_paseo_interior_activo", false) != true:
		return false
	var reserva: Variant = npc.get_meta("rutina_puesto_interior_reservado", null)
	if not reserva is Vector2:
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	return reserva_puesto_sigue_ocupada(
		npc.global_position.distance_to(reserva as Vector2),
		DISTANCIA_LLEGADA,
		bool(npc.get_meta("rutina_puesto_interior_en_uso", false)),
		is_instance_valid(movimiento) and movimiento.rutina_en_ejecucion()
	)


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


func configurar(
	atmosfera: WorldAtmosphere,
	zone_manager: Node,
	relationship_system: RelationshipSystemService = null,
	navigation_system: NPCNavigationSystem = null,
	world_items: GarliaWorldItems = null
) -> void:
	_world_atmosphere = atmosfera
	_zone_manager = zone_manager
	_relationship_system = relationship_system
	_npc_navigation_system = navigation_system
	_world_items = world_items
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
	var edificio := edificio_id.strip_edges().to_lower()
	return HOGARES_NPC.values().has(edificio) or edificio == "castillo"


static func obtener_indice_puesto_interior(
	nombre_npc: String,
	edificio_id: String,
	actividad: String,
	minutos: int,
	cantidad_puestos: int
) -> int:
	var cantidad := maxi(cantidad_puestos, 1)
	var nombre := nombre_npc.strip_edges().to_lower()
	var edificio := edificio_id.strip_edges().to_lower()
	var firma := nombre + "|" + edificio
	if es_ubicacion_hogar(edificio):
		firma += "|" + actividad.strip_edges().to_lower()
	else:
		firma += "|" + str(minutos / 5)
	return posmod(hash(firma), cantidad)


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


## Interrumpe una rutina y dirige al habitante hacia un refugio sin teletransportarlo.
## Las posiciones de los candidatos son locales a la escena actual del reino.
func iniciar_evacuacion_invasion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_interior: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	# El manager consulta a todos los habitantes en cada pulso. Sólo los que
	# están realmente cerca de una criatura (o cuando la amenaza ya entró al
	# núcleo del reino) deben abandonar su rutina; los demás siguen su día.
	if not hay_amenaza_interior:
		return false
	if not is_instance_valid(npc) or not is_instance_valid(_zona) or not _navegacion_lista():
		return false
	if bool(npc.get_meta("rutina_en_edificio", false)):
		# Quien ya está dentro de un edificio permanece resguardado.
		var entrada_actual := str(npc.get_meta("rutina_edificio_id", ""))
		if _zona.has_method("refugiar_npc_en_edificio"):
			_zona.call("refugiar_npc_en_edificio", npc, entrada_actual)
		npc.set_meta("invasion_evacuando", true)
		npc.set_meta("invasion_refugio_alcanzado", true)
		npc.set_meta("invasion_refugio_entrada_id", entrada_actual)
		return true
	var posicion_npc_local := _zona.to_local(npc.global_position)
	var candidatos_ordenados: Array[Dictionary] = []
	var claves_agregadas: Dictionary = {}
	if not hay_amenaza_interior:
		for candidato_variant in candidatos_refugio:
			if not candidato_variant is Dictionary:
				continue
			var candidato := candidato_variant as Dictionary
			if str(candidato.get("tipo", "")) == "castillo" and posicion_npc_local.distance_to(candidato.get("posicion", Vector2.INF)) <= maxf(distancia_castillo_maxima, 0.0):
				candidatos_ordenados.append(candidato)
				claves_agregadas[str(candidato.get("clave", ""))] = true
		var clave_hogar := candidatos_hogar_por_identidad(npc.get_nombre_visual())
		for candidato_variant in candidatos_refugio:
			if not candidato_variant is Dictionary:
				continue
			var candidato := candidato_variant as Dictionary
			var clave := str(candidato.get("clave", ""))
			if clave == clave_hogar and not claves_agregadas.has(clave):
				candidatos_ordenados.append(candidato)
				claves_agregadas[clave] = true
		var comercio_mas_cercano: Dictionary = {}
		var distancia_comercio := INF
		for candidato_variant in candidatos_refugio:
			if not candidato_variant is Dictionary:
				continue
			var candidato := candidato_variant as Dictionary
			if str(candidato.get("tipo", "")) not in ["comercio", "tienda"]:
				continue
			var posicion_comercio: Variant = candidato.get("posicion", null)
			if not posicion_comercio is Vector2:
				continue
			var distancia := posicion_npc_local.distance_to(posicion_comercio)
			if distancia < distancia_comercio:
				distancia_comercio = distancia
				comercio_mas_cercano = candidato
		if not comercio_mas_cercano.is_empty():
			var clave_comercio := str(comercio_mas_cercano.get("clave", ""))
			if not claves_agregadas.has(clave_comercio):
				candidatos_ordenados.append(comercio_mas_cercano)
				claves_agregadas[clave_comercio] = true
	var resto := candidatos_refugio.duplicate(true)
	resto.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return posicion_npc_local.distance_to(a.get("posicion", Vector2.INF)) < posicion_npc_local.distance_to(b.get("posicion", Vector2.INF))
	)
	for candidato in resto:
		var clave := str(candidato.get("clave", ""))
		if not claves_agregadas.has(clave):
			candidatos_ordenados.append(candidato)
			claves_agregadas[clave] = true

	var refugio: Dictionary = {}
	var destino_global := Vector2.ZERO
	var ruta := PackedVector2Array()
	for candidato in candidatos_ordenados:
		var posicion_candidato: Variant = candidato.get("posicion", null)
		if not posicion_candidato is Vector2 or not bool(candidato.get("seguro", false)):
			continue
		var destino_prueba := _zona.to_global(posicion_candidato)
		var ruta_prueba := _crear_ruta(npc.global_position, destino_prueba)
		if ruta_prueba.is_empty():
			continue
		refugio = candidato.duplicate(true)
		destino_global = destino_prueba
		ruta = ruta_prueba
		break
	if refugio.is_empty():
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		return false
	_finalizar_actividad_social(npc)
	npc.remove_meta("acercamiento_social_activo")
	npc.remove_meta("actividad_social_activa")
	npc.remove_meta("npc_objetivo_social")
	npc.remove_meta("npc_objetivo_social_reservado_por")
	npc.remove_meta("rutina_paseo_interior_activo")
	npc.set_meta("invasion_evacuando", true)
	npc.set_meta("invasion_refugio_alcanzado", false)
	npc.set_meta("invasion_refugio_clave", str(refugio.get("clave", "")))
	npc.set_meta("invasion_refugio_entrada_id", str(refugio.get("entrada_id", "")))
	npc.set_meta("invasion_destino_global", destino_global)
	npc.set_meta("invasion_ultima_posicion", npc.global_position)
	npc.set_meta("invasion_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("rutina_en_transito", true)
	movimiento.detener_por_rutina()
	movimiento.establecer_ruta(ruta)
	return true


func _actualizar_evacuacion_invasion(npc: Creature) -> void:
	if not is_instance_valid(npc) or bool(npc.get_meta("invasion_refugio_alcanzado", false)):
		return
	var destino_variant: Variant = npc.get_meta("invasion_destino_global", null)
	if not destino_variant is Vector2:
		return
	var destino := destino_variant as Vector2
	if npc.global_position.distance_to(destino) <= DISTANCIA_LLEGADA:
		var movimiento_llegada := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_llegada):
			movimiento_llegada.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		var entrada_id := str(npc.get_meta("invasion_refugio_entrada_id", ""))
		if not entrada_id.is_empty() and is_instance_valid(_zona) and _zona.has_method("refugiar_npc_en_edificio"):
			_zona.call("refugiar_npc_en_edificio", npc, entrada_id)
		npc.set_meta("invasion_refugio_alcanzado", true)
		return
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		return
	var ahora_ms := Time.get_ticks_msec()
	var ultima_posicion_variant: Variant = npc.get_meta("invasion_ultima_posicion", npc.global_position)
	var ultima_posicion := ultima_posicion_variant as Vector2 if ultima_posicion_variant is Vector2 else npc.global_position
	var ultimo_progreso_ms := int(npc.get_meta("invasion_ultimo_progreso_ms", ahora_ms))
	if npc.global_position.distance_to(ultima_posicion) >= 8.0:
		npc.set_meta("invasion_ultima_posicion", npc.global_position)
		npc.set_meta("invasion_ultimo_progreso_ms", ahora_ms)
		npc.remove_meta("invasion_reintentos")
		npc.remove_meta("invasion_reintento_ms")
	elif not movimiento.rutina_terminada() and ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms, 8.0, 3500
	):
		# Un NPC puede quedarse bloqueado sin que la ruta se marque como
		# terminada. Forzar una replanificación controlada evita que permanezca
		# eternamente intentando caminar contra el mismo obstáculo.
		movimiento.establecer_ruta(PackedVector2Array())
	if movimiento.rutina_terminada():
		var siguiente_reintento := int(npc.get_meta("invasion_reintento_ms", 0))
		if ahora_ms < siguiente_reintento:
			return
		var intentos := int(npc.get_meta("invasion_reintentos", 0)) + 1
		var identidad := npc.get_personaje_game_id().strip_edges()
		if identidad.is_empty():
			identidad = npc.get_nombre_visual().strip_edges().to_lower()
		npc.set_meta("invasion_reintentos", intentos)
		npc.set_meta("invasion_reintento_ms", ahora_ms + obtener_espera_reintento_ruta_ms(intentos, identidad + "|invasion"))
		var ruta_reintentada := _crear_ruta(npc.global_position, destino)
		if not ruta_reintentada.is_empty():
			movimiento.establecer_ruta(ruta_reintentada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("invasion_ultima_posicion", npc.global_position)
			npc.set_meta("invasion_ultimo_progreso_ms", ahora_ms)


## Libera a todos los habitantes cuando el evento termina; sus horarios se
## recalculan desde su posición real, sin devolverlos a sus anclas por fuerza.
func finalizar_evacuacion_invasion() -> void:
	for npc_variant in _obtener_npcs_torres():
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not bool(npc.get_meta("invasion_evacuando", false)):
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento):
			movimiento.detener_por_rutina()
		if is_instance_valid(_zona) and _zona.has_method("liberar_npc_de_refugio"):
			_zona.call("liberar_npc_de_refugio", npc)
		for clave in ["invasion_evacuando", "invasion_refugio_alcanzado", "invasion_refugio_clave", "invasion_refugio_entrada_id", "invasion_destino_global", "invasion_reintentos", "invasion_reintento_ms", "invasion_ultima_posicion", "invasion_ultimo_progreso_ms"]:
			npc.remove_meta(clave)
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")
	if not is_instance_valid(_world_atmosphere) or not is_instance_valid(_zone_manager) or not _navegacion_lista():
		return
	if str(_zone_manager.obtener_tipo_actual()) != "reino_torres":
		return
	var tiempo := _obtener_tiempo_actual()
	if not bool(tiempo.get("calendario_cargado", false)):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	for npc_variant in _obtener_npcs_torres():
		if npc_variant is Creature and is_instance_valid(npc_variant):
			_aplicar_rutina(npc_variant as Creature, dia_semana, minutos)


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

	# La lluvia modifica temporalmente las actividades al aire libre.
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

	var firma_anterior := str(npc.get_meta("rutina_firma", ""))
	var firma_diagnostico := str(npc.get_meta("rutina_diagnostico", ""))
	var diagnostico_actual := "%s|%s|%s|%d" % [clave_rutina, ubicacion, actividad, dia_semana]
	if firma_diagnostico != diagnostico_actual:
		print("NPCScheduleSystem: ", npc.get_nombre_visual(), " | día=", dia_semana + 1, " | minuto=", minutos, " | rutina=", clave_rutina, " | destino=", ubicacion, " | hogar=", hogar, " | rutinas_cargadas=", rutinas_variant.size() if rutinas_variant is Array else -1)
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
		var movimiento_actual := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if (
			not esta_dentro
			and npc.get_meta("rutina_destino_alcanzado", false) == true
		):
			return
		if not esta_dentro and movimiento_actual != null:
			if movimiento_actual.rutina_terminada():
				var destino_alcanzado: Variant = npc.get_meta("rutina_destino_global", null)
				if ha_llegado_a_destino(npc.global_position, destino_alcanzado):
					npc.set_meta("rutina_en_transito", false)
					_limpiar_reintentos_ruta(npc)
					if not edificio_id.is_empty():
						_marcar_npc_dentro_edificio(npc, edificio_id)
				else:
					# En destinos exteriores como la plaza, llegar dentro del
					# umbral es suficiente. No volver a lanzar AStar cada pocos
					# segundos intentando alcanzar el mismo punto exacto.
					movimiento_actual.detener_por_rutina()
					npc.set_meta("rutina_en_transito", false)
					npc.set_meta("rutina_destino_alcanzado", true)
					_limpiar_reintentos_ruta(npc)
					for clave_llegada in [
						"rutina_ultima_posicion_vigilada",
						"rutina_ultimo_progreso_ms",
						"rutina_ruta_fallida",
						"rutina_ruta_reintento_ms",
						"rutina_ruta_intentos",
						"rutina_reintento_firma",
						"rutina_ruta_reintentos_agotados"
					]:
						npc.remove_meta(clave_llegada)
			elif movimiento_actual.rutina_en_ejecucion():
				npc.set_meta("rutina_en_transito", true)
				# No contar el tiempo detenido por diálogos o cinemáticas como
				# atasco de navegación: esas pausas son intencionales.
				var movimiento_bloqueado: bool = (
					(npc.get_meta("conversacion_npc_bloqueada", false) == true)
					or (npc.get_meta("dialogo_rutina_pausada", false) == true)
					or (npc.get_meta("_conversacion_ambiental_activa", false) == true)
					or (npc.get_meta("cinematica_npc_activa", false) == true)
				)
				if movimiento_bloqueado:
					npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
					npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
					return
				var ahora_ms := Time.get_ticks_msec()
				var cediendo_paso: bool = npc.get_meta("rutina_cediendo_paso", false) == true
				var inicio_cesion_ms: int = int(npc.get_meta("rutina_cediendo_paso_desde_ms", ahora_ms))
				if cediendo_paso and ahora_ms - inicio_cesion_ms < 4500:
					# La espera en una puerta compartida es intencional, no un atasco.
					# La ventana es limitada para que una puerta bloqueada se recupere.
					npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
					npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)
					return
				if cediendo_paso:
					npc.remove_meta("rutina_cediendo_paso")
					npc.remove_meta("rutina_cediendo_paso_desde_ms")
				var ultima_posicion_variant: Variant = npc.get_meta("rutina_ultima_posicion_vigilada", npc.global_position)
				var ultima_posicion: Vector2 = ultima_posicion_variant if ultima_posicion_variant is Vector2 else npc.global_position
				var ultimo_progreso_ms := int(npc.get_meta("rutina_ultimo_progreso_ms", ahora_ms))
				if ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
					# El destino se conserva; el siguiente ciclo lo recalcula
					# desde la posición actual tras una pausa breve.
					movimiento_actual.detener_por_rutina()
					npc.set_meta("rutina_en_transito", false)
					_programar_reintento_ruta(npc, ahora_ms, firma_nueva)
					npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)
					npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
					if str(npc.get_meta("rutina_atasco_firma", "")) != firma_nueva:
						push_warning("NPCScheduleSystem: ruta bloqueada para " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se recalculará.")
						npc.set_meta("rutina_atasco_firma", firma_nueva)
				elif npc.global_position.distance_to(ultima_posicion) >= 8.0:
					_limpiar_reintentos_ruta(npc)
					npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
					npc.set_meta("rutina_ultimo_progreso_ms", ahora_ms)
				# Mantener activo el cuerpo que procesa el movimiento incluso si
				# otra rutina o transición pausó temporalmente al NPC.
				npc.set_process(true)
				npc.set_physics_process(true)
			else:
				# Las rutas fallidas se reintentan con pausa para no recalcular AStar cada tick.
				var ruta_fallida: bool = npc.get_meta("rutina_ruta_fallida", false) == true
				var reintentos_agotados: bool = npc.get_meta("rutina_ruta_reintentos_agotados", false) == true
				var reintento_en := int(npc.get_meta("rutina_ruta_reintento_ms", 0))
				if ruta_fallida and reintentos_agotados:
					# Un destino de ocio imposible no debe dejar al NPC bloqueado
					# durante todo el intervalo. Excluir sólo ese lugar para esta
					# decisión y permitir que el selector elija otra opción viable.
					var clave_rutina_fallida := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
					var es_ocio_fallido := clave_rutina_fallida.begins_with("ocio_") or clave_rutina_fallida.begins_with("dia_libre")
					var actividad_ocio_fallida := str(npc.get_meta("npc_mind_actividad", "")).strip_edges()
					var ubicacion_ocio_fallida := str(npc.get_meta("rutina_ubicacion", "")).strip_edges().to_lower()
					var clave_ocio_fallida := str(npc.get_meta("npc_mind_decision_key", ""))
					if (
						es_ocio_fallido
						and not actividad_ocio_fallida.is_empty()
						and not ubicacion_ocio_fallida.is_empty()
						and not clave_ocio_fallida.is_empty()
					):
						var fallo_ya_registrado := (
							str(npc.get_meta("npc_mind_ocio_destino_fallido", "")) == ubicacion_ocio_fallida
							and str(npc.get_meta("npc_mind_ocio_destino_fallido_key", "")) == clave_ocio_fallida
						)
						if not fallo_ya_registrado:
							npc.set_meta("npc_mind_ocio_destino_fallido", ubicacion_ocio_fallida)
							npc.set_meta("npc_mind_ocio_destino_fallido_key", clave_ocio_fallida)
							npc.set_meta("npc_mind_reconsideracion_pendiente", true)
						return
					return
				if ruta_fallida and Time.get_ticks_msec() < reintento_en:
					return
				var destino_guardado: Variant = npc.get_meta("rutina_destino_global", null)
				var destino_reintento: Vector2 = edificio.get("pos", POSICIONES[ubicacion]) + Vector2(0.0, 28.0)
				var destino_respaldo_global := _zona.to_global(destino_reintento)
				var destino_reintento_global := resolver_destino_reintento(
					destino_guardado, destino_respaldo_global
				)
				if npc.global_position.distance_to(destino_reintento_global) <= DISTANCIA_LLEGADA:
					npc.set_meta("rutina_en_transito", false)
					_limpiar_reintentos_ruta(npc)
					if not edificio_id.is_empty():
						_marcar_npc_dentro_edificio(npc, edificio_id)
				else:
					var ruta_reintento := _crear_ruta(npc.global_position, destino_reintento_global)
					if not ruta_reintento.is_empty():
						movimiento_actual.establecer_ruta(ruta_reintento)
						npc.set_meta("rutina_en_transito", true)
						npc.set_meta("rutina_ruta_fallida", false)
						npc.remove_meta("rutina_ruta_reintento_ms")
						npc.set_meta("rutina_ultima_posicion_vigilada", npc.global_position)
						npc.set_meta("rutina_ultimo_progreso_ms", Time.get_ticks_msec())
						npc.set_meta("rutina_error_firma", "")
					else:
						_programar_reintento_ruta(npc, Time.get_ticks_msec(), firma_nueva)
						if str(npc.get_meta("rutina_error_firma", "")) != firma_nueva:
							push_warning("NPCScheduleSystem: no se pudo reanudar la ruta de " + npc.get_nombre_visual() + " hacia " + ubicacion + "; se reintentará.")
							npc.set_meta("rutina_error_firma", firma_nueva)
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
		print("NPCScheduleSystem: ", npc.get_nombre_visual(), " -> ", ubicacion, " (", actividad, ") | puntos de ruta: ", ruta.size())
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
	var texto := actividad.strip_edges().to_lower()
	return texto == "comer" or texto.begins_with("comer_") or texto in ["almorzar", "cenar", "desayunar"]


static func _obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	if not is_instance_valid(contenedor):
		return resultado
	var mesas := _obtener_muebles_por_tokens(contenedor, ["mesa"])
	if mesas.is_empty():
		return resultado
	var asientos := _obtener_muebles_por_tokens(contenedor, ["silla", "asiento"])
	for asiento in asientos:
		for mesa in mesas:
			if asiento.position.distance_to(mesa.position) <= 112.0:
				resultado.append(asiento)
				break
	return resultado


## Devuelve los sprites de mobiliario cuyo nombre coincide con los tokens dados.
## Prioriza el orden de los tokens y conserva el orden de hijos dentro de cada tipo.
static func _obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	var encontrados: Array[Sprite2D] = []
	if not is_instance_valid(contenedor) or tokens.is_empty():
		return encontrados
	# El orden de tokens expresa prioridad de estación; dentro de cada tipo
	# se conserva el orden de hijos para que la selección siga siendo estable.
	for token_variant in tokens:
		var token := str(token_variant).strip_edges().to_lower()
		if token.is_empty():
			continue
		for hijo in contenedor.get_children():
			if not hijo is Sprite2D:
				continue
			var mueble := hijo as Sprite2D
			if encontrados.has(mueble):
				continue
			var nombre_mueble := str(mueble.name).strip_edges().to_lower()
			if nombre_mueble.contains(token):
				encontrados.append(mueble)
	return encontrados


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


## Agrupa a los asistentes según sus vínculos reales y distribuye sus
## desplazamientos durante la fase para que no abandonen todos la conversación.
func _actualizar_movimiento_reunion_castillo(npc: Creature, minutos: int) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_zona) or not _navegacion_lista():
		return
	var fase := maxi(0, int((minutos - 1260) / 45))
	var inicio_fase := 1260 + fase * 45
	var id_npc := npc.get_personaje_game_id().strip_edges()
	var retraso := posmod(hash(id_npc if not id_npc.is_empty() else npc.get_nombre_visual()), 9)
	if minutos < inicio_fase + retraso:
		return

	var habitantes: Array[Creature] = []
	for nodo in _obtener_npcs_torres():
		if nodo is Creature and is_instance_valid(nodo) and not nodo.is_queued_for_deletion():
			var asistente := nodo as Creature
			var asiste_reunion := (
				asistente.is_alive
				and (
					asistente == npc
					or str(asistente.get_meta("rutina_actual", "")) == "reunion_nocturna_castillo"
				)
			)
			if asiste_reunion:
				habitantes.append(asistente)
	habitantes.sort_custom(func(a: Creature, b: Creature) -> bool:
		var id_a := a.get_personaje_game_id().strip_edges()
		var id_b := b.get_personaje_game_id().strip_edges()
		return id_a < id_b if id_a != id_b else a.get_nombre_visual() < b.get_nombre_visual()
	)
	var ids_asistentes: Array[String] = []
	for asistente in habitantes:
		var id_asistente := asistente.get_personaje_game_id().strip_edges()
		ids_asistentes.append(id_asistente if not id_asistente.is_empty() else asistente.get_nombre_visual().to_lower())
	var firma_asistentes := "|".join(ids_asistentes)
	if (
		int(npc.get_meta("reunion_castillo_fase", -1)) == fase
		and str(npc.get_meta("reunion_castillo_firma_asistentes", "")) == firma_asistentes
	):
		return
	var grupos := _formar_grupos_sociales_castillo(habitantes)
	var grupo_npc := -1
	var puesto_npc := -1
	for indice_grupo in range(grupos.size()):
		var grupo: Array = grupos[indice_grupo]
		var indice_puesto := grupo.find(npc)
		if indice_puesto >= 0:
			grupo_npc = indice_grupo
			puesto_npc = indice_puesto
			break
	if grupo_npc < 0:
		return

	# Doce sectores separados para hasta 36 asistentes en grupos de tres.
	# Si el elenco crece, las filas adicionales se calculan sin reutilizar plazas.
	var centros: Array[Vector2] = []
	for fila in range(3):
		for columna in range(4):
			centros.append(Vector2(-165.0 + columna * 110.0, -100.0 + fila * 100.0))
	var centro_grupo: Vector2
	if grupo_npc < centros.size():
		centro_grupo = centros[grupo_npc]
	else:
		var fila_extra := int(grupo_npc / 4)
		var columna_extra := posmod(grupo_npc, 4)
		centro_grupo = Vector2(-165.0 + columna_extra * 110.0, -100.0 + fila_extra * 100.0)
	var offsets: Array[Vector2] = [
		Vector2(-24.0, 0.0), Vector2(24.0, 0.0), Vector2(0.0, 22.0)
	]
	var contenedor_npc := npc.get_parent() as Node2D
	if not is_instance_valid(contenedor_npc):
		return
	var cantidad_integrantes := maxi(1, (grupos[grupo_npc] as Array).size())
	var puesto_destino := posmod(puesto_npc + fase, cantidad_integrantes)
	puesto_destino = mini(puesto_destino, offsets.size() - 1)
	var destino_global := contenedor_npc.to_global(centro_grupo + offsets[puesto_destino])
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		return
	if npc.global_position.distance_to(destino_global) > DISTANCIA_LLEGADA:
		var ruta := _crear_ruta(npc.global_position, destino_global)
		if not ruta.is_empty():
			movimiento.establecer_ruta(ruta)
			npc.set_meta("rutina_en_transito", true)
		else:
			movimiento.detener_por_rutina()
			npc.set_meta("rutina_en_transito", false)
	else:
		movimiento.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
	var tiempo_actual := _obtener_tiempo_actual()
	var fecha_reunion := "%s:%s" % [str(tiempo_actual.get("anio", 0)), str(tiempo_actual.get("dia", 1))]
	var nombres_grupo: Array[String] = []
	for integrante_variant in grupos[grupo_npc]:
		if integrante_variant is Creature and is_instance_valid(integrante_variant):
			nombres_grupo.append((integrante_variant as Creature).get_nombre_visual())
	for integrante_variant in grupos[grupo_npc]:
		if integrante_variant is Creature and is_instance_valid(integrante_variant):
			var integrante := integrante_variant as Creature
			integrante.set_meta("grupo_social_castillo_id", grupo_npc)
			integrante.set_meta("grupo_social_castillo_nombres", nombres_grupo.duplicate())
			integrante.set_meta("puesto_social_castillo", grupos[grupo_npc].find(integrante))
			integrante.set_meta("reunion_castillo_dia", fecha_reunion)
	npc.set_meta("reunion_castillo_fase", fase)
	npc.set_meta("reunion_castillo_firma_asistentes", firma_asistentes)


## Construye grupos de hasta tres personas priorizando amistades y vínculos
## positivos. Los NPC sin una relación destacable conservan un espacio propio.
func _formar_grupos_sociales_castillo(habitantes: Array[Creature]) -> Array:
	var grupos: Array = []
	var disponibles: Array[Creature] = habitantes.duplicate()
	while not disponibles.is_empty():
		var primero: Creature = disponibles.pop_front()
		var grupo: Array[Creature] = [primero]
		var mejor_indice := -1
		var mejor_puntuacion := 8.0
		for indice in range(disponibles.size()):
			var puntuacion := _puntuacion_vinculo_castillo(primero, disponibles[indice])
			if puntuacion > mejor_puntuacion:
				mejor_puntuacion = puntuacion
				mejor_indice = indice
		if mejor_indice >= 0:
			grupo.append(disponibles.pop_at(mejor_indice))
			var mejor_tercero := -1
			var mejor_media := 6.0
			for indice in range(disponibles.size()):
				var candidato: Creature = disponibles[indice]
				var media := (
					_puntuacion_vinculo_castillo(grupo[0], candidato)
					+ _puntuacion_vinculo_castillo(grupo[1], candidato)
				) * 0.5
				if media > mejor_media:
					mejor_media = media
					mejor_tercero = indice
			if mejor_tercero >= 0:
				grupo.append(disponibles.pop_at(mejor_tercero))
		grupos.append(grupo)
	return grupos


## La puntuación combina amistad, confianza, afecto, colaboración y respeto;
## la tensión reduce la afinidad. No crea vínculos cuando los datos son neutros.
func _puntuacion_vinculo_castillo(a: Creature, b: Creature) -> float:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return -100.0
	var id_a := a.get_personaje_game_id().strip_edges()
	var id_b := b.get_personaje_game_id().strip_edges()
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return -100.0
	var relacion: Dictionary = RelationshipSystem.obtener_relacion_entre_npc(id_a, id_b)
	if relacion.is_empty():
		return 0.0
	return (
		float(relacion.get("amistad", 0.0)) * 0.35
		+ float(relacion.get("confianza", 0.0)) * 0.20
		+ float(relacion.get("afecto", 0.0)) * 0.20
		+ float(relacion.get("colaboracion", 0.0)) * 0.15
		+ float(relacion.get("respeto", 0.0)) * 0.10
		- float(relacion.get("tension", 0.0)) * 0.35
	)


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
	if not is_instance_valid(npc) or not is_instance_valid(_world_atmosphere):
		return
	var actividad := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	if actividad == "cenar" or actividad == "desayunar":
		_registrar_consumo_pan_habitante(npc, edificio_id, actividad)
		return
	if not actividad.begins_with("comprar_"):
		return
	var dia := _clave_fecha_actual()
	if dia.is_empty():
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return

	# El comercio de Saira es el punto de compra minorista conectado a una transacción
	# real. El artículo y su precio salen del catálogo compartido, nunca de un ID
	# o precio duplicado en la rutina del NPC.
	if actividad == "comprar_pan" and edificio_id.strip_edges().to_lower() == "casa_comercio":
		var cuenta := GameState.obtener_cuenta_hogar(personaje_id)
		if cuenta.is_empty():
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "cuenta_no_configurada"
			}
			return
		if not is_instance_valid(_world_items):
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "catalogo_no_disponible"
			}
			return
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var item_id := str(pan.get("item_id", "")).strip_edges()
		if item_id.is_empty():
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "pan_no_en_catalogo"
			}
			return
		var inventario: Dictionary = cuenta.get("inventario", {})
		var cantidad_actual := int(inventario.get(item_id, 0))
		var perfil_economico := _obtener_perfil_economico_npc(npc)
		var reserva_objetivo := maxi(0, int(perfil_economico.get("reserva_pan_objetivo", 2)))
		var presupuesto_pan := maxi(0, int(perfil_economico.get("presupuesto_pan_diario", 8)))
		var cantidad_a_comprar := maxi(0, reserva_objetivo - cantidad_actual)
		if cantidad_a_comprar == 0:
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "reserva_diaria_completa", "cantidad": cantidad_actual
			}
			return
		var precio_base := COMMERCE_SERVICE.precio_base_catalogo(pan, 10)
		var precio := COMMERCE_SERVICE.calcular_precio_compra(precio_base)
		if precio > 0:
			cantidad_a_comprar = mini(cantidad_a_comprar, int(floor(float(presupuesto_pan) / float(precio))))
		if cantidad_a_comprar <= 0:
			npc.datos["ultima_intencion_compra"] = {
				"dia": dia, "tienda": edificio_id, "actividad": actividad,
				"estado": "presupuesto_diario_insuficiente", "presupuesto": presupuesto_pan
			}
			return
		var transaccion_id := "rutina:%s:%s:comprar_pan" % [personaje_id, dia]
		var resultado: Dictionary = GameState.ejecutar_compra_hogar(
			personaje_id, edificio_id, item_id, cantidad_a_comprar, precio,
			"Torres", dia, transaccion_id, "saira"
		)
		npc.datos["ultima_intencion_compra"] = {
			"dia": dia, "tienda": edificio_id, "actividad": actividad,
			"estado": "completada" if bool(resultado.get("ok", false)) else str(resultado.get("error", "compra_rechazada"))
		}
		if bool(resultado.get("ok", false)):
			var compras_variant: Variant = npc.get_meta("compras_realizadas", {})
			var compras: Dictionary = compras_variant.duplicate(true) if compras_variant is Dictionary else {}
			compras[dia + "|" + actividad] = resultado.get("transaccion", {}).duplicate(true)
			npc.set_meta("compras_realizadas", compras)
			npc.datos["ultima_compra_verificada"] = resultado.get("transaccion", {}).duplicate(true)
		return

	# Otras rutinas aún representan una visita/intención: no se registran como
	# compras ni como consumo mientras no tengan artículo canónico y cuenta.
	var articulos := {
		"comprar_comida": "comida preparada",
		"comprar_mercaderia": "artículos de uso diario",
		"comprar_articulos": "artículos variados"
	}
	npc.datos["ultima_intencion_compra"] = {
		"dia": dia,
		"tienda": edificio_id,
		"actividad": actividad,
		"articulo": str(articulos.get(actividad, "provisiones")),
		"estado": "sin_transaccion_configurada"
	}


func _registrar_nomina_diaria_npc(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(SupabaseClient):
		return
	var perfil := _obtener_perfil_economico_npc(npc)
	if perfil.is_empty():
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if bool(perfil.get("patrimonio_familiar", false)) and not personaje_id.is_empty():
		# Abel dispone del patrimonio de la familia real. Se inicializa una sola
		# vez como acceso patrimonial, no como salario ni ingreso diario.
		if GameState.obtener_cuenta_hogar(personaje_id).is_empty():
			GameState.configurar_cuenta_hogar(personaje_id, 1000000)
	if personaje_id.is_empty():
		return
	var dia := _clave_fecha_actual()
	if dia.is_empty():
		return
	var pagador_tipo := str(perfil.get("pagador_tipo", "")).strip_edges()
	var pagador_clave := str(perfil.get("pagador_clave", "")).strip_edges()
	var modalidad := str(perfil.get("modalidad_ingreso", ""))
	if modalidad == "salario_fijo":
		var salario := int(perfil.get("salario_diario", 0))
		if salario > 0 and not pagador_tipo.is_empty() and not pagador_clave.is_empty():
			var referencia_nomina := "nomina:%s:%s" % [personaje_id, dia]
			var pago: Dictionary = GameState.pagar_salario_diario_hogar(
				personaje_id, pagador_tipo, pagador_clave, salario,
				"Torres", dia, referencia_nomina
			)
			npc.datos["ultima_nomina"] = pago.get("nomina", {}).duplicate(true) if bool(pago.get("ok", false)) else {
				"dia": dia, "estado": str(pago.get("error", "pago_rechazado"))
			}
	var bono := int(perfil.get("bono_diario", 0))
	if bono > 0 and not pagador_tipo.is_empty() and not pagador_clave.is_empty():
		var referencia_bono := "bono:%s:%s" % [personaje_id, dia]
		var pago_bono: Dictionary = GameState.pagar_bono_diario_hogar(
			personaje_id, pagador_tipo, pagador_clave, bono,
			"Torres", dia, referencia_bono
		)
		npc.datos["ultimo_bono_diario"] = pago_bono.get("nomina", {}).duplicate(true) if bool(pago_bono.get("ok", false)) else {
			"dia": dia, "estado": str(pago_bono.get("error", "bono_rechazado"))
		}


func _obtener_perfil_economico_npc(npc: Creature) -> Dictionary:
	if not is_instance_valid(npc) or not is_instance_valid(SupabaseClient):
		return {}
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty() or not SupabaseClient.has_method("obtener_perfil_economico_personaje"):
		return {}
	return SupabaseClient.call("obtener_perfil_economico_personaje", personaje_id) as Dictionary


## Cada aldeano mantiene una reserva de dos panes: uno para la cena
## del día y otro para el desayuno siguiente. El consumo se registra al comer.
func _registrar_consumo_pan_habitante(npc: Creature, edificio_id: String, actividad: String) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_world_atmosphere):
		return
	if not es_ubicacion_hogar(edificio_id):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = npc.get_nombre_visual().strip_edges().to_lower()
	if personaje_id.is_empty():
		return
	var cuenta := GameState.obtener_cuenta_hogar(personaje_id)
	if cuenta.is_empty() or not is_instance_valid(_world_items):
		return
	var pan := _world_items.buscar_item_por_nombre("Pan")
	var item_id := str(pan.get("item_id", "")).strip_edges()
	if item_id.is_empty():
		return
	var dia := _clave_fecha_actual()
	if dia.is_empty():
		return
	var evento_id := "rutina:%s:%s:%s" % [personaje_id, dia, actividad]
	var resultado: Dictionary = GameState.consumir_inventario_hogar(
		personaje_id, item_id, 1, "Torres", dia, evento_id
	)
	npc.datos["ultimo_consumo_pan"] = {
		"dia": dia,
		"actividad": actividad,
		"estado": "completado" if bool(resultado.get("ok", false)) else str(resultado.get("error", "consumo_rechazado"))
	}


## Evita que Ivo programe la compra de pan cuando Elian no trabaja
## en la panadería en ese tramo. No modifica la rutina del panadero.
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
func _actualizar_rutina_interior(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	if not is_instance_valid(npc):
		return
	if (npc.get_meta("cinematica_npc_activa", false) == true):
		_detener_animacion_actividad_interior(npc)
		if (npc.get_meta("rutina_paseo_interior_activo", false) == true):
			_detener_paseo_interior(npc)
		return
	if npc.get_meta("dialogo_rutina_pausada", false) == true:
		# El diálogo con el jugador congela la tarea sin borrar ruta ni reserva.
		_detener_animacion_actividad_interior(npc)
		return
	if npc.get_meta("_conversacion_ambiental_activa", false) == true:
		_detener_animacion_actividad_interior(npc)
		if npc.get_meta("rutina_paseo_interior_activo", false) == true:
			_detener_paseo_interior(npc)
		return
	if edificio_id == "castillo":
		return
	var interior_activo: bool = (_zona.get("_interior_activo") == true) if is_instance_valid(_zona) else false
	var interior_actual := str(_zona.get("_entrada_interior_id")) if is_instance_valid(_zona) else ""
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	var padre_npc := npc.get_parent()
	var esta_en_cuarto := is_instance_valid(padre_npc) and str(padre_npc.name) == "Habitacion_" + edificio_id
	if not interior_activo or interior_actual != edificio_id or not esta_en_cuarto:
		var paseo_activo_cerrado: bool = bool(npc.get_meta("rutina_paseo_interior_activo", false))
		var puesto_activo_cerrado: bool = bool(npc.get_meta("rutina_puesto_interior_en_uso", false))
		if paseo_activo_cerrado and puesto_activo_cerrado and esta_en_cuarto:
			var actividad_cerrada := resolver_actividad_paseo_interior(
				str(npc.get_meta("rutina_paseo_interior_actividad", "")),
				actividad
			)
			var inicio_cerrado := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minutos))
			var duracion_cerrada := int(npc.get_meta("rutina_puesto_interior_duracion_minutos", 15))
			var terminada_cerrado := actividad_interior_terminada(inicio_cerrado, minutos, duracion_cerrada)
			var interior_objetivo_abierto := interior_objetivo_activo(
				interior_activo, interior_actual, edificio_id
			)
			if debe_completar_produccion_con_interior_cerrado(
				interior_objetivo_abierto, esta_en_cuarto, puesto_activo_cerrado, terminada_cerrado
			):
				# El NPC ya terminó su bloque real de trabajo. No depende de que
				# el jugador entre al edificio para confirmar la producción.
				_registrar_produccion_actividad_interior(npc, edificio_id, actividad_cerrada, minutos)
				_detener_animacion_actividad_interior(npc)
				_detener_paseo_interior(npc)
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 1, 1440))
			return
		_detener_animacion_actividad_interior(npc)
		if paseo_activo_cerrado:
			_detener_paseo_interior(npc)
		return
	if not is_instance_valid(movimiento):
		return
	if (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	if (npc.get_meta("rutina_paseo_interior_activo", false) == true):
		var actividad_paseo := resolver_actividad_paseo_interior(
			str(npc.get_meta("rutina_paseo_interior_actividad", "")),
			actividad
		)
		if npc.get_meta("rutina_puesto_interior_en_uso", false) == true:
			var inicio_actividad := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minutos))
			var duracion_actividad := int(npc.get_meta("rutina_puesto_interior_duracion_minutos", 15))
			if not actividad_interior_terminada(inicio_actividad, minutos, duracion_actividad):
				# La agenda puede cambiar mientras el NPC termina su bloque.
				# Mantener también la postura de la actividad reservada evita que
				# la animación represente la tarea siguiente antes de tiempo.
				npc.set_meta(
					"postura_npc",
					obtener_postura_actividad_interior(actividad_paseo, minutos)
				)
				return
			# Si una receta canónica declara esta estación y actividad, confirmar
			# el resultado en las existencias del edificio antes de liberar el puesto.
			_registrar_produccion_actividad_interior(npc, edificio_id, actividad_paseo, minutos)
			_detener_animacion_actividad_interior(npc)
			_detener_paseo_interior(npc)
			npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 1, 1440))
			return
		if actividad_paseo != actividad.strip_edges().to_lower():
			# Un cambio de tarea dentro del mismo edificio invalida el destino
			# anterior: vuelve a elegir puesto con las preferencias actuales.
			_detener_paseo_interior(npc)
			npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos, 1440))
		elif movimiento.rutina_terminada():
			var puesto_guardado: Variant = npc.get_meta("rutina_puesto_interior_reservado", null)
			if puesto_guardado is Vector2:
				var distancia_puesto := npc.global_position.distance_to(puesto_guardado)
				if distancia_puesto > DISTANCIA_LLEGADA:
					# Si la ruta terminó lejos del puesto (por ejemplo, tras
					# reconstruir navegación), reintentar antes de dar la tarea
					# por completada.
					var ruta_reanudada := _crear_ruta(npc.global_position, puesto_guardado)
					if not ruta_reanudada.is_empty():
						movimiento.establecer_ruta(ruta_reanudada)
						npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
						npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", Time.get_ticks_msec())
						npc.set_meta("rutina_en_transito", true)
						return
					# No iniciar la actividad en una posición distinta del mueble:
					# si la ruta ya no existe, liberar el puesto y volver a elegirlo
					# tras una pausa breve, evitando una reserva fantasma.
					_detener_paseo_interior(npc)
					npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 2, 1440))
					return
			_iniciar_actividad_puesto_interior(
				npc,
				actividad_paseo,
				minutos,
				es_ubicacion_hogar(edificio_id)
			)
			return
		else:
			var ahora_ms := Time.get_ticks_msec()
			var ultima_posicion: Variant = npc.get_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
			var ultimo_progreso_ms := int(npc.get_meta("rutina_puesto_interior_ultimo_progreso_ms", ahora_ms))
			if not ultima_posicion is Vector2:
				ultima_posicion = npc.global_position
			if (ultima_posicion as Vector2).distance_to(npc.global_position) >= 8.0:
				npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
				npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", ahora_ms)
			elif ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
				# Una ruta interior bloqueada no debe retener el puesto ni al NPC.
				_detener_paseo_interior(npc)
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 2, 1440))
				return
			return
	var siguiente := int(npc.get_meta("rutina_paseo_interior_siguiente", -1))
	if siguiente < 0:
		var espera_inicial := 1 + posmod(hash(npc.get_nombre_visual() + "|" + edificio_id), 6)
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + espera_inicial, 1440))
		return
	if posmod(minutos - siguiente, 1440) > 720:
		return
	# Primero busca un puesto junto al mueble que corresponde a la tarea.
	# Si el edificio no tiene ese mueble, conserva los puntos de paseo generales.
	var puntos: Array[Vector2] = []
	var posiciones_muebles_por_puesto: Array[Vector2] = []
	var postura := obtener_postura_actividad_interior(actividad, minutos)
	npc.set_meta("postura_npc", postura)
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")
	var actividad_mueble := "dormir" if postura == "dormir" else ("sentarse" if postura == "sentado" else actividad)
	var preferencias: Array[String] = NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar(actividad_mueble) if es_ubicacion_hogar(edificio_id) else obtener_preferencias_mueble_actividad(actividad_mueble)
	if not preferencias.is_empty():
		var muebles_candidatos: Array[Sprite2D] = []
		if _es_actividad_comida(actividad):
			muebles_candidatos = _obtener_asientos_junto_a_mesa(npc.get_parent())
			if muebles_candidatos.is_empty():
				# No convertir una comida en una pausa sentada en cualquier rincón:
				# esperar a que exista un conjunto mesa/asiento válido.
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
				return
		else:
			muebles_candidatos = _obtener_muebles_por_tokens(npc.get_parent(), preferencias)
		for mueble in muebles_candidatos:
			if not is_instance_valid(mueble.texture):
				continue
			var nombre_mueble := mueble.name.strip_edges().to_lower()
			var semiancho := mueble.texture.get_width() * absf(mueble.scale.x) * 0.5
			var semialto := mueble.texture.get_height() * absf(mueble.scale.y) * 0.5
			var puesto := mueble.position + Vector2(0.0, semialto + 12.0)
			if nombre_mueble.contains("cama") or nombre_mueble.contains("litera"):
				puesto = mueble.position + Vector2(semiancho + 12.0, 0.0)
			puntos.append(puesto)
			posiciones_muebles_por_puesto.append(mueble.position)
	if puntos.is_empty():
		puntos = [
			Vector2(-42.0, 12.0), Vector2(42.0, 12.0),
			Vector2(0.0, -18.0), Vector2(0.0, 38.0)
		]
		for _punto_respaldo in puntos:
			posiciones_muebles_por_puesto.append(Vector2(INF, INF))
	# Cada personaje usa un orden distinto y no todos parten al mismo tiempo.
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var indice := obtener_indice_puesto_interior(nombre, edificio_id, actividad, minutos, puntos.size())
	var destino_local := Vector2.ZERO
	var mueble_seleccionado_local := Vector2(INF, INF)
	var destino_disponible := false
	var ruta_seleccionada := PackedVector2Array()
	var contenedor := npc.get_parent() as Node2D
	if not is_instance_valid(contenedor):
		return
	# Convierte una sola vez y prueba primero el puesto más cercano. El orden
	# estable sólo desempata distancias iguales; evita cruces innecesarios.
	var posiciones_globales: Array[Vector2] = []
	for punto in puntos:
		posiciones_globales.append(contenedor.to_global(punto))
	var orden_puntos := NPC_SCHEDULE_RULES.ordenar_indices_puestos_por_distancia(
		posiciones_globales, npc.global_position, indice
	)
	# La lista no cambia mientras se prueban los puntos: reutilizar una sola
	# instantánea evita volver a consultar el grupo por cada mueble candidato.
	var otros_npcs := _obtener_npcs_torres()
	for indice_punto in orden_puntos:
		var candidato: Vector2 = puntos[indice_punto]
		var candidato_global: Vector2 = posiciones_globales[indice_punto]
		# Se comprueba tanto la posición actual como el puesto reservado por
		# otro NPC que todavía está caminando hacia él.
		if puesto_interior_ocupado(npc, otros_npcs, candidato_global):
			continue
		if npc.global_position.distance_to(candidato_global) <= DISTANCIA_LLEGADA:
			destino_local = candidato
			mueble_seleccionado_local = posiciones_muebles_por_puesto[indice_punto]
			destino_disponible = true
			break
		# No usar una ruta directa de un solo segmento: el mueble, las paredes
		# y otros obstáculos del interior también deben respetar la malla AStar.
		var ruta_candidata := PackedVector2Array()
		if _navegacion_lista():
			ruta_candidata = _crear_ruta(npc.global_position, candidato_global)
		else:
			# La agenda puede probarse aisladamente sin mundo ni malla. En runtime
			# actualizar() exige navegación lista antes de ejecutar estas rutinas.
			ruta_candidata.append(candidato_global)
		if ruta_candidata.is_empty():
			continue
		destino_local = candidato
		mueble_seleccionado_local = posiciones_muebles_por_puesto[indice_punto]
		ruta_seleccionada = ruta_candidata
		destino_disponible = true
		break
	if not destino_disponible:
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
		return
	var destino_global := contenedor.to_global(destino_local)
	if npc.global_position.distance_to(destino_global) <= DISTANCIA_LLEGADA:
		# Si ya estaba junto al puesto, iniciar la actividad igual que al llegar
		# caminando. Antes sólo se aplazaba el intento y nunca entraba en uso.
		_iniciar_actividad_puesto_interior(
			npc,
			actividad,
			minutos,
			es_ubicacion_hogar(edificio_id),
			destino_global,
			mueble_seleccionado_local
		)
		return
	if ruta_seleccionada.is_empty():
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
		return
	movimiento.establecer_ruta(ruta_seleccionada)
	npc.set_meta("rutina_puesto_interior_reservado", destino_global)
	if mueble_seleccionado_local.is_finite():
		npc.set_meta("rutina_puesto_interior_mueble_posicion", mueble_seleccionado_local)
	else:
		npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
	npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("rutina_paseo_interior_activo", true)
	npc.set_meta("rutina_paseo_interior_actividad", actividad.strip_edges().to_lower())
	npc.set_meta("rutina_en_transito", true)


## Mientras un puesto sigue ocupado, la animación representa la actividad
## reservada aunque la agenda ya haya seleccionado la siguiente.
static func resolver_actividad_animacion_interior(
	actividad_actual: String,
	actividad_reservada: String,
	puesto_en_uso: bool
) -> String:
	if puesto_en_uso and not actividad_reservada.strip_edges().is_empty():
		return actividad_reservada.strip_edges().to_lower()
	return actividad_actual.strip_edges().to_lower()


## Recupera la actividad reservada antes de completar su producción.
## Si la metadata se perdió durante una restauración, usa la actividad vigente.
static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	var guardada := actividad_guardada.strip_edges().to_lower()
	if not guardada.is_empty():
		return guardada
	return actividad_programada.strip_edges().to_lower()


func _registrar_produccion_actividad_interior(
	npc: Creature,
	edificio_id: String,
	actividad: String,
	minutos: int
) -> void:
	if not is_instance_valid(npc):
		return
	if edificio_id != "panaderia" and edificio_id != "forja":
		return
	if not is_instance_valid(_world_items):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio_id, actividad, minutos, "catalogo_no_disponible"
		))
		return
	var receta := _world_items.buscar_receta_para_actividad(edificio_id, actividad)
	if receta.is_empty():
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio_id, actividad, minutos, "receta_no_configurada"
		))
		return
	var game_state := get_node_or_null("/root/GameState")
	if is_instance_valid(game_state) and es_actividad_horneado_pan(edificio_id, actividad, receta):
		_abastecer_ingredientes_desde_saira(game_state, receta, minutos)
	if not is_instance_valid(game_state) or not game_state.has_method("ejecutar_receta_en_existencias_edificio"):
		npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
			edificio_id, actividad, minutos, "game_state_no_disponible", receta
		))
		return
	if game_state.has_method("diagnosticar_receta_en_existencias_edificio"):
		var diagnostico_variant: Variant = game_state.call(
			"diagnosticar_receta_en_existencias_edificio", edificio_id, receta
		)
		if diagnostico_variant is Dictionary and not bool((diagnostico_variant as Dictionary).get("valida", false)):
			var motivo := str((diagnostico_variant as Dictionary).get("motivo", "ejecucion_rechazada"))
			npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
				edificio_id, actividad, minutos, motivo, receta
			))
			return
	var completada := bool(game_state.call("ejecutar_receta_en_existencias_edificio", edificio_id, receta))
	var estado := "completada" if completada else "ejecucion_rechazada"
	if completada and game_state.has_method("registrar_produccion_receta_economica"):
		var personaje_id := npc.get_personaje_game_id().strip_edges().to_lower()
		var fecha := _clave_fecha_actual()
		var clave_evento := "torres:produccion:%s:%s:%s:%d" % [personaje_id, fecha, actividad.strip_edges().to_lower(), minutos]
		var contabilidad: Dictionary = game_state.call(
			"registrar_produccion_receta_economica", "Torres", fecha, clave_evento, receta
		)
		if not bool(contabilidad.get("ok", false)):
			push_warning("NPCScheduleSystem: producción completada sin registro económico (%s): %s" % [clave_evento, str(contabilidad.get("error", "desconocido"))])

	# Elian entrega a Saira el pan recién producido. Es un traslado de stock,
	# no una venta ficticia: las unidades salen de la panadería y entran en
	# Casa de Comercio de forma atómica y con referencia idempotente.
	if completada and es_actividad_horneado_pan(edificio_id, actividad, receta):
		var pan := _world_items.buscar_item_por_nombre("Pan")
		var pan_id := str(pan.get("item_id", "")).strip_edges()
		var stock_panaderia := game_state.call("obtener_existencias_edificio", "panaderia") as Dictionary
		# Elian conserva dos panes para venta directa; sólo el excedente pasa
		# al inventario minorista de Saira.
		var cantidad_entrega := BuildingStockTransferService.calcular_cantidad_mayorista(
			int(stock_panaderia.get(pan_id, 0)) if not pan_id.is_empty() else 0,
			1
		)
		if cantidad_entrega > 0 and game_state.has_method("transferir_existencias_entre_edificios"):
			var fecha_entrega := _clave_fecha_actual()
			var referencia_entrega := "torres:elian:saira:pan:%s:%d" % [fecha_entrega, minutos]
			var entrega: Dictionary = game_state.call(
				"transferir_existencias_entre_edificios",
				"panaderia", "casa_comercio", pan_id, cantidad_entrega, referencia_entrega
			)
			if not bool(entrega.get("ok", false)):
				push_warning("NPCScheduleSystem: Elian no pudo entregar pan a Saira: %s" % str(entrega.get("error", "desconocido")))
			else:
				npc.set_meta("rutina_ultima_entrega_saira", entrega.get("traslado", {}).duplicate(true))
	npc.set_meta("rutina_ultima_produccion", NPC_SCHEDULE_RULES.crear_diagnostico_produccion(
		edificio_id, actividad, minutos, estado, receta
	))


## Animaciones discretas según la tarea actual. No sustituyen sprites ni
## inventan gestos complejos: dan vida a las tareas mientras el NPC trabaja.
func _sincronizar_stock_pan_saira() -> void:
	if not is_instance_valid(_world_items):
		return
	var game_state := get_node_or_null("/root/GameState")
	if not is_instance_valid(game_state) or not game_state.has_method("obtener_existencias_edificio"):
		return
	var pan := _world_items.buscar_item_por_nombre("Pan")
	var pan_id := str(pan.get("item_id", "")).strip_edges()
	if pan_id.is_empty():
		return
	var stock_panaderia: Dictionary = game_state.call("obtener_existencias_edificio", "panaderia")
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	var cantidad_panaderia := int(stock_panaderia.get(pan_id, 0))
	var cantidad_saira := int(stock_saira.get(pan_id, 0))
	# La primera entrega abastece a Saira; después se conserva una unidad en
	# la panadería para la venta directa de Elian.
	var reserva_minorista := 1 if cantidad_saira > 0 else 0
	var cantidad_entrega := BuildingStockTransferService.calcular_cantidad_mayorista(
		cantidad_panaderia, reserva_minorista
	)
	if cantidad_entrega <= 0:
		return
	var dia := _clave_fecha_actual()
	var minutos := int(floor(float(_world_atmosphere.obtener_tiempo().get("hora_del_dia", 0.0)) * 60.0)) if is_instance_valid(_world_atmosphere) else 0
	var referencia := "elian:saira:pan:%s:%d:%d:%d:%d" % [
		dia, minutos, cantidad_panaderia, cantidad_saira, Time.get_ticks_msec()
	]
	var resultado: Dictionary = game_state.call(
		"transferir_existencias_entre_edificios",
		"panaderia", "casa_comercio", pan_id, cantidad_entrega, referencia
	)
	if not bool(resultado.get("ok", false)):
		push_warning("NPCScheduleSystem: no se pudo sincronizar el pan con Saira: %s" % str(resultado.get("error", "desconocido")))


func _registrar_importacion_diaria_harina_saira(npcs: Array) -> void:
	var dia := _clave_fecha_actual()
	if dia.is_empty() or dia == _ultima_importacion_harina_dia:
		return
	if not is_instance_valid(_world_items):
		return
	var game_state := get_node_or_null("/root/GameState")
	if not is_instance_valid(game_state) or not game_state.has_method("registrar_importacion_edificio"):
		return
	var harina := _world_items.buscar_item_por_nombre("Harina")
	var harina_id := str(harina.get("item_id", "")).strip_edges()
	if harina_id.is_empty():
		return
	var habitantes := 0
	for npc_variant in npcs:
		if npc_variant is Creature and is_instance_valid(npc_variant) and (npc_variant as Creature).is_alive:
			habitantes += 1
	if habitantes <= 0:
		return
	# Dos panes por habitante y dos unidades de harina por receta: la importación
	# cubre una jornada de demanda y se repone sólo hasta el objetivo pendiente.
	var objetivo_diario := habitantes * 4
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	var faltante := maxi(0, objetivo_diario - int(stock_saira.get(harina_id, 0)))
	if faltante <= 0:
		_ultima_importacion_harina_dia = dia
		return
	var resultado: Dictionary = game_state.call(
		"registrar_importacion_edificio",
		"casa_comercio", harina_id, faltante, "Torres", dia,
		"saira:importacion:harina:" + dia
	)
	if bool(resultado.get("ok", false)):
		_ultima_importacion_harina_dia = dia
	else:
		push_warning("NPCScheduleSystem: Saira no pudo recibir harina importada: %s" % str(resultado.get("error", "desconocido")))


func _abastecer_ingredientes_desde_saira(game_state: Node, receta: Dictionary, minutos: int) -> void:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array:
		return
	var stock_panaderia: Dictionary = game_state.call("obtener_existencias_edificio", "panaderia")
	var stock_saira: Dictionary = game_state.call("obtener_existencias_edificio", "casa_comercio")
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			continue
		var ingrediente: Dictionary = ingrediente_variant
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var requerido := maxi(0, int(ingrediente.get("cantidad", 0)))
		if item_id.is_empty() or requerido <= 0:
			continue
		var faltante := maxi(0, requerido - int(stock_panaderia.get(item_id, 0)))
		if faltante <= 0 or int(stock_saira.get(item_id, 0)) < faltante:
			continue
		var referencia := "saira:mayorista:elian:%s:%d:%s" % [_clave_fecha_actual(), minutos, item_id]
		var traslado: Dictionary = game_state.call(
			"transferir_existencias_entre_edificios",
			"casa_comercio", "panaderia", item_id, faltante, referencia
		)
		if bool(traslado.get("ok", false)) and not bool(traslado.get("duplicado", false)):
			stock_panaderia[item_id] = int(stock_panaderia.get(item_id, 0)) + faltante
			stock_saira[item_id] = int(stock_saira.get(item_id, 0)) - faltante


static func es_actividad_horneado_pan(edificio_id: String, actividad: String, receta: Dictionary) -> bool:
	if edificio_id.strip_edges().to_lower() != "panaderia":
		return false
	var actividad_produccion := actividad.strip_edges().to_lower()
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	var actividad_receta := str(propiedades.get("actividad_clave", "")).strip_edges().to_lower()
	return actividad_produccion in ["hornear", "hornear_pan"] or actividad_receta == "hornear_pan"


func _actualizar_animacion_actividad_interior(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	if (npc.get_meta("rutina_en_transito", false) == true) or (npc.get_meta("animacion_panaderia_activa", false) == true) or (npc.get_meta("cinematica_npc_activa", false) == true) or (npc.get_meta("_conversacion_ambiental_activa", false) == true) or (npc.get_meta("dialogo_rutina_pausada", false) == true):
		_detener_animacion_actividad_interior(npc)
		return
	var actividad := str(npc.get_meta("actividad_actual", npc.datos.get("actividad_actual", ""))).to_lower()
	actividad = resolver_actividad_animacion_interior(
		actividad,
		str(npc.get_meta("rutina_paseo_interior_actividad", "")),
		bool(npc.get_meta("rutina_puesto_interior_en_uso", false))
	)
	var postura_actual := str(npc.get_meta("postura_npc", ""))
	var clave_animacion := actividad + "|" + postura_actual
	if (npc.get_meta("animacion_actividad_interior_activa", false) == true):
		if str(npc.get_meta("animacion_actividad_interior_clave", "")) == clave_animacion:
			return
		_detener_animacion_actividad_interior(npc)
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_actividad_interior_activa", true)
	npc.set_meta("animacion_actividad_interior_clave", clave_animacion)
	npc.set_meta("animacion_actividad_interior_posicion", sprite.position)
	npc.set_meta("animacion_actividad_interior_rotacion", sprite.rotation)
	npc.set_meta("animacion_actividad_interior_escala", sprite.scale)
	var tween := npc.create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	var postura := str(npc.get_meta("postura_npc", ""))
	if postura == "dormir" or postura == "sentado":
		var padre := npc.get_parent()
		var tokens := ["cama", "litera"] if postura == "dormir" else ["silla", "asiento"]
		var muebles_objetivo := _obtener_muebles_por_tokens(padre, tokens)
		var mueble_objetivo: Sprite2D = null
		var posicion_mueble_reservado: Variant = npc.get_meta("rutina_puesto_interior_mueble_posicion", null)
		for mueble_candidato in muebles_objetivo:
			if not is_instance_valid(mueble_candidato):
				continue
			if posicion_mueble_reservado is Vector2 and mueble_candidato.position.distance_to(posicion_mueble_reservado as Vector2) <= 1.0:
				mueble_objetivo = mueble_candidato
				break
		if not is_instance_valid(mueble_objetivo) and not muebles_objetivo.is_empty():
			mueble_objetivo = muebles_objetivo[0]
		var destino_sprite := sprite.position
		if is_instance_valid(mueble_objetivo):
			destino_sprite = mueble_objetivo.position - npc.position
			destino_sprite.y -= 5.0 if postura == "sentado" else 0.0
		var origen_sprite := sprite.position
		tween.tween_property(sprite, "position", origen_sprite + Vector2(0.0, -10.0), 0.16)
		tween.tween_property(sprite, "position", destino_sprite, 0.18)
		tween.tween_callback(Callable(self, "_iniciar_idle_postura_npc").bind(npc, sprite, postura, destino_sprite))
	elif _actividad_usa_puesto_de_trabajo(actividad):
		var edificio_actual := str(npc.get_meta("rutina_edificio_id", ""))
		var preferencias_trabajo: Array[String] = (
			NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar(actividad)
			if es_ubicacion_hogar(edificio_actual)
			else NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad)
		)
		var muebles_trabajo := _obtener_muebles_por_tokens(npc.get_parent(), preferencias_trabajo)
		var mueble_trabajo: Sprite2D = _buscar_mueble_reservado(npc, muebles_trabajo)
		var destino_trabajo := sprite.position
		if is_instance_valid(mueble_trabajo):
			destino_trabajo = mueble_trabajo.position - npc.position + Vector2(0.0, -5.0)
		var origen_trabajo := sprite.position
		tween.tween_property(sprite, "position", origen_trabajo + Vector2(0.0, -8.0), 0.16)
		tween.tween_property(sprite, "position", destino_trabajo, 0.18)
		tween.tween_callback(Callable(self, "_iniciar_idle_actividad_puesto").bind(npc, sprite, actividad, destino_trabajo))
	elif actividad.contains("vigilar") or actividad.contains("observar") or actividad.contains("recorrer"):
		tween.tween_property(sprite, "rotation", -0.025, 0.8)
		tween.tween_interval(0.55)
		tween.tween_property(sprite, "rotation", 0.025, 0.8)
		tween.tween_property(sprite, "rotation", 0.0, 0.45)
		tween.tween_interval(0.7)
	elif actividad.contains("forj") or actividad.contains("herramient") or actividad.contains("hornear") or actividad.contains("atender") or actividad.contains("trabaj") or actividad.contains("limpiar") or actividad.contains("ordenar") or actividad.contains("revisar") or actividad.contains("preparar") or actividad.contains("organizar") or actividad.contains("cuidar") or actividad.contains("reparar") or actividad.contains("comerci") or actividad.contains("comprar"):
		tween.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.28)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.32)
		tween.tween_interval(0.4)
	else:
		tween.tween_property(sprite, "position:y", sprite.position.y - 0.7, 0.8)
		tween.tween_property(sprite, "position:y", sprite.position.y, 0.8)
		tween.tween_interval(0.7)
	npc.set_meta("animacion_actividad_interior_tween", tween)




static func _actividad_usa_puesto_de_trabajo(actividad: String) -> bool:
	var texto := actividad.strip_edges().to_lower()
	for token in ["leer", "nota", "estudi", "investig", "hornear", "cocinar", "preparar", "forj", "herramient", "trabaj", "limpiar", "ordenar", "revisar", "organizar", "cuidar", "reparar", "comerci", "comprar", "atender"]:
		if texto.contains(token):
			return true
	return false


static func _buscar_mueble_reservado(npc: Creature, muebles: Array[Sprite2D]) -> Sprite2D:
	if not is_instance_valid(npc):
		return null
	var posicion_reservada: Variant = null
	if npc.has_meta("rutina_puesto_interior_mueble_posicion"):
		posicion_reservada = npc.get_meta("rutina_puesto_interior_mueble_posicion")
	if posicion_reservada is Vector2:
		for mueble in muebles:
			if is_instance_valid(mueble) and mueble.position.distance_to(posicion_reservada as Vector2) <= 1.0:
				return mueble
	return muebles[0] if not muebles.is_empty() else null


func _iniciar_idle_actividad_puesto(
	npc: Creature,
	sprite: Sprite2D,
	actividad: String,
	destino: Vector2
) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(sprite):
		return
	var tween := npc.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	var clave := actividad.strip_edges().to_lower()
	if clave.contains("leer") or clave.contains("nota") or clave.contains("estudi") or clave.contains("investig") or clave.contains("registro"):
		# Lectura y estudio: pequeñas inclinaciones, con pausas largas.
		tween.tween_property(sprite, "rotation", 0.018, 0.85)
		tween.tween_interval(0.9)
		tween.tween_property(sprite, "rotation", -0.012, 0.7)
		tween.tween_property(sprite, "rotation", 0.0, 0.35)
		tween.tween_interval(1.1)
	elif clave.contains("herramient") or clave.contains("equipo") or clave.contains("forj") or clave.contains("repar"):
		# Revisar o manipular herramientas: dos movimientos breves y una pausa.
		tween.tween_property(sprite, "position:y", destino.y - 1.2, 0.22)
		tween.tween_property(sprite, "rotation", -0.012, 0.18)
		tween.tween_property(sprite, "position:y", destino.y, 0.24)
		tween.tween_property(sprite, "rotation", 0.0, 0.18)
		tween.tween_interval(0.85)
	elif clave.contains("ordenar") or clave.contains("limpiar") or clave.contains("organizar"):
		# Tareas domésticas: un alcance corto, vuelve al centro y continúa después.
		var lado := -1.0 if absi(hash(npc.get_nombre_visual() + clave)) % 2 == 0 else 1.0
		tween.tween_property(sprite, "position:x", destino.x + lado * 1.5, 0.3)
		tween.tween_property(sprite, "position:y", destino.y - 0.8, 0.22)
		tween.tween_property(sprite, "position", destino, 0.3)
		tween.tween_interval(0.75)
	elif clave.contains("preparar") or clave.contains("cocinar") or clave.contains("hornear") or clave.contains("comer"):
		# Cocina y comida: actividad suave, sin movimientos constantes.
		tween.tween_property(sprite, "position:y", destino.y - 1.0, 0.28)
		tween.tween_property(sprite, "position:y", destino.y, 0.32)
		tween.tween_interval(0.9)
	else:
		tween.tween_property(sprite, "position:y", destino.y - 0.7, 0.42)
		tween.tween_property(sprite, "position:y", destino.y, 0.48)
		tween.tween_interval(1.0)
	npc.set_meta("animacion_actividad_interior_tween", tween)


func _iniciar_idle_postura_npc(npc: Creature, sprite: Sprite2D, postura: String, destino: Vector2) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(sprite):
		return
	var tween := npc.create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	if postura == "dormir":
		tween.tween_property(sprite, "scale:y", sprite.scale.y * 1.025, 1.1)
		tween.tween_property(sprite, "scale:y", sprite.scale.y / 1.025, 1.1)
	else:
		tween.tween_property(sprite, "position:y", destino.y - 0.8, 0.65)
		tween.tween_property(sprite, "position:y", destino.y, 0.65)
	npc.set_meta("animacion_actividad_interior_tween", tween)


func _detener_animacion_actividad_interior(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_actividad_interior_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_actividad_interior_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_actividad_interior_posicion", sprite.position)
		var escala: Variant = npc.get_meta("animacion_actividad_interior_escala", sprite.scale)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.scale = escala if escala is Vector2 else sprite.scale
		sprite.rotation = float(npc.get_meta("animacion_actividad_interior_rotacion", sprite.rotation))
	npc.remove_meta("postura_npc")
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")
	for clave in ["animacion_actividad_interior_activa", "animacion_actividad_interior_clave", "animacion_actividad_interior_posicion", "animacion_actividad_interior_rotacion", "animacion_actividad_interior_escala", "animacion_actividad_interior_tween"]:
		npc.remove_meta(clave)


## Idle exterior con variaciones pequeñas por personaje. Se detiene durante
## conversaciones, desplazamientos y cinemáticas para no competir con sus gestos.
func _actualizar_animacion_ocio_exterior(npc: Creature) -> void:
	if not is_instance_valid(npc) or npc.get_meta("dialogo_rutina_pausada", false) or (npc.get_meta("animacion_ocio_exterior_activa", false) == true):
		return
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		return
	npc.set_meta("animacion_ocio_exterior_activa", true)
	npc.set_meta("animacion_ocio_exterior_posicion", sprite.position)
	npc.set_meta("animacion_ocio_exterior_rotacion", sprite.rotation)
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var posicion_base := sprite.position
	var rotacion_base := sprite.rotation
	var tween := create_tween()
	tween.set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	match nombre:
		"mara":
			# Mira brevemente alrededor y vuelve a una postura reservada.
			tween.tween_property(sprite, "rotation", rotacion_base + 0.025, 1.1)
			tween.tween_interval(1.0)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.55)
			tween.tween_interval(1.4)
		"nima", "narel":
			# Pequeñas inclinaciones, como si observaran algo con curiosidad.
			tween.tween_property(sprite, "rotation", rotacion_base - 0.025, 0.75)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.5)
			tween.tween_interval(1.1)
		"bruna":
			# Cambia el peso de un lado a otro, sin abandonar su sitio.
			tween.tween_property(sprite, "position:x", posicion_base.x + 0.45, 0.8)
			tween.tween_property(sprite, "rotation", rotacion_base - 0.018, 0.45)
			tween.tween_property(sprite, "position:x", posicion_base.x, 0.8)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.45)
			tween.tween_interval(0.9)
		"darven":
			# Una mirada breve a ambos lados, propia de alguien atento al entorno.
			tween.tween_property(sprite, "rotation", rotacion_base + 0.018, 0.65)
			tween.tween_interval(0.45)
			tween.tween_property(sprite, "rotation", rotacion_base - 0.018, 0.65)
			tween.tween_property(sprite, "rotation", rotacion_base, 0.45)
			tween.tween_interval(1.0)
		"saira":
			# Se acomoda suavemente antes de continuar observando la plaza.
			tween.tween_property(sprite, "position:x", posicion_base.x - 0.45, 0.9)
			tween.tween_property(sprite, "position:x", posicion_base.x, 0.9)
			tween.tween_interval(1.0)
		"ivo":
			# Movimiento más lento y pausado para sus descansos.
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.35, 1.6)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.6)
			tween.tween_interval(1.4)
		"elian":
			# Una animación tranquila mientras descansa fuera de la panadería.
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.5, 1.1)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.1)
			tween.tween_interval(1.0)
		_:
			tween.tween_property(sprite, "position:y", posicion_base.y - 0.45, 1.0)
			tween.tween_property(sprite, "position:y", posicion_base.y, 1.0)
			tween.tween_interval(0.8)
	npc.set_meta("animacion_ocio_exterior_tween", tween)



## Una mirada breve hacia alguien que pasa cerca. No inicia diálogo ni modifica
## la agenda; usa la orientación visual existente y respeta movimiento/conversación.
func _actualizar_mirada_ocio_exterior(npc: Creature) -> void:
	if not is_instance_valid(npc) or not npc.visible or npc.velocity.length() > 4.0:
		return
	var ahora_ms := Time.get_ticks_msec()
	if npc.has_meta("mirada_ocio_hasta_ms"):
		var objetivo_activo := npc.get_meta("mirada_ocio_objetivo", null) as Node2D
		if ahora_ms < int(npc.get_meta("mirada_ocio_hasta_ms", 0)) and is_instance_valid(objetivo_activo):
			if objetivo_activo.get_parent() == npc.get_parent():
				npc.mirar_hacia(objetivo_activo.global_position)
				return
			_limpiar_mirada_ocio_exterior(npc, true)
		else:
			_limpiar_mirada_ocio_exterior(npc, true)
	if ahora_ms < int(npc.get_meta("mirada_ocio_siguiente_ms", 0)):
		return
	var candidatos: Array[Dictionary] = []
	for otro_variant in _obtener_npcs_torres():
		if not otro_variant is Creature or otro_variant == npc or not is_instance_valid(otro_variant):
			continue
		var otro := otro_variant as Creature
		if (
			otro.get_parent() != npc.get_parent()
			or not otro.is_alive
			or not otro.visible
			or otro.velocity.length() < 5.0
			or otro.get_meta("rutina_en_edificio", false) == true
			or otro.get_meta("cinematica_npc_activa", false) == true
			or otro.get_meta("_conversacion_ambiental_activa", false) == true
		):
			continue
		candidatos.append({
			"id": str(otro.get_instance_id()),
			"nodo": otro,
			"posicion": otro.global_position,
			"moviendo": true
		})
	var jugador: Node2D = _jugador_actualizacion if _actualizacion_en_curso else (get_tree().get_first_node_in_group("player") as Node2D)
	if is_instance_valid(jugador) and jugador.get_parent() == npc.get_parent():
		candidatos.append({
			"id": "player",
			"nodo": jugador,
			"posicion": jugador.global_position,
			"moviendo": true
		})
	var objetivo := seleccionar_objetivo_mirada(npc.global_position, candidatos, 116.0, 28.0)
	if objetivo.is_empty():
		return
	var nodo_objetivo := objetivo.get("nodo", null) as Node2D
	if not is_instance_valid(nodo_objetivo):
		return
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	var contador := int(npc.get_meta("mirada_ocio_contador", 0)) + 1
	npc.set_meta("mirada_ocio_contador", contador)
	var desfase := posmod(hash(identidad + "|mirada|" + str(contador)), 1201)
	var duracion := 1500 + posmod(hash(identidad + "|duracion|" + str(contador)), 1101)
	npc.set_meta("mirada_ocio_direccion_base", npc.obtener_direccion_visual())
	npc.set_meta("mirada_ocio_objetivo", nodo_objetivo)
	npc.set_meta("mirada_ocio_hasta_ms", ahora_ms + duracion)
	npc.set_meta("mirada_ocio_siguiente_ms", ahora_ms + 4200 + desfase)
	npc.mirar_hacia(nodo_objetivo.global_position)


func _limpiar_mirada_ocio_exterior(npc: Creature, restaurar_direccion: bool) -> void:
	if not is_instance_valid(npc):
		return
	if restaurar_direccion:
		var direccion: Variant = npc.get_meta("mirada_ocio_direccion_base", Vector2.DOWN)
		if direccion is Vector2 and (direccion as Vector2).length_squared() > 0.01:
			npc.mirar_hacia(npc.global_position + (direccion as Vector2) * 100.0)
	for clave in ["mirada_ocio_objetivo", "mirada_ocio_hasta_ms", "mirada_ocio_direccion_base"]:
		npc.remove_meta(clave)

func _detener_animacion_ocio_exterior(npc: Creature) -> void:
	if not is_instance_valid(npc) or not (npc.get_meta("animacion_ocio_exterior_activa", false) == true):
		return
	var tween_variant: Variant = npc.get_meta("animacion_ocio_exterior_tween", null)
	if tween_variant is Tween and is_instance_valid(tween_variant):
		(tween_variant as Tween).kill()
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if is_instance_valid(sprite):
		var posicion: Variant = npc.get_meta("animacion_ocio_exterior_posicion", sprite.position)
		sprite.position = posicion if posicion is Vector2 else sprite.position
		sprite.rotation = float(npc.get_meta("animacion_ocio_exterior_rotacion", sprite.rotation))
	for clave in ["animacion_ocio_exterior_activa", "animacion_ocio_exterior_posicion", "animacion_ocio_exterior_rotacion", "animacion_ocio_exterior_tween"]:
		npc.remove_meta(clave)


## Compatibilidad con llamadas antiguas. El planificador no corrige posiciones
## escribiendo global_position: eso producía pequeños saltos visibles en NPC quietos.
## La separación se resuelve al caminar mediante CreatureMovement y su dirección
## de cesión de paso, sin mover entidades desde el tick de agenda.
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
func _actualizar_paseo_ambiental_exterior(npc: Creature, minutos: int) -> void:
	if not is_instance_valid(npc):
		return
	# La conversación con el jugador debe impedir que se inicie un paseo
	# ambiental en paralelo. Se conserva la orientación cara a cara.
	if npc.get_meta("dialogo_rutina_pausada", false) or npc.get_meta("conversacion_npc_bloqueada", false):
		_detener_animacion_ocio_exterior(npc)
		return
	# En días laborales, un NPC con oficio no hace paseos ambientales al azar.
	# Sus desplazamientos sólo proceden de la rutina laboral (por ejemplo,
	# la ronda de Darven); el día 5 sí puede disfrutar de su descanso.
	if not (npc.get_meta("habitante_sin_oficio", false) == true):
		var tiempo_trabajo: Dictionary = _obtener_tiempo_actual() if is_instance_valid(_world_atmosphere) else {}
		var dia_trabajo := posmod(int(tiempo_trabajo.get("dia", 1)) - 1, 5)
		if dia_trabajo != 4:
			_detener_animacion_ocio_exterior(npc)
			_limpiar_mirada_ocio_exterior(npc, false)
			return
	if (npc.get_meta("rutina_en_edificio", false) == true):
		_detener_animacion_ocio_exterior(npc)
		_limpiar_mirada_ocio_exterior(npc, false)
		return
	if (
		(npc.get_meta("rutina_en_transito", false) == true)
		or (npc.get_meta("actividad_social_activa", false) == true)
		or (npc.get_meta("acercamiento_social_activo", false) == true)
		or (npc.get_meta("_conversacion_ambiental_activa", false) == true)
		or (npc.get_meta("cinematica_npc_activa", false) == true)
	):
		_detener_animacion_ocio_exterior(npc)
		_limpiar_mirada_ocio_exterior(npc, false)
		return
	if str(npc.get_meta("rutina_ubicacion", "")) != "plaza":
		_detener_animacion_ocio_exterior(npc)
		_limpiar_mirada_ocio_exterior(npc, false)
		return
	_actualizar_animacion_ocio_exterior(npc)
	if str(npc.get_meta("rutina_actual", "")).begins_with("encuentro_trio_"):
		_limpiar_mirada_ocio_exterior(npc, false)
		return
	_actualizar_mirada_ocio_exterior(npc)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		return
	if (npc.get_meta("rutina_paseo_exterior_activo", false) == true):
		if movimiento.rutina_terminada():
			npc.remove_meta("rutina_paseo_exterior_activo")
			npc.set_meta("rutina_en_transito", false)
			var nombre_pausa := npc.get_nombre_visual().strip_edges().to_lower()
			var pausa_base := 4
			var rango_pausa := 11
			match nombre_pausa:
				"ivo":
					pausa_base = 9
					rango_pausa = 12
				"mara", "darven", "bruna":
					pausa_base = 7
					rango_pausa = 10
				"nima", "saira", "elian":
					pausa_base = 3
					rango_pausa = 9
			var pausa := pausa_base + posmod(hash(nombre_pausa + "|exterior|" + str(minutos / 5)), rango_pausa)
			npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + pausa, 1440))
		return
	var jugador: Node2D = _jugador_actualizacion if _actualizacion_en_curso else (get_tree().get_first_node_in_group("player") as Node2D)
	if is_instance_valid(jugador) and jugador.global_position.distance_to(npc.global_position) < 58.0:
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 1, 1440))
		return
	var siguiente := int(npc.get_meta("rutina_paseo_exterior_siguiente", -1))
	if siguiente < 0:
		var espera := 1 + posmod(hash(npc.get_nombre_visual() + "|plaza"), 8)
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + espera, 1440))
		return
	if posmod(minutos - siguiente, 1440) > 720:
		return
	if not is_instance_valid(_zona) or not _navegacion_lista():
		return
	if not npc.has_meta("rutina_ancla_ocio"):
		npc.set_meta("rutina_ancla_ocio", npc.global_position)
	var ancla: Vector2 = npc.get_meta("rutina_ancla_ocio", npc.global_position)
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()

	var desplazamientos: Array = DESPLAZAMIENTOS_PASEO_EXTERIOR.get(
		nombre,
		DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT
	)
	var tiempo: Dictionary = _obtener_tiempo_actual()
	var fecha := "%s|%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	var indice := posmod(hash(nombre + "|" + fecha + "|" + str(minutos / 5)), desplazamientos.size())
	var desplazamiento: Vector2 = desplazamientos[indice]
	var destino := ancla + desplazamiento
	for otro_variant in _obtener_npcs_torres():
		if not otro_variant is Creature or otro_variant == npc or not is_instance_valid(otro_variant):
			continue
		var otro := otro_variant as Creature
		if not (otro.get_meta("rutina_en_edificio", false) == true) and otro.global_position.distance_to(destino) < 28.0:
			destino = ancla + desplazamientos[posmod(indice + 1, desplazamientos.size())]
			break
	var ruta := _crear_ruta(npc.global_position, destino)
	if ruta.is_empty():
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 2, 1440))
		return
	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_paseo_exterior_activo", true)
	npc.set_meta("rutina_en_transito", true)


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
	var es_intervalo_libre := false
	var minutos_hasta_compromiso := 0
	if rutina_base.is_empty():
		var rutinas_variant: Variant = npc.datos.get("rutinas", [])
		if not rutinas_variant is Array or (rutinas_variant as Array).is_empty():
			return rutina_base
		minutos_hasta_compromiso = _obtener_minutos_hasta_siguiente_rutina(
			rutinas_variant, dia_semana, minutos
		)
		# Sólo se ocupa un hueco real con margen suficiente. Una rutina activa
		# (trabajo, guardia, cita o traslado) nunca llega a esta rama.
		if minutos_hasta_compromiso < 60:
			return rutina_base
		es_intervalo_libre = true
	else:
		var clave_base := str(rutina_base.get("clave", ""))
		var ubicacion_base := str(rutina_base.get("ubicacion_clave", ""))
		if not clave_base.begins_with("dia_libre") or ubicacion_base != "plaza":
			return rutina_base

	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var actividades_por_personaje: Dictionary = _obtener_opciones_ocio_npc(nombre)
	if actividades_por_personaje.is_empty():
		return rutina_base

	var tramo := 0
	if es_intervalo_libre:
		# La clave representa el próximo compromiso del calendario. Se
		# mantiene estable durante todo el intervalo, aunque avance el reloj,
		# y distingue dos huecos separados del mismo día.
		tramo = NPC_SCHEDULE_RULES.obtener_tramo_intervalo_libre(
			dia_semana, minutos, minutos_hasta_compromiso
		)
		if tramo < 0:
			return rutina_base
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
			return rutina_base
	# La metadata del nodo NPC se reconstruye al cargar una partida. Recuperar
	# la decisión persistida evita una segunda elección y conserva su progreso.
	if str(npc.get_meta("npc_mind_decision_key", "")) != clave_decision:
		var mind_decision_persistida := get_node_or_null("/root/NPCMind")
		if is_instance_valid(mind_decision_persistida) and mind_decision_persistida.has_method("obtener_decision_rutina"):
			var id_decision_persistida := npc.get_personaje_game_id().strip_edges()
			if id_decision_persistida.is_empty():
				id_decision_persistida = nombre
			var estado_decision: Dictionary = mind_decision_persistida.call(
				"obtener_decision_rutina", id_decision_persistida, clave_decision
			)
			if not estado_decision.is_empty():
				npc.set_meta("npc_mind_decision_key", clave_decision)
				for clave_meta in [
					"npc_mind_rutina_decidida", "npc_mind_decision_minuto_inicio",
					"npc_mind_actividad_duracion_minutos", "npc_mind_necesidades_actividad",
					"npc_mind_actividad", "npc_mind_contexto_habito", "npc_mind_ubicacion",
					"npc_mind_necesidades_inicio_actividad", "npc_mind_necesidad_clave",
					"npc_mind_necesidad_inicio"
				]:
					if estado_decision.has(clave_meta):
						npc.set_meta(clave_meta, estado_decision[clave_meta])
				npc.set_meta("npc_mind_reconsideracion_pendiente", false)
	var decision_guardada: Variant = npc.get_meta("npc_mind_rutina_decidida", {})
	if NPC_SCHEDULE_RULES.debe_reutilizar_decision_ocio(
		str(npc.get_meta("npc_mind_decision_key", "")) == clave_decision,
		decision_guardada is Dictionary and not (decision_guardada as Dictionary).is_empty(),
		bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false))
	):
		var mind_guardada := get_node_or_null("/root/NPCMind")
		var movimiento_decision := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		var ruta_decision_activa := (
			is_instance_valid(movimiento_decision)
			and movimiento_decision.rutina_en_ejecucion()
		)
		var interaccion_social_activa := (
			npc.has_meta("npc_objetivo_social")
			or bool(npc.get_meta("actividad_social_activa", false))
			or bool(npc.get_meta("acercamiento_social_activo", false))
		)
		var puede_reconsiderar := not NPC_SCHEDULE_RULES.bloquea_reconsideracion_ocio(
			bool(npc.get_meta("rutina_en_transito", false)),
			ruta_decision_activa,
			bool(npc.get_meta("rutina_en_edificio", false)),
			bool(npc.get_meta("rutina_puesto_interior_en_uso", false)),
			bool(npc.get_meta("dialogo_rutina_pausada", false))
			or bool(npc.get_meta("conversacion_npc_bloqueada", false)),
			interaccion_social_activa
		)
		var minuto_inicio_decision := int(npc.get_meta("npc_mind_decision_minuto_inicio", minutos))
		var tiempo_actividad := minutos_entre_instantes_dia(minuto_inicio_decision, minutos)
		var duracion_actividad_guardada := int(npc.get_meta("npc_mind_actividad_duracion_minutos", 0))
		var actividad_ocio_terminada := NPC_SCHEDULE_RULES.actividad_ocio_terminada(
			tiempo_actividad, duracion_actividad_guardada
		)
		var minuto_reintento_ocio := int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1))
		var reintento_ocio_en_espera := (
			minuto_reintento_ocio >= 0
			and minutos_entre_instantes_dia(minuto_reintento_ocio, minutos) < 15
		)
		if (
			puede_reconsiderar
			and tiempo_actividad >= 30
			and not reintento_ocio_en_espera
			and is_instance_valid(mind_guardada)
			and mind_guardada.has_method("obtener_necesidades")
		):
			var id_personaje_guardado := npc.get_personaje_game_id().strip_edges()
			if id_personaje_guardado.is_empty():
				id_personaje_guardado = nombre
			var necesidades_actuales: Dictionary = mind_guardada.call("obtener_necesidades", id_personaje_guardado)
			var necesidades_elegidas: Dictionary = npc.get_meta("npc_mind_necesidades_actividad", {})
			if (
				actividad_ocio_terminada
				or NPC_SCHEDULE_RULES.necesita_reconsiderar_ocio(necesidades_actuales, necesidades_elegidas)
			):
				# La tarea terminó su bloque o dejó de cubrir una necesidad urgente.
				# La siguiente elección ocurre sólo cuando el NPC está libre.
				npc.set_meta("npc_mind_reconsideracion_pendiente", true)
			else:
				return (decision_guardada as Dictionary).duplicate(true)
		else:
			return (decision_guardada as Dictionary).duplicate(true)

	var mind := get_node_or_null("/root/NPCMind")
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		personaje_id = nombre

	var opciones: Array = _filtrar_opciones_ocio_alcanzables(
		npc,
		(actividades_por_personaje.get("opciones", []) as Array)
	)
	var ubicacion_fallida := str(npc.get_meta("npc_mind_ocio_destino_fallido", ""))
	var clave_fallida := str(npc.get_meta("npc_mind_ocio_destino_fallido_key", ""))
	if not ubicacion_fallida.is_empty():
		opciones = opciones.filter(func(opcion: Dictionary) -> bool:
			return NPC_SCHEDULE_RULES.destino_ocio_es_alternativa(
				str(opcion.get("ubicacion_clave", "")),
				ubicacion_fallida,
				clave_decision,
				clave_fallida
			)
		)
	if es_intervalo_libre:
		opciones = _filtrar_opciones_por_tiempo_disponible(
			npc, opciones, minutos_hasta_compromiso
		)
	if opciones.is_empty():
		if (
			bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false))
			and decision_guardada is Dictionary
			and not (decision_guardada as Dictionary).is_empty()
		):
			# Si no existe alternativa alcanzable, conserva la actividad vigente
			# y espera antes de volver a evaluar para no repetir trabajo cada frame.
			npc.set_meta("npc_mind_reconsideracion_pendiente", false)
			npc.set_meta("npc_mind_reconsideracion_reintento_minuto", minutos)
			return (decision_guardada as Dictionary).duplicate(true)
		return rutina_base
	var contexto_habito := "ocio_intervalo_laboral" if es_intervalo_libre else "ocio_tramo_%s" % tramo
	for opcion_variant in opciones:
		if opcion_variant is Dictionary:
			(opcion_variant as Dictionary)["contexto_habito"] = contexto_habito
	var elegida: Dictionary = {}
	if is_instance_valid(mind) and mind.has_method("elegir_actividad"):
		var perfil: Dictionary = {}
		# No aplicar valores neutrales mientras Supabase carga ni para NPC
		# que carecen de una fila propia en el catálogo social.
		if (
			is_instance_valid(_relationship_system)
			and _relationship_system.has_method("esta_cargado")
			and _relationship_system.esta_cargado()
			and _relationship_system.has_method("obtener_reglas_sociales")
		):
			var reglas_sociales: Dictionary = _relationship_system.obtener_reglas_sociales()
			if reglas_sociales.has(personaje_id):
				var personalidad: Dictionary = _relationship_system.obtener_personalidad(personaje_id)
				perfil["rasgos"] = obtener_rasgos_personalidad(personalidad)
		mind.call("registrar_personaje", personaje_id, perfil)

		# La experiencia del tramo anterior modifica las próximas elecciones.
		var clave_anterior := str(npc.get_meta("npc_mind_decision_key", ""))
		if not clave_anterior.is_empty():
			var actividad_anterior := str(npc.get_meta("npc_mind_actividad", ""))
			var necesidad_anterior := str(npc.get_meta("npc_mind_necesidad_clave", ""))
			var presion_inicial := float(npc.get_meta("npc_mind_necesidad_inicio", 0.0))
			var ubicacion_anterior := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges().to_lower()
			var ubicacion_esperada := str(npc.get_meta("npc_mind_ubicacion", "")).strip_edges().to_lower()
			var estancia_real := float(npc.get_meta("ubicacion_real_duracion_segundos", 0.0))
			var experiencia_actividad_valida := NPC_SCHEDULE_RULES.puede_aprender_experiencia_actividad(
				ubicacion_esperada, ubicacion_anterior, estancia_real
			)
			var resultado := 0.0
			# No aprender de una ruta fallida ni de una parada demasiado breve.
			if experiencia_actividad_valida and not actividad_anterior.is_empty():
				var necesidades_actuales: Dictionary = mind.call("obtener_necesidades", personaje_id)
				var necesidades_inicio: Dictionary = npc.get_meta("npc_mind_necesidades_inicio_actividad", {})
				var necesidades_pesos: Dictionary = npc.get_meta("npc_mind_necesidades_actividad", {})
				if not necesidades_inicio.is_empty() and not necesidades_pesos.is_empty():
					resultado = NPC_SCHEDULE_RULES.calcular_resultado_experiencia_actividad(
						necesidades_inicio, necesidades_actuales, necesidades_pesos
					)
				elif not necesidad_anterior.is_empty():
					var presion_final := float(necesidades_actuales.get(necesidad_anterior, presion_inicial))
					resultado = clampf((presion_inicial - presion_final) / 25.0, -1.0, 1.0)
				mind.call("registrar_resultado_actividad", personaje_id, actividad_anterior, resultado, str(npc.get_meta("npc_mind_contexto_habito", "general")), str(dia_habito_absoluto))
			if (
				not ubicacion_anterior.is_empty()
				and experiencia_actividad_valida
				and estancia_real >= 20.0
				and str(npc.get_meta("ubicacion_real_experiencia_registrada", "")) != ubicacion_anterior
				and mind.has_method("registrar_resultado_lugar")
			):
				mind.call("registrar_resultado_lugar", personaje_id, ubicacion_anterior, resultado)
				npc.set_meta("ubicacion_real_experiencia_registrada", ubicacion_anterior)

		var resultado_eleccion: Dictionary = mind.call("elegir_actividad", personaje_id, opciones)
		var actividad_elegida := str(resultado_eleccion.get("actividad", ""))
		for opcion_variant in opciones:
			if opcion_variant is Dictionary and str(opcion_variant.get("id", "")) == actividad_elegida:
				elegida = (opcion_variant as Dictionary).duplicate(true)
				break

	if elegida.is_empty():
		# Respaldo determinista si el servicio mental no está disponible.
		var indice := absi(hash(nombre + "|" + clave_dia + "|" + str(tramo))) % opciones.size()
		elegida = (opciones[indice] as Dictionary).duplicate(true)

	var resultado := rutina_base.duplicate(true)
	if es_intervalo_libre:
		resultado = {
			"clave": "ocio_intervalo_libre",
			"activo": true,
			"limite_intervalo_minutos": minutos_hasta_compromiso
		}
	var actividad := str(elegida.get("id", ""))
	var ubicacion_elegida := str(elegida.get("ubicacion_clave", "plaza")).strip_edges().to_lower()
	if not POSICIONES.has(ubicacion_elegida):
		if bool(npc.get_meta("npc_mind_reconsideracion_pendiente", false)):
			npc.set_meta("npc_mind_reconsideracion_pendiente", false)
			if decision_guardada is Dictionary and not (decision_guardada as Dictionary).is_empty():
				return (decision_guardada as Dictionary).duplicate(true)
		return rutina_base
	resultado["actividad_clave"] = actividad
	resultado["ubicacion_clave"] = ubicacion_elegida
	resultado["variacion_posicion"] = (
		_obtener_desplazamiento_ocio(nombre, clave_dia, tramo)
		if ubicacion_elegida == "plaza"
		else Vector2.ZERO
	)
	resultado["variacion_diaria"] = clave_dia
	npc.set_meta("npc_mind_decision_key", clave_decision)
	npc.set_meta("npc_mind_reconsideracion_pendiente", false)
	npc.remove_meta("npc_mind_ocio_destino_fallido")
	npc.remove_meta("npc_mind_ocio_destino_fallido_key")
	npc.set_meta("npc_mind_decision_minuto_inicio", minutos)
	npc.set_meta(
		"npc_mind_actividad_duracion_minutos",
		maxi(int(elegida.get(
			"duracion_minutos",
			obtener_duracion_actividad_interior(
				actividad, es_ubicacion_hogar(ubicacion_elegida)
			)
		)), 1)
	)
	npc.remove_meta("npc_mind_reconsideracion_reintento_minuto")
	npc.set_meta("npc_mind_actividad", actividad)
	npc.set_meta("npc_mind_contexto_habito", contexto_habito)
	npc.set_meta("npc_mind_ubicacion", ubicacion_elegida)
	var necesidades_actividad: Dictionary = elegida.get("necesidades", {})
	npc.set_meta("npc_mind_necesidades_actividad", necesidades_actividad.duplicate(true))
	var necesidad_principal := ""
	var mayor_peso := -1.0
	for necesidad_variant in necesidades_actividad:
		var peso := float(necesidades_actividad[necesidad_variant])
		if peso > mayor_peso:
			mayor_peso = peso
			necesidad_principal = str(necesidad_variant)
	npc.set_meta("npc_mind_necesidad_clave", necesidad_principal)
	var mind_actual := get_node_or_null("/root/NPCMind")
	if is_instance_valid(mind_actual) and mind_actual.has_method("obtener_necesidades"):
		var necesidades_inicio: Dictionary = mind_actual.call("obtener_necesidades", personaje_id)
		npc.set_meta("npc_mind_necesidad_inicio", float(necesidades_inicio.get(necesidad_principal, 0.0)))
		npc.set_meta("npc_mind_necesidades_inicio_actividad", necesidades_inicio.duplicate(true))
	npc.set_meta("npc_mind_rutina_decidida", resultado.duplicate(true))
	if is_instance_valid(mind_actual) and mind_actual.has_method("guardar_decision_rutina"):
		var estado_decision_persistible := {
			"npc_mind_rutina_decidida": resultado.duplicate(true),
			"npc_mind_decision_minuto_inicio": minutos,
			"npc_mind_actividad_duracion_minutos": int(npc.get_meta("npc_mind_actividad_duracion_minutos", 1)),
			"npc_mind_necesidades_actividad": necesidades_actividad.duplicate(true),
			"npc_mind_actividad": actividad,
			"npc_mind_contexto_habito": contexto_habito,
			"npc_mind_ubicacion": ubicacion_elegida,
			"npc_mind_necesidades_inicio_actividad": npc.get_meta("npc_mind_necesidades_inicio_actividad", {}).duplicate(true),
			"npc_mind_necesidad_clave": necesidad_principal,
			"npc_mind_necesidad_inicio": float(npc.get_meta("npc_mind_necesidad_inicio", 0.0))
		}
		mind_actual.call("guardar_decision_rutina", personaje_id, clave_decision, estado_decision_persistible)
	return resultado


## Devuelve el tiempo real hasta el próximo inicio de rutina del calendario.
## Recorre el ciclo de cinco días y no confunde un hueco con un horario inexistente.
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
	var mind := get_node_or_null("/root/NPCMind")
	if not is_instance_valid(mind) or not is_instance_valid(_relationship_system):
		return false
	if not mind.has_method("obtener_necesidades") or not mind.has_method("establecer_objetivo"):
		return false
	if actividad_social_bloqueada(npc):
		# Un diálogo o una cinemática pausa el objetivo sin consumir su tiempo.
		return true

	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return false
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	if (npc.get_meta("rutina_en_edificio", false) == true):
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if minutos < 540 or minutos >= 1200:
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var rutina_actual := str(npc.get_meta("rutina_actual", "")).strip_edges().to_lower()
	if not rutina_permite_objetivo_social(rutina_actual):
		if not objetivo.is_empty():
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if objetivo.is_empty():
		if str(npc.get_meta("npc_social_siguiente_intento", "")) == _clave_fecha_actual():
			return false
		var necesidades: Dictionary = mind.call("obtener_necesidades", personaje_id)
		var presion_social := float(necesidades.get("socializacion", 0.0))
		# La sociabilidad del perfil Supabase regula la frecuencia de iniciativa.
		# Una necesidad alta no convierte por sí sola a un NPC reservado en sociable.
		if presion_social < _obtener_umbral_social(personaje_id):
			return false
		var pareja := _seleccionar_companero_social(npc, presion_social)
		if pareja == null:
			return false
		var pareja_id := pareja.get_personaje_game_id().strip_edges()
		var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(personaje_id, pareja_id)
		var motivo := _seleccionar_motivo_encuentro_social(personaje_id, pareja_id, relacion)
		var tipo := str(motivo.get("tipo", "visitar_amigo" if (
			float(relacion.get("amistad", 0.0)) >= 18.0
			or float(relacion.get("afecto", 0.0)) >= 12.0
		) else "buscar_compania"))
		var objetivo_id := "%s:%s:%s" % [tipo, pareja_id.to_lower(), _clave_fecha_actual()]
		objetivo = {
			"id": objetivo_id,
			"tipo": tipo,
			"motivo": motivo.duplicate(true),
			"objetivo_personaje": pareja_id,
			"nombre_objetivo": pareja.get_nombre_visual(),
			"prioridad": clampf(presion_social / 100.0, 0.55, 0.95),
			"creado_dia": _clave_fecha_actual(),
			"estado": "activo"
		}
		if not (mind.call("establecer_objetivo", personaje_id, objetivo) == true):
			return false
		# Reservar a la pareja en el mismo ciclo en que se crea el objetivo.
		# Evita que dos NPC elijan simultáneamente al mismo habitante libre.
		pareja.set_meta("npc_objetivo_social_reservado_por", personaje_id.to_lower())
		npc.set_meta("npc_objetivo_social", objetivo.duplicate(true))
		npc.set_meta("npc_objetivo_social_tiempo", 0.0)
		npc.set_meta("npc_objetivo_social_espera", 0.0)
		npc.set_meta("npc_objetivo_social_en_curso", false)

	var pareja_actual := _buscar_npc_por_id_social(str(objetivo.get("objetivo_personaje", "")))
	if not is_instance_valid(pareja_actual) or not pareja_actual.is_alive:
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var reserva_pareja := str(pareja_actual.get_meta("npc_objetivo_social_reservado_por", "")).to_lower()
	if reserva_pareja.is_empty():
		pareja_actual.set_meta("npc_objetivo_social_reservado_por", personaje_id.to_lower())
	elif reserva_pareja != personaje_id.to_lower():
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_edificio", false) == true) or (pareja_actual.get_meta("_conversacion_ambiental_activa", false) == true):
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	if (pareja_actual.get_meta("rutina_en_transito", false) == true):
		var espera := float(npc.get_meta("npc_objetivo_social_espera", 0.0)) + maxf(delta, 0.0)
		npc.set_meta("npc_objetivo_social_espera", espera)
		if espera >= 45.0:
			_cancelar_objetivo_social_npc(npc, mind, personaje_id)
			return false
		return true
	npc.set_meta("npc_objetivo_social_espera", 0.0)

	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		# No dejar el objetivo ni la reserva del compañero colgados si el NPC
		# perdió su componente de movimiento durante una reconstrucción.
		_cancelar_objetivo_social_npc(npc, mind, personaje_id)
		return false
	var distancia := npc.global_position.distance_to(pareja_actual.global_position)
	var ahora_ms := Time.get_ticks_msec()
	var reintento_social_ms := int(npc.get_meta("npc_objetivo_social_reintento_ms", 0))
	if npc.get_meta("npc_objetivo_social_ruta_fallida", false) == true and ahora_ms < reintento_social_ms:
		return true
	if movimiento.rutina_terminada():
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("npc_objetivo_social_en_curso", false)
	if distancia > 78.0:
		npc.set_meta("npc_objetivo_social_tiempo", 0.0)
		npc.set_meta("npc_objetivo_social_en_curso", false)
		if (npc.get_meta("rutina_en_transito", false) == true):
			var posicion_guardada_variant: Variant = npc.get_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
			var posicion_guardada: Vector2 = posicion_guardada_variant if posicion_guardada_variant is Vector2 else npc.global_position
			var ultimo_progreso_ms := int(npc.get_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms))
			if npc.global_position.distance_to(posicion_guardada) >= 8.0:
				_limpiar_reintento_objetivo_social(npc)
				npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
				npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
			elif ruta_sin_progreso(npc.global_position, posicion_guardada, ahora_ms, ultimo_progreso_ms):
				# La vigilancia de rutinas normales no se ejecuta mientras el
				# objetivo social tiene prioridad. Recalcular aquí evita que un
				# encuentro quede reservado indefinidamente ante un obstáculo.
				var punto_recalculado := _obtener_punto_encuentro_social(npc, pareja_actual)
				var ruta_recalculada := _crear_ruta(npc.global_position, punto_recalculado) if punto_recalculado.is_finite() else PackedVector2Array()
				if ruta_recalculada.is_empty():
					if not _programar_reintento_objetivo_social(npc, ahora_ms):
						_cancelar_objetivo_social_npc(npc, mind, personaje_id)
						return false
					npc.set_meta("rutina_en_transito", false)
					npc.set_meta("npc_objetivo_social_en_curso", false)
					return true
				_limpiar_reintento_objetivo_social(npc)
				movimiento.establecer_ruta(ruta_recalculada)
				npc.set_meta("rutina_en_transito", true)
				npc.set_meta("npc_objetivo_social_en_curso", true)
				npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
				npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
			return true
		var punto_encuentro := _obtener_punto_encuentro_social(npc, pareja_actual)
		var ruta := _crear_ruta(npc.global_position, punto_encuentro) if punto_encuentro.is_finite() else PackedVector2Array()
		if ruta.is_empty():
			if not _programar_reintento_objetivo_social(npc, ahora_ms):
				_cancelar_objetivo_social_npc(npc, mind, personaje_id)
				return false
			npc.set_meta("rutina_en_transito", false)
			return true
		_limpiar_reintento_objetivo_social(npc)
		npc.set_meta("rutina_en_transito", true)
		npc.set_meta("npc_objetivo_social_en_curso", true)
		npc.set_meta("npc_objetivo_social_ultima_posicion", npc.global_position)
		npc.set_meta("npc_objetivo_social_ultimo_progreso_ms", ahora_ms)
		movimiento.establecer_ruta(ruta)
		return true

	if movimiento.rutina_terminada():
		npc.set_meta("npc_objetivo_social_en_curso", false)
		var tiempo_social := float(npc.get_meta("npc_objetivo_social_tiempo", 0.0)) + maxf(delta, 0.0)
		npc.set_meta("npc_objetivo_social_tiempo", tiempo_social)
		if tiempo_social >= 12.0:
			_finalizar_objetivo_social_npc(npc, pareja_actual, mind, personaje_id, objetivo)
	return true


func _seleccionar_motivo_encuentro_social(personaje_id: String, pareja_id: String, relacion: Dictionary) -> Dictionary:
	if not is_instance_valid(_relationship_system):
		return {"tipo": "visitar_amigo"}
	for conocimiento_promesa_variant in _relationship_system.obtener_conocimientos_npc(personaje_id):
		if not conocimiento_promesa_variant is Dictionary:
			continue
		var conocimiento_promesa := conocimiento_promesa_variant as Dictionary
		if str(conocimiento_promesa.get("promesa_para", "")) != pareja_id:
			continue
		var clave_promesa := str(conocimiento_promesa.get("clave_promesa", conocimiento_promesa.get("clave", ""))).strip_edges()
		if not clave_promesa.is_empty():
			_relationship_system.registrar_promesa_entre_npc(personaje_id, pareja_id, {
				"id": "promesa_memoria:%s:%s" % [personaje_id, clave_promesa],
				"clave": clave_promesa,
				"descripcion": str(conocimiento_promesa.get("promesa", conocimiento_promesa.get("titulo", clave_promesa))),
				"clave_conocimiento": str(conocimiento_promesa.get("clave_conocimiento", ""))
			})
	var promesas: Array = _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id)
	if not promesas.is_empty():
		var promesa: Dictionary = promesas[0]
		return {
			"tipo": "cumplir_promesa",
			"promesa_id": str(promesa.get("id", "")),
			"clave_conocimiento": str(promesa.get("clave_conocimiento", "")),
			"descripcion": str(promesa.get("descripcion", promesa.get("titulo", "")))
		}
	for conocimiento_variant in _relationship_system.obtener_conocimientos_npc(personaje_id):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento_asunto := conocimiento_variant as Dictionary
		if not (conocimiento_asunto.get("requiere_ayuda", false) == true):
			continue
		if str(conocimiento_asunto.get("personaje_relacionado", "")) != pareja_id:
			continue
		var clave_asunto := str(conocimiento_asunto.get("clave", "")).strip_edges()
		if not clave_asunto.is_empty():
			_relationship_system.registrar_asunto_pendiente_npc(personaje_id, {
				"id": "asunto_memoria:%s:%s" % [personaje_id, clave_asunto],
				"clave": clave_asunto,
				"personaje_relacionado": pareja_id,
				"descripcion": str(conocimiento_asunto.get("asunto", conocimiento_asunto.get("titulo", clave_asunto))),
				"origen": "conocimiento_npc"
			})
	var asuntos: Array = _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id)
	if not asuntos.is_empty():
		var asunto: Dictionary = asuntos[0]
		return {
			"tipo": "resolver_asunto",
			"asunto_id": str(asunto.get("id", "")),
			"clave": str(asunto.get("clave", "")),
			"descripcion": str(asunto.get("descripcion", asunto.get("asunto", "")))
		}
	for conocimiento_variant in _relationship_system.obtener_conocimientos_compartibles_npc(personaje_id, pareja_id):
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		var clave := str(conocimiento.get("clave", "")).strip_edges()
		if clave.is_empty() or _relationship_system.conoce_conocimiento_npc(pareja_id, clave):
			continue
		return {
			"tipo": "compartir_noticia",
			"clave_conocimiento": clave,
			"titulo": str(conocimiento.get("titulo", conocimiento.get("descripcion", "")))
		}
	if float(relacion.get("tension", 0.0)) >= 18.0:
		return {"tipo": "resolver_desacuerdo"}
	return {
		"tipo": "visitar_amigo" if (
			float(relacion.get("amistad", 0.0)) >= 18.0
			or float(relacion.get("afecto", 0.0)) >= 12.0
		) else "buscar_compania"
	}


func _seleccionar_companero_social(npc: Creature, presion_social: float) -> Creature:
	var mejor: Creature = null
	var mejor_puntuacion := -INF
	var id_npc := npc.get_personaje_game_id().strip_edges()
	for candidato_variant in _obtener_npcs_torres():
		if not candidato_variant is Creature or not npc_en_arbol_y_no_eliminado(candidato_variant):
			continue
		var candidato := candidato_variant as Creature
		if candidato == npc or not candidato.is_alive:
			continue
		if (candidato.get_meta("rutina_en_edificio", false) == true):
			continue
		if (candidato.get_meta("rutina_en_transito", false) == true):
			continue
		var objetivo_candidato: Variant = candidato.get_meta("npc_objetivo_social", {})
		if objetivo_candidato is Dictionary and not (objetivo_candidato as Dictionary).is_empty():
			continue
		if (candidato.get_meta("_conversacion_ambiental_activa", false) == true):
			continue
		if (candidato.get_meta("actividad_social_activa", false) == true):
			continue
		# Un habitante reservado ya está comprometido con otro encuentro,
		# aunque todavía no haya comenzado a caminar hacia él.
		if _tiene_reserva_social_activa(candidato):
			continue
		var movimiento_candidato := candidato.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_candidato == null:
			continue
		var id_candidato := candidato.get_personaje_game_id().strip_edges()
		if id_candidato.is_empty() or id_candidato == id_npc:
			continue
		if npc.global_position.distance_to(candidato.global_position) > 520.0:
			continue
		var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(id_npc, id_candidato)
		var amistad := float(relacion.get("amistad", 0.0))
		var afecto := float(relacion.get("afecto", 0.0))
		var confianza := float(relacion.get("confianza", 0.0))
		var tension := float(relacion.get("tension", 0.0))
		var colaboracion := float(relacion.get("colaboracion", 0.0))
		var motivos_npc := _obtener_motivos_sociales_concretos(id_npc, id_candidato)
		var motivo_concreto: bool = (
			(motivos_npc.get("promesa", false) == true)
			or (motivos_npc.get("asunto", false) == true)
			or (motivos_npc.get("noticia", false) == true)
			or _hay_motivo_social_concreto(id_candidato, id_npc)
		)
		# Ambos perfiles cuentan: una persona muy sociable tampoco debe imponer
		# encuentros casuales a alguien reservado con quien apenas tiene vínculo.
		# Cada dirección consulta sus recuerdos una sola vez. El resultado se
		# reutiliza tanto para validar el encuentro como para puntuar al candidato.
		var memoria_npc := 0.0
		var memoria_candidato := 0.0
		if not motivo_concreto:
			memoria_npc = _calcular_influencia_recuerdos_sociales(id_npc, id_candidato)
		if not _puede_iniciar_encuentro_social(id_npc, relacion, motivo_concreto, memoria_npc):
			continue
		if not motivo_concreto:
			memoria_candidato = _calcular_influencia_recuerdos_sociales(id_candidato, id_npc)
		if not _puede_iniciar_encuentro_social(id_candidato, relacion, motivo_concreto, memoria_candidato):
			continue
		if motivo_concreto:
			memoria_npc = _calcular_influencia_recuerdos_sociales(id_npc, id_candidato)
			memoria_candidato = _calcular_influencia_recuerdos_sociales(id_candidato, id_npc)
		motivos_npc = _completar_motivos_sociales_concretos(
			id_npc, id_candidato, motivos_npc
		)
		var distancia := npc.global_position.distance_to(candidato.global_position)
		var puntuacion := (
			amistad * 0.22 + afecto * 0.18 + confianza * 0.08
			+ colaboracion * 0.06 - tension * 0.2
			+ clampf(520.0 - distancia, 0.0, 520.0) * 0.025
			+ presion_social * 0.08
		)
		# Las experiencias recientes pueden reforzar o enfriar un vínculo,
		# incluso antes de que sus valores sociales cambien mucho.
		# La evaluación es bilateral: importa tanto cómo ve el iniciador al
		# candidato como la experiencia que el candidato conserva del iniciador.
		puntuacion += memoria_npc * 0.7
		puntuacion += memoria_candidato * 0.45
		if (candidato.get_meta("npc_objetivo_social_en_curso", false) == true):
			puntuacion -= 8.0
		if (motivos_npc.get("promesa", false) == true):
			puntuacion += 16.0
		if (motivos_npc.get("asunto", false) == true):
			puntuacion += 12.0
		if (motivos_npc.get("noticia", false) == true):
			puntuacion += 8.0
		if puntuacion > mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor = candidato
	return mejor


## La sociabilidad se consulta desde personaje_social_v1 en Supabase.
## NPC reservados requieren un vínculo o un motivo concreto para buscar/aceptar compañía.
func _obtener_sociabilidad_social(personaje_id: String) -> float:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("obtener_personalidad"):
		return 50.0
	var personalidad: Dictionary = _relationship_system.obtener_personalidad(personaje_id)
	return clampf(float(personalidad.get("sociabilidad", 50.0)), 0.0, 100.0)


func _obtener_umbral_social(personaje_id: String) -> float:
	# 0 sociabilidad -> 84 de presión; 100 -> 58.
	return lerpf(84.0, 58.0, _obtener_sociabilidad_social(personaje_id) / 100.0)


func _puede_iniciar_encuentro_social(
	personaje_id: String,
	relacion: Dictionary,
	motivo_concreto: bool = false,
	memoria_personal: float = 0.0
) -> bool:
	if motivo_concreto:
		return true
	var sociabilidad := _obtener_sociabilidad_social(personaje_id)
	var vinculo := maxf(
		float(relacion.get("amistad", 0.0)),
		maxf(float(relacion.get("afecto", 0.0)), float(relacion.get("confianza", 0.0)))
	)
	# Un rechazo reiterado o una experiencia muy negativa puede frenar un
	# encuentro casual incluso en alguien sociable. Los motivos concretos
	# (promesas, ayuda o noticias) siguen permitiendo resolver la situación.
	if memoria_personal <= -8.0:
		return false
	# Una experiencia positiva repetida puede crear familiaridad antes de que
	# los valores generales de amistad/confianza hayan subido mucho.
	var vinculo_efectivo := maxf(vinculo, maxf(0.0, memoria_personal * 0.8))
	if sociabilidad < 40.0:
		return vinculo_efectivo >= 12.0
	if sociabilidad < 60.0:
		return vinculo_efectivo >= 5.0
	return true


func _obtener_motivos_sociales_concretos(personaje_id: String, pareja_id: String) -> Dictionary:
	var resultado := {
		"promesa": false,
		"asunto": false,
		"noticia": false,
		"promesa_consultada": false,
		"asunto_consultado": false,
		"noticia_consultada": false
	}
	if not is_instance_valid(_relationship_system):
		return resultado
	resultado["promesa_consultada"] = true
	resultado["promesa"] = not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty()
	if (resultado["promesa"] == true):
		return resultado
	resultado["asunto_consultado"] = true
	resultado["asunto"] = not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty()
	if (resultado["asunto"] == true):
		return resultado
	resultado["noticia_consultada"] = true
	resultado["noticia"] = _hay_noticia_compartible(personaje_id, pareja_id)
	return resultado


func _completar_motivos_sociales_concretos(
	personaje_id: String, pareja_id: String, resultado: Dictionary
) -> Dictionary:
	if not is_instance_valid(_relationship_system):
		return resultado
	if not (resultado.get("promesa_consultada", false) == true):
		resultado["promesa"] = not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty()
	if not (resultado.get("asunto_consultado", false) == true):
		resultado["asunto"] = not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty()
	if not (resultado.get("noticia_consultada", false) == true):
		resultado["noticia"] = _hay_noticia_compartible(personaje_id, pareja_id)
	return resultado


func _hay_motivo_social_concreto(personaje_id: String, pareja_id: String) -> bool:
	if not is_instance_valid(_relationship_system):
		return false
	if not _relationship_system.obtener_promesas_pendientes_npc(personaje_id, pareja_id).is_empty():
		return true
	if not _relationship_system.obtener_asuntos_pendientes_npc(personaje_id, pareja_id).is_empty():
		return true
	return _hay_noticia_compartible(personaje_id, pareja_id)


## Resume las últimas experiencias compartidas con una persona.
## Los recuerdos recientes pesan más; la influencia queda acotada para que
## una mala experiencia no borre por sí sola una relación consolidada.
func _calcular_influencia_recuerdos_sociales(
	personaje_id: String,
	pareja_id: String,
	fecha_actual: String = ""
) -> float:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("obtener_recuerdos"):
		return 0.0
	var recuerdos: Array = _relationship_system.obtener_recuerdos(personaje_id)
	var fecha_referencia := fecha_actual if not fecha_actual.strip_edges().is_empty() else _clave_fecha_actual()
	var influencia := 0.0
	var consideradas := 0
	for indice in range(recuerdos.size() - 1, -1, -1):
		var recuerdo_variant: Variant = recuerdos[indice]
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := recuerdo_variant as Dictionary
		if str(recuerdo.get("tipo", "")) != "experiencia_npc":
			continue
		if str(recuerdo.get("con_personaje", "")).strip_edges().to_lower() != pareja_id.strip_edges().to_lower():
			continue
		var resultado := clampf(float(recuerdo.get("resultado", 0.0)), -1.0, 1.0)
		var importancia := clampf(float(recuerdo.get("importancia", 1.0)) / 3.0, 0.25, 1.0)
		var antiguedad := _calcular_antiguedad_recuerdo_dias(
			str(recuerdo.get("momento", "")),
			fecha_referencia
		)
		# Sin fecha válida conservamos el peso por orden de memoria; con fecha
		# válida la influencia disminuye gradualmente, con semivida aproximada de 14 días.
		var vigencia := 1.0 / (1.0 + antiguedad / 14.0)
		influencia += (
			resultado * importancia * vigencia
			* pow(0.65, float(consideradas)) * 5.0
		)
		consideradas += 1
		if consideradas >= 6:
			break
	return clampf(influencia, -15.0, 15.0)


func _calcular_antiguedad_recuerdo_dias(momento: String, fecha_actual: String) -> float:
	var fecha_recuerdo := _convertir_fecha_mundo_a_unix(momento)
	var fecha_referencia := _convertir_fecha_mundo_a_unix(fecha_actual)
	if fecha_recuerdo < 0.0 or fecha_referencia < 0.0:
		return 0.0
	return maxf(0.0, (fecha_referencia - fecha_recuerdo) / 86400.0)


func _convertir_fecha_mundo_a_unix(fecha: String) -> float:
	var partes := fecha.strip_edges().split(":")
	if partes.size() != 3:
		return -1.0
	var anio := int(partes[0])
	var mes := int(partes[1])
	var dia := int(partes[2])
	if anio < 1 or mes < 1 or mes > 12 or dia < 1 or dia > 31:
		return -1.0
	var fecha_dict := {
		"year": anio,
		"month": mes,
		"day": dia,
		"hour": 12,
		"minute": 0,
		"second": 0
	}
	return float(Time.get_unix_time_from_datetime_dict(fecha_dict))


func _registrar_experiencia_social_npc(
	personaje_id: String,
	pareja_id: String,
	tipo_experiencia: String,
	objetivo_id: String,
	resultado: float
) -> void:
	if not is_instance_valid(_relationship_system) or not _relationship_system.has_method("registrar_recuerdo"):
		return
	for participante in [personaje_id, pareja_id]:
		var otro := pareja_id if participante == personaje_id else personaje_id
		_relationship_system.registrar_recuerdo(participante, {
			"tipo": "experiencia_npc",
			"evento": tipo_experiencia,
			"actividad": tipo_experiencia,
			"evento_id": objetivo_id,
			"con_personaje": otro,
			"resultado": clampf(resultado, -1.0, 1.0),
			"importancia": 2.5,
			"momento": _clave_fecha_actual()
		})


func _hay_noticia_compartible(personaje_id: String, pareja_id: String) -> bool:
	if not is_instance_valid(_relationship_system):
		return false
	return _relationship_system.tiene_conocimiento_compartible_nuevo_npc(personaje_id, pareja_id)


func _obtener_punto_encuentro_social(npc: Creature, pareja: Creature) -> Vector2:
	var direccion := pareja.global_position.direction_to(npc.global_position)
	if direccion.length_squared() < 0.001:
		direccion = Vector2.RIGHT
	var candidatos: Array[Vector2] = [
		pareja.global_position + direccion * 58.0,
		pareja.global_position + Vector2.RIGHT * 58.0,
		pareja.global_position + Vector2.DOWN * 58.0,
		pareja.global_position + Vector2.LEFT * 58.0,
		pareja.global_position + Vector2.UP * 58.0
	]
	for punto in candidatos:
		var ruta := _crear_ruta(npc.global_position, punto)
		if not ruta.is_empty():
			return punto
	return Vector2(INF, INF)


func _buscar_npc_por_id_social(personaje_id: String) -> Creature:
	var buscado := personaje_id.strip_edges().to_lower()
	if buscado.is_empty():
		return null
	for candidato_variant in _obtener_npcs_torres():
		if candidato_variant is Creature and npc_en_arbol_y_no_eliminado(candidato_variant):
			var candidato := candidato_variant as Creature
			if candidato.get_personaje_game_id().strip_edges().to_lower() == buscado:
				return candidato
	return null


func _finalizar_objetivo_social_npc(
	npc: Creature,
	pareja: Creature,
	mind: Node,
	personaje_id: String,
	objetivo: Dictionary
) -> void:
	var pareja_id := pareja.get_personaje_game_id().strip_edges()
	var objetivo_id := str(objetivo.get("id", ""))
	var motivo: Dictionary = objetivo.get("motivo", {})
	mind.call("aplicar_satisfaccion", personaje_id, {"socializacion": 22.0, "diversion": 8.0})
	mind.call("registrar_resultado_actividad", personaje_id, str(objetivo.get("tipo", "buscar_compania")), 0.65)
	mind.call("completar_objetivo", personaje_id, objetivo_id, true)
	if is_instance_valid(_relationship_system) and not pareja_id.is_empty():
		var tipo_motivo := str(motivo.get("tipo", objetivo.get("tipo", "buscar_compania")))
		var cambios := {"amistad": 0.6, "confianza": 0.25, "afecto": 0.35}
		var recuerdo := {
			"tipo": tipo_motivo,
			"objetivo": objetivo_id,
			"momento": _clave_fecha_actual()
		}
		var interaccion_registrada := false
		var evento_memoria := ""
		match tipo_motivo:
			"cumplir_promesa":
				var promesa_id := str(motivo.get("promesa_id", ""))
				if not promesa_id.is_empty():
					interaccion_registrada = _relationship_system.resolver_promesa_entre_npc(promesa_id, true)
				var clave_promesa := str(motivo.get("clave_conocimiento", ""))
				if not clave_promesa.is_empty():
					_relationship_system.transmitir_conocimiento_npc(personaje_id, pareja_id, clave_promesa, {"motivo": "promesa_cumplida"})
			"resolver_asunto":
				var asunto_id := str(motivo.get("asunto_id", ""))
				if not asunto_id.is_empty():
					_relationship_system.resolver_asunto_pendiente_npc(asunto_id, true)
				cambios["amistad"] = 1.0
				cambios["confianza"] = 0.8
				evento_memoria = "ayudar"
			"compartir_noticia":
				var clave_noticia := str(motivo.get("clave_conocimiento", ""))
				if not clave_noticia.is_empty() and _relationship_system.transmitir_conocimiento_npc(personaje_id, pareja_id, clave_noticia, {"motivo": "charla_entre_habitantes"}):
					cambios["amistad"] = 1.1
					cambios["respeto"] = 0.7
					recuerdo["evento"] = "compartir_conocimiento"
					evento_memoria = "compartir_conocimiento"
				else:
					cambios["amistad"] = 0.2
			"resolver_desacuerdo":
				cambios["amistad"] = 0.8
				cambios["confianza"] = 0.6
				cambios["tension"] = -4.0
				evento_memoria = "apoyar"
			_:
				pass
		recuerdo["tipo"] = tipo_motivo
		if not interaccion_registrada:
			_relationship_system.registrar_interaccion_entre_npc(personaje_id, pareja_id, cambios, recuerdo)
		if not evento_memoria.is_empty():
			for participante_id in [personaje_id, pareja_id]:
				_relationship_system.registrar_recuerdo(participante_id, {
					"tipo": "evento_social",
					"evento": evento_memoria,
					"evento_id": objetivo_id,
					"con_personaje": pareja_id if participante_id == personaje_id else personaje_id,
					"importancia": 3.0,
					"momento": _clave_fecha_actual()
				})
		var resultado_experiencia := 0.35
		match tipo_motivo:
			"cumplir_promesa":
				resultado_experiencia = 0.65
			"resolver_asunto":
				resultado_experiencia = 0.8
			"compartir_noticia":
				resultado_experiencia = 0.45
			"resolver_desacuerdo":
				resultado_experiencia = 0.15
		_registrar_experiencia_social_npc(
			personaje_id, pareja_id, tipo_motivo, objetivo_id, resultado_experiencia
		)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	_liberar_reserva_objetivo_social(npc, pareja_id)
	npc.remove_meta("npc_objetivo_social")
	npc.remove_meta("npc_objetivo_social_tiempo")
	npc.remove_meta("npc_objetivo_social_espera")
	npc.remove_meta("npc_objetivo_social_en_curso")
	npc.remove_meta("npc_objetivo_social_ultima_posicion")
	npc.remove_meta("npc_objetivo_social_ultimo_progreso_ms")
	_limpiar_reintento_objetivo_social(npc)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")
	npc.set_meta("npc_social_siguiente_intento", _clave_fecha_actual())
	if is_instance_valid(pareja):
		var sistema_conversaciones := get_tree().get_first_node_in_group("npc_conversation_system")
		if is_instance_valid(sistema_conversaciones) and sistema_conversaciones.has_method("iniciar_conversacion_social_autonoma"):
			sistema_conversaciones.call("iniciar_conversacion_social_autonoma", npc, pareja, motivo)


func _cancelar_objetivo_social_npc(npc: Creature, mind: Node, personaje_id: String) -> void:
	var objetivo: Dictionary = npc.get_meta("npc_objetivo_social", {})
	var pareja_id := str(objetivo.get("objetivo_personaje", ""))
	_liberar_reserva_objetivo_social(npc, pareja_id)
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento != null:
		movimiento.detener_por_rutina()
	if not objetivo.is_empty():
		mind.call("completar_objetivo", personaje_id, str(objetivo.get("id", "")), false)
	npc.remove_meta("npc_objetivo_social")
	npc.remove_meta("npc_objetivo_social_tiempo")
	npc.remove_meta("npc_objetivo_social_espera")
	npc.remove_meta("npc_objetivo_social_en_curso")
	npc.remove_meta("npc_objetivo_social_ultima_posicion")
	npc.remove_meta("npc_objetivo_social_ultimo_progreso_ms")
	# Una nueva iniciativa debe comenzar con su propio presupuesto de reintentos;
	# no heredar fallos ni temporizadores del objetivo que acaba de cancelarse.
	_limpiar_reintento_objetivo_social(npc)
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_firma", "")


func _tiene_reserva_social_activa(candidato: Creature) -> bool:
	var propietario_id := str(candidato.get_meta("npc_objetivo_social_reservado_por", "")).strip_edges().to_lower()
	if propietario_id.is_empty():
		return false
	var propietario := _buscar_npc_por_id_social(propietario_id)
	if not is_instance_valid(propietario) or not propietario.is_alive:
		candidato.remove_meta("npc_objetivo_social_reservado_por")
		return false
	var objetivo: Dictionary = propietario.get_meta("npc_objetivo_social", {})
	var objetivo_pareja := str(objetivo.get("objetivo_personaje", "")).strip_edges().to_lower()
	if objetivo.is_empty() or objetivo_pareja != candidato.get_personaje_game_id().strip_edges().to_lower():
		candidato.remove_meta("npc_objetivo_social_reservado_por")
		return false
	return true


func _liberar_reserva_objetivo_social(npc: Creature, pareja_id: String) -> void:
	var pareja := _buscar_npc_por_id_social(pareja_id)
	if not is_instance_valid(pareja):
		return
	var propietario := str(pareja.get_meta("npc_objetivo_social_reservado_por", "")).to_lower()
	if propietario == npc.get_personaje_game_id().strip_edges().to_lower():
		pareja.remove_meta("npc_objetivo_social_reservado_por")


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
