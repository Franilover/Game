extends Node

const InventoryScene = preload("res://scenes/ui/inventory/inventory.tscn")
const HotbarScene = preload("res://scenes/ui/inventory/hotbar.tscn")
const HUDScene = preload("res://scenes/ui/hud/hud.tscn")
const PixelUITheme = preload("res://scripts/ui/pixel_ui_theme.gd")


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

	var hud := HUDScene.instantiate() as HUD
	if hud == null:
		errors.append("No se pudo instanciar el HUD.")
	else:
		get_tree().root.add_child(hud)
		await get_tree().process_frame
		hud.configurar(null, null, null, null, null, inventory)
		for tecla in ["Q", "E"]:
			var boton_mano: Button = (
				hud._left_hand_display if tecla == "Q" else hud._right_hand_display
			)
			_comprobar_estilo_boton(
				boton_mano, "normal", "slot_frame.png", errors, tecla
			)
			_comprobar_estilo_boton(
				boton_mano, "hover", "slot_selected.png", errors, tecla
			)
		var selector_input_router := get_tree().get_first_node_in_group("gameplay_input_router") as GameplayInputRouter
		var router_created_for_selector := false
		if selector_input_router == null:
			selector_input_router = GameplayInputRouter.new()
			get_tree().root.add_child(selector_input_router)
			router_created_for_selector = true
		await get_tree().process_frame
		var selector_modal := Control.new()
		selector_modal.add_to_group("modal_ui")
		get_tree().root.add_child(selector_modal)
		var q_event := InputEventKey.new()
		q_event.keycode = KEY_Q
		q_event.pressed = true
		hud._input(q_event)
		if hud.esta_selector_mano_abierto():
			errors.append("Q abrió el selector de manos detrás de un modal.")
		selector_modal.queue_free()
		await get_tree().process_frame
		hud._abrir_selector_mano("izquierda")
		_comprobar_estilo_boton(
			hud._left_hand_display, "normal", "slot_selected.png", errors, "Q activo"
		)
		_comprobar_estilo_boton(
			hud._right_hand_display, "normal", "slot_frame.png", errors, "E inactivo"
		)
		_comprobar_estilos_seis_opciones(hud, inventory, "izquierda", errors)
		if not hud.esta_selector_mano_abierto():
			errors.append("El selector Q no abrió con un inventario válido.")
		elif hud._hand_selector_buttons[1].text != "2":
			errors.append("El selector Q no mostró el número de un espacio vacío.")
		inventory.items[1] = {
			"id": "hand_refresh_item",
			"nombre": "Objeto de mano",
			"cantidad": 1,
			"max_stack": 1
		}
		inventory.inventory_controller.inventario_cambio.emit()
		if hud._hand_selector_buttons[1].text != "":
			errors.append("El selector abierto no refrescó una ranura tras cambiar el inventario.")
		hud._mostrar_detalle_item_mano(1)
		if not hud._hand_item_hover_label.visible or hud._hand_item_hover_label.text != "Objeto de mano  ×1":
			errors.append("El hover Q no mostró el nombre y cantidad del objeto.")
		elif hud._hand_item_hover_label.get_global_rect().position.x <= hud._hand_selector_buttons[1].get_global_rect().end.x:
			errors.append("El detalle hover de Q no apareció a la derecha del espacio.")
		if not hud._hand_selector.get_theme_stylebox("panel") is StyleBoxEmpty:
			errors.append("El selector Q/E conserva un fondo de panel.")
		_comprobar_estilos_seis_opciones(hud, inventory, "izquierda", errors)
		hud._ocultar_detalle_item_mano()
		inventory.items[12] = {
			"id": "right_hand_hover_item",
			"nombre": "Piedra pulida",
			"cantidad": 4,
			"max_stack": 10
		}
		hud._abrir_selector_mano("derecha")
		_comprobar_estilo_boton(
			hud._left_hand_display, "normal", "slot_frame.png", errors, "Q inactivo"
		)
		_comprobar_estilo_boton(
			hud._right_hand_display, "normal", "slot_selected.png", errors, "E activo"
		)
		_comprobar_estilos_seis_opciones(hud, inventory, "derecha", errors)
		hud._mostrar_detalle_item_mano(0)
		if not hud._hand_item_hover_label.visible or hud._hand_item_hover_label.text != "Piedra pulida  ×4":
			errors.append("El hover E no mostró el nombre y cantidad del objeto.")
		elif hud._hand_item_hover_label.get_global_rect().end.x >= hud._hand_selector_buttons[0].get_global_rect().position.x:
			errors.append("El detalle hover de E no apareció a la izquierda del espacio.")
		hud._ocultar_detalle_item_mano()
		hud._abrir_selector_mano("izquierda")
		hud._al_pulsar_selector_mano(2)
		if hud.esta_selector_mano_abierto() or hud._hand_selector_activo != "":
			errors.append("La selección por botón no cerró y limpió el selector.")
		if inventory.obtener_indice_mano_activa("izquierda") != 2:
			errors.append("La selección del selector no actualizó la mano izquierda.")
		hud._abrir_selector_mano("derecha")
		hud._al_pulsar_selector_mano(3)
		if inventory.obtener_indice_mano_activa("derecha") != 15:
			errors.append("El selector E no asignó el espacio correspondiente de la mano derecha.")
		if inventory.obtener_indice_mano_activa("izquierda") != 2:
			errors.append("Seleccionar la mano derecha alteró la selección de la mano izquierda.")
		if hud.esta_selector_mano_abierto() or hud._hand_selector_activo != "":
			errors.append("La selección de la mano derecha no cerró y limpió el selector.")

		# El router no debe tragarse 1–3: con Dones temporalmente desactivados,
		# esas teclas pertenecen al selector de las manos.
		for mano_prueba in ["izquierda", "derecha"]:
			for indice_prueba in range(3):
				var tecla_prueba := InputEventKey.new()
				tecla_prueba.keycode = KEY_1 + indice_prueba
				tecla_prueba.physical_keycode = KEY_1 + indice_prueba
				tecla_prueba.pressed = true
				if selector_input_router._procesar_entrada_dones(tecla_prueba):
					errors.append("El router consumió la tecla %d con Dones desactivados." % (indice_prueba + 1))
				hud._abrir_selector_mano(mano_prueba)
				hud._input(tecla_prueba)
				var indice_esperado := indice_prueba if mano_prueba == "izquierda" else indice_prueba + 12
				if inventory.obtener_indice_mano_activa(mano_prueba) != indice_esperado:
					errors.append("La tecla %d no seleccionó el espacio correcto de Q/E." % (indice_prueba + 1))
				if hud.esta_selector_mano_abierto():
					errors.append("La tecla %d no cerró el selector de %s." % [indice_prueba + 1, mano_prueba])
		if router_created_for_selector and is_instance_valid(selector_input_router):
			selector_input_router.queue_free()
			await get_tree().process_frame
		var inventory_replacement := InventoryScene.instantiate() as GarliaInventory
		get_tree().root.add_child(inventory_replacement)
		await get_tree().process_frame
		hud.configurar(null, null, null, null, null, inventory_replacement)
		if hud.esta_selector_mano_abierto():
			errors.append("Cambiar el inventario dejó abierto el selector anterior.")
		inventory_replacement.queue_free()
		hud.queue_free()
		await get_tree().process_frame

	if inventory.establecer_hotbar_slot(0, 0):
		errors.append("La hotbar permitió asignar un espacio de mano.")
	if inventory.establecer_hotbar_slot(0, 12):
		errors.append("La hotbar permitió asignar un espacio adicional fuera de la mochila.")
	if not inventory.establecer_hotbar_slot(0, 7):
		errors.append("La hotbar rechazó un espacio válido de mochila.")

	var mano_izquierda_antes_hotbar := inventory.obtener_indice_mano_activa("izquierda")
	var mano_derecha_antes_hotbar := inventory.obtener_indice_mano_activa("derecha")
	inventory.seleccionar_hotbar(4)
	if hotbar.obtener_indice_seleccionado() != 4:
		errors.append("La hotbar no reflejó la selección restaurada desde InventoryRuntime.")
	if inventory.obtener_indice_mano_activa("izquierda") != mano_izquierda_antes_hotbar or inventory.obtener_indice_mano_activa("derecha") != mano_derecha_antes_hotbar:
		errors.append("Cambiar la hotbar alteró las selecciones independientes de las manos.")

	hotbar.seleccionar_hotbar(2)
	if inventory.obtener_indice_hotbar_activo() != 2:
		errors.append("La selección de la hotbar no actualizó InventoryRuntime.")

	inventory.seleccionar_hotbar(5)
	if hotbar.obtener_indice_seleccionado() != 5:
		errors.append("La hotbar no reflejó un cambio posterior originado en el inventario.")

	# Reconfigurar la hotbar debe liberar todas las conexiones del inventario anterior.
	var inventory_anterior := inventory
	var inventory_nueva := InventoryScene.instantiate() as GarliaInventory
	get_tree().root.add_child(inventory_nueva)
	await get_tree().process_frame
	hotbar.configurar_inventario(inventory_nueva)
	if inventory_anterior.inventory_changed.is_connected(hotbar._actualizar):
		errors.append("La hotbar mantuvo conectada la señal de cambio del inventario anterior.")
	if inventory_anterior.active_item_changed.is_connected(hotbar._al_objeto_activo_cambiado):
		errors.append("La hotbar mantuvo conectada la señal de selección del inventario anterior.")
	if not inventory_nueva.inventory_changed.is_connected(hotbar._actualizar):
		errors.append("La hotbar no se conectó al inventario nuevo.")
	if not inventory_nueva.active_item_changed.is_connected(hotbar._al_objeto_activo_cambiado):
		errors.append("La hotbar no se conectó a la selección del inventario nuevo.")

	# Las teclas numéricas no deben cambiar la mano activa detrás de un modal.
	var modal := Control.new()
	modal.add_to_group("modal_ui")
	get_tree().root.add_child(modal)
	var seleccion_antes_modal := hotbar.obtener_indice_seleccionado()
	var tecla_dos := InputEventKey.new()
	tecla_dos.keycode = KEY_2
	tecla_dos.pressed = true
	hotbar._unhandled_input(tecla_dos)
	if hotbar.obtener_indice_seleccionado() != seleccion_antes_modal:
		errors.append("La hotbar aceptó una tecla numérica mientras había un modal abierto.")
	modal.queue_free()
	await get_tree().process_frame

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
	inventory_nueva.queue_free()
	hotbar.queue_free()
	await get_tree().process_frame

	if not errors.is_empty():
		for error in errors:
			push_error("HotbarSelectionSync: FAIL: " + error)
		get_tree().quit(1)
		return
	print("HotbarSelectionSync: PASS")
	get_tree().quit(0)


func _comprobar_estilos_seis_opciones(
	hud: HUD,
	inventario: GarliaInventory,
	mano: String,
	errores: Array[String]
) -> void:
	var indice_activo := inventario.obtener_indice_mano_activa(mano)
	for i in range(hud._hand_selector_buttons.size()):
		var esperado := "button_normal.png"
		if i == indice_activo % 12:
			esperado = "button_pressed.png"
		_comprobar_estilo_boton(
			hud._hand_selector_buttons[i], "normal", esperado, errores, "selector %d" % (i + 1)
		)
		_comprobar_estilo_boton(
			hud._hand_selector_buttons[i],
			"hover",
			"button_hover.png",
			errores,
			"selector %d" % (i + 1)
		)
		_comprobar_estilo_boton(
			hud._hand_selector_buttons[i],
			"pressed",
			"button_pressed.png",
			errores,
			"selector %d" % (i + 1)
		)
		_comprobar_estilo_boton(
			hud._hand_selector_buttons[i],
			"disabled",
			"button_disabled.png",
			errores,
			"selector %d" % (i + 1)
		)


func _comprobar_estilo_boton(
	boton: Button,
	estado: String,
	textura_esperada: String,
	errores: Array[String],
	tecla: String
) -> void:
	if not is_instance_valid(boton):
		errores.append("No existe el espacio %s." % tecla)
		return
	var estilo := boton.get_theme_stylebox(estado)
	if not estilo is StyleBoxTexture:
		errores.append("El estado %s de %s no conserva una textura de estilo." % [estado, tecla])
		return
	var textura: Texture2D = (estilo as StyleBoxTexture).texture
	if textura == null or textura.resource_path.get_file() != textura_esperada:
		errores.append(
			"El estado %s de %s no usa %s." % [estado, tecla, textura_esperada]
		)


