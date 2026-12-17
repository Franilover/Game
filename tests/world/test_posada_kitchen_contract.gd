extends Node

const KitchenScript = preload("res://scripts/ui/cooking/kitchen_cooking_minigame.gd")
const WorldInteractableScript = preload("res://scripts/gameplay/interaction/world_interactable.gd")
const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")
const PosadaFurnitureCatalog = preload("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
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
	_comprobar(PosadaFurnitureCatalog.COCINA_PRECIO == 120, "El precio de la cocina debe mantenerse centralizado en el catálogo compartido.")
	var catalogo_muebles: Array[Dictionary] = PosadaFurnitureCatalog.obtener_catalogo_muebles()
	_comprobar(catalogo_muebles.size() == 6, "El catálogo compartido debe conservar las seis definiciones actuales de mobiliario.")
	var mesa := PosadaFurnitureCatalog.obtener_mueble("mesa")
	_comprobar(str(mesa.get("nombre", "")) == "Mesa" and int(mesa.get("precio", -1)) == 35, "La definición de Mesa debe proceder del catálogo compartido.")
	var copia_catalogo := PosadaFurnitureCatalog.obtener_catalogo_muebles()
	copia_catalogo[0]["precio"] = 0
	_comprobar(int(PosadaFurnitureCatalog.obtener_mueble("mesa").get("precio", -1)) == 35, "Modificar una copia del catálogo no debe alterar su definición canónica.")
	_comprobar(PosadaFurnitureCatalog.obtener_mueble("mueble_inexistente").is_empty(), "El catálogo debe devolver una definición vacía para identificadores desconocidos.")
	var flags: Dictionary = {"dia_actual": 3, "posada_estado": {"muebles_disponibles": {"mesa": 2}}}
	PosadaFurnitureCatalog.agregar_unidad_cocina(flags)
	PosadaFurnitureCatalog.agregar_unidad_cocina(flags)
	var estado: Dictionary = flags.get(PosadaFurnitureCatalog.POSADA_ESTADO_FLAG, {})
	var muebles: Dictionary = estado.get("muebles_disponibles", {})
	_comprobar(int(muebles.get(PosadaFurnitureCatalog.COCINA_ID, 0)) == 2, "Cada compra debe añadirse al inventario persistente de muebles de la Posada.")
	_comprobar(int(muebles.get("mesa", 0)) == 2, "Comprar la cocina no debe reemplazar ni perder otros muebles guardados.")
	_comprobar(int(flags.get("dia_actual", 0)) == 3, "Comprar la cocina debe conservar el resto de flags de la partida.")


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
