extends Node

const KitchenScript = preload("res://scripts/ui/cooking/kitchen_cooking_minigame.gd")
const WorldInteractableScript = preload("res://scripts/gameplay/interaction/world_interactable.gd")
const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")
const PosadaFurnitureCatalog = preload("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
const CarpentryServicePanel = preload("res://scripts/ui/services/carpentry_service_panel.gd")
const ItemIconResolver = preload("res://scripts/ui/item_icon_resolver.gd")

var _errores: Array[String] = []


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	_comprobar_recetas_y_calidad()
	_comprobar_interaccion_cocina()
	_comprobar_mueble_colocable_y_persistible()
	if _errores.is_empty():
		print("PosadaKitchenContract: PASS")
		get_tree().quit(0)
		return
	for error in _errores:
		push_error("PosadaKitchenContract: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_recetas_y_calidad() -> void:
	var receta_pan := {
		"propiedades": {"estacion": "panaderia", "tipo_proceso": "horneado"}
	}
	var receta_cocina := {
		"propiedades": {"estacion": "cocina", "tipo_proceso": "coccion"}
	}
	var receta_molino := {
		"propiedades": {"estacion": "molino", "tipo_proceso": "molienda"}
	}
	_comprobar(KitchenScript.es_receta_de_cocina(receta_pan), "La cocina debe aceptar la receta canónica de horneado de pan.")
	_comprobar(ItemIconResolver.tiene_icono({"nombre": "Pan"}), "El icono de Pan debe incluirse en los recursos exportados para cocinar sin depender del escaneo de archivos.")
	_comprobar(KitchenScript.es_receta_de_cocina(receta_cocina), "La cocina debe aceptar recetas asignadas explícitamente a la estación cocina.")
	_comprobar(not KitchenScript.es_receta_de_cocina(receta_molino), "La cocina no debe apropiarse de procesos de otras estaciones.")
	_comprobar(KitchenScript.requiere_formado({"propiedades": {"etapas": ["amasar", "formar", "hornear"]}}), "Las recetas que declaren la etapa formar deben ejecutarla.")
	_comprobar(not KitchenScript.requiere_formado({"propiedades": {"etapas": ["amasar", "hornear"]}}), "Las recetas sin formado no deben ejecutar esa etapa.")
	_comprobar(KitchenScript.requiere_formado({"propiedades": {"tipo_proceso": "horneado"}}), "Las recetas antiguas de horneado deben conservar compatibilidad.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.0, 3) == "fallida", "Una mezcla incompleta debe fallar.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 1) == "defectuosa", "Un único acierto de calor debe producir calidad defectuosa.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 2) == "buena", "Dos aciertos deben producir buena calidad.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 3) == "excelente", "Tres aciertos deben producir calidad excelente.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 3, 300.0) == "fallida", "Una masa mal formada debe arruinar la preparación aunque el horneado sea perfecto.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 3, 430.0) == "defectuosa", "Un formado incompleto debe reducir la calidad.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 3, 520.0) == "buena", "Un formado suficiente pero impreciso debe limitar la calidad.")
	_comprobar(KitchenScript.calcular_calidad(TAU * 1.25, 3, 620.0) == "excelente", "Un formado completo y un horneado perfecto deben producir calidad excelente.")
	var catalogo_muebles: Array[Dictionary] = PosadaFurnitureCatalog.obtener_catalogo_muebles()
	_comprobar(catalogo_muebles.size() == 6, "El catálogo de Carpintería debe ofrecer seis muebles para la Posada.")
	var ids_carpinteria: Dictionary = {}
	for mueble: Dictionary in CarpentryServicePanel.CATALOGO_CARPINTERIA:
		var id := str(mueble.get("id", ""))
		ids_carpinteria[id] = true
		_comprobar(int(mueble.get("madera", 0)) > 0, "Cada mueble debe tener un coste positivo en madera: " + id)
	for id in ["silla", "mesa", "cofre", "armario", "escritorio", PosadaFurnitureCatalog.COCINA_ID]:
		_comprobar(ids_carpinteria.has(id), "La Carpintería debe fabricar y almacenar el mueble " + id + ".")
	var cocina := PosadaFurnitureCatalog.obtener_mueble(PosadaFurnitureCatalog.COCINA_ID)
	_comprobar(int(cocina.get("madera", 0)) == PosadaFurnitureCatalog.COCINA_MADERA, "La cocina debe usar el coste de madera centralizado.")
	var mesa := PosadaFurnitureCatalog.obtener_mueble("mesa")
	_comprobar(str(mesa.get("nombre", "")) == "Mesa" and int(mesa.get("madera", -1)) == 3, "La definición de Mesa debe proceder del catálogo compartido.")
	var copia_catalogo := PosadaFurnitureCatalog.obtener_catalogo_muebles()
	copia_catalogo[0]["madera"] = 0
	_comprobar(int(PosadaFurnitureCatalog.obtener_mueble("silla").get("madera", -1)) == 2, "Modificar una copia del catálogo no debe alterar su definición canónica.")
	_comprobar(PosadaFurnitureCatalog.obtener_mueble("mueble_inexistente").is_empty(), "El catálogo debe devolver una definición vacía para identificadores desconocidos.")

	var codigo_posada := FileAccess.get_file_as_string("res://scripts/world/kingdoms/posada_system.gd")
	var codigo_carpinteria := FileAccess.get_file_as_string("res://scripts/ui/services/carpentry_service_panel.gd")
	var codigo_tienda := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	_comprobar(not codigo_posada.contains("Tienda de muebles"), "La Posada no debe ofrecer compras de mobiliario.")
	_comprobar(not codigo_posada.contains("func _comprar_mueble_posada("), "La Posada no debe conservar una transacción de compra de muebles.")
	_comprobar(not codigo_tienda.contains("func _comprar_mueble_cocina(") and not codigo_tienda.contains("ShopKitchenFurnitureCard"), "Forja no debe vender la cocina como una compra especial.")
	_comprobar(codigo_carpinteria.contains('encargar.text = "Crear"') and codigo_carpinteria.contains('disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1'), "Carpintería debe fabricar y depositar los muebles en el almacén de la Posada.")
	var panel_carpinteria := CarpentryServicePanel.new()
	_comprobar(panel_carpinteria.call("_obtener_icono_mueble", "escritorio", "Escritorio") != null, "El escritorio debe tener un sprite en el catálogo de Carpintería.")
	_comprobar(panel_carpinteria.call("_obtener_icono_mueble", "cocina", "Cocina") != null, "La cocina debe tener un sprite en el catálogo de Carpintería.")
	panel_carpinteria.free()


func _comprobar_interaccion_cocina() -> void:
	var objetivo := WorldInteractableScript.new() as Node2D
	add_child(objetivo)
	objetivo.call("configurar_cocina")
	_comprobar(objetivo.is_in_group("interactable"), "El objetivo de cocina debe registrarse en el sistema de interacción.")
	_comprobar(str(objetivo.call("get_interaction_text")) == "Cocinar", "La interacción debe mostrar la acción Cocinar.")
	var jugador := Node2D.new()
	add_child(jugador)
	jugador.global_position = objetivo.global_position
	_comprobar(bool(objetivo.call("can_interact", jugador)), "El mueble debe aceptar la interacción dentro de su radio.")
	objetivo.queue_free()
	jugador.queue_free()


func _comprobar_mueble_colocable_y_persistible() -> void:
	var controlador := ReinoTorresScript.new()
	var habitacion := Node2D.new()
	add_child(habitacion)
	var cocina := controlador.call(
		"_crear_mueble_dinamico_posada",
		habitacion,
		PosadaFurnitureCatalog.COCINA_ID,
		"CocinaContrato",
		Vector2(100.0, 80.0),
		Vector2(0.9, 0.9)
	) as Sprite2D
	_comprobar(is_instance_valid(cocina), "El editor de la Posada debe poder crear el sprite de cocina.")
	if is_instance_valid(cocina):
		_comprobar(cocina.texture != null, "La cocina debe usar el sprite subido por el usuario.")
		_comprobar(str(cocina.get_meta("posada_mueble_id", "")) == PosadaFurnitureCatalog.COCINA_ID, "La cocina debe identificarse como mobiliario editable.")
		var nombre_objetivo := str(cocina.get_meta("posada_interaccion_node", ""))
		var objetivo := habitacion.get_node_or_null(NodePath(nombre_objetivo))
		_comprobar(is_instance_valid(objetivo), "La cocina colocada debe crear su objetivo de interacción.")
		if is_instance_valid(objetivo):
			_comprobar(str(objetivo.call("get_interaction_text")) == "Cocinar", "La cocina restaurada/colocada debe conservar la acción Cocinar.")
	controlador.free()
	habitacion.queue_free()


func _comprobar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		_errores.append(mensaje)
