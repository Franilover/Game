extends RefCounted
class_name InvasionCreatureProfiles

## Reglas de comportamiento propias del evento. No alteran el catálogo ni la IA
## ecológica permanente de la especie fuera de una invasión.

const PERFIL_BASE: Dictionary = {
	"ataca_personas": false,
	"roba_comida": false,
	"asusta_habitantes": false,
	"vuela": false,
	"multiplicador_velocidad": 1.0,
	"prioridad_objetivo": "ia_nativa"
}

const PERFILES_POR_NOMBRE: Dictionary = {
	"zlish": {
		"ataca_personas": false,
		"roba_comida": true,
		"asusta_habitantes": true,
		"vuela": false,
		"multiplicador_velocidad": 1.0,
		"prioridad_objetivo": "comida",
		"usar_ia_nativa": true
	},
	"flaxis": {
		"ataca_personas": true,
		"roba_comida": true,
		"asusta_habitantes": true,
		"vuela": true,
		"multiplicador_velocidad": 1.8,
		"prioridad_objetivo": "personas_y_comida"
	}
}


static func normalizar_nombre(nombre: String) -> String:
	return nombre.strip_edges().to_lower()


static func obtener_perfil(nombre: String) -> Dictionary:
	var clave := normalizar_nombre(nombre)
	var perfil: Dictionary = PERFIL_BASE.duplicate(true)
	var especifico: Variant = PERFILES_POR_NOMBRE.get(clave, {})
	if especifico is Dictionary:
		for propiedad in especifico:
			perfil[propiedad] = especifico[propiedad]
	perfil["especie"] = clave
	return perfil


static func puede_atacar_personas(nombre: String) -> bool:
	return bool(obtener_perfil(nombre).get("ataca_personas", false))


static func puede_robar_comida(nombre: String) -> bool:
	return bool(obtener_perfil(nombre).get("roba_comida", false))


static func debe_asustar_habitantes(nombre: String) -> bool:
	return bool(obtener_perfil(nombre).get("asusta_habitantes", false))


static func es_voladora(nombre: String) -> bool:
	return bool(obtener_perfil(nombre).get("vuela", false))


static func obtener_multiplicador_velocidad(nombre: String) -> float:
	return maxf(float(obtener_perfil(nombre).get("multiplicador_velocidad", 1.0)), 0.1)
