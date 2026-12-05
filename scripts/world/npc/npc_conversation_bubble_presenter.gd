extends RefCounted
class_name NPCConversationBubblePresenter

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

var _burbujas: Dictionary = {}

func obtener_burbuja(npc: Creature) -> PanelContainer:
	var clave := npc.get_instance_id()
	var existente := _burbujas.get(clave) as PanelContainer
	if is_instance_valid(existente):
		return existente

	var panel := PanelContainer.new()
	panel.name = "NPCConversationBubble"
	panel.position = Vector2(-94.0, -82.0)
	panel.custom_minimum_size = Vector2(188.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 100
	# Las burbujas ambientales comparten la superficie de botón de la UI.
	# La fuente queda heredada del tema normal del juego (Open Sans), no Pixelgrafia.
	var estilo_boton: StyleBox = PIXEL_UI_THEME.button_surface_style()
	if estilo_boton != null:
		panel.add_theme_stylebox_override("panel", estilo_boton)
	else:
		var estilo_respaldo := StyleBoxFlat.new()
		estilo_respaldo.bg_color = Color("#4B3924")
		estilo_respaldo.border_color = Color("#8A6842")
		estilo_respaldo.set_border_width_all(2)
		estilo_respaldo.set_corner_radius_all(5)
		panel.add_theme_stylebox_override("panel", estilo_respaldo)

	var etiqueta := Label.new()
	etiqueta.name = "Text"
	etiqueta.custom_minimum_size = Vector2(176.0, 0.0)
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", 8)
	etiqueta.add_theme_color_override("font_color", Color("#FFF3D6"))
	etiqueta.add_theme_color_override("font_outline_color", Color("#302014"))
	etiqueta.add_theme_constant_override("outline_size", 2)
	panel.add_child(etiqueta)
	npc.add_child(panel)
	_burbujas[clave] = panel
	return panel


## Mantiene las burbujas dentro del área visible de la cámara.
## Si el NPC está cerca del borde superior, coloca el texto debajo;
## también corrige el eje horizontal y respeta un margen de seguridad.

func ajustar_burbuja_a_pantalla(npc: Creature, panel: PanelContainer, viewport: Viewport) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(panel) or not panel.visible:
		return
	if viewport == null:
		return
	var tamano_viewport := viewport.get_visible_rect().size
	if tamano_viewport.x <= 0.0 or tamano_viewport.y <= 0.0:
		return

	var transformacion_canvas := viewport.get_canvas_transform()
	var posicion_npc_pantalla := transformacion_canvas * npc.global_position
	var tamano_panel := panel.get_combined_minimum_size()
	if panel.size.x > 0.0:
		tamano_panel.x = maxf(tamano_panel.x, panel.size.x)
	if panel.size.y > 0.0:
		tamano_panel.y = maxf(tamano_panel.y, panel.size.y)
	tamano_panel.x = minf(tamano_panel.x, tamano_viewport.x - 16.0)
	tamano_panel.y = minf(tamano_panel.y, tamano_viewport.y - 16.0)

	const MARGEN_SEGURIDAD := 8.0
	const SEPARACION_NPC := 18.0
	var max_x := maxf(MARGEN_SEGURIDAD, tamano_viewport.x - tamano_panel.x - MARGEN_SEGURIDAD)
	var x_pantalla := clampf(
		posicion_npc_pantalla.x - tamano_panel.x * 0.5,
		MARGEN_SEGURIDAD,
		max_x
	)
	var y_pantalla := posicion_npc_pantalla.y - tamano_panel.y - SEPARACION_NPC
	if y_pantalla < MARGEN_SEGURIDAD:
		y_pantalla = posicion_npc_pantalla.y + SEPARACION_NPC
	var max_y := maxf(MARGEN_SEGURIDAD, tamano_viewport.y - tamano_panel.y - MARGEN_SEGURIDAD)
	y_pantalla = clampf(y_pantalla, MARGEN_SEGURIDAD, max_y)

	var origen_mundo := transformacion_canvas.affine_inverse() * Vector2(x_pantalla, y_pantalla)
	panel.position = npc.to_local(origen_mundo)


## Después de cada acontecimiento, los participantes realizan una acción
## breve relacionada con lo que acaban de hablar.

func ocultar_burbujas() -> void:
	for burbuja_variant in _burbujas.values():
		var burbuja := burbuja_variant as PanelContainer
		if is_instance_valid(burbuja):
			burbuja.visible = false


## Programa un encuentro recurrente únicamente cuando la conversación
## original lo propuso explícitamente.