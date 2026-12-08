extends Control
class_name DomainSkillTreePanel

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")


func _ready() -> void:
	_construir_interfaz()


func _construir_interfaz() -> void:
	for hijo in get_children():
		hijo.queue_free()

	var centrado := CenterContainer.new()
	centrado.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centrado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centrado.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(centrado)

	var mensaje := Label.new()
	mensaje.text = "Pestaña en proceso :P"
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensaje.add_theme_font_size_override("font_size", 13)
	mensaje.add_theme_color_override("font_color", Color(0.88, 0.82, 0.7, 1))
	centrado.add_child(mensaje)

	PIXEL_UI_THEME.apply(self, false)


# Se conserva esta interfaz para que el panel pueda volver a conectarse al
# catálogo cuando la pestaña esté terminada. Por ahora no muestra datos parciales.
func actualizar() -> void:
	pass


func configurar_catalogo(_nodos: Array) -> void:
	pass
