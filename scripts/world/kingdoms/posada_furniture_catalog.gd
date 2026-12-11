extends RefCounted
## Valores compartidos entre la Forja y el inventario de muebles de la Posada.

const COCINA_ID := "cocina"
const COCINA_NOMBRE := "Cocina"
const COCINA_PRECIO := 120
const POSADA_ESTADO_FLAG := "posada_estado"



static func agregar_unidad_cocina(flags: Dictionary) -> void:
	var estado_variant: Variant = flags.get(POSADA_ESTADO_FLAG, {})
	var estado: Dictionary = estado_variant.duplicate(true) if estado_variant is Dictionary else {}
	var muebles_variant: Variant = estado.get("muebles_disponibles", {})
	var muebles: Dictionary = muebles_variant.duplicate(true) if muebles_variant is Dictionary else {}
	muebles[COCINA_ID] = maxi(0, int(muebles.get(COCINA_ID, 0))) + 1
	estado["muebles_disponibles"] = muebles
	flags[POSADA_ESTADO_FLAG] = estado
