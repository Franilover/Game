extends Node

const PANEL_SCRIPT = preload("res://scripts/ui/progression/domain_skill_tree_panel.gd")
const INVENTORY_SCENE = preload("res://scenes/ui/inventory/inventory.tscn")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var panel := PANEL_SCRIPT.new() as Control
	add_child(panel)
	await get_tree().process_frame

	_expect(panel.get_child_count() == 1, "La pestaña en proceso debe mostrar un único contenedor.")
	var centrado := panel.get_child(0) as CenterContainer
	_expect(centrado != null and centrado.get_child_count() == 1, "El mensaje debe quedar centrado y sin controles de ramas.")
	var mensaje := centrado.get_child(0) as Label if centrado != null and centrado.get_child_count() > 0 else null
	_expect(mensaje != null and mensaje.text == "Pestaña en proceso :P", "Debe mostrarse únicamente el mensaje genérico acordado.")

	panel.call("configurar_catalogo", [
		{"id": "nodo_prueba", "dominio_id": "exploracion", "nombre": "Nodo de prueba", "visible": true}
	])
	_expect(panel.get_child_count() == 1 and mensaje != null and mensaje.text == "Pestaña en proceso :P", "El catálogo no debe reemplazar el mensaje mientras la pestaña siga en proceso.")

	var inventory := INVENTORY_SCENE.instantiate() as Control
	add_child(inventory)
	await get_tree().process_frame
	var tabs := inventory.get_node("Window/Margin/Column/Tabs") as TabContainer
	var habilidades_tab := inventory.get_node("Window/Margin/Column/Tabs/Habilidades") as Control
	var notas_tab := inventory.get_node("Window/Margin/Column/Tabs/Notas") as Control
	var boton_habilidades := inventory.get_node("Window/Margin/Column/TabButtons/Habilidades") as Button
	var boton_notas := inventory.get_node("Window/Margin/Column/TabButtons/Notas") as Button
	boton_habilidades.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(habilidades_tab), "La pestaña Habilidades debe abrir su panel y no otra sección.")
	boton_notas.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(notas_tab), "La pestaña Notas debe conservar su destino tras añadir Habilidades.")

	inventory.queue_free()
	panel.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("DomainSkillTreePanelContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("DomainSkillTreePanelContract: FAIL: " + message)
