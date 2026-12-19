extends RefCounted
class_name GarliaShopLayout

## Estructura visual común para todas las tiendas.
## La lógica de catálogo y transacciones permanece en cada comerciante.

const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const UI_HEADER_LAYOUT = preload("res://scripts/ui/ui_header_layout.gd")

const COLUMNAS_CATALOGO := 2
const ESPACIOS_CATALOGO := 4


static func crear_encabezado_general(
	padre: Control,
	titulo_texto: String,
	saldo_texto: String,
	accion_cerrar: Callable,
	accion_hablar: Callable = Callable()
) -> Dictionary:
	return UI_HEADER_LAYOUT.crear_encabezado(
		padre, titulo_texto, saldo_texto, accion_cerrar, accion_hablar
	)


# Alias de compatibilidad para las tiendas existentes.
static func crear_encabezado(
	padre: Control,
	titulo_texto: String,
	saldo_texto: String,
	accion_cerrar: Callable,
	accion_hablar: Callable = Callable()
) -> Dictionary:
	return crear_encabezado_general(
		padre, titulo_texto, saldo_texto, accion_cerrar, accion_hablar
	)


static func crear_cuerpo(
	padre: Control,
	prefijo: String = "Shop",
	ancho_lista: float = MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
	alto: float = MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
	columnas: int = COLUMNAS_CATALOGO,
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


static func rellenar_espacios_catalogo(rejilla: GridContainer) -> void:
	MENU_LAYOUT.rellenar_huecos_catalogo(
		rejilla,
		ESPACIOS_CATALOGO,
		"ShopSlotPlaceholder"
	)
