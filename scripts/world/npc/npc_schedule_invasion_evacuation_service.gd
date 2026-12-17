extends RefCounted
class_name NPCScheduleInvasionEvacuationService

## Gestiona el ciclo de evacuación: selección de refugio, movimiento,
## reintentos ante bloqueos y liberación al terminar la incursión.

const NPC_SCHEDULE_INVASION_RULES = preload("res://scripts/world/npc/npc_schedule_invasion_rules.gd")
const NPC_SCHEDULE_INTERIOR_RULES = preload("res://scripts/world/npc/npc_schedule_interior_rules.gd")
const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")

const DISTANCIA_LLEGADA: float = NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA

var _obtener_zona: Callable
var _navegacion_lista: Callable
var _crear_ruta: Callable
var _finalizar_actividad_social: Callable
var _obtener_hogar: Callable
var _obtener_espera_reintento: Callable
var _obtener_npcs: Callable
var _obtener_tiempo_actual: Callable
var _obtener_tipo_zona_actual: Callable
var _aplicar_rutina: Callable


func configurar(callbacks: Dictionary) -> void:
	_obtener_zona = callbacks.get("obtener_zona", Callable())
	_navegacion_lista = callbacks.get("navegacion_lista", Callable())
	_crear_ruta = callbacks.get("crear_ruta", Callable())
	_finalizar_actividad_social = callbacks.get("finalizar_actividad_social", Callable())
	_obtener_hogar = callbacks.get("obtener_hogar", Callable())
	_obtener_espera_reintento = callbacks.get("obtener_espera_reintento", Callable())
	_obtener_npcs = callbacks.get("obtener_npcs", Callable())
	_obtener_tiempo_actual = callbacks.get("obtener_tiempo_actual", Callable())
	_obtener_tipo_zona_actual = callbacks.get("obtener_tipo_zona_actual", Callable())
	_aplicar_rutina = callbacks.get("aplicar_rutina", Callable())


## Interrumpe una rutina y dirige al habitante hacia un refugio sin teletransportarlo.
## Las posiciones de los candidatos son locales a la escena actual del reino.
func iniciar_evacuacion(
	npc: Creature,
	candidatos_refugio: Array[Dictionary],
	hay_amenaza_cercana: bool = false,
	distancia_castillo_maxima: float = 420.0
) -> bool:
	if not hay_amenaza_cercana:
		return false
	if not is_instance_valid(npc) or not _obtener_zona.is_valid() or not _navegacion_lista.is_valid():
		return false
	var zona_variant: Variant = _obtener_zona.call()
	if not zona_variant is Node2D:
		return false
	var zona := zona_variant as Node2D
	if not bool(_navegacion_lista.call()):
		return false
	if bool(npc.get_meta("rutina_en_edificio", false)):
		# Quien ya está dentro de un edificio permanece resguardado.
		var entrada_actual := str(npc.get_meta("rutina_edificio_id", ""))
		if zona.has_method("refugiar_npc_en_edificio"):
			zona.call("refugiar_npc_en_edificio", npc, entrada_actual)
		npc.set_meta("invasion_evacuando", true)
		npc.set_meta("invasion_refugio_alcanzado", true)
		npc.set_meta("invasion_refugio_entrada_id", entrada_actual)
		return true

	var posicion_npc_local := zona.to_local(npc.global_position)
	var clave_hogar := ""
	if _obtener_hogar.is_valid():
		clave_hogar = str(_obtener_hogar.call(npc.get_nombre_visual()))
	var candidatos_ordenados: Array[Dictionary] = NPC_SCHEDULE_INVASION_RULES.ordenar_refugios(
		posicion_npc_local,
		candidatos_refugio,
		clave_hogar,
		distancia_castillo_maxima
	)

	var refugio: Dictionary = {}
	var destino_global := Vector2.ZERO
	var ruta := PackedVector2Array()
	for candidato in candidatos_ordenados:
		var posicion_candidato: Variant = candidato.get("posicion", null)
		if not posicion_candidato is Vector2 or not bool(candidato.get("seguro", false)):
			continue
		var destino_prueba := zona.to_global(posicion_candidato)
		if not _crear_ruta.is_valid():
			return false
		var ruta_variant: Variant = _crear_ruta.call(npc.global_position, destino_prueba)
		var ruta_prueba: PackedVector2Array = ruta_variant if ruta_variant is PackedVector2Array else PackedVector2Array()
		if ruta_prueba.is_empty():
			continue
		refugio = candidato.duplicate(true)
		destino_global = destino_prueba
		ruta = ruta_prueba
		break
	if refugio.is_empty():
		return false

	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		return false
	if _finalizar_actividad_social.is_valid():
		_finalizar_actividad_social.call(npc)
	for clave_meta in [
		"acercamiento_social_activo",
		"actividad_social_activa",
		"npc_objetivo_social",
		"npc_objetivo_social_reservado_por",
		"rutina_paseo_interior_activo"
	]:
		npc.remove_meta(clave_meta)
	npc.set_meta("invasion_evacuando", true)
	npc.set_meta("invasion_refugio_alcanzado", false)
	npc.set_meta("invasion_refugio_clave", str(refugio.get("clave", "")))
	npc.set_meta("invasion_refugio_entrada_id", str(refugio.get("entrada_id", "")))
	npc.set_meta("invasion_destino_global", destino_global)
	npc.set_meta("invasion_ultima_posicion", npc.global_position)
	npc.set_meta("invasion_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("rutina_en_transito", true)
	movimiento.detener_por_rutina()
	movimiento.establecer_ruta(ruta)
	return true


func actualizar(npc: Creature) -> void:
	if not is_instance_valid(npc) or bool(npc.get_meta("invasion_refugio_alcanzado", false)):
		return
	var destino_variant: Variant = npc.get_meta("invasion_destino_global", null)
	if not destino_variant is Vector2:
		return
	var destino := destino_variant as Vector2
	if npc.global_position.distance_to(destino) <= DISTANCIA_LLEGADA:
		var movimiento_llegada := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento_llegada):
			movimiento_llegada.detener_por_rutina()
		npc.set_meta("rutina_en_transito", false)
		var entrada_id := str(npc.get_meta("invasion_refugio_entrada_id", ""))
		var zona_llegada := _obtener_zona.call() as Node if _obtener_zona.is_valid() else null
		if not entrada_id.is_empty() and is_instance_valid(zona_llegada) and zona_llegada.has_method("refugiar_npc_en_edificio"):
			zona_llegada.call("refugiar_npc_en_edificio", npc, entrada_id)
		npc.set_meta("invasion_refugio_alcanzado", true)
		return

	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		return
	var ahora_ms := Time.get_ticks_msec()
	var ultima_posicion_variant: Variant = npc.get_meta("invasion_ultima_posicion", npc.global_position)
	var ultima_posicion := ultima_posicion_variant as Vector2 if ultima_posicion_variant is Vector2 else npc.global_position
	var ultimo_progreso_ms := int(npc.get_meta("invasion_ultimo_progreso_ms", ahora_ms))
	if npc.global_position.distance_to(ultima_posicion) >= 8.0:
		npc.set_meta("invasion_ultima_posicion", npc.global_position)
		npc.set_meta("invasion_ultimo_progreso_ms", ahora_ms)
		npc.remove_meta("invasion_reintentos")
		npc.remove_meta("invasion_reintento_ms")
	elif not movimiento.rutina_terminada() and NPC_SCHEDULE_INTERIOR_RULES.ruta_sin_progreso(
		npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms, 8.0, 3500
	):
		# Un NPC puede quedarse bloqueado sin que la ruta se marque como
		# terminada. Forzar una replanificación controlada evita el obstáculo.
		movimiento.establecer_ruta(PackedVector2Array())
	if movimiento.rutina_terminada():
		var siguiente_reintento := int(npc.get_meta("invasion_reintento_ms", 0))
		if ahora_ms < siguiente_reintento:
			return
		var intentos := int(npc.get_meta("invasion_reintentos", 0)) + 1
		var identidad := npc.get_personaje_game_id().strip_edges()
		if identidad.is_empty():
			identidad = npc.get_nombre_visual().strip_edges().to_lower()
		npc.set_meta("invasion_reintentos", intentos)
		var espera := 1200
		if _obtener_espera_reintento.is_valid():
			espera = int(_obtener_espera_reintento.call(intentos, identidad + "|invasion"))
		npc.set_meta("invasion_reintento_ms", ahora_ms + espera)
		if not _crear_ruta.is_valid():
			return
		var ruta_variant: Variant = _crear_ruta.call(npc.global_position, destino)
		var ruta_reintentada: PackedVector2Array = ruta_variant if ruta_variant is PackedVector2Array else PackedVector2Array()
		if not ruta_reintentada.is_empty():
			movimiento.establecer_ruta(ruta_reintentada)
			npc.set_meta("rutina_en_transito", true)
			npc.set_meta("invasion_ultima_posicion", npc.global_position)
			npc.set_meta("invasion_ultimo_progreso_ms", ahora_ms)


## Libera a todos los habitantes cuando el evento termina; sus horarios se
## recalculan desde su posición real, sin devolverlos a sus anclas por fuerza.
func finalizar_evacuacion() -> void:
	var npcs_variant: Variant = _obtener_npcs.call() if _obtener_npcs.is_valid() else []
	if not npcs_variant is Array:
		return
	for npc_variant in npcs_variant as Array:
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not bool(npc.get_meta("invasion_evacuando", false)):
			continue
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if is_instance_valid(movimiento):
			movimiento.detener_por_rutina()
		var zona_variant: Variant = _obtener_zona.call() if _obtener_zona.is_valid() else null
		if zona_variant is Node and is_instance_valid(zona_variant) and (zona_variant as Node).has_method("liberar_npc_de_refugio"):
			(zona_variant as Node).call("liberar_npc_de_refugio", npc)
		for clave in [
			"invasion_evacuando", "invasion_refugio_alcanzado",
			"invasion_refugio_clave", "invasion_refugio_entrada_id",
			"invasion_destino_global", "invasion_reintentos",
			"invasion_reintento_ms", "invasion_ultima_posicion",
			"invasion_ultimo_progreso_ms"
		]:
			npc.remove_meta(clave)
		npc.set_meta("rutina_en_transito", false)
		npc.set_meta("rutina_firma", "")

	if not _navegacion_lista.is_valid() or not bool(_navegacion_lista.call()):
		return
	if not _obtener_tipo_zona_actual.is_valid() or str(_obtener_tipo_zona_actual.call()) != "reino_torres":
		return
	var tiempo_variant: Variant = _obtener_tiempo_actual.call() if _obtener_tiempo_actual.is_valid() else {}
	if not tiempo_variant is Dictionary:
		return
	var tiempo := tiempo_variant as Dictionary
	if not bool(tiempo.get("calendario_cargado", false)):
		return
	var dia_semana := posmod(int(tiempo.get("dia", 1)) - 1, 5)
	var minutos := clampi(int(floor(float(tiempo.get("hora_del_dia", 0.0)) * 60.0)), 0, 1439)
	if not _aplicar_rutina.is_valid():
		return
	var npcs_retomar_variant: Variant = _obtener_npcs.call() if _obtener_npcs.is_valid() else []
	if not npcs_retomar_variant is Array:
		return
	for npc_variant in npcs_retomar_variant as Array:
		if npc_variant is Creature and is_instance_valid(npc_variant):
			_aplicar_rutina.call(npc_variant as Creature, dia_semana, minutos)
