extends RefCounted
class_name NPCScheduleRouteRules

## Políticas de navegación de la agenda: llegada, progreso y reintentos
## deterministas para rutas cotidianas y encuentros sociales.

const MAX_REINTENTOS_RUTA_POR_RUTINA: int = 5
const NPC_NAVIGATION_SCRIPT = preload("res://scripts/world/npc/npc_navigation_system.gd")
const DISTANCIA_LLEGADA: float = NPC_NAVIGATION_SCRIPT.DISTANCIA_LLEGADA


static func resolver_destino_reintento(destino_guardado: Variant, destino_respaldo: Vector2) -> Vector2:
	if destino_guardado is Vector2:
		return destino_guardado
	return destino_respaldo


static func ruta_sin_progreso(
	posicion_actual: Vector2,
	ultima_posicion: Vector2,
	ahora_ms: int,
	ultimo_progreso_ms: int,
	distancia_minima: float = 8.0,
	espera_ms: int = 3500
) -> bool:
	return (
		posicion_actual.distance_to(ultima_posicion) < maxf(distancia_minima, 0.0)
		and ahora_ms - ultimo_progreso_ms >= maxi(espera_ms, 0)
	)


static func reintentos_ruta_agotados(intentos: int) -> bool:
	return intentos >= MAX_REINTENTOS_RUTA_POR_RUTINA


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


static func ha_llegado_a_destino(
	posicion_actual: Vector2,
	destino: Variant,
	distancia: float = DISTANCIA_LLEGADA
) -> bool:
	return destino is Vector2 and posicion_actual.distance_to(destino) <= maxf(distancia, 0.0)
