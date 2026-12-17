extends RefCounted
class_name NPCConversationSocialEffectRecorder

## Registra el efecto social de una conversación ya completada:
## relaciones, memorias grupales, conocimientos y sincronización del guardado.

static func registrar(
	conversacion: Dictionary,
	npc_por_nombre: Dictionary,
	relationship_system: RelationshipSystemService,
	game_state: Node,
	progreso_parejas: Dictionary,
	registrar_transmision_contextual: Callable
) -> void:
	if not is_instance_valid(relationship_system):
		return
	var nombre_a := str(conversacion.get("npc_a", "")).strip_edges().to_lower()
	var nombre_b := str(conversacion.get("npc_b", "")).strip_edges().to_lower()
	var npc_a := npc_por_nombre.get(nombre_a) as Creature
	var npc_b := npc_por_nombre.get(nombre_b) as Creature
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return
	var id_a := npc_a.get_personaje_game_id().strip_edges()
	var id_b := npc_b.get_personaje_game_id().strip_edges()
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return

	var etapa := int(conversacion.get("_etapa_progreso", 0))
	var cambios: Dictionary = {}
	var efectos_variant: Variant = conversacion.get("efectos_etapa", [])
	if efectos_variant is Array and etapa >= 0 and etapa < (efectos_variant as Array).size():
		var efecto_variant: Variant = (efectos_variant as Array)[etapa]
		if efecto_variant is Dictionary:
			var efecto := efecto_variant as Dictionary
			for eje in ["amistad", "confianza", "respeto", "afecto", "tension", "colaboracion"]:
				if efecto.has(eje):
					cambios[eje] = float(efecto.get(eje, 0.0))
	relationship_system.registrar_interaccion_entre_npc(
		id_a,
		id_b,
		cambios,
		{
			"tipo": "conversacion_npc",
			"clave": str(conversacion.get("clave", "")),
			"etapa": etapa + 1,
			"momento": Time.get_datetime_string_from_system(true)
		}
	)

	# En una escena de tres, se conserva el historial de cada vínculo sin
	# conceder aumentos automáticos de amistad o confianza.
	var nombre_c := str(conversacion.get("npc_c", "")).strip_edges().to_lower()
	if not nombre_c.is_empty():
		var npc_c := npc_por_nombre.get(nombre_c) as Creature
		if is_instance_valid(npc_c):
			var id_c := npc_c.get_personaje_game_id().strip_edges()
			if not id_c.is_empty() and id_c != id_a and id_c != id_b:
				var recuerdo_trio := {
					"tipo": "encuentro_grupal",
					"clave": str(conversacion.get("clave", "")),
					"participantes": [nombre_a, nombre_b, nombre_c],
					"momento": Time.get_datetime_string_from_system(true)
				}
				relationship_system.registrar_interaccion_entre_npc(id_a, id_c, {}, recuerdo_trio)
				relationship_system.registrar_interaccion_entre_npc(id_b, id_c, {}, recuerdo_trio)

	var conocimientos_variant: Variant = conversacion.get("conocimientos", [])
	if conocimientos_variant is Array:
		for conocimiento_variant in conocimientos_variant as Array:
			if not conocimiento_variant is Dictionary:
				continue
			var conocimiento := (conocimiento_variant as Dictionary).duplicate(true)
			var destinatario := str(conocimiento.get("destinatario", "")).strip_edges().to_lower()
			conocimiento.erase("destinatario")
			if destinatario.is_empty():
				relationship_system.registrar_conocimiento_npc(id_a, conocimiento)
				relationship_system.registrar_conocimiento_npc(id_b, conocimiento)
			else:
				var npc_destinatario := npc_por_nombre.get(destinatario) as Creature
				if is_instance_valid(npc_destinatario):
					relationship_system.registrar_conocimiento_npc(
						npc_destinatario.get_personaje_game_id(),
						conocimiento
					)

	var transmisiones_variant: Variant = conversacion.get("transmisiones", [])
	if transmisiones_variant is Array:
		for transmision_variant in transmisiones_variant as Array:
			if not transmision_variant is Dictionary:
				continue
			var transmision := transmision_variant as Dictionary
			var origen_nombre := str(transmision.get("origen", "")).strip_edges().to_lower()
			var destino_nombre := str(transmision.get("destino", "")).strip_edges().to_lower()
			var npc_origen := npc_por_nombre.get(origen_nombre) as Creature
			var npc_destino := npc_por_nombre.get(destino_nombre) as Creature
			if not is_instance_valid(npc_origen) or not is_instance_valid(npc_destino):
				continue
			relationship_system.transmitir_conocimiento_npc(
				npc_origen.get_personaje_game_id(),
				npc_destino.get_personaje_game_id(),
				str(transmision.get("clave", "")),
				{"conversacion": str(conversacion.get("clave", ""))}
			)

	# Una conversación cotidiana puede transmitir un único dato público
	# si el tema tratado coincide exactamente. Las transmisiones declaradas
	# por el contenido mantienen prioridad y evitan una segunda propagación.
	if transmisiones_variant is not Array or (transmisiones_variant as Array).is_empty():
		registrar_transmision_contextual.call(id_a, id_b)

	# RelationshipSystem escribe directamente en GameState. Sincronizamos
	# estas dos ramas antes de que el progreso de la escena vuelva a guardarse,
	# para no sobrescribir los conocimientos y vínculos recién registrados.
	if is_instance_valid(game_state) and game_state.has_method("obtener_conversaciones_npc"):
		var guardado_variant: Variant = game_state.call("obtener_conversaciones_npc")
		if guardado_variant is Dictionary:
			var guardado := guardado_variant as Dictionary
			for clave_social in ["_relaciones_npc", "_conocimientos_npc"]:
				if guardado.has(clave_social):
					progreso_parejas[clave_social] = guardado[clave_social].duplicate(true)
