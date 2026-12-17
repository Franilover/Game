extends RefCounted
class_name ExpeditionPreparationPanel

## Componente de preparación de expediciones. Mantiene inventario, selección
## de carga y objetivos de misión fuera del controlador general de edificios.

var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _seleccion: Dictionary = {}
var _agregar_titulo: Callable
var _agregar_texto: Callable
var _agregar_boton: Callable
var _obtener_zone_manager: Callable
var _obtener_mission_manager: Callable
var _solicitar_destino: Callable


func configurar(
	inventario: InventoryController,
	world_items: GarliaWorldItems,
	agregar_titulo: Callable,
	agregar_texto: Callable,
	agregar_boton: Callable,
	obtener_zone_manager: Callable,
	obtener_mission_manager: Callable,
	solicitar_destino: Callable
) -> void:
	_inventario = inventario
	_world_items = world_items
	_agregar_titulo = agregar_titulo
	_agregar_texto = agregar_texto
	_agregar_boton = agregar_boton
	_obtener_zone_manager = obtener_zone_manager
	_obtener_mission_manager = obtener_mission_manager
	_solicitar_destino = solicitar_destino


func construir_preparacion_equipo(contenedor: VBoxContainer) -> void:
	var separador := HSeparator.new()
	contenedor.add_child(separador)
	_agregar_titulo.call(contenedor, "Preparar equipo")
	_agregar_texto.call(contenedor, "Marca los objetos de tu inventario que planeas llevar. La selección se valida al guardarla; los objetos permanecen en tu inventario.")
	if not is_instance_valid(_inventario):
		_agregar_texto.call(contenedor, "No se pudo consultar el inventario del jugador.")
		return

	var equipo_actual := _inventario.obtener_equipamiento()
	if not equipo_actual.is_empty():
		_agregar_texto.call(contenedor, "Equipo equipado")
		for slot_variant in equipo_actual.keys():
			var slot := str(slot_variant)
			var objeto_variant: Variant = equipo_actual.get(slot_variant, {})
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			if objeto.is_empty():
				continue
			var nombre := str(objeto.get("nombre", objeto.get("item_id", objeto.get("id", "Objeto"))))
			_agregar_texto.call(contenedor, "%s: %s" % [slot.capitalize(), nombre])

	var disponibles := _obtener_resumen_inventario_expedicion()
	var preparados_variant: Variant = GameState.world_state.flags.get("expedicion_carga_preparada", [])
	var preparados: Dictionary = {}
	if preparados_variant is Array:
		for entrada_variant in preparados_variant as Array:
			if not entrada_variant is Dictionary:
				continue
			var entrada := entrada_variant as Dictionary
			var item_id := str(entrada.get("item_id", "")).strip_edges()
			if not item_id.is_empty():
				preparados[item_id] = int(entrada.get("cantidad", 0))
	_seleccion.clear()
	var ids: Array[String] = []
	for clave in disponibles.keys():
		ids.append(str(clave))
	ids.sort()
	if ids.is_empty():
		_agregar_texto.call(contenedor, "No hay objetos disponibles en la mochila.")
	else:
		_agregar_texto.call(contenedor, "Objetos disponibles")
		for item_id in ids:
			var datos: Dictionary = disponibles[item_id]
			var cantidad := int(datos.get("cantidad", 0))
			var check := CheckBox.new()
			check.text = "%s · %d" % [str(datos.get("nombre", item_id)), cantidad]
			check.button_pressed = preparados.has(item_id) and int(preparados[item_id]) > 0
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			check.toggled.connect(_al_cambiar_seleccion.bind(item_id))
			contenedor.add_child(check)
			_seleccion[item_id] = check.button_pressed
	var boton_guardar: Button = _agregar_boton.call(
		contenedor,
		"Guardar preparación de equipo",
		Callable(self, "guardar_preparacion_equipo")
	)
	boton_guardar.name = "SaveExpeditionLoadout"
	var estado_carga := Label.new()
	estado_carga.name = "ExpeditionLoadoutState"
	estado_carga.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cantidad_preparada := preparados.size()
	estado_carga.text = "Preparación guardada: %d tipos de objeto." % cantidad_preparada if cantidad_preparada > 0 else "Aún no has guardado una preparación."
	contenedor.add_child(estado_carga)


func _obtener_resumen_inventario_expedicion() -> Dictionary:
	var resultado: Dictionary = {}
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		return resultado
	for objeto_variant in _inventario.runtime.state.items:
		if not objeto_variant is Dictionary:
			continue
		var objeto := objeto_variant as Dictionary
		if objeto.is_empty() or bool(objeto.get("es_ejemplar", false)):
			continue
		var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
		if item_id.is_empty():
			continue
		var cantidad := maxi(1, int(objeto.get("cantidad", 1)))
		if not resultado.has(item_id):
			var canonico := _world_items.buscar_item_por_id(item_id)
			var nombre := str(objeto.get("nombre", canonico.get("nombre", item_id)))
			resultado[item_id] = {"nombre": nombre, "cantidad": 0}
		var datos: Dictionary = resultado[item_id]
		datos["cantidad"] = int(datos.get("cantidad", 0)) + cantidad
		resultado[item_id] = datos
	return resultado


func _al_cambiar_seleccion(marcado: bool, item_id: String) -> void:
	_seleccion[item_id] = marcado


func guardar_preparacion_equipo() -> bool:
	if not is_instance_valid(_inventario):
		return false
	var disponibles := _obtener_resumen_inventario_expedicion()
	var carga: Array[Dictionary] = []
	for item_id_variant in _seleccion.keys():
		var item_id := str(item_id_variant)
		if not bool(_seleccion[item_id]):
			continue
		if not disponibles.has(item_id):
			Events.notification_pushed.emit("El inventario cambió. Revisa la preparación antes de guardarla.")
			return false
		var datos: Dictionary = disponibles[item_id]
		var cantidad := int(datos.get("cantidad", 0))
		if cantidad <= 0:
			return false
		carga.append({"item_id": item_id, "cantidad": cantidad})
	var zone_manager_variant: Variant = _obtener_zone_manager.call()
	if not zone_manager_variant is Node:
		Events.notification_pushed.emit("No se pudo guardar la preparación de equipo.")
		return false
	var zone_manager := zone_manager_variant as Node
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("preparar_carga_expedicion"):
		Events.notification_pushed.emit("No se pudo guardar la preparación de equipo.")
		return false
	if not bool(zone_manager.call("preparar_carga_expedicion", carga)):
		Events.notification_pushed.emit("No se pudo guardar la preparación de equipo.")
		return false
	Events.notification_pushed.emit("Preparación de equipo guardada.")
	return true


func iniciar_bosque_con_preparacion() -> void:
	if not guardar_preparacion_equipo():
		return
	_solicitar_destino.call("bioma_bosque")


func construir_misiones(contenedor: VBoxContainer) -> void:
	_agregar_titulo.call(contenedor, "Preparar según una misión")
	var mission_manager_variant: Variant = _obtener_mission_manager.call()
	if not mission_manager_variant is Node:
		_agregar_texto.call(contenedor, "No hay misiones de exploración disponibles.")
		return
	var mission_manager := mission_manager_variant as Node
	if mission_manager == null or not mission_manager.has_method("obtener_misiones_activas"):
		_agregar_texto.call(contenedor, "No hay misiones de exploración disponibles.")
		return

	var tipos_exploracion := [
		"descubrir_bioma",
		"descubrir_ecosistema",
		"descubrir_habitat",
		"avistar_criatura",
		"estudiar_criatura"
	]
	var disponibles := 0
	for mision_variant in mission_manager.call("obtener_misiones_activas"):
		if not mision_variant is Dictionary:
			continue
		var mision := mision_variant as Dictionary
		var mision_id := str(mision.get("id", "")).strip_edges()
		if mision_id.is_empty():
			continue
		var objetivos_variant: Variant = mision.get("objetivos", [])
		if not objetivos_variant is Array:
			continue
		var objetivos_pendientes: Array[String] = []
		for objetivo_variant in objetivos_variant as Array:
			if not objetivo_variant is Dictionary:
				continue
			var objetivo := objetivo_variant as Dictionary
			var tipo := str(objetivo.get("tipo", "")).strip_edges().to_lower()
			if tipo not in tipos_exploracion or bool(objetivo.get("completado", false)):
				continue
			var progreso := int(objetivo.get("progreso", 0))
			var requerido := maxi(1, int(objetivo.get("cantidad_requerida", 1)))
			objetivos_pendientes.append("%s (%d/%d)" % [
				str(objetivo.get("descripcion", tipo)),
				progreso,
				requerido
			])
		if objetivos_pendientes.is_empty():
			continue
		disponibles += 1
		_agregar_texto.call(contenedor, str(mision.get("nombre", "Misión")) + "\n" + "\n".join(objetivos_pendientes))
		_agregar_boton.call(
			contenedor,
			"Preparar salida con esta misión",
			preparar_expedicion_mision.bind(mision_id)
		)
	if disponibles == 0:
		_agregar_texto.call(contenedor, "Acepta una misión con objetivos de descubrimiento, avistamiento o estudio para planificarla aquí.")


func preparar_expedicion_mision(mision_id: String) -> void:
	if not guardar_preparacion_equipo():
		return
	var zone_manager_variant: Variant = _obtener_zone_manager.call()
	if not zone_manager_variant is Node:
		return
	var zone_manager := zone_manager_variant as Node
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("preparar_objetivo_expedicion"):
		return
	if not bool(zone_manager.call("preparar_objetivo_expedicion", "mision:" + mision_id)):
		return
	_solicitar_destino.call("bioma_bosque")