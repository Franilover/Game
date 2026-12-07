extends RefCounted
class_name DialogueSocialTopicResolver

## Convierte los temas canónicos del NPC en opciones utilizables por el menú.
## Las reglas personales y la selección de respuestas siguen delegadas al motor.


func construir_opciones(
	categoria: String,
	personaje_id: String,
	datos_dialogo: Dictionary,
	relaciones: Object,
	cumple_requisitos: Callable,
	obtener_respuesta: Callable,
	obtener_importancia: Callable
) -> Array[Dictionary]:
	var opciones: Array[Dictionary] = []
	var categoria_normalizada := categoria.strip_edges().to_lower()
	if personaje_id.strip_edges().is_empty():
		return opciones

	# La estructura narrativa nueva es prioritaria incluso si la categoría
	# solicitada está vacía. El formato anterior sólo sirve de compatibilidad.
	var temas_variant: Variant = []
	var estructura_narrativa_nueva := false
	var contenido_variant: Variant = datos_dialogo.get("contenido_narrativo", {})
	if contenido_variant is Dictionary:
		var contenido := contenido_variant as Dictionary
		var temas_nuevos_variant: Variant = contenido.get("temas", {})
		if contenido.has("temas") and temas_nuevos_variant is Dictionary:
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

	var relacion := _obtener_relacion(relaciones, personaje_id)
	var recuerdos := _obtener_recuerdos(relaciones, personaje_id)
	var hitos_agregados: Dictionary = {}
	if categoria_normalizada == "preguntar" and _objeto_valido(relaciones):
		if relaciones.has_method("preparar_hitos_preguntas"):
			relaciones.call("preparar_hitos_preguntas", personaje_id, temas_variant)

	for tema_variant in temas_variant as Array:
		if not tema_variant is Dictionary:
			continue
		var tema := tema_variant as Dictionary
		var tipo_tema := str(tema.get("tipo", "")).strip_edges().to_lower()
		if not estructura_narrativa_nueva and categoria_normalizada == "preguntar":
			if tipo_tema not in ["preguntar", "pregunta", "preguntas"]:
				continue
			if not _hito_pregunta_desbloqueado(relaciones, personaje_id, tema):
				continue
			var clave_hito := str(int(tema.get("hito", tema.get("hito_id", 0))))
			if hitos_agregados.has(clave_hito):
				continue
		elif not estructura_narrativa_nueva and tipo_tema != categoria_normalizada:
			continue

		if cumple_requisitos.is_valid() and not bool(cumple_requisitos.call(tema, relacion, recuerdos)):
			continue

		var clave_tema := str(tema.get("clave", "")).strip_edges()
		var titulo := str(tema.get("texto", "")).strip_edges()
		var texto_jugador := str(tema.get("jugador", "")).strip_edges()
		var respuesta := ""
		if obtener_respuesta.is_valid():
			respuesta = str(obtener_respuesta.call(tema, clave_tema, recuerdos, relacion)).strip_edges()
		if clave_tema.is_empty() or titulo.is_empty() or texto_jugador.is_empty() or respuesta.is_empty():
			continue

		var importancia := 1.0
		if obtener_importancia.is_valid():
			importancia = float(obtener_importancia.call(tema))
		var opcion := {
			"clave": clave_tema,
			"tipo": categoria_normalizada,
			"texto": titulo,
			"jugador": texto_jugador,
			"respuesta": respuesta,
			"respuesta_variantes_personalidad": tema.get("respuesta_variantes_personalidad", tema.get("variantes_personalidad", {})),
			"respuesta_variantes_relacion": tema.get("respuesta_variantes_relacion", tema.get("variantes_relacion", {})),
			"evento": str(tema.get("evento", "interesarse")),
			"importancia": importancia
		}
		var acciones_variant: Variant = tema.get("acciones", [])
		if acciones_variant is Array:
			opcion["acciones"] = (acciones_variant as Array).duplicate(true)
		opciones.append(opcion)
		if categoria_normalizada == "preguntar":
			hitos_agregados[str(int(tema.get("hito", tema.get("hito_id", 0))))] = true

	return opciones


func _obtener_relacion(relaciones: Object, personaje_id: String) -> Dictionary:
	if not _objeto_valido(relaciones) or not relaciones.has_method("obtener_relacion"):
		return {}
	var resultado: Variant = relaciones.call("obtener_relacion", personaje_id)
	return resultado.duplicate(true) if resultado is Dictionary else {}


func _obtener_recuerdos(relaciones: Object, personaje_id: String) -> Array:
	if not _objeto_valido(relaciones) or not relaciones.has_method("obtener_recuerdos"):
		return []
	var resultado: Variant = relaciones.call("obtener_recuerdos", personaje_id)
	return resultado.duplicate(true) if resultado is Array else []


func _hito_pregunta_desbloqueado(
	relaciones: Object,
	personaje_id: String,
	tema: Dictionary
) -> bool:
	if not _objeto_valido(relaciones) or not relaciones.has_method("esta_hito_pregunta_desbloqueado"):
		return false
	return bool(relaciones.call("esta_hito_pregunta_desbloqueado", personaje_id, tema))


func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)
