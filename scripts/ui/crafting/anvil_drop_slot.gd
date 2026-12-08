extends Button

signal objeto_recibido(datos: Dictionary)

func _ready() -> void:
	custom_minimum_size = Vector2(64, 64)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	text = "Mineral"
	tooltip_text = ""
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand_icon = true
	icon_max_width = 44


func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var arrastre := data as Dictionary
	if str(arrastre.get("tipo", "")) != "inventario_objeto":
		return false
	return arrastre.get("datos", {}) is Dictionary


func _drop_data(_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(_position, data):
		return
	var arrastre := data as Dictionary
	var objeto: Dictionary = (arrastre.get("datos", {}) as Dictionary).duplicate(true)
	objeto_recibido.emit(objeto)


func establecer_mineral(datos: Dictionary) -> void:
	if datos.is_empty():
		icon = null
		text = "Mineral"
		return
	icon = ItemIconResolver.obtener_icono(datos)
	text = ""
