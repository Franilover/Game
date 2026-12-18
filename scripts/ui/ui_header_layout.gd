extends RefCounted
class_name GarliaUIHeaderLayout

## Encabezado común para interfaces modales y servicios.
## Orden fijo: título a la izquierda, saldo a la derecha y cierre al extremo derecho.

const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const HEADER_SCENE: PackedScene = preload("res://scenes/ui/components/shop_header.tscn")


static func crear_encabezado(
	padre: Control,
	titulo_texto: String,
	saldo_texto: String,
	accion_cerrar: Callable,
	accion_hablar: Callable = Callable()
) -> Dictionary:
	if not is_instance_valid(padre):
		return {}

	var encabezado := HEADER_SCENE.instantiate() as HBoxContainer
	if not is_instance_valid(encabezado):
		push_error("GarliaUIHeaderLayout: no se pudo instanciar la plantilla.")
		return {}
	padre.add_child(encabezado)

	var titulo_panel := encabezado.get_node("ShopHeaderLeft/ShopTitlePanel") as PanelContainer
	var titulo := encabezado.get_node("ShopHeaderLeft/ShopTitlePanel/ShopTitleMargin/ShopTitle") as Label
	var hablar := encabezado.get_node("ShopHeaderLeft/ShopTalkButton") as Button
	var saldo_panel := encabezado.get_node("ShopHeaderRight/ShopBalancePanel") as PanelContainer
	var saldo := encabezado.get_node("ShopHeaderRight/ShopBalancePanel/ShopBalanceMargin/ShopBalance") as Label
	var cerrar := encabezado.get_node("ShopHeaderRight/ShopCloseButton") as Button

	titulo.text = titulo_texto
	saldo.text = saldo_texto

	hablar.visible = accion_hablar.is_valid()
	if hablar.visible and not hablar.pressed.is_connected(accion_hablar):
		hablar.pressed.connect(accion_hablar)
	if hablar.visible:
		PIXEL_UI_THEME.apply(hablar, false)

	MENU_LAYOUT.aplicar_superficie(titulo_panel, "button")
	PIXEL_UI_THEME.apply(titulo_panel, false)
	MENU_LAYOUT.aplicar_superficie(saldo_panel, "button")
	PIXEL_UI_THEME.apply(saldo_panel, false)
	MENU_LAYOUT.configurar_boton_cerrar(cerrar, accion_cerrar, Vector2(36.0, 36.0))

	return {
		"title": titulo,
		"title_panel": titulo_panel,
		"balance": saldo,
		"balance_panel": saldo_panel,
		"close": cerrar,
		"talk": hablar
	}
