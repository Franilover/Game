extends Button

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")

signal objeto_recibido(datos: Dictionary)

func _ready() -> void:
	PIXEL_UI_THEME.apply(self, false)
	custom_minimum_size = Vector2(64, 64)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	text = "Mineral"
	tooltip_text = ""
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand_icon = true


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
	establecer_objeto(datos, "Mineral")


func establecer_objeto(datos: Dictionary, texto_vacio: String = "Objeto") -> void:
	if datos.is_empty():
		icon = null
		text = texto_vacio
		return
	icon = ITEM_ICON_RESOLVER.obtener_icono(datos)
	text = ""
