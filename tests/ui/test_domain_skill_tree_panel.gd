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
	_expect(estado_habilidad != null and estado_habilidad.text == "No disponible", "Una habilidad sin efecto implementado debe mostrarse sin texto técnico.")
	_expect(boton_aprender != null and not boton_aprender.visible, "Una habilidad sin efecto real no debe poder aprenderse.")
	_expect(not panel.get("_mensaje").visible, "Con catálogo publicado no debe aparecer el mensaje de pestaña en proceso.")
	panel.queue_free()

	var panel_vacio := PANEL_SCRIPT.new() as Control
	add_child(panel_vacio)
	await get_tree().process_frame
	panel_vacio.call("configurar_catalogo", [])
	_expect(panel_vacio.get("_mensaje").text == "Sin habilidades disponibles.", "El catálogo vacío debe mostrar un mensaje breve y natural.")
	panel_vacio.queue_free()

	var inventory := INVENTORY_SCENE.instantiate() as Control
	add_child(inventory)
	await get_tree().process_frame
	var tabs := inventory.get_node("Window/Margin/Column/Tabs") as TabContainer
	var profesiones_tab := inventory.get_node("Window/Margin/Column/Tabs/Profesiones") as Control
	var notas_tab := inventory.get_node("Window/Margin/Column/Tabs/Notas") as Control
	var boton_profesiones := inventory.get_node("Window/Margin/Column/TabButtons/Profesiones") as Button
	var boton_notas := inventory.get_node("Window/Margin/Column/TabButtons/Notas") as Button
	var barra_tabs := inventory.get_node("Window/Margin/Column/TabButtons") as HBoxContainer
	_expect(boton_profesiones.text == "Profesiones", "La pestaña debe identificarse como Profesiones.")
	_expect(inventory.get_node_or_null("Window/Margin/Column/TabButtons/Crafteo") == null, "Crafteo ya no debe ocupar una pestaña.")
	_expect(inventory.get_node_or_null("Window/Margin/Column/Tabs/Crafteo") == null, "El panel de Crafteo debe vivir fuera del TabContainer.")
	_expect(inventory.get_node_or_null("Window/CraftingFloatingButton") != null, "El inventario debe mostrar el botón flotante de Crafteo.")
	_expect(inventory.get_node_or_null("Window/CraftingOverlay") != null, "El acceso debe abrir una capa propia de Crafteo.")
	_expect(barra_tabs.get_children().find(boton_profesiones) >= 0, "Profesiones debe conservar su posición en la navegación.")
	_expect(inventory.get_node_or_null("Window/Margin/Column/TabButtons/Habilidades") == null, "La navegación ya no debe mostrar Habilidades.")
	boton_profesiones.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(profesiones_tab), "Profesiones debe abrir su pestaña.")
	boton_notas.pressed.emit()
	_expect(tabs.current_tab == tabs.get_tab_idx_from_control(notas_tab), "Notas debe conservar su destino.")
	var boton_crafteo := inventory.get_node("Window/CraftingFloatingButton") as TextureButton
	var overlay_crafteo := inventory.get_node("Window/CraftingOverlay") as Control
	var cerrar_crafteo := inventory.get_node("Window/CraftingOverlay/CloseCraftingButton") as Button
	_expect(not overlay_crafteo.visible and boton_crafteo.visible, "El panel de Crafteo debe iniciar cerrado.")
	boton_crafteo.pressed.emit()
	_expect(overlay_crafteo.visible and not boton_crafteo.visible, "El botón flotante debe abrir Crafteo sobre el inventario.")
	cerrar_crafteo.pressed.emit()
	_expect(not overlay_crafteo.visible and boton_crafteo.visible, "El botón de cierre debe regresar al inventario.")

	var instituciones := [{
		"id": "institucion_prueba",
		"nombre": "Casa de Comercio",
		"descripcion": "Actividad comercial de Torres."
	}]
	var cargos := [{
		"id": "cargo_prueba",
		"institucion_id": "institucion_prueba",
		"nombre": "Comerciante",
		"descripcion": "Participación en la actividad comercial.",
		"beneficios": ["Acceso a beneficios de prueba."]
	}]
	profesiones_tab.call("configurar_catalogos", instituciones, cargos, [])
	# La UI reconstruye filas con queue_free(); esperar al siguiente frame
	# antes de medir el contenido ya reemplazado por el catálogo de prueba.
	await get_tree().process_frame
	var lista_profesiones: VBoxContainer = profesiones_tab.get("_contenedor_lista")
	var detalle_profesiones: VBoxContainer = profesiones_tab.get("_contenedor_detalle")
	_expect(lista_profesiones.get_child_count() == 1, "El panel debe mostrar las instituciones del catálogo.")
	_expect(_contiene_texto(detalle_profesiones, "Comerciante"), "El detalle debe mostrar el cargo disponible.")
	_expect(_contiene_texto(detalle_profesiones, "Beneficios"), "El detalle debe reservar una sección para beneficios.")
	_expect(_contiene_texto(detalle_profesiones, "Acceso a beneficios de prueba."), "Los beneficios deben proceder del catálogo.")

	inventory.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("ProfessionPanelContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("DomainSkillTreePanelContract: FAIL: " + message)


func _contiene_texto(nodo: Node, texto: String) -> bool:
	if nodo is Label and (nodo as Label).text.contains(texto):
		return true
	if nodo is Button and (nodo as Button).text.contains(texto):
		return true
	for hijo in nodo.get_children():
		if _contiene_texto(hijo, texto):
			return true
	return false

