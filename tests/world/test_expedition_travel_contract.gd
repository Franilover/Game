extends Node

const ZONE_MANAGER_SCRIPT = preload("res://scripts/world/zone_manager.gd")
const BUILDING_SERVICE_UI_SCRIPT = preload("res://scripts/ui/building_service_ui.gd")

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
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
	if zona_torres == null or zona_torres.get_node_or_null("ExpeditionEntrance") == null:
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

	var interfaz_expediciones := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	if not is_instance_valid(interfaz_expediciones):
		_fail("No se pudo crear el menú del Centro de Expediciones.")
		return
	add_child(interfaz_expediciones)
	interfaz_expediciones.call("configurar", "centro_expediciones", null, null)
	for _frame in range(3):
		await get_tree().process_frame
	var contenido_expediciones: Node = interfaz_expediciones.get("_contenido")
	var destinos_biomas := contenido_expediciones.get_node_or_null("BiomeDestinations") if is_instance_valid(contenido_expediciones) else null
	if destinos_biomas == null or destinos_biomas.get_child_count() < 3:
		_fail("El menú propio del Centro de Expediciones no muestra Bosque y Mar en la sección Biomas.")
		return
	interfaz_expediciones.queue_free()

	# La opción Froslia debe usar el mismo contrato de viaje que el selector visual.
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
	var origen_variant: Variant = estado.get("origen_posicion", {})
	if not origen_variant is Dictionary:
		_fail("No se serializó el punto de retorno.")
		return
	var origen := origen_variant as Dictionary
	if not is_equal_approx(float(origen.get("x", 0.0)), 900.0) or not is_equal_approx(float(origen.get("y", 0.0)), 0.0):
		_fail("El punto de retorno no coincide con la posición de salida.")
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
	if not is_instance_valid(escena_torres) or escena_torres.scene_file_path != "res://scenes/kingdom/reino_torres.tscn":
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

	# El nuevo bioma Marino se inicia desde el mismo catálogo de destinos de la mesa.
	jugador.global_position = Vector2(240.0, 180.0)
	await manager.solicitar_destino_viaje("bioma_mar")
	for _frame in range(120):
		if manager.obtener_tipo_actual() == "expedicion:mar":
			break
		await get_tree().process_frame
	if manager.obtener_tipo_actual() != "expedicion:mar" or not manager.esta_en_expedicion():
		_fail("La mesa no pudo iniciar el bioma Marino o no registró la expedición activa.")
		return
	var zona_mar: Node = manager.obtener_zona_actual()
	if not is_instance_valid(zona_mar) or not zona_mar.get_node_or_null("MarineTerrain") is TileMapLayer:
		_fail("La expedición Marina no creó el TileMapLayer directo del atlas Marino.")
		return
	var terreno_marino := zona_mar.get_node("MarineTerrain") as TileMapLayer
	if terreno_marino.tile_set == null or terreno_marino.tile_set.get_source(0) == null:
		_fail("El TileMapLayer no tiene cargado el atlas Marino.png.")
		return
	if terreno_marino.get_cell_source_id(Vector2i(0, 0)) != 0 or terreno_marino.get_cell_atlas_coords(Vector2i(0, 0)) != Vector2i(2, 1):
		_fail("Las celdas marinas no están usando el tile interior de Marino.png.")
		return
	var diagnostico_mar: Dictionary = {}
	for _frame in range(360):
		diagnostico_mar = zona_mar.call("obtener_diagnostico")
		if bool(diagnostico_mar.get("mapa_listo", false)) and bool(diagnostico_mar.get("jugador_montado", false)):
			break
		await get_tree().process_frame
	diagnostico_mar = zona_mar.call("obtener_diagnostico")
	if not bool(diagnostico_mar.get("mapa_listo", false)):
		_fail("El mapa de agua no terminó de prepararse.")
		return
	if not bool(diagnostico_mar.get("jugador_montado", false)):
		_fail("El jugador no quedó montado sobre el barco.")
		return
	if not bool(diagnostico_mar.get("limites_activos", false)):
		_fail("La navegación no tiene límites físicos para mantener el barco sobre el mar.")
		return
	if not bool(diagnostico_mar.get("agua_animada", false)):
		_fail("La expedición no activó el shader animado del agua.")
		return
	if int(diagnostico_mar.get("celdas", 0)) <= 0 or str(diagnostico_mar.get("bioma", "")) != "Marino":
		_fail("La expedición no expone un terreno Marino válido.")
		return
	var salida_mar: bool = await manager.salir_expedicion()
	if not salida_mar or manager.obtener_tipo_actual() != "reino_torres":
		_fail("No se pudo regresar a Torres desde la expedición Marina.")
		return
	if manager.esta_en_expedicion():
		_fail("El estado del viaje marítimo siguió activo después del retorno.")
		return
	if jugador.global_position.distance_to(Vector2(240.0, 180.0)) > 0.01:
		_fail("El viaje marítimo no restauró la posición de salida.")

	GameState.world_state.flags = flags_originales
	print("ExpeditionTravelContract: PASS")
	get_tree().quit(0)


func _fail(message: String) -> void:
	push_error("ExpeditionTravelContract: FAIL: " + message)
	get_tree().quit(1)
