extends RefCounted
class_name DialogueResearchMemoryStore

## Persistencia acotada de consultas sobre objetos. La sesión entrega el
## contexto del encuentro; este servicio solo administra datos de memoria.
const MAX_CONSULTAS_POR_PERSONAJE := 40


func tiene_consulta(game_state: Object, personaje_id: String, item_id: String) -> bool:
	var progreso := _obtener_progreso(game_state)
	var consultas_variant: Variant = progreso.get("consultas_investigacion", {})
	if not consultas_variant is Dictionary:
		return false
	var npc_variant: Variant = (consultas_variant as Dictionary).get(personaje_id, {})
	return npc_variant is Dictionary and (npc_variant as Dictionary).has(item_id)


func obtener_consulta(game_state: Object, personaje_id: String, item_id: String) -> Dictionary:
	var progreso := _obtener_progreso(game_state)
	if progreso.is_empty():
		return {}
	var consultas_variant: Variant = progreso.get("consultas_investigacion", {})
	if not consultas_variant is Dictionary:
		return {}
	var npc_variant: Variant = (consultas_variant as Dictionary).get(personaje_id, {})
	if not npc_variant is Dictionary:
		return {}
	var consulta_variant: Variant = (npc_variant as Dictionary).get(item_id, {})
	return (consulta_variant as Dictionary).duplicate(true) if consulta_variant is Dictionary else {}


func obtener_respuesta_previa(game_state: Object, personaje_id: String, item_id: String) -> String:
	var consulta := obtener_consulta(game_state, personaje_id, item_id)
	return str(consulta.get("respuesta", "")).strip_edges()


func registrar_consulta(
	game_state: Object,
	personaje_id: String,
	item_id: String,
	nombre_item: String,
	respuesta: String,
	contexto_conversacion: Dictionary
) -> bool:
	if (
		game_state == null
		or not is_instance_valid(game_state)
		or personaje_id.strip_edges().is_empty()
		or item_id.strip_edges().is_empty()
		or respuesta.strip_edges().is_empty()
		or not game_state.has_method("obtener_conversaciones_npc")
		or not game_state.has_method("guardar_conversaciones_npc")
	):
		return false

	var progreso := _obtener_progreso(game_state)
	var consultas_variant: Variant = progreso.get("consultas_investigacion", {})
	var consultas: Dictionary = (
		(consultas_variant as Dictionary).duplicate(true)
		if consultas_variant is Dictionary
		else {}
	)
	var npc_variant: Variant = consultas.get(personaje_id, {})
	var por_personaje: Dictionary = (
		(npc_variant as Dictionary).duplicate(true)
		if npc_variant is Dictionary
		else {}
	)

	# Reinsertar la clave actualiza su antigüedad para que la expulsión sea LRU.
	por_personaje.erase(item_id)
	por_personaje[item_id] = {
		"nombre": nombre_item,
		"respuesta": respuesta,
		"contexto_conversacion": contexto_conversacion.duplicate(true)
	}
	while por_personaje.size() > MAX_CONSULTAS_POR_PERSONAJE:
		var claves := por_personaje.keys()
		if claves.is_empty():
			break
		por_personaje.erase(claves[0])

	consultas[personaje_id] = por_personaje
	progreso["consultas_investigacion"] = consultas
	game_state.call("guardar_conversaciones_npc", progreso)
	return true


func _obtener_progreso(game_state: Object) -> Dictionary:
	if (
		game_state == null
		or not is_instance_valid(game_state)
		or not game_state.has_method("obtener_conversaciones_npc")
	):
		return {}
	var progreso_variant: Variant = game_state.call("obtener_conversaciones_npc")
	return (progreso_variant as Dictionary).duplicate(true) if progreso_variant is Dictionary else {}
