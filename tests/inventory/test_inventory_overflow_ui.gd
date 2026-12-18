extends Node

const INVENTORY_SCENE: PackedScene = preload("res://scenes/ui/inventory/inventory.tscn")

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var inventory := INVENTORY_SCENE.instantiate() as GarliaInventory
	if inventory == null:
		push_error("InventoryOverflowUI: no se pudo instanciar la escena de inventario.")
		get_tree().quit(1)
		return

	add_child(inventory)
	await get_tree().process_frame

	# La primera apertura debe esperar a que el SubViewport y sus contenedores
	# terminen de resolver el layout antes de centrar la vista del personaje.
	var preview_texture := load("res://assets/art/kingdom/Torres/Personajes/Sprite-0004.png") as Texture2D
	if preview_texture == null:
		push_error("InventoryOverflowUI: no se pudo cargar la textura de prueba.")
		get_tree().quit(1)
		return
	var player := Player.new()
	var visual := Node2D.new()
	visual.name = "Visual"
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = preview_texture
	sprite.position = Vector2(-2.0, -22.0)
	visual.add_child(sprite)
	player.add_child(visual)
	inventory._player = player
	inventory.abrir()
	var preview_viewport := inventory.get_node("Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea/SkinPanel/SkinPreview/Viewport") as SubViewport
	var preview_root := inventory.skin_preview_root
	# La vista se agenda con call_deferred y espera a que el SubViewport
	# propague el layout. Esperar por el resultado evita competir con ese callback.
	for _intento in range(8):
		if preview_root.get_child_count() == 1:
			break
		await get_tree().process_frame
	if preview_root.get_child_count() != 1:
		push_error("InventoryOverflowUI: la primera apertura no creó la vista del personaje.")
		get_tree().quit(1)
		return
	var preview_character := preview_root.get_child(0) as Node2D
	var preview_sprite := preview_character.get_node("Sprite2D") as Sprite2D
	var posicion_esperada := Vector2(preview_viewport.size) * 0.5 - preview_sprite.position * preview_character.scale.x
	if preview_character.position.distance_to(posicion_esperada) > 0.5:
		push_error("InventoryOverflowUI: la vista del personaje no quedó centrada en la primera apertura.")
		get_tree().quit(1)
		return
	preview_sprite.texture = null
	sprite.texture = null
	preview_texture = null
	inventory.cerrar()
	# Player.new() se crea fuera del árbol para usar únicamente su sprite.
	# Su GameplayInputGate queda sin padre porque _ready() no llega a ejecutarse.
	if is_instance_valid(player.input_gate) and player.input_gate.get_parent() == null:
		player.input_gate.free()
	player.input_gate = null
	player.free()

	var items: Array = []
	for indice in range(30):
		items.append({
			"id": "saved_item_%d" % indice,
			"nombre": "Objeto compartido" if indice < 2 else "Objeto guardado %d" % indice,
			"cantidad": 1,
			"max_stack": 1
		})

	inventory.cargar_estado_partida({
		"items": items,
		"hotbar_indices": [6, 7, 8, 9, 10, 11],
		"equipo": {}
	})
	await get_tree().process_frame

	if inventory.items.size() != 30:
		push_error("InventoryOverflowUI: la carga no conservó las 30 ranuras.")
		get_tree().quit(1)
		return
	if inventory.slot_nodes.size() != 30:
		push_error("InventoryOverflowUI: la UI no creó una ranura visible para cada objeto.")
		get_tree().quit(1)
		return
	if inventory.grid.get_child_count() != 5:
		push_error("InventoryOverflowUI: no creó los cinco grupos de seis ranuras.")
		get_tree().quit(1)
		return

	if str(inventory.obtener_objeto(29).get("id", "")) != "saved_item_29":
		push_error("InventoryOverflowUI: el objeto de la última ranura no quedó accesible.")
		get_tree().quit(1)
		return
	if inventory._buscar_indice_objeto({"id": "saved_item_1", "nombre": "Objeto compartido"}) != 1:
		push_error("InventoryOverflowUI: no resolvió por ID cuando dos objetos comparten nombre.")
		get_tree().quit(1)
		return
	if inventory._buscar_indice_objeto({"id": "id_inexistente", "nombre": "Objeto compartido"}) != -1:
		push_error("InventoryOverflowUI: hizo fallback por nombre pese a recibir un ID.")
		get_tree().quit(1)
		return
	if inventory._buscar_indice_objeto({"id": "", "item_id": "saved_item_1", "nombre": "Objeto compartido"}) != 1:
		push_error("InventoryOverflowUI: no usó item_id cuando id estaba vacío.")
		get_tree().quit(1)
		return
	if inventory._buscar_indice_objeto({"id": "", "item_id": "id_inexistente", "nombre": "Objeto compartido"}) != -1:
		push_error("InventoryOverflowUI: ignoró item_id inexistente y recurrió al nombre.")
		get_tree().quit(1)
		return
	var scroll := inventory.get_node_or_null("Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/InventoryScroll")
	if not scroll is ScrollContainer:
		push_error("InventoryOverflowUI: la cuadrícula no está dentro de un contenedor desplazable.")
		get_tree().quit(1)
		return

	# Los tres grupos deben caber en el panel izquierdo sin recortar ranuras.
	for grupo in inventory.grid.get_children():
		if not grupo is Button or (grupo as Button).custom_minimum_size.x < 136.0:
			push_error("InventoryOverflowUI: un grupo no conserva el ancho mínimo de sus seis ranuras.")
			get_tree().quit(1)
			return
	if inventory.slot_nodes.is_empty() or inventory.slot_nodes[0].custom_minimum_size.x != 40.0:
		push_error("InventoryOverflowUI: el ajuste de distribución redujo el tamaño de las ranuras.")
		get_tree().quit(1)
		return
	var panel_derecho := inventory.get_node("Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel") as Control
	if panel_derecho.custom_minimum_size.x < 178.0:
		push_error("InventoryOverflowUI: el panel de equipamiento no reserva el ancho de su contenido.")
		get_tree().quit(1)
		return

	for indice in range(30):
		var slot := inventory.slot_nodes[indice]
		if int(slot.get_meta("inventory_index", -1)) != indice:
			push_error("InventoryOverflowUI: la ranura visual %d apunta al índice incorrecto." % indice)
			get_tree().quit(1)
			return

	# Las mutaciones que llegan directamente al controlador deben refrescar la
	# ranura, el detalle y la selección sin depender de que la UI las invoque.
	inventory.items[0] = {
		"id": "selected_stack",
		"nombre": "Pila seleccionada",
		"cantidad": 2,
		"max_stack": 10
	}
	inventory.actualizar()
	inventory.seleccionar_slot(0)
	if not inventory.inventory_controller.quitar_cantidad_desde_ui(0, 1):
		push_error("InventoryOverflowUI: no pudo reducir la pila seleccionada.")
		get_tree().quit(1)
		return
	if int(inventory.objeto_seleccionado.get("cantidad", 0)) != 1:
		push_error("InventoryOverflowUI: el detalle conservó una cantidad antigua tras el consumo parcial.")
		get_tree().quit(1)
		return
	var slot_actualizado := inventory.slot_nodes[0] as InventorySlot
	if int(slot_actualizado.obtener_datos().get("cantidad", 0)) != 1:
		push_error("InventoryOverflowUI: la ranura no reflejó el consumo parcial.")
		get_tree().quit(1)
		return
	if not inventory.inventory_controller.quitar_cantidad_desde_ui(0, 1):
		push_error("InventoryOverflowUI: no pudo vaciar la pila seleccionada.")
		get_tree().quit(1)
		return
	if inventory.indice_seleccionado != -1 or not inventory.objeto_seleccionado.is_empty():
		push_error("InventoryOverflowUI: mantuvo seleccionada una ranura vacía.")
		get_tree().quit(1)
		return
	# La base del detalle permanece visible por diseño; debe quedar vacía y sin datos antiguos.
	if not inventory.detail_block.visible or not inventory.item_name.text.is_empty() or not inventory.item_description.text.is_empty() or inventory.item_icon.visible:
		push_error("InventoryOverflowUI: el detalle no conservó su superficie vacía tras consumir la pila.")
		get_tree().quit(1)
		return

	inventory.queue_free()
	await get_tree().process_frame
	print("InventoryOverflowUI: PASS")
	get_tree().quit(0)
