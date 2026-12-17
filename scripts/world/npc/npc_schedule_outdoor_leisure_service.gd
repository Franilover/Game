extends RefCounted
class_name NPCScheduleOutdoorLeisureService

## Paseos ambientales de la plaza. Gestiona pausas, condiciones de actividad,
## miradas y desplazamientos deterministas mediante dependencias inyectadas.

const NPC_SCHEDULE_LOCATION_CATALOG = preload("res://scripts/world/npc/npc_schedule_location_catalog.gd")

var _detener_animacion: Callable
var _limpiar_mirada: Callable
var _obtener_tiempo: Callable
var _actualizar_animacion: Callable
var _actualizar_mirada: Callable
var _obtener_jugador: Callable
var _obtener_zona: Callable
var _navegacion_lista: Callable
var _obtener_npcs: Callable
var _crear_ruta: Callable


func configurar(
	detener_animacion: Callable,
	limpiar_mirada: Callable,
	obtener_tiempo: Callable,
	actualizar_animacion: Callable,
	actualizar_mirada: Callable,
	obtener_jugador: Callable,
	obtener_zona: Callable,
	navegacion_lista: Callable,
	obtener_npcs: Callable,
	crear_ruta: Callable
) -> void:
	_detener_animacion = detener_animacion
	_limpiar_mirada = limpiar_mirada
	_obtener_tiempo = obtener_tiempo
	_actualizar_animacion = actualizar_animacion
	_actualizar_mirada = actualizar_mirada
	_obtener_jugador = obtener_jugador
	_obtener_zona = obtener_zona
	_navegacion_lista = navegacion_lista
	_obtener_npcs = obtener_npcs
	_crear_ruta = crear_ruta


func actualizar(npc: Creature, minutos: int) -> void:
	if not is_instance_valid(npc):
		return
	# La conversación con el jugador debe impedir que se inicie un paseo
	# ambiental en paralelo. Se conserva la orientación cara a cara.
	if npc.get_meta("dialogo_rutina_pausada", false) or npc.get_meta("conversacion_npc_bloqueada", false):
		_detener_animacion.call(npc)
		return
	# En días laborales, un NPC con oficio no hace paseos ambientales al azar.
	# Sus desplazamientos sólo proceden de la rutina laboral (por ejemplo,
	# la ronda de Darven); el día 5 sí puede disfrutar de su descanso.
	if not (npc.get_meta("habitante_sin_oficio", false) == true):
		var tiempo_trabajo_variant: Variant = _obtener_tiempo.call()
		var tiempo_trabajo: Dictionary = tiempo_trabajo_variant if tiempo_trabajo_variant is Dictionary else {}
		var dia_trabajo := posmod(int(tiempo_trabajo.get("dia", 1)) - 1, 5)
		if dia_trabajo != 4:
			_detener_animacion.call(npc)
			_limpiar_mirada.call(npc, false)
			return
	if (npc.get_meta("rutina_en_edificio", false) == true):
		_detener_animacion.call(npc)
		_limpiar_mirada.call(npc, false)
		return
	if (
		(npc.get_meta("rutina_en_transito", false) == true)
		or (npc.get_meta("actividad_social_activa", false) == true)
		or (npc.get_meta("acercamiento_social_activo", false) == true)
		or (npc.get_meta("_conversacion_ambiental_activa", false) == true)
		or (npc.get_meta("cinematica_npc_activa", false) == true)
	):
		_detener_animacion.call(npc)
		_limpiar_mirada.call(npc, false)
		return
	if str(npc.get_meta("rutina_ubicacion", "")) != "plaza":
		_detener_animacion.call(npc)
		_limpiar_mirada.call(npc, false)
		return
	_actualizar_animacion.call(npc)
	if str(npc.get_meta("rutina_actual", "")).begins_with("encuentro_trio_"):
		_limpiar_mirada.call(npc, false)
		return
	_actualizar_mirada.call(npc)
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
	var jugador := _obtener_jugador.call() as Node2D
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
	if not is_instance_valid(_obtener_zona.call()) or not bool(_navegacion_lista.call()):
		return
	if not npc.has_meta("rutina_ancla_ocio"):
		npc.set_meta("rutina_ancla_ocio", npc.global_position)
	var ancla: Vector2 = npc.get_meta("rutina_ancla_ocio", npc.global_position)
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()

	var desplazamientos: Array = NPC_SCHEDULE_LOCATION_CATALOG.DESPLAZAMIENTOS_PASEO_EXTERIOR.get(
		nombre,
		NPC_SCHEDULE_LOCATION_CATALOG.DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT
	)
	var tiempo_variant: Variant = _obtener_tiempo.call()
	var tiempo: Dictionary = tiempo_variant if tiempo_variant is Dictionary else {}
	var fecha := "%s|%s" % [str(tiempo.get("anio", 0)), str(tiempo.get("dia", 1))]
	var indice := posmod(hash(nombre + "|" + fecha + "|" + str(minutos / 5)), desplazamientos.size())
	var desplazamiento: Vector2 = desplazamientos[indice]
	var destino := ancla + desplazamiento
	for otro_variant in _obtener_npcs.call():
		if not otro_variant is Creature or otro_variant == npc or not is_instance_valid(otro_variant):
			continue
		var otro := otro_variant as Creature
		if not (otro.get_meta("rutina_en_edificio", false) == true) and otro.global_position.distance_to(destino) < 28.0:
			destino = ancla + desplazamientos[posmod(indice + 1, desplazamientos.size())]
			break
	var ruta_variant: Variant = _crear_ruta.call(npc.global_position, destino)
	var ruta: PackedVector2Array = ruta_variant if ruta_variant is PackedVector2Array else PackedVector2Array()
	if ruta.is_empty():
		npc.set_meta("rutina_paseo_exterior_siguiente", posmod(minutos + 2, 1440))
		return
	movimiento.establecer_ruta(ruta)
	npc.set_meta("rutina_paseo_exterior_activo", true)
	npc.set_meta("rutina_en_transito", true)
