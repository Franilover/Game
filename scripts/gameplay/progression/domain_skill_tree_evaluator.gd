extends RefCounted
class_name DomainSkillTreeEvaluator

## Evalúa nodos entregados por el catálogo canónico.
## No crea nodos, no concede XP y no aplica efectos de gameplay.

static func evaluar(
	nodos: Array,
	evidencias: Dictionary,
	nodos_aprendidos: Dictionary = {}
) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	var ids_vistos: Dictionary = {}
	var evidencias_disponibles := _reunir_evidencias(evidencias)
	for nodo_variant in nodos:
		if not nodo_variant is Dictionary:
			continue
		var nodo := (nodo_variant as Dictionary).duplicate(true)
		var nodo_id := str(nodo.get("id", "")).strip_edges()
		if nodo_id.is_empty() or ids_vistos.has(nodo_id):
			continue
		ids_vistos[nodo_id] = true
		var visible := bool(nodo.get("visible", false))
		var aprendido := bool(nodos_aprendidos.get(nodo_id, false))
		var faltantes: Array[String] = []
		if visible and not aprendido:
			faltantes = _evaluar_requisitos(nodo, evidencias, evidencias_disponibles, nodos_aprendidos)
		var estado := "desconocido"
		if aprendido:
			estado = "aprendido"
		elif visible and faltantes.is_empty():
			estado = "disponible"
		elif visible:
			estado = "bloqueado"
		resultado.append({
			"id": nodo_id,
			"dominio_id": str(nodo.get("dominio_id", "")).strip_edges(),
			"estado": estado,
			"visible": visible or aprendido,
			"aprendido": aprendido,
			"faltantes": faltantes,
			"efecto_tipo": str(nodo.get("efecto_tipo", "")).strip_edges(),
			"efecto_referencia": str(nodo.get("efecto_referencia", "")).strip_edges(),
			"orden_visual": int(nodo.get("orden_visual", 0))
		})
	return resultado


static func _evaluar_requisitos(
	nodo: Dictionary,
	evidencias: Dictionary,
	evidencias_disponibles: Dictionary,
	nodos_aprendidos: Dictionary
) -> Array[String]:
	var faltantes: Array[String] = []
	var requisitos_variant: Variant = nodo.get("requisitos", {})
	var requisitos: Dictionary = requisitos_variant as Dictionary if requisitos_variant is Dictionary else {}
	var evidencias_variant: Variant = requisitos.get("evidencias", [])
	if evidencias_variant is Array:
		for evidencia_variant in evidencias_variant as Array:
			var evidencia := str(evidencia_variant).strip_edges()
			if not evidencia.is_empty() and not evidencias_disponibles.has(evidencia):
				faltantes.append("evidencia:" + evidencia)
	var contadores_variant: Variant = requisitos.get("contadores", [])
	if contadores_variant is Array:
		for contador_variant in contadores_variant as Array:
			if not contador_variant is Dictionary:
				continue
			var contador := contador_variant as Dictionary
			var dominio := str(contador.get("dominio", "")).strip_edges()
			var campo := str(contador.get("campo", "")).strip_edges()
			var minimo := int(contador.get("minimo", 0))
			if dominio.is_empty() or campo.is_empty() or minimo <= 0:
				faltantes.append("contador_invalido")
				continue
			var datos_dominio_variant: Variant = evidencias.get(dominio, {})
			var datos_dominio: Dictionary = datos_dominio_variant as Dictionary if datos_dominio_variant is Dictionary else {}
			var actual := int(datos_dominio.get(campo, 0))
			if actual < minimo:
				faltantes.append("contador:%s.%s>=%d (actual:%d)" % [dominio, campo, minimo, actual])
	var prerrequisitos_variant: Variant = nodo.get("prerrequisitos", [])
	if prerrequisitos_variant is Array:
		for prerrequisito_variant in prerrequisitos_variant as Array:
			var prerrequisito := str(prerrequisito_variant).strip_edges()
			if not prerrequisito.is_empty() and not bool(nodos_aprendidos.get(prerrequisito, false)):
				faltantes.append("prerrequisito:" + prerrequisito)
	return faltantes


static func _reunir_evidencias(evidencias: Dictionary) -> Dictionary:
	var resultado: Dictionary = {}
	for dominio_variant in evidencias.keys():
		var datos_variant: Variant = evidencias.get(dominio_variant, {})
		if not datos_variant is Dictionary:
			continue
		var datos := datos_variant as Dictionary
		var lista_variant: Variant = datos.get("evidencias", [])
		if not lista_variant is Array:
			continue
		for evidencia_variant in lista_variant as Array:
			var evidencia := str(evidencia_variant).strip_edges()
			if not evidencia.is_empty():
				resultado[evidencia] = true
	return resultado
