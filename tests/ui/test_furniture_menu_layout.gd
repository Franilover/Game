extends Node

const FURNITURE_MENU_LAYOUT = preload("res://scripts/ui/furniture_menu_layout.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var raiz := Control.new()
	raiz.size = Vector2(800.0, 600.0)
	add_child(raiz)

	var layout: Dictionary = FURNITURE_MENU_LAYOUT.crear_selector_dos_paneles(raiz, 232.0, 270.0, 3)
	if FURNITURE_MENU_LAYOUT.MARGEN_PANEL != MENU_LAYOUT.MARGEN_PANEL_INTERNO:
		errores.append("La plantilla de muebles debe delegar el margen interior a MenuLayout.")
	if FURNITURE_MENU_LAYOUT.SEPARACION_PANEL != MENU_LAYOUT.SEPARACION_COMPONENTES:
		errores.append("La plantilla de muebles debe delegar la separación al sistema común.")
	if FURNITURE_MENU_LAYOUT.SEPARACION_TARJETAS != MENU_LAYOUT.SEPARACION_TARJETAS:
		errores.append("Las tarjetas de muebles deben usar la separación compartida.")
	var lista := layout.get("list_panel") as PanelContainer
	var detalle := layout.get("detail_panel") as PanelContainer
	var rejilla := layout.get("list_content") as GridContainer
	var contenido_detalle := layout.get("detail_content") as VBoxContainer
	if not is_instance_valid(lista) or not is_instance_valid(detalle) or not is_instance_valid(rejilla) or not is_instance_valid(contenido_detalle):
		errores.append("La plantilla debe crear sus dos paneles y sus contenidos.")
	else:
		if str(lista.get_meta("ui_background_role", "")) != "button" or str(detalle.get_meta("ui_background_role", "")) != "button":
			errores.append("Las secciones internas deben usar superficies button.")
		if not is_equal_approx(lista.custom_minimum_size.x, 232.0) or not is_equal_approx(lista.custom_minimum_size.y, 270.0):
			errores.append("El panel de selección debe conservar las dimensiones comunes.")
		if not is_equal_approx(detalle.custom_minimum_size.y, 270.0):
			errores.append("El panel de detalle debe compartir la altura mínima.")
		if rejilla.columns != 3:
			errores.append("El catálogo debe usar una cuadrícula de tres columnas.")
		if int(contenido_detalle.get_theme_constant("separation")) != MENU_LAYOUT.SEPARACION_COMPONENTES:
			errores.append("El detalle debe conservar la separación común entre elementos.")
		var margen_lista := lista.get_child(0) as MarginContainer
		var margen_panel_detalle := detalle.get_child(0) as MarginContainer
		if not is_instance_valid(margen_lista) or not is_instance_valid(margen_panel_detalle):
			errores.append("Cada panel debe tener su propio margen interior.")
		else:
			for margen in [margen_lista, margen_panel_detalle]:
				for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
					if not margen.has_theme_constant_override(lado):
						errores.append("Falta el margen interior: " + lado)
					elif int(margen.get_theme_constant(lado)) != MENU_LAYOUT.MARGEN_PANEL_INTERNO:
						errores.append("Los márgenes deben ser uniformes de ocho puntos.")

	var grupo := ButtonGroup.new()
	var imagen := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	var textura := ImageTexture.create_from_image(imagen)
	var boton: Button = FURNITURE_MENU_LAYOUT.crear_boton_mueble(
		textura,
		"Mesa",
		2,
		true,
		grupo
	)
	raiz.add_child(boton)
	if boton.custom_minimum_size != Vector2(68.0, 76.0):
		errores.append("Las tarjetas de muebles deben conservar un tamaño común.")
	if not boton.toggle_mode or not boton.button_pressed or boton.button_group != grupo:
		errores.append("La tarjeta debe conservar el estado de selección compartida.")
	var contenido_boton := boton.get_child(0) as VBoxContainer
	if not is_instance_valid(contenido_boton) or contenido_boton.get_child_count() != 2:
		errores.append("La tarjeta debe contener icono y etiqueta minimalista.")
	else:
		var icono := contenido_boton.get_child(0) as TextureRect
		var etiqueta := contenido_boton.get_child(1) as Label
		if not is_instance_valid(icono) or icono.texture != textura:
			errores.append("La tarjeta debe mostrar la textura del mueble.")
		if not is_instance_valid(etiqueta) or etiqueta.text != "Mesa ×2":
			errores.append("La etiqueta debe mostrar el nombre y la cantidad sin texto redundante.")

	var detalle_imagen: TextureRect = FURNITURE_MENU_LAYOUT.crear_superficie_detalle(raiz, Vector2(112.0, 112.0))
	var margen_previa := detalle_imagen.get_parent() as MarginContainer
	var superficie_detalle := margen_previa.get_parent() as PanelContainer if is_instance_valid(margen_previa) else null
	if not is_instance_valid(superficie_detalle) or str(superficie_detalle.get_meta("ui_background_role", "")) != "button":
		errores.append("La vista previa debe usar una superficie button.")
	if is_instance_valid(superficie_detalle):
		var margen_previo := superficie_detalle.get_child(0) as MarginContainer
		if not is_instance_valid(margen_previo) or int(margen_previo.get_theme_constant("margin_left")) != MENU_LAYOUT.MARGEN_VISTA_PREVIA:
			errores.append("La vista previa debe conservar su margen interior.")

	if not errores.is_empty():
		for error in errores:
			push_error("FurnitureMenuLayoutContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("FurnitureMenuLayoutContract: PASS")
	get_tree().quit(0)
