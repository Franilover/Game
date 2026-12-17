extends CanvasLayer
class_name ExpeditionGuildPanel

signal destino_viaje_solicitado(destino_id: String)

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _selector_viajes_root: Control
var _selector_viajes_center: CenterContainer
var _selector_viajes_panel: PanelContainer


func configurar() -> void:
	layer = 80
	visible = false

	# La interfaz ocupa el viewport completo y el contenedor centra el panel
	# usando su tamaño real, sin depender de offsets calculados a mano.
	_selector_viajes_root = Control.new()
	_selector_viajes_root.name = "SelectorViajesRoot"
	_selector_viajes_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selector_viajes_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_selector_viajes_root)

	_selector_viajes_center = CenterContainer.new()
	_selector_viajes_center.name = "SelectorViajesCenter"
	_selector_viajes_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selector_viajes_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selector_viajes_root.add_child(_selector_viajes_center)

	_selector_viajes_panel = PanelContainer.new()
	_selector_viajes_panel.name = "SelectorViajes"
	_selector_viajes_panel.custom_minimum_size = Vector2(380.0, 0.0)
	_selector_viajes_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_selector_viajes_panel.set_meta("ui_background_role", "floating")
	_selector_viajes_center.add_child(_selector_viajes_panel)

	var contenido := VBoxContainer.new()
	contenido.name = "Contenido"
	contenido.add_theme_constant_override("separation", 8)
	_selector_viajes_panel.add_child(contenido)

	var estaciones := Label.new()
	estaciones.name = "StationsHeading"
	estaciones.text = "Estaciones"
	estaciones.add_theme_font_size_override("font_size", 12)
	contenido.add_child(estaciones)
	_agregar_boton_destino(contenido, "Torres", "torres")
	_agregar_boton_destino(contenido, "Froslia", "froslia")
	_agregar_boton_destino(contenido, "Mundo Abierto", "mundo_abierto")

	var expediciones := Label.new()
	expediciones.name = "ExpeditionsHeading"
	expediciones.text = "Expediciones"
	expediciones.add_theme_font_size_override("font_size", 12)
	contenido.add_child(expediciones)

	var lista_dinamica := VBoxContainer.new()
	lista_dinamica.name = "DynamicDestinations"
	lista_dinamica.add_theme_constant_override("separation", 6)
	contenido.add_child(lista_dinamica)

	var registro_heading := Label.new()
	registro_heading.name = "ExpeditionLogHeading"
	registro_heading.text = "Registro de expediciones"
	registro_heading.add_theme_font_size_override("font_size", 12)
	contenido.add_child(registro_heading)

	var registro_expediciones := VBoxContainer.new()
	registro_expediciones.name = "ExpeditionLog"
	registro_expediciones.add_theme_constant_override("separation", 5)
	contenido.add_child(registro_expediciones)

	var vista_detalle := VBoxContainer.new()
	vista_detalle.name = "ExpeditionDetail"
	vista_detalle.visible = false
	vista_detalle.add_theme_constant_override("separation", 8)
	contenido.add_child(vista_detalle)

	var detalle_titulo := Label.new()
	detalle_titulo.name = "Title"
	detalle_titulo.add_theme_font_size_override("font_size", 13)
	vista_detalle.add_child(detalle_titulo)

	var detalle_scroll := ScrollContainer.new()
	detalle_scroll.name = "Scroll"
	detalle_scroll.custom_minimum_size = Vector2(0.0, 300.0)
	detalle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista_detalle.add_child(detalle_scroll)

	var detalle_texto := Label.new()
	detalle_texto.name = "Text"
	detalle_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detalle_texto.add_theme_font_size_override("font_size", 11)
	detalle_scroll.add_child(detalle_texto)

	var volver := Button.new()
	volver.name = "BackToExpeditionLog"
	volver.text = "Volver al registro"
	volver.custom_minimum_size = Vector2(0.0, 34.0)
	volver.pressed.connect(_volver_registro_expediciones)
	vista_detalle.add_child(volver)
	PIXEL_UI_THEME.apply(volver, false)

	var barra_superior := HBoxContainer.new()
	barra_superior.name = "TravelSelectorToolbar"
	barra_superior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_superior.alignment = BoxContainer.ALIGNMENT_END
	contenido.add_child(barra_superior)
	contenido.move_child(barra_superior, 0)
	var cerrar := Button.new()
	cerrar.name = "CloseTravelSelector"
	cerrar.text = "×"
	cerrar.custom_minimum_size = Vector2(32, 32)
	cerrar.pressed.connect(func() -> void:
		visible = false
	)
	barra_superior.add_child(cerrar)
	PIXEL_UI_THEME.apply(cerrar, false)

	PIXEL_UI_THEME.apply(_selector_viajes_panel, false)
	PIXEL_UI_THEME.apply(contenido, false)


func _agregar_boton_destino(contenedor: VBoxContainer, texto: String, destino_id: String) -> void:
	var boton := Button.new()
	boton.name = "Destino_" + destino_id
	boton.text = texto
	boton.custom_minimum_size = Vector2(0.0, 38.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_solicitar_destino_viaje.bind(destino_id))
	contenedor.add_child(boton)


func actualizar_selector_viajes() -> void:
	if not is_instance_valid(_selector_viajes_panel):
		return
	_mostrar_vista_principal_selector()
	var lista := _selector_viajes_panel.get_node_or_null("Contenido/DynamicDestinations") as VBoxContainer
	if lista == null:
		return
	for hijo in lista.get_children():
		lista.remove_child(hijo)
		hijo.queue_free()

	var expediciones := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionsHeading") as Label
	var hay_primera_expedicion := not _primera_expedicion_finalizada()
	if is_instance_valid(expediciones):
		expediciones.visible = hay_primera_expedicion
	lista.visible = hay_primera_expedicion
	if hay_primera_expedicion:
		_agregar_boton_destino(lista, "Primera expedición", "expedicion_bosque")

	_actualizar_registro_expediciones()


func _actualizar_registro_expediciones() -> void:
	var encabezado := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionLogHeading") as Label
	var registro := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionLog") as VBoxContainer
	if not is_instance_valid(encabezado) or not is_instance_valid(registro):
		return
	for hijo in registro.get_children():
		registro.remove_child(hijo)
		hijo.queue_free()

	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("obtener_resumen_expedicion"):
		encabezado.visible = false
		registro.visible = false
		return

	var hay_registros := false
	for destino in ["bosque", "saltus", "abismo", "mar"]:
		var resumen_variant: Variant = zone_manager.call("obtener_resumen_expedicion", destino)
		if not resumen_variant is Dictionary:
			continue
		var resumen := resumen_variant as Dictionary
		if resumen.is_empty():
			continue
		_agregar_registro_expedicion(registro, destino, resumen)
		hay_registros = true

	encabezado.visible = hay_registros
	registro.visible = hay_registros


func _agregar_registro_expedicion(contenedor: VBoxContainer, destino: String, resumen: Dictionary) -> void:
	var nombre := nombre_destino_expedicion(destino)
	var estado := _texto_estado_expedicion(str(resumen.get("estado_ciclo", "")))
	var boton := Button.new()
	boton.name = "ExpeditionRecord_" + destino
	boton.text = "%s · %s  ›" % [nombre, estado]
	boton.custom_minimum_size = Vector2(0.0, 34.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.pressed.connect(_mostrar_detalle_expedicion.bind(destino, resumen.duplicate(true)))
	contenedor.add_child(boton)
	PIXEL_UI_THEME.apply(boton, false)


func _mostrar_detalle_expedicion(destino: String, resumen: Dictionary) -> void:
	var contenido := _selector_viajes_panel.get_node_or_null("Contenido") as VBoxContainer
	var vista_detalle := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail") as Control
	var titulo := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail/Title") as Label
	var texto := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail/Scroll/Text") as Label
	if not is_instance_valid(contenido) or not is_instance_valid(vista_detalle):
		return
	if not is_instance_valid(titulo) or not is_instance_valid(texto):
		return
	titulo.text = nombre_destino_expedicion(destino)
	texto.text = formatear_detalle_expedicion(destino, resumen)
	for hijo in contenido.get_children():
		if hijo != vista_detalle and hijo.name != "TravelSelectorToolbar":
			hijo.visible = false
	vista_detalle.visible = true
	posicionar_selector_viajes()


func _volver_registro_expediciones() -> void:
	_mostrar_vista_principal_selector()
	posicionar_selector_viajes()


func _mostrar_vista_principal_selector() -> void:
	var contenido := _selector_viajes_panel.get_node_or_null("Contenido") as VBoxContainer
	var vista_detalle := _selector_viajes_panel.get_node_or_null("Contenido/ExpeditionDetail") as Control
	if not is_instance_valid(contenido) or not is_instance_valid(vista_detalle):
		return
	vista_detalle.visible = false
	for hijo in contenido.get_children():
		if hijo != vista_detalle and hijo.name != "TravelSelectorToolbar":
			hijo.visible = true


static func nombre_destino_expedicion(destino: String) -> String:
	match destino:
		"bosque": return "Bosque"
		"saltus": return "Saltus"
		"abismo": return "Abismo"
		"mar": return "Marino"
	return "Expedición"


static func _texto_estado_expedicion(estado: String) -> String:
	match estado:
		"pausada": return "En pausa"
		"completada": return "Completada"
	return "En curso"


static func formatear_detalle_expedicion(destino: String, resumen: Dictionary) -> String:
	var lineas: Array[String] = []
	lineas.append("Estado: " + _texto_estado_expedicion(str(resumen.get("estado_ciclo", ""))))

	var fecha_inicio := int(resumen.get("fecha_inicio_unix", 0))
	if fecha_inicio > 0:
		var fecha := Time.get_datetime_dict_from_unix_time(fecha_inicio)
		lineas.append("Inicio: %02d/%02d/%04d" % [
			int(fecha.get("day", 0)),
			int(fecha.get("month", 0)),
			int(fecha.get("year", 0))
		])
	lineas.append("Reanudaciones: %d" % int(resumen.get("cantidad_reanudaciones", 0)))

	var objetivo := str(resumen.get("objetivo_id", "")).strip_edges()
	if not objetivo.is_empty():
		lineas.append("Objetivo: " + objetivo)

	var carga_variant: Variant = resumen.get("carga_preparada", [])
	var carga: Array = carga_variant as Array if carga_variant is Array else []
	if not carga.is_empty():
		var elementos_carga: Array[String] = []
		for entrada_variant in carga:
			if not entrada_variant is Dictionary:
				continue
			var entrada := entrada_variant as Dictionary
			var item_id := str(entrada.get("item_id", "")).strip_edges()
			if item_id.is_empty():
				continue
			elementos_carga.append("%s ×%d" % [item_id, int(entrada.get("cantidad", 0))])
		if not elementos_carga.is_empty():
			lineas.append("Carga: " + ", ".join(elementos_carga))

	var hitos_variant: Variant = resumen.get("hitos", [])
	var hitos: Array = hitos_variant as Array if hitos_variant is Array else []
	if not hitos.is_empty():
		lineas.append("Hitos registrados: %d" % hitos.size())
	var hallazgos_variant: Variant = resumen.get("hallazgos", [])
	var hallazgos: Array = hallazgos_variant as Array if hallazgos_variant is Array else []
	if not hallazgos.is_empty():
		lineas.append("Hallazgos: %d" % hallazgos.size())

	var informe_variant: Variant = resumen.get("informe", {})
	var informe: Dictionary = informe_variant as Dictionary if informe_variant is Dictionary else {}
	var mision_variant: Variant = informe.get("mision", {})
	var mision: Dictionary = mision_variant as Dictionary if mision_variant is Dictionary else {}
	if not mision.is_empty():
		var nombre_mision := str(mision.get("nombre", mision.get("id", "Misión"))).strip_edges()
		var estado_mision := str(mision.get("estado", "no_disponible"))
		var estado_mision_texto := "Completada" if estado_mision == "completada" else "Activa" if estado_mision == "activa" else "No disponible"
		lineas.append("Misión: %s · %s" % [nombre_mision, estado_mision_texto])
		var objetivos_mision_variant: Variant = mision.get("objetivos", [])
		var objetivos_mision: Array = objetivos_mision_variant as Array if objetivos_mision_variant is Array else []
		if not objetivos_mision.is_empty():
			var objetivos_completados := 0
			for objetivo_variant in objetivos_mision:
				if objetivo_variant is Dictionary and bool((objetivo_variant as Dictionary).get("completado", false)):
					objetivos_completados += 1
			lineas.append("Objetivos de misión: %d/%d" % [objetivos_completados, objetivos_mision.size()])

	var datos_variant: Variant = resumen.get("datos_ruta", {})
	var datos: Dictionary = datos_variant as Dictionary if datos_variant is Dictionary else {}
	match destino:
		"bosque":
			var ruta_variant: Variant = resumen.get("ruta", {})
			var ruta: Dictionary = ruta_variant as Dictionary if ruta_variant is Dictionary else {}
			if ruta.has("completada"):
				lineas.append("Ruta principal: %s" % ("completada" if bool(ruta.get("completada", false)) else "en progreso"))
			var coleccionables_variant: Variant = resumen.get("coleccionables", {})
			var coleccionables: Dictionary = coleccionables_variant as Dictionary if coleccionables_variant is Dictionary else {}
			var requeridos_variant: Variant = coleccionables.get("requeridos", [])
			var recogidos_variant: Variant = coleccionables.get("recogidos", [])
			var requeridos: Array = requeridos_variant as Array if requeridos_variant is Array else []
			var recogidos: Array = recogidos_variant as Array if recogidos_variant is Array else []
			if not requeridos.is_empty():
				lineas.append("Coleccionables: %d/%d" % [recogidos.size(), requeridos.size()])
		"saltus":
			var checkpoint_variant: Variant = datos.get("checkpoint_posicion", {})
			if checkpoint_variant is Dictionary and not (checkpoint_variant as Dictionary).is_empty():
				lineas.append("Punto de control registrado")
			lineas.append("Impulso aéreo: %s" % ("obtenido" if bool(datos.get("impulso_aereo", false)) else "no obtenido"))
		"abismo":
			var sala_actual := str(datos.get("sala_actual", "")).strip_edges()
			if not sala_actual.is_empty():
				lineas.append("Sala actual: " + sala_actual)
			var visitadas_variant: Variant = datos.get("salas_visitadas", [])
			var visitadas: Array = visitadas_variant as Array if visitadas_variant is Array else []
			lineas.append("Salas visitadas: %d" % visitadas.size())
			var total_salas := int(datos.get("salas_totales", 0))
			if total_salas > 0:
				lineas.append("Salas resueltas: %d/%d" % [int(datos.get("salas_resueltas", 0)), total_salas])
			lineas.append("Fragmentos: %d" % int(datos.get("fragmentos", 0)))
			var mejoras_variant: Variant = datos.get("mejoras", [])
			var mejoras: Array = mejoras_variant as Array if mejoras_variant is Array else []
			if not mejoras.is_empty():
				var nombres_mejoras: Array[String] = []
				var nombres_por_id := {
					"manto": "Manto", "eco": "Eco", "fortuna": "Fortuna",
					"brasa": "Brasa", "reserva": "Reserva", "vigor": "Vigor"
				}
				for mejora_variant in mejoras:
					var mejora_id := str(mejora_variant)
					nombres_mejoras.append(str(nombres_por_id.get(mejora_id, mejora_id)))
				lineas.append("Mejoras: " + ", ".join(nombres_mejoras))

	if lineas.size() == 2 and hitos.is_empty() and hallazgos.is_empty():
		lineas.append("Sin progreso adicional registrado.")
	return "\n".join(lineas)


func _primera_expedicion_finalizada() -> bool:
	var zone_manager := get_tree().get_first_node_in_group("zone_manager")
	if not is_instance_valid(zone_manager) or not zone_manager.has_method("_primera_expedicion_finalizada"):
		return false
	return bool(zone_manager.call("_primera_expedicion_finalizada"))


func _solicitar_destino_viaje(destino_id: String) -> void:
	destino_viaje_solicitado.emit(destino_id)


func posicionar_selector_viajes() -> void:
	if not is_instance_valid(_selector_viajes_center):
		return
	_selector_viajes_center.queue_sort()
	_selector_viajes_panel.reset_size()
