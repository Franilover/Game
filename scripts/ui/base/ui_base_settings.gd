extends RefCounted
class_name UIBaseSettingsService

## Preferencias locales de las bases de interfaz. No modifica el estado de partida.

const CONFIG_PATH := "user://ui_bases.cfg"
const MODO_2D_DIRECCIONES := "2d_direcciones"
const MODO_2D_LATERAL := "2d_lateral"
const MODO_3D_NORMAL := "3d_normal"
const MODO_3D_TERROR := "3d_terror"
const CLAVE_MODO_ACTIVO := "modo_activo"
const BASE_ORIGINAL := "original"
const BASE_MINIMA := "minima"


static func obtener_modos() -> Array[Dictionary]:
	return [
		{"id": MODO_2D_DIRECCIONES, "nombre": "2D · Todas direcciones"},
		{"id": MODO_2D_LATERAL, "nombre": "2D · Lateral"},
		{"id": MODO_3D_NORMAL, "nombre": "3D · Normal"},
		{"id": MODO_3D_TERROR, "nombre": "3D · Terror"},
	]


static func obtener_bases(_modo: String) -> Array[Dictionary]:
	return [
		{"id": BASE_ORIGINAL, "nombre": "Original · Actual"},
		{"id": BASE_MINIMA, "nombre": "Información mínima"},
	]


static func obtener_modo_activo() -> String:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return MODO_2D_DIRECCIONES
	var modo := str(config.get_value("bases", CLAVE_MODO_ACTIVO, MODO_2D_DIRECCIONES))
	return modo if _modo_valido(modo) else MODO_2D_DIRECCIONES


static func establecer_modo_activo(modo: String) -> bool:
	if not _modo_valido(modo):
		push_warning("UIBaseSettings: modo activo desconocido.")
		return false
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("bases", CLAVE_MODO_ACTIVO, modo)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_warning("UIBaseSettings: no se pudo guardar el modo activo. Error: %s" % error)
		return false
	return true


static func obtener_base(modo: String) -> String:
	if not _modo_valido(modo):
		return BASE_ORIGINAL
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return BASE_ORIGINAL
	var base := str(config.get_value("bases", modo, BASE_ORIGINAL))
	return base if _base_valida(modo, base) else BASE_ORIGINAL


static func establecer_base(modo: String, base: String) -> bool:
	if not _modo_valido(modo) or not _base_valida(modo, base):
		push_warning("UIBaseSettings: modo o base desconocidos.")
		return false
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("bases", modo, base)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_warning("UIBaseSettings: no se pudo guardar user://ui_bases.cfg. Error: %s" % error)
		return false
	return true


static func obtener_perfil(modo: String, base: String = "") -> Dictionary:
	var base_activa := base if not base.is_empty() else obtener_base(modo)
	var perfil := {
		"mostrar_vida": true,
		"mostrar_eterium": true,
		"mostrar_hora": modo != MODO_2D_LATERAL,
		"mostrar_dinero": false,
		"mostrar_dash": true,
		"mostrar_stamina": false,
		"modo_terror": false,
		"mostrar_marcadores": true,
	}
	if base_activa == BASE_MINIMA:
		perfil["mostrar_eterium"] = false
		perfil["mostrar_hora"] = false
		perfil["mostrar_dinero"] = false
		perfil["mostrar_dash"] = false
	if modo == MODO_3D_TERROR:
		perfil["modo_terror"] = true
		perfil["mostrar_eterium"] = false
		perfil["mostrar_stamina"] = true
		perfil["mostrar_dash"] = false
		perfil["mostrar_hora"] = false
		perfil["mostrar_dinero"] = false
	return perfil


static func _modo_valido(modo: String) -> bool:
	return modo in [MODO_2D_DIRECCIONES, MODO_2D_LATERAL, MODO_3D_NORMAL, MODO_3D_TERROR]


static func _base_valida(modo: String, base: String) -> bool:
	if not _modo_valido(modo):
		return false
	for opcion in obtener_bases(modo):
		if str(opcion.get("id", "")) == base:
			return true
	return false
