extends RefCounted
class_name MenuLayout

# Base reutilizable para las interfaces del juego.
# Mantiene los paneles dentro del viewport y estandariza selectores con sprites.

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const TWO_PANEL_CATALOG_SCENE: PackedScene = preload("res://scenes/ui/components/two_panel_catalog.tscn")

const MARGEN_PANTALLA: float = 14.0
const MARGEN_MODAL_EXTERNO := 18
const MARGEN_MODAL_SEGURIDAD := 12
const MARGEN_MENU_PRINCIPAL := 16.0
const MARGEN_MODAL_COMPACTO_HORIZONTAL := 16
const MARGEN_MODAL_ESTANDAR_HORIZONTAL := 28
const MARGEN_MODAL_COMPACTO_VERTICAL := 18
const MARGEN_MODAL_ESTANDAR_VERTICAL := 26
const ANCHO_MODAL_MENU := 380.0
const ALTO_MODAL_PAUSA := 380.0
const ALTO_MODAL_MUERTE := 260.0
const ANCHO_MODAL_TIENDA := 620.0
const ALTO_MODAL_TIENDA := 420.0
const ANCHO_MODAL_TIENDA_MINIMO := 280.0
const ALTO_MODAL_TIENDA_MINIMO := 260.0
const ANCHO_LISTA_SERVICIO := 220.0
const ALTO_SELECTOR_SERVICIO := 260.0
const ANCHO_DETALLE_SERVICIO := 220.0
const MARGEN_VISTA_PREVIA := 6
const MARGEN_VENTANA_COMPACTA := 6
const TAMANO_ICONO_SELECTOR: Vector2 = Vector2(48.0, 48.0)
const MARGEN_PANEL_INTERNO := 8
const MARGEN_INTERIOR_COMPACTO := 4
const MARGEN_INTERIOR_GRUPO := 5
const MARGEN_INTERIOR_DETALLE_HORIZONTAL := 7
const MARGEN_INTERIOR_DETALLE_VERTICAL := 6
const SEPARACION_COMPONENTES := 8
const SEPARACION_SECCIONES := 10
const SEPARACION_COLUMNAS := 12
const SEPARACION_TARJETAS := 6
const SEPARACION_COMPACTA := 4
const SEPARACION_INTERIOR_GRUPO := 3
const SEPARACION_LISTA_COMPACTA := 5
const CLOSE_BUTTON_TEXTURE: Texture2D = preload("res://assets/art/UI/Menus/Default/X Button.png")
const TAMANO_TARJETA_CATALOGO := Vector2(68.0, 76.0)
const TAMANO_SPRITE_DETALLE_MATERIALES := Vector2(96.0, 96.0)
const TAMANO_CUADRADO_MATERIAL := Vector2(46.0, 46.0)
const SEPARACION_CUADRADOS_MATERIAL := 4
const COLUMNAS_CATALOGO_SERVICIO := 3
const ALTO_ICONO_CATALOGO := 44.0


static func vigilar_panel_centrado(panel: Control, margen: float = MARGEN_PANTALLA) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	if not panel.has_meta("menu_base_scale"):
		panel.set_meta("menu_base_scale", panel.scale)

	var viewport := panel.get_viewport()
	var callback_anterior: Callable = panel.get_meta("menu_layout_callback", Callable())
	var viewport_anterior: Viewport = null
	var referencia_viewport: Variant = null
	if panel.has_meta("menu_layout_viewport"):
		referencia_viewport = panel.get_meta("menu_layout_viewport")
	if referencia_viewport is WeakRef:
		viewport_anterior = referencia_viewport.get_ref() as Viewport

	var margen_anterior := float(panel.get_meta("menu_layout_margin", -1.0))
	var requiere_actualizar := (
		not callback_anterior.is_valid()
		or not is_equal_approx(margen_anterior, margen)
		or viewport_anterior != viewport
	)
	var callback: Callable = callback_anterior

	if requiere_actualizar:
		if callback_anterior.is_valid():
			if is_instance_valid(viewport_anterior) and viewport_anterior.size_changed.is_connected(callback_anterior):
				viewport_anterior.size_changed.disconnect(callback_anterior)
			if panel.resized.is_connected(callback_anterior):
				panel.resized.disconnect(callback_anterior)

			var limpieza_anterior: Callable = panel.get_meta("menu_layout_cleanup_callback", Callable())
			if limpieza_anterior.is_valid() and panel.tree_exiting.is_connected(limpieza_anterior):
				panel.tree_exiting.disconnect(limpieza_anterior)

		callback = Callable(MenuLayout, "_al_redimensionar_viewport").bind(weakref(panel), margen)
		panel.set_meta("menu_layout_callback", callback)
		panel.set_meta("menu_layout_viewport", weakref(viewport))
		panel.set_meta("menu_layout_margin", margen)

		var limpieza := Callable(MenuLayout, "_al_salir_panel_centrado").bind(
			weakref(panel), weakref(viewport), callback
		)
		panel.set_meta("menu_layout_cleanup_callback", limpieza)
		panel.tree_exiting.connect(limpieza, CONNECT_ONE_SHOT)

		if not panel.has_meta("menu_layout_reentry_callback"):
			var reentrada := Callable(MenuLayout, "_al_entrar_panel_centrado").bind(weakref(panel))
			panel.set_meta("menu_layout_reentry_callback", reentrada)
			panel.tree_entered.connect(reentrada)

	if not viewport.size_changed.is_connected(callback):
		viewport.size_changed.connect(callback)
	if not panel.resized.is_connected(callback):
		panel.resized.connect(callback)
	_ajustar_panel_centrado(weakref(panel), margen)


static func _al_salir_panel_centrado(
	referencia_panel: WeakRef,
	referencia_viewport: WeakRef,
	callback: Callable
) -> void:
	var viewport := referencia_viewport.get_ref() as Viewport
	if is_instance_valid(viewport) and viewport.size_changed.is_connected(callback):
		viewport.size_changed.disconnect(callback)

	var panel := referencia_panel.get_ref() as Control
	if not is_instance_valid(panel):
		return
	if panel.resized.is_connected(callback):
		panel.resized.disconnect(callback)
	if panel.get_meta("menu_layout_callback", Callable()) == callback:
		panel.remove_meta("menu_layout_callback")
		panel.remove_meta("menu_layout_viewport")
		panel.remove_meta("menu_layout_cleanup_callback")


static func _al_entrar_panel_centrado(referencia_panel: WeakRef) -> void:
	var panel := referencia_panel.get_ref() as Control
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	var margen := float(panel.get_meta("menu_layout_margin", MARGEN_PANTALLA))
	vigilar_panel_centrado(panel, margen)

static func _al_redimensionar_viewport(referencia: WeakRef, margen: float) -> void:
	_ajustar_panel_centrado(referencia, margen)


static func _ajustar_panel_centrado(referencia: WeakRef, margen: float) -> void:
	var panel := referencia.get_ref() as Control
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	var viewport_size := panel.get_viewport_rect().size
	var panel_size := panel.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or panel_size.x <= 0.0 or panel_size.y <= 0.0:
		return
	var escala_base: Vector2 = panel.get_meta("menu_base_scale", Vector2.ONE)
	var ancho_disponible := maxf(1.0, viewport_size.x - margen * 2.0)
	var alto_disponible := maxf(1.0, viewport_size.y - margen * 2.0)
	var escala_ancho := ancho_disponible / maxf(1.0, panel_size.x * escala_base.x)
	var escala_alto := alto_disponible / maxf(1.0, panel_size.y * escala_base.y)
	var escala_ajuste := minf(1.0, minf(escala_ancho, escala_alto))
	panel.pivot_offset = panel_size * 0.5
	panel.scale = escala_base * escala_ajuste


static func crear_selector_dos_paneles(
	padre: Control,
	ancho_lista: float = 164.0,
	alto_minimo: float = 220.0,
	separacion: int = SEPARACION_COMPONENTES,
	columnas: int = 3,
	ancho_detalle: float = 0.0,
	prefijo: String = "Catalog"
) -> Dictionary:
	if not is_instance_valid(padre):
		return {}

	var nombre_prefijo := prefijo.strip_edges()
	if nombre_prefijo.is_empty():
		nombre_prefijo = "Catalog"

	# La escena define la geometría editable; este método solo aplica los
	# valores variables y devuelve referencias para que cada servicio
	# conecte su catálogo y su detalle sin reconstruir la estructura.
	var distribucion := TWO_PANEL_CATALOG_SCENE.instantiate() as HBoxContainer
	if not is_instance_valid(distribucion):
		push_error("MenuLayout: no se pudo instanciar el selector de dos paneles.")
		return {}
	distribucion.name = nombre_prefijo + "SelectorLayout"
	distribucion.custom_minimum_size = Vector2(0.0, alto_minimo)
	distribucion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	distribucion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	distribucion.add_theme_constant_override("separation", separacion)
	padre.add_child(distribucion)

	var panel_lista := distribucion.get_node("CatalogListPanel") as PanelContainer
	var margen_lista := panel_lista.get_node("CatalogListMargin") as MarginContainer
	var scroll_lista := margen_lista.get_node("CatalogListScroll") as ScrollContainer
	var contenido_lista := scroll_lista.get_node("CatalogGrid") as GridContainer
	var panel_detalle := distribucion.get_node("CatalogDetailPanel") as PanelContainer
	var margen_detalle := panel_detalle.get_node("CatalogDetailMargin") as MarginContainer
	var scroll_detalle := margen_detalle.get_node("CatalogDetailScroll") as ScrollContainer
	var contenido_detalle := scroll_detalle.get_node("CatalogDetailContent") as VBoxContainer

	panel_lista.name = nombre_prefijo + "ListPanel"
	panel_lista.custom_minimum_size = Vector2(ancho_lista, alto_minimo)
	panel_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margen_lista.name = "MarginContainer"
	scroll_lista.name = nombre_prefijo + "ListScroll"
	contenido_lista.name = nombre_prefijo + "Grid"
	contenido_lista.columns = maxi(1, columnas)
	contenido_lista.add_theme_constant_override("h_separation", SEPARACION_TARJETAS)
	contenido_lista.add_theme_constant_override("v_separation", SEPARACION_TARJETAS)
	contenido_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL

	panel_detalle.name = nombre_prefijo + "DetailPanel"
	panel_detalle.custom_minimum_size = Vector2(ancho_detalle, alto_minimo)
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margen_detalle.name = "MarginContainer"
	scroll_detalle.name = nombre_prefijo + "DetailScroll"
	contenido_detalle.name = nombre_prefijo + "DetailContent"
	contenido_detalle.add_theme_constant_override("separation", SEPARACION_COMPONENTES)
	contenido_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL

	aplicar_superficie(panel_lista, "button")
	aplicar_superficie(panel_detalle, "button")
	return {
		"container": distribucion,
		"list_panel": panel_lista,
		"list_margin": margen_lista,
		"list_scroll": scroll_lista,
		"list_content": contenido_lista,
		"detail_panel": panel_detalle,
		"detail_margin": margen_detalle,
		"detail_scroll": scroll_detalle,
		"detail_content": contenido_detalle
	}

static func aplicar_superficie(panel: Control, rol: String = "floating") -> void:
	if not is_instance_valid(panel) or not (panel is Panel or panel is PanelContainer):
		return
	var rol_normalizado := rol.strip_edges().to_lower()
	if rol_normalizado not in ["fixed", "floating", "button", "transparent"]:
		rol_normalizado = "floating"
	panel.set_meta("ui_background_role", rol_normalizado)
	# Un rol puede cambiar sobre un panel ya tematizado (p. ej. el detalle del Herbolario).
	PIXEL_UI_THEME.apply(panel, false, true)


static func configurar_boton_accion_precio(
	boton: Button,
	accion: String,
	precio_texto: String = ""
) -> Button:
	if not is_instance_valid(boton):
		return null
	for hijo in boton.get_children():
		boton.remove_child(hijo)
		hijo.queue_free()

	boton.text = ""
	boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if precio_texto.strip_edges().is_empty():
		boton.text = accion
		return boton

	var fila := HBoxContainer.new()
	fila.name = "ActionPriceLayout"
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.offset_left = 10.0
	fila.offset_right = -10.0
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_theme_constant_override("separation", SEPARACION_COMPONENTES)
	boton.add_child(fila)

	var texto_accion := Label.new()
	texto_accion.name = "ActionLabel"
	texto_accion.text = accion
	texto_accion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto_accion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_accion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(texto_accion)

	var texto_precio := Label.new()
	texto_precio.name = "PriceLabel"
	texto_precio.text = precio_texto
	texto_precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	texto_precio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_precio.size_flags_horizontal = Control.SIZE_SHRINK_END
	texto_precio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(texto_precio)
	return boton


static func crear_mensaje_button(padre: Control, nombre: String, tamano_fuente: int = 11) -> Label:
	var fila := HBoxContainer.new()
	fila.name = nombre + "Row"
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.alignment = BoxContainer.ALIGNMENT_BEGIN
	padre.add_child(fila)

	var superficie := PanelContainer.new()
	superficie.name = nombre + "Surface"
	superficie.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	superficie.visible = false
	aplicar_superficie(superficie, "button")
	fila.add_child(superficie)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 10)
	margen.add_theme_constant_override("margin_top", 5)
	margen.add_theme_constant_override("margin_right", 10)
	margen.add_theme_constant_override("margin_bottom", 5)
	superficie.add_child(margen)

	var etiqueta := Label.new()
	etiqueta.name = nombre + "Label"
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", tamano_fuente)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_child(etiqueta)
	etiqueta.set_meta("ui_message_surface", superficie)
	return etiqueta


static func actualizar_mensaje_button(etiqueta: Label, texto: String) -> void:
	if not is_instance_valid(etiqueta):
		return
	etiqueta.text = texto
	var superficie_variant: Variant = etiqueta.get_meta("ui_message_surface", null)
	if superficie_variant is Control:
		(superficie_variant as Control).visible = not texto.strip_edges().is_empty()


static func configurar_boton_cerrar(
	boton: Button,
	accion: Callable,
	tamano: Vector2 = Vector2(44.0, 44.0)
) -> Button:
	if not is_instance_valid(boton):
		return null
	boton.text = ""
	boton.icon = CLOSE_BUTTON_TEXTURE
	boton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	boton.expand_icon = true
	boton.tooltip_text = ""
	boton.focus_mode = Control.FOCUS_NONE
	boton.custom_minimum_size = Vector2(maxf(44.0, tamano.x), maxf(44.0, tamano.y))
	boton.size_flags_horizontal = Control.SIZE_SHRINK_END
	boton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if accion.is_valid() and not boton.pressed.is_connected(accion):
		boton.pressed.connect(accion)
	PIXEL_UI_THEME.apply(boton, false)
	return boton


static func crear_boton_cerrar(
	padre: Control,
	accion: Callable,
	nombre: String = "CloseButton",
	tamano: Vector2 = Vector2(44.0, 44.0)
) -> Button:
	if not is_instance_valid(padre):
		return null
	var boton := Button.new()
	boton.name = nombre
	configurar_boton_cerrar(boton, accion, tamano)
	padre.add_child(boton)
	return boton


static func crear_superficie_contenido(
	padre: Control,
	nombre: String,
	margen: int = MARGEN_PANEL_INTERNO,
	separacion: int = SEPARACION_COMPONENTES,
	rol: String = "button",
	tamano_minimo: Vector2 = Vector2.ZERO
) -> VBoxContainer:
	if not is_instance_valid(padre):
		return VBoxContainer.new()
	var panel := PanelContainer.new()
	panel.name = nombre
	panel.custom_minimum_size = tamano_minimo
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aplicar_superficie(panel, rol)
	padre.add_child(panel)

	var contenedor_margen := _crear_margen_catalogo(panel, margen)
	var contenido := VBoxContainer.new()
	contenido.name = nombre + "Content"
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", separacion)
	contenedor_margen.add_child(contenido)
	return contenido


static func crear_boton_catalogo(
	textura: Texture2D,
	nombre: String,
	cantidad: int = 0,
	seleccionado: bool = false,
	grupo: ButtonGroup = null,
	tamano: Vector2 = TAMANO_TARJETA_CATALOGO,
	permite_multiseleccion: bool = false,
	mostrar_nombre: bool = true,
	detalle: String = "",
	color_detalle: Color = Color("#BBA98A"),
	deshabilitado: bool = false
) -> Button:
	var boton := Button.new()
	boton.custom_minimum_size = tamano
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.toggle_mode = grupo != null or permite_multiseleccion
	boton.button_group = grupo
	boton.button_pressed = seleccionado
	boton.disabled = deshabilitado
	boton.text = ""
	boton.set_meta("menu_catalog_tile", true)

	var contenido := VBoxContainer.new()
	contenido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido.offset_left = 3.0
	contenido.offset_top = 3.0
	contenido.offset_right = -3.0
	contenido.offset_bottom = -3.0
	contenido.alignment = BoxContainer.ALIGNMENT_CENTER
	contenido.add_theme_constant_override("separation", 2)
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(contenido)

	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(0.0, ALTO_ICONO_CATALOGO)
	icono.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.texture = textura
	contenido.add_child(icono)

	if mostrar_nombre:
		var etiqueta := Label.new()
		var sufijo_cantidad := " ×%d" % cantidad if cantidad > 0 else ""
		etiqueta.text = nombre.strip_edges() + sufijo_cantidad
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
		etiqueta.clip_text = true
		etiqueta.add_theme_font_size_override("font_size", 11)
		etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenido.add_child(etiqueta)

	if not detalle.strip_edges().is_empty():
		var etiqueta_detalle := Label.new()
		etiqueta_detalle.name = "CatalogTileDetail"
		etiqueta_detalle.text = detalle
		etiqueta_detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_detalle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		etiqueta_detalle.autowrap_mode = TextServer.AUTOWRAP_OFF
		etiqueta_detalle.clip_text = true
		etiqueta_detalle.add_theme_font_size_override("font_size", 10)
		etiqueta_detalle.add_theme_color_override("font_color", color_detalle)
		etiqueta_detalle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenido.add_child(etiqueta_detalle)

	PIXEL_UI_THEME.apply(boton, false)
	return boton


## Mantiene cuatro espacios para los materiales del panel de detalle.
static func rellenar_huecos_materiales(
	rejilla: GridContainer,
	cantidad_minima: int = 4,
	nombre_base: String = "CatalogSlotPlaceholder",
	tamano: Vector2 = TAMANO_TARJETA_CATALOGO
) -> void:
	if not is_instance_valid(rejilla):
		return
	var objetivo := maxi(0, cantidad_minima)
	while rejilla.get_child_count() < objetivo:
		var indice := rejilla.get_child_count()
		var hueco: Button = crear_boton_catalogo(
			null, "", 0, false, null, tamano, false, false, "", Color("#BBA98A"), true
		)
		hueco.name = nombre_base + "_" + str(indice)
		hueco.focus_mode = Control.FOCUS_NONE
		hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Los espacios vacíos no necesitan una imagen interna: así conservan
		# exactamente el tamaño de la celda y no heredan el alto del icono de catálogo.
		for icono_variant in hueco.find_children("*", "TextureRect", true, false):
			var icono := icono_variant as TextureRect
			icono.custom_minimum_size = Vector2.ZERO
			icono.visible = false
		rejilla.add_child(hueco)


static func crear_superficie_vista_previa(
	padre: Control,
	tamano: Vector2 = Vector2(108.0, 108.0),
	nombre_marco: String = "CatalogPreviewSurface",
	nombre_imagen: String = "CatalogPreview",
	margen: int = 6
) -> TextureRect:
	var marco := PanelContainer.new()
	marco.name = nombre_marco
	marco.custom_minimum_size = tamano
	marco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	aplicar_superficie(marco, "button")
	padre.add_child(marco)

	var contenedor_margen := _crear_margen_catalogo(marco, margen)
	var imagen := TextureRect.new()
	imagen.name = nombre_imagen
	imagen.custom_minimum_size = tamano - Vector2(float(margen * 2), float(margen * 2))
	imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenedor_margen.add_child(imagen)
	return imagen


static func _crear_panel_catalogo(nombre: String, tamano_minimo: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = nombre
	panel.custom_minimum_size = tamano_minimo
	aplicar_superficie(panel, "button")
	return panel


static func crear_margen_interior(
	padre: Control,
	cantidad: int = MARGEN_PANEL_INTERNO,
	nombre: String = "",
	margen_superior: int = -1,
	margen_derecho: int = -1,
	margen_inferior: int = -1
) -> MarginContainer:
	var margen := MarginContainer.new()
	if not nombre.strip_edges().is_empty():
		margen.name = nombre
	var superior := cantidad if margen_superior < 0 else margen_superior
	var derecho := cantidad if margen_derecho < 0 else margen_derecho
	var inferior := cantidad if margen_inferior < 0 else margen_inferior
	margen.add_theme_constant_override("margin_left", cantidad)
	margen.add_theme_constant_override("margin_top", superior)
	margen.add_theme_constant_override("margin_right", derecho)
	margen.add_theme_constant_override("margin_bottom", inferior)
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	padre.add_child(margen)
	return margen


static func _crear_margen_catalogo(padre: Control, cantidad: int = MARGEN_PANEL_INTERNO) -> MarginContainer:
	return crear_margen_interior(padre, cantidad)


static func crear_boton_sprite(
	textura: Texture2D,
	seleccionado: bool = false,
	tamano: Vector2 = TAMANO_ICONO_SELECTOR
) -> Button:
	var boton := Button.new()
	boton.text = ""
	boton.custom_minimum_size = tamano
	boton.icon = textura
	boton.expand_icon = true
	boton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boton.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	boton.toggle_mode = true
	boton.button_pressed = seleccionado
	boton.disabled = textura == null
	boton.focus_mode = Control.FOCUS_ALL
	return boton


static func agregar_cantidad(boton: Button, cantidad: int) -> void:
	var etiqueta := Label.new()
	etiqueta.text = str(cantidad)
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.add_theme_font_size_override("font_size", 10)
	etiqueta.add_theme_color_override("font_color", Color("#FFF3D6"))
	etiqueta.add_theme_color_override("font_outline_color", Color("#302014"))
	etiqueta.add_theme_constant_override("outline_size", 1)
	etiqueta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	etiqueta.offset_left = 3.0
	etiqueta.offset_top = 2.0
	etiqueta.offset_right = -5.0
	etiqueta.offset_bottom = -3.0
	boton.add_child(etiqueta)


static func aplicar_scroll(scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll):
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
