extends Node

const RuntimeScript = preload("res://scripts/gameplay/inventory/inventory_runtime.gd")
const CraftingScript = preload("res://scripts/ui/crafting/crafting.gd")
const ControllerScript = preload("res://scripts/gameplay/inventory/inventory_controller.gd")
const HerbalistStationPanelScript = preload("res://scripts/ui/services/herbalist_station_panel.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = []
	var runtime := RuntimeScript.new() as InventoryRuntime
	var items: Array = []
	for i in range(18):
		items.append({})
	items[6] = {"id": "wood", "item_id": "", "nombre": "Madera", "cantidad": 2, "max_stack": 10}
	items[7] = {"id": "wood", "item_id": "wood", "nombre": "Madera", "cantidad": 2, "max_stack": 10}
	runtime.establecer_items(items)


	var ingredients: Array = [
		{"item_id": "wood", "cantidad": 2},
		{"item_id": "wood", "cantidad": 1}
	]
	var output := {"id": "plank", "item_id": "plank", "nombre": "Tabla", "cantidad": 2, "max_stack": 10}
	if not runtime.fabricar(ingredients, output):
		errors.append("No fabricó una receta válida repartida entre dos pilas.")
	var wood_left := 0
	var planks := 0
	for item in runtime.state.items:
		var item_id := str(item.get("item_id", item.get("id", "")))
		if item_id == "wood":
			wood_left += int(item.get("cantidad", 1))
		elif item_id == "plank":
			planks += int(item.get("cantidad", 0))
	if wood_left != 1 or planks != 2:
		errors.append("La fabricación válida no conservó las cantidades exactas.")


	var before_missing := runtime.state.items.duplicate(true)
	if runtime.fabricar([{"item_id": "wood", "cantidad": 99}], output):
		errors.append("Fabricó una receta sin materiales suficientes.")
	if runtime.state.items != before_missing:
		errors.append("La receta rechazada por falta de materiales alteró el inventario.")


	var full_items: Array = []
	for i in range(18):
		full_items.append({"id": "occupied_%d" % i, "nombre": "Ocupado", "cantidad": 1, "max_stack": 1})
	full_items[6] = {"id": "wood", "item_id": "wood", "nombre": "Madera", "cantidad": 1, "max_stack": 10}
	runtime.establecer_items(full_items)
	var before_capacity := runtime.state.items.duplicate(true)
	var oversized_output := {"id": "heavy_output", "item_id": "heavy_output", "nombre": "Resultado", "cantidad": 2, "max_stack": 1}
	if runtime.fabricar([{"item_id": "wood", "cantidad": 1}], oversized_output):
		errors.append("Aceptó un resultado que no cabía tras consumir ingredientes.")
	if runtime.state.items != before_capacity:
		errors.append("El fallo por capacidad consumió materiales o alteró slots.")


	if runtime.fabricar([{"item_id": "", "cantidad": 1}], output):
		errors.append("Aceptó un ingrediente sin identidad.")
	if runtime.state.items != before_capacity:
		errors.append("La receta mal formada alteró el inventario.")

	# Una receta por item_id debe consumir el material común, no un ejemplar
	# único que hereda la identidad del mismo objeto base.
	var exemplar_items: Array = []
	for i in range(18):
		exemplar_items.append({})
	exemplar_items[6] = {
		"id": "wood",
		"item_id": "wood",
		"nombre": "Madera de recuerdo",
		"cantidad": 1,
		"max_stack": 1,
		"es_ejemplar": true,
		"ejemplar_id": "madera_unica"
	}
	exemplar_items[7] = {
		"id": "wood",
		"item_id": "wood",
		"nombre": "Madera",
		"cantidad": 2,
		"max_stack": 10
	}
	runtime.establecer_items(exemplar_items)
	if not runtime.fabricar([{"item_id": "wood", "cantidad": 1}], output):
		errors.append("No fabricó usando material común cuando también había un ejemplar.")
	if str(runtime.state.items[6].get("ejemplar_id", "")) != "madera_unica":
		errors.append("La receta consumió o alteró el ejemplar único.")
	if int(runtime.state.items[7].get("cantidad", 0)) != 1:
		errors.append("La receta no consumió primero el material común.")

	var only_exemplar: Array = []
	for i in range(18):
		only_exemplar.append({})
	only_exemplar[6] = exemplar_items[6].duplicate(true)
	var crafting_ui := CraftingScript.new() as CraftingUI
	var solo_ejemplar: Array[Dictionary] = [only_exemplar[6]]
	var cantidad_material := crafting_ui._obtener_cantidad_item(
		solo_ejemplar,
		"wood"
	)
	if cantidad_material != 0:
		errors.append("La interfaz contó un ejemplar único como material de receta.")
	var mezcla_materiales: Array[Dictionary] = [
		only_exemplar[6],
		{"id": "wood", "item_id": "wood", "nombre": "Madera", "cantidad": 3, "max_stack": 10}
	]
	if crafting_ui._obtener_cantidad_item(mezcla_materiales, "wood") != 3:
		errors.append("La interfaz no separó materiales comunes de ejemplares únicos.")
	var receta_repetida := {
		"ingredientes": [
			{"item_id": "wood", "cantidad": 2},
			{"item_id": "wood", "cantidad": 2}
		]
	}
	var stock_insuficiente: Array[Dictionary] = [
		{"id": "wood", "item_id": "wood", "cantidad": 3, "max_stack": 10}
	]
	if crafting_ui._puede_craftear(receta_repetida, stock_insuficiente):
		errors.append("La interfaz permitió fabricar con requisitos repetidos cuyo total supera el stock.")
	var stock_suficiente: Array[Dictionary] = [
		{"id": "wood", "item_id": "wood", "cantidad": 4, "max_stack": 10}
	]
	if not crafting_ui._puede_craftear(receta_repetida, stock_suficiente):
		errors.append("La interfaz rechazó requisitos repetidos cuando el total sí estaba disponible.")
	var receta_invalida := {"ingredientes": [{"item_id": "wood", "cantidad": 0}]}
	if crafting_ui._puede_craftear(receta_invalida, stock_suficiente):
		errors.append("La interfaz aceptó una receta con cantidad de ingrediente no positiva.")
	if crafting_ui._es_receta_exclusiva_estacion({"propiedades": {}, "categoria": "herramientas"}):
		errors.append("Una receta general fue marcada como exclusiva de estación.")
	if not crafting_ui._es_receta_exclusiva_estacion({"propiedades": {"edificio_id": "forja", "actividad_clave": "fabricar_herramienta"}}):
		errors.append("Una receta asignada explícitamente a la forja apareció como crafteo general.")
	if not crafting_ui._es_receta_exclusiva_estacion({"propiedades": {"estacion": "herbolario"}}):
		errors.append("Una receta del Herbolario apareció como crafteo general.")
	if crafting_ui._es_receta_exclusiva_estacion({"propiedades": {"estacion": "mano"}, "categoria": "herramienta"}):
		errors.append("Una receta de fabricación manual fue ocultada del inventario.")
	crafting_ui.free()

	# Las estaciones usan la misma transacción, sin depender del input gate.
	var controller := ControllerScript.new() as InventoryController
	var controller_items: Array = []
	for i in range(18):
		controller_items.append({})
	controller_items[6] = {"id": "wood", "item_id": "wood", "nombre": "Madera", "cantidad": 2, "max_stack": 10}
	controller.runtime.establecer_items(controller_items)
	var controller_before: Array = controller.runtime.state.items.duplicate(true)
	if controller.fabricar_desde_ui([{"item_id": "wood", "cantidad": 3}], output):
		errors.append("La estación aceptó una fabricación sin stock suficiente.")
	if controller.runtime.state.items != controller_before:
		errors.append("La estación alteró el inventario al fallar una fabricación.")
	if not controller.fabricar_desde_ui([{"item_id": "wood", "cantidad": 2}], output):
		errors.append("La estación no pudo completar una fabricación válida.")
	var madera_restante := 0
	var tablas_estacion := 0
	for objeto in controller.runtime.state.items:
		var identidad := str(objeto.get("item_id", objeto.get("id", "")))
		if identidad == "wood":
			madera_restante += int(objeto.get("cantidad", 1))
		elif identidad == "plank":
			tablas_estacion += int(objeto.get("cantidad", 0))
	if madera_restante != 0:
		errors.append("La estación no consumió todos los ingredientes de la fabricación válida.")
	if tablas_estacion != 2:
		errors.append("La estación no entregó el resultado de la fabricación.")
	controller.free()

	var herbalist_ui := HerbalistStationPanelScript.new() as HerbalistStationPanel
	var requisitos_estacion: Dictionary = herbalist_ui._obtener_requisitos_receta_estacion({
		"ingredientes": [
			{"item_id": "wood", "cantidad": 2},
			{"item_id": "wood", "cantidad": 2}
		]
	})
	if not bool(requisitos_estacion.get("valida", false)):
		errors.append("La mesa botánica rechazó requisitos repetidos válidos.")
	else:
		var requisitos_agrupados: Array = requisitos_estacion.get("requisitos", [])
		if requisitos_agrupados.size() != 1 or int((requisitos_agrupados[0] as Dictionary).get("cantidad", 0)) != 4:
			errors.append("La mesa botánica no agrupó los requisitos repetidos.")
	var requisitos_invalidos: Dictionary = herbalist_ui._obtener_requisitos_receta_estacion({
		"ingredientes": [{"item_id": "wood", "cantidad": 0}]
	})
	if bool(requisitos_invalidos.get("valida", false)):
		errors.append("La mesa botánica aceptó una cantidad de ingrediente no positiva.")
	# HerbalistStationPanel es RefCounted y se libera automáticamente al salir del test.

	runtime.establecer_items(only_exemplar)
	var before_exemplar := runtime.state.items.duplicate(true)
	if runtime.fabricar([{"item_id": "wood", "cantidad": 1}], output):
		errors.append("Fabricó una receta consumiendo únicamente un ejemplar.")
	if runtime.state.items != before_exemplar:
		errors.append("El rechazo de receta alteró el ejemplar único.")


	if not errors.is_empty():
		for error in errors:
			push_error("InventoryCraftingTransaction: FAIL: " + error)
		get_tree().quit(1)
		return
	print("InventoryCraftingTransaction: PASS")
	get_tree().quit(0)
