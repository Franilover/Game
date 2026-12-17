extends RefCounted
class_name AdminAdventureTravelController

## Controla los viajes de aventura iniciados desde Admin.
## Conserva la lógica de retorno y transición fuera del panel visual.

const STORY_CATALOG: Script = preload("res://scripts/ui/story/story_catalog.gd")

var _zone_manager: Node
var _estado_aventuras: Label
var _cerrar_interfaz: Callable
var _mostrar_error: Callable
var _viaje_en_curso := false


func configurar(
	zone_manager: Node,
	estado_aventuras: Label,
	cerrar_interfaz: Callable,
	mostrar_error: Callable
) -> void:
	_zone_manager = zone_manager
	_estado_aventuras = estado_aventuras
	_cerrar_interfaz = cerrar_interfaz
	_mostrar_error = mostrar_error


func _obtener_arbol() -> SceneTree:
	if not is_instance_valid(_zone_manager):
		return null
	return _zone_manager.get_tree()


func iniciar_aventura(destino: String) -> void:
	if not GarliaAuth.es_admin():
		return
	if _viaje_en_curso:
		return
	if destino.begins_with("omnisia:"):
		var capitulo_id := destino.trim_prefix("omnisia:")
		var capitulo: Dictionary = STORY_CATALOG.obtener_historia(capitulo_id)
		if capitulo.is_empty() or str(capitulo.get("historia_padre", "")) != "omnisia":
			_estado_aventuras.text = "El capítulo de Omnisia no existe en el catálogo compartido."
			return
		GameState.world_state.flags["omnisia_capitulo_seleccionado"] = capitulo_id
		destino = "omnisia"
	if not is_instance_valid(_zone_manager):
		_estado_aventuras.text = "No se encontró ZoneManager."
		return
	_viaje_en_curso = true

	# Salir de una expedición o sesión 3D previa antes de capturar el retorno.
	# Así no se deja al jugador 2D oculto ni se intenta recargar una expedición
	# como si fuera una zona base.
	if _zone_manager.has_method("normalizar_origen_aventura_admin"):
		var origen_normalizado: bool = await _zone_manager.call("normalizar_origen_aventura_admin")
		if not origen_normalizado:
			_estado_aventuras.text = "No se pudo preparar la zona actual para el viaje."
			_viaje_en_curso = false
			return

	# Capturar primero el origen. Si falla, el panel permanece abierto y el
	# administrador puede leer el motivo sin perder el contexto.
	if not _zone_manager.has_method("preparar_retorno_aventura_admin") or not bool(_zone_manager.call("preparar_retorno_aventura_admin")):
		_estado_aventuras.text = "No se pudo guardar el lugar de retorno. No se inició el viaje."
		_viaje_en_curso = false
		return

	_cerrar_interfaz.call()
	var resultado: bool = false
	match destino:
		"desconocido_3d":
			resultado = bool(_zone_manager.call("entrar_exploracion_3d")) if _zone_manager.has_method("entrar_exploracion_3d") else false
		"bosque":
			if await asegurar_reino_base() and _zone_manager.has_method("iniciar_expedicion"):
				resultado = bool(await _zone_manager.call("iniciar_expedicion", "primera_expedicion"))
				if resultado:
					resultado = await esperar_tipo_zona("expedicion:bosque")
		"saltus":
			if await asegurar_reino_base() and _zone_manager.has_method("iniciar_expedicion_saltus"):
				resultado = bool(await _zone_manager.call("iniciar_expedicion_saltus"))
		"reserva_carmesi":
			resultado = bool(await _zone_manager.call("entrar_reserva_carmesi")) if _zone_manager.has_method("entrar_reserva_carmesi") else false
		"omnisia":
			resultado = bool(await _zone_manager.call("entrar_omnisia")) if _zone_manager.has_method("entrar_omnisia") else false
		"bosque_que_escucha":
			resultado = bool(_zone_manager.call("entrar_historia_bosque", false)) if _zone_manager.has_method("entrar_historia_bosque") else false
		"mundo_abierto":
			_zone_manager.call("entrar_mundo_abierto")
			resultado = await esperar_tipo_zona("mundo_abierto")
		"torres":
			_zone_manager.call("entrar_reino", "torres")
			resultado = await esperar_tipo_zona("reino_torres")
		"froslia":
			_zone_manager.call("entrar_reino", "froslia")
			resultado = await esperar_tipo_zona("reino:froslia")
		_:
			resultado = false

	_viaje_en_curso = false
	if resultado:
		return

	# Si el destino ya cambió pero su generador agotó el tiempo de espera,
	# conservar el retorno para que Admin nunca deje al personaje varado.
	var retorno_disponible := _zone_manager.has_method("puede_volver_aventura_admin") and bool(_zone_manager.call("puede_volver_aventura_admin"))
	if not retorno_disponible and _zone_manager.has_method("cancelar_retorno_aventura_admin"):
		_zone_manager.call("cancelar_retorno_aventura_admin")
	if retorno_disponible:
		_mostrar_error.call("La zona sigue cargando. Puedes esperar o regresar con Ctrl+M.")
	else:
		_mostrar_error.call("No se pudo iniciar '" + destino + "'. Revisa la consola para conocer el motivo.")


func esperar_tipo_zona(tipo_esperado: String) -> bool:
	# El cambio de tipo ocurre antes de que el primer mundo procedural termine
	# de preparar su runtime. No cerrar el viaje hasta que el generador esté listo.
	for _intento in range(600):
		if not is_instance_valid(_zone_manager):
			return false
		if str(_zone_manager.call("obtener_tipo_actual")) == tipo_esperado:
			var transicionando := bool(_zone_manager.call("esta_transicionando")) if _zone_manager.has_method("esta_transicionando") else false
			if not transicionando:
				var world_generator: Node = _zone_manager.call("obtener_world_generator") if _zone_manager.has_method("obtener_world_generator") else null
				if is_instance_valid(world_generator) and world_generator.has_method("is_world_ready"):
					if not bool(world_generator.call("is_world_ready")):
						await _obtener_arbol().process_frame
						continue
				return true
		await _obtener_arbol().process_frame
	return false


func asegurar_reino_base() -> bool:
	if not is_instance_valid(_zone_manager):
		return false
	var tipo_actual := str(_zone_manager.call("obtener_tipo_actual"))
	if tipo_actual in ["reino_torres", "reino:froslia"]:
		return true
	if not _zone_manager.has_method("entrar_reino"):
		return false
	_zone_manager.call("entrar_reino", "torres")
	return await esperar_tipo_zona("reino_torres")