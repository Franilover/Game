extends Node

const CraftingScene: PackedScene = preload("res://scenes/ui/crafting/crafting_panel.tscn")


class InventarioPrueba:
	extends Node
	signal inventory_changed
	var items: Array[Dictionary] = []

	func obtener_objetos() -> Array[Dictionary]:
		return items.duplicate(true)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var ui := CraftingScene.instantiate() as CraftingUI
	var inventario := InventarioPrueba.new()
	add_child(ui)
	add_child(inventario)
	await get_tree().process_frame

	ui.configurar(inventario, null)
	var receta_forja := {"propiedades": {"estacion": "forja", "edificio_id": "forja"}}
	var receta_panaderia := {"propiedades": {"estacion": "panaderia", "edificio_id": "panaderia"}}
	ui._estacion_filtro = "forja"
	if ui._es_receta_exclusiva_estacion(receta_forja):
		errores.append("La estación Forja ocultó una receta asignada a la propia forja.")
	if not ui._es_receta_exclusiva_estacion(receta_panaderia):
		errores.append("La estación Forja mostró una receta asignada a la panadería.")
	ui._estacion_filtro = ""
	if not ui._es_receta_exclusiva_estacion(receta_forja):
		errores.append("El crafteo general mostró una receta exclusiva de la forja.")
	if ui._panel_detalle.visible:
		errores.append("El panel de detalle de crafteo ocupó espacio antes de seleccionar una receta.")
	await get_tree().process_frame
	ui._receta_seleccionada = {
		"nombre": "Tabla",
		"ingredientes": [{"item_id": "madera", "cantidad": 1}, {"item_id": "madera", "cantidad": 1}],
		"resultado": {"item_id": "tabla", "cantidad": 1}
	}
	ui._actualizar_panel_detalle()
	await get_tree().process_frame
	if not ui._panel_detalle.visible:
		errores.append("El panel de detalle no apareció al seleccionar una receta.")
	if ui._lista_scroll.size.x <= 0.0:
		errores.append("La lista de recetas no recibió un ancho válido tras mostrar el detalle.")
	if not ui._detalle_ingredientes.text.contains("0/2"):
		errores.append("La receta no mostró el stock inicial del inventario.")

	inventario.items = [{
		"id": "madera",
		"item_id": "madera",
		"nombre": "Madera",
		"cantidad": 2,
		"max_stack": 10
	}]
	inventario.inventory_changed.emit()
	if not ui._detalle_ingredientes.text.contains("2/2"):
		errores.append("La receta no actualizó los materiales al cambiar el inventario.")

	inventario.items.clear()
	inventario.inventory_changed.emit()
	if not ui._detalle_ingredientes.text.contains("0/2"):
		errores.append("La receta conservó stock obsoleto después de consumir materiales.")

	# La receta de prueba sólo aparece tras aprender la habilidad que la habilita.
	var flags_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	GameState.world_state.flags = flags_originales.duplicate(true)
	GameState.world_state.flags.erase("habilidades_efectos_v1")
	ui._recetas = [{
		"id": "receta_tecnica_prueba",
		"nombre": "Pieza de prueba",
		"categoria": "oficios",
		"propiedades": {"requiere_habilidad": true},
		"resultado": {"item_id": "pieza_prueba", "nombre": "Pieza de prueba"},
		"ingredientes": [{"item_id": "madera", "cantidad": 1}]
	}]
	ui._renderizar_recetas()
	await get_tree().process_frame
	if ui._lista.get_child_count() != 0 or not ui._estado.text.contains("requieren aprender"):
		errores.append("La receta restringida apareció antes de aprender su habilidad.")
	inventario.items = [{"id": "madera", "item_id": "madera", "cantidad": 1, "max_stack": 10}]
	ui._craftear(ui._recetas[0])
	if inventario.items.size() != 1 or int(inventario.items[0].get("cantidad", 0)) != 1:
		errores.append("La ruta directa de fabricación consumió materiales sin desbloquear la habilidad.")
	if not ui._estado.text.contains("aprender la técnica"):
		errores.append("La ruta directa no informó el requisito de habilidad.")
	GameState.world_state.flags["habilidades_efectos_v1"] = {
		"version": 1,
		"recetas": {"receta_tecnica_prueba": true}
	}
	GameState.habilidades_actualizadas.emit()
	await get_tree().process_frame
	if ui._lista.get_child_count() != 1:
		errores.append("La lista no se actualizó al aprender la habilidad de la receta.")
	GameState.world_state.flags = flags_originales

	ui.queue_free()
	inventario.queue_free()
	await get_tree().process_frame
	if not errores.is_empty():
		for error in errores:
			push_error("CraftingInventoryRefresh: FAIL: " + error)
		get_tree().quit(1)
		return
	print("CraftingInventoryRefresh: PASS")
	get_tree().quit(0)
