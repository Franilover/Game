extends RefCounted
class_name KingdomTravelPassService
## Reglas persistentes de licencias y pasajes para viajar entre reinos.

const PRECIO_LICENCIA_SALIDA := 50
const PRECIO_PASAJE_REINO := 10
const FLAG_LICENCIA := "licencia_salida_reinos"
const PREFIJO_PASAJE := "pasaje_reino_"


static func tiene_licencia() -> bool:
	return bool(GameState.world_state.flags.get(FLAG_LICENCIA, false))


static func clave_flag_pasaje(reino_clave: String) -> String:
	return PREFIJO_PASAJE + reino_clave.strip_edges().to_lower().replace(" ", "_")


static func tiene_pasaje(reino_clave: String) -> bool:
	var clave := reino_clave.strip_edges().to_lower()
	if clave == "torres":
		return true
	if clave.is_empty():
		return false
	return bool(GameState.world_state.flags.get(clave_flag_pasaje(clave), false))


static func puede_viajar(reino_clave: String) -> bool:
	var clave := reino_clave.strip_edges().to_lower()
	return clave == "torres" or (tiene_licencia() and tiene_pasaje(clave))


static func comprar_licencia() -> bool:
	if tiene_licencia():
		return true
	if not GameState.modificar_dinero(-PRECIO_LICENCIA_SALIDA):
		return false
	GameState.world_state.flags[FLAG_LICENCIA] = true
	_guardar_progreso()
	return true


static func comprar_pasaje(reino_clave: String) -> bool:
	var clave := reino_clave.strip_edges().to_lower()
	if clave.is_empty() or clave == "torres" or not tiene_licencia():
		return false
	if tiene_pasaje(clave):
		return true
	if not GameState.modificar_dinero(-PRECIO_PASAJE_REINO):
		return false
	GameState.world_state.flags[clave_flag_pasaje(clave)] = true
	_guardar_progreso()
	return true


static func _guardar_progreso() -> void:
	GameState.call_deferred("_ejecutar_guardado_rapido")
