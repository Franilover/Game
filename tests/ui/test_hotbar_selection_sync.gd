extends Node

const InventoryScene = preload("res://scenes/ui/inventory/inventory.tscn")
const HotbarScene = preload("res://scenes/ui/inventory/hotbar.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = []
	var inventory := InventoryScene.instantiate() as GarliaInventory
	var hotbar := HotbarScene.instantiate() as InventoryHotbar
	if inventory == null or hotbar == null:
		push_error("HotbarSelectionSync: FAIL: No se pudieron instanciar las escenas.")
		get_tree().quit(1)
		return

	get_tree().root.add_child(inventory)
	get_tree().root.add_child(hotbar)
	await get_tree().process_frame
	hotbar.configurar_inventario(inventory)

	if inventory.establecer_hotbar_slot(0, 0):
		errors.append("La hotbar permitió asignar un espacio de mano.")
	if inventory.establecer_hotbar_slot(0, 12):
		errors.append("La hotbar permitió asignar un espacio adicional fuera de la mochila.")
	if not inventory.establecer_hotbar_slot(0, 7):
		errors.append("La hotbar rechazó un espacio válido de mochila.")

	inventory.seleccionar_hotbar(4)
	if hotbar.obtener_indice_seleccionado() != 4:
		errors.append("La hotbar no reflejó la selección restaurada desde InventoryRuntime.")

	hotbar.seleccionar_hotbar(2)
	if inventory.obtener_indice_hotbar_activo() != 2:
		errors.append("La selección de la hotbar no actualizó InventoryRuntime.")

	inventory.seleccionar_hotbar(5)
	if hotbar.obtener_indice_seleccionado() != 5:
		errors.append("La hotbar no reflejó un cambio posterior originado en el inventario.")

	# La carga normaliza referencias de hotbar antiguas sin descartar objetos.
	var saved_items: Array = []
	for i in range(18):
		saved_items.append({})
	saved_items[6] = {
		"id": "madera",
		"item_id": "madera",
		"nombre": "Madera",
		"cantidad": 7,
		"max_stack": 10
	}
	saved_items[7] = {
		"id": "carta_aoris",
		"item_id": "carta_aoris",
		"nombre": "Carta Aoris de Elian",
		"nombre_sprite": "Carta Aoris",
		"ejemplar_id": "carta_elian",
		"es_ejemplar": true,
		"cantidad": 1,
		"max_stack": 1
	}
	inventory.cargar_estado_partida({
		"items": saved_items,
		"hotbar_indices": [0, 99, -1],
		"indice_hotbar_activo": 1
	})
	if inventory.hotbar_indices.size() != 6:
		errors.append("La carga no restauró las seis referencias de hotbar.")
	for indice in inventory.hotbar_indices:
		if indice < 6 or indice > 11:
			errors.append("La carga dejó una referencia de hotbar fuera de la mochila.")
	if int(inventory.items[6].get("cantidad", 0)) != 7:
		errors.append("La carga alteró la cantidad de una pila válida.")
	if str(inventory.items[7].get("ejemplar_id", "")) != "carta_elian":
		errors.append("La carga perdió la identidad de un ejemplar único.")
	if inventory.obtener_indice_hotbar_activo() != 1:
		errors.append("La carga no restauró el índice activo de la hotbar.")
	if str(inventory.obtener_objeto_activo().get("ejemplar_id", "")) != "carta_elian":
		errors.append("La selección activa no apuntó al objeto correcto tras cargar.")

	var snapshot_inventario := inventory.serializar_estado_partida()
	inventory.cargar_estado_partida(snapshot_inventario)
	if int(inventory.items[6].get("cantidad", 0)) != 7:
		errors.append("El roundtrip de inventario alteró la cantidad de una pila.")
	if str(inventory.items[7].get("ejemplar_id", "")) != "carta_elian":
		errors.append("El roundtrip de inventario perdió la identidad del ejemplar.")
	if inventory.obtener_indice_hotbar_activo() != 1:
		errors.append("El roundtrip de inventario perdió la selección activa.")

	inventory.queue_free()
	hotbar.queue_free()
	await get_tree().process_frame

	if not errors.is_empty():
		for error in errors:
			push_error("HotbarSelectionSync: FAIL: " + error)
		get_tree().quit(1)
		return
	print("HotbarSelectionSync: PASS")
	get_tree().quit(0)
