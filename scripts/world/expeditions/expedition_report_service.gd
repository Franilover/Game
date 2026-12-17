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


static func _copiar_array(valor: Variant) -> Array:
	return valor.duplicate(true) as Array if valor is Array else []


static func _copiar_dictionary(valor: Variant) -> Dictionary:
	return valor.duplicate(true) as Dictionary if valor is Dictionary else {}
