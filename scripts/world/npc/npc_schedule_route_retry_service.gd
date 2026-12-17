extends RefCounted
class_name NPCScheduleRouteRetryService

## Gestiona el estado temporal de reintentos de rutas de NPC.
## Separa contadores, firmas y tiempos de espera de la selección de rutinas.

const MAX_REINTENTOS_RUTA: int = 5


static func reintentos_ruta_agotados(intentos: int) -> bool:
	return intentos >= MAX_REINTENTOS_RUTA


static func obtener_espera_reintento_ruta_ms(intentos: int, identidad: String = "") -> int:
	var esperas: Array[int] = [1200, 2400, 4800, 8000, 12000]
	var indice := clampi(intentos - 1, 0, esperas.size() - 1)
	var desfase := posmod(hash(identidad + "|ruta|" + str(intentos)), 601)
	return esperas[indice] + desfase


static func obtener_espera_reintento_social_ms(intentos: int, identidad: String = "") -> int:
	var esperas: Array[int] = [1800, 3600, 6000, 9000]
	var indice := clampi(intentos - 1, 0, esperas.size() - 1)
	var desfase := posmod(hash(identidad + "|social|" + str(intentos)), 701)
	return esperas[indice] + desfase


static func programar_reintento_objetivo_social(npc: Creature, ahora_ms: int) -> bool:
	if not is_instance_valid(npc):
		return false
	var intentos := int(npc.get_meta("npc_objetivo_social_intentos_ruta", 0)) + 1
	npc.set_meta("npc_objetivo_social_intentos_ruta", intentos)
	var identidad := _obtener_identidad_npc(npc)
	npc.set_meta(
		"npc_objetivo_social_reintento_ms",
		ahora_ms + obtener_espera_reintento_social_ms(intentos, identidad)
	)
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	return intentos < MAX_REINTENTOS_RUTA


static func limpiar_reintento_objetivo_social(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("npc_objetivo_social_intentos_ruta")
	npc.remove_meta("npc_objetivo_social_reintento_ms")
	npc.set_meta("npc_objetivo_social_ruta_fallida", false)


static func programar_reintento_ruta(npc: Creature, ahora_ms: int, firma: String) -> void:
	if not is_instance_valid(npc):
		return
	var firma_anterior := str(npc.get_meta("rutina_reintento_firma", ""))
	var intentos := int(npc.get_meta("rutina_ruta_intentos", 0))
	if firma_anterior != firma:
		intentos = 0
	intentos += 1
	var identidad := _obtener_identidad_npc(npc)
	npc.set_meta("rutina_reintento_firma", firma)
	npc.set_meta("rutina_ruta_intentos", intentos)
	npc.set_meta("rutina_ruta_fallida", true)
	if reintentos_ruta_agotados(intentos):
		npc.set_meta("rutina_ruta_reintentos_agotados", true)
		npc.remove_meta("rutina_ruta_reintento_ms")
		return
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta(
		"rutina_ruta_reintento_ms",
		ahora_ms + obtener_espera_reintento_ruta_ms(intentos, identidad)
	)


static func limpiar_reintentos_ruta(npc: Creature) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("rutina_ruta_intentos")
	npc.remove_meta("rutina_reintento_firma")
	npc.remove_meta("rutina_ruta_reintento_ms")
	npc.remove_meta("rutina_ruta_reintentos_agotados")
	npc.set_meta("rutina_ruta_fallida", false)


static func _obtener_identidad_npc(npc: Creature) -> String:
	var identidad := npc.get_personaje_game_id().strip_edges()
	if identidad.is_empty():
		identidad = npc.get_nombre_visual().strip_edges().to_lower()
	return identidad
