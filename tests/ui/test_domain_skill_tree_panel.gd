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

	var nodos: Array[Dictionary] = []
	var dominios := [
		["exploracion", "Exploración", 1],
		["investigacion", "Investigación", 2],
		["artes_tecnicas", "Artes y técnicas", 3],
		["combate_defensa", "Combate y defensa", 4],
		["influencia", "Influencia", 5]
	]
	for dominio in dominios:
		for indice in range(2):
			nodos.append({
				"id": str(dominio[0]) + ".habilidad_" + str(indice + 1),
				"dominio_id": str(dominio[0]),
				"dominio_nombre": str(dominio[1]),
				"dominio_orden": int(dominio[2]),
				"nombre": "Habilidad " + str(indice + 1),
				"descripcion": "Descripción de prueba.",
				"visible": true,
				"orden_visual": indice + 1,
				"requisitos": {},
				"prerrequisitos": [],
				"efecto_tipo": "",
				"efecto_referencia": ""
			})
	panel.call("configurar_catalogo", nodos)
	await get_tree().process_frame

	# Simula la respuesta remota mientras WorldData mantiene congelada la topología
	# del mundo: el catálogo de habilidades debe actualizarse y emitir su señal.
	WorldData.call("_al_habilidades_dominios_cargadas", nodos)
	SupabaseClient.habilidades_dominios_game_cargadas.emit(nodos)
	await get_tree().process_frame
	_expect((panel.get("_catalogo") as Array).size() == 10, "El panel debe recibir el catálogo remoto en caliente desde Supabase.")
	_expect(GameState.obtener_catalogo_habilidades_dominios().size() == 10, "GameState debe exponer las habilidades recibidas por WorldData.")
	var botones_dominios := panel.get("_botones_dominios") as HBoxContainer
	var lista_nodos := panel.get("_lista_nodos") as VBoxContainer
	_expect(botones_dominios != null and botones_dominios.get_child_count() == 5, "Deben aparecer las cinco ramas acordadas.")
	_expect(lista_nodos != null and lista_nodos.get_child_count() == 2, "Cada rama debe listar sus habilidades sin mezclar dominios.")
	if botones_dominios != null and botones_dominios.get_child_count() == 5:
		var orden_esperado := ["Exploración", "Investigación", "Artes y técnicas", "Combate y defensa", "Influencia"]
		for i in range(orden_esperado.size()):
			var boton := botones_dominios.get_child(i) as Button
			_expect(boton != null and boton.text == orden_esperado[i], "El orden y nombre de las ramas debe respetar el catálogo.")
	if lista_nodos != null and lista_nodos.get_child_count() > 0:
		var fila := lista_nodos.get_child(0) as HBoxContainer
		var boton_habilidad := fila.get_child(1) as Button if fila != null and fila.get_child_count() > 1 else null
		_expect(boton_habilidad != null and boton_habilidad.text.contains("Habilidad 1"), "La rama debe mostrar el nombre de la habilidad.")
	var estado_habilidad := panel.get("_estado") as Label
	var boton_aprender := panel.get("_aprender") as Button
	_expect(estado_habilidad != null and estado_habilidad.text == "EN INTEGRACIÓN", "Una habilidad sin efecto implementado debe identificarse como en integración.")
	_expect(boton_aprender != null and not boton_aprender.visible, "Una habilidad sin efecto real no debe poder aprenderse.")
	_expect(not panel.get("_mensaje").visible, "Con catálogo publicado no debe aparecer el mensaje de pestaña en proceso.")
	panel.queue_free()

	var panel_vacio := PANEL_SCRIPT.new() as Control
	add_child(panel_vacio)
	await get_tree().process_frame
	panel_vacio.call("configurar_catalogo", [])
	_expect(panel_vacio.get("_mensaje").text == "Pestaña en proceso :P", "El catálogo vacío debe conservar el mensaje genérico solicitado.")
	panel_vacio.queue_free()

	var inventory := INVENTORY_SCENE.instantiate() as Control
	add_child(inventory)
	await get_tree().process_frame
	var tabs := inventory.get_node("Window/Margin/Column/Tabs") as TabContainer
	var habilidades_tab := inventory.get_node("Window/Margin/Column/Tabs/Habilidades") as Control
	var notas_tab := inventory.get_node("Window/Margin/Column/Tabs/Notas") as Control
	var boton_habilidades := inventory.get_node("Window/Margin/Column/TabButtons/Habilidades") as Button
	var boton_crafteo := inventory.get_node("Window/Margin/Column/TabButtons/Crafteo") as Button
	var boton_notas := inventory.get_node("Window/Margin/Column/TabButtons/Notas") as Button
	var barra_tabs := inventory.get_node("Window/Margin/Column/TabButtons") as HBoxContainer
	_expect(barra_tabs.get_children().find(boton_habilidades) == barra_tabs.get_children().find(boton_crafteo) + 1, "Habilidades debe quedar inmediatamente después de Crafteo en la barra.")
	_expect(tabs.get_tab_idx_from_control(habilidades_tab) == tabs.get_tab_idx_from_control(inventory.get_node("Window/Margin/Column/Tabs/Crafteo")) + 1, "El contenido de Habilidades debe quedar inmediatamente después de Crafteo.")
	boton_habilidades.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(habilidades_tab), "Habilidades debe abrir su pestaña.")
	boton_notas.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(notas_tab), "Notas debe conservar su destino.")

	inventory.queue_free()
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
