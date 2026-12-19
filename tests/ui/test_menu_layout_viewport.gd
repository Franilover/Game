extends Node

const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _failed := false
var _accion_cierre_prueba := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 640)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -310.0
	panel.offset_top = -170.0
	panel.offset_right = 310.0
	panel.offset_bottom = 170.0
	panel.scale = Vector2(1.5, 1.5)
	viewport.add_child(panel)
	await get_tree().process_frame

	# PixelUITheme detecta el panel centrado y registra el margen general.
	PIXEL_UI_THEME.apply(panel)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "360x640")
	_expect(
		panel.has_meta("menu_layout_callback") and is_equal_approx(float(panel.get_meta("menu_layout_margin", -1.0)), 14.0),
		"PixelUITheme debe registrar inicialmente el margen general de MenuLayout."
	)

	# Una configuración explícita debe reemplazar el margen que registró el tema.
	MENU_LAYOUT.vigilar_panel_centrado(panel, 40.0)
	await get_tree().process_frame
	_expect(
		is_equal_approx(float(panel.get_meta("menu_layout_margin", -1.0)), 40.0),
		"MenuLayout debe conservar el margen explícito solicitado por el menú."
	)
	_expect(
		panel.size.x * panel.scale.x <= float(viewport.size.x) - 80.0 + 0.5,
		"El margen explícito de 40 px debe reemplazar el margen predeterminado."
	)
	MENU_LAYOUT.vigilar_panel_centrado(panel, 14.0)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "360x640 margen restaurado")

	viewport.size = Vector2i(960, 540)
	await get_tree().process_frame
	_verificar_ajuste(panel, viewport, "960x540")

	viewport.size = Vector2i(1366, 768)
	await get_tree().process_frame
	if not panel.scale.is_equal_approx(Vector2(1.5, 1.5)):
		_fallar("El panel no recuperó su escala de diseño en 1366x768.")

	var panel_transitorio := PanelContainer.new()
	panel_transitorio.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel_transitorio.offset_left = -120.0
	panel_transitorio.offset_top = -80.0
	panel_transitorio.offset_right = 120.0
	panel_transitorio.offset_bottom = 80.0
	viewport.add_child(panel_transitorio)
	await get_tree().process_frame
	MENU_LAYOUT.vigilar_panel_centrado(panel_transitorio, 20.0)
	var callback_transitorio: Callable = panel_transitorio.get_meta("menu_layout_callback")
	_expect(viewport.size_changed.is_connected(callback_transitorio), "El panel debe registrar el cambio de tamaño del viewport.")

	viewport.remove_child(panel_transitorio)
	await get_tree().process_frame
	_expect(not viewport.size_changed.is_connected(callback_transitorio), "Al salir del árbol, el panel debe desconectar su callback del viewport.")

	viewport.add_child(panel_transitorio)
	await get_tree().process_frame
	var callback_reentrada: Callable = panel_transitorio.get_meta("menu_layout_callback")
	_expect(viewport.size_changed.is_connected(callback_reentrada), "Un panel reinsertado debe volver a registrar su ajuste automáticamente.")

	panel_transitorio.queue_free()
	await get_tree().process_frame
	_expect(not viewport.size_changed.is_connected(callback_reentrada), "Al liberar el panel, no debe quedar un callback colgado en el viewport.")

	var raiz_layout := Control.new()
	add_child(raiz_layout)
	var selector: Dictionary = MENU_LAYOUT.crear_selector_dos_paneles(raiz_layout, 164.0, 220.0, 8)
	var panel_lista := selector.get("list_panel") as PanelContainer
	var panel_detalle := selector.get("detail_panel") as PanelContainer
	var contenido_lista := selector.get("list_content") as GridContainer
	var margen_lista := selector.get("list_margin") as MarginContainer
	var margen_detalle := selector.get("detail_margin") as MarginContainer
	_expect(is_instance_valid(panel_lista) and is_instance_valid(panel_detalle), "El selector genérico debe crear paneles de lista y detalle.")
	_expect(
		str(panel_lista.get_meta("ui_background_role", "")) == "button"
		and str(panel_detalle.get_meta("ui_background_role", "")) == "button",
		"Los dos paneles del selector deben usar la superficie button."
	)
	_expect(is_instance_valid(margen_lista) and is_instance_valid(margen_detalle), "Cada panel del selector debe tener un margen interior propio.")
	if is_instance_valid(margen_lista) and is_instance_valid(margen_detalle):
		for margen_selector in [margen_lista, margen_detalle]:
			for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
				_expect(
					margen_selector.has_theme_constant_override(lado)
					and int(margen_selector.get_theme_constant(lado)) == MENU_LAYOUT.MARGEN_PANEL_INTERNO,
					"Los márgenes del selector deben compartir ocho puntos."
				)
	_expect(is_instance_valid(contenido_lista) and contenido_lista.columns == 3, "El selector debe iniciar con tres columnas y ser configurable.")

	var imagen_tarjeta := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	imagen_tarjeta.fill(Color.WHITE)
	var textura_tarjeta := ImageTexture.create_from_image(imagen_tarjeta)
	var grupo_tarjetas := ButtonGroup.new()
	var tarjeta: Button = MENU_LAYOUT.crear_boton_catalogo(
		textura_tarjeta,
		"Madera",
		4,
		true,
		grupo_tarjetas
	)
	raiz_layout.add_child(tarjeta)
	var contenido_tarjeta := tarjeta.get_child(0) as VBoxContainer
	_expect(tarjeta.toggle_mode and tarjeta.button_pressed and tarjeta.button_group == grupo_tarjetas, "La tarjeta genérica debe conservar selección exclusiva.")
	_expect(is_instance_valid(contenido_tarjeta) and contenido_tarjeta.get_child_count() == 2, "La tarjeta genérica debe mostrar icono y nombre.")
	if is_instance_valid(contenido_tarjeta) and contenido_tarjeta.get_child_count() == 2:
		var etiqueta_tarjeta := contenido_tarjeta.get_child(1) as Label
		_expect(etiqueta_tarjeta.text == "Madera ×4", "La tarjeta debe mostrar nombre y cantidad sin etiquetas redundantes.")

	var margen_personalizado: MarginContainer = MENU_LAYOUT.crear_margen_interior(
		raiz_layout,
		10,
		"CustomSideMargin",
		8,
		10,
		8
	)
	var lados_esperados := {"margin_left": 10, "margin_top": 8, "margin_right": 10, "margin_bottom": 8}
	for lado in lados_esperados:
		_expect(
			margen_personalizado.has_theme_constant_override(lado)
			and int(margen_personalizado.get_theme_constant(lado)) == int(lados_esperados[lado]),
			"El margen configurable debe conservar cada lado sin redondear ni uniformar."
		)

	var contenido_seccion: VBoxContainer = MENU_LAYOUT.crear_superficie_contenido(raiz_layout, "LayoutContractSection")
	var panel_seccion := contenido_seccion.get_parent().get_parent() as PanelContainer
	_expect(
		is_instance_valid(panel_seccion) and str(panel_seccion.get_meta("ui_background_role", "")) == "button",
		"Las secciones reutilizables deben usar el fondo de botón."
	)

	_verificar_superficies_inventario()
	_verificar_superficies_laboratorio()
	_verificar_superficies_ium_lab()
	_verificar_superficies_hud()
	_verificar_superficies_servicios()
	_verificar_superficies_mapa()
	_verificar_superficies_relaciones()
	_verificar_superficies_estaciones()
	_verificar_superficies_almacen_y_expediciones()
	_verificar_superficies_configuracion()
	_verificar_superficies_selector_guardado()
	_verificar_superficies_modales()
	_verificar_superficies_inicio()
	var superficie_panel := Panel.new()
	raiz_layout.add_child(superficie_panel)
	MENU_LAYOUT.aplicar_superficie(superficie_panel, "floating")
	_expect(
		str(superficie_panel.get_meta("ui_background_role", "")) == "floating",
		"MenuLayout debe admitir superficies basadas en Panel además de PanelContainer."
	)
	_verificar_cierres_menus()

	var boton_cerrar: Button = MENU_LAYOUT.crear_boton_cerrar(
		raiz_layout,
		Callable(self, "_registrar_cierre_prueba"),
		"LayoutContractClose"
	)
	_expect(
		is_instance_valid(boton_cerrar)
		and boton_cerrar.text.is_empty()
		and boton_cerrar.icon != null
		and boton_cerrar.tooltip_text.is_empty()
		and boton_cerrar.custom_minimum_size == Vector2(44.0, 44.0),
		"El cierre compartido debe usar la X gráfica y dimensiones comunes."
	)
	if is_instance_valid(boton_cerrar):
		boton_cerrar.pressed.emit()
	_expect(_accion_cierre_prueba, "El cierre compartido debe conservar su acción conectada.")

	raiz_layout.free()
	viewport.free()
	if _failed:
		get_tree().quit(1)
		return
	print("MenuLayoutViewportContract: PASS")
	get_tree().quit(0)


func _verificar_superficies_inventario() -> void:
	# Comprueba los roles declarados sin instanciar ni retener recursos gráficos.
	var escena: String = FileAccess.get_file_as_string("res://scenes/ui/inventory/inventory.tscn")
	_expect(
		escena.contains('[node name="Window" type="PanelContainer" parent="." unique_id=1322938373]\nmetadata/ui_background_role = "floating"'),
		"La ventana del inventario debe conservar background_flotante."
	)
	_expect(
		escena.contains('[node name="DetailBlock" type="PanelContainer" parent="Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel"]\nmetadata/ui_background_role = "button"')
		and escena.contains('[node name="ItemIconFrame" type="PanelContainer" parent="Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/InfoPanel"]\nmetadata/ui_background_role = "button"')
		and escena.contains('[node name="SkinPanel" type="PanelContainer" parent="Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea" unique_id=3001000004]\nmetadata/ui_background_role = "button"'),
		"Los bloques interiores del inventario deben compartir button_normal."
	)
	var codigo_inventario := FileAccess.get_file_as_string("res://scripts/ui/inventory/inventory.gd")
	var codigo_layout := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	_expect(
		codigo_layout.contains("const MARGEN_INTERIOR_COMPACTO := 4")
		and codigo_layout.contains("const MARGEN_INTERIOR_GRUPO := 5")
		and codigo_layout.contains("const MARGEN_INTERIOR_DETALLE_HORIZONTAL := 7")
		and codigo_layout.contains("const MARGEN_INTERIOR_DETALLE_VERTICAL := 6")
		and codigo_layout.contains("const SEPARACION_COMPACTA := 4")
		and codigo_layout.contains("const SEPARACION_COLUMNAS := 12")
		and codigo_layout.contains("const SEPARACION_SECCIONES := 10")
		and codigo_layout.contains("const MARGEN_MODAL_EXTERNO := 18"),
		"MenuLayout debe concentrar los tokens de espaciado compacto sin cambiar sus medidas."
	)
	_expect(
		codigo_inventario.contains("MENU_LAYOUT.SEPARACION_COMPACTA")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_INTERIOR_GRUPO")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_HORIZONTAL")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_VERTICAL")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_PANEL_INTERNO")
		and codigo_inventario.contains("MENU_LAYOUT.MARGEN_VENTANA_COMPACTA")
		and not codigo_inventario.contains('contenedor.add_theme_constant_override(margen, 5)')
		and not codigo_inventario.contains('detail_block.add_theme_constant_override("margin_left", 7)'),
		"Inventario debe consumir los tokens compartidos en grupos, detalles y superficies compactas."
	)


func _verificar_cierres_menus() -> void:
	var escena_crafteo := FileAccess.get_file_as_string("res://scenes/ui/crafting/crafting_panel.tscn")
	_expect(
		escena_crafteo.contains('[node name="MenuTitle" type="Label" parent="Margin/Column/HeaderRow"]')
		and not escena_crafteo.contains('[node name="CloseButton" type="Button" parent="Margin/Column/HeaderRow"]'),
		"Crafteo debe conservar una cabecera compacta y usar la X compartida del Inventario."
	)
	var codigo_inventario := FileAccess.get_file_as_string("res://scripts/ui/inventory/inventory.gd")
	_expect(
		codigo_inventario.contains('_zona_cierre_inventario.visible = not en_admin')
		and codigo_inventario.contains('_boton_cerrar_inventario.visible = true')
		and codigo_inventario.contains('_volver_a_inventario_principal()'),
		"La X compartida debe permanecer visible en Crafteo y volver al Inventario principal."
	)
	var escena_pausa := FileAccess.get_file_as_string("res://scenes/ui/menus/pause_menu.tscn")
	_expect(
		escena_pausa.contains('[node name="CloseButton" type="Button" parent="Panel/Margin/Column/HeaderRow"]'),
		"Pausa debe usar una cabecera con cierre gráfico."
	)
	var escena_reinos := FileAccess.get_file_as_string("res://scenes/ui/menus/realm_menu.tscn")
	_expect(
		escena_reinos.contains('[node name="PanelReinos" type="PanelContainer" parent="Centro"]')
		and escena_reinos.contains('metadata/ui_background_role = "floating"')
		and escena_reinos.contains('[node name="CloseButton" type="Button" parent="Centro/PanelReinos/Margen/Contenido/Cabecera"]'),
		"El menú de Reinos debe usar superficie flotante y una X propia."
	)
	var codigo_reinos := FileAccess.get_file_as_string("res://scripts/ui/menus/realm_menu.gd")
	_expect(
		codigo_reinos.contains('MENU_LAYOUT.configurar_boton_cerrar(_boton_cerrar, Callable(self, "cerrar"))'),
		"La X del menú de Reinos debe ejecutar su cierre modal."
	)
	var escena_creacion := FileAccess.get_file_as_string("res://scenes/ui/character_creation/character_creation.tscn")
	_expect(
		escena_creacion.contains('[node name="CloseButton" type="Button" parent="Panel/Margin/Column/HeaderRow"]')
		and not escena_creacion.contains('[node name="Cancel" type="Button"'),
		"La creación de personaje debe usar una X sin duplicar Cancelar."
	)
	var codigo_creacion := FileAccess.get_file_as_string("res://scripts/ui/character_creation/character_creation.gd")
	_expect(
		codigo_creacion.contains('Callable(self, "_on_cancel")'),
		"La X de creación debe ejecutar el mismo flujo de cancelación."
	)
	var codigo_cocina := FileAccess.get_file_as_string("res://scripts/ui/cooking/kitchen_cooking_minigame.gd")
	_expect(
		codigo_cocina.contains('UI_HEADER_LAYOUT.crear_encabezado(')
		and codigo_cocina.contains('Callable(self, "cerrar")')
		and codigo_cocina.contains('_boton_cerrar = encabezado.get("close") as Button')
		and not codigo_cocina.contains('salir.text = "Cerrar"'),
		"Cocina debe compartir la cabecera con X y evitar un segundo botón Cerrar al terminar."
	)
	var codigo_forja := FileAccess.get_file_as_string("res://scripts/ui/crafting/anvil_forging_minigame.gd")
	_expect(
		codigo_forja.contains('UI_HEADER_LAYOUT.crear_encabezado(')
		and codigo_forja.contains('Callable(self, "_cancelar")')
		and not codigo_forja.contains('volver.text = "Volver"'),
		"El minijuego de forja debe usar la cabecera compartida y quitar el Volver duplicado."
	)
	var codigo_servidores := FileAccess.get_file_as_string("res://scripts/ui/multiplayer/community_server_manager.gd")
	_expect(
		codigo_servidores.contains('Callable(self, "_cerrar")') and codigo_servidores.contains('closed.emit()'),
		"El cierre de Servidores debe notificar al menú que lo abrió."
	)
	_expect(
		codigo_servidores.contains('close_button.name = "CloseButton"')
		and codigo_servidores.contains('MENU_LAYOUT.configurar_boton_cerrar'),
		"El administrador de servidores debe usar la cabecera con X común."
	)
	var codigo_editor_admin := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_player_editor.gd")
	_expect(
		codigo_editor_admin.contains('MENU_LAYOUT.aplicar_superficie(panel, "floating")')
		and codigo_editor_admin.contains('MENU_LAYOUT.crear_boton_cerrar(encabezado, Callable(self, "_cerrar")')
		and codigo_editor_admin.contains('"AdminPlayerStatsSurface"')
		and codigo_editor_admin.contains('"AdminPlayerPermissionsSurface"')
		and codigo_editor_admin.contains("MENU_LAYOUT.crear_margen_interior(")
		and not codigo_editor_admin.contains("superficie_atributos.add_child(margen_atributos)")
		and not codigo_editor_admin.contains("superficie_permisos.add_child(margen_permisos)")
		and not codigo_editor_admin.contains('cancelar.text = "Cancelar"'),
		"El editor administrativo debe compartir ventana flotante y X, sin un Cancelar duplicado."
	)
	var codigo_dialogos_admin := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_dialogue_inspector.gd")
	_expect(
		codigo_dialogos_admin.contains('MENU_LAYOUT.aplicar_superficie(panel, "button")')
		and codigo_dialogos_admin.contains('MENU_LAYOUT.crear_margen_interior(')
		and not codigo_dialogos_admin.contains("panel.add_child(margen)"),
		"Las tarjetas del inspector de diálogos deben usar superficies y márgenes compartidos."
	)
	var codigo_narrativa_admin := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_narrative_inspector.gd")
	_expect(
		codigo_narrativa_admin.contains('"Sin diálogos registrados."')
		and codigo_narrativa_admin.contains('"Sin escenas registradas."')
		and codigo_narrativa_admin.contains('"Sin eventos registrados."')
		and not codigo_narrativa_admin.contains('No hay diálogos de este personaje en WorldData.'),
		"Los estados vacíos del inspector narrativo deben ser directos y sin recuentos redundantes."
	)
	var codigo_edificios := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	_expect(
		codigo_edificios.contains("UI_HEADER_LAYOUT.crear_encabezado(")
		and not codigo_edificios.contains('"EncyclopediaCloseButton"')
		and not codigo_edificios.contains("func _construir_biblioteca()")
		and not codigo_edificios.contains("func _construir_escuela()")
		and not codigo_edificios.contains("func _construir_clinica()")
		and not codigo_edificios.contains('cerrar.text = "×"'),
		"Los servicios retirados no deben conservar sus UIs y los demás deben usar el cierre compartido."
	)
	var codigo_configuracion := FileAccess.get_file_as_string("res://scripts/ui/menus/settings_panel.gd")
	_expect(
		codigo_configuracion.contains('"SettingsCloseButton"')
		and codigo_configuracion.contains('Callable(self, "_cerrar")'),
		"Configuración debe usar el mismo cierre gráfico compartido."
	)



func _verificar_superficies_hud() -> void:
	var escena_misiones := FileAccess.get_file_as_string("res://scenes/ui/hud/hud_mission_panel.tscn")
	var escena_interaccion := FileAccess.get_file_as_string("res://scenes/ui/hud/hud_interaction_panel.tscn")
	for escena in [escena_misiones, escena_interaccion]:
		_expect(
			escena.contains("theme_override_constants/margin_left = 8")
			and escena.contains("theme_override_constants/margin_top = 8")
			and escena.contains("theme_override_constants/margin_right = 8")
			and escena.contains("theme_override_constants/margin_bottom = 8"),
			"Los modales del HUD deben conservar los márgenes internos de la plantilla."
		)
		_expect(
			escena.contains('[node name="Header" type="HBoxContainer" parent="Margin/Column"]')
			and escena.contains('[node name="Close" type="Button" parent="Margin/Column/Header"]'),
			"Los modales del HUD deben compartir encabezado compacto y cierre superior."
		)
	_expect(
		not escena_interaccion.contains('text = "Cerrar"')
		and not escena_interaccion.contains('[node name="Close" type="Button" parent="Margin/Column"]'),
		"El panel de interacción no debe conservar un cierre de texto redundante en el pie."
	)
	var codigo_hud := FileAccess.get_file_as_string("res://scripts/ui/hud/hud.gd")
	_expect(
		codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(mission_panel, "floating")')
		and codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(interaction_panel, "floating")')
		and codigo_hud.contains('MENU_LAYOUT.configurar_boton_cerrar(interaction_close, cerrar_panel_interaccion)')
		and codigo_hud.contains('MENU_LAYOUT.configurar_boton_cerrar(mission_close, cerrar_panel_misiones)')
		and codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(_clock_panel, "button")')
		and codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(interaction_prompt, "button")')
		and codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(_garumi_mobile_menu, "floating")')
		and codigo_hud.contains('MENU_LAYOUT.aplicar_superficie(_garumi_selector_panel, "floating")')
		and codigo_hud.contains('add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)')
		and codigo_hud.find("PIXEL_UI_THEME.apply(self)") < codigo_hud.find('MENU_LAYOUT.aplicar_superficie(interaction_prompt, "button")')
		and not codigo_hud.contains('var interaction_style := PIXEL_UI_THEME.button_surface_style()')
		and not codigo_hud.contains('PIXEL_UI_THEME.apply(_garumi_mobile_menu, false)')
		and not codigo_hud.contains('PIXEL_UI_THEME.apply(_garumi_selector_panel, false)'),
		"El HUD debe reutilizar ventanas, cierres y superficies interiores compartidas."
	)
	var codigo_misiones := FileAccess.get_file_as_string("res://scripts/ui/hud/hud_mission_list_presenter.gd")
	_expect(
		codigo_misiones.contains('MENU_LAYOUT.aplicar_superficie(tarjeta, "button")')
		and codigo_misiones.contains('MENU_LAYOUT.crear_margen_interior(')
		and codigo_misiones.contains('MENU_LAYOUT.SEPARACION_TARJETAS'),
		"Las tarjetas de misión deben usar button_normal y las separaciones comunes."
	)


func _verificar_superficies_servicios() -> void:
	var codigo_reino := FileAccess.get_file_as_string("res://scripts/world/kingdoms/reino_torres.gd")
	_expect(
		not codigo_reino.contains("ROYAL_ARCHIVE_UI_SCRIPT")
		and not codigo_reino.contains("royal_archive_ui"),
		"El Archivo Real ya no debe crear ni abrir una interfaz de consulta."
	)
	var codigo_admin_edificios := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_inventory.gd")
	_expect(
		codigo_admin_edificios.contains('"id":"archivo_real","nombre":"Archivo Real","sprite":"Archivo_Real.png","acciones":[]')
		and codigo_admin_edificios.contains('"id":"biblioteca","nombre":"Biblioteca","sprite":"Biblioteca.png","acciones":[]')
		and codigo_admin_edificios.contains('"id":"escuela","nombre":"Escuela de Oficios","sprite":"Escuela.png","acciones":[]')
		and codigo_admin_edificios.contains('return edificio_id in ["panaderia", "forja", "casa_comercio", "taberna", "clinica"]'),
		"Admin debe retirar las acciones de Archivo, Biblioteca y Escuela y clasificar Clínica como tienda."
	)
	var codigo_edificios := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	_expect(
		codigo_edificios.contains('MENU_LAYOUT.crear_margen_interior(_panel, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "BuildingServiceMainMargin")')
		and codigo_edificios.contains('columna_principal.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)')
		and codigo_edificios.contains('_contenido.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)')
		and not codigo_edificios.contains('margen.add_theme_constant_override("margin_left", 14)')
		and not codigo_edificios.contains('_contenido.add_theme_constant_override("separation", 7)'),
		"Los menús de edificios deben compartir margen y ritmo de separación con las demás ventanas de servicio."
	)
	_expect(
		codigo_edificios.contains("MENU_LAYOUT.MARGEN_PANEL_INTERNO")
		and codigo_edificios.contains("MENU_LAYOUT.SEPARACION_SECCIONES")
		and codigo_edificios.contains("MENU_LAYOUT.SEPARACION_COMPACTA")
		and codigo_edificios.contains("MENU_LAYOUT.SEPARACION_COMPONENTES")
		and not codigo_edificios.contains('margen.add_theme_constant_override("margin_left", 18)')
		and not codigo_edificios.contains('columna_reinos.add_theme_constant_override("separation", 10)'),
		"Los paneles secundarios de edificios deben usar márgenes y separaciones compartidos."
	)
	var codigo_archivo_layout := FileAccess.get_file_as_string("res://scripts/ui/services/royal_archive.gd")
	_expect(
		codigo_archivo_layout.contains("MENU_LAYOUT.SEPARACION_SECCIONES")
		and codigo_archivo_layout.contains("MENU_LAYOUT.SEPARACION_COMPONENTES")
		and not codigo_archivo_layout.contains('_cuerpo.add_theme_constant_override("separation", 10)')
		and not codigo_archivo_layout.contains('retratos.add_theme_constant_override("h_separation", 8)'),
		"El Archivo Real debe compartir el ritmo de secciones y cuadrículas."
	)

	var codigo_tienda := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	var codigo_plantilla_tienda := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_layout.gd")
	_expect(
		codigo_tienda.contains('MENU_LAYOUT.aplicar_superficie(_panel, "floating")')
		and codigo_tienda.contains('MENU_LAYOUT.crear_margen_interior(')
		and codigo_tienda.contains("SHOP_LAYOUT.crear_encabezado(")
		and codigo_plantilla_tienda.contains("UI_HEADER_LAYOUT.crear_encabezado(")
		and FileAccess.get_file_as_string("res://scripts/ui/ui_header_layout.gd").contains('MENU_LAYOUT.configurar_boton_cerrar(cerrar, accion_cerrar, Vector2(44.0, 44.0))')
		and not codigo_tienda.contains('cerrar.text = "Cerrar"'),
		"La tienda debe conservar el cierre gráfico común desde su plantilla compartida."
	)


func _verificar_superficies_estaciones() -> void:
	var codigo_layout_catalogos := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	_expect(
		codigo_layout_catalogos.contains("const ANCHO_LISTA_SERVICIO := 220.0")
		and codigo_layout_catalogos.contains("const ALTO_SELECTOR_SERVICIO := 260.0")
		and codigo_layout_catalogos.contains("const ANCHO_DETALLE_SERVICIO := 220.0")
		and codigo_layout_catalogos.contains("panel_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL")
		and codigo_layout_catalogos.contains("const TAMANO_TARJETA_CATALOGO := Vector2(68.0, 76.0)")
		and codigo_layout_catalogos.contains("const ANCHO_MODAL_TIENDA := 620.0"),
		"Tiendas y estaciones deben partir de dimensiones y tarjetas centralizadas."
	)
	_expect(
		codigo_layout_catalogos.contains('etiqueta.add_theme_font_size_override("font_size", 11)')
		and codigo_layout_catalogos.contains('etiqueta_detalle.add_theme_font_size_override("font_size", 10)')
		and codigo_layout_catalogos.contains('etiqueta.add_theme_constant_override("outline_size", 1)'),
		"Las tarjetas de catálogo deben mantener tamaños de texto legibles y contornos finos."
	)
	var codigo_tema_tipografia := FileAccess.get_file_as_string("res://scripts/ui/pixel_ui_theme.gd")
	_expect(
		codigo_tema_tipografia.contains('add_theme_constant_override("outline_size", 1)')
		and not codigo_tema_tipografia.contains('add_theme_constant_override("outline_size", 2)'),
		"El tema compartido debe evitar contornos gruesos que emborronen los textos pequeños."
	)
	_expect(
		codigo_tema_tipografia.contains('tween.tween_property(boton, "modulate", tono, duracion)')
		and codigo_tema_tipografia.contains('tween.tween_property(boton, "modulate", tono, 0.11)')
		and not codigo_tema_tipografia.contains('tween.tween_property(boton, "scale"'),
		"Las animaciones de botones no deben escalar texto ni iconos y provocar desenfoque."
	)
	var codigo_enciclopedia := FileAccess.get_file_as_string("res://scripts/ui/garumis/encyclopedia.gd")
	_expect(
		codigo_enciclopedia.contains('etiqueta.add_theme_font_size_override("font_size", 9)')
		and codigo_enciclopedia.contains('etiqueta.add_theme_constant_override("outline_size", 1)'),
		"Las etiquetas de las tarjetas de Garumis deben ser legibles y usar contornos finos."
	)
	var codigo_relaciones := FileAccess.get_file_as_string("res://scripts/ui/inventory/relationships.gd")
	_expect(
		codigo_relaciones.contains('etiqueta.add_theme_font_size_override("font_size", 9)'),
		"Los nombres de personajes en la cuadrícula de relaciones deben conservar un tamaño legible."
	)
	var codigo_servicios_edificios := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	_expect(
		codigo_servicios_edificios.contains('etiqueta.add_theme_constant_override("outline_size", 1)')
		and not codigo_servicios_edificios.contains('etiqueta.add_theme_constant_override("outline_size", 2)'),
		"Los textos de los servicios de edificios deben mantener contornos finos y consistentes."
	)
	var codigo_hud := FileAccess.get_file_as_string("res://scripts/ui/hud/hud.gd")
	_expect(
		codigo_hud.contains('_aviso_evento_comunitario.add_theme_constant_override("outline_size", 1)'),
		"Los avisos del HUD deben usar el mismo grosor tipográfico que el tema compartido."
	)
	var codigo_tienda_layout := FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_ui.gd")
	_expect(
		codigo_tienda_layout.contains("MENU_LAYOUT.ANCHO_MODAL_TIENDA")
		and codigo_tienda_layout.contains("MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO")
		and codigo_tienda_layout.contains("MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD")
		and codigo_tienda_layout.contains("MENU_LAYOUT.SEPARACION_COMPONENTES")
		and codigo_tienda_layout.contains("SHOP_LAYOUT.crear_cuerpo(")
		and FileAccess.get_file_as_string("res://scripts/ui/commerce/shop_layout.gd").contains("MENU_LAYOUT.crear_selector_dos_paneles(")
		and codigo_tienda_layout.contains('"Shop"') and codigo_tienda_layout.contains('"detail_content"')
		and FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd").contains("SHOP_LAYOUT.crear_cuerpo(")
		and codigo_tienda_layout.contains("func _seleccionar_producto(")
		and codigo_tienda_layout.contains("func _ejecutar_accion_detalle(")
		and codigo_tienda_layout.find('_detalle.add_child(_detalle_nombre)') < codigo_tienda_layout.find('_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa(')
		and FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd").find('_detalle.add_child(_detalle_nombre)') < FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd").find('_detalle_icono = MENU_LAYOUT.crear_superficie_vista_previa(')
		and not codigo_tienda_layout.contains("HSeparator.new()")
		and codigo_tienda_layout.contains("MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,\n\t\tfalse,\n\t\tfalse")
		and FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd").contains("MENU_LAYOUT.TAMANO_TARJETA_CATALOGO,\n\t\tfalse,\n\t\tfalse"),
		"La tienda debe compartir catálogo de iconos, panel de detalle y acción contextual."
	)
	var codigo_reparacion := FileAccess.get_file_as_string("res://scripts/ui/services/forge_repair_panel.gd")
	_expect(
		codigo_reparacion.contains("MENU_LAYOUT.crear_selector_dos_paneles(")
		and codigo_reparacion.contains("MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO")
		and codigo_reparacion.contains("MENU_LAYOUT.crear_superficie_vista_previa(")
		and codigo_reparacion.contains("ForgeRepairPreviewSurface")
		and codigo_reparacion.find('detalle.add_child(nombre_herramienta)') < codigo_reparacion.find('var vista_previa: TextureRect = MENU_LAYOUT.crear_superficie_vista_previa(')
		and codigo_reparacion.contains("texto_durabilidad.text")
		and codigo_reparacion.contains("var detalle := layout.get(\"detail_content\") as VBoxContainer"),
		"La reparación de la Forja debe separar selección visual y detalle de la herramienta."
	)
	var codigo_forja := FileAccess.get_file_as_string("res://scripts/ui/services/forge_repair_panel.gd")
	_expect(
		codigo_forja.contains('MENU_LAYOUT.SEPARACION_COMPONENTES')
		and codigo_forja.contains('MENU_LAYOUT.SEPARACION_TARJETAS')
		and not codigo_forja.contains('acciones.add_theme_constant_override("separation", 6)'),
		"La Forja debe usar las separaciones compartidas en su fila de acciones."
	)
	var codigo_herbolario := FileAccess.get_file_as_string("res://scripts/ui/services/herbalist_station_panel.gd")
	var codigo_carpinteria := FileAccess.get_file_as_string("res://scripts/ui/services/carpentry_service_panel.gd")
	var codigo_plantilla_muebles := FileAccess.get_file_as_string("res://scripts/ui/furniture_menu_layout.gd")
	var codigo_encabezado_compartido := FileAccess.get_file_as_string("res://scripts/ui/ui_header_layout.gd")
	var escena_encabezado_compartido := FileAccess.get_file_as_string("res://scenes/ui/components/shop_header.tscn")
	_expect(
		codigo_encabezado_compartido.contains("HEADER_SCENE.instantiate()")
		and escena_encabezado_compartido.contains('[node name="ShopHeader" type="HBoxContainer"]')
		and escena_encabezado_compartido.contains('[node name="ShopHeaderRight" type="HBoxContainer" parent="."]')
		and escena_encabezado_compartido.contains('[node name="ShopCloseButton" type="Button" parent="ShopHeaderRight"]'),
		"El encabezado compartido debe proceder de su escena editable y mantener el cierre al extremo derecho."
	)
	_expect(
		codigo_herbolario.contains("MENU_LAYOUT.ANCHO_LISTA_SERVICIO")
		and codigo_herbolario.contains("MENU_LAYOUT.ALTO_SELECTOR_SERVICIO")
		and codigo_herbolario.contains("MENU_LAYOUT.TAMANO_TARJETA_CATALOGO")
		and codigo_carpinteria.contains('const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")')
		and codigo_carpinteria.contains("MENU_LAYOUT.ALTO_SELECTOR_SERVICIO")
		and codigo_plantilla_muebles.contains("MENU_LAYOUT.ANCHO_LISTA_SERVICIO")
		and codigo_plantilla_muebles.contains("MENU_LAYOUT.ANCHO_DETALLE_SERVICIO"),
		"Herbolario y Carpintería deben compartir lista, detalle y tarjetas del selector de estaciones."
	)
	var codigo_selector_edificio := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_selector_template := FileAccess.get_file_as_string("res://scripts/ui/selector_layout.gd")
	var escena_selector_template := FileAccess.get_file_as_string("res://scenes/ui/components/selector_layout.tscn")
	_expect(
		codigo_selector_edificio.contains("var selector: Control = SELECTOR_LAYOUT_SCENE.instantiate() as Control")
		and codigo_selector_edificio.contains('selector.call("obtener_referencias")')
		and codigo_selector_edificio.contains("usar_plantilla_selector: bool = false")
		and codigo_herbolario.contains("MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,\n\t\ttrue")
		and codigo_herbolario.contains('layout.get("selector") as Control')
		and codigo_herbolario.contains('_selector_layout.call("configurar_inventario",')
		and codigo_herbolario.contains('_selector_layout.call("crear_rejilla_opciones", 6) as GridContainer')
		and codigo_herbolario.contains("func _seleccionar_proceso(")
		and codigo_selector_template.contains('nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]')
		and codigo_selector_template.contains("INVENTORY_SLOT_SCENE.instantiate()")
		and codigo_selector_template.contains("Color(1, 1, 1, 0.18)")
		and escena_selector_template.contains('custom_minimum_size = Vector2(78, 0)')
		and escena_selector_template.contains('custom_minimum_size = Vector2(220, 0)')
		and escena_selector_template.contains('custom_minimum_size = Vector2(0, 116)'),
		"Procesamiento del Herbolario debe utilizar la plantilla completa de Forja con inventario compatible, arrastre y sus mismas dimensiones."
	)
	var codigo_servicio_edificio := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_pixel_ui_theme := FileAccess.get_file_as_string("res://scripts/ui/pixel_ui_theme.gd")
	var codigo_menu_layout_superficies := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	var codigo_admin_edificios := FileAccess.get_file_as_string("res://scripts/ui/admin/admin_inventory.gd")
	var codigo_reino_torres := FileAccess.get_file_as_string("res://scripts/world/kingdoms/reino_torres.gd")
	_expect(
		codigo_admin_edificios.contains('{"nombre":"Reparar y fabricar","servicio":"forja"}')
		and codigo_admin_edificios.contains('{"nombre":"Fundir minerales","servicio":"horno"}')
		and codigo_admin_edificios.contains('{"nombre":"Yunque","servicio":"yunque"}')
		and not codigo_admin_edificios.contains('{"nombre":"Inspección de equipo","servicio":"laboratorio_forja"}')
		and not codigo_admin_edificios.contains('{"nombre":"Viajar entre reinos","servicio":"viaje_reinos"}')
		and not codigo_admin_edificios.contains('{"nombre":"Sala común","servicio":"taberna_sala"}')
		and not codigo_admin_edificios.contains('"nombre":"Análisis"')
		and not codigo_admin_edificios.contains('"nombre":"Cultivos","servicio":"vivero"')
		and codigo_admin_edificios.contains('"id":"vivero","nombre":"Vivero","sprite":"Vivero.png","acciones":[]')
		and not codigo_servicio_edificio.contains("func _construir_vivero()")
		and not codigo_servicio_edificio.contains("func _mostrar_detalle_bancal_vivero(")
		and codigo_reino_torres.contains('"archivo_personajes", "archivo_historia", "vivero"'),
		"Admin debe exponer reparación, fundición, Yunque e inspección de equipo; Vivero debe seguir sin interfaz de cultivos."
	)
	_expect(
		not codigo_servicio_edificio.contains('"vivero": _construir_vivero()')
		and not codigo_servicio_edificio.contains("func _construir_vivero()")
		and not codigo_servicio_edificio.contains("func _mostrar_detalle_bancal_vivero(")
		and not codigo_servicio_edificio.contains('"vivero", "cuartel_armas", "cuartel_licencia", "cuartel_entrenamiento", "taberna", "posada", "pasaje_exterior", "comercio", "casa_comercio"')
		and not codigo_servicio_edificio.contains('"clinica": _construir_clinica()')
		and not codigo_servicio_edificio.contains('"biblioteca": _construir_biblioteca()')
		and not codigo_servicio_edificio.contains('"escuela": _construir_escuela()')
		and codigo_servicio_edificio.contains("MENU_LAYOUT.ANCHO_MODAL_TIENDA")
		and codigo_servicio_edificio.contains('get_viewport().size_changed.connect(_ajustar_menu_al_viewport)')
		and codigo_servicio_edificio.contains("MENU_LAYOUT.ALTO_MODAL_TIENDA"),
		"Herbolario y Carpintería deben tener el mismo tamaño responsive que las tiendas."
	)
	_expect(
		codigo_servicio_edificio.contains('MENU_LAYOUT.aplicar_superficie(panel_detalle, "button")')
		and codigo_menu_layout_superficies.contains('"transparent"')
		and codigo_pixel_ui_theme.contains('background_role == "transparent"')
		and codigo_pixel_ui_theme.contains('StyleBoxEmpty.new()')
		and codigo_herbolario.find('columna.add_child(titulo)') < codigo_herbolario.find('columna.add_child(fila_visuales)')
		and codigo_herbolario.contains('tarjeta.set_meta("ui_background_role", "transparent")')
		and not codigo_herbolario.contains('_aplicar_fondo.call(tarjeta)')
		and codigo_herbolario.contains('fila_visuales.name = "HerbalistOutputAndIngredients"')
		and codigo_herbolario.contains('ingredientes.name = "RecipeIngredientsGrid"')
		and codigo_herbolario.find('fila_visuales.add_child(salida)') < codigo_herbolario.find('fila_visuales.add_child(ingredientes)')
		and codigo_herbolario.contains('salida.custom_minimum_size = MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES')
		and codigo_herbolario.contains('ingredientes.columns = 2')
		and codigo_herbolario.contains('MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL'),
		"El Herbolario debe mostrar sprite y cuatro materiales en una matriz cuadrada de igual tamaño."
	)
	_expect(
		codigo_carpinteria.find('detalle.add_child(nombre)') < codigo_carpinteria.find('detalle.add_child(fila_vista_materiales)')
		and codigo_carpinteria.contains('fila_vista_materiales.name = "CarpentryPreviewAndMaterials"')
		and codigo_carpinteria.find('fila_vista_materiales.add_child(fila_coste)') > codigo_carpinteria.find('var fila_coste := GridContainer.new()')
		and codigo_carpinteria.contains('fila_coste.columns = 2')
		and codigo_carpinteria.contains('coste.custom_minimum_size = MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL')
		and codigo_carpinteria.contains('MENU_LAYOUT.TAMANO_SPRITE_DETALLE_MATERIALES')
		and codigo_carpinteria.contains('coste.add_child(icono_madera)')
		and codigo_carpinteria.contains('MENU_LAYOUT.agregar_cantidad(coste, cantidad_madera)')
		and not codigo_carpinteria.contains('coste.text = "Madera'),
		"Carpintería debe colocar el sprite junto al bloque cuadrado de materiales."
	)
	var codigo_cocina := FileAccess.get_file_as_string("res://scripts/ui/cooking/kitchen_cooking_minigame.gd")
	_expect(
		codigo_cocina.contains('MENU_LAYOUT.crear_margen_interior(panel, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "KitchenPanelMargin")')
		and codigo_cocina.contains("MENU_LAYOUT.crear_selector_dos_paneles(")
		and codigo_cocina.contains("MENU_LAYOUT.TAMANO_TARJETA_CATALOGO")
		and codigo_cocina.contains("MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO")
		and codigo_cocina.contains('"KitchenRecipe"')
		and codigo_cocina.contains("MENU_LAYOUT.SEPARACION_COMPONENTES")
		and not codigo_cocina.contains('panel_lista.set_meta("ui_background_role", "floating")')
		and not codigo_cocina.contains('panel_detalle.set_meta("ui_background_role", "floating")'),
		"Cocina debe compartir margen, selector, tarjetas y superficies interiores de MenuLayout."
	)
	var codigo_layout_cocina := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	_expect(
		codigo_layout_cocina.contains('distribucion.add_theme_constant_override("separation", separacion)')
		and codigo_layout_cocina.contains('contenido_lista.add_theme_constant_override("h_separation", SEPARACION_TARJETAS)')
		and codigo_layout_cocina.contains('contenido_lista.add_theme_constant_override("v_separation", SEPARACION_TARJETAS)')
		and codigo_layout_cocina.contains('contenido_detalle.add_theme_constant_override("separation", SEPARACION_COMPONENTES)'),
		"El selector compartido debe aplicar internamente las separaciones de columnas, tarjetas y detalle."
	)
	var codigo_minijuego_forja := FileAccess.get_file_as_string("res://scripts/ui/crafting/anvil_forging_minigame.gd")
	_expect(
		codigo_minijuego_forja.contains('MENU_LAYOUT.crear_margen_interior(panel, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "AnvilPanelMargin")')
		and codigo_minijuego_forja.contains("columna.add_theme_constant_override(\"separation\", MENU_LAYOUT.SEPARACION_COMPONENTES)")
		and codigo_minijuego_forja.contains("fila_progreso.add_theme_constant_override(\"separation\", MENU_LAYOUT.SEPARACION_TARJETAS)")
		and codigo_minijuego_forja.contains("fila_inferior.add_theme_constant_override(\"separation\", MENU_LAYOUT.SEPARACION_COLUMNAS)"),
		"El minijuego de Forja debe compartir la estructura de márgenes y separaciones de Cocina."
	)

	var codigo_cabecera_tienda := FileAccess.get_file_as_string("res://scenes/ui/components/shop_header.tscn")
	var codigo_header_layout := FileAccess.get_file_as_string("res://scripts/ui/ui_header_layout.gd")
	var codigo_building_service := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_mercado_casa := FileAccess.get_file_as_string("res://scripts/ui/commerce/npc_market_shop.gd")
	var codigo_crafteo_horno := FileAccess.get_file_as_string("res://scripts/ui/crafting/crafting.gd")
	_expect(
		codigo_cabecera_tienda.contains('[node name="ShopHeaderCenter" type="HBoxContainer" parent="."]')
		and codigo_cabecera_tienda.contains("alignment = 1")
		and codigo_header_layout.contains('var centro := encabezado.get_node("ShopHeaderCenter") as HBoxContainer')
		and codigo_header_layout.contains('"center": centro')
		and codigo_building_service.contains('var tabs_forja := encabezado.get("center") as HBoxContainer')
		and codigo_building_service.contains('tabs_forja.add_child(_tab_reparacion_forja)')
		and codigo_building_service.contains('tabs_forja.add_child(_tab_fabricacion_forja)'),
		"Las pestañas de Forja deben quedar centradas y el saldo/cierre en el extremo derecho del encabezado."
	)
	_expect(
		codigo_building_service.contains('if _tipo in ["forja", "horno",')
		and codigo_building_service.contains("MENU_LAYOUT.ANCHO_MODAL_TIENDA")
		and codigo_building_service.contains("MENU_LAYOUT.ALTO_MODAL_TIENDA")
		and codigo_mercado_casa.contains("CenterContainer.new()")
		and codigo_mercado_casa.contains("MENU_LAYOUT.ANCHO_MODAL_TIENDA")
		and codigo_mercado_casa.contains("MENU_LAYOUT.ALTO_MODAL_TIENDA")
		and codigo_mercado_casa.contains("vigilar_panel_centrado(_panel_modal, MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD)"),
		"Forja, Horno y Casa de Comercio deben compartir el tamaño responsive de Tienda."
	)
	_expect(
		codigo_crafteo_horno.contains('var titulo_externo: bool = _estacion_filtro in ["forja", "horno"]')
		and codigo_crafteo_horno.contains('_titulo_menu.visible = not titulo_externo')
		and codigo_crafteo_horno.contains('_titulo_menu.text = ""'),
		"Forja y Horno no deben repetir su nombre debajo de la barra de título."
	)

	var codigo_crafteo_forja := FileAccess.get_file_as_string("res://scripts/ui/crafting/crafting.gd")
	var codigo_servicio_forja := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_plantilla_selector := FileAccess.get_file_as_string("res://scripts/ui/selector_layout.gd")
	var escena_plantilla_selector := FileAccess.get_file_as_string("res://scenes/ui/components/selector_layout.tscn")
	_expect(
		not codigo_crafteo_forja.contains("SELECTOR_LAYOUT")
		and codigo_crafteo_forja.contains("marco.custom_minimum_size = Vector2(136, 104)")
		and codigo_crafteo_forja.contains('nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]')
		and codigo_crafteo_forja.contains("slot.modulate = Color(1, 1, 1, 1) if es_mineral else Color(1, 1, 1, 0.18)")
		and codigo_crafteo_forja.contains("panel_recetas.size_flags_vertical = Control.SIZE_EXPAND_FILL")
		and codigo_plantilla_selector.contains('nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]')
		and codigo_plantilla_selector.contains("marco.custom_minimum_size = Vector2(136, 104)")
		and codigo_plantilla_selector.contains("slot.modulate = Color(1, 1, 1, 1) if compatible else Color(1, 1, 1, 0.18)")
		and codigo_plantilla_selector.contains('slot.set_meta("inventory_index", indice)')
		and codigo_plantilla_selector.contains("INVENTORY_SLOT_SCENE.instantiate()")
		and escena_plantilla_selector.contains('custom_minimum_size = Vector2(78, 0)')
		and escena_plantilla_selector.contains('custom_minimum_size = Vector2(220, 0)')
		and escena_plantilla_selector.contains('custom_minimum_size = Vector2(0, 116)')
		and codigo_servicio_forja.contains("var selector: Control = SELECTOR_LAYOUT_SCENE.instantiate() as Control")
		and codigo_servicio_forja.contains("selector.custom_minimum_size = Vector2(0.0, 350.0)"),
		"Forja debe conservar su layout original; Selector debe reproducir sus tres secciones, slots arrastrables, opacidad por compatibilidad y medidas."
	)
	var codigo_procesamiento_selector := FileAccess.get_file_as_string("res://scripts/ui/services/herbalist_station_panel.gd")
	_expect(
		codigo_procesamiento_selector.contains('_selector_layout.call("configurar_inventario",')
		and codigo_procesamiento_selector.contains('Callable(self, "_es_muestra_botanica")')
		and codigo_procesamiento_selector.contains("_al_soltar_muestra_botanica")
		and codigo_procesamiento_selector.contains('_selector_layout.call("crear_rejilla_opciones", 6) as GridContainer')
		and codigo_procesamiento_selector.contains("_seleccionar_proceso.bind(receta.duplicate(true))"),
		"Procesamiento del Herbolario debe usar el inventario completo de Selector y filtrar las muestras botánicas compatibles."
	)


func _verificar_superficies_almacen_y_expediciones() -> void:
	var codigo_almacen := FileAccess.get_file_as_string("res://scripts/ui/services/building_stock_panel.gd")
	_expect(
		codigo_almacen.contains('"BuildingStockStoredSection"')
		and codigo_almacen.contains('"BuildingStockInventorySection"')
		and codigo_almacen.contains('MENU_LAYOUT.SEPARACION_TARJETAS')
		and codigo_almacen.contains('PIXEL_UI_THEME.apply(retirar, false)')
		and codigo_almacen.contains('PIXEL_UI_THEME.apply(depositar, false)'),
		"El almacén debe mantener sus dos superficies y acciones con el espaciado y tema comunes."
	)
	var codigo_expediciones := FileAccess.get_file_as_string("res://scripts/ui/services/expedition_preparation_panel.gd")
	_expect(
		codigo_expediciones.contains('"ExpeditionEquippedSection"')
		and codigo_expediciones.contains('"ExpeditionLoadoutSelector"')
		and codigo_expediciones.contains('MENU_LAYOUT.crear_superficie_contenido(')
		and codigo_expediciones.contains('MENU_LAYOUT.SEPARACION_TARJETAS')
		and codigo_expediciones.contains('MENU_LAYOUT.crear_boton_catalogo(')
		and codigo_expediciones.contains('Vector2(68.0, 76.0)'),
		"La preparación de expediciones debe conservar superficies, tarjetas y separaciones compartidas."
	)
	var codigo_registro_pasajes := FileAccess.get_file_as_string("res://scripts/ui/services/building_service_ui.gd")
	var codigo_servicio_pasajes := FileAccess.get_file_as_string("res://scripts/world/kingdom_travel_pass_service.gd")
	var codigo_zone_manager_pasajes := FileAccess.get_file_as_string("res://scripts/world/zone_manager.gd")
	var codigo_main_pasajes := FileAccess.get_file_as_string("res://scripts/world/main.gd")
	var codigo_menu_reinos_pasajes := FileAccess.get_file_as_string("res://scripts/ui/menus/realm_menu.gd")
	_expect(
		codigo_registro_pasajes.contains('"pasaje_exterior": _construir_registro_pasajes()')
		and codigo_registro_pasajes.contains('func _obtener_reinos_con_pasaje()')
		and codigo_registro_pasajes.contains('func _emitir_solicitud_destino_viaje(clave: String)')
		and codigo_registro_pasajes.contains('TravelToKingdom_')
		and codigo_registro_pasajes.contains('"centro_expediciones", "posada", "pasaje_exterior"')
		and not codigo_registro_pasajes.contains('"ExpeditionKingdomFroslia"')
		and codigo_servicio_pasajes.contains('const PRECIO_LICENCIA_SALIDA := 50')
		and codigo_servicio_pasajes.contains('const PRECIO_PASAJE_REINO := 10')
		and codigo_zone_manager_pasajes.contains('KINGDOM_TRAVEL_PASS_SERVICE.puede_viajar("froslia")')
		and codigo_main_pasajes.contains('KINGDOM_TRAVEL_PASS_SERVICE.puede_viajar("froslia")')
		and not codigo_menu_reinos_pasajes.contains('_agregar_destino(clave, nombre, "REINO", es_actual)'),
		"El Registro debe vender licencia y pasajes, y bloquear los viajes a reinos sin permisos."
	)
	var codigo_crafteo := FileAccess.get_file_as_string("res://scripts/ui/crafting/crafting.gd")
	var codigo_menu_layout := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	_expect(
		codigo_menu_layout.contains("const SEPARACION_INTERIOR_GRUPO := 3")
		and codigo_crafteo.contains("MENU_LAYOUT.MARGEN_INTERIOR_GRUPO")
		and codigo_crafteo.contains("MENU_LAYOUT.SEPARACION_INTERIOR_GRUPO")
		and not codigo_crafteo.contains("columna.offset_left = 5")
		and not codigo_crafteo.contains('columna.add_theme_constant_override("separation", 3)'),
		"Los grupos de inventario del minijuego de Forja deben usar márgenes y separaciones compartidos."
	)
	var codigo_crafteo_layout := FileAccess.get_file_as_string("res://scripts/ui/crafting/crafting.gd")
	var escena_crafteo := FileAccess.get_file_as_string("res://scenes/ui/crafting/crafting_panel.tscn")
	_expect(
		codigo_crafteo_layout.contains("func _aplicar_espaciado_compartido()")
		and codigo_crafteo_layout.contains("MENU_LAYOUT.MARGEN_PANEL_INTERNO")
		and codigo_crafteo_layout.contains("MENU_LAYOUT.SEPARACION_COMPONENTES")
		and codigo_crafteo_layout.contains("MENU_LAYOUT.SEPARACION_TARJETAS"),
		"Crafteo debe aplicar los márgenes y separaciones compartidos a sus paneles de receta y materiales."
	)
	_expect(
		codigo_crafteo_layout.contains('MENU_LAYOUT.ANCHO_LISTA_SERVICIO')
		and codigo_crafteo_layout.contains('MENU_LAYOUT.ANCHO_DETALLE_SERVICIO')
		and codigo_crafteo_layout.contains('MENU_LAYOUT.ALTO_SELECTOR_SERVICIO')
		and codigo_crafteo_layout.contains('Control.SIZE_EXPAND_FILL')
		and codigo_crafteo_layout.contains('var mostrar_nombre := false')
		and codigo_crafteo_layout.contains('MENU_LAYOUT.TAMANO_CUADRADO_MATERIAL')
		and escena_crafteo.contains('type="VBoxContainer" parent="Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn"')
		and escena_crafteo.contains('name="RecipeOutputAndIngredients" type="HBoxContainer"')
		and escena_crafteo.contains('name="OutputButton" type="Button" parent="Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals/RecipeOutputAndIngredients"')
		and escena_crafteo.contains('name="RecipeName" type="Label" parent="Margin/Column/AnvilRecipesPanel/AnvilRecipesMargin/AnvilRecipesContent/DetailPanel/DetailMargin/DetailColumn/RecipeVisuals"')
		and escena_crafteo.find('name="RecipeName" type="Label"') < escena_crafteo.find('name="RecipeOutputAndIngredients" type="HBoxContainer"')
		and escena_crafteo.find('name="RecipeOutputAndIngredients" type="HBoxContainer"') < escena_crafteo.find('name="CraftButton" type="Button"')
		and escena_crafteo.contains('columns = 2')
		and codigo_crafteo_layout.contains('_detalle_nombre.visible = true')
		and codigo_crafteo_layout.contains('_detalle_nombre.visible = false')
		and codigo_crafteo_layout.contains('_boton_craftear.text = "Procesar" if _estacion_filtro == "horno" else "Fabricar"'),
		"Crafteo debe mostrar nombre visible, sprite y cuatro materiales, y al final Fabricar o Procesar."
	)
	var codigo_carpinteria := FileAccess.get_file_as_string("res://scripts/ui/services/carpentry_service_panel.gd")
	_expect(
		codigo_carpinteria.contains('_crear_selector.call(')
		and codigo_carpinteria.contains('MENU_LAYOUT.crear_superficie_vista_previa(')
		and codigo_carpinteria.contains('MENU_LAYOUT.crear_boton_catalogo(')
		and codigo_carpinteria.contains('false,\n\t\t\tfalse')
		and codigo_carpinteria.contains('buscar_item_por_nombre("Madera")')
		and codigo_carpinteria.contains('coste.name = "CarpentryWoodCost"')
		and codigo_carpinteria.contains('MENU_LAYOUT.agregar_cantidad(coste, cantidad_madera)')
		and codigo_carpinteria.contains('MENU_LAYOUT.agregar_cantidad(boton, _contar_mueble_posada(id))')
		and codigo_carpinteria.contains('ITEM_ICON_RESOLVER.obtener_icono({"nombre": nombre_mueble})')
		and codigo_carpinteria.contains('encargar.text = "Crear"')
		and not codigo_carpinteria.contains('encargar.text = "+"')
		and not codigo_carpinteria.contains('GameState.obtener_dinero()')
		and not codigo_carpinteria.contains('GameState.modificar_dinero(')
		and not codigo_carpinteria.contains('"precio"'),
		"Carpintería debe usar el selector compartido del Herbolario y cobrar únicamente materiales."
	)


func _verificar_superficies_configuracion() -> void:
	var codigo_configuracion := FileAccess.get_file_as_string("res://scripts/ui/menus/settings_panel.gd")
	_expect(
		codigo_configuracion.contains('columna.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_SECCIONES)')
		and codigo_configuracion.contains('tema_fila.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COLUMNAS)')
		and codigo_configuracion.contains('volumen_panel.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)')
		and codigo_configuracion.contains('controles_panel.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)')
		and codigo_configuracion.contains('lista.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_LISTA_COMPACTA)')
		and codigo_configuracion.contains('MENU_LAYOUT.SEPARACION_TARJETAS if compacto else MENU_LAYOUT.SEPARACION_SECCIONES'),
		"Configuración debe utilizar los tokens comunes para secciones, columnas y listas."
	)


func _verificar_superficies_selector_guardado() -> void:
	var codigo_guardado := FileAccess.get_file_as_string("res://scripts/ui/menus/save_selector.gd")
	_expect(
		codigo_guardado.contains('MENU_LAYOUT.SEPARACION_TARJETAS if get_viewport_rect().size.x < 560.0 else MENU_LAYOUT.SEPARACION_SECCIONES')
		and codigo_guardado.contains('MENU_LAYOUT.SEPARACION_COMPONENTES if compacto else MENU_LAYOUT.SEPARACION_COLUMNAS')
		and codigo_guardado.contains('_editor_form.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)')
		and codigo_guardado.contains('datos_fila.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COLUMNAS)')
		and codigo_guardado.contains('botones.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)'),
		"El selector de partidas debe mantener sus separaciones responsivas mediante los tokens comunes."
	)


func _verificar_superficies_modales() -> void:
	var codigo_menu := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	var codigo_pausa := FileAccess.get_file_as_string("res://scripts/ui/menus/pause_menu.gd")
	var codigo_muerte := FileAccess.get_file_as_string("res://scripts/ui/menus/death_menu.gd")
	_expect(
		codigo_menu.contains("const MARGEN_MODAL_SEGURIDAD := 12")
		and codigo_menu.contains("const MARGEN_MODAL_COMPACTO_HORIZONTAL := 16")
		and codigo_menu.contains("const MARGEN_MODAL_ESTANDAR_HORIZONTAL := 28")
		and codigo_menu.contains("const MARGEN_MODAL_COMPACTO_VERTICAL := 18")
		and codigo_menu.contains("const MARGEN_MODAL_ESTANDAR_VERTICAL := 26"),
		"Los modales deben compartir los márgenes adaptables definidos por MenuLayout."
	)
	_expect(
		codigo_pausa.contains("MENU_LAYOUT.ANCHO_MODAL_MENU")
		and codigo_pausa.contains("MENU_LAYOUT.ALTO_MODAL_PAUSA")
		and codigo_pausa.contains("MENU_LAYOUT.MARGEN_MODAL_COMPACTO_HORIZONTAL")
		and codigo_pausa.contains("MENU_LAYOUT.MARGEN_MODAL_ESTANDAR_VERTICAL"),
		"El menú de pausa debe utilizar los tokens compartidos para su tamaño y márgenes."
	)
	_expect(
		codigo_muerte.contains("func _adaptar_panel_a_pantalla()")
		and codigo_muerte.contains("MENU_LAYOUT.ALTO_MODAL_MUERTE")
		and codigo_muerte.contains("get_viewport().size_changed.connect(_adaptar_panel_a_pantalla)")
		and codigo_muerte.contains("MENU_LAYOUT.MARGEN_MODAL_SEGURIDAD"),
		"El menú de muerte debe adaptar su modal al viewport con la misma plantilla."
	)


func _verificar_superficies_inicio() -> void:
	var codigo_layout := FileAccess.get_file_as_string("res://scripts/ui/menu_layout.gd")
	var codigo_inicio := FileAccess.get_file_as_string("res://scripts/ui/menus/start_menu.gd")
	_expect(
		codigo_layout.contains("const MARGEN_MENU_PRINCIPAL := 16.0")
		and codigo_inicio.contains("MENU_LAYOUT.vigilar_panel_centrado(panel, MENU_LAYOUT.MARGEN_MENU_PRINCIPAL)"),
		"El menú de inicio y sus paneles secundarios deben usar el margen compartido."
	)


func _verificar_superficies_relaciones() -> void:
	var codigo_relaciones := FileAccess.get_file_as_string("res://scripts/ui/inventory/relationships.gd")
	_expect(
		codigo_relaciones.contains('MENU_LAYOUT.crear_margen_interior(\n\t\tself,')
		and codigo_relaciones.contains('"RelationshipsMainMargin"')
		and codigo_relaciones.contains('"NameMargin"')
		and codigo_relaciones.contains('"FriendshipMargin"')
		and codigo_relaciones.contains('MENU_LAYOUT.SEPARACION_TARJETAS')
		and not codigo_relaciones.contains('margen.add_theme_constant_override("margin_left", 18)')
		and not codigo_relaciones.contains('margen_amistad.add_theme_constant_override("margin_left", 7)'),
		"Relaciones debe centralizar márgenes y separaciones con MenuLayout."
	)


func _verificar_superficies_mapa() -> void:
	var codigo_mapa := FileAccess.get_file_as_string("res://scripts/ui/inventory/world_map.gd")
	_expect(
		codigo_mapa.contains('MENU_LAYOUT.crear_margen_interior(')
		and codigo_mapa.contains('"BuildingHoverMargin"')
		and codigo_mapa.contains('MENU_LAYOUT.SEPARACION_TARJETAS')
		and not codigo_mapa.contains('margen.add_theme_constant_override("margin_left", 9)')
		and not codigo_mapa.contains('margen.add_theme_constant_override("margin_top", 8)'),
		"La ficha contextual del mapa debe heredar márgenes y separación de la plantilla común."
	)


func _registrar_cierre_prueba() -> void:
	_accion_cierre_prueba = true


func _verificar_superficies_laboratorio() -> void:
	# La escena se lee como texto para comprobar roles sin instanciar recursos.
	var escena: String = FileAccess.get_file_as_string("res://scenes/ui/research_lab/research_lab.tscn")
	_expect(
		escena.contains('[node name="Panel" type="PanelContainer" parent="."]\nmetadata/ui_background_role = "floating"'),
		"El laboratorio de investigación debe conservar background_flotante como ventana exterior."
	)
	_expect(
		escena.contains('[node name="ItemsPanel" type="PanelContainer" parent="Panel/Margin/Column/Body"]\nmetadata/ui_background_role = "button"')
		and escena.contains('[node name="SelectionPanel" type="PanelContainer" parent="Panel/Margin/Column/Body"]\nmetadata/ui_background_role = "button"'),
		"Las secciones de objetos y análisis deben compartir button_normal."
	)




func _verificar_superficies_ium_lab() -> void:
	# Verifica las superficies declaradas en la escena sin instanciarla.
	var escena: String = FileAccess.get_file_as_string("res://scenes/ui/ium_lab/ium_lab.tscn")
	_expect(
		escena.contains('[node name="Panel" type="Panel" parent="."]\nmetadata/ui_background_role = "floating"'),
		"El simulador de IUMs debe conservar background_flotante en la ventana principal."
	)
	_expect(
		escena.contains('[node name="CanvasContainer" type="Panel" parent="Panel/VBox/ContentRow/CenterCol"]\nmetadata/ui_background_role = "button"'),
		"El canvas del simulador debe usar button_normal como sección interior."
	)




func _verificar_ajuste(panel: Control, viewport: SubViewport, resolucion: String) -> void:
	var ancho_renderizado := panel.size.x * panel.scale.x
	var alto_renderizado := panel.size.y * panel.scale.y
	_expect(ancho_renderizado <= float(viewport.size.x) - 27.0, "El panel desborda horizontalmente en " + resolucion + ".")
	_expect(alto_renderizado <= float(viewport.size.y) - 27.0, "El panel desborda verticalmente en " + resolucion + ".")


func _expect(condicion: bool, mensaje: String) -> void:
	if condicion:
		return
	_fallar(mensaje)


func _fallar(mensaje: String) -> void:
	_failed = true
	push_error("MenuLayoutViewportContract: FAIL: " + mensaje)
