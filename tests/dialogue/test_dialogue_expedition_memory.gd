extends Node

const SERVICE_SCRIPT = preload("res://scripts/gameplay/dialogue/dialogue_expedition_memory_service.gd")
const MEMORY_BUILDER = preload("res://scripts/gameplay/dialogue/dialogue_social_memory_builder.gd")


class FakeRelationships:
	extends RefCounted

	var conocimientos: Dictionary = {}
	var recuerdos: Dictionary = {}
	var relaciones: Dictionary = {}

	func obtener_conocimiento_npc(personaje_id: String, clave: String) -> Dictionary:
		var por_personaje_variant: Variant = conocimientos.get(personaje_id, {})
		if not por_personaje_variant is Dictionary:
			return {}
		var valor: Variant = (por_personaje_variant as Dictionary).get(clave, {})
		return (valor as Dictionary).duplicate(true) if valor is Dictionary else {}

	func obtener_conocimientos_npc(personaje_id: String) -> Array:
		var por_personaje_variant: Variant = conocimientos.get(personaje_id, {})
		return (por_personaje_variant as Dictionary).values() if por_personaje_variant is Dictionary else []

	func registrar_conocimiento_npc(personaje_id: String, conocimiento: Dictionary) -> bool:
		var por_personaje_variant: Variant = conocimientos.get(personaje_id, {})
		var por_personaje: Dictionary = (por_personaje_variant as Dictionary).duplicate(true) if por_personaje_variant is Dictionary else {}
		var clave := str(conocimiento.get("clave", "")).strip_edges()
		if clave.is_empty():
			return false
		var registro: Dictionary = por_personaje.get(clave, {}).duplicate(true)
		for campo in conocimiento:
			registro[campo] = conocimiento[campo]
		registro["clave"] = clave
		var fuentes: Array = registro.get("fuentes", []).duplicate(true)
		var fuente := str(conocimiento.get("fuente", "")).strip_edges()
		if not fuente.is_empty() and fuente not in fuentes:
			fuentes.append(fuente)
		registro["fuentes"] = fuentes
		if not registro.has("evidencias") and str(registro.get("verificacion", "")) == "testimonio_no_verificado":
			registro["evidencias"] = [{
				"fuente_id": fuente,
				"tipo": "testimonio",
				"direccion": "apoya",
				"peso": 0.1
			}]
		por_personaje[clave] = registro
		conocimientos[personaje_id] = por_personaje
		return true

	func registrar_evidencia_conocimiento_npc(personaje_id: String, clave: String, evidencia: Dictionary) -> bool:
		var conocimiento := obtener_conocimiento_npc(personaje_id, clave)
		if conocimiento.is_empty():
			return false
		var evidencias: Array = conocimiento.get("evidencias", []).duplicate(true)
		for existente_variant in evidencias:
			if existente_variant is Dictionary and str((existente_variant as Dictionary).get("fuente_id", "")) == str(evidencia.get("fuente_id", "")):
				return false
		evidencias.append(evidencia.duplicate(true))
		conocimiento["evidencias"] = evidencias
		var por_personaje: Dictionary = conocimientos.get(personaje_id, {}).duplicate(true)
		por_personaje[clave] = conocimiento
		conocimientos[personaje_id] = por_personaje
		return true

	func registrar_evento_social(personaje_id: String, evento: String, evento_id: String, contexto: Dictionary) -> Dictionary:
		var lista: Array = recuerdos.get(personaje_id, []).duplicate(true)
		for existente_variant in lista:
			if existente_variant is Dictionary and str((existente_variant as Dictionary).get("evento_id", "")) == evento_id:
				return relaciones.get(personaje_id, {})
		lista.append({
			"tipo": "evento_social",
			"evento": evento,
			"evento_id": evento_id,
			"importancia": 4.0,
			"contexto": contexto.duplicate(true)
		})
		recuerdos[personaje_id] = lista
		var relacion: Dictionary = relaciones.get(personaje_id, {"amistad": 0.0, "respeto": 0.0}).duplicate(true)
		relacion["amistad"] = float(relacion.get("amistad", 0.0)) + 1.0
		relacion["respeto"] = float(relacion.get("respeto", 0.0)) + 1.5
		relaciones[personaje_id] = relacion
		return relacion


func _ready() -> void:
	var errores: Array[String] = []
	var servicio := SERVICE_SCRIPT.new() as DialogueExpeditionMemoryService
	var relaciones := FakeRelationships.new()
	var informe := {
		"version": 1,
		"expedicion_id": "salida_bosque_01",
		"destino_id": "bosque",
		"estado_ciclo": "completada",
		"fecha_inicio_unix": 100,
		"fecha_cierre_unix": 250,
		"hallazgos": [
			{"tipo": "criatura", "nombre": "Ciervo ceniciento"},
			{"tipo": "bioma", "nombre": "Claro antiguo"}
		],
		"hitos": [{"nombre": "Cruce del río"}],
		"mision_id": "reconocimiento",
		"mision": {
			"id": "reconocimiento",
			"nombre": "Reconocimiento del bosque",
			"objetivos": [
				{"descripcion": "Encontrar rastros", "completado": true},
				{"descripcion": "Registrar criaturas", "completado": false}
			]
		}
	}
	var flags := {
		"expediciones_sesiones_v1": {
			"bosque:salida_bosque_01": {
				"id": "salida_bosque_01",
				"destino_id": "bosque",
				"resumen_final": {"informe": informe.duplicate(true)}
			}
		}
	}

	var opciones := servicio.construir_opciones(flags, "npc_bruna", relaciones)
	if opciones.size() != 1:
		errores.append("El NPC debe poder compartir un informe guardado que todavía no conoce.")
	else:
		var opcion: Dictionary = opciones[0]
		if not str(opcion.get("texto", "")).contains("Bosque"):
			errores.append("La opción debe identificar el destino del informe.")
		if not str(opcion.get("jugador", "")).contains("Ciervo ceniciento"):
			errores.append("El diálogo debe exponer al NPC los hallazgos que está recibiendo.")
		if str(opcion.get("evento", "")) != "compartir_conocimiento":
			errores.append("Compartir un informe debe reutilizar el evento social de conocimiento.")

	if not servicio.registrar_informe_compartido(
		relaciones,
		"npc_bruna",
		informe,
		"Quería contarte cómo fue mi salida."
	):
		errores.append("El informe no se registró en el conocimiento del NPC seleccionado.")
	var clave := "informe_expedicion:bosque:salida_bosque_01"
	var conocimiento := relaciones.obtener_conocimiento_npc("npc_bruna", clave)
	if conocimiento.is_empty():
		errores.append("El NPC no conservó el informe en su conocimiento personal.")
	else:
		if str(conocimiento.get("verificacion", "")) != "testimonio_no_verificado":
			errores.append("El informe del jugador debe conservarse como testimonio no verificado.")
		if str(conocimiento.get("fuente", "")) != "jugador":
			errores.append("La procedencia del informe debe identificar al jugador.")
		if not str(conocimiento.get("detalle", "")).contains("Ciervo ceniciento"):
			errores.append("El contenido compartido debe incluir hallazgos reales del informe.")
		if bool(conocimiento.get("observacion_directa", false)):
			errores.append("El informe no puede atribuir observación directa al NPC.")
	var evidencias: Array = conocimiento.get("evidencias", [])
	if evidencias.is_empty() or str((evidencias[0] as Dictionary).get("tipo", "")) != "testimonio":
		errores.append("La evidencia inicial debe ser un testimonio.")

	if not relaciones.obtener_conocimiento_npc("npc_elian", clave).is_empty():
		errores.append("Un NPC distinto no debe recibir el informe automáticamente.")
	if servicio.registrar_informe_compartido(relaciones, "npc_bruna", informe):
		errores.append("Compartir de nuevo la misma versión no debe duplicar conocimiento ni efecto social.")
	if relaciones.recuerdos.get("npc_bruna", []).size() != 1:
		errores.append("Compartir un informe debe dejar un solo recuerdo social.")

	var opciones_repetidas := servicio.construir_opciones(flags, "npc_bruna", relaciones)
	if not opciones_repetidas.is_empty():
		errores.append("Un informe ya conocido no debe volver a aparecer en el menú.")
	if not servicio.registrar_informe_compartido(relaciones, "npc_elian", informe):
		errores.append("El jugador debe poder compartir el mismo informe por separado con otro NPC.")
	if relaciones.obtener_conocimiento_npc("npc_elian", clave).is_empty():
		errores.append("El segundo NPC no conservó el informe que recibió explícitamente.")

	var detalle_memoria := str((relaciones.recuerdos["npc_bruna"][0] as Dictionary).get("contexto", {}).get("asunto", ""))
	var memoria_dialogo := MEMORY_BUILDER.crear({
		"tipo": "evento_social",
		"evento": "compartir_conocimiento",
		"contexto": {
			"informe_expedicion": true,
			"asunto": detalle_memoria
		}
	}, "Bruna", Callable(self, "_descripcion_actividad_vacia"))
	var lineas: Array = memoria_dialogo.get("lineas", [])
	if lineas.is_empty() or not str((lineas[0] as Dictionary).get("texto", "")).contains("Ciervo ceniciento"):
		errores.append("La memoria social debe permitir que el NPC retome el informe en un diálogo posterior.")

	# Una versión nueva del mismo ciclo vuelve a estar disponible para contar.
	var informe_actualizado := informe.duplicate(true)
	informe_actualizado["fecha_cierre_unix"] = 300
	informe_actualizado["hallazgos"].append({"tipo": "rastro", "nombre": "Huella profunda"})
	flags["expediciones_sesiones_v1"]["bosque:salida_bosque_01"]["resumen_final"]["informe"] = informe_actualizado
	var opciones_actualizadas := servicio.construir_opciones(flags, "npc_bruna", relaciones)
	if opciones_actualizadas.size() != 1:
		errores.append("Una versión más reciente del informe debe poder compartirse.")
	elif not servicio.registrar_informe_compartido(relaciones, "npc_bruna", informe_actualizado):
		errores.append("No se pudo actualizar el conocimiento con el informe revisado.")
	else:
		var actualizado := relaciones.obtener_conocimiento_npc("npc_bruna", clave)
		if not str(actualizado.get("detalle", "")).contains("Huella profunda"):
			errores.append("La revisión debe actualizar el contenido sin crear otra ficha de conocimiento.")
		if (actualizado.get("evidencias", []) as Array).size() < 2:
			errores.append("La actualización debe añadir procedencia sin borrar la evidencia anterior.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueExpeditionMemory: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueExpeditionMemory: PASS")
	get_tree().quit(0)


func _descripcion_actividad_vacia(_actividad: String, _ubicacion: String, _puesto: String) -> String:
	return ""
