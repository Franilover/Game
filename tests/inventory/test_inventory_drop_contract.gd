extends Node

const InventoryControllerScript = preload("res://scripts/gameplay/inventory/inventory_controller.gd")
const WorldItemsScript = preload("res://scripts/infrastructure/garlia_world_items.gd")


class FakeWorldItems extends GarliaWorldItems:
	var aceptar_colocacion: bool = false
	var ultimo_objeto: Dictionary = {}

	func colocar_objeto(datos: Dictionary, _posicion: Vector2) -> bool:
		ultimo_objeto = datos.duplicate(true)
		return aceptar_colocacion


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var controller := InventoryControllerScript.new() as InventoryController
	var world_items := WorldItemsScript.new() as GarliaWorldItems
	var objeto := {
		"id": "objeto_prueba",
		"nombre": "Objeto de prueba",
		"cantidad": 4,
		"max_stack": 10
	}
	controller.runtime.establecer_items([objeto])

	var drop_exitoso := controller.soltar_objeto_al_mundo(
		0,
		Vector2.ZERO,
		world_items
	)
	if drop_exitoso:
		errores.append("Se informó éxito aunque faltaba el root de entidades.")
	var restante := controller.obtener_item(0)
	if str(restante.get("id", "")) != "objeto_prueba":
		errores.append("El objeto se perdió cuando WorldEntityManager no estaba disponible.")
	elif int(restante.get("cantidad", 0)) != 4:
		errores.append("La cantidad del objeto cambió tras un drop rechazado.")

	# Colocar desde UI es transaccional: rechazo conserva la pila; éxito consume
	# exactamente una unidad y usa la identidad actual del runtime.
	var colocacion_controller := InventoryControllerScript.new() as InventoryController
	var fake_world := FakeWorldItems.new()
	var colocable := {
		"id": "prop_colocable",
		"nombre": "Flor Verde",
		"cantidad": 3,
		"max_stack": 10
	}
	colocacion_controller.runtime.establecer_items([colocable])
	if colocacion_controller.colocar_objeto_desde_ui(0, Vector2.ZERO, fake_world):
		errores.append("Aceptó una colocación rechazada por el mundo.")
	var tras_rechazo := colocacion_controller.obtener_item(0)
	if str(tras_rechazo.get("id", "")) != "prop_colocable" or int(tras_rechazo.get("cantidad", 0)) != 3:
		errores.append("Perdió o consumió unidades tras una colocación rechazada.")

	fake_world.aceptar_colocacion = true
	if not colocacion_controller.colocar_objeto_desde_ui(0, Vector2.ZERO, fake_world):
		errores.append("Rechazó una colocación válida.")
	var tras_colocar := colocacion_controller.obtener_item(0)
	if str(tras_colocar.get("id", "")) != "prop_colocable" or int(tras_colocar.get("cantidad", 0)) != 2:
		errores.append("La colocación no consumió exactamente una unidad.")
	if str(fake_world.ultimo_objeto.get("id", "")) != "prop_colocable":
		errores.append("La colocación no recibió el objeto canónico del runtime.")

	colocacion_controller.free()
	fake_world.free()
	controller.free()
	world_items.free()
	_finalizar(errores)


func _finalizar(errores: Array[String]) -> void:
	if not errores.is_empty():
		for error in errores:
			push_error("InventoryDropContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("InventoryDropContract: PASS")
	get_tree().quit(0)
