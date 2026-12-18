extends Node

const ZONE_MANAGER_SCRIPT = preload("res://scripts/world/zone_manager.gd")
const BUILDING_SERVICE_UI_SCRIPT = preload("res://scripts/ui/services/building_service_ui.gd")
const PLAYER_VISUAL_SCENE = preload("res://scenes/characters/player_visual.tscn")
const PLAYER_VISUAL_CONTROLLER_SCRIPT = preload("res://scripts/characters/player_visual_controller.gd")
const SALTUS_EXPEDITION_SCENE = preload("res://scenes/world/expeditions/expedicion_saltus.tscn")

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _probar_escena_y_jugador_saltus():
		_fail("La escena Saltus no instancia un SaltusPlayer válido.")
		return
	if not _probar_animacion_lateral_saltus():
		_fail("El spritesheet lateral de Saltus no avanza cuadros al caminar.")
		return
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	var diario_original: Dictionary = GameState.discovery_state.field_journal.duplicate(true)
	GameState.discovery_state.field_journal = {
		"antiguo:bosque": {
			"tipo": "bioma", "id": "antiguo", "zona_tipo": "expedicion:bosque",
			"registrado_en": "2000-01-01T00:00:00"
		},
		"actual:bosque": {
			"tipo": "criatura", "id": "actual", "zona_tipo": "expedicion:bosque",
			"registrado_en": Time.get_datetime_string_from_system(true)
		}
	}
	var hallazgos_salida: Array[Dictionary] = GameState.obtener_hallazgos_zona_desde(
		"expedicion:bosque",
		int(Time.get_unix_time_from_system()) - 2
	)
	if hallazgos_salida.size() != 1 or str(hallazgos_salida[0].get("id", "")) != "actual":
		_fail("El resumen de expedición incluyó hallazgos antiguos de otras salidas.")
		return
	GameState.discovery_state.field_journal = diario_original
	GameState._sincronizar_descubrimientos()
	var froslia_script := load("res://scripts/world/kingdoms/reino_froslia.gd") as Script
	if froslia_script == null or not froslia_script.can_instantiate():
		_fail("El script de Froslia no se pudo cargar e instanciar; revisar sus recursos y preloads.")
		return
	var entidades := Node2D.new()
	entidades.name = "Entities"
	add_child(entidades)
	var jugador := Node2D.new()
	jugador.name = "Player"
	jugador.add_to_group("player")
	jugador.global_position = Vector2(1080.0, 0.0)
	entidades.add_child(jugador)

	var mundo := Node2D.new()
	mundo.name = "World"
	add_child(mundo)
	var manager := ZONE_MANAGER_SCRIPT.new() as Node2D
	manager.name = "ZoneManager"
	mundo.add_child(manager)
	await get_tree().process_frame
	if not manager.is_in_group("zone_manager"):
		_fail("ZoneManager no se registró para las interacciones del selector y los coleccionables.")
		return

	manager.entrar_reino("torres")
	await get_tree().process_frame
	await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("No se pudo preparar Torres para la prueba.")
		return

	# Ejercitar el mismo camino que usa el selector al elegir la expedición
	# dinámica desde el portón de Torres.
	var zona_torres: Node = manager.obtener_zona_actual()
	if zona_torres == null or zona_torres.get_node_or_null("Infraestructura/ExpeditionEntrance") == null:
		_fail("Torres no tiene la entrada de expedición en el antiguo portón este.")
		return
	if zona_torres.get_node_or_null("SelectorViajesLayer/SelectorViajesRoot/SelectorViajesCenter/SelectorViajes") == null:
		_fail("El portón no creó el panel del selector de viajes.")
		return
	var selector := zona_torres.get_node("SelectorViajesLayer/SelectorViajesRoot/SelectorViajesCenter/SelectorViajes")
	var destinos_fijos := selector.get_node_or_null("Contenido")
	if destinos_fijos == null or destinos_fijos.get_node_or_null("Destino_torres") == null or destinos_fijos.get_node_or_null("Destino_froslia") == null or destinos_fijos.get_node_or_null("Destino_mundo_abierto") == null:
		_fail("El selector no muestra Torres, Froslia y Mundo Abierto.")
		return
	if selector.get_node_or_null("Contenido/BiomeDestinations") != null:
		_fail("Biomas se añadió por error al selector de viajes de Torres.")
		return

	var flags_pasajes: Dictionary = GameState.world_state.flags
	flags_pasajes.erase("licencia_salida_reinos")
	flags_pasajes.erase("pasaje_reino_froslia")
	var interfaz_registro := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	add_child(interfaz_registro)
	interfaz_registro.call("configurar", "pasaje_exterior", null, null)
	for _frame in range(3):
		await get_tree().process_frame
	var contenido_registro: Node = interfaz_registro.get("_contenido")
	var boton_licencia := contenido_registro.find_child("BuyKingdomTravelLicense", true, false) as Button if is_instance_valid(contenido_registro) else null
	var boton_pasaje_froslia := contenido_registro.find_child("BuyTravelPass_Froslia", true, false) as Button if is_instance_valid(contenido_registro) else null
	if boton_licencia == null or boton_pasaje_froslia == null or not boton_pasaje_froslia.disabled:
		_fail("El Registro debe ofrecer la licencia y mantener bloqueada la compra de Froslia sin licencia.")
		return
	interfaz_registro.queue_free()

	var interfaz_expediciones := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(interfaz_expediciones):
		_fail("No se pudo crear el menú del Centro de Expediciones.")
		return
	add_child(interfaz_expediciones)
	interfaz_expediciones.call("configurar", "centro_expediciones", null, null)
	for _frame in range(3):
		await get_tree().process_frame
	var contenido_expediciones: Node = interfaz_expediciones.get("_contenido")
	var destinos_biomas := contenido_expediciones.find_child("BiomeDestinations", true, false) if is_instance_valid(contenido_expediciones) else null
	var boton_froslia_expedicion := contenido_expediciones.find_child("ExpeditionKingdomFroslia", true, false) if is_instance_valid(contenido_expediciones) else null
	var boton_torres_expedicion := contenido_expediciones.find_child("ExpeditionKingdomTorres", true, false) if is_instance_valid(contenido_expediciones) else null
	if boton_froslia_expedicion != null or boton_torres_expedicion != null:
		_fail("Expediciones no debe mostrar destinos de reinos; los viajes pertenecen al Registro.")
		return
	if destinos_biomas == null or destinos_biomas.get_child_count() != 3:
		_fail("El Centro de Expediciones debe mostrar Bosque y su acción de preparación mientras Marino está desactivado.")
		return
	interfaz_expediciones.queue_free()

	# El gestor también debe rechazar una solicitud directa mientras falte el pasaje.
	manager.solicitar_destino_viaje("froslia")
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("ZoneManager permitió viajar a Froslia sin licencia y pasaje.")
		return
	# Simular la compra de ambos permisos antes de comprobar la transición.
	flags_pasajes["licencia_salida_reinos"] = true
	flags_pasajes["pasaje_reino_froslia"] = true
	var registro_con_pasaje := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	add_child(registro_con_pasaje)
	registro_con_pasaje.call("configurar", "pasaje_exterior", null, null)
	for _frame in range(3):
		await get_tree().process_frame
	var contenido_registro_con_pasaje: Node = registro_con_pasaje.get("_contenido")
	var boton_viajar_froslia := contenido_registro_con_pasaje.find_child("TravelToKingdom_Froslia", true, false) as Button if is_instance_valid(contenido_registro_con_pasaje) else null
	if boton_viajar_froslia == null or boton_viajar_froslia.disabled:
		_fail("El Registro debe permitir viajar a Froslia cuando el pasaje está adquirido.")
		return
	registro_con_pasaje.queue_free()
	# El viaje directo conserva el contrato de permisos aunque se invoque desde otro sistema.
	zona_torres.emit_signal("destino_viaje_solicitado", "froslia")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino:froslia":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino:froslia":
		_fail("Seleccionar Froslia desde la mesa de rutas no cargó su reino.")
		return
	manager.entrar_reino("torres")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("No se pudo regresar a Torres después de comprobar el destino Froslia.")
		return
	zona_torres = manager.obtener_zona_actual()

	if zona_torres.get_node_or_null("Exit") != null:
		_fail("La antigua salida/teletransporte del portón sigue presente.")
		return
	if zona_torres == null or not zona_torres.has_signal("salida_solicitada"):
		_fail("La escena de Torres no expone la señal de salida física.")
		return
	if not zona_torres.has_signal("destino_viaje_solicitado"):
		_fail("Torres no expone el selector de destinos de viaje.")
		return
	if not manager.preparar_objetivo_expedicion("mision:contrato_exploracion"):
		_fail("El Centro de Expediciones no pudo preparar una misión antes de salir.")
		return
	if not manager.preparar_carga_expedicion([
		{"item_id": "herramienta_prueba", "cantidad": 2},
		{"item_id": "herramienta_prueba", "cantidad": 1}
	]):
		_fail("No se pudo guardar la carga preparada.")
		return
	if manager.preparar_carga_expedicion([{"item_id": "", "cantidad": 1}]):
		_fail("Se aceptó un objeto sin ID en la carga.")
		return
	zona_torres.emit_signal("destino_viaje_solicitado", "expedicion_bosque")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "expedicion:bosque":
			break
		await get_tree().process_frame
	await get_tree().process_frame
	if manager.obtener_tipo_actual() != "expedicion:bosque":
		_fail("La salida física de Torres no inició la zona dedicada de bosque.")
		return
	if not manager.esta_en_expedicion():
		_fail("El estado de expedición no quedó activo.")
		return
	var generador: WorldGenerator = manager.obtener_world_generator()
	if generador == null:
		_fail("La expedición no expuso su WorldGenerator.")
		return
	if not generador.usar_semilla_fija or generador.map_seed != 31415926:
		_fail("La zona de bosque no usa la semilla fija esperada.")
		return
	if generador.bioma_forzado_id != "fdc97953-f400-4f39-9b54-0a1c85f2c9a1":
		_fail("La zona no tiene configurado el ID canónico del bioma Bosque.")
		return

	var estado: Dictionary = manager.obtener_estado_expedicion()
	if str(estado.get("id", "")) != "primera_expedicion":
		_fail("No se conservó el ID estable de expedición.")
		return
	if str(estado.get("objetivo_id", "")) != "mision:contrato_exploracion":
		_fail("La misión preparada no se transfirió al ciclo de expedición.")
		return
	if GameState.world_state.flags.has("expedicion_objetivo_preparado"):
		_fail("El objetivo preparado quedó pendiente después de iniciar la expedición.")
		return
	if GameState.world_state.flags.has("expedicion_carga_preparada"):
		_fail("La carga preparada quedó pendiente después de iniciar la expedición.")
		return
	var carga_variant: Variant = estado.get("carga_preparada", [])
	if not carga_variant is Array or (carga_variant as Array).size() != 1:
		_fail("La carga no se normalizó ni se transfirió al ciclo de expedición.")
		return
	var carga_item: Dictionary = (carga_variant as Array)[0]
	if str(carga_item.get("item_id", "")) != "herramienta_prueba" or int(carga_item.get("cantidad", 0)) != 3:
		_fail("La cantidad preparada no coincide con la selección.")
		return
	var origen_variant: Variant = estado.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		_fail("No se serializó el punto de retorno.")
		return
	var origen := origen_variant as Dictionary
	if not is_equal_approx(float(origen.get("x", 0.0)), 900.0) or not is_equal_approx(float(origen.get("y", 0.0)), 0.0):
		_fail("El punto de retorno no coincide con la posición de salida.")
		return

	var ruta_bosque: Node = manager.obtener_zona_actual().get_node_or_null("ExpeditionRoute")
	if ruta_bosque == null:
		_fail("La escena de bosque no expone su controlador de hitos.")
		return
	ruta_bosque.call("procesar_posicion_jugador", Vector2(1080.0, 120.0))
	var estado_con_hito_ruta: Dictionary = manager.obtener_estado_expedicion()
	var hitos_ruta_variant: Variant = estado_con_hito_ruta.get("hitos_registrados", [])
	if not hitos_ruta_variant is Array or (hitos_ruta_variant as Array).is_empty():
		_fail("Los hitos físicos de la ruta no alimentan el ciclo de expedición.")
		return
	if not manager.establecer_objetivo_expedicion("reconocer_ruta"):
		_fail("No se pudo guardar el objetivo elegido para la expedición.")
		return
	if not manager.registrar_hito_expedicion("observacion_borde", {"evidencia": "flora_local"}):
		_fail("No se pudo registrar el primer hito de la expedición.")
		return
	if manager.registrar_hito_expedicion("observacion_borde", {"evidencia": "duplicada"}):
		_fail("El mismo hito se registró dos veces.")
		return
	var resumen_en_ruta: Dictionary = manager.obtener_resumen_expedicion()
	if str(resumen_en_ruta.get("objetivo_id", "")) != "reconocer_ruta" or (resumen_en_ruta.get("hitos", []) as Array).size() != 2:
		_fail("El resumen no refleja objetivo e hitos del viaje.")
	var carga_resumen: Variant = resumen_en_ruta.get("carga_preparada", [])
	if not carga_resumen is Array or (carga_resumen as Array).size() != 1:
		_fail("El resumen no conserva la carga preparada del viaje.")
		return

	manager.consumir_salida_reino_pendiente()
	manager.entrar_reino("torres")
	for _frame in range(60):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("RealmMenu no pudo regresar a Torres desde la expedición.")
		return

	var retorno: Dictionary = manager.consumir_retorno_expedicion()
	if not bool(retorno.get("valido", false)):
		_fail("Main no podría consumir el punto de retorno.")
		return
	var posicion_variant: Variant = retorno.get("posicion", Vector2.ZERO)
	if not posicion_variant is Vector2:
		_fail("El punto de retorno no se entregó como Vector2.")
		return
	jugador.global_position = posicion_variant
	if jugador.global_position.distance_to(Vector2(900.0, 0.0)) > 0.01:
		_fail("La posición del jugador no se pudo restaurar.")
		return
	if manager.consumir_retorno_expedicion().size() != 0:
		_fail("El punto de retorno se consumió más de una vez.")
		return
	if manager.esta_en_expedicion():
		_fail("La expedición siguió activa después de regresar.")
		return
	var estado_pausado: Dictionary = manager.obtener_estado_expedicion()
	if str(estado_pausado.get("estado_ciclo", "")) != "pausada":
		_fail("El retorno antes de completar la ruta no dejó la expedición reanudable.")
		return
	var resumen_pausado: Variant = estado_pausado.get("resumen_final", {})
	if not resumen_pausado is Dictionary or str((resumen_pausado as Dictionary).get("objetivo_id", "")) != "reconocer_ruta":
		_fail("El resumen de retorno perdió el objetivo de la expedición.")
		return

	# El Centro de Expediciones debe mostrar el estado pausado y el objetivo guardado.
	var interfaz_resumen := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	add_child(interfaz_resumen)
	interfaz_resumen.call("configurar", "centro_expediciones", null, null)
	for _frame in range(3):
		await get_tree().process_frame
	var etiqueta_resumen: Node = interfaz_resumen.find_child("ExpeditionSummaryState", true, false)
	if etiqueta_resumen == null or not (etiqueta_resumen as Label).text.contains("En pausa") or not (etiqueta_resumen as Label).text.contains("reconocer_ruta"):
		_fail("El Centro de Expediciones no muestra el resumen del viaje pausado.")
		return
	interfaz_resumen.queue_free()
	await get_tree().process_frame

	# Volver a entrar continúa el mismo viaje: objetivo e hitos no se reinician.
	if not await manager.iniciar_expedicion("primera_expedicion"):
		_fail("No se pudo reanudar la expedición pausada.")
		return
	var estado_reanudado: Dictionary = manager.obtener_estado_expedicion()
	if str(estado_reanudado.get("objetivo_id", "")) != "reconocer_ruta":
		_fail("La reanudación perdió el objetivo elegido.")
		return
	var hitos_reanudados: Variant = estado_reanudado.get("hitos_registrados", [])
	if not hitos_reanudados is Array or (hitos_reanudados as Array).size() != 2:
		_fail("La reanudación reinició los hitos registrados.")
		return
	if int(estado_reanudado.get("cantidad_reanudaciones", 0)) != 1:
		_fail("No se contabilizó la reanudación del viaje.")
		return
	if not await manager.salir_expedicion():
		_fail("No se pudo volver a pausar la expedición reanudada.")
		return
	var retorno_reanudado: Dictionary = manager.consumir_retorno_expedicion()
	if not bool(retorno_reanudado.get("valido", false)):
		_fail("La segunda salida no restauró el punto de retorno.")
		return
	jugador.global_position = retorno_reanudado.get("posicion", Vector2.ZERO)

	# El destino dinámico solo se archiva cuando la ruta terminó y todos
	# los coleccionables declarados para esa expedición fueron recogidos.
	GameState.world_state.flags["expedicion_ruta"] = {"completada": true}
	GameState.world_state.flags.erase("expedicion_coleccionables")
	if manager._primera_expedicion_finalizada():
		_fail("La primera expedición se archivó sin registrar sus coleccionables.")
		return
	manager.registrar_coleccionable_requerido_expedicion("cofre_bosque_01")
	if manager._primera_expedicion_finalizada():
		_fail("La primera expedición se archivó antes de recoger el cofre.")
		return
	manager.registrar_coleccionable_recogido_expedicion("cofre_bosque_01")
	if not manager._primera_expedicion_finalizada():
		_fail("La primera expedición no se archivó tras completar ruta y recolección.")
		return

	# El bioma sigue siendo accesible desde su propia sección después de archivar
	# la primera expedición, sin cambiar el ID usado por sus coleccionables.
	zona_torres = manager.obtener_zona_actual()
	zona_torres.emit_signal("destino_viaje_solicitado", "bioma_bosque")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "expedicion:bosque":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "expedicion:bosque" or not manager.esta_en_expedicion():
		_fail("La sección Biomas no permite volver a entrar al Bosque.")
		return
	if str(manager.obtener_estado_expedicion().get("id", "")) != "primera_expedicion":
		_fail("El acceso desde Biomas alteró el contrato de coleccionables de la expedición.")
		return
	manager.entrar_reino("torres")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("No se pudo regresar a Torres desde el acceso del bioma.")
		return

	# Desde Mundo Abierto, seleccionar Torres debe cargar la escena fija local.
	manager.entrar_mundo_abierto()
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "mundo_abierto":
			break
		await get_tree().process_frame
	manager.entrar_reino("torres")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("Viajar a Torres desde Mundo Abierto no cargó reino_torres.")
		return
	var escena_torres: Node = manager.obtener_zona_actual()
	if not is_instance_valid(escena_torres) or escena_torres.scene_file_path != "res://scenes/world/kingdoms/reino_torres.tscn":
		_fail("El destino Torres no corresponde a su escena fija local.")
		return

	# El selector espacial debe devolver el mismo bioma forzado en cualquier coordenada.
	var areas := WorldTerrainAreas.new()
	areas.configurar(31415926)
	var bioma_prueba := [{
		"id": "bioma-bosque-prueba",
		"ecosistemas": [{"id": "ecosistema-bosque-prueba"}]
	}]
	var ecosistemas_prueba := [{"id": "ecosistema-bosque-prueba"}]
	var indices_prueba := {"ecosistema-bosque-prueba": 0}
	areas.cargar_datos(bioma_prueba, ecosistemas_prueba, indices_prueba)
	if not areas.establecer_bioma_forzado_id("bioma-bosque-prueba"):
		_fail("No se pudo activar el bioma forzado.")
		return
	for x in range(-128, 129, 16):
		for y in range(-128, 129, 16):
			if areas.bioma_index_at_tile(Vector2i(x, y)) != 0:
				_fail("El bioma forzado varió entre coordenadas.")
				return

	# Froslia debe poder usar el mismo catálogo de destinos y abrir el Bosque.
	manager.entrar_reino("froslia")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino:froslia":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino:froslia":
		_fail("No se pudo preparar Froslia para probar sus expediciones.")
		return

	jugador.global_position = Vector2(120.0, 160.0)
	await manager.solicitar_destino_viaje("bioma_bosque")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "expedicion:bosque":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "expedicion:bosque":
		_fail("El Centro de Expediciones de Froslia no pudo iniciar el Bosque.")
		return
	if str(manager.obtener_estado_expedicion().get("origen_tipo", "")) != "reino:froslia":
		_fail("El Bosque no guardó Froslia como reino de origen.")
		return

	# Simular un prop interactivo global generado por el Bosque. Debe retirarse
	# al salir, sin afectar props de otros biomas ni árboles estáticos de Torres.
	var prop_bosque := Node2D.new()
	prop_bosque.name = "PropBosqueContrato"
	prop_bosque.add_to_group("world_props")
	prop_bosque.add_to_group("bioma_bosque_vegetacion_interactiva")
	prop_bosque.set_meta("zona_vegetacion_origen", "expedicion:bosque")
	entidades.add_child(prop_bosque)
	var prop_antiguo := WorldProp.new()
	prop_antiguo.name = "Arbol_ContratoLegacy"
	prop_antiguo.datos = {"clave": "arbol_bosque_humedo"}
	prop_antiguo.add_to_group("world_props")
	entidades.add_child(prop_antiguo)
	var prop_otro_bioma := WorldProp.new()
	prop_otro_bioma.name = "PropOtroBioma"
	prop_otro_bioma.datos = {"clave": "arbol_otro_bioma"}
	prop_otro_bioma.add_to_group("world_props")
	entidades.add_child(prop_otro_bioma)
	var salida_bosque: bool = await manager.salir_expedicion()
	if not salida_bosque:
		_fail("No se pudo regresar a Froslia desde el Bosque.")
		return
	for _frame in range(3):
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino:froslia":
		_fail("La expedición iniciada en Froslia no regresó a ese mismo reino.")
		return
	if not get_tree().get_nodes_in_group("bioma_bosque_vegetacion_interactiva").is_empty():
		_fail("Quedaron props interactivos del Bosque después de abandonar la zona.")
		return
	if is_instance_valid(prop_antiguo):
		_fail("No se liberó inmediatamente la vegetación heredada antes del snapshot.")
		return
	if not is_instance_valid(prop_otro_bioma) or prop_otro_bioma.is_queued_for_deletion():
		_fail("La limpieza del Bosque eliminó un prop ajeno a ese bioma.")
		return
	prop_otro_bioma.queue_free()
	var retorno_froslia: Dictionary = manager.consumir_retorno_expedicion()
	if not bool(retorno_froslia.get("valido", false)):
		_fail("No se pudo consumir el retorno a Froslia.")
		return
	var posicion_retorno_froslia: Variant = retorno_froslia.get("posicion", Vector2.ZERO)
	if not posicion_retorno_froslia is Vector2 or (posicion_retorno_froslia as Vector2).distance_to(Vector2(120.0, 160.0)) > 0.01:
		_fail("El retorno desde el Bosque no conservó la posición de Froslia.")
		return

	# Verificar también el viaje directo Froslia → Torres y el regreso a Froslia.
	await manager.solicitar_destino_viaje("torres")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("Froslia no pudo viajar directamente a Torres.")
		return
	await manager.solicitar_destino_viaje("froslia")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino:froslia":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino:froslia":
		_fail("No se pudo regresar a Froslia desde Torres.")
		return

	await manager.solicitar_destino_viaje("mundo_abierto")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "mundo_abierto":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "mundo_abierto":
		_fail("Froslia no pudo viajar a Mundo Abierto.")
		return
	await manager.solicitar_destino_viaje("torres")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "reino_torres":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("Froslia no pudo viajar a Torres.")
		return

	# La expedición marina permanece suspendida temporalmente.
	if manager.iniciar_expedicion_mar():
		_fail("Se pudo iniciar Marino mientras su acceso está desactivado.")
		return
	if manager.obtener_tipo_actual() != "reino_torres":
		_fail("El intento de abrir Marino alteró la zona actual.")
		return

	GameState.world_state.flags = flags_originales
	print("ExpeditionTravelContract: PASS")
	get_tree().quit(0)


func _probar_escena_y_jugador_saltus() -> bool:
	var escena := SALTUS_EXPEDITION_SCENE.instantiate()
	if escena == null:
		return false
	var jugador := escena.get_node_or_null("Player")
	var valido := jugador is SaltusPlayer
	if valido:
		# El dash aéreo debe poder iniciarse tanto al subir como al caer.
		valido = bool(jugador.call("_puede_iniciar_dash", false))
		# En suelo sigue permitido aunque el recurso de dash aéreo esté agotado.
		jugador.set("_air_dash_available", false)
		jugador.set("_air_dash_unlocked", false)
		valido = valido and bool(jugador.call("_puede_iniciar_dash", true))
		# El enfriamiento bloquea ambos casos para evitar encadenarlo sin límite.
		jugador.set("_dash_cooldown_left", 0.2)
		valido = valido and not bool(jugador.call("_puede_iniciar_dash", false))
		valido = valido and not bool(jugador.call("_puede_iniciar_dash", true))
	escena.free()
	return valido


func _probar_animacion_lateral_saltus() -> bool:
	var visual := PLAYER_VISUAL_SCENE.instantiate() as Node2D
	if visual == null:
		return false
	add_child(visual)
	var controlador = PLAYER_VISUAL_CONTROLLER_SCRIPT.new()
	controlador.configurar(visual, null, null, "platformer")
	var sprite := visual.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		visual.queue_free()
		return false
	controlador.actualizar_presentacion_plataforma(0.20, -1.0, true)
	if not sprite.region_enabled or sprite.region_rect.size != Vector2(32.0, 48.0):
		visual.queue_free()
		return false
	var primer_cuadro := sprite.region_rect.position.x
	controlador.actualizar_presentacion_plataforma(0.20, -1.0, true)
	var avanzo := sprite.region_rect.position.x != primer_cuadro
	controlador.actualizar_presentacion_plataforma(0.0, 0.0, false)
	var detuvo := not sprite.region_enabled

	# Al caer verticalmente usa el sprite frontal recién subido.
	controlador.actualizar_presentacion_plataforma(0.0, 0.0, false, true, 0.0)
	var caida_frontal: bool = sprite.texture == controlador.get("sprite_fall_front") and not sprite.flip_h
	# Hacia la izquierda usa su arte específico; hacia la derecha lo espeja.
	controlador.actualizar_presentacion_plataforma(0.0, -1.0, false, true, -30.0)
	var caida_izquierda: bool = sprite.texture == controlador.get("sprite_fall_left") and not sprite.flip_h
	controlador.actualizar_presentacion_plataforma(0.0, 1.0, false, true, 30.0)
	var caida_derecha: bool = sprite.texture == controlador.get("sprite_fall_left") and sprite.flip_h
	controlador.actualizar_presentacion_plataforma(0.0, 0.0, false, false, 0.0)
	var recupero_capas := not sprite.region_enabled

	# Las acciones deben ocultar las capas animadas y conservar una sola silueta.
	var capa := Sprite2D.new()
	capa.name = "CapaPruebaDash"
	capa.add_to_group("character_customization_layer")
	visual.add_child(capa)
	controlador.actualizar_estado(4, Vector2.RIGHT)
	controlador.actualizar_animacion_frontal(0.05, 4, Vector2.RIGHT)
	var capas_ocultas := not capa.visible
	controlador.crear_estela_dash()
	var estela_creada := get_tree().current_scene.find_child("DashAfterimage", true, false) != null
	controlador.actualizar_estado(0, Vector2.DOWN)
	controlador.actualizar_animacion_frontal(0.0, 0, Vector2.DOWN)
	var capas_restauradas := capa.visible
	visual.queue_free()
	return avanzo and detuvo and caida_frontal and caida_izquierda and caida_derecha and recupero_capas and capas_ocultas and estela_creada and capas_restauradas


func _fail(message: String) -> void:
	push_error("ExpeditionTravelContract: FAIL: " + message)
	get_tree().quit(1)
