extends RefCounted
class_name DialogueExpeditionMemoryService

## Convierte informes guardados en relatos que el jugador puede compartir
## durante una conversación. Cada NPC aprende sólo cuando recibe el relato.

const REPORT_SERVICE = preload("res://scripts/world/expeditions/expedition_report_service.gd")
const MAX_INFORMES_POR_CONVERSACION := 2


func construir_opciones(flags: Dictionary, personaje_id: String, relaciones: Object) -> Array[Dictionary]:
	var opciones: Array[Dictionary] = []
	var id := personaje_id.strip_edges()
	if id.is_empty() or not _objeto_valido(relaciones):
		return opciones
	if not relaciones.has_method("obtener_conocimiento_npc"):
		return opciones

	for informe in REPORT_SERVICE.obtener_informes(flags):
		if not _informe_compartible(informe):
			continue
		var clave := _crear_clave_informe(informe)
		var firma := _crear_firma_informe(informe)
		if clave.is_empty() or firma.is_empty():
			continue
		var existente_variant: Variant = relaciones.call("obtener_conocimiento_npc", id, clave)
		var existente: Dictionary = existente_variant if existente_variant is Dictionary else {}
		if str(existente.get("firma_informe", "")) == firma:
			continue

		var destino := _nombre_destino(str(informe.get("destino_id", "")))
		var detalle := formatear_detalle(informe)
		if destino.is_empty() or detalle.is_empty():
			continue
		opciones.append({
			"clave": "compartir_" + clave.replace(":", "_"),
			"texto": "Contarle sobre " + destino,
			"jugador": "Quiero contarte cómo me fue en una expedición a " + destino + ".",
			"respuesta": "Gracias por contármelo. Tendré presente lo que encontraste y cómo terminó la salida.",
			"evento": "compartir_conocimiento",
			"importancia": 4.0,
			"_informe_expedicion": informe.duplicate(true)
		})
		if opciones.size() >= MAX_INFORMES_POR_CONVERSACION:
			break
	return opciones


## Guarda el informe como testimonio del jugador y registra el efecto social
## sólo en el NPC con quien se está hablando.
func registrar_informe_compartido(
	relaciones: Object,
	personaje_id: String,
	informe: Dictionary,
	frase_jugador: String = ""
) -> bool:
	var id := personaje_id.strip_edges()
	if id.is_empty() or not _objeto_valido(relaciones) or not _informe_compartible(informe):
		return false
	if not relaciones.has_method("obtener_conocimiento_npc") or not relaciones.has_method("registrar_conocimiento_npc"):
		return false
	if not relaciones.has_method("registrar_evento_social"):
		return false

	var clave := _crear_clave_informe(informe)
	var firma := _crear_firma_informe(informe)
	var detalle := formatear_detalle(informe)
	if clave.is_empty() or firma.is_empty() or detalle.is_empty():
		return false

	var existente_variant: Variant = relaciones.call("obtener_conocimiento_npc", id, clave)
	var existente: Dictionary = existente_variant if existente_variant is Dictionary else {}
	if str(existente.get("firma_informe", "")) == firma:
		return false

	var destino_id := str(informe.get("destino_id", "")).strip_edges()
	var destino := _nombre_destino(destino_id)
	var conocimiento := {
		"clave": clave,
		"tema": "expediciones",
		"titulo": "Expedición a " + destino,
		"detalle": detalle,
		"tipo": "noticia",
		"verificacion": "testimonio_no_verificado",
		"fuente": "jugador",
		"compartible": true,
		"privacidad": "publica",
		"firma_informe": firma,
		"expedicion_id": str(informe.get("expedicion_id", "")),
		"destino_id": destino_id,
		"mision_id": str(informe.get("mision_id", "")),
		"momento_informe": int(informe.get("fecha_cierre_unix", 0))
	}
	if not bool(relaciones.call("registrar_conocimiento_npc", id, conocimiento)):
		return false

	# Una sesión reanudada puede producir un informe actualizado con el mismo ID.
	# La nueva versión suma un testimonio distinto sin borrar las fuentes previas.
	if not existente.is_empty() and relaciones.has_method("registrar_evidencia_conocimiento_npc"):
		relaciones.call("registrar_evidencia_conocimiento_npc", id, clave, {
			"fuente_id": "jugador:%s:%s" % [clave, firma],
			"tipo": "testimonio",
			"direccion": "apoya",
			"detalle": "El jugador compartió una versión actualizada del informe."
		})

	var contexto := {
		"informe_expedicion": true,
		"asunto": detalle,
		"expedicion_id": str(informe.get("expedicion_id", "")),
		"destino_id": destino_id,
		"respuesta_jugador": frase_jugador.strip_edges(),
		"firma_informe": firma
	}
	var evento_id := clave + ":" + firma
	var resultado_evento: Variant = relaciones.call(
		"registrar_evento_social",
		id,
		"compartir_conocimiento",
		evento_id,
		contexto
	)
	return resultado_evento is Dictionary and not (resultado_evento as Dictionary).is_empty()


func formatear_detalle(informe: Dictionary) -> String:
	if informe.is_empty():
		return ""
	var destino := _nombre_destino(str(informe.get("destino_id", "")))
	if destino.is_empty():
		return ""
	var estado := str(informe.get("estado_ciclo", informe.get("resultado", ""))).strip_edges().to_lower()
	var resultado := "completada" if estado == "completada" else "en pausa" if estado == "pausada" else "registrada"
	var partes: Array[String] = ["Expedición a %s: salida %s." % [destino, resultado]]

	var mision_variant: Variant = informe.get("mision", {})
	if mision_variant is Dictionary and not (mision_variant as Dictionary).is_empty():
		var mision := mision_variant as Dictionary
		var nombre_mision := str(mision.get("nombre", mision.get("id", ""))).strip_edges()
		if not nombre_mision.is_empty():
			var objetivos_variant: Variant = mision.get("objetivos", [])
			var objetivos: Array = objetivos_variant if objetivos_variant is Array else []
			var completados := 0
			for objetivo_variant in objetivos:
				if objetivo_variant is Dictionary and bool((objetivo_variant as Dictionary).get("completado", false)):
					completados += 1
			var progreso := " (%d/%d objetivos)" % [completados, objetivos.size()] if not objetivos.is_empty() else ""
			partes.append("Estaba vinculada al encargo «%s»%s." % [nombre_mision, progreso])

	var hallazgos := _describir_registros(informe.get("hallazgos", []), 3)
	if not hallazgos.is_empty():
		partes.append("Hallazgos: " + ", ".join(hallazgos) + ".")
	var hitos := _describir_registros(informe.get("hitos", []), 2)
	if not hitos.is_empty():
		partes.append("Hitos: " + ", ".join(hitos) + ".")
	return " ".join(partes)


func _informe_compartible(informe: Dictionary) -> bool:
	if informe.is_empty():
		return false
	if str(informe.get("destino_id", "")).strip_edges().is_empty():
		return false
	if str(informe.get("expedicion_id", "")).strip_edges().is_empty():
		return false
	if int(informe.get("fecha_cierre_unix", 0)) <= 0:
		return false
	return str(informe.get("estado_ciclo", informe.get("resultado", ""))) in ["completada", "pausada"]


func _crear_clave_informe(informe: Dictionary) -> String:
	var destino := str(informe.get("destino_id", "")).strip_edges().to_lower()
	var id := str(informe.get("expedicion_id", "")).strip_edges()
	if destino.is_empty() or id.is_empty():
		return ""
	return "informe_expedicion:%s:%s" % [destino, id]


func _crear_firma_informe(informe: Dictionary) -> String:
	var fotografia := {
		"estado_ciclo": str(informe.get("estado_ciclo", "")),
		"fecha_cierre_unix": int(informe.get("fecha_cierre_unix", 0)),
		"mision": informe.get("mision", {}),
		"hallazgos": informe.get("hallazgos", []),
		"hitos": informe.get("hitos", [])
	}
	return str(hash(JSON.stringify(fotografia)))


func _nombre_destino(destino_id: String) -> String:
	var destino := destino_id.strip_edges().replace("_", " ")
	if destino.is_empty():
		return ""
	return destino.capitalize()


func _describir_registros(valor: Variant, limite: int) -> Array[String]:
	var resultado: Array[String] = []
	if not valor is Array:
		return resultado
	for registro_variant in valor as Array:
		var nombre := ""
		var tipo := ""
		if registro_variant is Dictionary:
			var registro := registro_variant as Dictionary
			nombre = str(registro.get("nombre_visible", registro.get("nombre", registro.get("titulo", registro.get("descripcion", ""))))).strip_edges()
			tipo = str(registro.get("tipo", "")).strip_edges().replace("_", " ")
			if nombre.is_empty():
				nombre = str(registro.get("id", "")).strip_edges().replace("_", " ")
		else:
			nombre = str(registro_variant).strip_edges().replace("_", " ")
		if nombre.is_empty():
			continue
		if not tipo.is_empty() and not nombre.to_lower().begins_with(tipo.to_lower()):
			nombre = tipo.capitalize() + ": " + nombre
		if nombre not in resultado:
			resultado.append(nombre)
		if resultado.size() >= limite:
			break
	return resultado


func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)
