extends RefCounted
class_name DialogueActionHandler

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
