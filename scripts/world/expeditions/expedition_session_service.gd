extends RefCounted
class_name ExpeditionSessionService

## Registro común del ciclo de vida de expediciones.
## La ruta y sus reglas permanecen bajo la autoridad de cada destino.

const VERSION := 1
const SESSIONS_FLAG := "expediciones_sesiones_v1"
const CURRENT_FLAG := "expedicion_sesion_actual_v1"
const LEGACY_FLAGS := {
	"bosque": "expedicion_estado",
	"saltus": "expedicion_saltus_estado",
	"abismo": "expedicion_abismo_estado",
	"mar": "expedicion_mar_estado"
}
const ZONE_TYPES := {
	"bosque": "expedicion:bosque",
	"saltus": "expedicion:saltus",
	"abismo": "expedicion:abismo",
	"mar": "expedicion:mar"
}


static func clave(destino_id: String, expedicion_id: String) -> String:
	return destino_id.strip_edges().to_lower() + ":" + expedicion_id.strip_edges()


static func obtener_sesion(flags: Dictionary, destino_id: String = "", expedicion_id: String = "") -> Dictionary:
	var destino := destino_id.strip_edges().to_lower()
	var identificador := expedicion_id.strip_edges()
	var sesiones := _dict(flags.get(SESSIONS_FLAG, {}))
	if not destino.is_empty():
		if not identificador.is_empty():
			var clave_sesion := clave(destino, identificador)
			var guardada_variant: Variant = sesiones.get(clave_sesion, {})
			if guardada_variant is Dictionary:
				return _fusionar_datos_ruta(
					_normalizar(guardada_variant as Dictionary, destino, identificador),
					_dict(flags.get(str(LEGACY_FLAGS.get(destino, "")), {}))
				)
		var mejor: Dictionary = {}
		var fecha_mejor := -1
		for valor in sesiones.values():
			if not valor is Dictionary:
				continue
			var candidata := _normalizar(valor as Dictionary)
			if str(candidata.get("destino_id", "")) != destino:
				continue
			var fecha := int(candidata.get("ultima_actualizacion_unix", 0))
			if fecha >= fecha_mejor:
				mejor = candidata
				fecha_mejor = fecha
		if not mejor.is_empty():
			return _fusionar_datos_ruta(mejor, _dict(flags.get(str(LEGACY_FLAGS.get(destino, "")), {})))
		var legado := _dict(flags.get(str(LEGACY_FLAGS.get(destino, "")), {}))
		return _normalizar(legado, destino, identificador) if not legado.is_empty() else {}

	var clave_actual := str(flags.get(CURRENT_FLAG, "")).strip_edges()
	var actual_variant: Variant = sesiones.get(clave_actual, {}) if not clave_actual.is_empty() else {}
	if actual_variant is Dictionary and not (actual_variant as Dictionary).is_empty():
		var actual := _normalizar(actual_variant as Dictionary)
		var destino_actual := str(actual.get("destino_id", ""))
		return _fusionar_datos_ruta(actual, _dict(flags.get(str(LEGACY_FLAGS.get(destino_actual, "")), {})))
	for candidato in ["bosque", "saltus", "abismo", "mar"]:
		var legado_activo := _dict(flags.get(str(LEGACY_FLAGS[candidato]), {}))
		if bool(legado_activo.get("activa", false)):
			return _normalizar(legado_activo, candidato)
	for valor in sesiones.values():
		if valor is Dictionary and bool((valor as Dictionary).get("activa", false)):
			return _normalizar(valor as Dictionary)
	return {}


## Importa guardados antiguos al índice común, manteniendo intactas sus claves.
static func sincronizar_desde_legado(flags: Dictionary, destino_id: String, expedicion_id: String = "") -> Dictionary:
	var destino := destino_id.strip_edges().to_lower()
	if not LEGACY_FLAGS.has(destino):
		return {}
	var legado := _dict(flags.get(str(LEGACY_FLAGS[destino]), {}))
	if legado.is_empty():
		return obtener_sesion(flags, destino, expedicion_id)
	var sesiones := _dict(flags.get(SESSIONS_FLAG, {}))
	var identificador := str(legado.get("id", expedicion_id)).strip_edges()
	if identificador.is_empty():
		identificador = destino
	var clave_sesion := clave(destino, identificador)
	var previo_variant: Variant = sesiones.get(clave_sesion, {})
	var previo: Dictionary = _normalizar(previo_variant as Dictionary, destino, identificador) if previo_variant is Dictionary else {}
	var sesion := _normalizar(legado, destino, identificador)
	for campo in ["objetivo_id", "carga_preparada", "hitos_registrados", "fecha_inicio_unix", "cantidad_reanudaciones", "resumen_final"]:
		if not legado.has(campo) and previo.has(campo):
			var valor: Variant = previo[campo]
			sesion[campo] = valor.duplicate(true) if valor is Dictionary or valor is Array else valor
	guardar_sesion(flags, sesion)
	return sesion

static func guardar_sesion(flags: Dictionary, sesion: Dictionary) -> bool:
	var destino := str(sesion.get("destino_id", "")).strip_edges().to_lower()
	var identificador := str(sesion.get("id", "")).strip_edges()
	if destino.is_empty() or identificador.is_empty() or not LEGACY_FLAGS.has(destino):
		return false
	var copia := _normalizar(sesion, destino, identificador)
	copia["ultima_actualizacion_unix"] = int(Time.get_unix_time_from_system())
	var clave_sesion := clave(destino, identificador)
	var sesiones := _dict(flags.get(SESSIONS_FLAG, {}))
	sesiones[clave_sesion] = copia
	flags[SESSIONS_FLAG] = sesiones
	flags[CURRENT_FLAG] = clave_sesion

	# Espejo de transición: los sistemas de ruta siguen leyendo sus claves actuales.
	var clave_legada: String = LEGACY_FLAGS[destino]
	var legado := _dict(flags.get(clave_legada, {}))
	for campo in copia.keys():
		var valor: Variant = copia[campo]
		legado[campo] = valor.duplicate(true) if valor is Dictionary or valor is Array else valor
	flags[clave_legada] = legado
	return true


static func marcar_salida(
	flags: Dictionary,
	sesion: Dictionary,
	completada: bool,
	resumen: Dictionary = {},
	ahora_unix: int = -1
) -> Dictionary:
	if sesion.is_empty():
		return {}
	var ahora := ahora_unix if ahora_unix > 0 else int(Time.get_unix_time_from_system())
	var ciclo := "completada" if completada else "pausada"
	var copia := sesion.duplicate(true)
	copia["activa"] = false
	copia["retorno_pendiente"] = true
	copia["estado_ciclo"] = ciclo
	copia["ultima_actualizacion_unix"] = ahora
	if not resumen.is_empty():
		var resumen_copia := resumen.duplicate(true)
		var informe_variant: Variant = resumen_copia.get("informe", {})
		if informe_variant is Dictionary and not (informe_variant as Dictionary).is_empty():
			var informe := (informe_variant as Dictionary).duplicate(true)
			informe["estado_ciclo"] = ciclo
			informe["fecha_cierre_unix"] = ahora
			informe["resultado"] = ciclo
			resumen_copia["informe"] = informe
		copia["resumen_final"] = resumen_copia
	guardar_sesion(flags, copia)
	return copia


static func registrar_hito(
	flags: Dictionary,
	destino_id: String,
	expedicion_id: String,
	hito_id: String,
	detalle: Dictionary = {},
	guardar: bool = true
) -> bool:
	var identidad := hito_id.strip_edges()
	if identidad.is_empty():
		return false
	var sesion := obtener_sesion(flags, destino_id, expedicion_id)
	if sesion.is_empty() or not bool(sesion.get("activa", false)):
		return false
	var hitos_variant: Variant = sesion.get("hitos_registrados", [])
	var hitos: Array = hitos_variant.duplicate(true) if hitos_variant is Array else []
	for hito in hitos:
		if hito is Dictionary and str((hito as Dictionary).get("id", "")) == identidad:
			return false
	hitos.append({
		"id": identidad,
		"detalle": detalle.duplicate(true),
		"registrado_en": Time.get_datetime_string_from_system(true)
	})
	sesion["hitos_registrados"] = hitos
	# El espejo en memoria se actualiza incluso cuando el llamador agrupa el guardado.
	return guardar_sesion(flags, sesion)

static func consumir_retorno(flags: Dictionary, destino_id: String = "") -> Dictionary:
	var sesion := obtener_sesion(flags, destino_id)
	if sesion.is_empty() or not bool(sesion.get("retorno_pendiente", false)):
		return {}
	var origen_variant: Variant = sesion.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		return {}
	var origen := origen_variant as Dictionary
	var posicion := Vector2(float(origen.get("x", 0.0)), float(origen.get("y", 0.0)))
	sesion["retorno_pendiente"] = false
	guardar_sesion(flags, sesion)
	return {
		"valido": true,
		"posicion": posicion,
		"destino_id": str(sesion.get("destino_id", "")),
		"expedicion_id": str(sesion.get("id", ""))
	}


static func _guardar_memoria(flags: Dictionary, sesion: Dictionary) -> bool:
	var destino := str(sesion.get("destino_id", "")).strip_edges().to_lower()
	var identificador := str(sesion.get("id", "")).strip_edges()
	if destino.is_empty() or identificador.is_empty() or not LEGACY_FLAGS.has(destino):
		return false
	var sesiones := _dict(flags.get(SESSIONS_FLAG, {}))
	sesiones[clave(destino, identificador)] = sesion.duplicate(true)
	flags[SESSIONS_FLAG] = sesiones
	flags[CURRENT_FLAG] = clave(destino, identificador)
	return true


static func _normalizar(estado: Dictionary, destino_default: String = "", id_default: String = "") -> Dictionary:
	if estado.is_empty():
		return {}
	var copia := estado.duplicate(true)
	var destino := str(copia.get("destino_id", destino_default)).strip_edges().to_lower()
	if destino.is_empty():
		destino = destino_default
	var identificador := str(copia.get("id", id_default)).strip_edges()
	if identificador.is_empty():
		identificador = destino
	var resultado_variant: Variant = copia.get("resultado", {})
	var resultado: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var ciclo := str(copia.get("estado_ciclo", "")).strip_edges().to_lower()
	if ciclo.is_empty():
		ciclo = "completada" if bool(resultado.get("completada", false)) else ("en_curso" if bool(copia.get("activa", false)) else "pausada")
	copia["version"] = VERSION
	copia["destino_id"] = destino
	copia["id"] = identificador
	copia["tipo_zona"] = str(copia.get("tipo_zona", ZONE_TYPES.get(destino, "")))
	copia["estado_ciclo"] = ciclo
	copia["activa"] = bool(copia.get("activa", ciclo == "en_curso"))
	copia["retorno_pendiente"] = bool(copia.get("retorno_pendiente", false))
	copia["fecha_inicio_unix"] = int(copia.get("fecha_inicio_unix", 0))
	copia["ultima_actualizacion_unix"] = int(copia.get("ultima_actualizacion_unix", 0))
	copia["cantidad_reanudaciones"] = maxi(0, int(copia.get("cantidad_reanudaciones", 0)))
	if not copia.get("hitos_registrados", []) is Array:
		copia["hitos_registrados"] = []
	if not copia.get("carga_preparada", []) is Array:
		copia["carga_preparada"] = []
	if not copia.get("resumen_final", {}) is Dictionary:
		copia["resumen_final"] = {}
	return copia


static func _fusionar_datos_ruta(sesion: Dictionary, legado: Dictionary) -> Dictionary:
	if legado.is_empty():
		return sesion
	var copia := sesion.duplicate(true)
	for campo in [
		"semilla", "ruta", "sala_actual", "salas_visitadas", "fragmentos",
		"mejoras", "resultado", "posicion_jugador", "checkpoint_posicion",
		"impulso_aereo", "coleccionables"
	]:
		if legado.has(campo):
			var valor: Variant = legado[campo]
			copia[campo] = valor.duplicate(true) if valor is Dictionary or valor is Array else valor
	return copia


static func _dict(valor: Variant) -> Dictionary:
	return valor.duplicate(true) as Dictionary if valor is Dictionary else {}
