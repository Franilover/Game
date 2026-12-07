extends RefCounted
class_name DialogueSocialService

## Centraliza el registro de recuerdos y acontecimientos producidos por una
## conversación. El contenido narrativo sigue procediendo de los datos del NPC.


func registrar_interaccion(
	relaciones: Object,
	personaje_id: String,
	origen: String,
	evento: String,
	clave: String,
	titulo: String,
	frase_jugador: String,
	respuesta_npc: String,
	importancia: float = 1.0,
	despedida: bool = false,
	contexto_adicional: Dictionary = {}
) -> String:
	if not _objeto_valido(relaciones) or personaje_id.strip_edges().is_empty():
		return ""

	var clave_limpia := clave.strip_edges()
	if (
		not despedida
		and not clave_limpia.is_empty()
		and relaciones.has_method("registrar_recuerdo")
	):
		relaciones.call("registrar_recuerdo", personaje_id, {
			"tipo": "tema_conversacion",
			"clave": clave_limpia,
			"titulo": titulo,
			"frase_jugador": frase_jugador,
			"respuesta_npc": respuesta_npc,
			"importancia": importancia,
			"momento": Time.get_datetime_string_from_system(true)
		})

	var evento_limpio := evento.strip_edges().to_lower()
	if evento_limpio.is_empty() or not relaciones.has_method("registrar_evento_social"):
		return ""

	var contexto := contexto_adicional.duplicate(true)
	contexto["origen"] = origen
	contexto["respuesta_jugador"] = frase_jugador
	if origen == "menu_social":
		contexto["tema"] = titulo
		contexto["clave_tema"] = clave_limpia
	else:
		contexto["clave_opcion"] = clave_limpia

	var evento_id := _crear_id_evento(relaciones, personaje_id, evento_limpio, clave_limpia)
	relaciones.call("registrar_evento_social", personaje_id, evento_limpio, evento_id, contexto)
	return evento_id


func _crear_id_evento(
	relaciones: Object,
	personaje_id: String,
	evento: String,
	identificador_opcion: String
) -> String:
	var dia_clave := Time.get_date_string_from_system()
	if relaciones.has_method("obtener_contexto_temporal"):
		var temporal_variant: Variant = relaciones.call("obtener_contexto_temporal")
		if temporal_variant is Dictionary:
			var temporal := temporal_variant as Dictionary
			if bool(temporal.get("calendario_cargado", false)):
				dia_clave = "mundo:%d:%d" % [
					int(temporal.get("anio", 0)),
					int(temporal.get("dia", 1))
				]
	var sufijo := ""
	if not identificador_opcion.is_empty():
		sufijo = ":%s" % str(hash(identificador_opcion))
	return "%s:dialogo:%s:%s%s" % [personaje_id, evento, dia_clave, sufijo]


func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)
