extends RefCounted
class_name PlayerProgressionEvidenceService

## Proyección de hechos ya guardados. No otorga XP, desbloqueos ni modifica el save.
## Los nodos del futuro árbol deberán declarar qué evidencias concretas requieren.

static func construir_resumen(
	descubrimientos: Dictionary,
	estado_expedicion: Dictionary = {}
) -> Dictionary:
	var biomas := _identidades(descubrimientos.get("biomas", {}))
	var ecosistemas := _identidades(descubrimientos.get("ecosistemas", {}))
	var habitats := _identidades(descubrimientos.get("habitats", {}))
	var criaturas := _identidades(descubrimientos.get("criaturas", {}))
	var tiles := _identidades(descubrimientos.get("mapa_terreno_explorado", {}))
	var observaciones := _diccionario(descubrimientos.get("observaciones_criaturas", {}))
	var diario := _diccionario(descubrimientos.get("diario_campo", {}))
	var avistamientos: Array[String] = []
	for criatura_id in criaturas:
		avistamientos.append(criatura_id)
	var estudios: Array[String] = []
	for criatura_id in observaciones.keys():
		var observacion := _diccionario(observaciones[criatura_id])
		if bool(observacion.get("estudiada", false)):
			estudios.append(str(criatura_id))
	estudios.sort()

	var hitos := _identidades_hitos(estado_expedicion.get("hitos_registrados", []))
	var expedicion_activa := not str(estado_expedicion.get("id", "")).strip_edges().is_empty()
	var estado_expedicion_texto := str(estado_expedicion.get("estado_ciclo", "")).strip_edges()

	return {
		"exploracion": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("bioma", biomas) + _prefijar("ecosistema", ecosistemas) + _prefijar("habitat", habitats),
			"biomas_descubiertos": biomas.size(),
			"ecosistemas_descubiertos": ecosistemas.size(),
			"habitats_descubiertos": habitats.size(),
			"tiles_explorados": tiles.size()
		},
		"investigacion": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("avistamiento", avistamientos) + _prefijar("estudio", estudios),
			"criaturas_avistadas": avistamientos.size(),
			"criaturas_estudiadas": estudios.size(),
			"hallazgos_diario": diario.size()
		},
		"expediciones": {
			"estado_fuente": "parcial" if expedicion_activa else "sin_evidencia",
			"evidencias": _prefijar("hito_expedicion", hitos),
			"expedicion_id": str(estado_expedicion.get("id", "")),
			"estado_ciclo": estado_expedicion_texto,
			"hitos_registrados": hitos.size()
		},
		"oficios": {"estado_fuente": "sin_fuente_validada", "evidencias": []},
		"combate": {"estado_fuente": "sin_fuente_validada", "evidencias": []},
		"relaciones_comercio": {"estado_fuente": "sin_fuente_validada", "evidencias": []}
	}


static func _identidades(valor: Variant) -> Array[String]:
	var resultado: Array[String] = []
	if not valor is Dictionary:
		return resultado
	for clave_variant in (valor as Dictionary).keys():
		var clave := str(clave_variant).strip_edges()
		if clave.is_empty() or not bool((valor as Dictionary).get(clave_variant, true)):
			continue
		resultado.append(clave)
	resultado.sort()
	return resultado


static func _identidades_hitos(valor: Variant) -> Array[String]:
	var resultado: Array[String] = []
	if not valor is Array:
		return resultado
	for hito_variant in valor as Array:
		if not hito_variant is Dictionary:
			continue
		var hito := hito_variant as Dictionary
		var identidad := str(hito.get("id", hito.get("hito_id", ""))).strip_edges()
		if not identidad.is_empty() and not resultado.has(identidad):
			resultado.append(identidad)
	resultado.sort()
	return resultado


static func _prefijar(prefijo: String, identidades: Array[String]) -> Array[String]:
	var resultado: Array[String] = []
	for identidad in identidades:
		resultado.append(prefijo + ":" + identidad)
	return resultado


static func _diccionario(valor: Variant) -> Dictionary:
	return valor.duplicate(true) as Dictionary if valor is Dictionary else {}
