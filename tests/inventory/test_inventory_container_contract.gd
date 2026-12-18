extends Node

const ChestScript = preload("res://scripts/ui/inventory/hogar_chest_inventory.gd")
const WorldItemScript = preload("res://scripts/world/entities/world_item.gd")
const RuntimeScript = preload("res://scripts/gameplay/inventory/inventory_runtime.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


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

	var rechazar_guardado := false

	func obtener_contenido_cofre() -> Array:
		var copia: Array = []
		for item in contenido:
			copia.append(item.duplicate(true) if item is Dictionary else {})
		return copia

	func establecer_contenido_cofre(nuevos_items: Array) -> bool:
		if rechazar_guardado:
			return false
		contenido.clear()
		for item in nuevos_items:
			contenido.append(item.duplicate(true) if item is Dictionary else {})
		return true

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
	var misma_identidad_a := {"id": "madera_id", "nombre": "Madera", "cantidad": 3, "max_stack": 10}
	var misma_identidad_b := {"item_id": "madera_id", "nombre": "Leña", "cantidad": 4, "max_stack": 10}
	var otras_identidades := {"id": "otra_madera", "nombre": "Madera", "cantidad": 1, "max_stack": 10}
	if not RuntimeScript.puede_apilar_objetos(misma_identidad_a, misma_identidad_b):
		errores.append("El runtime y el cofre no comparten la regla para IDs equivalentes.")
	if RuntimeScript.puede_apilar_objetos(identificado, otras_identidades):
		errores.append("La regla compartida fusionó IDs diferentes por compartir nombre.")
	if RuntimeScript.puede_apilar_objetos(sin_identidad, identificado):
		errores.append("La regla compartida mezcló datos legacy con objetos identificados.")
	var pila_origen: Array = [misma_identidad_a.duplicate(true)]
	var pila_destino: Array = [misma_identidad_b.duplicate(true)]
	if not RuntimeScript.intercambiar_o_apilar_arrays(pila_origen, 0, pila_destino, 0):
		errores.append("La transferencia compartida rechazó pilas compatibles.")
	if int(pila_destino[0].get("cantidad", 0)) != 7 or not (pila_origen[0] as Dictionary).is_empty():
		errores.append("La transferencia compartida no conservó las cantidades exactas.")
	var origen_invalido: Array = [{"id": "madera", "cantidad": 2, "max_stack": 10}]
	var destino_invalido: Array = [{"id": "madera", "cantidad": 9, "max_stack": 10}]
	var origen_antes := origen_invalido.duplicate(true)
	var destino_antes := destino_invalido.duplicate(true)
	if RuntimeScript.intercambiar_o_apilar_arrays(origen_invalido, 5, destino_invalido, 0):
		errores.append("La transferencia compartida aceptó un índice fuera de rango.")
	if origen_invalido != origen_antes or destino_invalido != destino_antes:
		errores.append("Una transferencia inválida modificó alguno de los contenedores.")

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
	var margen_principal := cofre_ui.find_child("MargenCofrePrincipal", true, false) as MarginContainer
	if not is_instance_valid(margen_principal):
		errores.append("El cofre debe crear su margen exterior mediante el helper compartido.")
	else:
		var margenes_principales := {"margin_left": 10, "margin_top": 8, "margin_right": 10, "margin_bottom": 8}
		for lado in margenes_principales:
			if int(margen_principal.get_theme_constant(lado)) != int(margenes_principales[lado]):
				errores.append("El cofre alteró su margen exterior original en " + lado + ".")
	var fondo_jugador_ui := cofre_ui.find_child("FondoJugador", true, false) as PanelContainer
	var fondo_cofre_ui := cofre_ui.find_child("FondoCofre", true, false) as PanelContainer
	if not is_instance_valid(fondo_jugador_ui) or not is_instance_valid(fondo_cofre_ui):
		errores.append("Los dos paneles de transferencia deben conservar sus superficies.")
	else:
		if str(fondo_jugador_ui.get_meta("ui_background_role", "")) != "button":
			errores.append("El panel del inventario debe conservar la superficie button.")
		if str(fondo_cofre_ui.get_meta("ui_background_role", "")) != "button":
			errores.append("El panel del cofre debe conservar la superficie button.")
	for nombre_margen in ["MargenJugador", "MargenCofre"]:
		var margen_ui := cofre_ui.find_child(nombre_margen, true, false) as MarginContainer
		if not is_instance_valid(margen_ui):
			errores.append("Falta el margen compartido " + nombre_margen + ".")
		else:
			for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
				if int(margen_ui.get_theme_constant(lado)) != 7:
					errores.append("El cofre debe conservar sus siete puntos de margen interior.")
	if not cofre_ui._slots_jugador.is_empty() and cofre_ui._slots_jugador[0].custom_minimum_size != Vector2(36, 36):
		errores.append("La unificación no debe cambiar el tamaño de los slots del cofre.")
	if cofre_ui._slots_jugador.size() > 29 and cofre_ui._slots_cofre.size() > 0:
		cofre_ui._al_pulsar_slot(cofre_ui._slots_jugador[29])
		cofre_ui._al_pulsar_slot(cofre_ui._slots_cofre[0])
		if not inventario.items[29].is_empty():
			errores.append("No pudo seleccionar y transferir el objeto del slot 29.")
		if str(contenedor_ui.contenido[0].get("id", "")) != "objeto_slot_29":
			errores.append("La transferencia desde el inventario ampliado no llegó al cofre.")

	# La UI del cofre debe usar la misma operación de apilado que el runtime.
	inventario.items[28] = {"id": "madera_id", "nombre": "Madera", "cantidad": 4, "max_stack": 10}
	contenedor_ui.contenido[1] = {"item_id": "madera_id", "nombre": "Leña", "cantidad": 7, "max_stack": 10}
	cofre_ui._transferir("jugador", 28, "cofre", 1)
	if int(contenedor_ui.contenido[1].get("cantidad", 0)) != 10:
		errores.append("El cofre no aplicó el apilado parcial compartido.")
	if int(inventario.items[28].get("cantidad", 0)) != 1:
		errores.append("El cofre perdió el sobrante de una pila parcial.")

	inventario.items[27] = {"id": "madera_distinta", "nombre": "Madera", "cantidad": 1, "max_stack": 10}
	contenedor_ui.contenido[2] = {"id": "madera_id", "nombre": "Madera", "cantidad": 1, "max_stack": 10}
	cofre_ui._transferir("jugador", 27, "cofre", 2)
	if str(inventario.items[27].get("id", "")) != "madera_id" or str(contenedor_ui.contenido[2].get("id", "")) != "madera_distinta":
		errores.append("El cofre fusionó objetos distintos que comparten nombre.")

	# Si el contenedor rechaza persistir, el inventario del jugador se revierte.
	inventario.items[26] = {"id": "gema", "nombre": "Gema", "cantidad": 2, "max_stack": 10}
	var jugador_antes := inventario.items[26].duplicate(true)
	contenedor_ui.rechazar_guardado = true
	cofre_ui._transferir("jugador", 26, "cofre", 3)
	if inventario.items[26] != jugador_antes:
		errores.append("Una transferencia no persistida retiró el objeto del jugador.")
	contenedor_ui.rechazar_guardado = false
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
