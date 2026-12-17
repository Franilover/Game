extends RefCounted
class_name DialogueLineNormalizer

## Normaliza formatos antiguos y actuales de líneas de diálogo.
## La evaluación contextual se inyecta para mantener este transformador reutilizable.
static func normalizar(datos: Dictionary, evaluador_condiciones: Callable) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []

	var lineas_variant: Variant = datos.get(
		"lineas",
		datos.get("lines", [])
	)

	if not lineas_variant is Array:
		var texto := str(
			datos.get(
				"texto",
				datos.get("text", "")
			)
		).strip_edges()

		if not texto.is_empty():
			resultado.append({
				"texto": texto,
				"hablante": str(
					datos.get(
						"hablante",
						datos.get("speaker", "")
					)
				)
			})

		return resultado

	for linea_variant in lineas_variant as Array:
		if linea_variant is String:
			var texto_linea := str(linea_variant).strip_edges()
			if not texto_linea.is_empty():
				resultado.append({
					"texto": texto_linea,
					"hablante": ""
				})
			continue

		if not linea_variant is Dictionary:
			continue

		var linea := (linea_variant as Dictionary).duplicate(true)
		var texto := str(
			linea.get(
				"texto",
				linea.get("text", "")
			)
		).strip_edges()

		if texto.is_empty():
			continue

		var condiciones_linea_variant: Variant = linea.get("_condiciones", [])
		if (
			condiciones_linea_variant is Array
			and not (condiciones_linea_variant as Array).is_empty()
			and not evaluador_condiciones.call(
				condiciones_linea_variant as Array,
				str(linea.get("_operador_logico", "AND"))
			)
		):
			continue

		# Conservar metadatos narrativos (variantes de personalidad/relación,
		# condiciones y presentación) para que el motor pueda resolverlos al mostrar.
		linea["texto"] = texto
		linea["hablante"] = str(
			linea.get(
				"hablante",
				linea.get("speaker", "")
			)
		).strip_edges()
		resultado.append(linea)

	return resultado


