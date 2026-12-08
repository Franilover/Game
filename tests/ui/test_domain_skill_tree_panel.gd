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

	panel.call("configurar_catalogo", [])
	var mensaje := panel.get("_mensaje") as Label
	_expect(mensaje != null and mensaje.visible, "El catálogo vacío debe explicarse al jugador.")
	_expect((panel.get("_botones_dominios") as HBoxContainer).get_child_count() == 0, "No debe inventar dominios sin datos publicados.")

	var nodos: Array[Dictionary] = [
		{
			"id": "cartografia_base",
			"dominio_id": "exploracion",
			"dominio_nombre": "Exploración",
			"nombre": "Cartografía básica",
			"descripcion": "Reconoce y registra los lugares visitados.",
			"visible": true,
			"orden_visual": 1,
			"efecto_tipo": "desbloquear_receta",
			"efecto_referencia": "receta_panel_test"
		},
		{
			"id": "cartografia_avanzada",
			"dominio_id": "exploracion",
			"nombre": "Cartografía avanzada",
			"visible": true,
			"orden_visual": 2,
			"prerrequisitos": ["cartografia_base"],
			"requisitos": {"contadores": [{"dominio": "exploracion", "campo": "biomas_descubiertos", "minimo": 10}]}
		},
		{
			"id": "investigacion_oculta",
			"dominio_id": "investigacion",
			"nombre": "Investigación reservada",
			"visible": false
		},
		{
			"id": "fuente_externa",
			"dominio_id": "investigacion",
			"nombre": "Técnica con instructor",
			"visible": true,
			"efecto_tipo": "desbloquear_receta",
			"efecto_referencia": "receta_instructor_test",
			"fuente_aprendizaje": {"tipo": "instructor", "referencia": "maestro"}
		},
		{
			"id": "efecto_pendiente",
			"dominio_id": "investigacion",
			"nombre": "Efecto futuro",
			"visible": true,
			"efecto_tipo": "incrementar_rango",
			"efecto_referencia": "rango_test"
		}
	]
	panel.call("configurar_catalogo", nodos)
	print("SKILL_PANEL_DEBUG: ", GameState.evaluar_arbol_habilidades(nodos), " / ", (load("res://scripts/gameplay/progression/domain_skill_tree_effect_service.gd") as Script).call("puede_aplicar", nodos[0]))
	var dominios := panel.get("_botones_dominios") as HBoxContainer
	var lista := panel.get("_lista_nodos") as VBoxContainer
	_expect(dominios.get_child_count() == 2, "Debe generar una rama por dominio visible.")
	_expect(lista.get_child_count() == 2, "Debe mostrar los nodos visibles del dominio seleccionado y ocultar los reservados.")
	var fila_rama := lista.get_child(1) as HBoxContainer
	_expect(fila_rama != null and (fila_rama.get_child(0) as Label).text.contains("└─"), "Los prerrequisitos deben representarse con conectores visibles.")
	var titulo := panel.get("_titulo") as Label
	panel.call("_al_seleccionar_nodo", "cartografia_base")
	_expect(titulo.text == "Cartografía básica", "La selección debe mostrar el nombre del nodo.")
	var aprender := panel.get("_aprender") as Button
	_expect(aprender.visible and not aprender.disabled, "Un nodo disponible sin fuente externa debe habilitar aprendizaje.")
	panel.call("_al_seleccionar_nodo", "cartografia_avanzada")
	var requisitos := panel.get("_requisitos") as RichTextLabel
	_expect(requisitos.text.contains("\n"), "Los requisitos pendientes deben separarse en líneas legibles.")
	panel.call("_al_seleccionar_dominio", "investigacion")
	await get_tree().process_frame
	_expect(lista.get_child_count() == 2, "La rama debe actualizar su lista al cambiar de dominio.")
	panel.call("_al_seleccionar_nodo", "efecto_pendiente")
	_expect(aprender.visible and aprender.disabled and aprender.text == "EFECTO NO IMPLEMENTADO", "Una habilidad sin manejador real no debe poder aprenderse.")
	panel.call("_al_seleccionar_nodo", "fuente_externa")
	_expect(aprender.disabled and aprender.text == "APRENDER EN LA FUENTE", "Una habilidad con instructor no debe poder aprenderse desde cualquier lugar.")
	panel.call("configurar_catalogo", [{"id": "reservada", "dominio_id": "exploracion", "nombre": "Reservada", "visible": false}])
	_expect(bool(panel.get("_mensaje").visible), "Un catálogo sin nodos visibles debe explicar por qué no hay ramas.")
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
