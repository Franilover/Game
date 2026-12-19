extends Node

const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const HEADER_LAYOUT: Script = preload("res://scripts/ui/ui_header_layout.gd")
const HEADER_SCENE_PATH := "res://scenes/ui/components/shop_header.tscn"
const CATALOG_SCENE_PATH := "res://scenes/ui/components/two_panel_catalog.tscn"


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = []
	if not ResourceLoader.exists(HEADER_SCENE_PATH):
		errors.append("Falta la escena editable del encabezado.")
	if not ResourceLoader.exists(CATALOG_SCENE_PATH):
		errors.append("Falta la escena editable del catálogo de dos paneles.")

	var host := Control.new()
	host.name = "TemplateContractHost"
	add_child(host)

	var header: Dictionary = HEADER_LAYOUT.crear_encabezado(
		host,
		"Prueba",
		"¤ 100",
		Callable(self, "_noop"),
		Callable(self, "_noop")
	)
	var title := header.get("title") as Label
		var balance := header.get("balance") as Label
	var close_button := header.get("close") as Button
	var talk_button := header.get("talk") as Button
	if title == null or title.text != "Prueba":
		errors.append("El encabezado de escena no enlaza el título.")
	if title == null or title.get_parent() is PanelContainer:
		errors.append("El título debe mostrarse directamente, sin fondo button.")
	if balance == null or balance.text != "¤ 100":
		errors.append("El encabezado de escena no enlaza el saldo.")
	if close_button == null or talk_button == null or not talk_button.visible:
		errors.append("El encabezado debe exponer cierre y acción opcional de diálogo.")
	if close_button != null and close_button.custom_minimum_size.x < 36.0:
		errors.append("El botón de cierre compartido debe tener un tamaño ligeramente mayor.")

	var action_button := Button.new()
	MENU_LAYOUT.configurar_boton_accion_precio(action_button, "Comprar", "¤ 24")
	var action_label := action_button.find_child("ActionLabel", true, false) as Label
	var price_label := action_button.find_child("PriceLabel", true, false) as Label
	if action_label == null or action_label.text != "Comprar":
		errors.append("El botón de compra debe mantener la acción a la izquierda.")
	if price_label == null or price_label.text != "¤ 24":
		errors.append("El botón de compra debe mostrar el coste a la derecha.")

	var centered_button := Button.new()
	MENU_LAYOUT.configurar_boton_accion_precio(centered_button, "Procesar")
	if centered_button.text != "Procesar" or centered_button.get_child_count() != 0:
		errors.append("Las acciones sin coste deben quedar centradas y sin columna de precio.")

	var status_host := Control.new()
	host.add_child(status_host)
	var status_label: Label = MENU_LAYOUT.crear_mensaje_button(status_host, "StatusContract", 10)
	MENU_LAYOUT.actualizar_mensaje_button(status_label, "Compraste una poción.")
	var status_surface := status_label.get_meta("ui_message_surface") as PanelContainer
	if status_surface == null or not status_surface.visible:
		errors.append("Los mensajes deben mostrarse sobre una superficie button.")
	elif status_surface.size_flags_horizontal != Control.SIZE_EXPAND_FILL:
		errors.append("La superficie del mensaje debe expandirse a todo el ancho disponible.")
	MENU_LAYOUT.actualizar_mensaje_button(status_label, "")
	if status_surface != null and status_surface.visible:
		errors.append("La superficie del mensaje debe ocultarse cuando no hay texto.")

	var catalog: Dictionary = MENU_LAYOUT.crear_selector_dos_paneles(
		host,
		240.0,
		300.0,
		8,
		4,
		260.0,
		"EditorContract"
	)
	var container := catalog.get("container") as HBoxContainer
	var grid := catalog.get("list_content") as GridContainer
	var detail := catalog.get("detail_content") as VBoxContainer
	var list_panel := catalog.get("list_panel") as PanelContainer
	if container == null or container.name != "EditorContractSelectorLayout":
		errors.append("El selector debe proceder de la escena compartida.")
	if grid == null or grid.columns != 4 or grid.name != "EditorContractGrid":
		errors.append("La plantilla debe aceptar columnas configurables.")
	if detail == null or detail.name != "EditorContractDetailContent":
		errors.append("La plantilla debe exponer el panel de detalle.")
	if list_panel == null or not is_equal_approx(list_panel.custom_minimum_size.x, 240.0):
		errors.append("La plantilla debe respetar el ancho de catálogo configurado.")

	# Algunos controles de apoyo se prueban sin agregarlos al árbol. Liberarlos
	# explícitamente evita dejar texturas y recursos de tipografía vivos al salir
	# del SceneTree en Godot 4.8.
	action_button.free()
	centered_button.free()
	host.free()

	if not errors.is_empty():
		for error in errors:
			push_error("UILayoutTemplates: FAIL: " + error)
		get_tree().quit(1)
		return

	print("UILayoutTemplates: PASS")
	get_tree().quit(0)


func _noop() -> void:
	pass
