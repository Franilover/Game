extends RefCounted
class_name PlayerProgressionEvidenceService

## Proyección de hechos ya guardados. No otorga XP, desbloqueos ni modifica el save.
## Los nodos del futuro árbol deberán declarar qué evidencias concretas requieren.

static func registrar_fabricacion(
	flags: Dictionary,
	receta: Dictionary,
	resultado: Dictionary
) -> Dictionary:
	var item_id := str(resultado.get("item_id", resultado.get("id", ""))).strip_edges()
	if item_id.is_empty():
		return {"ok": false, "motivo": "producto_sin_identidad"}
	var raiz := _diccionario(flags.get("progresion_evidencias_v1", {}))
	var oficios := _diccionario(raiz.get("oficios", {}))
	var recetas := _diccionario(oficios.get("recetas", {}))
	var productos := _diccionario(oficios.get("productos", {}))
	var categorias := _diccionario(oficios.get("categorias", {}))
	var receta_id := str(receta.get("id", "")).strip_edges()
	var categoria := _obtener_categoria(resultado, receta)
	var nueva_receta := not receta_id.is_empty() and not recetas.has(receta_id)
	var nuevo_producto := not productos.has(item_id)
	if not receta_id.is_empty():
		recetas[receta_id] = true
	productos[item_id] = true
	if not categoria.is_empty():
		categorias[categoria] = true
	oficios["recetas"] = recetas
	oficios["productos"] = productos
	oficios["categorias"] = categorias
	oficios["fabricaciones_exitosas"] = int(oficios.get("fabricaciones_exitosas", 0)) + 1
	oficios["ultima_receta_id"] = receta_id
	oficios["ultimo_producto_id"] = item_id
	raiz["oficios"] = oficios
	flags["progresion_evidencias_v1"] = raiz
	return {
		"ok": true,
		"fabricaciones_exitosas": int(oficios["fabricaciones_exitosas"]),
		"nueva_receta": nueva_receta,
		"nuevo_producto": nuevo_producto
	}


static func registrar_impacto_combate(
	flags: Dictionary,
	arma: Dictionary,
	danio_efectivo: int
) -> Dictionary:
	if danio_efectivo <= 0:
		return {"ok": false, "motivo": "sin_danio_efectivo"}
	var raiz := _diccionario(flags.get("progresion_evidencias_v1", {}))
	var combate := _diccionario(raiz.get("combate", {}))
	var armas := _diccionario(combate.get("armas", {}))
	var arma_id := str(arma.get("item_id", arma.get("id", ""))).strip_edges()
	if arma_id.is_empty():
		arma_id = "desarmado" if arma.is_empty() else str(arma.get("nombre", "arma")).strip_edges().to_lower().replace(" ", "_")
	var nueva_arma := not armas.has(arma_id)
	armas[arma_id] = true
	combate["armas"] = armas
	combate["impactos_efectivos"] = int(combate.get("impactos_efectivos", 0)) + 1
	combate["danio_efectivo_total"] = int(combate.get("danio_efectivo_total", 0)) + danio_efectivo
	combate["ultima_arma_id"] = arma_id
	raiz["combate"] = combate
	flags["progresion_evidencias_v1"] = raiz
	return {
		"ok": true,
		"impactos_efectivos": int(combate["impactos_efectivos"]),
		"danio_efectivo_total": int(combate["danio_efectivo_total"]),
		"nueva_arma": nueva_arma
	}


static func construir_resumen(
	descubrimientos: Dictionary,
	estado_expedicion: Dictionary = {},
	evidencias_guardadas: Dictionary = {}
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
	var oficios := _diccionario(evidencias_guardadas.get("oficios", {}))
	var combate := _diccionario(evidencias_guardadas.get("combate", {}))
	var recetas_practicadas := _identidades(oficios.get("recetas", {}))
	var productos_fabricados := _identidades(oficios.get("productos", {}))
	var categorias_oficio := _identidades(oficios.get("categorias", {}))
	var armas_usadas := _identidades(combate.get("armas", {}))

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
		"oficios": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("receta", recetas_practicadas) + _prefijar("producto", productos_fabricados) + _prefijar("categoria_oficio", categorias_oficio),
			"fabricaciones_exitosas": int(oficios.get("fabricaciones_exitosas", 0)),
			"recetas_practicadas": recetas_practicadas.size(),
			"productos_fabricados": productos_fabricados.size(),
			"categorias_practicadas": categorias_oficio.size()
		},
		"artes_tecnicas": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("receta", recetas_practicadas) + _prefijar("producto", productos_fabricados) + _prefijar("categoria_oficio", categorias_oficio),
			"fabricaciones_exitosas": int(oficios.get("fabricaciones_exitosas", 0)),
			"recetas_practicadas": recetas_practicadas.size(),
			"productos_fabricados": productos_fabricados.size(),
			"categorias_practicadas": categorias_oficio.size()
		},
		"combate": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("arma", armas_usadas),
			"impactos_efectivos": int(combate.get("impactos_efectivos", 0)),
			"danio_efectivo_total": int(combate.get("danio_efectivo_total", 0)),
			"armas_usadas": armas_usadas.size()
		},
		"combate_defensa": {
			"estado_fuente": "validada",
			"evidencias": _prefijar("arma", armas_usadas),
			"impactos_efectivos": int(combate.get("impactos_efectivos", 0)),
			"danio_efectivo_total": int(combate.get("danio_efectivo_total", 0)),
			"armas_usadas": armas_usadas.size()
		},
		"relaciones_comercio": {"estado_fuente": "sin_fuente_validada", "evidencias": []},
		"influencia": {
			"estado_fuente": "sin_fuente_validada",
			"evidencias": [],
			"conversaciones_significativas": 0,
			"negociaciones_completadas": 0
		}
	}


static func _obtener_categoria(resultado: Dictionary, receta: Dictionary) -> String:
	var categoria_variant: Variant = resultado.get("categoria", receta.get("categoria", ""))
	if categoria_variant is Dictionary:
		return str((categoria_variant as Dictionary).get("clave", (categoria_variant as Dictionary).get("nombre", ""))).strip_edges().to_lower()
	return str(categoria_variant).strip_edges().to_lower().replace(" ", "_")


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
