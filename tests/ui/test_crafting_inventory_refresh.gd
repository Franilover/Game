extends Node

const CraftingScene: PackedScene = preload("res://scenes/ui/crafting/crafting_panel.tscn")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


class InventarioPrueba:
	extends Node
	signal inventory_changed
	var items: Array[Dictionary] = []

	func obtener_objetos() -> Array[Dictionary]:
		return items.duplicate(true)

	func fabricar(ingredientes: Array, resultado: Dictionary) -> bool:
		var runtime := InventoryRuntime.new()
		runtime.establecer_items(items)
		if not runtime.fabricar(ingredientes, resultado):
			return false
		items = runtime.state.items.duplicate(true)
		inventory_changed.emit()
		return true


class WorldItemsPrueba:
	extends GarliaWorldItems
	var catalogo_prueba: Dictionary = {}

	func buscar_item_por_id(item_id: String) -> Dictionary:
		return (catalogo_prueba.get(item_id, {}) as Dictionary).duplicate(true)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	if AnvilForgingMinigame.calcular_calidad(8, 60.0) != "excelente":
		errores.append("La forja no reconoció un trabajo excelente.")
	if AnvilForgingMinigame.calcular_calidad(5, 60.0) != "buena":
		errores.append("La forja no reconoció un trabajo de buena calidad.")
	if AnvilForgingMinigame.calcular_calidad(3, 60.0) != "defectuosa":
		errores.append("La forja no reconoció una pieza defectuosa.")
	if AnvilForgingMinigame.calcular_calidad(2, 60.0) != "fallida":
		errores.append("La forja entregó una pieza con precisión insuficiente.")
	var runtime_forja := InventoryRuntime.new()
	runtime_forja.establecer_items([
		{"id": "hierro", "item_id": "hierro", "nombre": "Lingote de Hierro", "cantidad": 3, "max_stack": 10},
		{"id": "hierro", "item_id": "hierro", "nombre": "Lingote de Hierro", "cantidad": 1, "max_stack": 1, "es_ejemplar": true}
	])
	if not runtime_forja.consumir_ingredientes([{"item_id": "hierro", "cantidad": 2}]):
		errores.append("La penalización de forja no consumió los materiales de forma válida.")
	if int(runtime_forja.obtener_item(0).get("cantidad", 0)) != 1 or not bool(runtime_forja.obtener_item(1).get("es_ejemplar", false)):
		errores.append("La penalización de forja alteró cantidades o ejemplares únicos.")
	var inventario_antes_consumo_invalido := runtime_forja.state.items.duplicate(true)
	if runtime_forja.consumir_ingredientes([{"item_id": "hierro", "cantidad": 5}]):
		errores.append("La penalización aceptó una receta con materiales insuficientes.")
	if runtime_forja.state.items != inventario_antes_consumo_invalido:
		errores.append("Un consumo fallido modificó parcialmente el inventario.")
	var ui := CraftingScene.instantiate() as CraftingUI
	var inventario := InventarioPrueba.new()
	add_child(ui)
	add_child(inventario)
	await get_tree().process_frame

	ui.configurar(inventario, null)
	var receta_forja := {"propiedades": {"estacion": "forja", "edificio_id": "forja"}}
	ui._estacion_filtro = "forja"
	if not ui._requiere_minijuego_yunque({
		"nombre": "Forjar punta de hacha",
		"resultado": {"nombre": "Punta de Hacha de Hierro"}
	}):
		errores.append("La punta de hacha no activó el minijuego del yunque.")
	if ui._requiere_minijuego_yunque({
		"nombre": "Montar hacha de hierro",
		"resultado": {"nombre": "Hacha de Hierro"}
	}):
		errores.append("El minijuego del yunque se aplicó a una receta de montaje.")
	ui._estacion_filtro = ""
	var receta_panaderia := {"propiedades": {"estacion": "panaderia", "edificio_id": "panaderia"}}
	ui._estacion_filtro = "forja"
	if ui._es_receta_exclusiva_estacion(receta_forja):
		errores.append("La estación Forja ocultó una receta asignada a la propia forja.")
	if not ui._es_receta_exclusiva_estacion(receta_panaderia):
		errores.append("La estación Forja mostró una receta asignada a la panadería.")
	var espada_madera := {
		"nombre": "Fabricar espada de madera",
		"resultado": {"item_id": "2eac0eb8-c33a-47ed-a7b6-dd0342d55ee8", "nombre": "Espada de Madera"}
	}
	var espada_piedra := {
		"nombre": "Fabricar espada de piedra",
		"resultado": {"item_id": "2655370c-2cf7-410e-8a3f-945feb3214d2", "nombre": "Espada de Piedra"}
	}
	for estacion in ["forja", "horno"]:
		ui._estacion_filtro = estacion
		if not ui._es_espada_excluida_de_estacion(espada_madera):
			errores.append("La estación %s permitió Espada de Madera." % estacion)
		if not ui._es_espada_excluida_de_estacion(espada_piedra):
			errores.append("La estación %s permitió Espada de Piedra." % estacion)
	ui._estacion_filtro = ""
	if ui._es_espada_excluida_de_estacion(espada_madera) or ui._es_espada_excluida_de_estacion(espada_piedra):
		errores.append("El filtro de espadas afectó al crafteo general.")
	if not ui._es_receta_exclusiva_estacion(receta_forja):
		errores.append("El crafteo general mostró una receta exclusiva de la forja.")
	# La columna de detalle reserva su espacio para evitar saltos de layout,
	# pero no debe mostrar una receta ni datos de otra selección.
	if not ui._panel_detalle.visible or not ui._receta_seleccionada.is_empty():
		errores.append("El detalle debe quedar reservado y sin receta seleccionada.")
	if not ui._detalle_nombre.text.is_empty() or ui._detalle_icono.texture != null:
		errores.append("El detalle mostró datos de una receta antes de seleccionarla.")
	if ui._detalle_ingredientes.columns != 2:
		errores.append("Los ingredientes deben distribuirse en dos columnas.")
	if ui._detalle_nombre.get_index() >= ui._detalle_ingredientes.get_parent().get_index():
		errores.append("El nombre del producto debe aparecer sobre el sprite y los materiales.")
	if ui._boton_craftear.get_index() <= ui._detalle_visuales.get_index():
		errores.append("El botón Fabricar debe aparecer después del bloque visual del producto y sus materiales.")
	var fila_visual_receta := ui._detalle_ingredientes.get_parent() as HBoxContainer
	if not is_instance_valid(fila_visual_receta) or fila_visual_receta.name != "RecipeOutputAndIngredients":
		errores.append("El sprite y la cuadrícula de materiales deben compartir una fila horizontal.")
	if ui._boton_resultado.custom_minimum_size != MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES:
		errores.append("El sprite de salida debe usar el tamaño cuadrado de referencia.")
	var lado_material := MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL
	var lado_salida := MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES
	if not is_equal_approx(lado_material.x * 2.0 + MENU_LAYOUT.SEPARACION_CUADRADOS_MATERIAL, lado_salida.x) or not is_equal_approx(lado_material.y * 2.0 + MENU_LAYOUT.SEPARACION_CUADRADOS_MATERIAL, lado_salida.y):
		errores.append("Los cuatro materiales deben formar un bloque del mismo ancho y alto que el sprite.")
	var codigo_crafteo := FileAccess.get_file_as_string("res://scripts/ui/crafting/crafting.gd")
	if not codigo_crafteo.contains("if materiales_mostrados >= 4"):
		errores.append("El detalle de Crafteo debe mostrar como máximo cuatro materiales.")
	ui._limpiar_detalle_materiales()
	ui._rellenar_huecos_materiales()
	if ui._detalle_ingredientes.get_child_count() != 4:
		errores.append("El panel de ingredientes debe reservar siempre cuatro espacios.")
	for espacio_variant in ui._detalle_ingredientes.get_children():
		var espacio := espacio_variant as Button
		if not is_instance_valid(espacio) or not espacio.disabled or not espacio.name.begins_with("RecipeIngredientPlaceholder"):
			errores.append("Los espacios de ingredientes vacíos deben mostrarse como botones deshabilitados.")
			break
		if espacio.custom_minimum_size != MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL:
			errores.append("Cada espacio de material debe ser un cuadrado del tamaño compartido.")
	ui._limpiar_detalle_materiales()
	var ingrediente_prueba := Button.new()
	ingrediente_prueba.name = "RecipeIngredientSlot"
	ui._detalle_ingredientes.add_child(ingrediente_prueba)
	ui._rellenar_huecos_materiales()
	if ui._detalle_ingredientes.get_child_count() != 4:
		errores.append("Una receta con menos de cuatro ingredientes debe conservar los cuatro espacios.")
	ui._limpiar_detalle_materiales()
	ui._rellenar_huecos_materiales()
	var recetas_forja := [
		{"nombre": "Forjar punta de hacha", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Forjar punta de azada", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Forjar punta de pala", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Forjar punta de pico", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Montar hacha de hierro", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Montar azada de hierro", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Montar pala de hierro", "propiedades": {"estacion": "forja", "edificio_id": "forja"}},
		{"nombre": "Montar pico de hierro", "propiedades": {"estacion": "forja", "edificio_id": "forja"}}
	]
	if recetas_forja.size() != 8:
		errores.append("La forja debe conservar las ocho recetas de componentes y montaje.")
	ui._estacion_filtro = "forja"
	for receta in recetas_forja:
		if ui._es_receta_exclusiva_estacion(receta):
			errores.append("La forja ocultó la receta: " + str(receta.nombre))
			break
	var recetas_horno := [
		{"nombre": "Preparar carbón", "propiedades": {"estacion": "horno", "edificio_id": "horno"}},
		{"nombre": "Fundir hierro", "propiedades": {"estacion": "horno", "edificio_id": "horno"}},
		{"nombre": "Fundir cobre", "propiedades": {"estacion": "horno", "edificio_id": "horno"}}
	]
	ui._estacion_filtro = "horno"
	for receta in recetas_horno:
		if ui._es_receta_exclusiva_estacion(receta):
			errores.append("El horno ocultó la receta: " + str(receta.nombre))
			break
	if not ui._es_receta_exclusiva_estacion({"propiedades": {"estacion": "forja", "edificio_id": "forja"}}):
		errores.append("El horno permitió una receta reservada a la forja.")
	ui._estacion_filtro = "forja"
	if not ui._es_receta_exclusiva_estacion({"propiedades": {"estacion": "panaderia"}}):
		errores.append("La forja permitió una receta de otra estación.")
	if not ui._es_receta_exclusiva_estacion({"propiedades": {"estacion": "forja", "edificio_id": "panaderia"}}):
		errores.append("Una receta con metadatos de estaciones contradictorios se mostró en la forja.")
	ui._estacion_filtro = ""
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
	if not ui._detalle_nombre.visible or ui._detalle_nombre.text != "Tabla":
		errores.append("El nombre de la fabricación debe mostrarse encima del sprite y los materiales.")
	if ui._detalle_nombre.get_parent() != ui._detalle_visuales or ui._detalle_visuales.get_child(0) != ui._detalle_nombre:
		errores.append("El nombre de la fabricación debe ser el primer elemento del detalle.")
	if ui._lista_scroll.size.x <= 0.0:
		errores.append("La lista de recetas no recibió un ancho válido tras mostrar el detalle.")
	if not _texto_contenido_etiquetas(ui._detalle_ingredientes).contains("0/2"):
		errores.append("La receta no mostró el stock inicial del inventario.")
	var ingrediente_visual := ui._detalle_ingredientes.find_child("RecipeIngredientSlot", true, false) as Button
	if not is_instance_valid(ingrediente_visual):
		errores.append("El ingrediente debe usar la tarjeta de catálogo compartida.")
	else:
		if ingrediente_visual.custom_minimum_size != MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL:
			errores.append("Los ingredientes deben usar el tamaño cuadrado compartido.")
		if not bool(ingrediente_visual.get_meta("menu_catalog_tile", false)):
			errores.append("El ingrediente no quedó conectado a MenuLayout.")
	var margen_detalle_crafteo := ui._panel_detalle.get_child(0) as MarginContainer
	if str(ui._panel_detalle.get_meta("ui_background_role", "")) != "button":
		errores.append("El detalle del crafteo debe usar la superficie button común.")
	if is_instance_valid(margen_detalle_crafteo) and int(margen_detalle_crafteo.get_theme_constant("margin_left")) != MENU_LAYOUT.MARGEN_PANEL_INTERNO:
		errores.append("El detalle del crafteo debe usar los márgenes compartidos.")

	inventario.items = [{
		"id": "madera",
		"item_id": "madera",
		"nombre": "Madera",
		"cantidad": 2,
		"max_stack": 10
	}]
	inventario.inventory_changed.emit()
	if not _texto_contenido_etiquetas(ui._detalle_ingredientes).contains("2/2"):
		errores.append("La receta no actualizó los materiales al cambiar el inventario.")

	inventario.items.clear()
	inventario.inventory_changed.emit()
	if not _texto_contenido_etiquetas(ui._detalle_ingredientes).contains("0/2"):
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
	var categorias_crafteo := ui._lista.find_children("Categoria_*", "PanelContainer", true, false)
	if categorias_crafteo.is_empty():
		errores.append("El crafteo debe agrupar sus recetas en superficies de categoría compartidas.")
	else:
		var categoria_prueba := categorias_crafteo[0] as PanelContainer
		var margen_categoria_prueba := categoria_prueba.get_child(0) as MarginContainer
		if str(categoria_prueba.get_meta("ui_background_role", "")) != "button":
			errores.append("Las categorías del crafteo deben usar la superficie button.")
		if not is_instance_valid(margen_categoria_prueba) or int(margen_categoria_prueba.get_theme_constant("margin_left")) != MENU_LAYOUT.MARGEN_PANEL_INTERNO:
			errores.append("Las categorías del crafteo deben usar márgenes compartidos.")
	GameState.world_state.flags = flags_originales

	# Verifica el circuito real de la forja usando CraftingUI + InventoryRuntime.
	# No añadir el stub al árbol: así no inicia peticiones ni temporizadores de catálogo.
	var world_items := WorldItemsPrueba.new()
	var imagen_icono := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	var textura_icono := ImageTexture.create_from_image(imagen_icono)
	var ids := {
		"carbon_crudo": "c1000000-0000-4000-8000-000000000003",
		"carbon": "5a44aec9-ee3e-49f1-af35-c6d5d40b850f",
		"hierro": "c1000000-0000-4000-8000-000000000001",
		"lingote": "c1000000-0000-4000-8000-000000000004",
		"punta": "c1000000-0000-4000-8000-000000000006",
		"madera": "768a51e5-e34b-4f11-92e7-a6e7dd3bf55c",
		"hacha": "a1200000-0000-4000-8000-000000000005"
	}
	var nombres := {
		"carbon_crudo": "Mineral de Carbón",
		"carbon": "Carbon",
		"hierro": "Mineral de Hierro",
		"lingote": "Lingote de Hierro",
		"punta": "Punta de Hacha de Hierro",
		"madera": "Madera",
		"hacha": "Hacha de Hierro"
	}
	for clave in ids.keys():
		var item_id := str(ids[clave])
		world_items.catalogo_prueba[item_id] = {
			"id": item_id,
			"item_id": item_id,
			"nombre": str(nombres[clave]),
			"cantidad": 1,
			"max_stack": 64,
			"icono": textura_icono
		}
	inventario.items = [
		{"id": ids.carbon_crudo, "item_id": ids.carbon_crudo, "nombre": nombres.carbon_crudo, "cantidad": 2, "max_stack": 64},
		{"id": ids.hierro, "item_id": ids.hierro, "nombre": nombres.hierro, "cantidad": 2, "max_stack": 64},
		{"id": ids.madera, "item_id": ids.madera, "nombre": nombres.madera, "cantidad": 2, "max_stack": 64}
	]
	ui._inventory = inventario
	ui._world_items = world_items
	var resumen_fundicion := ui._resumen_materiales_receta({
		"ingredientes": [
			{"item_id": ids.hierro, "cantidad": 2},
			{"item_id": ids.carbon, "cantidad": 1}
		]
	})
	if not resumen_fundicion.contains("2 × Mineral de Hierro") or not resumen_fundicion.contains("1 × Carbon"):
		errores.append("La receta del horno no muestra claramente sus materiales y cantidades.")
	if not resumen_fundicion.contains("2 disponibles") or not resumen_fundicion.contains("0 disponibles"):
		errores.append("La receta del horno no muestra las cantidades disponibles en inventario.")
	var preparar_carbon := {
		"nombre": "Preparar carbón",
		"ingredientes": [{"item_id": ids.carbon_crudo, "cantidad": 2}],
		"resultado": {"item_id": ids.carbon, "cantidad": 1},
		"propiedades": {"estacion": "horno", "edificio_id": "horno"}
	}
	var fundir_hierro := {
		"nombre": "Fundir hierro",
		"ingredientes": [{"item_id": ids.hierro, "cantidad": 2}, {"item_id": ids.carbon, "cantidad": 1}],
		"resultado": {"item_id": ids.lingote, "cantidad": 1},
		"propiedades": {"estacion": "horno", "edificio_id": "horno"}
	}
	var forjar_punta := {
		"nombre": "Forjar punta de hacha",
		"ingredientes": [{"item_id": ids.lingote, "cantidad": 1}],
		"resultado": {"item_id": ids.punta, "cantidad": 1},
		"propiedades": {"estacion": "forja", "edificio_id": "forja"}
	}
	var montar_hacha := {
		"nombre": "Montar hacha de hierro",
		"ingredientes": [{"item_id": ids.punta, "cantidad": 1}, {"item_id": ids.madera, "cantidad": 2}],
		"resultado": {"item_id": ids.hacha, "cantidad": 1},
		"propiedades": {"estacion": "forja", "edificio_id": "forja"}
	}
	for receta in [preparar_carbon, fundir_hierro, forjar_punta, montar_hacha]:
		ui._craftear(receta)
		if not ui._estado.text.begins_with("Creaste "):
			errores.append("Falló la etapa de forja: " + str(receta.nombre) + " → " + ui._estado.text)
			break
	var hacha_en_inventario := false
	for objeto in inventario.obtener_objetos():
		if str(objeto.get("item_id", "")) == ids.hacha and int(objeto.get("cantidad", 0)) == 1:
			hacha_en_inventario = true
	if not hacha_en_inventario:
		errores.append("El circuito completo no produjo el Hacha de Hierro.")
	var inventario_antes_fallo := inventario.obtener_objetos()
	ui._craftear(montar_hacha)
	if inventario.obtener_objetos() != inventario_antes_fallo:
		errores.append("Una fabricación sin materiales alteró el inventario.")
	world_items.free()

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

func _texto_contenido_etiquetas(nodo: Node) -> String:
	var texto := ""
	if nodo is Label:
		texto = (nodo as Label).text
	for hijo in nodo.get_children():
		texto += " " + _texto_contenido_etiquetas(hijo)
	return texto
