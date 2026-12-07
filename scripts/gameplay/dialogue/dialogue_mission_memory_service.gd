class_name DialogueMissionMemoryService
extends RefCounted

## Conecta el ciclo real de misiones con los recuerdos del NPC que las encargó.
## No distribuye recuerdos a personajes que no participaron en el encargo.


var _mission_manager: Object = null
var _relationship_system: Object = null


func configurar(misiones: Object, relaciones: Object) -> void:
	if _objeto_valido(_mission_manager):
		_desconectar_senales(_mission_manager)
	_mission_manager = misiones
	_relationship_system = relaciones
	if not _objeto_valido(_mission_manager) or not _objeto_valido(_relationship_system):
		return
	_conectar_senal("mision_aceptada", _al_mision_aceptada)
	_conectar_senal("mision_rechazada", _al_mision_rechazada)
	_conectar_senal("mision_completada", _al_mision_completada)


func registrar_resultado(
	relaciones: Object,
	mision: Dictionary,
	evento: String
) -> bool:
	if not _objeto_valido(relaciones) or not relaciones.has_method("registrar_recuerdo"):
		return false
	var evento_limpio := evento.strip_edges().to_lower()
	if evento_limpio not in ["mision_aceptada", "mision_rechazada", "mision_completada"]:
		return false
	var mision_id := str(mision.get("id", "")).strip_edges()
	var personaje_id := str(mision.get(
		"npc_origen_personaje_game_id",
		mision.get("personaje_origen_id", "")
	)).strip_edges()
	if mision_id.is_empty() or personaje_id.is_empty():
		return false
	var nombre := str(mision.get("nombre", "el encargo")).strip_edges()
	if nombre.is_empty():
		nombre = "el encargo"
	var asunto := ""
	var importancia := 3.2
	match evento_limpio:
		"mision_aceptada":
			asunto = "Aceptaste ayudarme con «%s»." % nombre
		"mision_rechazada":
			asunto = "Decidiste no aceptar mi encargo «%s»." % nombre
			importancia = 3.5
		"mision_completada":
			asunto = "Terminaste el encargo «%s» que te confié." % nombre
			importancia = 4.0
	var evento_id := "mision:%s:%s" % [mision_id, evento_limpio]
	for recuerdo_variant in _obtener_recuerdos(relaciones, personaje_id):
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo_existente := recuerdo_variant as Dictionary
		if (
			str(recuerdo_existente.get("tipo", "")) == "evento_social"
			and str(recuerdo_existente.get("evento", "")) == evento_limpio
			and str(recuerdo_existente.get("evento_id", "")) == evento_id
		):
			return false
	relaciones.call("registrar_recuerdo", personaje_id, {
		"tipo": "evento_social",
		"evento": evento_limpio,
		"evento_id": evento_id,
		"importancia": importancia,
		"mision_id": mision_id,
		"mision_nombre": nombre,
		"contexto": {
			"asunto": asunto,
			"mision_id": mision_id,
			"mision_nombre": nombre,
			"estado": evento_limpio
		},
		"momento": Time.get_datetime_string_from_system(true)
	})
	return true


func _al_mision_aceptada(mision: Dictionary) -> void:
	registrar_resultado(_relationship_system, mision, "mision_aceptada")


func _al_mision_rechazada(mision: Dictionary) -> void:
	registrar_resultado(_relationship_system, mision, "mision_rechazada")


func _al_mision_completada(mision: Dictionary) -> void:
	registrar_resultado(_relationship_system, mision, "mision_completada")


func _conectar_senal(nombre: String, callback: Callable) -> void:
	if not _mission_manager.has_signal(nombre):
		return
	var senal := Signal(_mission_manager, StringName(nombre))
	if not senal.is_connected(callback):
		senal.connect(callback)


func _desconectar_senales(misiones: Object) -> void:
	for nombre in ["mision_aceptada", "mision_rechazada", "mision_completada"]:
		if not misiones.has_signal(nombre):
			continue
		var senal := Signal(misiones, StringName(nombre))
		for callback in [
			Callable(self, "_al_mision_aceptada"),
			Callable(self, "_al_mision_rechazada"),
			Callable(self, "_al_mision_completada")
		]:
			if senal.is_connected(callback):
				senal.disconnect(callback)


func _obtener_recuerdos(relaciones: Object, personaje_id: String) -> Array:
	if not relaciones.has_method("obtener_recuerdos"):
		return []
	var recuerdos: Variant = relaciones.call("obtener_recuerdos", personaje_id)
	return recuerdos if recuerdos is Array else []


func _objeto_valido(objeto: Object) -> bool:
	return objeto != null and is_instance_valid(objeto)
