class_name DialogueItemInteractionService
extends RefCounted

## Coordina el intercambio de inventario y relación al entregar un regalo.
## La UI conserva la selección y la presentación; este servicio protege la transacción.


func entregar_regalo(
	inventario: Object,
	relaciones: Object,
	indice_inventario: int,
	objeto: Dictionary,
	personaje_id: String,
	item_id: String,
	nombre_item: String
) -> Dictionary:
	var error_validacion := ""
	if not _objeto_valido(inventario) or not _objeto_valido(relaciones):
		error_validacion = "No se pudo registrar el regalo."
	elif personaje_id.strip_edges().is_empty() or item_id.strip_edges().is_empty():
		error_validacion = "El objeto o el personaje no tienen un identificador válido."
	elif (
		not inventario.has_method("quitar_cantidad_desde_ui")
		or not inventario.has_method("agregar_objeto_desde_ui")
		or not relaciones.has_method("obtener_relacion")
		or not relaciones.has_method("registrar_regalo")
		or not relaciones.has_method("evaluar_regalo")
	):
		error_validacion = "No se pudo registrar el regalo."
	if not error_validacion.is_empty():
		return _resultado(false, error_validacion)

	var relacion_variant: Variant = relaciones.call("obtener_relacion", personaje_id)
	if not relacion_variant is Dictionary or (relacion_variant as Dictionary).is_empty():
		return _resultado(false, "No se pudo registrar el regalo.")

	if not bool(inventario.call("quitar_cantidad_desde_ui", indice_inventario, 1)):
		return _resultado(false, "No se pudo retirar el objeto del inventario.")

	var registro_variant: Variant = relaciones.call(
		"registrar_regalo", personaje_id, item_id, nombre_item
	)
	if not registro_variant is Dictionary or (registro_variant as Dictionary).is_empty():
		var restitucion_variant: Variant = inventario.call("agregar_objeto_desde_ui", objeto)
		var restituido := not restitucion_variant is bool or bool(restitucion_variant)
		var mensaje := (
			"No se pudo registrar el regalo; el objeto volvió a tu inventario."
			if restituido
			else "No se pudo registrar el regalo y no se pudo restituir el objeto."
		)
		return _resultado(false, mensaje, {}, restituido)

	var datos_variant: Variant = relaciones.call("evaluar_regalo", personaje_id, item_id)
	var datos_regalo: Dictionary = (
		(datos_variant as Dictionary).duplicate(true) if datos_variant is Dictionary else {}
	)
	return _resultado(true, "", datos_regalo, false)

func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)


func _resultado(
	exito: bool,
	mensaje: String,
	datos_regalo: Dictionary = {},
	objeto_restituido: bool = false
) -> Dictionary:
	return {
		"exito": exito,
		"mensaje": mensaje,
		"datos_regalo": datos_regalo.duplicate(true),
		"objeto_restituido": objeto_restituido
	}
