class_name DialogueSocialService
extends RefCounted

## Centraliza el registro de recuerdos y acontecimientos producidos por una
## conversación. El contenido narrativo sigue procediendo de los datos del NPC.


func registrar_interaccion(
	relaciones: Object,
	personaje_id: String,
	interaccion: Dictionary
) -> String:
	if not _objeto_valido(relaciones) or personaje_id.strip_edges().is_empty():
		return ""

	var origen := str(interaccion.get("origen", "")).strip_edges()
	var evento_limpio := str(interaccion.get("evento", "")).strip_edges()
	var clave_limpia := str(interaccion.get("clave", "")).strip_edges()
	var titulo := str(interaccion.get("titulo", "")).strip_edges()
	var frase_jugador := str(interaccion.get("frase_jugador", "")).strip_edges()
	var respuesta_npc := str(interaccion.get("respuesta_npc", "")).strip_edges()
	var importancia := float(interaccion.get("importancia", 1.0))
	var despedida := bool(interaccion.get("despedida", false))
	var contexto_variant: Variant = interaccion.get("contexto", {})
	var contexto: Dictionary = (
		(contexto_variant as Dictionary).duplicate(true)
		if contexto_variant is Dictionary
		else {}
	)
	contexto["origen"] = origen
	contexto["respuesta_jugador"] = frase_jugador
	if origen == "menu_social":
		contexto["tema"] = titulo
		contexto["clave_tema"] = clave_limpia
	else:
		contexto["clave_opcion"] = clave_limpia

	# Mantener el orden histórico de efectos: las respuestas normales registran
	# primero el acontecimiento; los temas del menú social guardan antes memoria.
	var evento_id := ""
	if origen == "respuesta_dialogo":
		evento_id = _registrar_evento(
			relaciones, personaje_id, evento_limpio, clave_limpia, contexto
		)
		_registrar_recuerdo(
			relaciones, personaje_id, clave_limpia, titulo, frase_jugador,
			respuesta_npc, importancia, despedida, contexto
		)
	else:
		_registrar_recuerdo(
			relaciones, personaje_id, clave_limpia, titulo, frase_jugador,
			respuesta_npc, importancia, despedida, contexto
		)
		evento_id = _registrar_evento(
			relaciones, personaje_id, evento_limpio, clave_limpia, contexto
		)
	return evento_id

func _registrar_recuerdo(
	relaciones: Object,
	personaje_id: String,
	clave: String,
	titulo: String,
	frase_jugador: String,
	respuesta_npc: String,
	importancia: float,
	despedida: bool,
	contexto: Dictionary = {}
) -> void:
	if despedida or clave.is_empty() or not relaciones.has_method("registrar_recuerdo"):
		return
	var recuerdo := {
		"tipo": "tema_conversacion",
		"clave": clave,
		"titulo": titulo,
		"frase_jugador": frase_jugador,
		"respuesta_npc": respuesta_npc,
		"importancia": importancia,
		"momento": Time.get_datetime_string_from_system(true)
	}
	var contexto_conversacion: Variant = contexto.get("continuidad_dialogo", {})
	if contexto_conversacion is Dictionary and not (contexto_conversacion as Dictionary).is_empty():
		recuerdo["contexto_conversacion"] = (contexto_conversacion as Dictionary).duplicate(true)
	relaciones.call("registrar_recuerdo", personaje_id, recuerdo)

func _registrar_evento(
	relaciones: Object,
	personaje_id: String,
	evento: String,
	clave: String,
	contexto: Dictionary
) -> String:
	if evento.is_empty() or not relaciones.has_method("registrar_evento_social"):
		return ""
	var evento_id := _crear_id_evento(relaciones, personaje_id, evento, clave)
	relaciones.call("registrar_evento_social", personaje_id, evento, evento_id, contexto)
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
