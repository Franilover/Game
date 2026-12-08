extends RefCounted
class_name DomainSkillTreeEffectService

## Efectos de habilidades con integración real a sistemas propietarios.
## Añadir un tipo aquí requiere también contrato de regresión y una ruta de consumo.

const FLAG_KEY := "habilidades_efectos_v1"
const EFECTO_DESBLOQUEAR_RECETA := "desbloquear_receta"


static func puede_aplicar(nodo: Dictionary) -> bool:
	var tipo := str(nodo.get("efecto_tipo", "")).strip_edges()
	var referencia := str(nodo.get("efecto_referencia", "")).strip_edges()
	match tipo:
		EFECTO_DESBLOQUEAR_RECETA:
			return not referencia.is_empty()
		_:
			return false


static func aplicar(flags: Dictionary, nodo: Dictionary) -> Dictionary:
	if not puede_aplicar(nodo):
		return {"ok": false, "cambiado": false, "motivo": "efecto_no_implementado"}
	var tipo := str(nodo.get("efecto_tipo", "")).strip_edges()
	var referencia := str(nodo.get("efecto_referencia", "")).strip_edges()
	match tipo:
		EFECTO_DESBLOQUEAR_RECETA:
			var raiz_variant: Variant = flags.get(FLAG_KEY, {})
			var raiz: Dictionary = (raiz_variant as Dictionary).duplicate(true) if raiz_variant is Dictionary else {}
			var recetas_variant: Variant = raiz.get("recetas", {})
			var recetas: Dictionary = (recetas_variant as Dictionary).duplicate(true) if recetas_variant is Dictionary else {}
			var ya_habilitada := bool(recetas.get(referencia, false))
			recetas[referencia] = true
			raiz["version"] = 1
			raiz["recetas"] = recetas
			flags[FLAG_KEY] = raiz
			return {"ok": true, "cambiado": not ya_habilitada, "efecto": tipo, "referencia": referencia}
	return {"ok": false, "cambiado": false, "motivo": "efecto_no_implementado"}


static func esta_receta_desbloqueada(flags: Dictionary, receta_id: String) -> bool:
	var id := receta_id.strip_edges()
	if id.is_empty():
		return false
	var raiz_variant: Variant = flags.get(FLAG_KEY, {})
	if not raiz_variant is Dictionary:
		return false
	var recetas_variant: Variant = (raiz_variant as Dictionary).get("recetas", {})
	if not recetas_variant is Dictionary:
		return false
	return bool((recetas_variant as Dictionary).get(id, false))


## Sólo bloquea recetas que declaran explícitamente el requisito.
## Las recetas existentes siguen disponibles sin modificar sus datos.
static func receta_disponible(receta: Dictionary, flags: Dictionary) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	if not bool(propiedades.get("requiere_habilidad", false)):
		return true
	var receta_id := str(receta.get("id", receta.get("receta_id", ""))).strip_edges()
	return esta_receta_desbloqueada(flags, receta_id)


static func obtener_descripcion_efecto(nodo: Dictionary) -> String:
	match str(nodo.get("efecto_tipo", "")).strip_edges():
		EFECTO_DESBLOQUEAR_RECETA:
			return "Desbloquea una receta concreta del catálogo."
		_:
			return "Efecto todavía no integrado al juego."
