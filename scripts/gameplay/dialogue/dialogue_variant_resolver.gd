extends RefCounted
class_name DialogueVariantResolver

## Selecciona variantes usando una instantánea explícita del estado del diálogo.
## No conoce DialogueSystem ni invoca métodos privados del coordinador.

var _contexto: Dictionary = {}
var _evaluador: DialogueConditionEvaluator = null
var _rutina_factory: Callable = Callable()


func configurar(contexto: Dictionary, evaluador: DialogueConditionEvaluator, rutina_factory: Callable = Callable()) -> void:
	_contexto = contexto.duplicate(false)
	_evaluador = evaluador
	_rutina_factory = rutina_factory


func seleccionar(datos: Dictionary) -> Dictionary:
	if _evaluador == null:
		return datos.duplicate(true)

	var variantes_variant: Variant = datos.get("variantes", [])
	var personaje_id := str(_contexto.get("personaje_id", ""))
	var relationship_system: Variant = _contexto.get("relationship_system")
	var mission_manager: Variant = _contexto.get("mission_manager")
	var contexto_temporal: Dictionary = _contexto.get("contexto_temporal", {})
	var contexto_ciclo: Dictionary = _contexto.get("contexto_ciclo", {})
	var estado_inicial: Dictionary = {}
	if relationship_system != null and not personaje_id.is_empty():
		estado_inicial = relationship_system.obtener_estado_dialogo(personaje_id)

	if not variantes_variant is Array:
		if bool(estado_inicial.get("primera_vez", false)) and (datos.has("lineas") or datos.has("texto")) and _evaluador.variante_tiene_lineas_validas(datos):
			return datos.duplicate(true)
		var rutina_sin_variantes := _crear_dialogo_rutina()
		return rutina_sin_variantes if not rutina_sin_variantes.is_empty() else datos.duplicate(true)

	var variantes := variantes_variant as Array
	var principal: Dictionary = {}
	var mejor_mision: Dictionary = {}
	var prioridad_mision := -2147483648
	var especificidad_mision := -1

	for variante_variant in variantes:
		if not variante_variant is Dictionary:
			continue
		var variante := (variante_variant as Dictionary).duplicate(true)
		if not _variante_disponible(variante, personaje_id, contexto_temporal):
			continue

		var requisito_variant: Variant = variante.get("requisito", {})
		if requisito_variant is Dictionary and not (requisito_variant as Dictionary).is_empty():
			if mission_manager != null and mission_manager.cumple_requisito_dialogo(requisito_variant as Dictionary) and not _evaluador.variante_ya_mostrada(variante, personaje_id, contexto_ciclo):
				var prioridad := int(variante.get("prioridad", 0))
				var especificidad := _evaluador.obtener_especificidad(variante)
				if _es_mejor(variante, mejor_mision, prioridad, prioridad_mision, especificidad, especificidad_mision):
					mejor_mision = variante
					prioridad_mision = prioridad
					especificidad_mision = especificidad
			continue

		if str(variante.get("clave", "")).strip_edges().to_lower() == "principal":
			principal = variante

	if not mejor_mision.is_empty():
		return mejor_mision

	if not personaje_id.is_empty() and bool(estado_inicial.get("primera_vez", false)):
		if not principal.is_empty():
			return principal.duplicate(true)
		if (datos.has("lineas") or datos.has("texto")) and _evaluador.variante_tiene_lineas_validas(datos):
			return datos.duplicate(true)

	if not personaje_id.is_empty():
		var condicionada := _seleccionar_condicionada(variantes, personaje_id, contexto_temporal, contexto_ciclo)
		if not condicionada.is_empty():
			return condicionada

		var contextual := _seleccionar_contextual(variantes, personaje_id, contexto_temporal, contexto_ciclo, relationship_system)
		if not contextual.is_empty():
			return contextual

		if relationship_system != null:
			var disponibles: Array = []
			for variante_social_variant in variantes:
				if not variante_social_variant is Dictionary:
					continue
				variante_social_variant = variante_social_variant as Dictionary
				if _variante_disponible(variante_social_variant, personaje_id, contexto_temporal) and not _evaluador.variante_ya_mostrada(variante_social_variant, personaje_id, contexto_ciclo):
					disponibles.append(variante_social_variant)
			var seleccion: Dictionary = relationship_system.seleccionar_variante_dialogo(disponibles, personaje_id)
			if not seleccion.is_empty() and str(seleccion.get("clave", "")).strip_edges().to_lower() != "principal":
				return seleccion.duplicate(true)

	var rutina := _crear_dialogo_rutina()
	if not rutina.is_empty():
		return rutina
	if not principal.is_empty():
		return principal
	if _evaluador.variante_tiene_lineas_validas(datos):
		return datos.duplicate(true)
	return {}


func _variante_disponible(variante: Dictionary, personaje_id: String, contexto_temporal: Dictionary) -> bool:
	return _evaluador.variante_cumple_condiciones(variante, contexto_temporal) and _evaluador.variante_tiene_lineas_validas(variante)


func _seleccionar_condicionada(variantes: Array, personaje_id: String, contexto_temporal: Dictionary, contexto_ciclo: Dictionary) -> Dictionary:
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
		if not _variante_disponible(variante, personaje_id, contexto_temporal):
			continue
		if str(variante.get("clave", "")).strip_edges().to_lower() == "principal":
			continue
		if _evaluador.variante_ya_mostrada(variante, personaje_id, contexto_ciclo):
			continue
		var prioridad := int(variante.get("prioridad", 0))
		var especificidad := _evaluador.obtener_especificidad(variante)
		if _es_mejor(variante, mejor, prioridad, mejor_prioridad, especificidad, mejor_especificidad):
			mejor = variante.duplicate(true)
			mejor_prioridad = prioridad
			mejor_especificidad = especificidad
	return mejor


func _seleccionar_contextual(variantes: Array, personaje_id: String, contexto_temporal: Dictionary, contexto_ciclo: Dictionary, relationship_system: Variant) -> Dictionary:
	if relationship_system == null or not relationship_system.has_method("obtener_contexto_temporal") or not bool(contexto_temporal.get("calendario_cargado", false)):
		return {}
	var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id)
	var mejor: Dictionary = {}
	var mejor_prioridad := -2147483648
	var mejor_especificidad := -1
	for variante_variant in variantes:
		if not variante_variant is Dictionary:
			continue
		var variante := variante_variant as Dictionary
		if not _variante_disponible(variante, personaje_id, contexto_temporal):
			continue
		var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
		if not requisito_contextual_variant is Dictionary:
			continue
		var requisito_contextual := requisito_contextual_variant as Dictionary
		if requisito_contextual.is_empty() or not _evaluador.cumple_requisito_contextual(requisito_contextual, contexto_temporal):
			continue
		if _evaluador.variante_ya_mostrada(variante, personaje_id, contexto_ciclo):
			continue
		var requisito_social_variant: Variant = variante.get("requisito_social", {})
		if requisito_social_variant is Dictionary:
			var requisito_social := requisito_social_variant as Dictionary
			if not requisito_social.is_empty() and not _evaluador.cumple_requisito_social(requisito_social, relacion):
				continue
		var prioridad := int(variante.get("prioridad", 0))
		var especificidad := _evaluador.obtener_especificidad(variante)
		if _es_mejor(variante, mejor, prioridad, mejor_prioridad, especificidad, mejor_especificidad):
			mejor = variante.duplicate(true)
			mejor_prioridad = prioridad
			mejor_especificidad = especificidad
	return mejor


func _es_mejor(variante: Dictionary, mejor: Dictionary, prioridad: int, mejor_prioridad: int, especificidad: int, mejor_especificidad: int) -> bool:
	if mejor.is_empty() or prioridad > mejor_prioridad:
		return true
	if prioridad < mejor_prioridad:
		return false
	if especificidad > mejor_especificidad:
		return true
	if especificidad < mejor_especificidad:
		return false
	return str(variante.get("clave", "")) < str(mejor.get("clave", ""))


func _crear_dialogo_rutina() -> Dictionary:
	if not _rutina_factory.is_valid():
		return {}
	var rutina_variant: Variant = _rutina_factory.call()
	return rutina_variant if rutina_variant is Dictionary else {}
