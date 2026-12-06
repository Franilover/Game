extends RefCounted
class_name UIBaseSettingsService

## Preferencias de interfaz y modo de experiencia. La geometría del HUD se
## resuelve desde la zona activa; no se elige manualmente en Configuración.

const CONFIG_PATH := "user://ui_bases.cfg"
const MODO_2D_DIRECCIONES := "2d_direcciones"
const MODO_2D_LATERAL := "2d_lateral"
const MODO_3D_NORMAL := "3d_normal"
const MODO_3D_TERROR := "3d_terror"
const EXPERIENCIA_ORIGINAL := "original"
const EXPERIENCIA_TERROR := "terror"
const CLAVE_EXPERIENCIA := "experiencia"
const CLAVE_BASE_INTERFAZ := "base_interfaz"
const CLAVE_MODO_ACTIVO_LEGACY := "modo_activo"
const BASE_ORIGINAL := "original"
const BASE_MINIMA := "minima"


static func obtener_modos() -> Array[Dictionary]:
	# Tipos de HUD detectados por contexto. No son opciones seleccionables.
	return [
		{"id": MODO_2D_DIRECCIONES, "nombre": "2D · Todas direcciones"},
		{"id": MODO_2D_LATERAL, "nombre": "2D · Lateral"},
		{"id": MODO_3D_NORMAL, "nombre": "3D · Normal"},
		{"id": MODO_3D_TERROR, "nombre": "3D · Terror"},
	]


static func obtener_experiencias() -> Array[Dictionary]:
	return [
		{"id": EXPERIENCIA_ORIGINAL, "nombre": "Original"},
		{"id": EXPERIENCIA_TERROR, "nombre": "Terror"},
	]


static func obtener_bases(_modo: String = "") -> Array[Dictionary]:
	return [
		{"id": BASE_ORIGINAL, "nombre": "Original"},
		{"id": BASE_MINIMA, "nombre": "Minimalista"},
	]


static func obtener_base_interfaz() -> String:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return BASE_ORIGINAL
	var base := str(config.get_value("bases", CLAVE_BASE_INTERFAZ, BASE_ORIGINAL))
	return base if base in [BASE_ORIGINAL, BASE_MINIMA] else BASE_ORIGINAL


static func establecer_base_interfaz(base: String) -> bool:
	if base not in [BASE_ORIGINAL, BASE_MINIMA]:
		push_warning("UIBaseSettings: base de interfaz desconocida.")
		return false
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("bases", CLAVE_BASE_INTERFAZ, base)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_warning("UIBaseSettings: no se pudo guardar la base de interfaz. Error: %s" % error)
		return false
	return true


## Compatibilidad con las llamadas antiguas; la base ahora es global y no por geometría.
static func obtener_base(_modo: String = "") -> String:
	return obtener_base_interfaz()


static func establecer_base(_modo: String, base: String) -> bool:
	return establecer_base_interfaz(base)


static func es_admin_actual() -> bool:
	var arbol := Engine.get_main_loop() as SceneTree
	if not is_instance_valid(arbol):
		return false
	var auth := arbol.root.get_node_or_null("GarliaAuth")
	return is_instance_valid(auth) and auth.has_method("es_admin") and bool(auth.call("es_admin"))


static func obtener_modo_experiencia() -> String:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return EXPERIENCIA_ORIGINAL
	var experiencia := str(config.get_value("bases", CLAVE_EXPERIENCIA, ""))
	if experiencia.is_empty():
		# Migración de la preferencia anterior: solo Terror era un modo global.
		var anterior := str(config.get_value("bases", CLAVE_MODO_ACTIVO_LEGACY, ""))
		experiencia = EXPERIENCIA_TERROR if anterior == MODO_3D_TERROR else EXPERIENCIA_ORIGINAL
	return experiencia if experiencia in [EXPERIENCIA_ORIGINAL, EXPERIENCIA_TERROR] else EXPERIENCIA_ORIGINAL


static func establecer_modo_experiencia(experiencia: String) -> bool:
	if not es_admin_actual():
		push_warning("UIBaseSettings: solo una cuenta Admin puede cambiar el modo de experiencia.")
		return false
	if experiencia not in [EXPERIENCIA_ORIGINAL, EXPERIENCIA_TERROR]:
		push_warning("UIBaseSettings: modo de experiencia desconocido.")
		return false
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("bases", CLAVE_EXPERIENCIA, experiencia)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_warning("UIBaseSettings: no se pudo guardar el modo de experiencia. Error: %s" % error)
		return false
	return true


## Devuelve la geometría de HUD apropiada para la zona actualmente cargada.
## La experiencia Terror solo altera las reglas al entrar en una sesión 3D.
static func resolver_modo_presentacion(tipo_zona: String, hay_jugador_3d: bool, experiencia: String) -> String:
	if hay_jugador_3d:
		return MODO_3D_TERROR if experiencia == EXPERIENCIA_TERROR else MODO_3D_NORMAL
	if tipo_zona == "expedicion:saltus":
		return MODO_2D_LATERAL
	return MODO_2D_DIRECCIONES


static func obtener_modo_presentacion_actual() -> String:
	var arbol := Engine.get_main_loop() as SceneTree
	if not is_instance_valid(arbol):
		return MODO_2D_DIRECCIONES
	var escena := arbol.current_scene
	var hay_jugador_3d := false
	for jugador in arbol.get_nodes_in_group("first_person_player"):
		if is_instance_valid(jugador) and is_instance_valid(escena) and escena.is_ancestor_of(jugador):
			hay_jugador_3d = true
			break
	var tipo_zona := ""
	var gestor := arbol.get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor) and gestor.has_method("obtener_tipo_actual"):
		tipo_zona = str(gestor.call("obtener_tipo_actual"))
	return resolver_modo_presentacion(tipo_zona, hay_jugador_3d, obtener_modo_experiencia())


## Alias de compatibilidad: ahora devuelve el tipo de HUD resuelto por contexto.
static func obtener_modo_activo() -> String:
	return obtener_modo_presentacion_actual()


static func obtener_perfil(modo: String, base: String = "") -> Dictionary:
	var base_activa := base if not base.is_empty() else obtener_base_interfaz()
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


static func _base_valida(_modo: String, base: String) -> bool:
	return base in [BASE_ORIGINAL, BASE_MINIMA]
