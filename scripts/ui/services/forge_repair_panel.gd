extends RefCounted
class_name ForgeRepairPanel

## Panel de reparación de la Forja.
## El controlador general conserva el inventario y proporciona callbacks
## compartidos; este componente concentra selección, presentación y transacción.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")

const PRECIO_REPARACION_BRUNA := 15

var _inventario: InventoryController
var _herramienta_seleccionada := -1
var _obtener_material_reparacion: Callable
var _contar_item: Callable
var _buscar_slot_item: Callable
var _mostrar_estado: Callable
var _actualizar: Callable


func configurar(inventario: InventoryController, callbacks: Dictionary) -> void:
	_inventario = inventario
	_obtener_material_reparacion = callbacks.get("material_reparacion", Callable())
	_contar_item = callbacks.get("contar_item", Callable())
	_buscar_slot_item = callbacks.get("buscar_slot_item", Callable())
	_mostrar_estado = callbacks.get("mostrar_estado", Callable())
	_actualizar = callbacks.get("actualizar", Callable())


func construir(contenido: VBoxContainer) -> void:
	if not is_instance_valid(_inventario):
		return

	var layout := MENU_LAYOUT.crear_selector_dos_paneles(
		contenido,
		MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
		MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
		MENU_LAYOUT.SEPARACION_COMPONENTES,
		MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO,
		MENU_LAYOUT.ANCHO_DETALLE_SERVICIO,
		"ForgeRepair"
	)
	var lista := layout.get("list_content") as GridContainer
	var detalle := layout.get("detail_content") as VBoxContainer
	if not is_instance_valid(lista) or not is_instance_valid(detalle):
		return

	var indices: Array[int] = []
	for indice in range(_inventario.runtime.state.items.size()):
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		if _es_herramienta_reparable(objeto) and _puede_reparar(indice):
			indices.append(indice)

	if indices.is_empty():
		var vacio := Label.new()
		vacio.text = "No tienes nada que reparar."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lista.add_child(vacio)
		var instruccion := Label.new()
		instruccion.text = "Selecciona una herramienta para ver su reparación."
		instruccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(instruccion)
		return

	if not indices.has(_herramienta_seleccionada):
		_herramienta_seleccionada = indices[0]

	var rejilla := lista
	rejilla.columns = MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO
	rejilla.add_theme_constant_override("h_separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	rejilla.add_theme_constant_override("v_separation", MENU_LAYOUT.SEPARACION_TARJETAS)

	var grupo_herramientas := ButtonGroup.new()
	for indice in indices:
		var objeto: Dictionary = _inventario.runtime.state.items[indice]
		var nombre := str(objeto.get("nombre", objeto.get("item_id", "Herramienta")))
		var boton_icono: Button = MENU_LAYOUT.crear_boton_catalogo(
			ITEM_ICON_RESOLVER.obtener_icono(objeto),
			nombre,
			0,
			indice == _herramienta_seleccionada,
			grupo_herramientas,
			MENU_LAYOUT.TAMANO_TARJETA_CATALOGO
		)
		boton_icono.pressed.connect(seleccionar_herramienta.bind(indice))
		rejilla.add_child(boton_icono)

	var herramienta: Dictionary = _inventario.runtime.state.items[_herramienta_seleccionada]
	var propiedades: Dictionary = herramienta.get("propiedades_game", {})
	var maximo := maxi(1, int(propiedades.get("durabilidad", 1)))
	var actual := clampi(int(herramienta.get("durabilidad_actual", maximo)), 0, maximo)

	var vista_previa: TextureRect = MENU_LAYOUT.crear_superficie_vista_previa(
		detalle,
		Vector2(88.0, 88.0),
		"ForgeRepairPreviewSurface",
		"ForgeRepairPreview",
		MENU_LAYOUT.MARGEN_VISTA_PREVIA
	)
	vista_previa.texture = ITEM_ICON_RESOLVER.obtener_icono(herramienta)
	var nombre_herramienta := Label.new()
	nombre_herramienta.text = str(herramienta.get("nombre", "Herramienta"))
	nombre_herramienta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre_herramienta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle.add_child(nombre_herramienta)
	var texto_durabilidad := Label.new()
	texto_durabilidad.text = "%d / %d" % [actual, maximo]
	texto_durabilidad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(texto_durabilidad)

	var barra := ProgressBar.new()
	barra.min_value = 0
	barra.max_value = maximo
	barra.value = actual
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 12)
	detalle.add_child(barra)
	PIXEL_UI_THEME.apply(barra, false)

	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	acciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle.add_child(acciones)

	var material_id := str(_obtener_material_reparacion.call(herramienta))
	var boton_yunque := Button.new()
	boton_yunque.text = "Yunque"
	boton_yunque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_yunque.disabled = material_id.is_empty() or int(_contar_item.call(material_id)) < 1
	boton_yunque.pressed.connect(_reparar_con_material.bind(_herramienta_seleccionada, material_id))
	acciones.add_child(boton_yunque)
	PIXEL_UI_THEME.apply(boton_yunque, false)

	var boton_bruna := Button.new()
	MENU_LAYOUT.configurar_boton_accion_precio(boton_bruna, "Reparar con Bruna", "¤ %d" % PRECIO_REPARACION_BRUNA)
	boton_bruna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_bruna.disabled = GameState.obtener_dinero() < PRECIO_REPARACION_BRUNA
	boton_bruna.pressed.connect(_reparar_con_bruna.bind(_herramienta_seleccionada))
	acciones.add_child(boton_bruna)
	PIXEL_UI_THEME.apply(boton_bruna, false)


func seleccionar_herramienta(indice: int) -> void:
	_herramienta_seleccionada = indice
	_actualizar.call()


func _es_herramienta_reparable(objeto: Dictionary) -> bool:
	if objeto.is_empty():
		return false
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return false
	var propiedades := propiedades_variant as Dictionary
	var maximo := int(propiedades.get("durabilidad", 0))
	var recoleccion_variant: Variant = propiedades.get("recoleccion", {})
	var tiene_recoleccion := recoleccion_variant is Dictionary and not (recoleccion_variant as Dictionary).is_empty()
	var nombre := str(objeto.get("nombre", "")).to_lower()
	var tipo := str(objeto.get("tipo", "")).to_lower()
	return maximo > 0 and (tipo.contains("herramienta") or tipo.contains("arma") or tiene_recoleccion or nombre.contains("pico") or nombre.contains("pala") or nombre.contains("espada"))


func _reparar_con_material(indice: int, material_id: String) -> void:
	if not is_instance_valid(_inventario) or material_id.is_empty() or not _puede_reparar(indice):
		_actualizar.call()
		_mostrar_estado.call("La herramienta ya no necesita reparación o no es válida.")
		return
	var slot_material := int(_buscar_slot_item.call(material_id))
	if slot_material < 0:
		_actualizar.call()
		_mostrar_estado.call("No tienes el material necesario.")
		return
	var material_antes := _inventario.obtener_item(slot_material).duplicate(true)
	if not _inventario.quitar_cantidad_desde_ui(slot_material, 1):
		_mostrar_estado.call("No se pudo entregar el material.")
		return
	if not _reparar_herramienta(indice):
		var devolver := material_antes.duplicate(true)
		devolver["cantidad"] = 1
		if not _inventario.agregar_objeto_desde_ui(devolver):
			push_error("Forja: no se pudo devolver el material tras una reparación fallida.")
		_actualizar.call()
		_mostrar_estado.call("No se pudo reparar; se intentó devolver el material.")
		return
	_guardar_reparacion()
	_actualizar.call()
		_mostrar_estado.call("Herramienta reparada por completo en el yunque.")


func _reparar_con_bruna(indice: int) -> void:
	if not _puede_reparar(indice):
		_mostrar_estado.call("La herramienta ya no necesita reparación o no es válida.")
		_actualizar.call()
		return
	if not GameState.modificar_dinero(-PRECIO_REPARACION_BRUNA):
		_mostrar_estado.call("No tienes suficientes monedas.")
		return
	if not _reparar_herramienta(indice):
		GameState.modificar_dinero(PRECIO_REPARACION_BRUNA)
		_actualizar.call()
		_mostrar_estado.call("No se pudo reparar; se revirtió el cobro.")
		return
	_guardar_reparacion()
	_actualizar.call()
		_mostrar_estado.call("Bruna reparó tu herramienta por completo.")


func _puede_reparar(indice: int) -> bool:
	if not is_instance_valid(_inventario) or indice < 0 or indice >= _inventario.runtime.state.items.size():
		return false
	var objeto: Dictionary = _inventario.runtime.state.items[indice]
	if not _es_herramienta_reparable(objeto):
		return false
	var propiedades: Dictionary = objeto.get("propiedades_game", {})
	var maximo := int(propiedades.get("durabilidad", 0))
	return int(objeto.get("durabilidad_actual", maximo)) < maximo


func _reparar_herramienta(indice: int) -> bool:
	if not _puede_reparar(indice):
		return false
	var objeto: Dictionary = _inventario.runtime.state.items[indice].duplicate(true)
	var propiedades: Dictionary = objeto.get("propiedades_game", {})
	objeto["durabilidad_actual"] = int(propiedades.get("durabilidad", 0))
	_inventario.runtime.state.items[indice] = objeto
	_inventario.inventario_cambio.emit()
	return true


func _guardar_reparacion() -> void:
	# El inventario forma parte del estado local de la partida; el guardado rápido
	# evita depender únicamente del siguiente ciclo de autoguardado.
	GameState.call_deferred("_ejecutar_guardado_rapido")
