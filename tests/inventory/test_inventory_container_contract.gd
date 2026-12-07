extends Node

const ChestScript = preload("res://scripts/ui/inventory/hogar_chest_inventory.gd")
const WorldItemScript = preload("res://scripts/world/entities/world_item.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var chest := ChestScript.new()
	var base := {"id": "carta_id", "nombre": "Carta", "max_stack": 10, "cantidad": 1}
	var ejemplar := base.duplicate(true)
	ejemplar["es_ejemplar"] = true
	ejemplar["ejemplar_id"] = "carta_elian"

	if chest._puede_apilar(base, ejemplar):
		errores.append("El cofre permitió apilar un ejemplar con su objeto base.")
	if chest._puede_apilar(ejemplar, ejemplar):
		errores.append("El cofre permitió fusionar dos ejemplares.")
	var ejemplar_por_id := base.duplicate(true)
	ejemplar_por_id["ejemplar_id"] = "carta_unica"
	if chest._puede_apilar(base, ejemplar_por_id):
		errores.append("El cofre ignoró ejemplar_id al apilar.")

	var sin_identidad := {"nombre": "Madera", "cantidad": 1, "max_stack": 10}
	var identificado := {"id": "madera_id", "nombre": "Madera", "cantidad": 1, "max_stack": 10}
	if chest._puede_apilar(sin_identidad, identificado):
		errores.append("El cofre fusionó un objeto sin ID con uno identificado.")
	if chest._puede_apilar(identificado, {"id": "otro_id", "nombre": "Madera", "max_stack": 10}):
		errores.append("El cofre fusionó identidades distintas por compartir nombre.")
	if not chest._puede_apilar(
		{"id": "", "item_id": "madera_id", "nombre": "Madera", "max_stack": 10},
		identificado
	):
		errores.append("El cofre no reconoció item_id cuando id estaba vacío.")
	if not chest._puede_apilar(sin_identidad, {"nombre": "Madera", "max_stack": 10}):
		errores.append("Se perdió la compatibilidad de objetos legacy sin ID.")

	var contenedor := Node.new()
	chest._contenedor = contenedor
	if not chest._tiene_contenedor_activo():
		errores.append("No reconoció la ruta de cofre abierto mediante contenedor.")
	contenedor.free()
	chest._contenedor = null
	if chest._tiene_contenedor_activo():
		errores.append("Reconoció un cofre sin contenedor activo.")

	var world_item := WorldItemScript.new()
	if world_item._obtener_item_id({"id": "", "item_id": "canonico"}) != "canonico":
		errores.append("La recogida no priorizó item_id cuando id estaba vacío.")
	if world_item._obtener_item_id({"id": "legacy", "item_id": ""}) != "legacy":
		errores.append("La recogida perdió compatibilidad con id legacy.")
	world_item.free()
	chest.free()

	if not errores.is_empty():
		for error in errores:
			push_error("InventoryContainerContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("InventoryContainerContract: PASS")
	get_tree().quit(0)
