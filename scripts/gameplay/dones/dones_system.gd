extends Node
class_name DonesSystemService

const SELECTOR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_selector.gd")
const QUICKBAR_SCRIPT: Script = preload("res://scripts/ui/dones/dones_quickbar.gd")
const DON_VISUAL_SCRIPT: Script = preload("res://scripts/gameplay/dones/don_visual_effect.gd")
## Orquestador del runtime de Dones.
## El catálogo y el progreso proceden de Supabase; el estado temporal vive en el save local.

signal catalogo_actualizado
signal estado_actualizado
signal tipo_cambiado(tipo_id: String)
signal categoria_cambiada(categoria_id: String)
signal don_activado(don_id: String)
signal don_interrumpido(don_id: String, motivo: String)
signal feedback(mensaje: String)
signal selector_tipos_solicitado
signal selector_general_solicitado

const DONES_UI_TEMPORALMENTE_DESACTIVADOS := true
const EFECTO_DANIO := "danio_directo"
const EFECTO_CURACION := "curacion_directa"
const EFECTO_RESTAURAR := "restaurar_eterium"

var _repository: DonesRepositoryService = null
var _player: Player = null
var _personaje_instancia_id: String = ""
var _catalogo_cargado: bool = false
var _catalogo: Dictionary = {}
var _aprendizaje: Array[Dictionary] = []
var _asignaciones: Array[Dictionary] = []
var _tipo_activo_id: String = "elementales"
var _categoria_activa_id: String = ""
var _cooldowns_fin: Dictionary = {}
var _efectos_temporales: Array[Dictionary] = []
var _mantenimiento_temporal: float = 0.0
var _comportamientos: Dictionary = {}
var _canalizacion: Dictionary = {}
var _preparacion: Dictionary = {}
var _objetivo_pendiente: Dictionary = {}
var _ultima_posicion_jugador: Vector2 = Vector2.ZERO

var _debug_performance_node: Node = null

func _ready() -> void:
	# Los comportamientos base no dependen de Supabase: deben existir incluso
	# si el repositorio tarda en inicializarse o no está disponible.
	_registrar_efectos_base()
	_repository = get_node_or_null("/root/DonesRepository") as DonesRepositoryService
	if _repository == null:
		push_error("DonesSystem: DonesRepository no está disponible.")
		return
	if not _repository.catalogo_cargado.is_connected(_al_catalogo_cargado):
		_repository.catalogo_cargado.connect(_al_catalogo_cargado)
	if not _repository.estado_personaje_cargado.is_connected(_al_estado_personaje_cargado):
		_repository.estado_personaje_cargado.connect(_al_estado_personaje_cargado)
	if not _repository.error_repositorio.is_connected(_al_error_repositorio):
		_repository.error_repositorio.connect(_al_error_repositorio)
	_cargar_cooldowns_locales()
	call_deferred("_montar_interfaz_runtime")


func _montar_interfaz_runtime() -> void:
	if DONES_UI_TEMPORALMENTE_DESACTIVADOS:
		return
	if not is_inside_tree():
		return
	var selector := SELECTOR_SCRIPT.new() as DonesSelectorView
	selector.name = "SelectorDones"
	get_tree().root.add_child(selector)
	selector.configurar(self)
	var quickbar := QUICKBAR_SCRIPT.new() as DonesQuickbarView
	quickbar.name = "BarraDones"
	get_tree().root.add_child(quickbar)
	quickbar.configurar(self)


func configurar_jugador(jugador: Player) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return
	if _player == jugador and _personaje_instancia_id == GameState.obtener_personaje_instancia_id():
		return
	_cancelar_canalizacion("cambio_personaje")
	_player = jugador
	_cooldowns_fin.clear()
	_cargar_cooldowns_locales()
	_ultima_posicion_jugador = jugador.global_position
	_personaje_instancia_id = GameState.obtener_personaje_instancia_id()
	if _personaje_instancia_id.is_empty():
		feedback.emit("No se pudo identificar al personaje para cargar sus Dones.")
		return
	if _repository == null:
		_repository = get_node_or_null("/root/DonesRepository") as DonesRepositoryService
	if _repository == null:
		return
	var personaje: Dictionary = GameState.obtener_configuracion_personaje()
	var especie_variant: Variant = personaje.get("especie", {})
	var especie_id := ""
	if especie_variant is Dictionary:
		especie_id = str((especie_variant as Dictionary).get("id", (especie_variant as Dictionary).get("clave", "")))
	_repository.registrar_personaje(
		_personaje_instancia_id,
		str(personaje.get("nombre", jugador.personaje_nombre)),
		especie_id
	)


func _process(delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	_procesar_frame(delta)
	_registrar_medicion_rendimiento("DonesSystem/Process", inicio_usec)


func _procesar_frame(delta: float) -> void:
	_mantenimiento_temporal += delta
	if _mantenimiento_temporal >= 0.25:
		_mantenimiento_temporal = 0.0
		_limpiar_efectos_temporales()
	if not _objetivo_pendiente.is_empty():
		_procesar_objetivo_pendiente(delta)
		return
	if not _preparacion.is_empty():
		_procesar_preparacion(delta)
		return
	if _canalizacion.is_empty():
		return
	if not is_instance_valid(_player) or not _player.is_alive:
		_cancelar_canalizacion("jugador_no_disponible")
		return
	var interrupciones: Dictionary = _canalizacion.get("interrupciones", {})
	if not Input.is_physical_key_pressed(KEY_1) and bool(interrupciones.get("cancelacion_manual", true)):
		_cancelar_canalizacion("cancelacion_manual")
		return
	if bool(interrupciones.get("movimiento", false)):
		if _player.global_position.distance_squared_to(_ultima_posicion_jugador) > 1.0:
			_cancelar_canalizacion("movimiento")
			return
	_ultima_posicion_jugador = _player.global_position
	var objetivo: Node = _obtener_objetivo_canalizacion()
	if bool(interrupciones.get("objetivo_perdido", false)) and bool(_canalizacion.get("requiere_objetivo", false)) and not is_instance_valid(objetivo):
		_cancelar_canalizacion("objetivo_perdido")
		return
	var elapsed := float(_canalizacion.get("tiempo_acumulado", 0.0)) + maxf(delta, 0.0)
	_canalizacion["tiempo_acumulado"] = elapsed
	var intervalo := maxf(float(_canalizacion.get("intervalo_s", 0.5)), 0.05)
	var siguiente := float(_canalizacion.get("siguiente_pulso_s", intervalo))
	var duracion_maxima := maxf(float(_canalizacion.get("duracion_maxima_s", 0.0)), 0.0)
	while elapsed >= siguiente and not _canalizacion.is_empty() and (duracion_maxima <= 0.0 or siguiente <= duracion_maxima):
		if not _ejecutar_pulso_canalizado(objetivo):
			return
		if _canalizacion.is_empty():
			return
		siguiente += intervalo
		_canalizacion["siguiente_pulso_s"] = siguiente
	if not _canalizacion.is_empty() and duracion_maxima > 0.0 and elapsed >= duracion_maxima:
		if int(_canalizacion.get("pulsos_completados", 0)) > 0:
			_finalizar_canalizacion()
		else:
			_cancelar_canalizacion("duracion_agotada")



func _input(event: InputEvent) -> void:
	if DONES_UI_TEMPORALMENTE_DESACTIVADOS:
		if event is InputEventKey:
			var tecla_dones := event as InputEventKey
			var codigo_dones := tecla_dones.physical_keycode if tecla_dones.physical_keycode != KEY_NONE else tecla_dones.keycode
			if tecla_dones.pressed and not tecla_dones.echo and codigo_dones in [KEY_1, KEY_2, KEY_3, KEY_R]:
				get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	var tecla := event as InputEventKey
	if not tecla.pressed or tecla.echo:
		return

	# El selector de manos tiene prioridad sobre la tecla de activación del Don.
	for hud in get_tree().get_nodes_in_group("hud"):
		if is_instance_valid(hud) and hud.has_method("esta_selector_mano_abierto") and bool(hud.call("esta_selector_mano_abierto")):
			return

	# La tecla 1 activa el único Don equipado. Se lee el evento físico para
	# evitar que otro controlador consuma la acción antes que este autoload.
	if tecla.physical_keycode == KEY_1 or tecla.keycode == KEY_1:
		if _hay_modal_visible():
			return
		_manejar_tecla_don()
		get_viewport().set_input_as_handled()
		return

	if _hay_modal_visible():
		return
	if tecla.keycode == KEY_ESCAPE:
		interrumpir("cancelacion_manual")
		get_viewport().set_input_as_handled()
	elif tecla.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _preparacion.is_empty():
		_confirmar_preparacion()
		get_viewport().set_input_as_handled()


func _hay_modal_visible() -> bool:
	for modal in get_tree().get_nodes_in_group("modal_ui"):
		if not is_instance_valid(modal) or modal.is_queued_for_deletion():
			continue
		if modal is CanvasItem and (modal as CanvasItem).is_visible_in_tree():
			return true
		# CanvasLayer no hereda CanvasItem y algunos sistemas mantienen su capa
		# visible aunque el panel interior esté oculto. Comprobar controles reales.
		if modal is CanvasLayer:
			var controles := (modal as CanvasLayer).find_children("*", "Control", true, false)
			for control in controles:
				if control is Control and (control as Control).is_visible_in_tree():
					return true
	return false

func _manejar_tecla_don() -> void:
	if obtener_don_equipado().is_empty():
		abrir_selector_general()
		return
	if not is_instance_valid(_player):
		feedback.emit("No hay un personaje activo para ejecutar Dones.")
		return
	if not _catalogo_cargado:
		feedback.emit("El catálogo de Dones todavía se está cargando.")
		return
	ejecutar_don_equipado()




func _procesar_objetivo_pendiente(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.is_alive:
		_cancelar_objetivo_pendiente("jugador_no_disponible")
		return
	var interrupciones: Dictionary = _objetivo_pendiente.get("interrupciones", {})
	if bool(interrupciones.get("movimiento", false)) and _player.global_position.distance_squared_to(_ultima_posicion_jugador) > 1.0:
		_cancelar_objetivo_pendiente("movimiento")
		return
	_ultima_posicion_jugador = _player.global_position
	var transcurrido := float(_objetivo_pendiente.get("tiempo", 0.0)) + maxf(delta, 0.0)
	_objetivo_pendiente["tiempo"] = transcurrido
	if transcurrido >= 15.0:
		_cancelar_objetivo_pendiente("tiempo_agotado")


func _procesar_preparacion(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.is_alive:
		_cancelar_preparacion("jugador_no_disponible")
		return
	var interrupciones: Dictionary = _preparacion.get("interrupciones", {})
	if bool(interrupciones.get("movimiento", false)) and _player.global_position.distance_squared_to(_ultima_posicion_jugador) > 1.0:
		_cancelar_preparacion("movimiento")
		return
	_ultima_posicion_jugador = _player.global_position
	var objetivo := _obtener_objetivo_preparado()
	if bool(_preparacion.get("requiere_objetivo", false)) and not is_instance_valid(objetivo):
		if bool(interrupciones.get("objetivo_perdido", true)):
			_cancelar_preparacion("objetivo_perdido")
			return
	var motivo := _evaluar_condiciones(_preparacion.get("don", {}).get("condiciones", {}), objetivo)
	if not motivo.is_empty() and bool(interrupciones.get("condiciones_perdidas", true)):
		_cancelar_preparacion("condiciones_perdidas")
		feedback.emit(motivo)
		return
	var transcurrido := float(_preparacion.get("tiempo", 0.0)) + maxf(delta, 0.0)
	_preparacion["tiempo"] = transcurrido
	var activacion: Dictionary = _preparacion.get("don", {}).get("activacion", {})
	if transcurrido >= maxf(float(activacion.get("confirmacion_timeout_s", 15.0)), 1.0):
		_cancelar_preparacion("tiempo_agotado")


func seleccionar_objetivo_manual() -> bool:
	if _objetivo_pendiente.is_empty() or not is_instance_valid(_player):
		return false
	var camera := get_viewport().get_camera_2d()
	var posicion := camera.get_global_mouse_position() if camera != null else get_viewport().get_mouse_position()
	var mejor: Entity = null
	var distancia_mejor := 30.0
	for candidato in get_tree().get_nodes_in_group("damageable"):
		if not candidato is Entity or candidato is Player or candidato is Garumi:
			continue
		var entidad := candidato as Entity
		if not is_instance_valid(entidad) or not entidad.is_alive:
			continue
		var distancia := posicion.distance_to(entidad.global_position)
		if distancia <= distancia_mejor:
			mejor = entidad
			distancia_mejor = distancia
	if mejor == null:
		feedback.emit("No hay un objetivo válido en ese punto.")
		return false
	var don: Dictionary = _objetivo_pendiente.get("don", {}).duplicate(true)
	var espacio := int(_objetivo_pendiente.get("espacio", 1))
	var efectos := _copiar_array_diccionarios(_objetivo_pendiente.get("efectos", []))
	_objetivo_pendiente.clear()
	_ejecutar_don_resuelto(don, mejor, espacio, efectos, true)
	return true


func tiene_objetivo_pendiente() -> bool:
	return not _objetivo_pendiente.is_empty()


func tiene_personaje_activo() -> bool:
	return is_instance_valid(_player) and not _personaje_instancia_id.is_empty()


func _confirmar_preparacion() -> void:
	if _preparacion.is_empty():
		return
	var don: Dictionary = _preparacion.get("don", {}).duplicate(true)
	var efectos: Array[Dictionary] = _copiar_array_diccionarios(_preparacion.get("efectos", []))
	var objetivo := _obtener_objetivo_preparado()
	if bool(_preparacion.get("requiere_objetivo", false)) and not is_instance_valid(objetivo):
		feedback.emit("El objetivo preparado ya no está disponible.")
		_cancelar_preparacion("objetivo_perdido")
		return
	_preparacion.clear()
	_ejecutar_accion_inmediata(don, objetivo, efectos, true)


func _preparar_don(
	don: Dictionary,
	objetivo: Node,
	efectos_override: Array[Dictionary] = [],
	usar_override: bool = false
) -> bool:
	var efectos := efectos_override if usar_override else _obtener_composicion(str(don.get("id", "")))
	if not _validar_efectos(efectos, don, objetivo):
		return false
	if not _validar_objetivo_efectos(efectos, objetivo):
		return false
	var motivo := _evaluar_condiciones(don.get("condiciones", {}), objetivo)
	if not motivo.is_empty():
		feedback.emit(motivo)
		return false
	_preparacion = {
		"don": don.duplicate(true),
		"efectos": efectos,
		"objetivo_ref": weakref(objetivo) if is_instance_valid(objetivo) else null,
		"requiere_objetivo": _requiere_objetivo(efectos),
		"interrupciones": (don.get("interrupciones", {}) as Dictionary).duplicate(true),
		"tiempo": 0.0
	}
	_ultima_posicion_jugador = _player.global_position
	feedback.emit("Don preparado. Pulsa Enter para confirmar o Esc para cancelar.")
	return true


func _obtener_objetivo_preparado() -> Node:
	var referencia: Variant = _preparacion.get("objetivo_ref")
	if referencia is WeakRef:
		return (referencia as WeakRef).get_ref() as Node
	return null


func _cancelar_preparacion(motivo: String) -> void:
	if _preparacion.is_empty():
		return
	var don: Dictionary = _preparacion.get("don", {})
	don_interrumpido.emit(str(don.get("id", "")), motivo)
	_preparacion.clear()


func _cancelar_objetivo_pendiente(motivo: String) -> void:
	if _objetivo_pendiente.is_empty():
		return
	var don: Dictionary = _objetivo_pendiente.get("don", {})
	don_interrumpido.emit(str(don.get("id", "")), motivo)
	_objetivo_pendiente.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		cancelar_canalizacion()
		limpiar_efectos_temporales()
		limpiar_efectos_temporales()


func _registrar_efectos_base() -> void:
	_comportamientos[EFECTO_DANIO] = Callable(self, "_efecto_danio_directo")
	_comportamientos[EFECTO_CURACION] = Callable(self, "_efecto_curacion_directa")
	_comportamientos[EFECTO_RESTAURAR] = Callable(self, "_efecto_restaurar_eterium")
	_comportamientos["escudo_temporal"] = Callable(self, "_efecto_escudo_temporal")


func registrar_comportamiento_especial(clave: String, callback: Callable) -> bool:
	var id := clave.strip_edges()
	if id.is_empty() or not callback.is_valid():
		return false
	var permitido := false
	for entrada in obtener_comportamientos_especiales():
		if str(entrada.get("id", "")) == id:
			permitido = true
			break
	if not permitido:
		return false
	_comportamientos["especial:" + id] = callback
	return true


func obtener_comportamientos_especiales() -> Array[Dictionary]:
	return _copiar_array_diccionarios(_catalogo.get("especiales", []))


func obtener_catalogo() -> Dictionary:
	return _catalogo.duplicate(true)


func obtener_tipos() -> Array[Dictionary]:
	return _copiar_array_diccionarios(_catalogo.get("tipos", []))


func obtener_categorias(tipo_id: String = "") -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for categoria in _copiar_array_diccionarios(_catalogo.get("categorias", [])):
		if tipo_id.is_empty() or str(categoria.get("tipo_id", "")) == tipo_id:
			resultado.append(categoria)
	return resultado


func obtener_dones(categoria_id: String = "") -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for don in _copiar_array_diccionarios(_catalogo.get("dones", [])):
		if categoria_id.is_empty() or str(don.get("categoria_id", "")) == categoria_id:
			resultado.append(don)
	return resultado


func puede_recibir_entrada() -> bool:
	return not DONES_UI_TEMPORALMENTE_DESACTIVADOS and is_instance_valid(_player) and _catalogo_cargado


func abrir_selector_tipos() -> void:
	selector_tipos_solicitado.emit()


func abrir_selector_general() -> void:
	selector_general_solicitado.emit()


func abrir_selector_espacio(_espacio: int = 1) -> void:
	abrir_selector_general()


func cambiar_siguiente_categoria() -> bool:
	var categorias := obtener_categorias(_tipo_activo_id)
	if categorias.is_empty():
		return false
	var indice_actual := 0
	for indice in range(categorias.size()):
		if str(categorias[indice].get("id", "")) == _categoria_activa_id:
			indice_actual = indice
			break
	var siguiente := (indice_actual + 1) % categorias.size()
	return cambiar_categoria(str(categorias[siguiente].get("id", "")))


func obtener_tipo_activo() -> String:
	return _tipo_activo_id


func obtener_categoria_activa() -> String:
	return _categoria_activa_id


func cambiar_tipo(tipo_id: String) -> bool:
	var encontrado := false
	for tipo in obtener_tipos():
		if str(tipo.get("id", "")) == tipo_id:
			encontrado = true
			break
	if not encontrado:
		return false
	interrumpir("cambio_tipo")
	_tipo_activo_id = tipo_id
	_categoria_activa_id = ""
	var categorias := obtener_categorias(tipo_id)
	if not categorias.is_empty():
		_categoria_activa_id = str(categorias[0].get("id", ""))
	tipo_cambiado.emit(_tipo_activo_id)
	categoria_cambiada.emit(_categoria_activa_id)
	estado_actualizado.emit()
	return true


func cambiar_categoria(categoria_id: String) -> bool:
	var pertenece := false
	for categoria in obtener_categorias(_tipo_activo_id):
		if str(categoria.get("id", "")) == categoria_id:
			pertenece = true
			break
	if not pertenece:
		return false
	interrumpir("cambio_categoria")
	_categoria_activa_id = categoria_id
	categoria_cambiada.emit(categoria_id)
	estado_actualizado.emit()
	return true


func obtener_don_equipado() -> Dictionary:
	for asignacion in _asignaciones:
		var don_id := str(asignacion.get("don_id", ""))
		if not don_id.is_empty():
			return _buscar_don(don_id)
	return {}


func obtener_don_en_espacio(espacio: int) -> Dictionary:
	return obtener_don_equipado() if espacio == 1 else {}


func don_equipado_pertenece_al_tipo_activo() -> bool:
	var don := obtener_don_equipado()
	if don.is_empty():
		return false
	var categoria_id := str(don.get("categoria_id", ""))
	for categoria in obtener_categorias(_tipo_activo_id):
		if str(categoria.get("id", "")) == categoria_id:
			return true
	return false


func esta_aprendido(don_id: String) -> bool:
	for entrada in _aprendizaje:
		if str(entrada.get("don_id", "")) == don_id and str(entrada.get("estado", "")) == "aprendido":
			return true
	return false


func asignar_don(don_id: String = "") -> void:
	if _repository == null or _personaje_instancia_id.is_empty():
		feedback.emit("No se pudo guardar el Don equipado.")
		return
	if not don_id.is_empty():
		if not esta_aprendido(don_id):
			feedback.emit("Solo puedes equipar Dones aprendidos.")
			return
		var don := _buscar_don(don_id)
		if don.is_empty() or str(don.get("estado", "")) != "publicado":
			feedback.emit("Este Don no está disponible para equipar.")
			return
	_repository.guardar_don_equipado(don_id)


func des_equipar_don() -> void:
	asignar_don("")


func asignar_espacio(_espacio: int, don_id: String = "") -> void:
	asignar_don(don_id)


func aprender(don_id: String) -> void:
	if _repository != null and not _personaje_instancia_id.is_empty():
		_repository.aprender_don(don_id)
	else:
		feedback.emit("No hay un personaje activo para aprender este Don.")


func admin_conceder(don_id: String, motivo: String = "") -> void:
	if _repository != null:
		_repository.admin_conceder(don_id, motivo)


func admin_retirar(don_id: String, motivo: String = "") -> void:
	if _repository != null:
		_repository.admin_retirar(don_id, motivo)


func obtener_cooldown_restante(don_id: String) -> float:
	var fin := float(_cooldowns_fin.get(don_id, 0.0))
	return maxf(fin - Time.get_unix_time_from_system(), 0.0)


func ejecutar_don_equipado(objetivo: Node = null) -> bool:
	if not _canalizacion.is_empty() or not _preparacion.is_empty() or not _objetivo_pendiente.is_empty():
		return false
	var don := obtener_don_equipado()
	if don.is_empty():
		feedback.emit("No tienes ningún Don equipado.")
		return false
	if not esta_aprendido(str(don.get("id", ""))):
		feedback.emit("Este Don no está aprendido por el personaje.")
		return false
	if not don_equipado_pertenece_al_tipo_activo():
		feedback.emit("Activa el tipo correspondiente para usar este Don.")
		return false
	if str(don.get("estado", "")) != "publicado":
		feedback.emit("Este Don no está disponible.")
		return false
	var restante := obtener_cooldown_restante(str(don.get("id", "")))
	if restante > 0.0:
		feedback.emit("Don en recuperación: %.1f s." % restante)
		return false
	var objetivos_variant: Variant = don.get("objetivos", {})
	var objetivos: Dictionary = objetivos_variant as Dictionary if objetivos_variant is Dictionary else {}
	var efectos_snapshot := _obtener_composicion(str(don.get("id", "")))
	if not is_instance_valid(objetivo) and str(objetivos.get("seleccion", "automatica")) in ["manual", "manual_confirmada"]:
		_objetivo_pendiente = {
			"espacio": 1,
			"don": don.duplicate(true),
			"efectos": efectos_snapshot,
			"interrupciones": (don.get("interrupciones", {}) as Dictionary).duplicate(true),
			"tiempo": 0.0
		}
		_ultima_posicion_jugador = _player.global_position
		feedback.emit("Selecciona un objetivo.")
		return true
	if not is_instance_valid(objetivo):
		objetivo = _resolver_objetivo(don)
	return _ejecutar_don_resuelto(don, objetivo, 1, efectos_snapshot, true)


func ejecutar_espacio(espacio: int, objetivo: Node = null) -> bool:
	return ejecutar_don_equipado(objetivo) if espacio == 1 else false


func _ejecutar_don_resuelto(
	don: Dictionary,
	objetivo: Node,
	espacio: int = 1,
	efectos_override: Array[Dictionary] = [],
	usar_override: bool = false
) -> bool:
	var restante := obtener_cooldown_restante(str(don.get("id", "")))
	if restante > 0.0:
		feedback.emit("Don en recuperación: %.1f s." % restante)
		return false
	var modalidad := str(don.get("modalidad", "instantanea"))
	if modalidad == "canalizada":
		return _iniciar_canalizacion(espacio, don, objetivo, efectos_override, usar_override)
	if modalidad == "preparada":
		return _preparar_don(don, objetivo, efectos_override, usar_override)
	return _ejecutar_accion_inmediata(don, objetivo, efectos_override, usar_override)


func _ejecutar_accion_inmediata(
	don: Dictionary,
	objetivo: Node,
	efectos_override: Array[Dictionary] = [],
	usar_override: bool = false
) -> bool:
	if not is_instance_valid(_player) or not _player.is_alive:
		return false
	var efectos := efectos_override if usar_override else _obtener_composicion(str(don.get("id", "")))
	if not _validar_efectos(efectos, don, objetivo):
		return false
	if not _validar_objetivo_efectos(efectos, objetivo):
		return false
	var condiciones: Dictionary = don.get("condiciones", {})
	var motivo := _evaluar_condiciones(condiciones, objetivo)
	if not motivo.is_empty():
		feedback.emit(motivo)
		return false
	var coste := _coste_accion_inmediata(don.get("coste", {}))
	if coste <= 0:
		feedback.emit("Este Don necesita un coste de Eterium mayor que cero.")
		return false
	if not _player.eterium.gastar(coste):
		feedback.emit("No tienes suficiente Eterium.")
		return false
	var aplicados := _aplicar_efectos(efectos, don, objetivo)
	if aplicados < 0:
		if coste > 0:
			_player.eterium.restaurar(coste)
		feedback.emit("La ejecución del Don se interrumpió.")
		return false
	if aplicados <= 0:
		if coste > 0:
			_player.eterium.restaurar(coste)
		feedback.emit("El Don no produjo ningún efecto.")
		return false
	_iniciar_cooldown(don)
	don_activado.emit(str(don.get("id", "")))
	return true


func _iniciar_canalizacion(
	espacio: int,
	don: Dictionary,
	objetivo: Node,
	efectos_override: Array[Dictionary] = [],
	usar_override: bool = false
) -> bool:
	var efectos := efectos_override if usar_override else _obtener_composicion(str(don.get("id", "")))
	if not _validar_efectos(efectos, don, objetivo):
		return false
	if not _validar_objetivo_efectos(efectos, objetivo):
		return false
	var activacion: Dictionary = don.get("activacion", {})
	var max_pulsos := maxi(int(activacion.get("max_pulsos", 1)), 1)
	var intervalo := maxf(float(activacion.get("intervalo_s", 0.5)), 0.05)
	var coste: Dictionary = don.get("coste", {})
	var modelo := str(coste.get("modelo", "total"))
	if modelo not in ["total", "por_pulso", "hibrido"]:
		feedback.emit("El modelo de coste de la canalización no es válido.")
		return false
	var total := maxi(int(coste.get("total", coste.get("eterium", 0))), 0)
	var inicial := maxi(int(coste.get("inicial", 0)), 0)
	var por_pulso := maxi(int(coste.get("por_pulso", 0)), 0)
	var coste_total_estimado := total if modelo == "total" else (por_pulso * max_pulsos if modelo == "por_pulso" else inicial + por_pulso * max_pulsos)
	if coste_total_estimado <= 0:
		feedback.emit("Este Don necesita un coste de Eterium mayor que cero.")
		return false
	var reservado := 0
	if modelo == "total":
		reservado = total
	elif modelo == "hibrido":
		reservado = inicial
	if reservado > 0 and not _player.eterium.gastar(reservado):
		feedback.emit("No tienes suficiente Eterium para iniciar el Don.")
		return false
	_canalizacion = {
		"espacio": espacio,
		"don": don.duplicate(true),
		"objetivo_ref": weakref(objetivo) if is_instance_valid(objetivo) else null,
		"requiere_objetivo": _requiere_objetivo(efectos),
		"efectos": efectos,
		"interrupciones": (don.get("interrupciones", {}) as Dictionary).duplicate(true),
		"modelo_coste": modelo,
		"total": total,
		"inicial": inicial,
		"por_pulso": por_pulso,
		"reserva_pendiente": reservado,
		"max_pulsos": max_pulsos,
		"pulsos_completados": 0,
		"intervalo_s": intervalo,
		"duracion_maxima_s": maxf(float(activacion.get("duracion_maxima_s", 0.0)), 0.0),
		"tiempo_acumulado": 0.0,
		"siguiente_pulso_s": intervalo,
		"primer_pulso_inmediato": bool(activacion.get("primer_pulso_inmediato", true))
	}
	_ultima_posicion_jugador = _player.global_position
	if bool(_canalizacion.get("primer_pulso_inmediato", true)):
		return _ejecutar_pulso_canalizado(objetivo)
	return true


func _ejecutar_pulso_canalizado(objetivo: Node) -> bool:
	if _canalizacion.is_empty():
		return false
	var don: Dictionary = _canalizacion.get("don", {})
	if bool(_canalizacion.get("requiere_objetivo", false)) and not is_instance_valid(objetivo):
		if bool((_canalizacion.get("interrupciones", {}) as Dictionary).get("objetivo_perdido", true)):
			_cancelar_canalizacion("objetivo_perdido")
			return false
		return true
	var motivo := _evaluar_condiciones(don.get("condiciones", {}), objetivo)
	if not motivo.is_empty():
		if bool((_canalizacion.get("interrupciones", {}) as Dictionary).get("condiciones_perdidas", true)):
			_cancelar_canalizacion("condiciones_perdidas")
			feedback.emit(motivo)
			return false
		return true
	var modelo := str(_canalizacion.get("modelo_coste", "total"))
	var coste_pulso := 0
	if modelo == "total":
		var total := int(_canalizacion.get("total", 0))
		var max_pulsos := int(_canalizacion.get("max_pulsos", 1))
		var indice := int(_canalizacion.get("pulsos_completados", 0))
		coste_pulso = _calcular_coste_pulso_total(total, max_pulsos, indice)
	elif modelo == "por_pulso":
		coste_pulso = int(_canalizacion.get("por_pulso", 0))
	elif modelo == "hibrido":
		coste_pulso = int(_canalizacion.get("por_pulso", 0))
	if modelo != "total" and coste_pulso > 0 and not _player.eterium.gastar(coste_pulso):
		_cancelar_canalizacion("eterium_insuficiente")
		feedback.emit("La canalización terminó por falta de Eterium.")
		return false
	var aplicados := _aplicar_efectos(_canalizacion.get("efectos", []), don, objetivo)
	if aplicados <= 0:
		_cancelar_canalizacion("efecto_fallido")
		feedback.emit("La canalización fue interrumpida.")
		return false
	if modelo == "total":
		_canalizacion["reserva_pendiente"] = maxi(int(_canalizacion.get("reserva_pendiente", 0)) - coste_pulso, 0)
	elif modelo == "hibrido":
		_canalizacion["reserva_pendiente"] = 0
	_canalizacion["pulsos_completados"] = int(_canalizacion.get("pulsos_completados", 0)) + 1
	if int(_canalizacion["pulsos_completados"]) >= int(_canalizacion.get("max_pulsos", 1)):
		_finalizar_canalizacion()
	return true


func interrumpir(motivo: String) -> void:
	if not _canalizacion.is_empty():
		var interrupciones_canal: Dictionary = _canalizacion.get("interrupciones", {})
		if bool(interrupciones_canal.get(motivo, false)):
			_cancelar_canalizacion(motivo)
	if not _preparacion.is_empty():
		var interrupciones_preparacion: Dictionary = _preparacion.get("interrupciones", {})
		if bool(interrupciones_preparacion.get(motivo, false)):
			_cancelar_preparacion(motivo)
	if not _objetivo_pendiente.is_empty():
		var interrupciones_objetivo: Dictionary = _objetivo_pendiente.get("interrupciones", {})
		if bool(interrupciones_objetivo.get(motivo, false)):
			_cancelar_objetivo_pendiente(motivo)


func cancelar_canalizacion() -> void:
	_cancelar_canalizacion("cancelacion_manual")
	_cancelar_preparacion("cancelacion_manual")
	_cancelar_objetivo_pendiente("cancelacion_manual")


func _cancelar_canalizacion(motivo: String) -> void:
	if _canalizacion.is_empty():
		return
	var don: Dictionary = _canalizacion.get("don", {})
	var reserva := maxi(int(_canalizacion.get("reserva_pendiente", 0)), 0)
	var pulsos := int(_canalizacion.get("pulsos_completados", 0))
	if reserva > 0 and is_instance_valid(_player):
		_player.eterium.restaurar(reserva)
	if pulsos > 0:
		_iniciar_cooldown(don)
	don_interrumpido.emit(str(don.get("id", "")), motivo)
	_canalizacion.clear()


func _finalizar_canalizacion() -> void:
	if _canalizacion.is_empty():
		return
	var don: Dictionary = _canalizacion.get("don", {})
	var reserva := maxi(int(_canalizacion.get("reserva_pendiente", 0)), 0)
	if reserva > 0 and is_instance_valid(_player):
		_player.eterium.restaurar(reserva)
	_iniciar_cooldown(don)
	don_activado.emit(str(don.get("id", "")))
	_canalizacion.clear()


func _obtener_objetivo_canalizacion() -> Node:
	var referencia: Variant = _canalizacion.get("objetivo_ref")
	if referencia is WeakRef:
		return (referencia as WeakRef).get_ref() as Node
	return null


func _resolver_objetivo(don: Dictionary) -> Node:
	if not is_instance_valid(_player):
		return null
	var objetivos_variant: Variant = don.get("objetivos", {})
	var objetivos: Dictionary = objetivos_variant as Dictionary if objetivos_variant is Dictionary else {}
	var seleccion := str(objetivos.get("seleccion", "automatica"))
	if seleccion in ["manual", "manual_confirmada"]:
		return null
	if str(objetivos.get("tipo", "")) == "jugador":
		return _player
	var alcance := maxf(float(objetivos.get("alcance", 160.0)), 0.0)
	var modalidad := str(don.get("modalidad", "instantanea"))
	var mejor: Node = null
	var mejor_distancia := alcance
	for candidato in get_tree().get_nodes_in_group("damageable"):
		if not candidato is Entity or candidato == _player or candidato is Player or candidato is Garumi:
			continue
		var entidad := candidato as Entity
		if not is_instance_valid(entidad) or not entidad.is_alive or not entidad.is_inside_tree():
			continue
		var distancia := _player.global_position.distance_to(entidad.global_position)
		if distancia > mejor_distancia:
			continue
		if modalidad == "direccional":
			var direccion: Vector2 = _player.facing.normalized()
			var hacia := (entidad.global_position - _player.global_position).normalized()
			if direccion.dot(hacia) < float(objetivos.get("cono_minimo", 0.5)):
				continue
		mejor = entidad
		mejor_distancia = distancia
	return mejor


func _obtener_composicion(don_id: String) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for efecto in _copiar_array_diccionarios(_catalogo.get("composicion", [])):
		if str(efecto.get("don_id", "")) == don_id:
			resultado.append(efecto)
	resultado.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("orden", 0)) < int(b.get("orden", 0))
	)
	return resultado


func _obtener_comportamiento_especial(don: Dictionary) -> String:
	var valor: Variant = don.get("comportamiento_especial", null)
	if valor == null:
		return ""
	return str(valor).strip_edges()


func validar_composicion_publicable(efectos: Array[Dictionary], don: Dictionary) -> bool:
	if efectos.is_empty() and _obtener_comportamiento_especial(don).is_empty():
		return false
	for efecto in efectos:
		var clave := str(efecto.get("efecto_clave", "")).strip_edges()
		if clave.is_empty() or not _comportamientos.has(clave):
			return false
	var especial := _obtener_comportamiento_especial(don)
	return especial.is_empty() or _comportamientos.has("especial:" + especial)


func _validar_efectos(efectos: Array[Dictionary], don: Dictionary, _objetivo: Node) -> bool:
	# Reponer handlers base antes de validar: la disponibilidad de efectos no
	# debe depender del orden de inicialización de otros autoloads.
	_asegurar_efectos_base()
	if efectos.is_empty() and _obtener_comportamiento_especial(don).is_empty():
		feedback.emit("Este Don no tiene una composición de efectos cargada desde Supabase.")
		return false
	for efecto in efectos:
		var clave := str(efecto.get("efecto_clave", "")).strip_edges()
		var callback: Callable = _comportamientos.get(clave, Callable())
		if clave.is_empty() or not callback.is_valid():
			feedback.emit("El efecto '%s' todavía no tiene un comportamiento disponible en Godot." % (clave if not clave.is_empty() else "sin_clave"))
			return false
	var especial := _obtener_comportamiento_especial(don)
	if not especial.is_empty():
		var callback_especial: Callable = _comportamientos.get("especial:" + especial, Callable())
		if not callback_especial.is_valid():
			feedback.emit("El comportamiento especial '%s' no está registrado en Godot." % especial)
			return false
	return true


func _asegurar_efectos_base() -> void:
	for clave in [EFECTO_DANIO, EFECTO_CURACION, EFECTO_RESTAURAR, "escudo_temporal"]:
		var callback: Callable = _comportamientos.get(clave, Callable())
		if not callback.is_valid():
			_registrar_efectos_base()


func _validar_objetivo_efectos(efectos: Array[Dictionary], objetivo: Node) -> bool:
	if _requiere_objetivo(efectos) and not is_instance_valid(objetivo):
		feedback.emit("No hay un objetivo válido al alcance para este Don.")
		return false
	return true


func _aplicar_efectos(efectos: Array[Dictionary], don: Dictionary, objetivo: Node) -> int:
	var aplicados := 0
	for efecto in efectos:
		if not _aplicar_efecto(efecto, don, objetivo):
			return -1 if aplicados == 0 else aplicados
		aplicados += 1
	var especial := _obtener_comportamiento_especial(don)
	if not especial.is_empty():
		var callback: Callable = _comportamientos.get("especial:" + especial, Callable())
		if not callback.is_valid():
			return -1 if aplicados == 0 else aplicados
		var parametros_variant: Variant = don.get("activacion", {})
		var parametros: Dictionary = parametros_variant as Dictionary if parametros_variant is Dictionary else {}
		if not bool(callback.call(_player, objetivo, parametros, don)):
			return -1 if aplicados == 0 else aplicados
		aplicados += 1
	return aplicados


func _aplicar_efecto(efecto: Dictionary, don: Dictionary, objetivo: Node) -> bool:
	var clave := str(efecto.get("efecto_clave", ""))
	var callback: Callable = _comportamientos.get(clave, Callable())
	if not callback.is_valid():
		return false
	var parametros_variant: Variant = efecto.get("parametros", {})
	var parametros: Dictionary = parametros_variant as Dictionary if parametros_variant is Dictionary else {}
	var duracion_variant: Variant = efecto.get("duracion", {})
	if duracion_variant is Dictionary:
		parametros["duracion_segundos"] = float((duracion_variant as Dictionary).get("segundos", 0.0))
	var persistencia_variant: Variant = don.get("persistencia", {})
	if persistencia_variant is Dictionary:
		var persistencia: Dictionary = persistencia_variant as Dictionary
		parametros["politica"] = str(persistencia.get("politica", "reemplazar"))
		parametros["max_instancias"] = int(persistencia.get("max_instancias", 1))
		parametros["alcance"] = str(persistencia.get("alcance", "objetivo"))
	var objetivo_efecto := objetivo
	var destino_variant: Variant = efecto.get("objetivo", {})
	var destino: Dictionary = destino_variant as Dictionary if destino_variant is Dictionary else {}
	var tipo_destino := str(destino.get("tipo", "objetivo"))
	if tipo_destino == "jugador":
		objetivo_efecto = _player
	elif tipo_destino == "area":
		var centro := _player.global_position
		if str(destino.get("centro", "jugador")) == "objetivo":
			if not is_instance_valid(objetivo) or not objetivo is Node2D:
				return false
			centro = (objetivo as Node2D).global_position
		var objetivos_variant: Variant = don.get("objetivos", {})
		var objetivos_don: Dictionary = objetivos_variant as Dictionary if objetivos_variant is Dictionary else {}
		var radio := maxf(float(destino.get("radio", objetivos_don.get("radio", 96.0))), 0.0)
		var impactos := 0
		for entidad in _obtener_objetivos_area(centro, radio):
			if bool(callback.call(_player, entidad, parametros, don)):
				impactos += 1
		return impactos > 0
	elif not is_instance_valid(objetivo_efecto) and clave == EFECTO_CURACION:
		objetivo_efecto = _player
	var resultado: Variant = callback.call(_player, objetivo_efecto, parametros, don)
	return bool(resultado)


func _obtener_objetivos_area(centro: Vector2, radio: float) -> Array[Entity]:
	var resultado: Array[Entity] = []
	for candidato in get_tree().get_nodes_in_group("damageable"):
		if not candidato is Entity or candidato is Player or candidato is Garumi:
			continue
		var entidad := candidato as Entity
		if not is_instance_valid(entidad) or not entidad.is_alive or not entidad.is_inside_tree():
			continue
		if entidad.global_position.distance_to(centro) <= radio:
			resultado.append(entidad)
	return resultado


func _efecto_danio_directo(jugador: Player, objetivo: Node, parametros: Dictionary, don: Dictionary) -> bool:
	if not objetivo is Entity or not is_instance_valid(objetivo):
		return false
	var cantidad := maxi(int(parametros.get("cantidad", 0)), 0)
	if cantidad <= 0:
		return false
	var dano_real := CombatDamage.aplicar_y_obtener_danio(
		objetivo as Entity,
		cantidad,
		"don:" + str(don.get("clave", don.get("id", "desconocido"))),
		Callable(),
		jugador
	)
	if dano_real > 0 and str(don.get("clave", "")) == "elemental_brasa":
		_mostrar_visual_don(objetivo as Entity, "brasa", 1.35)
	return dano_real > 0


func _efecto_curacion_directa(_jugador: Player, objetivo: Node, parametros: Dictionary, _don: Dictionary) -> bool:
	if not is_instance_valid(objetivo) or not objetivo is Entity:
		return false
	var cantidad := maxi(int(parametros.get("cantidad", 0)), 0)
	if cantidad <= 0 or not (objetivo as Entity).is_alive:
		return false
	var antes := int((objetivo as Entity).health)
	(objetivo as Entity).heal(cantidad)
	var curacion_real := int((objetivo as Entity).health) > antes
	if curacion_real and str(_don.get("clave", "")) == "elemental_manantial":
		_mostrar_visual_don(objetivo as Entity, "manantial", 1.15)
	return curacion_real


func _efecto_restaurar_eterium(jugador: Player, _objetivo: Node, parametros: Dictionary, _don: Dictionary) -> bool:
	var cantidad := maxi(int(parametros.get("cantidad", 0)), 0)
	return cantidad > 0 and jugador.eterium.restaurar(cantidad)


func _efecto_escudo_temporal(_jugador: Player, objetivo: Node, parametros: Dictionary, don: Dictionary) -> bool:
	if not is_instance_valid(objetivo) or not objetivo is Entity or not (objetivo as Entity).is_alive:
		return false
	var duracion := maxf(float(parametros.get("duracion_segundos", 0.0)), 0.0)
	var reduccion := clampf(float(parametros.get("reduccion_porcentaje", 0.0)) / 100.0, 0.0, 0.9)
	if duracion <= 0.0 or reduccion <= 0.0:
		return false
	return _registrar_efecto_temporal(objetivo as Entity, don, reduccion, duracion, parametros)


func _registrar_efecto_temporal(
	objetivo: Entity,
	don: Dictionary,
	valor: float,
	duracion: float,
	parametros: Dictionary
) -> bool:
	var don_id := str(don.get("id", ""))
	var politica := str(parametros.get("politica", "reemplazar"))
	if politica == "stack":
		politica = "apilar"
	if politica not in ["reemplazar", "apilar", "refrescar_duracion", "coexistir"]:
		return false
	var alcance := str(parametros.get("alcance", "objetivo"))
	if alcance not in ["objetivo", "global"]:
		return false
	var max_instancias := clampi(int(parametros.get("max_instancias", 3 if politica in ["apilar", "coexistir"] else 1)), 1, 20)
	var objetivo_id := objetivo.get_instance_id() if alcance != "global" else 0
	var referencia_objetivo: Variant = weakref(objetivo) if alcance != "global" else null
	var coincidencias: Array[int] = []
	for indice in range(_efectos_temporales.size()):
		var instancia: Dictionary = _efectos_temporales[indice]
		if str(instancia.get("don_id", "")) != don_id:
			continue
		var alcance_existente := str(instancia.get("alcance", "objetivo"))
		var ref_variant: Variant = instancia.get("objetivo_ref")
		var existente: Object = (ref_variant as WeakRef).get_ref() if ref_variant is WeakRef else null
		if alcance == "global" or alcance_existente == "global" or existente == objetivo:
			coincidencias.append(indice)
	if politica == "reemplazar":
		for indice in range(coincidencias.size() - 1, -1, -1):
			_efectos_temporales.remove_at(coincidencias[indice])
	elif politica == "refrescar_duracion" and not coincidencias.is_empty():
		var indice_existente := coincidencias[0]
		_efectos_temporales[indice_existente]["fin"] = Time.get_unix_time_from_system() + duracion
		_efectos_temporales[indice_existente]["valor"] = valor
		_efectos_temporales[indice_existente]["objetivo_id"] = objetivo_id
		_efectos_temporales[indice_existente]["objetivo_ref"] = referencia_objetivo
		_efectos_temporales[indice_existente]["alcance"] = alcance
		if str(don.get("clave", "")) == "elemental_velo":
			_mostrar_visual_don(objetivo, "velo", duracion)
		return true
	elif politica in ["apilar", "coexistir"] and coincidencias.size() >= max_instancias:
		return false
	_efectos_temporales.append({
		"don_id": don_id,
		"objetivo_id": objetivo_id,
		"objetivo_ref": referencia_objetivo,
		"valor": valor,
		"fin": Time.get_unix_time_from_system() + duracion,
		"politica": politica,
		"alcance": alcance
	})
	if str(don.get("clave", "")) == "elemental_velo":
		_mostrar_visual_don(objetivo, "velo", duracion)
	return true


func _mostrar_visual_don(objetivo: Entity, tipo: String, duracion: float) -> void:
	if not is_instance_valid(objetivo) or not objetivo.is_inside_tree():
		return
	var nombre := "DonVisual_" + tipo
	var existente := objetivo.get_node_or_null(nombre) as Node2D
	if existente != null and existente.has_method("reiniciar"):
		existente.call("reiniciar", duracion)
		return
	var visual := DON_VISUAL_SCRIPT.new() as Node2D
	if visual == null:
		return
	visual.name = nombre
	objetivo.add_child(visual)
	visual.position = Vector2.ZERO
	visual.call("configurar", tipo, duracion)


func modificar_danio_recibido(objetivo: Entity, cantidad: int) -> int:
	if not is_instance_valid(objetivo) or cantidad <= 0 or _efectos_temporales.is_empty():
		return maxi(cantidad, 0)
	_limpiar_efectos_temporales()
	var reduccion_total := 0.0
	for instancia in _efectos_temporales:
		var alcance := str(instancia.get("alcance", "objetivo"))
		var ref_variant: Variant = instancia.get("objetivo_ref")
		var afectado: Object = (ref_variant as WeakRef).get_ref() if ref_variant is WeakRef else null
		if alcance == "global" or afectado == objetivo:
			reduccion_total += float(instancia.get("valor", 0.0))
	if reduccion_total <= 0.0:
		return cantidad
	var multiplicador := 1.0 - clampf(reduccion_total, 0.0, 0.9)
	return maxi(roundi(float(cantidad) * multiplicador), 0)


func _limpiar_efectos_temporales() -> void:
	var ahora := Time.get_unix_time_from_system()
	for indice in range(_efectos_temporales.size() - 1, -1, -1):
		var instancia: Dictionary = _efectos_temporales[indice]
		var alcance := str(instancia.get("alcance", "objetivo"))
		var ref_variant: Variant = instancia.get("objetivo_ref")
		var objetivo: Object = (ref_variant as WeakRef).get_ref() if ref_variant is WeakRef else null
		var objetivo_perdido := alcance != "global" and (objetivo == null or not is_instance_valid(objetivo))
		if objetivo_perdido or float(instancia.get("fin", 0.0)) <= ahora:
			_efectos_temporales.remove_at(indice)


func limpiar_efectos_temporales() -> void:
	_efectos_temporales.clear()


func _requiere_objetivo(efectos: Array[Dictionary]) -> bool:
	for efecto in efectos:
		if _requiere_objetivo_efecto(efecto):
			return true
	return false


func _requiere_objetivo_efecto(efecto: Dictionary) -> bool:
	var clave := str(efecto.get("efecto_clave", ""))
	var destino_variant: Variant = efecto.get("objetivo", {})
	if destino_variant is Dictionary:
		var destino: Dictionary = destino_variant as Dictionary
		var tipo := str(destino.get("tipo", "objetivo"))
		if tipo == "jugador":
			return false
		if tipo == "area":
			return str(destino.get("centro", "jugador")) == "objetivo"
	return clave == EFECTO_DANIO


func _evaluar_condiciones(condiciones_variant: Variant, objetivo: Node) -> String:
	if not condiciones_variant is Dictionary or (condiciones_variant as Dictionary).is_empty():
		return ""
	var condiciones := condiciones_variant as Dictionary
	var todos_variant: Variant = condiciones.get("todos", [])
	if todos_variant is Array:
		for condicion_variant in todos_variant as Array:
			if not _evaluar_condicion(condicion_variant, objetivo):
				return _motivo_condicion(condicion_variant)
	var alguno_variant: Variant = condiciones.get("alguno", [])
	if alguno_variant is Array and not (alguno_variant as Array).is_empty():
		var cumple := false
		for condicion_variant in alguno_variant as Array:
			if _evaluar_condicion(condicion_variant, objetivo):
				cumple = true
				break
		if not cumple:
			return "No se cumple ninguna de las condiciones alternativas."
	return ""


func _evaluar_condicion(condicion_variant: Variant, objetivo: Node) -> bool:
	if not condicion_variant is Dictionary:
		return false
	var condicion := condicion_variant as Dictionary
	var tipo := str(condicion.get("tipo", ""))
	var valor := float(condicion.get("valor", 0.0))
	match tipo:
		"eterium_minimo":
			return is_instance_valid(_player) and _player.eterium.mana() >= int(valor)
		"vida_minima":
			return is_instance_valid(_player) and _player.health >= int(valor)
		"objetivo_requerido":
			return is_instance_valid(objetivo)
		"distancia_maxima":
			return is_instance_valid(_player) and is_instance_valid(objetivo) and objetivo is Node2D and _player.global_position.distance_to((objetivo as Node2D).global_position) <= valor
		"jugador_vivo":
			return is_instance_valid(_player) and _player.is_alive
		_:
			return false


func _motivo_condicion(condicion_variant: Variant) -> String:
	if not condicion_variant is Dictionary:
		return "La configuración de condiciones no es válida."
	var tipo := str((condicion_variant as Dictionary).get("tipo", ""))
	match tipo:
		"eterium_minimo":
			return "Necesitas más Eterium."
		"vida_minima":
			return "Tu estado vital no cumple el requisito."
		"objetivo_requerido":
			return "Selecciona un objetivo válido."
		"distancia_maxima":
			return "El objetivo está demasiado lejos."
		"jugador_vivo":
			return "El personaje no puede ejecutar este Don ahora."
		_:
			return "Una condición del Don no se cumple o no está implementada."


func _calcular_coste_pulso_total(total: int, max_pulsos: int, indice: int) -> int:
	if total <= 0 or max_pulsos <= 0 or indice < 0 or indice >= max_pulsos:
		return 0
	var base := floori(float(total) / float(max_pulsos))
	var resto := total - base * max_pulsos
	return base + (1 if indice < resto else 0)


func _coste_accion_inmediata(coste_variant: Variant) -> int:
	if not coste_variant is Dictionary:
		return -1
	var coste := coste_variant as Dictionary
	var modelo := str(coste.get("modelo", "total"))
	match modelo:
		"total":
			return maxi(int(coste.get("total", coste.get("eterium", 0))), 0)
		"por_pulso":
			return maxi(int(coste.get("por_pulso", 0)), 0)
		"hibrido":
			return maxi(int(coste.get("inicial", 0)), 0) + maxi(int(coste.get("por_pulso", 0)), 0)
		_:
			return -1


func _iniciar_cooldown(don: Dictionary) -> void:
	var activacion_variant: Variant = don.get("activacion", {})
	var activacion: Dictionary = activacion_variant as Dictionary if activacion_variant is Dictionary else {}
	var duracion := maxf(float(activacion.get("cooldown_s", 0.0)), 0.0)
	if duracion <= 0.0:
		return
	var don_id := str(don.get("id", ""))
	if don_id.is_empty():
		return
	_cooldowns_fin[don_id] = Time.get_unix_time_from_system() + duracion
	_persistir_cooldowns_locales()
	estado_actualizado.emit()


func _cargar_cooldowns_locales() -> void:
	if not is_instance_valid(GameState):
		return
	var runtime_variant: Variant = GameState.world_state.flags.get("dones_runtime", {})
	if not runtime_variant is Dictionary:
		return
	var cooldowns_variant: Variant = (runtime_variant as Dictionary).get("cooldowns", {})
	if cooldowns_variant is Dictionary:
		_cooldowns_fin = (cooldowns_variant as Dictionary).duplicate(true)


func _persistir_cooldowns_locales() -> void:
	if not is_instance_valid(GameState):
		return
	GameState.world_state.flags["dones_runtime"] = {"cooldowns": _cooldowns_fin.duplicate(true)}
	GameState.solicitar_guardado_rapido_dominio()


func _buscar_don(don_id: String) -> Dictionary:
	for don in obtener_dones():
		if str(don.get("id", "")) == don_id:
			return don
	return {}


func _copiar_array_diccionarios(valor: Variant) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if not valor is Array:
		return resultado
	for entrada in valor as Array:
		if entrada is Dictionary:
			resultado.append((entrada as Dictionary).duplicate(true))
	return resultado


func _al_catalogo_cargado(catalogo: Dictionary) -> void:
	_catalogo = catalogo.duplicate(true)
	_catalogo_cargado = true
	var categorias := obtener_categorias(_tipo_activo_id)
	var categoria_activa_valida := false
	for categoria in categorias:
		if str(categoria.get("id", "")) == _categoria_activa_id:
			categoria_activa_valida = true
			break
	if not categoria_activa_valida:
		_categoria_activa_id = str(categorias[0].get("id", "")) if not categorias.is_empty() else ""
		categoria_cambiada.emit(_categoria_activa_id)
	if is_instance_valid(_player) and not _personaje_instancia_id.is_empty() and _repository != null:
		var personaje := GameState.obtener_configuracion_personaje()
		var especie_variant: Variant = personaje.get("especie", {})
		var especie_id := ""
		if especie_variant is Dictionary:
			especie_id = str((especie_variant as Dictionary).get("id", (especie_variant as Dictionary).get("clave", "")))
		_repository.registrar_personaje(
			_personaje_instancia_id,
			str(personaje.get("nombre", _player.personaje_nombre)),
			especie_id
		)
	catalogo_actualizado.emit()
	estado_actualizado.emit()


func _al_estado_personaje_cargado(
	identidad: String,
	aprendizaje: Array,
	asignaciones: Array
) -> void:
	if identidad != _personaje_instancia_id:
		return
	_aprendizaje.clear()
	_asignaciones.clear()
	for entrada in aprendizaje:
		if entrada is Dictionary:
			_aprendizaje.append((entrada as Dictionary).duplicate(true))
	for entrada in asignaciones:
		if entrada is Dictionary:
			_asignaciones.append((entrada as Dictionary).duplicate(true))
	estado_actualizado.emit()


func _al_error_repositorio(mensaje: String) -> void:
	feedback.emit(mensaje)



func _registrar_medicion_rendimiento(nombre: String, inicio_usec: int) -> void:
	if not is_instance_valid(_debug_performance_node):
		_debug_performance_node = get_node_or_null("/root/GarliaDebug")
	if not is_instance_valid(_debug_performance_node):
		return
	if not _debug_performance_node.has_method("rendimiento_acumular"):
		return
	_debug_performance_node.call(
		"rendimiento_acumular",
		nombre,
		float(Time.get_ticks_usec() - inicio_usec) / 1000.0
	)
