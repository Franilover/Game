extends RefCounted
class_name NPCScheduleInteriorRules

## Reglas y estado de los puestos de trabajo interiores:
## actividad, duración, reservas compartidas y finalización de bloques.

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const NPC_SCHEDULE_FURNITURE_RULES = preload("res://scripts/world/npc/npc_schedule_furniture_rules.gd")
const NPC_SCHEDULE_LOCATION_CATALOG = preload("res://scripts/world/npc/npc_schedule_location_catalog.gd")
const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")
const DISTANCIA_LLEGADA: float = NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA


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
	if NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(texto) or texto.contains("servir"):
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


static func iniciar_actividad_puesto_interior(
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


static func debe_completar_produccion_con_interior_cerrado(
	interior_activo: bool,
	npc_en_su_edificio: bool,
	puesto_en_uso: bool,
	actividad_terminada: bool
) -> bool:
	return not interior_activo and npc_en_su_edificio and puesto_en_uso and actividad_terminada


static func interior_objetivo_activo(interior_activo: bool, interior_actual: String, edificio_id: String) -> bool:
	return interior_activo and interior_actual.strip_edges().to_lower() == edificio_id.strip_edges().to_lower()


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



static func es_ubicacion_hogar(edificio_id: String) -> bool:
	var edificio := edificio_id.strip_edges().to_lower()
	return NPC_SCHEDULE_LOCATION_CATALOG.HOGARES_NPC.values().has(edificio) or edificio == "castillo"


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


static func resolver_actividad_paseo_interior(actividad_guardada: String, actividad_programada: String) -> String:
	var guardada := actividad_guardada.strip_edges().to_lower()
	if not guardada.is_empty():
		return guardada
	return actividad_programada.strip_edges().to_lower()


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
