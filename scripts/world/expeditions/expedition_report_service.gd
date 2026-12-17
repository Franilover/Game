extends RefCounted
class_name ExpeditionReportService

## Construye una fotografía legible y versionada del estado de una expedición.
## No modifica misiones, inventario ni datos propios de cada destino.

const VERSION := 1
const MISSION_OBJECTIVE_PREFIX := "mision:"


static func extraer_id_mision(objetivo_id: String) -> String:
	var identidad := objetivo_id.strip_edges()
	if not identidad.begins_with(MISSION_OBJECTIVE_PREFIX):
		return ""
	return identidad.trim_prefix(MISSION_OBJECTIVE_PREFIX).strip_edges()


static func crear_informe(resumen: Dictionary, estado_mision: Dictionary = {}) -> Dictionary:
	if resumen.is_empty():
		return {}
	var objetivo_id := str(resumen.get("objetivo_id", "")).strip_edges()
	var mision_id := extraer_id_mision(objetivo_id)
	var mision := _crear_fotografia_mision(mision_id, estado_mision) if not mision_id.is_empty() else {}
	return {
		"version": VERSION,
		"expedicion_id": str(resumen.get("id", "")),
		"destino_id": str(resumen.get("destino_id", "")),
		"tipo_zona": str(resumen.get("tipo_zona", "")),
		"estado_ciclo": str(resumen.get("estado_ciclo", "")),
		"resultado": str(resumen.get("estado_ciclo", "")),
		"fecha_inicio_unix": int(resumen.get("fecha_inicio_unix", 0)),
		"fecha_cierre_unix": 0,
		"cantidad_reanudaciones": maxi(0, int(resumen.get("cantidad_reanudaciones", 0))),
		"objetivo_id": objetivo_id,
		"mision_id": mision_id,
		"mision": mision,
		"carga_preparada": _copiar_array(resumen.get("carga_preparada", [])),
		"hitos": _copiar_array(resumen.get("hitos", [])),
		"hallazgos": _copiar_array(resumen.get("hallazgos", [])),
		"ruta": _copiar_dictionary(resumen.get("ruta", {})),
		"coleccionables": _copiar_dictionary(resumen.get("coleccionables", {})),
		"datos_ruta": _copiar_dictionary(resumen.get("datos_ruta", {}))
	}


static func _crear_fotografia_mision(mision_id: String, estado_mision: Dictionary) -> Dictionary:
	var objetivos: Array[Dictionary] = []
	var objetivos_variant: Variant = estado_mision.get("objetivos", [])
	if objetivos_variant is Array:
		for objetivo_variant in objetivos_variant as Array:
			if not objetivo_variant is Dictionary:
				continue
			var objetivo := objetivo_variant as Dictionary
			var requerido := maxi(1, int(objetivo.get("cantidad_requerida", 1)))
			var progreso := clampi(int(objetivo.get("progreso", 0)), 0, requerido)
			objetivos.append({
				"id": str(objetivo.get("id", "")),
				"descripcion": str(objetivo.get("descripcion", objetivo.get("id", "Objetivo"))),
				"progreso": progreso,
				"cantidad_requerida": requerido,
				"completado": bool(objetivo.get("completado", progreso >= requerido))
			})
	return {
		"id": mision_id,
		"nombre": str(estado_mision.get("nombre", mision_id)),
		"estado": str(estado_mision.get("estado", "no_disponible")),
		"objetivos": objetivos
	}


## Devuelve una fotografía por sesión con informe guardado.
## El diario global conserva la primera evidencia; estos informes conservan
## lo que cada salida encontró durante su propio recorrido.
static func obtener_informes(flags: Dictionary) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	var claves_agregadas: Dictionary = {}
	var sesiones_variant: Variant = flags.get("expediciones_sesiones_v1", {})
	if sesiones_variant is Dictionary:
		for sesion_variant in (sesiones_variant as Dictionary).values():
			_agregar_informe_de_sesion(sesion_variant, resultado, claves_agregadas)
	# Compatibilidad con partidas que todavía conservan sólo el espejo legado.
	for clave_legada in [
		"expedicion_estado",
		"expedicion_saltus_estado",
		"expedicion_abismo_estado",
		"expedicion_mar_estado"
	]:
		_agregar_informe_de_sesion(flags.get(clave_legada, {}), resultado, claves_agregadas)
	resultado.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _fecha_orden_informe(a) > _fecha_orden_informe(b)
	)
	return resultado


static func _agregar_informe_de_sesion(
	sesion_variant: Variant,
	resultado: Array[Dictionary],
	claves_agregadas: Dictionary
) -> void:
	if not sesion_variant is Dictionary:
		return
	var sesion := sesion_variant as Dictionary
	var resumen_variant: Variant = sesion.get("resumen_final", {})
	if not resumen_variant is Dictionary:
		return
	var informe_variant: Variant = (resumen_variant as Dictionary).get("informe", {})
	if not informe_variant is Dictionary:
		return
	var informe := informe_variant as Dictionary
	if informe.is_empty():
		return
	var destino := str(informe.get("destino_id", sesion.get("destino_id", ""))).strip_edges().to_lower()
	var expedicion_id := str(informe.get("expedicion_id", sesion.get("id", ""))).strip_edges()
	if destino.is_empty() or expedicion_id.is_empty():
		return
	var clave := destino + ":" + expedicion_id
	if claves_agregadas.has(clave):
		return
	claves_agregadas[clave] = true
	resultado.append(informe.duplicate(true))


static func _fecha_orden_informe(informe: Dictionary) -> int:
	var cierre := int(informe.get("fecha_cierre_unix", 0))
	return cierre if cierre > 0 else int(informe.get("fecha_inicio_unix", 0))


static func formatear_resumen_biblioteca(informe: Dictionary) -> String:
	if informe.is_empty():
		return ""
	var lineas: Array[String] = []
	var estado := str(informe.get("estado_ciclo", informe.get("resultado", "")))
	var estado_texto := "Completada" if estado == "completada" else "En pausa" if estado == "pausada" else "En curso"
	lineas.append("Resultado: " + estado_texto)
	var mision_variant: Variant = informe.get("mision", {})
	if mision_variant is Dictionary and not (mision_variant as Dictionary).is_empty():
		var mision := mision_variant as Dictionary
		lineas.append("Misión: " + str(mision.get("nombre", mision.get("id", "Misión"))))
		var objetivos_variant: Variant = mision.get("objetivos", [])
		var objetivos: Array = objetivos_variant as Array if objetivos_variant is Array else []
		if not objetivos.is_empty():
			var completados := 0
			for objetivo_variant in objetivos:
				if objetivo_variant is Dictionary and bool((objetivo_variant as Dictionary).get("completado", false)):
					completados += 1
			lineas.append("Objetivos: %d/%d" % [completados, objetivos.size()])
	var hallazgos_variant: Variant = informe.get("hallazgos", [])
	var hitos_variant: Variant = informe.get("hitos", [])
	var hallazgos: Array = hallazgos_variant as Array if hallazgos_variant is Array else []
	var hitos: Array = hitos_variant as Array if hitos_variant is Array else []
	lineas.append("Hallazgos: %d · Hitos: %d" % [hallazgos.size(), hitos.size()])
	lineas.append("Reanudaciones: %d" % maxi(0, int(informe.get("cantidad_reanudaciones", 0))))
	var fecha_unix := _fecha_orden_informe(informe)
	if fecha_unix > 0:
		var fecha := Time.get_datetime_dict_from_unix_time(fecha_unix)
		lineas.append("Fecha: %02d/%02d/%04d" % [
			int(fecha.get("day", 0)),
			int(fecha.get("month", 0)),
			int(fecha.get("year", 0))
		])
	return "\n".join(lineas)


static func _copiar_array(valor: Variant) -> Array:
	return valor.duplicate(true) as Array if valor is Array else []


static func _copiar_dictionary(valor: Variant) -> Dictionary:
	return valor.duplicate(true) as Dictionary if valor is Dictionary else {}
