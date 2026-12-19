extends Node

const BuildingServiceUIScript = preload("res://scripts/ui/services/building_service_ui.gd")
const WorldItemsScript = preload("res://scripts/infrastructure/garlia_world_items.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var world_items := WorldItemsScript.new() as GarliaWorldItems
	var ui := BuildingServiceUIScript.new() as BuildingServiceUI
	_cargar_catalogo_prueba(world_items, "wood-v1", "stone-v1", "wood-sword-v1", "stone-sword-v1")
	ui.set("_world_items", world_items)

	_comprobar_materiales_reparacion(ui, "wood-v1", "stone-v1", errores)
	_comprobar_catalogo_armas(ui, "wood-sword-v1", "stone-sword-v1", errores)
	_comprobar_titulos_plantillas(ui, errores)
	_comprobar_plantillas_compartidas(ui, errores)
	_comprobar_servicios_reactivados(errores)
	_comprobar_servicios_visibles_en_admin(errores)

	# Simula la actualización del catálogo canónico: el servicio debe resolver
	# las nuevas identidades sin conservar UUID anteriores en su código.
	_cargar_catalogo_prueba(world_items, "wood-v2", "stone-v2", "wood-sword-v2", "stone-sword-v2")
	_comprobar_materiales_reparacion(ui, "wood-v2", "stone-v2", errores)
	_comprobar_catalogo_armas(ui, "wood-sword-v2", "stone-sword-v2", errores)

	# Si el artículo deja de estar disponible, nunca se devuelve el ID previo.
	_cargar_catalogo_prueba(world_items, "", "", "", "")
	if str(ui.call("_material_reparacion", {"nombre": "Herramienta de piedra"})) != "":
		errores.append("Una piedra ausente del catálogo no debe conservar su ID anterior.")
	if str(ui.call("_obtener_item_id_catalogo", "Madera")) != "":
		errores.append("La carpintería debe bloquear sus encargos cuando Madera no está cargada.")
	if not (ui.call("_obtener_catalogo_armas_cuartel") as Array).is_empty():
		errores.append("El selector de armas no debe mostrar artículos que faltan del catálogo.")

	ui.free()
	world_items.free()
	if errores.is_empty():
		print("BuildingServiceCatalogResolution: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("BuildingServiceCatalogResolution: FAIL: " + error)
	get_tree().quit(1)

func _comprobar_titulos_plantillas(ui: BuildingServiceUI, errores: Array[String]) -> void:
	if str(ui.call("_nombre_titulo_edificio", "herbolario_elaboracion")) != "HERBOLARIO":
		errores.append("El Herbolario debe usar el encabezado compartido.")
	if str(ui.call("_nombre_titulo_edificio", "carpinteria")) != "CARPINTERÍA":
		errores.append("Carpintería debe conservar su título en la plantilla compartida.")
	if str(ui.call("_nombre_titulo_edificio", "cuartel_armas")) != "ARSENAL":
		errores.append("El arsenal debe identificarse desde la barra superior.")
	if str(ui.call("_nombre_titulo_edificio", "cuartel_licencia")) != "ARSENAL":
		errores.append("La licencia ya no debe tener una pantalla independiente del Arsenal.")

func _comprobar_plantillas_compartidas(ui: BuildingServiceUI, errores: Array[String]) -> void:
	var codigo_servicios := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_tiendas := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_layout.gd")
	var codigo_tienda_ui := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	var codigo_encabezado := FileAccess.get_file_as_string("res://scripts/ui/ui_header_layout.gd")
	if not codigo_servicios.contains('const UI_HEADER_LAYOUT = preload("res://scripts/ui/ui_header_layout.gd")'):
		errores.append("Los servicios deben usar la plantilla general de encabezado.")
	if not codigo_servicios.contains("UI_HEADER_LAYOUT.crear_encabezado("):
		errores.append("Todos los servicios deben construir su encabezado con la plantilla común.")
	if not codigo_servicios.contains("SHOP_LAYOUT.crear_cuerpo("):
		errores.append("Los selectores de edificios deben compartir las proporciones de tienda.")
	var inicio_expediciones := codigo_servicios.find("func _construir_centro_expediciones()")
	var fin_expediciones := codigo_servicios.find("\nfunc _construir_registro_pasajes()", inicio_expediciones)
	var cuerpo_expediciones := codigo_servicios.substr(inicio_expediciones, fin_expediciones - inicio_expediciones)
	if inicio_expediciones < 0 or not cuerpo_expediciones.contains('panel_expediciones.name = "ExpeditionsSection"') or not cuerpo_expediciones.contains('panel_biomas.name = "BiomeDestinations"'):
		errores.append("Expediciones y Biomas deben tener contenedores independientes.")
	if not cuerpo_expediciones.contains('MENU_LAYOUT.aplicar_superficie(panel_expediciones, "button")') or not cuerpo_expediciones.contains('MENU_LAYOUT.aplicar_superficie(panel_biomas, "button")'):
		errores.append("Las secciones completas de Expediciones y Biomas deben usar el fondo button.")
	var inicio_detalle_arsenal := codigo_servicios.find("func _mostrar_detalle_arma(")
	var fin_detalle_arsenal := codigo_servicios.find("\nfunc _construir_cuartel_entrenamiento", inicio_detalle_arsenal)
	var cuerpo_detalle_arsenal := codigo_servicios.substr(inicio_detalle_arsenal, fin_detalle_arsenal - inicio_detalle_arsenal)
	if inicio_detalle_arsenal < 0 or cuerpo_detalle_arsenal.find("_agregar_titulo_detalle(detalle") > cuerpo_detalle_arsenal.find("var icono := TextureRect.new()"):
		errores.append("El Arsenal debe mostrar primero el nombre del arma, luego su sprite y al final Comprar con su precio.")
	if not codigo_encabezado.contains("ShopCloseButton") or not codigo_encabezado.contains("ShopBalancePanel"):
		errores.append("El encabezado común debe conservar saldo y botón de cierre al extremo derecho.")
	if codigo_encabezado.find("ShopBalancePanel") > codigo_encabezado.find("ShopCloseButton"):
		errores.append("El botón de cierre debe quedar después del saldo.")
	if not codigo_encabezado.contains('get_node("ShopHeaderLeft/ShopTitle")') or codigo_encabezado.contains("ShopTitlePanel"):
		errores.append("El encabezado debe mostrar el título sin fondo adicional.")
	var codigo_herbolario := FileAccess.get_file_as_string("res://scripts/ui/services/herbalist_station_panel.gd")
	var codigo_carpinteria := FileAccess.get_file_as_string("res://scripts/ui/services/carpentry_service_panel.gd")
	if not codigo_herbolario.contains('ingredientes.columns = 2') or not codigo_herbolario.contains('MENU_LAYOUT.rellenar_huecos_materiales('):
		errores.append("Los ingredientes del Herbolario deben ocupar cuatro espacios en dos columnas dentro del detalle.")
	if not codigo_herbolario.contains('HerbalistOutputAndIngredients') or not codigo_herbolario.contains('MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES'):
		errores.append("El resultado del Herbolario debe quedar al lado de la matriz de materiales.")
	if codigo_herbolario.find('columna.add_child(titulo)') < 0 or codigo_herbolario.find('columna.add_child(titulo)') > codigo_herbolario.find('columna.add_child(fila_visuales)'):
		errores.append("El nombre de la fabricación del Herbolario debe aparecer antes de sprites y materiales.")
	if codigo_herbolario.find('columna.add_child(fila_visuales)') > codigo_herbolario.find('columna.add_child(boton)'):
		errores.append("El botón Procesar del Herbolario debe quedar debajo de los materiales.")
	if codigo_herbolario.contains('_aplicar_fondo.call(tarjeta)') or codigo_herbolario.contains('aplicar_fondo'):
		errores.append("El Herbolario no debe envolver todo el detalle en un fondo adicional.")
	if not codigo_herbolario.contains('PIXEL_UI_THEME.apply(salida, false)') or not codigo_herbolario.contains('PIXEL_UI_THEME.apply(slot, false)'):
		errores.append("El Herbolario debe conservar los fondos individuales del sprite y de cada material.")
	if not codigo_servicios.contains('MENU_LAYOUT.aplicar_superficie(panel_detalle, "button")'):
		errores.append("El panel derecho del Herbolario debe conservar el fondo button a todo su tamaño, igual que el catálogo izquierdo.")
	if not codigo_carpinteria.contains('fila_coste.columns = 2') or not codigo_carpinteria.contains('MENU_LAYOUT.rellenar_huecos_materiales('):
		errores.append("El coste de Carpintería debe ocupar cuatro espacios en dos columnas dentro del detalle.")
	if not codigo_carpinteria.contains('CarpentryPreviewAndMaterials') or not codigo_carpinteria.contains('MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES'):
		errores.append("La vista previa de Carpintería debe quedar al lado de la matriz de materiales.")
	if codigo_carpinteria.find('detalle.add_child(nombre)') < 0 or codigo_carpinteria.find('detalle.add_child(nombre)') > codigo_carpinteria.find('detalle.add_child(fila_vista_materiales)'):
		errores.append("El nombre del mueble debe aparecer antes del sprite y los materiales.")
	if codigo_carpinteria.find('detalle.add_child(fila_vista_materiales)') > codigo_carpinteria.find('detalle.add_child(encargar)'):
		errores.append("El botón Crear de Carpintería debe quedar debajo del sprite y los materiales.")
	if not codigo_tiendas.contains('columnas: int = MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO') or codigo_tiendas.contains('rellenar_huecos_materiales('):
		errores.append("El catálogo izquierdo de las tiendas debe conservar su distribución anterior.")
	var orden_tienda_nombre := codigo_tienda_ui.find("_detalle.add_child(_detalle_nombre)")
	var orden_tienda_sprite := codigo_tienda_ui.find("MENU_LAYOUT.crear_superficie_vista_previa(")
	var orden_tienda_accion := codigo_tienda_ui.find("_detalle.add_child(_detalle_accion)")
	if orden_tienda_nombre < 0 or orden_tienda_sprite <= orden_tienda_nombre or orden_tienda_accion <= orden_tienda_sprite:
		errores.append("La tienda debe ordenar nombre, sprite y acción con precio en el panel derecho.")
	if codigo_tienda_ui.contains("_detalle_descripcion"):
		errores.append("La tienda no debe mostrar una descripción en la columna derecha.")
	if not codigo_tienda_ui.contains('configurar_boton_accion_precio(_detalle_accion, "Comprar"'):
		errores.append("El botón de compra debe separar acción y precio.")
	var codigo_mercado_npc := FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd")
	var orden_mercado_nombre := codigo_mercado_npc.find("_detalle.add_child(_detalle_nombre)")
	var orden_mercado_sprite := codigo_mercado_npc.find("MENU_LAYOUT.crear_superficie_vista_previa(")
	var orden_mercado_accion := codigo_mercado_npc.find("_detalle.add_child(_detalle_accion)")
	if orden_mercado_nombre < 0 or orden_mercado_sprite <= orden_mercado_nombre or orden_mercado_accion <= orden_mercado_sprite:
		errores.append("El mercado NPC debe ordenar nombre, sprite y acción con precio en el panel derecho.")
	if not codigo_mercado_npc.contains('configurar_boton_accion_precio(_detalle_accion, accion'):
		errores.append("El mercado NPC debe conservar el precio junto a Comprar o Vender.")
	if codigo_mercado_npc.contains("_detalle_descripcion") or codigo_mercado_npc.contains('"%s · %s"'):
		errores.append("El mercado de NPC debe compartir título limpio y detalle sin descripción.")
	if not codigo_mercado_npc.contains('stock <= 0') or not codigo_mercado_npc.contains('"No quedan productos"'):
		errores.append("Los productos agotados deben quedar deshabilitados y mostrar el mensaje común.")
	if not codigo_mercado_npc.contains("configurar_boton_accion_precio(_detalle_accion"):
		errores.append("El mercado de NPC debe alinear Comprar y su precio.")
	if codigo_mercado_npc.find('_detalle.add_child(_detalle_nombre)') > codigo_mercado_npc.find('_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa('):
		errores.append("El Mercado NPC debe mostrar el nombre del producto antes del sprite.")
	if not codigo_tienda_ui.contains('str(_tienda.get("nombre", "Tienda"))'):
		errores.append("La cabecera de tienda debe mostrar el nombre del establecimiento.")
	if codigo_tienda_ui.find('_detalle.add_child(_detalle_nombre)') > codigo_tienda_ui.find('_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa('):
		errores.append("La tienda debe mostrar el nombre del producto antes del sprite.")
	if codigo_tienda_ui.contains('str(_tienda.get("nombre", "Tienda")) + " · "'):
		errores.append("El nombre del vendedor no debe aparecer junto al nombre de la tienda.")
	var codigo_admin := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_inventory.gd")
	if not codigo_admin.contains('["Con menú", "con_menu"]'):
		errores.append("El filtro Con menú debe agrupar los edificios por plantilla.")
	for grupo in ["TIENDAS", "DOS PANELES", "PERSONALIZADAS"]:
		if not codigo_admin.contains(grupo):
			errores.append("Falta el grupo visual de plantilla " + grupo + " en Admin.")
	var admin := load("res://scripts/ui/admin/admin_inventory.gd") as Script
	if admin == null:
		errores.append("No se pudo cargar el clasificador de plantillas del Admin.")
		return
	var instancia: Object = admin.new()
	for servicio in ["yunque", "viaje_reinos", "consejo", "cocina"]:
		if not bool(instancia.call("_servicio_tiene_interfaz_registrada", servicio)):
			errores.append("El panel Admin debe reconocer el servicio " + servicio + ".")
	for caso in [
		[{"id":"panaderia", "acciones":[]}, "tienda"],
		[{"id":"carpinteria", "acciones":[]}, "tienda"],
		[{"id":"herbolario", "acciones":[]}, "tienda"],
		[{"id":"clinica", "acciones":[{"servicio":"clinica"}]}, "tienda"],
		[{"id":"biblioteca", "acciones":[]}, "sin_menu"],
		[{"id":"archivo_real", "acciones":[]}, "sin_menu"],
		[{"id":"escuela", "acciones":[]}, "sin_menu"],
		[{"id":"castillo", "acciones":[]}, "sin_menu"],
		[{"id":"forja", "acciones":[{"servicio":"forja"}, {"servicio":"horno"}, {"servicio":"yunque"}]}, "tienda"],
		[{"id":"centro_expediciones", "acciones":[{"servicio":"viaje_reinos"}]}, "dos_paneles"],
		[{"id":"sala_consejo", "acciones":[{"servicio":"consejo"}]}, "personalizada"]
	]:
		var edificio: Dictionary = caso[0]
		var esperado: String = caso[1]
		if str(instancia.call("_obtener_plantilla_edificio", edificio)) != esperado:
			errores.append("Clasificación incorrecta de plantilla para " + str(edificio.get("id", "")) + ".")
	instancia.free()


func _comprobar_servicios_reactivados(errores: Array[String]) -> void:
	var codigo_reino := FileAccess.get_file_as_string("res://scripts/world/kingdoms/reino_torres.gd")
	if codigo_reino.contains("Menús desactivados temporalmente"):
		errores.append("Los servicios existentes no deben quedar bloqueados por la antigua desactivación temporal.")
	if codigo_reino.contains('tipo in ["pasaje_exterior", "taberna", "escuela", "biblioteca", "clinica"]'):
		errores.append("Biblioteca, clínica, taberna y escuela deben permitir abrir sus interfaces.")


func _comprobar_servicios_visibles_en_admin(errores: Array[String]) -> void:
	var codigo_admin := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_inventory.gd")
	var codigo_posada := FileAccess.get_file_as_string("res://scripts/world/kingdoms/posada_system.gd")
	var codigo_carpinteria := FileAccess.get_file_as_string("res://scripts/ui/services/carpentry_service_panel.gd")
	var codigo_catalogo_muebles := FileAccess.get_file_as_string("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
	var codigo_tienda := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	if codigo_posada.contains("Tienda de muebles") or codigo_posada.contains("func _comprar_mueble_posada("):
		errores.append("La Posada ya no debe vender muebles ni conservar su transacción de compra.")
	if codigo_tienda.contains("ShopKitchenFurnitureCard") or codigo_tienda.contains("func _comprar_mueble_cocina("):
		errores.append("Forja tampoco debe vender la cocina como excepción de la tienda.")
	if not codigo_catalogo_muebles.contains('"id": "escritorio"') or not codigo_catalogo_muebles.contains('"id": COCINA_ID') or not codigo_catalogo_muebles.contains('"madera": 5') or not codigo_catalogo_muebles.contains("COCINA_MADERA := 8"):
		errores.append("El catálogo compartido debe incluir escritorio y cocina con sus costes de madera.")
	if not codigo_carpinteria.contains("CATALOGO_CARPINTERIA: Array[Dictionary] = POSADA_FURNITURE_CATALOG.CATALOGO_MUEBLES"):
		errores.append("Carpintería debe usar el catálogo canónico de muebles de Posada.")
	if not codigo_carpinteria.contains('encargar.text = "Crear"') or not codigo_carpinteria.contains('disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1'):
		errores.append("Carpintería debe fabricar muebles y entregarlos al almacén de la habitación.")
	if not codigo_carpinteria.contains('"escritorio": return MUEBLE_ESCRITORIO') or not codigo_carpinteria.contains('"cocina": return MUEBLE_COCINA'):
		errores.append("Escritorio y Cocina deben tener sprites en el catálogo de Carpintería.")
	if not codigo_admin.contains('if edificio_id == "posada" and servicio in ["posada", "cocina"]') or not codigo_admin.contains("_inventario.cerrar()"):
		errores.append("La interfaz Admin debe cerrarse antes de abrir la ventana independiente de Posada.")
	if not codigo_posada.contains("MENU_LAYOUT.ANCHO_MODAL_TIENDA") or not codigo_posada.contains("MENU_LAYOUT.ALTO_MODAL_TIENDA"):
		errores.append("Las vistas de Posada deben compartir las dimensiones responsive de la plantilla Tienda.")
	if codigo_posada.contains("Vector2(310, 0)") or codigo_posada.contains("Vector2(660, 0)"):
		errores.append("Las vistas de Posada no deben conservar tamaños independientes de la plantilla Tienda.")
	for servicio in [
		'"nombre":"Reparar y fabricar","servicio":"forja"',
		'"nombre":"Fundir minerales","servicio":"horno"',
		'"nombre":"Cocina","servicio":"cocina"',
		'"nombre":"Yunque","servicio":"yunque"',
		'"nombre":"Registro del Consejo","servicio":"consejo"',
		'"servicio":"cuartel_armas"',
		'"servicio":"cuartel_entrenamiento"',
		'"servicio":"carpinteria"',
		'"servicio":"herbolario_elaboracion"',
		'"servicio":"herbolario_procesamiento"',
		'"servicio":"clinica"',
		'"servicio":"taberna"'
	]:
		if not codigo_admin.contains(servicio):
			errores.append("El panel Admin debe ofrecer el acceso al servicio " + servicio + ".")
	if not codigo_admin.contains('"cuartel_armas"') or not codigo_admin.contains('"cuartel_entrenamiento"'):
		errores.append("El Cuartel debe exponer sus interfaces de Arsenal y entrenamiento.")
	if codigo_admin.contains('"servicio":"cuartel_licencia"'):
		errores.append("Admin no debe ofrecer Licencias como sección separada del Arsenal.")
	var codigo_servicios := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	if codigo_servicios.contains("Preparar equipo") or codigo_servicios.contains("Última expedición") or codigo_servicios.contains("func _construir_misiones_expedicion"):
		errores.append("El Centro de Expediciones no debe mostrar preparación, resumen ni misiones.")
	var inicio_arsenal := codigo_servicios.find("func _construir_cuartel_armas()")
	var inicio_detalle_arma := codigo_servicios.find("func _mostrar_detalle_arma(", inicio_arsenal)
	var cuerpo_arsenal := codigo_servicios.substr(inicio_arsenal, inicio_detalle_arma - inicio_arsenal)
	if inicio_arsenal < 0 or cuerpo_arsenal.find("if not _tiene_licencia_espadas()") < 0 or cuerpo_arsenal.find("_mostrar_compra_licencia_cuartel()") < 0:
		errores.append("El Arsenal debe presentar primero la compra de licencia si no está adquirida.")
	var inicio_compra_licencia := codigo_servicios.find("func _mostrar_compra_licencia_cuartel()")
	var fin_compra_licencia := codigo_servicios.find("func _construir_cuartel_licencia(", inicio_compra_licencia)
	var cuerpo_compra_licencia := codigo_servicios.substr(inicio_compra_licencia, fin_compra_licencia - inicio_compra_licencia)
	if inicio_compra_licencia < 0 or cuerpo_compra_licencia.find("BuySwordLicense") < 0:
		errores.append("La pantalla de Arsenal debe ofrecer el botón de compra de licencia.")
	var inicio_entrenamiento := codigo_servicios.find("func _construir_cuartel_entrenamiento()")
	var fin_entrenamiento := codigo_servicios.find("func _crear_seccion_entrenamiento(", inicio_entrenamiento)
	var cuerpo_entrenamiento := codigo_servicios.substr(inicio_entrenamiento, fin_entrenamiento - inicio_entrenamiento)
	if inicio_entrenamiento < 0 or cuerpo_entrenamiento.find("if not _tiene_licencia_espadas()") < 0:
		errores.append("El entrenamiento debe requerir la misma licencia del Arsenal.")
	if not codigo_admin.contains('"id":"panaderia","nombre":"Panadería","sprite":"Panaderia.png","acciones":[]'):
		errores.append("La Panadería debe conservar únicamente su tienda, sin recuperar Mostrador/Producción.")
	if not codigo_admin.contains('"forja"') or not codigo_admin.contains('if _edificio_tiene_tienda(_edificio_seleccionado) and servicio_accion == _edificio_seleccionado and servicio_accion in ["taberna", "clinica"]'):
		errores.append("Admin no debe ocultar el acceso de Forja detrás del botón Tienda.")
	if codigo_admin.contains('"laboratorio_forja"') or codigo_admin.contains('"taberna_sala"') or codigo_admin.contains('"nombre":"Viajar entre reinos"'):
		errores.append("Admin no debe ofrecer inspección de Estudio Oris, viaje entre reinos ni Sala común de Taberna.")
	if not codigo_admin.contains('"id":"casa_estudio","nombre":"Estudio Oris","sprite":"Casa_de_Estudio_Oris.png","acciones":[]'):
		errores.append("El Estudio Oris debe quedar sin el acceso de inspección en Admin.")
	if not codigo_admin.contains('"id":"centro_expediciones","nombre":"Centro de Expediciones","sprite":"Centro de Expediciones.png","acciones":[{"nombre":"Expediciones","servicio":"centro_expediciones"}]'):
		errores.append("Centro de Expediciones debe conservar Expediciones y quitar Viajar entre reinos del panel Admin.")
	if not codigo_admin.contains('"id":"taberna","nombre":"Taberna","sprite":"Taberna.png","acciones":[{"nombre":"Tienda","servicio":"taberna"}]'):
		errores.append("Taberna debe conservar únicamente su tienda en el panel Admin.")
	if not codigo_admin.contains('"horno"'):
		errores.append("El registro de servicios Admin debe reconocer el horno.")
	var codigo_reino := FileAccess.get_file_as_string("res://scripts/world/kingdoms/reino_torres.gd")
	for vivienda_id in [
		"casa_bruna", "casa_elian", "casa_darven", "casa_saira", "casa_narel", "casa_granjeros",
		"casa_vacia_01", "casa_vacia_02", "casa_vacia_03", "casa_vacia_04", "casa_vacia_05",
		"casa_vacia_06", "casa_vacia_07", "casa_vacia_08", "casa_vacia_10", "casa_vacia_11"
	]:
		if not codigo_admin.contains('"id":"' + vivienda_id + '","nombre"'):
			errores.append("Admin debe incluir el interior de " + vivienda_id + ".")
		if not codigo_reino.contains('"id":"' + vivienda_id + '","nombre"'):
			errores.append("Torres debe conservar la entrada física de " + vivienda_id + ".")
	if not codigo_reino.contains('const KITCHEN_COOKING_MINIGAME_SCENE: PackedScene = preload("res://scenes/ui/cooking/kitchen_cooking_minigame.tscn")') or not codigo_reino.contains('call_deferred("_abrir_minijuego_cocina_admin")') or not codigo_reino.contains("func _abrir_minijuego_cocina_admin()"):
		errores.append("Admin debe poder abrir el minijuego real de la cocina en Posada.")
	if not codigo_reino.contains('const ANVIL_FORGING_MINIGAME_SCENE: PackedScene = preload("res://scenes/ui/crafting/anvil_forging_minigame.tscn")'):
		errores.append("El yunque debe reutilizar su escena real de minijuego.")
	if not codigo_reino.contains('call_deferred("_abrir_minijuego_yunque_admin")') or not codigo_reino.contains("func _abrir_minijuego_yunque_admin()"):
		errores.append("Admin debe poder abrir directamente el minijuego del yunque.")
	if codigo_reino.contains("_abrir_laboratorio_forja_admin") or codigo_reino.contains("_abrir_viaje_reinos_desde_admin") or codigo_reino.contains("taberna_sala"):
		errores.append("No deben quedar rutas administrativas para inspección, viaje entre reinos ni Sala común.")
	if not codigo_reino.contains('if tipo == "viaje_reinos":') or not codigo_reino.contains('main.call("_abrir_menu_viaje_reinos")'):
		errores.append("El acceso físico normal al viaje entre reinos debe mantenerse en el Centro de Expediciones.")
	if not codigo_reino.contains("_al_resolver_minijuego_yunque_admin") or not codigo_reino.contains("_al_cancelar_minijuego_yunque_admin") or not codigo_reino.contains("_restaurar_estado_minijuego_yunque_admin"):
		errores.append("El minijuego de prueba debe restaurar el control del jugador al terminar o cancelar.")
	var codigo_yunque := FileAccess.get_file_as_string("res://scripts/ui/crafting/anvil_forging_minigame.gd")
	var codigo_cocina_minijuego := FileAccess.get_file_as_string("res://scripts/ui/cooking/kitchen_cooking_minigame.gd")
	for codigo_minijuego in [codigo_yunque, codigo_cocina_minijuego]:
		if not codigo_minijuego.contains('const UI_HEADER_LAYOUT = preload("res://scripts/ui/ui_header_layout.gd")') or not codigo_minijuego.contains("UI_HEADER_LAYOUT.crear_encabezado("):
			errores.append("Los minijuegos de Yunque y Cocina deben usar el encabezado común.")
		if not codigo_minijuego.contains("panel_saldo.visible = false"):
			errores.append("Los minijuegos sin economía no deben mostrar un saldo vacío en su encabezado.")
	if codigo_servicios.contains('"taberna": _construir_taberna()') or codigo_servicios.contains("func _construir_taberna()") or codigo_servicios.contains("Sala común"):
		errores.append("La pantalla Sala común de la Taberna debe retirarse de BuildingServiceUI.")
	for servicio_retirado in ['"servicio":"biblioteca"', '"servicio":"archivo_historia"', '"servicio":"escuela"']:
		if codigo_admin.contains(servicio_retirado):
			errores.append("El Admin no debe ofrecer interfaces retiradas: " + servicio_retirado + ".")


func _cargar_catalogo_prueba(
	world_items: GarliaWorldItems,
	id_madera: String,
	id_piedra: String,
	id_espada_madera: String,
	id_espada_piedra: String
) -> void:
	var filas: Array[Dictionary] = []
	_agregar_item(filas, id_madera, "Madera", "recurso")
	_agregar_item(filas, id_piedra, "Piedra Mediana", "recurso")
	_agregar_item(filas, id_espada_madera, "Espada de Madera", "arma")
	_agregar_item(filas, id_espada_piedra, "Espada de Piedra", "arma")
	world_items._procesar_catalogo(filas, "test_catalog", false)


func _agregar_item(filas: Array[Dictionary], item_id: String, nombre: String, tipo: String) -> void:
	if item_id.strip_edges().is_empty():
		return
	filas.append({
		"item_id": item_id,
		"tipo": tipo,
		"max_stack": 1,
		"propiedades": {},
		"item": {"id": item_id, "nombre": nombre}
	})


func _comprobar_materiales_reparacion(
	ui: BuildingServiceUI,
	id_madera: String,
	id_piedra: String,
	errores: Array[String]
) -> void:
	if str(ui.call("_material_reparacion", {"nombre": "Hacha de madera"})) != id_madera:
		errores.append("El material de reparación de madera debe resolverse desde el catálogo.")
	if str(ui.call("_material_reparacion", {"nombre": "Pico de piedra"})) != id_piedra:
		errores.append("El material de reparación de piedra debe resolverse desde el catálogo.")


func _comprobar_catalogo_armas(
	ui: BuildingServiceUI,
	id_espada_madera: String,
	id_espada_piedra: String,
	errores: Array[String]
) -> void:
	var armas: Array = ui.call("_obtener_catalogo_armas_cuartel")
	if armas.size() != 2:
		errores.append("El cuartel debe mostrar las dos espadas disponibles en el catálogo.")
		return
	var madera: Dictionary = armas[0]
	var piedra: Dictionary = armas[1]
	if str(madera.get("id", "")) != id_espada_madera or str(madera.get("nombre", "")) != "Espada de Madera":
		errores.append("La espada de madera debe conservar su identidad canónica.")
	if str(piedra.get("id", "")) != id_espada_piedra or str(piedra.get("nombre", "")) != "Espada de Piedra":
		errores.append("La espada de piedra debe conservar su identidad canónica.")
	if int(madera.get("precio", 0)) != 30 or int(piedra.get("precio", 0)) != 60:
		errores.append("La migración de IDs no debe alterar los precios propios del cuartel.")
