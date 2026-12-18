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
	if balance == null or balance.text != "¤ 100":
		errors.append("El encabezado de escena no enlaza el saldo.")
	if close_button == null or talk_button == null or not talk_button.visible:
		errors.append("El encabezado debe exponer cierre y acción opcional de diálogo.")
	if close_button != null and close_button.custom_minimum_size.x < 36.0:
		errors.append("El botón de cierre compartido debe tener un tamaño ligeramente mayor.")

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

	if not errors.is_empty():
		for error in errors:
			push_error("UILayoutTemplates: FAIL: " + error)
		get_tree().quit(1)
		return

	print("UILayoutTemplates: PASS")
	get_tree().quit(0)


func _noop() -> void:
	pass
