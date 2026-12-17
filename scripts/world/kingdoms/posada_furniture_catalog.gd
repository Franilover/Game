extends RefCounted
## Valores compartidos entre la Forja y el inventario de muebles de la Posada.

const COCINA_ID := "cocina"
const COCINA_NOMBRE := "Cocina"
const COCINA_PRECIO := 120
const POSADA_ESTADO_FLAG := "posada_estado"
const CATALOGO_MUEBLES: Array[Dictionary] = [
	{"id": "mesa", "nombre": "Mesa", "precio": 35},
	{"id": "silla", "nombre": "Silla", "precio": 20},
	{"id": "armario", "nombre": "Armario", "precio": 60},
	{"id": "cofre", "nombre": "Cofre", "precio": 100},
	{"id": "escritorio", "nombre": "Escritorio", "precio": 80},
	{"id": COCINA_ID, "nombre": COCINA_NOMBRE, "precio": COCINA_PRECIO}
]


static func obtener_catalogo_muebles() -> Array[Dictionary]:
	return CATALOGO_MUEBLES.duplicate(true)


static func obtener_mueble(mueble_id: String) -> Dictionary:
	for definicion in CATALOGO_MUEBLES:
		if str(definicion.get("id", "")) == mueble_id:
			return definicion.duplicate(true)
	return {}


static func agregar_unidad_cocina(flags: Dictionary) -> void:
	var estado_variant: Variant = flags.get(POSADA_ESTADO_FLAG, {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var muebles_variant: Variant = estado.get("muebles_disponibles", {})
	var muebles: Dictionary = muebles_variant.duplicate(true) if muebles_variant is Dictionary else {}
	muebles[COCINA_ID] = maxi(0, int(muebles.get(COCINA_ID, 0))) + 1
	estado["muebles_disponibles"] = muebles
	flags[POSADA_ESTADO_FLAG] = estado
