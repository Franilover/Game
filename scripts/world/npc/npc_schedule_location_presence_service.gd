extends RefCounted
class_name NPCScheduleLocationPresenceService

## Registra la ubicación física observada de cada habitante.
## La detección geométrica se inyecta desde NPCScheduleSystem; la rutina
## asignada nunca sustituye la posición real observada.

var _detectar_ubicacion: Callable
var _estabilizar_deteccion: Callable


func configurar(callbacks: Dictionary) -> void:
	_detectar_ubicacion = callbacks.get("detectar_ubicacion", Callable())
	_estabilizar_deteccion = callbacks.get("estabilizar_deteccion", Callable())


func actualizar(npc: Creature, zona: Node2D) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(zona):
		return
	if not _detectar_ubicacion.is_valid():
		return

	var edificio_id := ""
	if npc.get_meta("rutina_en_edificio", false) == true:
		edificio_id = str(npc.get_meta("rutina_edificio_id", ""))
	var posicion_local := zona.to_local(npc.global_position)
	var deteccion_variant: Variant = _detectar_ubicacion.call(posicion_local, edificio_id)
	var deteccion: Dictionary = deteccion_variant if deteccion_variant is Dictionary else {}
	if edificio_id.is_empty() and _estabilizar_deteccion.is_valid():
		var estabilizada_variant: Variant = _estabilizar_deteccion.call(
			posicion_local,
			deteccion,
			str(npc.get_meta("ubicacion_real_clave", ""))
		)
		deteccion = estabilizada_variant if estabilizada_variant is Dictionary else {}

	var clave := str(deteccion.get("clave", ""))
	if clave.is_empty():
		# La última ubicación válida se conserva sólo como historial, nunca
		# como lectura física actual cuando el NPC ya se ha alejado.
		var ultima_clave := str(npc.get_meta("ubicacion_real_clave", "")).strip_edges()
		if not ultima_clave.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", ultima_clave)
		npc.set_meta("ubicacion_real_clave", "")
		npc.set_meta("ubicacion_real_tipo", "desconocida")
		npc.set_meta("ubicacion_real_confianza", 0.0)
		npc.set_meta("ubicacion_real_duracion_segundos", 0.0)
		npc.remove_meta("ubicacion_real_desde_ms")
		npc.remove_meta("ubicacion_real_experiencia_registrada")
		return

	var anterior := str(npc.get_meta("ubicacion_real_clave", ""))
	if anterior != clave:
		if not anterior.is_empty():
			npc.set_meta("ubicacion_real_ultima_clave", anterior)
		npc.set_meta("ubicacion_real_clave", clave)
		npc.set_meta("ubicacion_real_desde_ms", Time.get_ticks_msec())
		npc.remove_meta("ubicacion_real_experiencia_registrada")

	npc.set_meta("ubicacion_real_tipo", str(deteccion.get("tipo", "")))
	npc.set_meta("ubicacion_real_confianza", float(deteccion.get("confianza", 0.0)))
	var desde_ms := int(npc.get_meta("ubicacion_real_desde_ms", Time.get_ticks_msec()))
	npc.set_meta(
		"ubicacion_real_duracion_segundos",
		maxf(0.0, float(Time.get_ticks_msec() - desde_ms) / 1000.0)
	)
