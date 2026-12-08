extends Node

const EvaluatorScript = preload("res://scripts/gameplay/dialogue/dialogue_condition_evaluator.gd")


class FakeSocial:
	extends RefCounted
	var asuntos: Dictionary = {}
	var promesas: Dictionary = {}

	func obtener_asuntos_pendientes_npc(personaje_id: String) -> Array:
		var datos: Variant = asuntos.get(personaje_id, [])
		return (datos as Array).duplicate(true) if datos is Array else []

	func obtener_promesas_pendientes_npc(personaje_id: String) -> Array:
		var datos: Variant = promesas.get(personaje_id, [])
		return (datos as Array).duplicate(true) if datos is Array else []


func _ready() -> void:
	var errores: Array[String] = []
	var evaluador := EvaluatorScript.new() as DialogueConditionEvaluator
	var contexto := {
		"estacion_id": "primavera",
		"hora_del_dia": 15.5,
		"dia_de_estacion": 3,
		"dia": 18,
		"periodo": "tarde"
	}
	evaluador.configurar(null, null, null, "", contexto)

	var descubrimientos_originales := GameState.discovery_state.to_dictionary()
	GameState.discovery_state.registrar_bioma("bioma_dialogo_prueba")
	GameState.discovery_state.registrar_avistamiento_criatura("criatura_dialogo_prueba", Vector2i(2, 3), "expedicion:bosque")
	GameState.discovery_state.registrar_estudio_criatura("criatura_dialogo_prueba", "huella")
	if not evaluador.evaluar_condicion({"tipo": "descubrimiento", "campo": "bioma", "valor": "bioma_dialogo_prueba"}):
		errores.append("Una variante narrativa debe poder exigir el descubrimiento de un bioma.")
	if not evaluador.evaluar_condicion({"tipo": "descubrimiento", "campo": "criaturas", "valor": "criatura_dialogo_prueba"}):
		errores.append("Una variante narrativa debe poder exigir el avistamiento de una criatura.")
	if not evaluador.evaluar_condicion({"tipo": "descubrimiento", "campo": "criatura", "valor": "criatura_dialogo_prueba", "operador": "estudiado"}):
		errores.append("Una variante narrativa debe poder exigir que una criatura haya sido estudiada.")
	if evaluador.evaluar_condicion({"tipo": "descubrimiento", "campo": "habitat", "valor": "habitat_que_no_existe"}):
		errores.append("Un hallazgo inexistente no debe habilitar una variante narrativa.")
	if not evaluador.evaluar_condicion({"tipo": "descubrimiento", "campo": "ecosistema", "valor": "ecosistema_que_no_existe", "operador": "no_descubierto"}):
		errores.append("Una variante de rumor puede aparecer mientras el ecosistema siga sin descubrirse.")
	GameState.discovery_state.from_dictionary(descubrimientos_originales)
	GameState._sincronizar_descubrimientos()

	# El conocimiento es individual: el rumor registrado para un NPC no debe
	# aparecer como conocido para el resto del reparto.
	var conversaciones_originales: Variant = GameState.world_state.flags.get("conversaciones_npc", {})
	var conversaciones_copia: Dictionary = conversaciones_originales.duplicate(true) if conversaciones_originales is Dictionary else {}
	var conocimientos_originales: Variant = conversaciones_copia.get("_conocimientos_npc", {})
	var conocimientos_por_npc: Dictionary = conocimientos_originales.duplicate(true) if conocimientos_originales is Dictionary else {}
	conocimientos_por_npc["npc_dialogo_prueba"] = [
		{"clave": "luces_cantera_prueba", "verificacion": "rumor_no_verificado", "tema": "luces cerca de la cantera"}
	]
	conversaciones_copia["_conocimientos_npc"] = conocimientos_por_npc
	GameState.world_state.flags["conversaciones_npc"] = conversaciones_copia
	evaluador.configurar(null, null, null, "npc_dialogo_prueba", contexto)
	if not evaluador.evaluar_condicion({"tipo": "conocimiento_npc", "campo": "luces_cantera_prueba"}):
		errores.append("Un NPC debe poder reaccionar a un rumor que realmente conoce.")
	if not evaluador.evaluar_condicion({"tipo": "conocimiento_npc", "campo": "luces_cantera_prueba", "operador": "verificacion", "valor": "rumor_no_verificado"}):
		errores.append("La variante debe poder distinguir un rumor no verificado.")
	if evaluador.evaluar_condicion({"tipo": "conocimiento_npc", "campo": "luces_cantera_prueba", "operador": "verificacion", "valor": "confirmado"}):
		errores.append("Un rumor no verificado no debe habilitar una reacción de hecho confirmado.")
	if not evaluador.evaluar_condicion({"tipo": "conocimiento_npc", "campo": "noticia_ausente", "operador": "no_conoce"}):
		errores.append("Un NPC debe poder reaccionar a la ausencia de un conocimiento.")
	evaluador.configurar(null, null, null, "otro_npc_dialogo_prueba", contexto)
	if evaluador.evaluar_condicion({"tipo": "conocimiento_npc", "campo": "luces_cantera_prueba"}):
		errores.append("El conocimiento de un NPC no debe filtrarse a otro.")
	GameState.world_state.flags["conversaciones_npc"] = conversaciones_originales.duplicate(true) if conversaciones_originales is Dictionary else {}
	var social_falso := FakeSocial.new()
	social_falso.asuntos["npc_dialogo_prueba"] = [
		{"id": "asunto:bruna:forja", "clave": "reparar_herramienta", "personaje_relacionado": "npc_bruna", "estado": "pendiente"}
	]
	social_falso.promesas["npc_dialogo_prueba"] = [
		{"id": "promesa:darven:elían", "clave": "llevar_harina", "destinatario": "npc_elian", "estado": "pendiente"}
	]
	evaluador.configurar(social_falso, null, null, "npc_dialogo_prueba", contexto)
	if not evaluador.evaluar_condicion({"tipo": "asunto_pendiente", "campo": "reparar_herramienta"}):
		errores.append("Un NPC debe poder reconocer un asunto suyo que siga pendiente.")
	if not evaluador.evaluar_condicion({"tipo": "asunto_pendiente", "campo": "reparar_herramienta", "valor": "npc_bruna"}):
		errores.append("Un asunto pendiente debe poder filtrarse por la persona relacionada.")
	if evaluador.evaluar_condicion({"tipo": "asunto_pendiente", "campo": "asunto_ausente"}):
		errores.append("Un asunto inexistente no debe habilitar una variante.")
	if not evaluador.evaluar_condicion({"tipo": "asunto_pendiente", "campo": "asunto_ausente", "operador": "no_existe"}):
		errores.append("Una variante debe poder comprobar que no queda un asunto concreto.")
	if not evaluador.evaluar_condicion({"tipo": "promesa_pendiente", "campo": "llevar_harina", "valor": "npc_elian"}):
		errores.append("Quien prometió debe poder reconocer su promesa pendiente y su destinatario.")
	if evaluador.evaluar_condicion({"tipo": "promesa_pendiente", "campo": "llevar_harina", "valor": "npc_bruna"}):
		errores.append("Una promesa no debe asociarse con un destinatario distinto.")
	if not evaluador.evaluar_condicion({"tipo": "promesa_pendiente", "campo": "promesa_ausente", "operador": "no_existe"}):
		errores.append("Una variante debe poder comprobar que no existe una promesa pendiente concreta.")
	evaluador.configurar(null, null, null, "", contexto)

	if not evaluador.evaluar_condicion({"tipo": "estacion", "campo": "Primavera"}):
		errores.append("La condición de estación debe ignorar diferencias de mayúsculas.")
	if evaluador.evaluar_condicion({"tipo": "estacion", "campo": "invierno"}):
		errores.append("Una estación distinta no debe cumplir la condición.")
	if not evaluador.evaluar_condicion({"tipo": "hora", "campo": "tarde"}):
		errores.append("La franja horaria debe derivarse de la hora actual.")
	if evaluador.evaluar_condicion({"tipo": "hora", "campo": "mañana"}):
		errores.append("Una franja horaria distinta no debe cumplir la condición.")

	var condiciones_and: Array = [
		{"tipo": "estacion", "campo": "primavera"},
		{"tipo": "hora", "campo": "tarde"}
	]
	if not evaluador.evaluar_lista(condiciones_and, "AND"):
		errores.append("AND debe exigir que todas las condiciones se cumplan.")
	var condiciones_or: Array = [
		{"tipo": "estacion", "campo": "invierno"},
		{"tipo": "hora", "campo": "tarde"}
	]
	if not evaluador.evaluar_lista(condiciones_or, "OR"):
		errores.append("OR debe aceptar una condición verdadera.")
	if evaluador.evaluar_lista(condiciones_or, "AND"):
		errores.append("AND no debe aceptar una condición falsa.")
	if evaluador.evaluar_lista([], "AND") != true:
		errores.append("Una lista vacía conserva el comportamiento neutral de AND.")
	if evaluador.evaluar_lista([{"tipo": "no_existe"}], "OR"):
		errores.append("Una condición desconocida debe evaluarse como falsa.")

	var requisito_valido := {
		"estaciones": ["primavera", "verano"],
		"dias_de_estacion": [3, 4],
		"dia_de_estacion_min": 2,
		"dia_de_estacion_max": 5,
		"dias_del_anio": [18, 19],
		"periodos": ["tarde"]
	}
	if not evaluador.cumple_requisito_contextual(requisito_valido, contexto):
		errores.append("Los requisitos contextuales combinados deben aceptar el contexto compatible.")
	if evaluador.cumple_requisito_contextual({"estaciones": ["invierno"]}, contexto):
		errores.append("Un requisito contextual incompatible debe rechazarse.")
	if evaluador.cumple_requisito_contextual({}, contexto):
		errores.append("Un requisito contextual vacío debe seguir considerándose inválido.")
	if not evaluador.cumple_requisito_social({}, {}):
		errores.append("Un requisito social vacío conserva el comportamiento neutral.")
	if evaluador.evaluar_condicion({"tipo": "social", "campo": "amistad", "valor": "20"}):
		errores.append("Una condición social sin servicio de relaciones no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "mision", "campo": "mision_prueba"}):
		errores.append("Una condición de misión sin gestor no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "tema_conversado", "campo": "tema_prueba"}):
		errores.append("Una condición de memoria sin servicio social no debe cumplirse.")
	if evaluador.evaluar_condicion({"tipo": "objeto", "campo": "item_prueba"}):
		errores.append("Una condición de inventario sin inventario no debe cumplirse.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueConditionEvaluator: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueConditionEvaluator: PASS")
	get_tree().quit(0)
