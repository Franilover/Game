extends RefCounted
class_name NPCScheduleTrioEncounterService

## Resuelve el encuentro semanal de Mara, Ivo y Nima.
## La disponibilidad, los vínculos y las invitaciones se consultan mediante
## callbacks; NPCScheduleSystem conserva la aplicación del horario y movimiento.

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")

const NOMBRES_PARTICIPANTES: Array[String] = ["mara", "ivo", "nima"]
const PAREJAS_PARTICIPANTES: Array[Array] = [
	["mara", "ivo"],
	["mara", "nima"],
	["ivo", "nima"]
]
const POSICIONES_PLAZA: Dictionary = {
	"mara": Vector2(-42.0, 18.0),
	"ivo": Vector2(42.0, 18.0),
	"nima": Vector2(0.0, -32.0)
}

var _relationship_system: RelationshipSystemService
var _obtener_npcs: Callable
var _obtener_tiempo: Callable
var _seleccionar_rutina: Callable
var _puede_participar_en_evento: Callable
var _evaluar_invitacion: Callable


func configurar(relationship_system: RelationshipSystemService, callbacks: Dictionary) -> void:
	_relationship_system = relationship_system
	_obtener_npcs = callbacks.get("obtener_npcs", Callable())
	_obtener_tiempo = callbacks.get("obtener_tiempo", Callable())
	_seleccionar_rutina = callbacks.get("seleccionar_rutina", Callable())
	_puede_participar_en_evento = callbacks.get("puede_participar_en_evento", Callable())
	_evaluar_invitacion = callbacks.get("evaluar_invitacion", Callable())


func obtener_rutina(
	npc_actual: Creature,
	dia_semana: int,
	minutos: int,
	rutina_actual: Dictionary,
	evento_comunitario: Dictionary
) -> Dictionary:
	if (
		minutos < 1020
		or minutos >= 1140
		or not is_instance_valid(_relationship_system)
		or not is_instance_valid(npc_actual)
	):
		return {}
	if not evento_comunitario.is_empty():
		return {}
	var nombre_actual := npc_actual.get_nombre_visual().strip_edges().to_lower()
	if nombre_actual not in NOMBRES_PARTICIPANTES:
		return {}
	if (
		not _obtener_npcs.is_valid()
		or not _obtener_tiempo.is_valid()
		or not _seleccionar_rutina.is_valid()
		or not _puede_participar_en_evento.is_valid()
		or not _evaluar_invitacion.is_valid()
	):
		return {}

	var progreso: Dictionary = {}
	if GameState.has_method("obtener_conversaciones_npc"):
		var progreso_variant: Variant = GameState.call("obtener_conversaciones_npc")
		if progreso_variant is Dictionary:
			progreso = progreso_variant

	# Resuelve los tres participantes en un solo recorrido del grupo y conserva
	# el primer NPC válido encontrado para cada nombre, como hacía el sistema.
	var participantes: Dictionary = {}
	var npcs_variant: Variant = _obtener_npcs.call()
	if npcs_variant is Array:
		for candidato_variant in npcs_variant as Array:
			if not candidato_variant is Creature or not is_instance_valid(candidato_variant):
				continue
			var candidato := candidato_variant as Creature
			var nombre_candidato := candidato.get_nombre_visual().strip_edges().to_lower()
			if nombre_candidato in NOMBRES_PARTICIPANTES and not participantes.has(nombre_candidato):
				participantes[nombre_candidato] = candidato

	for nombre in NOMBRES_PARTICIPANTES:
		var participante := participantes.get(nombre) as Creature
		if not is_instance_valid(participante) or not participante.is_alive:
			return {}

	var relaciones: Array[Dictionary] = []
	for par in PAREJAS_PARTICIPANTES:
		var npc_a := participantes[str(par[0])] as Creature
		var npc_b := participantes[str(par[1])] as Creature
		var relacion: Dictionary = _relationship_system.obtener_relacion_entre_npc(
			npc_a.get_personaje_game_id(), npc_b.get_personaje_game_id()
		)
		relaciones.append(relacion)
	if not NPC_SCHEDULE_RULES.cumple_requisitos_encuentro_trio(progreso, relaciones):
		return {}

	var tiempo_variant: Variant = _obtener_tiempo.call()
	var tiempo: Dictionary = tiempo_variant if tiempo_variant is Dictionary else {}
	var anio := int(tiempo.get("anio", 0))
	var semana := int((int(tiempo.get("dia", 1)) - 1) / 5)

	# Sólo se escoge una fecha en la que los tres estén libres; el día de
	# mercado y comida comunitaria queda excluido de la reunión privada.
	var dias_disponibles: Array[int] = []
	for dia_candidato in range(5):
		if dia_candidato == 4:
			continue
		var todos_libres := true
		for nombre in NOMBRES_PARTICIPANTES:
			var participante := participantes[nombre] as Creature
			var rutinas_variant: Variant = participante.datos.get("rutinas", [])
			var base_variant: Variant = _seleccionar_rutina.call(
				rutinas_variant, dia_candidato, minutos, participante.get_nombre_visual()
			)
			var base: Dictionary = base_variant if base_variant is Dictionary else {}
			if not bool(_puede_participar_en_evento.call(base)):
				todos_libres = false
				break
		if todos_libres:
			dias_disponibles.append(dia_candidato)
	if dias_disponibles.is_empty():
		return {}

	var indice_dia := posmod(hash("mara_ivo_nima|" + str(anio) + "|" + str(semana)), dias_disponibles.size())
	var dia_elegido := dias_disponibles[indice_dia]
	if dia_semana != dia_elegido or not bool(_puede_participar_en_evento.call(rutina_actual)):
		return {}

	# La evaluación de invitaciones es de sólo lectura: la disponibilidad no
	# debe caducar ni guardar invitaciones como efecto secundario.
	for nombre in NOMBRES_PARTICIPANTES:
		var participante := participantes[nombre] as Creature
		var resultado_variant: Variant = _evaluar_invitacion.call(
			participante.get_personaje_game_id().strip_edges(),
			anio,
			int(tiempo.get("dia", 1)),
			minutos
		)
		var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
		var evaluacion_variant: Variant = resultado.get("evaluacion", {})
		var evaluacion: Dictionary = evaluacion_variant if evaluacion_variant is Dictionary else {}
		if evaluacion.get("activa", false) == true:
			return {}

	return {
		"clave": "encuentro_trio_mara_ivo_nima",
		"ubicacion_clave": "plaza",
		"actividad_clave": "reunirse_con_amigos",
		"posicion_absoluta_plaza": POSICIONES_PLAZA[nombre_actual],
		"activo": true
	}
