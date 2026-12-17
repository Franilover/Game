extends RefCounted
class_name HerbalistStationPanel

## Interfaz y flujo de recetas del Herbolario.
## La vista y la fabricación comparten el inventario real y las reglas botánicas.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const HERBALIST_RECIPE_RULES = preload("res://scripts/ui/services/herbalist_recipe_rules.gd")

var _tipo := ""
var _inventario: InventoryController
var _world_items: GarliaWorldItems
var _receta_seleccionada := ""
var _crear_selector: Callable
var _agregar_texto: Callable
var _limpiar_detalle: Callable
var _contar_item: Callable
var _mostrar_estado: Callable
var _actualizar: Callable
var _aplicar_fondo: Callable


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
	_crear_selector = callbacks.get("crear_selector", Callable())
	_agregar_texto = callbacks.get("agregar_texto", Callable())
	_limpiar_detalle = callbacks.get("limpiar_detalle", Callable())
	_contar_item = callbacks.get("contar_item", Callable())
	_mostrar_estado = callbacks.get("mostrar_estado", Callable())
	_actualizar = callbacks.get("actualizar", Callable())
	_aplicar_fondo = callbacks.get("aplicar_fondo", Callable())


func construir_elaboracion() -> void:
	if not is_instance_valid(_world_items):
		_agregar_texto.call("No se pudo acceder al catálogo compartido.")
		return
	if not _world_items.recetas_disponibles:
		_agregar_texto.call("Cargando recetas…")
		if not _world_items.recetas_cargadas.is_connected(_al_recetas_herbolario_cargadas):
			_world_items.recetas_cargadas.connect(_al_recetas_herbolario_cargadas, CONNECT_ONE_SHOT)
		return
	var recetas: Array[Dictionary] = []
	for receta in _world_items.obtener_recetas():
		if _receta_es_de_estacion(receta, "herbolario_elaboracion") or _receta_es_de_estacion(receta, "herbolario"):
			recetas.append(receta)
	if recetas.is_empty():
		_agregar_texto.call("Sin fórmulas disponibles.")
		return
	var layout_variant: Variant = _crear_selector.call(220.0, 260.0)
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
		var item := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
		var boton := MENU_LAYOUT.crear_boton_sprite(ITEM_ICON_RESOLVER.obtener_icono(item), seleccionado, Vector2(58, 58))
		boton.button_group = grupo
		boton.tooltip_text = str(receta.get("nombre", item.get("nombre", "Fórmula")))
		boton.pressed.connect(seleccionar_receta.bind(id))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)
	if not seleccion_valida:
		_receta_seleccionada = str(recetas[0].get("id", recetas[0].get("nombre", "")))
	_mostrar_detalle_receta_elaboracion(detalle)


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
		_agregar_texto.call("Las recetas todavía se están cargando. Cierra y vuelve a abrir esta mesa en unos momentos.")
		if not _world_items.recetas_cargadas.is_connected(_al_recetas_herbolario_cargadas):
			_world_items.recetas_cargadas.connect(_al_recetas_herbolario_cargadas, CONNECT_ONE_SHOT)
		return

	var layout := _crear_selector.call(220.0, 260.0)
	var lista := layout["list_content"] as GridContainer
	var detalle := layout["detail_content"] as VBoxContainer

	var vistos: Dictionary = {}
	var seleccion_inicial: Dictionary = {}
	var id_inicial := ""
	if is_instance_valid(_inventario):
		for objeto_variant in _inventario.runtime.state.items:
			if not objeto_variant is Dictionary:
				continue
			var objeto := objeto_variant as Dictionary
			if objeto.is_empty() or not _es_muestra_botanica(objeto):
				continue
			var item_id := str(objeto.get("item_id", objeto.get("id", "")))
			if item_id.is_empty() or vistos.has(item_id):
				continue
			var item_catalogo := _world_items.buscar_item_por_id(item_id)
			if item_catalogo.is_empty():
				continue
			vistos[item_id] = true
			if seleccion_inicial.is_empty():
				seleccion_inicial = item_catalogo
				id_inicial = item_id
			var boton := MENU_LAYOUT.crear_boton_sprite(ITEM_ICON_RESOLVER.obtener_icono(item_catalogo))
			PIXEL_UI_THEME.apply(boton, false)
			MENU_LAYOUT.agregar_cantidad(boton, _contar_item.call(item_id))
			boton.pressed.connect(mostrar_procesos_item.bind(item_id, item_catalogo, detalle))
			lista.add_child(boton)

	if vistos.is_empty():
		var vacio := Label.new()
		vacio.text = "No tienes materiales botánicos."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lista.add_child(vacio)
		var instruccion := Label.new()
		instruccion.text = "Sin materiales."
		instruccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(instruccion)
	else:
		_mostrar_procesos_item_herbolario(id_inicial, seleccion_inicial, detalle)


func mostrar_procesos_item(item_id: String, item: Dictionary, detalle: VBoxContainer) -> void:
	_limpiar_detalle.call(detalle)
	var cabecera := HBoxContainer.new()
	cabecera.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_theme_constant_override("separation", 8)
	detalle.add_child(cabecera)
	var marco_icono := Button.new()
	marco_icono.custom_minimum_size = Vector2(76, 76)
	marco_icono.text = ""
	marco_icono.disabled = true
	cabecera.add_child(marco_icono)
	PIXEL_UI_THEME.apply(marco_icono, false)
	var icono := TextureRect.new()
	icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono.offset_left = 6
	icono.offset_top = 6
	icono.offset_right = -6
	icono.offset_bottom = -6
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)
	marco_icono.add_child(icono)
	var encabezado := VBoxContainer.new()
	encabezado.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_child(encabezado)
	var nombre := Label.new()
	nombre.text = str(item.get("nombre", "Material"))
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	encabezado.add_child(nombre)
	var cantidad := Label.new()
	cantidad.text = "x%d" % _contar_item.call(item_id)
	encabezado.add_child(cantidad)
	var procesos := 0
	for receta in _world_items.obtener_recetas():
		var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
		if not _receta_es_botanica(receta) or not estacion_proceso or not _receta_usa_item(receta, item_id):
			continue
		procesos += 1
		agregar_tarjeta_receta(receta, detalle)
	if procesos == 0:
		var sin_procesos := Label.new()
		sin_procesos.text = "Sin procesos disponibles."
		sin_procesos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(sin_procesos)


func _receta_es_de_estacion(receta: Dictionary, estacion_buscada: String) -> bool:
	return HERBALIST_RECIPE_RULES.receta_es_de_estacion(receta, estacion_buscada)
func mostrar_procesos_item(item_id: String, item: Dictionary, detalle: VBoxContainer) -> void:
	_limpiar_detalle.call(detalle)
	var cabecera := HBoxContainer.new()
	cabecera.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_theme_constant_override("separation", 8)
	detalle.add_child(cabecera)
	var marco_icono := Button.new()
	marco_icono.custom_minimum_size = Vector2(76, 76)
	marco_icono.text = ""
	marco_icono.disabled = true
	cabecera.add_child(marco_icono)
	PIXEL_UI_THEME.apply(marco_icono, false)
	var icono := TextureRect.new()
	icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono.offset_left = 6
	icono.offset_top = 6
	icono.offset_right = -6
	icono.offset_bottom = -6
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(item)
	marco_icono.add_child(icono)
	var encabezado := VBoxContainer.new()
	encabezado.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera.add_child(encabezado)
	var nombre := Label.new()
	nombre.text = str(item.get("nombre", "Material"))
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	encabezado.add_child(nombre)
	var cantidad := Label.new()
	cantidad.text = "x%d" % _contar_item.call(item_id)
	encabezado.add_child(cantidad)
	var procesos := 0
	for receta in _world_items.obtener_recetas():
		var estacion_proceso := _receta_es_de_estacion(receta, "herbolario_secado")
		if not _receta_es_botanica(receta) or not estacion_proceso or not _receta_usa_item(receta, item_id):
			continue
		procesos += 1
		agregar_tarjeta_receta(receta, detalle)
	if procesos == 0:
		var sin_procesos := Label.new()
		sin_procesos.text = "Sin procesos disponibles."
		sin_procesos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(sin_procesos)


func _receta_usa_item(receta: Dictionary, item_id: String) -> bool:
	return HERBALIST_RECIPE_RULES.receta_usa_item(receta, item_id)
func _al_recetas_herbolario_cargadas(_recetas: Array) -> void:
	if is_inside_tree() and _tipo in ["herbolario_procesamiento", "herbolario_elaboracion"]:
		_actualizar.call()


func _receta_es_botanica(receta: Dictionary) -> bool:
	return HERBALIST_RECIPE_RULES.receta_es_botanica(receta, _world_items)
func _obtener_requisitos_receta_estacion(receta: Dictionary) -> Dictionary:
	return HERBALIST_RECIPE_RULES.obtener_requisitos_receta_estacion(receta)
func agregar_tarjeta_receta(receta: Dictionary, contenedor: VBoxContainer) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.add_child(tarjeta)
	_aplicar_fondo.call(tarjeta)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	tarjeta.add_child(columna)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var item_resultado := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	var suficientes := bool(requisitos.get("valida", false))
	var tiene_iconos := suficientes
	var fila_visual := HBoxContainer.new()
	fila_visual.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_visual.add_theme_constant_override("separation", 6)
	columna.add_child(fila_visual)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(68, 68)
	salida.text = ""
	salida.disabled = true
	fila_visual.add_child(salida)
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
	ingredientes.columns = 2
	ingredientes.add_theme_constant_override("h_separation", 4)
	ingredientes.add_theme_constant_override("v_separation", 4)
	fila_visual.add_child(ingredientes)
	if suficientes:
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			var requisito := requisito_variant as Dictionary
			var ingrediente_id := str(requisito.get("item_id", ""))
			var requerido := int(requisito.get("cantidad", 0))
			var item_ingrediente := _world_items.buscar_item_por_id(ingrediente_id)
			var disponible: int = int(_contar_item.call(ingrediente_id))
			var slot := Button.new()
			slot.custom_minimum_size = Vector2(48, 48)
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
			icono.custom_minimum_size = Vector2(0, 27)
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
	else:
		var invalido := Label.new()
		invalido.text = "—"
		ingredientes.add_child(invalido)

	var titulo := Label.new()
	titulo.text = str(receta.get("nombre", item_resultado.get("nombre", "Producto")))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(titulo)
	var boton := Button.new()
	boton.text = "Procesar"
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = not suficientes or not tiene_iconos or item_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_resultado)
	boton.pressed.connect(procesar_receta.bind(receta.duplicate(true)))
	columna.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _obtener_requisitos_receta_estacion(receta: Dictionary) -> Dictionary:
	return HERBALIST_RECIPE_RULES.obtener_requisitos_receta_estacion(receta)
func agregar_tarjeta_receta(receta: Dictionary, contenedor: VBoxContainer) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.add_child(tarjeta)
	_aplicar_fondo.call(tarjeta)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	tarjeta.add_child(columna)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var item_resultado := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	var suficientes := bool(requisitos.get("valida", false))
	var tiene_iconos := suficientes
	var fila_visual := HBoxContainer.new()
	fila_visual.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_visual.add_theme_constant_override("separation", 6)
	columna.add_child(fila_visual)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(68, 68)
	salida.text = ""
	salida.disabled = true
	fila_visual.add_child(salida)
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
	ingredientes.columns = 2
	ingredientes.add_theme_constant_override("h_separation", 4)
	ingredientes.add_theme_constant_override("v_separation", 4)
	fila_visual.add_child(ingredientes)
	if suficientes:
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			var requisito := requisito_variant as Dictionary
			var ingrediente_id := str(requisito.get("item_id", ""))
			var requerido := int(requisito.get("cantidad", 0))
			var item_ingrediente := _world_items.buscar_item_por_id(ingrediente_id)
			var disponible: int = int(_contar_item.call(ingrediente_id))
			var slot := Button.new()
			slot.custom_minimum_size = Vector2(48, 48)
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
			icono.custom_minimum_size = Vector2(0, 27)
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
	else:
		var invalido := Label.new()
		invalido.text = "—"
		ingredientes.add_child(invalido)

	var titulo := Label.new()
	titulo.text = str(receta.get("nombre", item_resultado.get("nombre", "Producto")))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(titulo)
	var boton := Button.new()
	boton.text = "Procesar"
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = not suficientes or not tiene_iconos or item_resultado.is_empty() or not ITEM_ICON_RESOLVER.tiene_icono(item_resultado)
	boton.pressed.connect(procesar_receta.bind(receta.duplicate(true)))
	columna.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func agregar_tarjeta_receta(receta: Dictionary, contenedor: VBoxContainer) -> void:
	var tarjeta := PanelContainer.new()
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.add_child(tarjeta)
	_aplicar_fondo.call(tarjeta)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 5)
	tarjeta.add_child(columna)

	var resultado_variant: Variant = receta.get("resultado", {})
	var resultado: Dictionary = resultado_variant if resultado_variant is Dictionary else {}
	var item_resultado := _world_items.buscar_item_por_id(str(resultado.get("item_id", "")))
	var requisitos := _obtener_requisitos_receta_estacion(receta)
	var suficientes := bool(requisitos.get("valida", false))
	var tiene_iconos := suficientes
	var fila_visual := HBoxContainer.new()
	fila_visual.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_visual.add_theme_constant_override("separation", 6)
	columna.add_child(fila_visual)

	var salida := Button.new()
	salida.custom_minimum_size = Vector2(68, 68)
	salida.text = ""
	salida.disabled = true
	fila_visual.add_child(salida)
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
	ingredientes.columns = 2
	ingredientes.add_theme_constant_override("h_separation", 4)
	ingredientes.add_theme_constant_override("v_separation", 4)
	fila_visual.add_child(ingredientes)
	if suficientes:
		for requisito_variant in requisitos.get("requisitos", []) as Array:
			var requisito := requisito_variant as Dictionary
			var ingrediente_id := str(requisito.get("item_id", ""))
			var requerido := int(requisito.get("cantidad", 0))
			var item_ingrediente := _world_items.buscar_item_por_id(ingrediente_id)
			var disponible: int = int(_contar_item.call(ingrediente_id))
			var slot := Button.new()
			slot.custom_minimum_size = Vector2(48, 48)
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
			icono.custom_minimum_size = Vector2(0, 27)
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
	else:
		var invalido := Label.new()
		invalido.text = "—"
		ingredientes.add_child(invalido)

	var titulo := Label.new()
	titulo.text = str(receta.get("nombre", item_resultado.get("nombre", "Producto")))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(titulo)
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
		if _contar_item.call(item_id) < requerido:
			_mostrar_estado.call("Faltan materiales para procesar esta receta.")
			return
		var item := _world_items.buscar_item_por_id(item_id)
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
	var objeto_resultado := _world_items.buscar_item_por_id(output_id)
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
func _crear_selector.call(ancho_lista: float = 148.0, alto: float = 250.0) -> Dictionary:
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(
		minf(900.0, maxf(320.0, viewport_size.x - 48.0)),
		minf(680.0, maxf(300.0, viewport_size.y - 48.0))
	)
	var layout := MENU_LAYOUT.crear_selector_dos_paneles(_contenido, ancho_lista, alto, 8)
	_aplicar_fondo.call(layout["list_panel"] as PanelContainer)
	_aplicar_fondo.call(layout["detail_panel"] as PanelContainer)
	return layout