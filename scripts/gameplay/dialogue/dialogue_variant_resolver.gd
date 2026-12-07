extends RefCounted
class_name DialogueVariantResolver

## Resuelve la variante que debe iniciar una conversación.
## DialogueSystem conserva las reglas de dominio existentes; este servicio
## coordina su aplicación y mantiene fuera del coordinador el flujo de selección.

var _dialogue: Node


func configurar(dialogue: Node) -> void:
	_dialogue = dialogue


func seleccionar(datos: Dictionary) -> Dictionary:
	if not is_instance_valid(_dialogue):
		return datos.duplicate(true)

	var variantes_variant: Variant = datos.get("variantes", [])
	var personaje_id := str(_dialogue.call("_obtener_personaje_id_actual"))

	if not variantes_variant is Array:
		var relationship_system: Variant = _dialogue.get("relationship_system")
		if not personaje_id.is_empty() and relationship_system != null:
			var estado_inicial: Dictionary = relationship_system.obtener_estado_dialogo(personaje_id)
			if (
				bool(estado_inicial.get("primera_vez", false))
				and (datos.has("lineas") or datos.has("texto"))
				and bool(_dialogue.call("_variante_tiene_lineas_validas", datos))
			):
				return datos.duplicate(true)
		var rutina_sin_variantes: Dictionary = _dialogue.call("_crear_dialogo_rutina_contextual")
		return rutina_sin_variantes if not rutina_sin_variantes.is_empty() else datos.duplicate(true)

	var principal: Dictionary = {}
	var mejor_mision: Dictionary = {}
	var prioridad_mision := -2147483648
	var especificidad_mision := -1
	var mission_manager: Variant = _dialogue.get("mission_manager")

	for variante_variant in variantes_variant as Array:
		if not variante_variant is Dictionary:
			continue
		var variante := (variante_variant as Dictionary).duplicate(true)
		if (
			not bool(_dialogue.call("_variante_cumple_condiciones", variante))
			or not bool(_dialogue.call("_variante_tiene_lineas_validas", variante))
		):
			continue

		var requisito_variant: Variant = variante.get("requisito", {})
		if requisito_variant is Dictionary and not (requisito_variant as Dictionary).is_empty():
			var requisito := requisito_variant as Dictionary
			if (
				mission_manager != null
				and mission_manager.cumple_requisito_dialogo(requisito)
				and not bool(_dialogue.call("_variante_ya_mostrada", variante, personaje_id))
			):
				var prioridad := int(variante.get("prioridad", 0))
				var especificidad := int(_dialogue.call("_obtener_especificidad_variante", variante))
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

	if not mejor_mision.is_empty():
		return mejor_mision

	var relationship_system: Variant = _dialogue.get("relationship_system")
	if not personaje_id.is_empty():
		var estado_inicial: Dictionary = (
			relationship_system.obtener_estado_dialogo(personaje_id)
			if relationship_system != null
			else {}
		)
		if bool(estado_inicial.get("primera_vez", false)):
			if not principal.is_empty():
				return principal.duplicate(true)
			if (
				(datos.has("lineas") or datos.has("texto"))
				and bool(_dialogue.call("_variante_tiene_lineas_validas", datos))
			):
				return datos.duplicate(true)

		var condicionada: Dictionary = _dialogue.call(
			"_seleccionar_variante_condicionada", variantes_variant as Array, personaje_id
		)
		if not condicionada.is_empty():
			return condicionada

		var contextual: Dictionary = _dialogue.call(
			"_seleccionar_variante_contextual", variantes_variant as Array, personaje_id
		)
		if not contextual.is_empty():
			return contextual

		if relationship_system != null:
			var disponibles: Array = []
			for variante_social_variant in variantes_variant as Array:
				if not variante_social_variant is Dictionary:
					continue
				var variante_social := variante_social_variant as Dictionary
				if (
					bool(_dialogue.call("_variante_cumple_condiciones", variante_social))
					and bool(_dialogue.call("_variante_tiene_lineas_validas", variante_social))
					and not bool(_dialogue.call("_variante_ya_mostrada", variante_social, personaje_id))
				):
					disponibles.append(variante_social)
			var seleccion: Dictionary = relationship_system.seleccionar_variante_dialogo(
				disponibles, personaje_id
			)
			if (
				not seleccion.is_empty()
				and str(seleccion.get("clave", "")).strip_edges().to_lower() != "principal"
			):
				return seleccion.duplicate(true)

	var rutina: Dictionary = _dialogue.call("_crear_dialogo_rutina_contextual")
	if not rutina.is_empty():
		return rutina
	if not principal.is_empty():
		return principal
	if bool(_dialogue.call("_variante_tiene_lineas_validas", datos)):
		return datos.duplicate(true)
	return {}
