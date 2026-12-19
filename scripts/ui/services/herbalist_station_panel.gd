extends RefCounted
class_name HerbalistStationPanel

## Panel y flujo de recetas del Herbolario.
## La selección y validación de materiales se hace contra el inventario real.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const HERBALIST_RECIPE_RULES = preload("res://scripts/ui/services/herbalist_recipe_rules.gd")

var _tipo := ""
var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _receta_seleccionada := ""
var _item_procesamiento_seleccionado := ""
var _receta_proceso_seleccionada := ""
var _crear_selector: Callable
var _agregar_texto: Callable
var _limpiar_detalle: Callable
var _contar_item: Callable
var _mostrar_estado: Callable
var _actualizar: Callable
var _solicitar_recetas: Callable


func configurar(
	tipo: String,
	inventario: InventoryController,
	world_items: GarliaWorldItems,
	callbacks: Dictionary
) -> void:
	_tipo = tipo.strip_edges().to_lower()
	_inventario = inventario
	_world_items = world_items
	_receta_seleccionada = ""
	_item_procesamiento_seleccionado = ""
	_receta_proceso_seleccionada = ""
	_crear_selector = callbacks.get("crear_selector", Callable())
	_agregar_texto = callbacks.get("agregar_texto", Callable())
	_limpiar_detalle = callbacks.get("limpiar_detalle", Callable())
	_contar_item = callbacks.get("contar_item", Callable())
	_mostrar_estado = callbacks.get("mostrar_estado", Callable())
	_actualizar = callbacks.get("actualizar", Callable())
	_solicitar_recetas = callbacks.get("solicitar_recetas", Callable())


func construir_elaboracion() -> void:
	if not is_instance_valid(_world_items):
		_agregar_texto.call("No se pudo acceder al catálogo compartido.")
		return
	if not _world_items.recetas_disponibles:
		_agregar_texto.call("Cargando recetas…")
		if _solicitar_recetas.is_valid():
			_solicitar_recetas.call()
		return
	var recetas: Array[Dictionary] = []
	for receta in _world_items.obtener_recetas():
		if _receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario"):
			recetas.append(receta)
	if recetas.is_empty():
		_agregar_texto.call("Sin fórmulas disponibles.")
		return
	var layout_variant: Variant = _crear_selector.call(MENU_LAYOUT.ANCHO_LISTA_SERVICIO, MENU_LAYOUT.ALTO_SELECTOR_SERVICIO)
	if not layout_variant is Dictionary:
		_agregar_texto.call("No se pudo construir la mesa del Herbolario.")
		return
	var layout: Dictionary = layout_variant
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer
	var grupo := ButtonGroup.new()
	var seleccion_valida := false
	for receta in recetas:
		var id := str(receta.get("id", receta.get("nombre", "")))
		var seleccionado := id == _receta_seleccionada
		seleccion_valida = seleccion_valida or seleccionado
		var resultado_variant: Variant = receta.get("resultado", {})
		var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
		var item: Dictionary = _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
		var boton: Button = MENU_LAYOUT.crear_boton_catalogo(
			ITEM_ICON_RESOLVER.obtener_icono(item),
			str(receta.get("nombre", item.get("nombre", "Fórmula"))),
			0,
			seleccionado,
			grupo,
			MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
			false,
			false
		)
		boton.pressed.connect(seleccionar_receta.bind(id))
		lista.add_child(boton)
	if not seleccion_valida:
		_receta_seleccionada = str(recetas[0].get("id", recetas[0].get("nombre", "")))
	mostrar_detalle_receta_elaboracion(detalle)


func seleccionar_receta(receta_id: String) -> void:
	_receta_seleccionada = receta_id
	_actualizar.call()


func mostrar_detalle_receta_elaboracion(detalle: VBoxContainer) -> void:
	_limpiar_detalle.call(detalle)
	for receta in _world_items.obtener_recetas():
		if not (_receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario")):
			continue
		var id := str(receta.get("id", receta.get("nombre", "")))
		if id != _receta_seleccionada:
			continue
		agregar_tarjeta_receta(receta, detalle)
		return


func construir_procesamiento() -> void:
	if not is_instance_valid(_world_items):
		_agregar_texto.call("No se pudo acceder al catálogo compartido.")
		return
	if not _world_items.recetas_disponibles:
		_agregar_texto.call("Cargando recetas. Vuelve a intentarlo en unos momentos.")
		if _solicitar_recetas.is_valid():
			_solicitar_recetas.call()
		return

	# Procesamiento usa la misma plantilla Selector que Fabricación de Forja:
	# inventario y muestra seleccionada arriba; procesos y detalle abajo.
	var layout_variant: Variant = _crear_selector.call(
		MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
		MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
		true
	)
	if not layout_variant is Dictionary:
		_agregar_texto.call("No se pudo construir la mesa del Herbolario.")
		return
	var layout: Dictionary = layout_variant
	var inventario_lista := layout.get("inventory_content") as GridContainer
	var detalle_muestra := layout.get("selected_item_content") as VBoxContainer
	var lista_procesos := layout.get("options_content") as GridContainer
	var detalle_proceso := layout.get("detail_content") as VBoxContainer
	if (
		not is_instance_valid(inventario_lista)
		or not is_instance_valid(detalle_muestra)
		or not is_instance_valid(lista_procesos)
		or not is_instance_valid(detalle_proceso)
	):
		_agregar_texto.call("La plantilla Selector no contiene todas sus secciones.")
		return

	for seccion in [inventario_lista, detalle_muestra, lista_procesos, detalle_proceso]:
		_limpiar_contenedor_selector(seccion)

	var items_botanicos: Array[Dictionary] = []
	var vistos: Dictionary = {}
	if is_instance_valid(_inventario):
		for objeto_variant in _inventario.runtime.state.items:
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			if objeto.is_empty() or not _es_muestra_botanica(objeto):
				continue
			var item_id := str(objeto.get("item_id", objeto.get("id", ""))).strip_edges()
			if item_id.is_empty() or vistos.has(item_id):
				continue
			var item_catalogo: Dictionary = _world_items.buscar_item_por_id(item_id)
			if item_catalogo.is_empty():
				continue
			vistos[item_id] = true
			items_botanicos.append({
				"id": item_id,
				"item": item_catalogo
			})

	if items_botanicos.is_empty():
		_agregar_mensaje_selector(inventario_lista, "Sin materiales")
		_agregar_mensaje_selector(detalle_muestra, "Selecciona una muestra")
		_agregar_mensaje_selector(lista_procesos, "Sin procesos")
		_agregar_mensaje_selector(detalle_proceso, "No hay procesos disponibles.")
		_item_procesamiento_seleccionado = ""
		_receta_proceso_seleccionada = ""
		return

	var seleccion_encontrada := false
	for registro in items_botanicos:
		if str(registro.get("id", "")) == _item_procesamiento_seleccionado:
			seleccion_encontrada = true
			break
	if not seleccion_encontrada:
		_item_procesamiento_seleccionado = str(items_botanicos[0].get("id", ""))

	var grupo_inventario := ButtonGroup.new()
	var item_inicial: Dictionary = {}
	for registro in items_botanicos:
		var item_id := str(registro.get("id", ""))
		var item_catalogo: Dictionary = registro.get("item", {})
		var seleccionado := item_id == _item_procesamiento_seleccionado
		if seleccionado:
			item_inicial = item_catalogo
		var boton: Button = MENU_LAYOUT.crear_boton_catalogo(
			ITEM_ICON_RESOLVER.obtener_icono(item_catalogo),
			str(item_catalogo.get("nombre", item_id)),
			int(_contar_item.call(item_id)),
			seleccionado,
			grupo_inventario,
			MENU_LAYOUT.TAMANO_TARJETA_CATALOGO
		)
		boton.pressed.connect(mostrar_procesos_item.bind(item_id, item_catalogo, layout))
		inventario_lista.add_child(boton)

	if not item_inicial.is_empty():
		mostrar_procesos_item(_item_procesamiento_seleccionado, item_inicial, layout)


func mostrar_procesos_item(item_id: String, item: Dictionary, layout: Dictionary) -> void:
	_item_procesamiento_seleccionado = item_id
	var detalle_muestra := layout.get("selected_item_content") as VBoxContainer
	var lista_procesos := layout.get("options_content") as GridContainer
	var detalle_proceso := layout.get("detail_content") as VBoxContainer
	if (
		not is_instance_valid(detalle_muestra)
		or not is_instance_valid(lista_procesos)
		or not is_instance_valid(detalle_proceso)
	):
		return

	_limpiar_contenedor_selector(detalle_muestra)
	_limpiar_contenedor_selector(lista_procesos)
	_limpiar_contenedor_selector(detalle_proceso)

	var nombre_item := Label.new()
	nombre_item.text = str(item.get("nombre", "Material"))
	nombre_item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre_item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle_muestra.add_child(nombre_item)

	var icono: TextureRect = MENU_LAYOUT.crear_superficie_vista_previa(
		detalle_muestra,
		Vector2(68.0, 68.0),
		"HerbalistItemPreviewSurface",
		"HerbalistItemPreview",
		MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO
	)
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)

	var cantidad := Label.new()
	cantidad.text = "x%d" % _contar_item.call(item_id)
	cantidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle_muestra.add_child(cantidad)

	var recetas_proceso: Array[Dictionary] = []
	for receta in _world_items.obtener_recetas():
		var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
		if not _receta_es_botanica(receta) or not estacion_proceso or not _receta_usa_item(receta, item_id):
			continue
		recetas_proceso.append(receta)

	if recetas_proceso.is_empty():
		_receta_proceso_seleccionada = ""
		_agregar_mensaje_selector(lista_procesos, "Sin procesos")
		_agregar_mensaje_selector(detalle_proceso, "Esta muestra no tiene procesos disponibles.")
		return

	var seleccion_valida := false
	for receta in recetas_proceso:
		var id_receta := str(receta.get("id", receta.get("nombre", "")))
		if id_receta == _receta_proceso_seleccionada:
			seleccion_valida = true
			break
	if not seleccion_valida:
		_receta_proceso_seleccionada = str(recetas_proceso[0].get("id", recetas_proceso[0].get("nombre", "")))

	var grupo_procesos := ButtonGroup.new()
	var receta_inicial: Dictionary = {}
	for receta in recetas_proceso:
		var id_receta := str(receta.get("id", receta.get("nombre", "")))
		var resultado_variant: Variant = receta.get("resultado", {})
		var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
		var item_resultado: Dictionary = _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
		var nombre_resultado := str(receta.get("nombre", item_resultado.get("nombre", "Proceso")))
		var seleccionado := id_receta == _receta_proceso_seleccionada
		if seleccionado:
			receta_inicial = receta
		var boton: Button = MENU_LAYOUT.crear_boton_catalogo(
			ITEM_ICON_RESOLVER.obtener_icono(item_resultado),
			nombre_resultado,
			0,
			seleccionado,
			grupo_procesos,
			MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,
			false,
			false
		)
		boton.pressed.connect(_seleccionar_proceso.bind(receta.duplicate(true), detalle_proceso))
		lista_procesos.add_child(boton)

	if not receta_inicial.is_empty():
		_seleccionar_proceso(receta_inicial, detalle_proceso)


func _seleccionar_proceso(receta: Dictionary, detalle: VBoxContainer) -> void:
	_receta_proceso_seleccionada = str(receta.get("id", receta.get("nombre", "")))
	_limpiar_detalle.call(detalle)
	agregar_tarjeta_receta(receta, detalle)


func _limpiar_contenedor_selector(contenedor: Control) -> void:
	for hijo in contenedor.get_children():
		contenedor.remove_child(hijo)
		hijo.queue_free()


func _agregar_mensaje_selector(contenedor: Control, texto: String) -> void:
	var mensaje := Label.new()
	mensaje.text = texto
	mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mensaje.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contenedor.add_child(mensaje)


func _receta_es_de_estacion(receta: Dictionary, estacion_buscada: String) -> bool:
	return HERBALIST_RECIPE_RULES.receta_es_de_estacion(receta, estacion_buscada)


func _receta_usa_item(receta: Dictionary, item_id: String) -> bool:
	return HERBALIST_RECIPE_RULES.receta_usa_item(receta, item_id)


func _receta_es_botanica(receta: Dictionary) -> bool:
	return HERBALIST_RECIPE_RULES.receta_es_botanica(receta, _world_items)


func _obtener_requisitos_receta_estacion(receta: Dictionary) -> Dictionary:
	return HERBALIST_RECIPE_RULES.obtener_requisitos_receta_estacion(receta)


func agregar_tarjeta_receta(receta: Dictionary, contenedor: VBoxContainer) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tarjeta.set_meta("ui_background_role", "transparent")
	PIXEL_UI_THEME.apply(tarjeta, false)
	contenedor.add_child(tarjeta)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	tarjeta.add_child(columna)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var item_resultado: Dictionary = _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	var suficientes := bool(requisitos.get("valida", false))
	var tiene_iconos := suficientes
	var titulo := Label.new()
	titulo.text = str(receta.get("nombre", item_resultado.get("nombre", "Producto")))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(titulo)
	# El producto y sus cuatro materiales comparten una fila cuadrada equilibrada.
	var fila_visuales := HBoxContainer.new()
	fila_visuales.name = "HerbalistOutputAndIngredients"
	fila_visuales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_visuales.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_visuales.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_CUADRADOS_MATERIAL)
	columna.add_child(fila_visuales)

	var salida := Button.new()
	salida.custom_minimum_size = MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES
	salida.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	salida.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	salida.text = ""
	salida.disabled = true
	fila_visuales.add_child(salida)
	PIXEL_UI_THEME.apply(salida, false)
	var icono_salida := TextureRect.new()
	icono_salida.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono_salida.offset_left = 6
	icono_salida.offset_top = 6
	icono_salida.offset_right = -6
	icono_salida.offset_bottom = -6
	icono_salida.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_salida.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono_salida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono_salida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_salida.texture = ITEM_ICON_RESOLVER.obtener_icono(item_resultado)
	salida.add_child(icono_salida)

	var ingredientes := GridContainer.new()
	ingredientes.name = "RecipeIngredientsGrid"
	ingredientes.columns = 2
	ingredientes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ingredientes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ingredientes.add_theme_constant_override("h_separation", MENU_LAYOUT.SEPARACION_CUADRADOS_MATERIAL)
	ingredientes.add_theme_constant_override("v_separation", MENU_LAYOUT.SEPARACION_CUADRADOS_MATERIAL)
	fila_visuales.add_child(ingredientes)

	if suficientes:
		var materiales_mostrados := 0
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			if materiales_mostrados >= 4:
				break
			var requisito := requisito_variant as Dictionary
			var ingrediente_id := str(requisito.get("item_id", ""))
			var requerido := int(requisito.get("cantidad", 0))
			var item_ingrediente: Dictionary = _world_items.buscar_item_por_id(ingrediente_id)
			var disponible: int = int(_contar_item.call(ingrediente_id))
			var slot := Button.new()
			slot.custom_minimum_size = MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL
			slot.text = ""
			slot.disabled = true
			ingredientes.add_child(slot)
			PIXEL_UI_THEME.apply(slot, false)
			var contenido_slot := VBoxContainer.new()
			contenido_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			contenido_slot.alignment = BoxContainer.ALIGNMENT_CENTER
			contenido_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(contenido_slot)
			var icono := TextureRect.new()
			icono.custom_minimum_size = Vector2(0.0, 21.0)
			icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item_ingrediente)
			contenido_slot.add_child(icono)
			var cuenta := Label.new()
			cuenta.text = "%d/%d" % [disponible, requerido]
			cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cuenta.add_theme_font_size_override("font_size", 9)
			cuenta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contenido_slot.add_child(cuenta)
			if item_ingrediente.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_ingrediente):
				tiene_iconos = false
			if disponible < requerido:
				suficientes = false
			materiales_mostrados += 1


	MENU_LAYOUT.rellenar_huecos_materiales(
		ingredientes,
		4,
		"HerbalistIngredientPlaceholder",
		MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL
	)

	var boton := Button.new()
	boton.text = "Procesar"
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = not suficientes or not tiene_iconos or item_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_resultado)
	boton.pressed.connect(procesar_receta.bind(receta.duplicate(true)))
	columna.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func procesar_receta(receta: Dictionary) -> void:
	if not is_instance_valid(_inventario) or not is_instance_valid(_world_items):
		_mostrar_estado.call("No se pudo acceder al inventario o al catálogo.")
		return
	var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
	var estacion_elaboracion := _receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario")
	if not _receta_es_botanica(receta) or (_tipo == "herbolario_procesamiento" and not estacion_proceso) or (_tipo == "herbolario_elaboracion" and not estacion_elaboracion):
		_mostrar_estado.call("Esta receta no pertenece a esta mesa del Herbolario.")
		_actualizar.call()
		return
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	if not bool(requisitos.get("valida", false)):
		_mostrar_estado.call("La receta contiene ingredientes inválidos.")
		return
	for requisito_variant in requisitos.get("requisitos", []) as Array:
		var requisito := requisito_variant as Dictionary
		var item_id := str(requisito.get("item_id", ""))
		var requerido := int(requisito.get("cantidad", 0))
		if int(_contar_item.call(item_id)) < requerido:
			_mostrar_estado.call("Faltan materiales para procesar esta receta.")
			return
		var item: Dictionary = _world_items.buscar_item_por_id(item_id)
		if item.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item):
			_mostrar_estado.call("Falta un objeto o sprite de ingrediente en el catálogo.")
			return
	var resultado_variant: Variant = receta.get("resultado", {})
	if not resultado_variant is Dictionary:
		_mostrar_estado.call("La receta no define un resultado válido.")
		return
	var resultado := resultado_variant as Dictionary
	var output_id := str(resultado.get("item_id", ""))
	var output_cantidad := maxi(1, int(resultado.get("cantidad", 1)))
	var objeto_resultado: Dictionary = _world_items.buscar_item_por_id(output_id)
	if objeto_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(objeto_resultado):
		_mostrar_estado.call("El producto no está disponible o todavía no tiene sprite.")
		return
	objeto_resultado["cantidad"] = output_cantidad
	objeto_resultado["max_stack"] = maxi(1, int(objeto_resultado.get("max_stack", 1)))
	# Ingredientes y resultado se confirman en una sola operación.
	# Si falta stock o espacio, el runtime descarta la propuesta completa.
	if not _inventario.fabricar_desde_ui(ingredientes_variant as Array, objeto_resultado):
		_mostrar_estado.call("No se pudo completar: revisa materiales y espacio. No se modificó el inventario.")
		return
	if is_instance_valid(GameState) and GameState.has_method("registrar_fabricacion_progresion"):
		GameState.registrar_fabricacion_progresion(receta, objeto_resultado)
	GameState.call_deferred("_ejecutar_guardado_rapido")
	var nombre_producto := str(objeto_resultado.get("nombre", "producto"))
	_mostrar_estado.call("Procesaste la muestra y obtuviste: " + nombre_producto + ".")
	_actualizar.call()


func _es_muestra_botanica(objeto: Dictionary) -> bool:
	return HERBALIST_RECIPE_RULES.es_muestra_botanica(objeto)