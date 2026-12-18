extends RefCounted
class_name FurnitureMenuLayout

## Compatibilidad para los menús de muebles. La construcción visual vive en
## MenuLayout para que tiendas, estaciones e inventarios compartan el mismo patrón.

const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")

const MARGEN_PANEL := MENU_LAYOUT.MARGEN_PANEL_INTERNO
const SEPARACION_PANEL := MENU_LAYOUT.SEPARACION_COMPONENTES
const SEPARACION_TARJETAS := MENU_LAYOUT.SEPARACION_TARJETAS
const COLUMNAS_MUEBLES := MENU_LAYOUT.COLUMNAS_CATALOGO_SERVICIO
const TAMANO_TARJETA := MENU_LAYOUT.TAMANO_TARJETA_CATALOGO
const ALTO_ICONO := MENU_LAYOUT.ALTO_ICONO_CATALOGO


static func aplicar_superficie(panel: PanelContainer, rol: String = "floating") -> void:
	MENU_LAYOUT.aplicar_superficie(panel, rol)


static func crear_selector_dos_paneles(
	padre: Control,
	ancho_lista: float = MENU_LAYOUT.ANCHO_LISTA_SERVICIO,
	alto_minimo: float = MENU_LAYOUT.ALTO_SELECTOR_SERVICIO,
	columnas: int = COLUMNAS_MUEBLES
) -> Dictionary:
	return MENU_LAYOUT.crear_selector_dos_paneles(
		padre,
		ancho_lista,
		alto_minimo,
		SEPARACION_PANEL,
		columnas,
		MENU_LAYOUT.ANCHO_DETALLE_SERVICIO,
		"Furniture"
	)


static func crear_boton_mueble(
	textura: Texture2D,
	nombre: String,
	cantidad: int = 0,
	seleccionado: bool = false,
	grupo: ButtonGroup = null,
	tamano: Vector2 = TAMANO_TARJETA
) -> Button:
	return MENU_LAYOUT.crear_boton_catalogo(
		textura,
		nombre,
		cantidad,
		seleccionado,
		grupo,
		tamano
	)


static func crear_superficie_detalle(
	padre: Control,
	tamano_icono: Vector2 = Vector2(108.0, 108.0)
) -> TextureRect:
	return MENU_LAYOUT.crear_superficie_vista_previa(
		padre,
		tamano_icono,
		"FurniturePreviewSurface",
		"FurniturePreview",
		MENU_LAYOUT.MARGEN_VISTA_PREVIA
	)
