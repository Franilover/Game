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
	_conectar_senal("progreso_actualizado", _al_progreso_actualizado)


func registrar_resultado(
	relaciones: Object,
	mision: Dictionary,
	evento: String
) -> bool:
	if not _objeto_valido(relaciones) or not relaciones.has_method("registrar_recuerdo"):
		return false
	var evento_limpio := evento.strip_edges().to_lower()
	if evento_limpio not in [
		"mision_aceptada",
		"mision_rechazada",
		"mision_completada",
		"mision_avance_importante",
		"mision_objetivo_completado"
	]:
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
		"mision_avance_importante":
			asunto = str(mision.get("asunto", "Has avanzado de forma importante con el encargo «%s»." % nombre))
			importancia = 3.4
		"mision_objetivo_completado":
			asunto = str(mision.get("asunto", "Completaste una parte importante del encargo «%s»." % nombre))
			importancia = 3.7
	var evento_id := str(mision.get("evento_id", "mision:%s:%s" % [mision_id, evento_limpio])).strip_edges()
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
			"estado": evento_limpio,
			"objetivo_id": str(mision.get("objetivo_id", "")),
			"objetivo_nombre": str(mision.get("objetivo_nombre", "")),
			"progreso": int(mision.get("progreso", 0)),
			"requerido": int(mision.get("requerido", 0))
		},
		"momento": Time.get_datetime_string_from_system(true)
	})
	return true


func _al_mision_aceptada(mision: Dictionary) -> void:
	registrar_resultado(_relationship_system, mision, "mision_aceptada")


func _al_mision_rechazada(mision: Dictionary) -> void:
	registrar_resultado(_relationship_system, mision, "mision_rechazada")


func _al_mision_completada(mision: Dictionary) -> void:
	var personaje_id := str(mision.get(
		"npc_origen_personaje_game_id",
		mision.get("personaje_origen_id", "")
	)).strip_edges()
	_cerrar_recuerdos_de_progreso(_relationship_system, personaje_id, str(mision.get("id", "")))
	registrar_resultado(_relationship_system, mision, "mision_completada")


func _al_progreso_actualizado(
	mision_id: String,
	objetivo_id: String,
	progreso: int,
	requerido: int
) -> void:
	if (
		not _objeto_valido(_mission_manager)
		or not _objeto_valido(_relationship_system)
		or not _mission_manager.has_method("obtener_estado_mision")
	):
		return
	var mision_variant: Variant = _mission_manager.call("obtener_estado_mision", mision_id)
	if not mision_variant is Dictionary:
		return
	var mision := mision_variant as Dictionary
	if str(mision.get("estado", "")) != "activa":
		return
	var origen := str(mision.get("npc_origen_personaje_game_id", "")).strip_edges()
	if origen.is_empty():
		return
	var objetivos_variant: Variant = mision.get("objetivos", [])
	if not objetivos_variant is Array:
		return
	var objetivo: Dictionary = {}
	var todos_completos := true
	for objetivo_variant in objetivos_variant as Array:
		if not objetivo_variant is Dictionary:
			continue
		var candidato := objetivo_variant as Dictionary
		var candidato_requerido := maxi(1, int(candidato.get("cantidad_requerida", 1)))
		var candidato_progreso := int(candidato.get("progreso", 0))
		if candidato_progreso < candidato_requerido:
			todos_completos = false
		if str(candidato.get("id", "")) == objetivo_id:
			objetivo = candidato
	if objetivo.is_empty():
		return
	# El último objetivo queda cubierto por mision_completada: evitamos
	# dos recuerdos consecutivos sobre el mismo cierre de encargo.
	if todos_completos:
		return
	var cantidad_requerida := maxi(1, requerido)
	var nombre_objetivo := str(
		objetivo.get("descripcion", objetivo.get("nombre", "una parte del encargo"))
	).strip_edges()
	if nombre_objetivo.is_empty():
		nombre_objetivo = "una parte del encargo"
	var evento := ""
	if progreso >= cantidad_requerida:
		evento = "mision_objetivo_completado"
	elif cantidad_requerida >= 2 and progreso >= ceili(float(cantidad_requerida) * 0.5):
		evento = "mision_avance_importante"
	if evento.is_empty():
		return
	if evento == "mision_objetivo_completado":
		_cerrar_recuerdos_de_progreso(_relationship_system, origen, mision_id, objetivo_id)
	var nombre_mision := str(mision.get("nombre", "el encargo")).strip_edges()
	var asunto := ""
	if evento == "mision_objetivo_completado":
		asunto = "Completaste esta parte de mi encargo: %s." % nombre_objetivo
	else:
		asunto = "Has avanzado bastante con esta parte de mi encargo: %s (%d/%d)." % [
			nombre_objetivo,
			progreso,
			cantidad_requerida
		]
	registrar_resultado(_relationship_system, {
		"id": mision_id,
		"nombre": nombre_mision,
		"npc_origen_personaje_game_id": origen,
		"objetivo_id": objetivo_id,
		"objetivo_nombre": nombre_objetivo,
		"progreso": progreso,
		"requerido": cantidad_requerida,
		"asunto": asunto,
		"evento_id": "mision:%s:objetivo:%s:%s" % [mision_id, objetivo_id, evento]
	}, evento)


func _cerrar_recuerdos_de_progreso(
	relaciones: Object,
	personaje_id: String,
	mision_id: String,
	objetivo_id: String = ""
) -> void:
	if (
		not _objeto_valido(relaciones)
		or not relaciones.has_method("marcar_recuerdo_mencionado")
		or personaje_id.is_empty()
		or mision_id.is_empty()
	):
		return
	var recuerdos := _obtener_recuerdos(relaciones, personaje_id)
	for indice in range(recuerdos.size()):
		if not recuerdos[indice] is Dictionary:
			continue
		var recuerdo := recuerdos[indice] as Dictionary
		if str(recuerdo.get("tipo", "")) != "evento_social":
			continue
		if str(recuerdo.get("evento", "")) not in [
			"mision_avance_importante",
			"mision_objetivo_completado"
		]:
			continue
		var contexto_variant: Variant = recuerdo.get("contexto", {})
		if not contexto_variant is Dictionary:
			continue
		var contexto := contexto_variant as Dictionary
		if str(contexto.get("mision_id", recuerdo.get("mision_id", ""))) != mision_id:
			continue
		if not objetivo_id.is_empty() and str(contexto.get("objetivo_id", "")) != objetivo_id:
			continue
		var uid := str(recuerdo.get("recuerdo_uid", ""))
		relaciones.call("marcar_recuerdo_mencionado", personaje_id, indice, uid)


func _conectar_senal(nombre: String, callback: Callable) -> void:
	if not _mission_manager.has_signal(nombre):
		return
	var senal := Signal(_mission_manager, StringName(nombre))
	if not senal.is_connected(callback):
		senal.connect(callback)


func _desconectar_senales(misiones: Object) -> void:
	for nombre in ["mision_aceptada", "mision_rechazada", "mision_completada", "progreso_actualizado"]:
		if not misiones.has_signal(nombre):
			continue
		var senal := Signal(misiones, StringName(nombre))
		for callback in [
			Callable(self, "_al_mision_aceptada"),
			Callable(self, "_al_mision_rechazada"),
			Callable(self, "_al_mision_completada"),
			Callable(self, "_al_progreso_actualizado")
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
