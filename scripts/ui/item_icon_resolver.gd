extends RefCounted
class_name ItemIconResolver


const ITEMS_ASSET_ROOT: String = "res://assets/art/items"
const PROPS_ASSET_ROOT: String = "res://assets/art/props"
const FURNITURE_ASSET_ROOT: String = "res://assets/art/kingdom/Torres/Edificios/Muebles"
const SHARED_ASSET_LIBRARY: Script = preload("res://scripts/shared/assets/shared_asset_library.gd")

const EXTENSIONES_IMAGEN: Array[String] = [
	"png",
	"webp",
	"jpg",
	"jpeg"
]

# Referencias explícitas para que Godot incluya estos recursos en el PCK/APK.
# Los archivos que solo se descubren con DirAccess pueden quedar fuera de una exportación.
const TEXTURAS_INCLUIDAS: Array[Texture2D] = [
	preload("res://assets/art/items/Caña de Pescar.png"),
	preload("res://assets/art/items/Arco Aoris.png"),
	preload("res://assets/art/items/Arco Hierro.png"),
	preload("res://assets/art/items/Azada Hierro.png"),
	preload("res://assets/art/items/Espada de Hierro.png"),
	preload("res://assets/art/items/Flecha de Hierro.png"),
	preload("res://assets/art/items/Hacha de Hierro.png"),
	preload("res://assets/art/items/Hacha de Madera.png"),
	preload("res://assets/art/items/Hacha de Piedra.png"),
	preload("res://assets/art/items/Pala de Hierro.png"),
	preload("res://assets/art/items/Pico de Hierro.png"),
	preload("res://assets/art/items/Arco Madera.png"),
	preload("res://assets/art/items/Carta Aoris.png"),
	preload("res://assets/art/items/Casco Aoris.png"),
	preload("res://assets/art/items/Espada Aoris.png"),
	preload("res://assets/art/items/Espada Hemocongelante.png"),
	preload("res://assets/art/items/Espada de Feliros.png"),
	preload("res://assets/art/items/Espada de Topacio.png"),
	preload("res://assets/art/items/Pechera Aoris.png"),
	preload("res://assets/art/items/Botas de Aoris.png"),
	preload("res://assets/art/items/Botas de Hierro.png"),
	preload("res://assets/art/items/Escudo.png"),
	preload("res://assets/art/items/Espada de Madera.png"),
	preload("res://assets/art/items/Espada de Piedra.png"),
	preload("res://assets/art/items/Flecha de Madera.png"),
	preload("res://assets/art/items/Minerales/Mineral Hierro.png"),
	preload("res://assets/art/items/Minerales/Mineral Cobre.png"),
	preload("res://assets/art/items/Minerales/Mineral Carbon.png"),
	preload("res://assets/art/items/Minerales/Lingote Hierro.png"),
	preload("res://assets/art/items/Minerales/LingoteCobre.png"),
	preload("res://assets/art/items/Herramientas/Crisol.png"),
	preload("res://assets/art/items/Herramientas/Fuelle.png"),
	preload("res://assets/art/items/Herramientas/Martillo Forja.png"),
	preload("res://assets/art/items/Herramientas/Tenazas.png"),
	preload("res://assets/art/items/Herramientas/Punta Azada de Hierro.png"),
	preload("res://assets/art/items/Herramientas/Punta Espada de Hierro.png"),
	preload("res://assets/art/items/Herramientas/Punta Hacha de Hierro.png"),
	preload("res://assets/art/items/Herramientas/Punta Pala de Hierro.png"),
	preload("res://assets/art/items/Herramientas/Punta Pico de Hierro.png"),
	preload("res://assets/art/items/Madera.png"),
	preload("res://assets/art/items/Manzana.png"),
	preload("res://assets/art/items/Extracto Vegetal.png"),
	preload("res://assets/art/items/Pan.png"),
	preload("res://assets/art/items/Harina.png"),
	preload("res://assets/art/items/Trigo.png"),
	preload("res://assets/art/items/Semillas Trigo.png"),
	preload("res://assets/art/items/Petalo.png"),
	preload("res://assets/art/items/Semillas Flor Azul.png"),
	preload("res://assets/art/items/Semillas Flor Morada.png"),
	preload("res://assets/art/items/Semillas Flor Verde.png"),
	preload("res://assets/art/items/Semillas.png"),
	preload("res://assets/art/items/Azada Madera.png"),
	preload("res://assets/art/items/Azada Piedra.png"),
	preload("res://assets/art/items/Pala de Madera.png"),
	preload("res://assets/art/items/Pala de Piedra.png"),
	preload("res://assets/art/items/Pico de Madera.png"),
	preload("res://assets/art/items/Pico de Piedra.png"),
	preload("res://assets/art/items/Pluma Aoris.png"),
	preload("res://assets/art/items/regadera.png"),
	preload("res://assets/art/items/regadera llena.png"),
	preload("res://assets/art/items/regadera casi llena.png"),
	preload("res://assets/art/items/regadera media.png"),
	preload("res://assets/art/items/regadera casi vacia.png"),
	preload("res://assets/art/items/regadera vacia.png"),
	preload("res://assets/art/props/Arbusto Mediano.png"),
	preload("res://assets/art/props/Arbusto Pequeño.png"),
	preload("res://assets/art/props/Flor Azul.png"),
	preload("res://assets/art/props/Flor Morada.png"),
	preload("res://assets/art/props/Flor Verdel.png"),
	preload("res://assets/art/props/Piedra Grande.png"),
	preload("res://assets/art/props/Piedra Mediana.png"),
	preload("res://assets/art/props/Piedra Pequeña.png"),
	preload("res://assets/art/props/Árbol.png"),
	preload("res://assets/art/props/Fungi/Hongo_Marron_Mediano.png"),
	preload("res://assets/art/props/Fungi/Hongo_Luminoso_Mediano.png"),
	preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Silla.png"),
	preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa.png"),
	preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cofre.png"),
	preload("res://assets/art/kingdom/Torres/Edificios/Muebles/armario.png")
]


# Sprites subidos recientemente. Se cargan si están presentes en el proyecto;
# export_presets.cfg usa all_resources, por lo que también entran al PCK/APK.
const TEXTURAS_ADICIONALES_RUTAS: Array[String] = [
	"res://assets/art/items/Ampolla de Eterium.png",
	"res://assets/art/items/Cerveza.png",
	"res://assets/art/items/Guiso de Hongos.png",
	"res://assets/art/items/Infusion de Petalos.png",
	"res://assets/art/items/Pastel de Manzana.png",
	"res://assets/art/items/Tónico vigorizante.png",
	"res://assets/art/items/Ungüento cicatrizante.png",
	"res://assets/art/items/Vino.png"
]


static var _indice_listo: bool = false
static var _rutas_por_nombre: Dictionary = {}
static var _nombres_sin_icono: Dictionary = {}
static var _entradas: Array[Dictionary] = []
static var _regex_tokens: RegEx = RegEx.new()
static var _regex_tokens_compilado: bool = false


static func obtener_icono(
	datos: Dictionary
) -> Texture2D:
	if datos.is_empty():
		return null

	var icono: Variant = datos.get(
		"icono",
		null
	)

	if icono is Texture2D:
		return icono

	var ruta_icono_estado := str(datos.get("icono_ruta", "")).strip_edges()
	if not ruta_icono_estado.is_empty():
		var textura_estado := _cargar_textura(ruta_icono_estado)
		if textura_estado != null:
			return textura_estado
	# Los recursos naturales pueden declarar su arte directamente desde
	# props_game. El panel de administración reutiliza esa misma ruta canónica.
	var asset_path := str(datos.get("asset_path", "")).strip_edges()
	if not asset_path.is_empty():
		var textura_asset := _cargar_textura(asset_path)
		if textura_asset != null:
			return textura_asset

	# Los ejemplares únicos conservan el sprite del objeto base aunque
	# tengan un nombre visible distinto (p. ej. "Carta Aoris de Elian").
	var nombre := str(
		datos.get(
			"nombre_sprite",
			datos.get("nombre", "")
		)
	).strip_edges()

	if nombre.is_empty():
		return null

	_asegurar_indice()

	var clave := _normalizar_nombre(nombre)

	# Los dos recursos de hongo usan el arte mediano existente como icono
	# representativo en el catálogo; las seis variantes siguen reservadas
	# para la colocación ambiental en el bosque.
	if clave in ["hongomarron", "guisodehongos"]:
		return _cargar_textura(PROPS_ASSET_ROOT.path_join("Fungi/Hongo_Marron_Mediano.png"))
	if clave == "hongoluminoso":
		return _cargar_textura(PROPS_ASSET_ROOT.path_join("Fungi/Hongo_Luminoso_Mediano.png"))

	var ruta_alias := ruta_sprite_canonica(nombre)
	if not ruta_alias.is_empty():
		_rutas_por_nombre[clave] = ruta_alias
		return _cargar_textura(ruta_alias)
	if clave == "florverde":
		var ruta_flor_verde := PROPS_ASSET_ROOT.path_join("Flor Verdel.png")
		_rutas_por_nombre[clave] = ruta_flor_verde
		return _cargar_textura(ruta_flor_verde)

	if alias_sprite.has(clave):
		var ruta_alias := ITEMS_ASSET_ROOT.path_join(str(alias_sprite[clave]))
		_rutas_por_nombre[clave] = ruta_alias
		return _cargar_textura(ruta_alias)

	if _rutas_por_nombre.has(clave):
		return _cargar_textura(str(_rutas_por_nombre[clave]))

	if _nombres_sin_icono.has(clave):
		return null

	# Sólo se aceptan coincidencias exactas o alias declarados arriba.
	# Una similitud de palabras puede asignar el sprite de otro objeto (p. ej. hebillas).

	_nombres_sin_icono[clave] = true
	return null


static func ruta_sprite_canonica(nombre: String) -> String:
	var clave := _normalizar_nombre(nombre)
	var alias_sprite := {
		"hongomarron": "Hongo_Marron_Mediano.png",
		"hongoluminoso": "Hongo_Luminoso_Mediano.png",
		"semillasdeflorazul": "Semillas Flor Azul.png",
		"semillasdeflormorada": "Semillas Flor Morada.png",
		"semillasdeflorverde": "Semillas Flor Verde.png",
		"semillasdetrigo": "Semillas Trigo.png",
		"petalossecos": "Petalo.png",
		"guisodehongos": "Guiso de Hongos.png",
		"pasteldemanzana": "Pastel de Manzana.png",
		"infusiondepetalos": "Infusion de Petalos.png",
		"tonicovigorizante": "Tónico vigorizante.png",
		"unguentocicatrizante": "Ungüento cicatrizante.png",
		"ampolladeeterium": "Ampolla de Eterium.png",
		"cerveza": "Cerveza.png",
		"vino": "Vino.png",
		"botasaoris": "Botas de Aoris.png",
		"botasdeaoris": "Botas de Aoris.png",
		"cartasaoris": "Carta Aoris.png",
		"espadatopacio": "Espada de Topacio.png",
		"regadera": "regadera llena.png",
		# Cada herramienta y arma utiliza su ilustración propia del catálogo.
		"azadademadera": "Azada Madera.png",
		"azadadepiedra": "Azada Piedra.png",
		"arcodemadera": "Arco Madera.png",
		"arcodehierro": "Arco Hierro.png",
		"azadadehierro": "Azada Hierro.png",
		# Minerales y lingotes del proceso metalúrgico.
		"mineraldehierro": "Minerales/Mineral Hierro.png",
		"mineralhierro": "Minerales/Mineral Hierro.png",
		"mineraldecobre": "Minerales/Mineral Cobre.png",
		"mineralcobre": "Minerales/Mineral Cobre.png",
		"mineraldecarbon": "Minerales/Mineral Carbon.png",
		"mineralcarbon": "Minerales/Mineral Carbon.png",
		"lingotedehierro": "Minerales/Lingote Hierro.png",
		"lingotehierro": "Minerales/Lingote Hierro.png",
		"lingotedecobre": "Minerales/LingoteCobre.png",
		"lingotecobre": "Minerales/LingoteCobre.png",
		# Piezas que se trabajan en el yunque.
		"puntadeazadadehierro": "Herramientas/Punta Azada de Hierro.png",
		"puntadeespadadehierro": "Herramientas/Punta Espada de Hierro.png",
		"puntadehachadehierro": "Herramientas/Punta Hacha de Hierro.png",
		"puntadepaladehierro": "Herramientas/Punta Pala de Hierro.png",
		"puntadepicodehierro": "Herramientas/Punta Pico de Hierro.png",
		# Útiles de trabajo de la forja.
		"crisol": "Herramientas/Crisol.png",
		"fuelle": "Herramientas/Fuelle.png",
		"martillodeforja": "Herramientas/Martillo Forja.png",
		"tenazas": "Herramientas/Tenazas.png"
	}
	if not alias_sprite.has(clave):
		return ""
	return ITEMS_ASSET_ROOT.path_join(str(alias_sprite[clave]))


static func tiene_icono(datos: Dictionary) -> bool:
	return obtener_icono(datos) != null


static func _asegurar_indice() -> void:
	if _indice_listo:
		return

	_indice_listo = true

	_rutas_por_nombre.clear()
	_nombres_sin_icono.clear()
	_entradas.clear()

	# El manifiesto funciona también en APK/PCK, sin depender del listado del FS.
	for textura in TEXTURAS_INCLUIDAS:
		_indexar_textura_incluida(textura)
	for ruta_adicional in TEXTURAS_ADICIONALES_RUTAS:
		var textura_adicional := _cargar_textura(ruta_adicional)
		if textura_adicional != null:
			_indexar_textura_incluida(textura_adicional)

	_indexar_directorio(
		ITEMS_ASSET_ROOT
	)
	# Los props recolectables conservan su arte original del mundo.
	# Si no existe un icono específico en items/, usamos el PNG del prop.
	_indexar_directorio(
		PROPS_ASSET_ROOT
	)
	_indexar_directorio(
		FURNITURE_ASSET_ROOT
	)


static func _indexar_textura_incluida(textura: Texture2D) -> void:
	if textura == null:
		return

	var ruta := textura.resource_path
	if ruta.is_empty():
		return

	var nombre_sin_extension := ruta.get_file().get_basename()
	var clave := _normalizar_nombre(nombre_sin_extension)
	if clave.is_empty():
		return

	if not _rutas_por_nombre.has(clave):
		_rutas_por_nombre[clave] = ruta

	_entradas.append({
		"nombre": nombre_sin_extension,
		"ruta": ruta,
		"tokens": _normalizar_tokens(nombre_sin_extension)
	})


static func _indexar_directorio(
	ruta: String
) -> void:
	var directorio := DirAccess.open(
		ruta
	)

	if directorio == null:
		return

	directorio.list_dir_begin()

	while true:
		var nombre_archivo := directorio.get_next()

		if nombre_archivo.is_empty():
			break

		var ruta_completa := ruta.path_join(
			nombre_archivo
		)

		if directorio.current_is_dir():
			_indexar_directorio(
				ruta_completa
			)
			continue

		if not _es_imagen(
			nombre_archivo
		):
			continue

		var nombre_sin_extension := (
			nombre_archivo.get_basename()
		)

		var clave := _normalizar_nombre(
			nombre_sin_extension
		)

		if clave.is_empty():
			continue

		if not _rutas_por_nombre.has(clave):
			_rutas_por_nombre[clave] = ruta_completa

		_entradas.append({
			"nombre": nombre_sin_extension,
			"ruta": ruta_completa,
			"tokens": _normalizar_tokens(
				nombre_sin_extension
			)
		})

	directorio.list_dir_end()


static func _es_imagen(
	nombre_archivo: String
) -> bool:
	return EXTENSIONES_IMAGEN.has(
		nombre_archivo.get_extension().to_lower()
	)


static func _cargar_textura(ruta: String) -> Texture2D:
	return SHARED_ASSET_LIBRARY.textura(ruta)

static func _normalizar_nombre(
	nombre: String
) -> String:
	var tokens := _normalizar_tokens(
		nombre
	)

	var resultado := ""

	for token in tokens:
		resultado += token

	return resultado


static func _normalizar_tokens(
	nombre: String
) -> Array[String]:
	var texto := nombre.to_lower()

	texto = texto.replace("á", "a")
	texto = texto.replace("é", "e")
	texto = texto.replace("í", "i")
	texto = texto.replace("ó", "o")
	texto = texto.replace("ú", "u")
	texto = texto.replace("ü", "u")
	texto = texto.replace("ñ", "n")

	if not _regex_tokens_compilado:
		var error_regex := _regex_tokens.compile("[^a-z0-9]+")
		if error_regex != OK:
			return []
		_regex_tokens_compilado = true

	texto = _regex_tokens.sub(
		texto,
		" ",
		true
	).strip_edges()

	var partes := texto.split(
		" ",
		false
	)

	var resultado: Array[String] = []

	for parte in partes:
		if not parte.is_empty():
			resultado.append(parte)

	return resultado


static func _nombres_compatibles(
	tokens_a: Array[String],
	tokens_b: Array[String]
) -> bool:
	if tokens_a.size() != tokens_b.size():
		return false

	var diferencias: int = 0

	for i in range(tokens_a.size()):
		var a := tokens_a[i]
		var b := tokens_b[i]

		if a == b:
			continue

		if _es_singular_plural(
			a,
			b
		):
			diferencias += 1
			continue

		return false

	return diferencias <= 1


static func _es_singular_plural(
	a: String,
	b: String
) -> bool:
	if a == b:
		return false

	if a.length() > 3 and a.ends_with("es"):
		var singular_a := a.substr(
			0,
			a.length() - 2
		)

		if singular_a == b:
			return true

	if b.length() > 3 and b.ends_with("es"):
		var singular_b := b.substr(
			0,
			b.length() - 2
		)

		if singular_b == a:
			return true

	if a.length() > 2 and a.ends_with("s"):
		var singular_a := a.substr(
			0,
			a.length() - 1
		)

		if singular_a == b:
			return true

	if b.length() > 2 and b.ends_with("s"):
		var singular_b := b.substr(
			0,
			b.length() - 1
		)

		if singular_b == a:
			return true

	return false
