extends RefCounted
## Catálogo canónico de muebles que la Carpintería fabrica para la Posada.

const COCINA_ID := "cocina"
const COCINA_MADERA := 8

const CATALOGO_MUEBLES: Array[Dictionary] = [
	{"id": "silla", "nombre": "Silla", "madera": 2},
	{"id": "mesa", "nombre": "Mesa", "madera": 3},
	{"id": "cofre", "nombre": "Cofre", "madera": 4},
	{"id": "armario", "nombre": "Armario", "madera": 6},
	{"id": "escritorio", "nombre": "Escritorio", "madera": 5},
	{"id": COCINA_ID, "nombre": "Cocina", "madera": COCINA_MADERA}
]


static func obtener_catalogo_muebles() -> Array[Dictionary]:
	return CATALOGO_MUEBLES.duplicate(true)


static func obtener_mueble(mueble_id: String) -> Dictionary:
	for definicion in CATALOGO_MUEBLES:
		if str(definicion.get("id", "")) == mueble_id:
			return definicion.duplicate(true)
	return {}
