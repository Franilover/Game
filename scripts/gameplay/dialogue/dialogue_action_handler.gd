extends RefCounted
class_name DialogueActionHandler

const INSTITUCIONES_RESPONSABLES := {
	"eab4b01e-a4e6-41eb-961f-7e55f57f040c": "6a77034f-3fbc-40fe-9269-3e3ee01a737c", # Darven → Guardia
	"dac6a98b-abee-4397-9ce6-9753c60edf3e": "a1e9965a-8b05-4991-8b9a-76f5303d1fbd", # Saira → Comercio
	"7eb50782-9b20-486e-b3b7-2e093abcf7b0": "d33dd0ca-350b-411e-90fe-2714287debbb", # Liam → Expediciones
	"d3e1db53-4ad5-484d-b4c9-cf64a5210393": "c48f7ebb-240f-4132-b727-adbc4b965e4c", # Abel → Herbolario
	"decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd": "0d3654c2-ba67-49a6-b3d4-828901c9ac27", # Nima → Casa de Estudio
	"734f80a6-fde9-4641-8b84-e16fdb81f3a7": "f3e72818-08ae-469e-9074-bfe4e70c1b39", # Narel → Archivo Real
	"c84d2653-4244-40f5-a094-d19d14c308a0": "caccd62e-15cc-42c8-95cf-684005355e01", # Bruna → Taller de Oficios
	"010f41fd-6c8f-4a1c-bf62-83a8c7939c25": "61cb3dad-d7eb-407f-9c74-b2f1d12f5318" # Mara → Casa de Cuidado
}


static func obtener_institucion_responsable(personaje_game_id: String) -> String:
	return str(INSTITUCIONES_RESPONSABLES.get(personaje_game_id.strip_edges(), ""))

## Ejecuta acciones finales sin depender de la interfaz de DialogueSystem.
## Devuelve el resultado para que el coordinador presente notificaciones y cierre.


func ejecutar(
	accion: Dictionary,
	fuente: Object,
	jugador: Object,
	relaciones: Object,
	misiones: Object,
	crear_mensaje_social: Callable = Callable()
) -> Dictionary:
	var tipo := str(accion.get("tipo", "")).strip_edges().to_lower()
	match tipo:
		"evento_social":
			return _ejecutar_evento_social(accion, fuente, relaciones, crear_mensaje_social)
		"aceptar_mision":
			return _ejecutar_aceptar_mision(accion, fuente, misiones)
		"rechazar_mision":
			return _ejecutar_rechazar_mision(accion, fuente, misiones)
		"seguir_jugador":
			return _ejecutar_seguimiento(fuente, jugador)
		"resolver_postulacion":
			return _ejecutar_resolver_postulacion(accion, fuente)
	return _resultado(false, true)


func _ejecutar_evento_social(
	accion: Dictionary,
	fuente: Object,
	relaciones: Object,
	crear_mensaje_social: Callable
) -> Dictionary:
	if not _objeto_valido(fuente) or not _objeto_valido(relaciones):
		return _resultado(false, true)
	if (
		not fuente.has_method("get_personaje_game_id")
		or not relaciones.has_method("registrar_evento_social")
	):
		return _resultado(false, true)

	var personaje_id := str(fuente.call("get_personaje_game_id")).strip_edges()
	var evento := str(accion.get("evento", "")).strip_edges()
	var evento_id := str(accion.get("evento_id", "")).strip_edges()
	var contexto_variant: Variant = accion.get("contexto", {})
	var contexto: Dictionary = (
		contexto_variant.duplicate(true) if contexto_variant is Dictionary else {}
	)
	if personaje_id.is_empty() or evento.is_empty():
		return _resultado(false, true)

	var resultado_variant: Variant = relaciones.call(
		"registrar_evento_social", personaje_id, evento, evento_id, contexto
	)
	if not resultado_variant is Dictionary or resultado_variant.is_empty():
		return _resultado(false, true)

	var nombre := str(fuente.call("get_nombre")) if fuente.has_method("get_nombre") else personaje_id
	var notificacion := (
		str(crear_mensaje_social.call(evento, nombre))
		if crear_mensaje_social.is_valid()
		else "%s: Recordará lo ocurrido." % nombre
	)
	return _resultado(true, true, str(notificacion))


func _ejecutar_aceptar_mision(accion: Dictionary, fuente: Object, misiones: Object) -> Dictionary:
	var clave := str(accion.get("mision_clave", "")).strip_edges()
	if clave.is_empty() or not _objeto_valido(misiones) or not misiones.has_method("aceptar_mision"):
		return _resultado(false, true)

	var personaje_id := ""
	if _objeto_valido(fuente) and fuente.has_method("get_personaje_game_id"):
		personaje_id = str(fuente.call("get_personaje_game_id")).strip_edges()
	if not bool(misiones.call("aceptar_mision", clave, personaje_id)):
		var mision_no_aceptada: Dictionary = (
			misiones.call("buscar_mision_por_clave", clave)
			if misiones.has_method("buscar_mision_por_clave")
			else {}
		)
		var recompensas_variant: Variant = mision_no_aceptada.get("recompensas", [])
		if recompensas_variant is Array:
			for recompensa_variant in recompensas_variant as Array:
				if not recompensa_variant is Dictionary:
					continue
				var recompensa := recompensa_variant as Dictionary
				if str(recompensa.get("tipo", "")).strip_edges().to_lower() != "experiencia_profesional":
					continue
				var datos_variant: Variant = recompensa.get("datos", {})
				if not datos_variant is Dictionary:
					continue
				var institucion_id := str((datos_variant as Dictionary).get("institucion_id", "")).strip_edges()
				var afiliacion: Dictionary = (
					GameState.player_state.obtener_afiliacion(institucion_id)
					if is_instance_valid(GameState.player_state)
					else {}
				)
				if str(afiliacion.get("estado", "")) != "miembro":
					return _resultado(false, true, "Debes formar parte de esta institución para aceptar sus encargos.")
		return _resultado(false, true)

	var nombre_mision := clave
	if misiones.has_method("buscar_mision_por_clave"):
		var mision_variant: Variant = misiones.call("buscar_mision_por_clave", clave)
		if mision_variant is Dictionary:
			nombre_mision = str(mision_variant.get("nombre", clave))
	return _resultado(true, true, "Misión aceptada: " + nombre_mision)


func _ejecutar_rechazar_mision(accion: Dictionary, fuente: Object, misiones: Object) -> Dictionary:
	var clave := str(accion.get("mision_clave", "")).strip_edges()
	if clave.is_empty() or not _objeto_valido(misiones) or not misiones.has_method("rechazar_mision"):
		return _resultado(false, true)
	var personaje_id := ""
	if _objeto_valido(fuente) and fuente.has_method("get_personaje_game_id"):
		personaje_id = str(fuente.call("get_personaje_game_id")).strip_edges()
	if not bool(misiones.call("rechazar_mision", clave, personaje_id)):
		return _resultado(false, true)
	var nombre_mision := clave
	if misiones.has_method("buscar_mision_por_clave"):
		var mision_variant: Variant = misiones.call("buscar_mision_por_clave", clave)
		if mision_variant is Dictionary:
			nombre_mision = str(mision_variant.get("nombre", clave))
	return _resultado(true, true, "Has rechazado el encargo: " + nombre_mision)


func _ejecutar_resolver_postulacion(accion: Dictionary, fuente: Object) -> Dictionary:
	if not _objeto_valido(fuente) or not fuente.has_method("get_personaje_game_id"):
		return _resultado(false, true)
	var personaje_id := str(fuente.call("get_personaje_game_id")).strip_edges()
	var institucion_responsable := obtener_institucion_responsable(personaje_id)
	var institucion_solicitada := str(accion.get("institucion_id", "")).strip_edges()
	if institucion_responsable.is_empty() or institucion_solicitada != institucion_responsable:
		return _resultado(false, true)
	if GameState.player_state == null:
		return _resultado(false, true)
	var afiliacion: Dictionary = GameState.player_state.obtener_afiliacion(institucion_responsable)
	if str(afiliacion.get("estado", "")) != "postulacion":
		return _resultado(false, true)
	var aceptada := bool(accion.get("aceptada", false))
	if not GameState.player_state.resolver_postulacion(institucion_responsable, aceptada):
		return _resultado(false, true)
	GameState.guardar_progreso_actual("resolución de postulación institucional")
	var institucion_nombre := str(afiliacion.get("institucion_nombre", "la institución"))
	var mensaje := (
		"Tu postulación a %s fue aceptada." % institucion_nombre
		if aceptada
		else "Tu postulación a %s fue rechazada." % institucion_nombre
	)
	return _resultado(true, true, mensaje)


func _ejecutar_seguimiento(fuente: Object, jugador: Object) -> Dictionary:
	if not _objeto_valido(fuente) or not _objeto_valido(jugador):
		return _resultado(false, true)
	if not fuente.has_method("iniciar_seguimiento_jugador"):
		return _resultado(false, true)
	return _resultado(bool(fuente.call("iniciar_seguimiento_jugador", jugador)), true)


func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)


func _resultado(exito: bool, cerrar_dialogo: bool, notificacion: String = "") -> Dictionary:
	return {
		"exito": exito,
		"cerrar": cerrar_dialogo,
		"notificacion": notificacion
	}
