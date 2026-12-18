extends RefCounted
class_name GarliaShopLayout

## Estructura visual común para todas las tiendas.
## La lógica de catálogo y transacciones permanece en cada comerciante.

const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")


static func crear_encabezado_general(
	padre: Control,
	titulo_texto: String,
	saldo_texto: String,
	accion_cerrar: Callable,
	accion_hablar: Callable = Callable()
) -> Dictionary:
	var encabezado := HBoxContainer.new()
	encabezado.name = "ShopHeader"
	encabezado.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	padre.add_child(encabezado)

	var izquierda := HBoxContainer.new()
	izquierda.name = "ShopHeaderLeft"
	izquierda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izquierda.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	encabezado.add_child(izquierda)

	var titulo := Label.new()
	titulo.name = "ShopTitle"
	titulo.text = titulo_texto
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.add_theme_font_size_override("font_size", 16)
	izquierda.add_child(titulo)

	var hablar: Button
	if accion_hablar.is_valid():
		hablar = Button.new()
		hablar.name = "ShopTalkButton"
		hablar.text = "…"
		hablar.custom_minimum_size = Vector2(32.0, 32.0)
		hablar.pressed.connect(accion_hablar)
		izquierda.add_child(hablar)
		PIXEL_UI_THEME.apply(hablar, false)

	var derecha := HBoxContainer.new()
	derecha.name = "ShopHeaderRight"
	derecha.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPONENTES)
	encabezado.add_child(derecha)

	var saldo_panel := PanelContainer.new()
	saldo_panel.name = "ShopBalancePanel"
	saldo_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	MENU_LAYOUT.aplicar_superficie(saldo_panel, "button")
	derecha.add_child(saldo_panel)
	var saldo_margen := MENU_LAYOUT.crear_margen_interior(
		saldo_panel, MENU_LAYOUT.MARGEN_PANEL_INTERNO, "ShopBalanceMargin"
	)
	var saldo := Label.new()
	saldo.name = "ShopBalance"
	saldo.text = saldo_texto
	saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	saldo.add_theme_color_override("font_color", Color("#E8C98F"))
	saldo_margen.add_child(saldo)
	PIXEL_UI_THEME.apply(saldo_panel, false)

	var cerrar := Button.new()
	cerrar.name = "ShopCloseButton"
	MENU_LAYOUT.configurar_boton_cerrar(cerrar, accion_cerrar, Vector2(32.0, 32.0))
	derecha.add_child(cerrar)
	return {"title": titulo, "balance": saldo, "balance_panel": saldo_panel, "close": cerrar, "talk": hablar}


# Alias de compatibilidad para las tiendas existentes.
static func crear_encabezado(
	padre: Control,
	titulo_texto: String,
	saldo_texto: String,
	accion_cerrar: Callable,
	accion_hablar: Callable = Callable()
) -> Dictionary:
	return crear_encabezado_general(
		padre,
		titulo_texto,
		saldo_texto,
		accion_cerrar,
		accion_hablar
	)


static func crear_cuerpo(
	padre: Control,
	prefijo: String = "Shop",
	ancho_lista: float = MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
	alto: float = MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
	columnas: int = MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO,
	ancho_detalle: float = MENU_LAYOUT.ANCHO_DETALLE_SERVICIO
) -> Dictionary:
	return MENU_LAYOUT.crear_selector_dos_paneles(
		padre,
		ancho_lista,
		alto,
		MENU_LAYOUT.SEPARACION_COMPONENTES,
		columnas,
		ancho_detalle,
		prefijo
	)
