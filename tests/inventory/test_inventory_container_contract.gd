extends Node

const ChestScript = preload("res://scripts/ui/inventory/hogar_chest_inventory.gd")
const WorldItemScript = preload("res://scripts/world/entities/world_item.gd")


class InventarioPrueba:
	extends Node
	signal inventory_changed
	var items: Array[Dictionary] = []

	func actualizar() -> void:
		pass

	func obtener_indice_seleccionado() -> int:
		return -1

	func _emitir_objeto_activo() -> void:
		pass


class ContenedorPrueba:
	extends Node
	var contenido: Array[Dictionary] = []

	func obtener_contenido_cofre() -> Array:
		return contenido

	func establecer_contenido_cofre(nuevos_items: Array) -> void:
		contenido.clear()
		for item in nuevos_items:
			contenido.append(item.duplicate(true) if item is Dictionary else {})

	func cerrar_cofre() -> void:
		pass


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

	# La ruta abrir_contenedor debe permitir transferir y mostrar toda la
	# capacidad cargada, no sólo los primeros 18 slots.
	var inventario := InventarioPrueba.new()
	var contenedor_ui := ContenedorPrueba.new()
	var cofre_ui := ChestScript.new()
	for i in range(30):
		inventario.items.append({})
	for i in range(32):
		contenedor_ui.contenido.append({})
	inventario.items[29] = {
		"id": "objeto_slot_29",
		"nombre": "Objeto del último slot",
		"cantidad": 1,
		"max_stack": 1
	}
	add_child(inventario)
	add_child(contenedor_ui)
	add_child(cofre_ui)
	cofre_ui.abrir_contenedor(contenedor_ui, inventario)
	if cofre_ui._slots_jugador.size() != 30:
		errores.append("El cofre no mostró todos los slots del inventario ampliado.")
	if cofre_ui.find_child("ScrollJugador", true, false) == null:
		errores.append("La lista ampliada del jugador no tiene desplazamiento.")
	if cofre_ui._slots_jugador.size() > 29 and cofre_ui._slots_cofre.size() > 0:
		cofre_ui._al_pulsar_slot(cofre_ui._slots_jugador[29])
		cofre_ui._al_pulsar_slot(cofre_ui._slots_cofre[0])
		if not inventario.items[29].is_empty():
			errores.append("No pudo seleccionar y transferir el objeto del slot 29.")
		if str(contenedor_ui.contenido[0].get("id", "")) != "objeto_slot_29":
			errores.append("La transferencia desde el inventario ampliado no llegó al cofre.")
	cofre_ui.free()
	contenedor_ui.free()
	inventario.free()

	if not errores.is_empty():
		for error in errores:
			push_error("InventoryContainerContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("InventoryContainerContract: PASS")
	get_tree().quit(0)
