extends RefCounted
class_name HUDMissionListPresenter

## Construye las tarjetas del diario de misiones del HUD.
## Sólo presenta el estado actual: no acepta ni modifica misiones.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")


static func limpiar(lista: VBoxContainer) -> void:
	if not is_instance_valid(lista):
		return

	for child in lista.get_children():
		child.queue_free()


static func renderizar(lista: VBoxContainer, manager: MissionManagerService) -> void:
	if not is_instance_valid(lista) or not is_instance_valid(manager):
		return

	limpiar(lista)
	lista.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_TARJETAS)
	# El registro general contiene también misiones disponibles/no aceptadas.
	# El panel de la tecla F representa el diario activo del jugador.
	var misiones: Array[Dictionary] = manager.obtener_misiones_activas()
	if misiones.is_empty():
		var vacio := Label.new()
		vacio.text = "Sin misiones"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.add_theme_color_override("font_color", Color(0.72, 0.64, 0.52, 1.0))
		lista.add_child(vacio)
		return

	for mision in misiones:
		var estado_mision: Dictionary = manager.obtener_estado_mision(
			str(mision.get("id", ""))
		)
		var estado := str(estado_mision.get("estado", "disponible"))
		var titulo_texto := str(mision.get("nombre", "Misión"))
		var tarjeta := PanelContainer.new()
		tarjeta.name = "MissionCard"
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.add_child(tarjeta)
		MENU_LAYOUT.aplicar_superficie(tarjeta, "button")
		var margen_tarjeta: MarginContainer = MENU_LAYOUT.crear_margen_interior(
			tarjeta,
			MENU_LAYOUT.MARGEN_PANEL_INTERNO,
			"MissionCardMargin"
		)
		var bloque := VBoxContainer.new()
		bloque.add_theme_constant_override("separation", 4)
		margen_tarjeta.add_child(bloque)
		var encabezado := Label.new()
		var indicador := "✓" if estado == "completada" else "○"
		var estado_texto := "COMPLETADA" if estado == "completada" else ("EN CURSO" if estado == "activa" else "NO INICIADA")
		encabezado.text = indicador + "  " + titulo_texto + "  ·  " + estado_texto
		encabezado.add_theme_color_override(
			"font_color",
			Color(0.82, 0.92, 0.68, 1.0) if estado == "completada" else Color(0.9, 0.79, 0.58, 1.0)
		)
		encabezado.add_theme_font_size_override("font_size", 13)
		bloque.add_child(encabezado)
		var descripcion := str(mision.get("descripcion", "")).strip_edges()
		if not descripcion.is_empty():
			var desc_label := Label.new()
			desc_label.text = descripcion
			desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc_label.add_theme_color_override("font_color", Color(0.70, 0.63, 0.51, 1.0))
			desc_label.add_theme_font_size_override("font_size", 10)
			bloque.add_child(desc_label)
		var objetivos_variant: Variant = estado_mision.get("objetivos", [])
		if objetivos_variant is Array:
			for objetivo_variant in objetivos_variant as Array:
				if not objetivo_variant is Dictionary:
					continue
				var objetivo := objetivo_variant as Dictionary
				var progreso := int(objetivo.get("progreso", 0))
				var requerido := maxi(1, int(objetivo.get("cantidad_requerida", 1)))
				var objetivo_completado := bool(objetivo.get("completado", false))
				var objetivo_indicador := "✓" if objetivo_completado else "•"
				var objetivo_texto := str(objetivo.get("descripcion", "Objetivo"))
				var linea := objetivo_indicador + " " + objetivo_texto
				linea += "  [" + str(progreso) + "/" + str(requerido) + "]"
				var objetivo_label := Label.new()
				objetivo_label.text = linea
				objetivo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				objetivo_label.add_theme_color_override(
					"font_color",
					Color(0.76, 0.88, 0.65, 1.0) if objetivo_completado else Color(0.78, 0.70, 0.57, 1.0)
				)
				objetivo_label.add_theme_font_size_override("font_size", 11)
				bloque.add_child(objetivo_label)
		# Las tarjetas ya usan el rol button; el tema aplica tipografía y estados comunes.
		PIXEL_UI_THEME.apply(tarjeta)
