extends RefCounted
class_name DomainSkillTreeStateService

## Estado local de aprendizaje. Las definiciones de nodos siempre llegan del catálogo.
## Este servicio no crea nodos ni ejecuta efectos de gameplay.

const FLAG_KEY := "habilidades_dominios_v1"
const EVALUATOR := preload("res://scripts/gameplay/progression/domain_skill_tree_evaluator.gd")
const EFFECTS := preload("res://scripts/gameplay/progression/domain_skill_tree_effect_service.gd")


static func obtener_aprendidos(flags: Dictionary) -> Dictionary:
	var raiz_variant: Variant = flags.get(FLAG_KEY, {})
	if not raiz_variant is Dictionary:
		return {}
	var aprendidos_variant: Variant = (raiz_variant as Dictionary).get("aprendidos", {})
	if not aprendidos_variant is Dictionary:
		return {}
	var resultado: Dictionary = {}
	for id_variant in (aprendidos_variant as Dictionary).keys():
		var nodo_id := str(id_variant).strip_edges()
		if nodo_id.is_empty():
			continue
		var registro_variant: Variant = (aprendidos_variant as Dictionary).get(id_variant, {})
		if registro_variant is Dictionary:
			resultado[nodo_id] = true
	return resultado


static func obtener_registros(flags: Dictionary) -> Dictionary:
	var raiz_variant: Variant = flags.get(FLAG_KEY, {})
	if not raiz_variant is Dictionary:
		return {}
	var aprendidos_variant: Variant = (raiz_variant as Dictionary).get("aprendidos", {})
	if not aprendidos_variant is Dictionary:
		return {}
	return (aprendidos_variant as Dictionary).duplicate(true)


static func evaluar(nodos: Array, evidencias: Dictionary, flags: Dictionary) -> Array[Dictionary]:
	return EVALUATOR.evaluar(nodos, evidencias, obtener_aprendidos(flags))


static func aprender(
	flags: Dictionary,
	nodos: Array,
	nodo_id: String,
	evidencias: Dictionary,
	contexto_aprendizaje: Dictionary = {}
) -> Dictionary:
	var id := nodo_id.strip_edges()
	if id.is_empty():
		return {"ok": false, "motivo": "nodo_sin_identidad"}
	var nodo_en_catalogo: Dictionary = {}
	for nodo_variant in nodos:
		if nodo_variant is Dictionary and str((nodo_variant as Dictionary).get("id", "")).strip_edges() == id:
			nodo_en_catalogo = nodo_variant as Dictionary
			break
	if nodo_en_catalogo.is_empty():
		return {"ok": false, "motivo": "nodo_no_en_catalogo"}
	if not EFFECTS.puede_aplicar(nodo_en_catalogo):
		return {"ok": false, "motivo": "efecto_no_implementado"}
	var fuente_variant: Variant = nodo_en_catalogo.get("fuente_aprendizaje", {})
	if fuente_variant is Dictionary and not (fuente_variant as Dictionary).is_empty():
		var fuente := fuente_variant as Dictionary
		var tipo_fuente := str(fuente.get("tipo", "")).strip_edges()
		var referencia_fuente := str(fuente.get("referencia", "")).strip_edges()
		if tipo_fuente.is_empty() or referencia_fuente.is_empty():
			return {"ok": false, "motivo": "fuente_catalogo_invalida"}
		if str(contexto_aprendizaje.get("tipo", "")).strip_edges() != tipo_fuente or str(contexto_aprendizaje.get("referencia", "")).strip_edges() != referencia_fuente:
			return {"ok": false, "motivo": "fuente_aprendizaje_requerida", "tipo": tipo_fuente, "referencia": referencia_fuente}
	var aprendidos := obtener_aprendidos(flags)
	if bool(aprendidos.get(id, false)):
		return {"ok": true, "ya_aprendido": true, "nodo_id": id}
	var estados := EVALUATOR.evaluar(nodos, evidencias, aprendidos)
	var estado_nodo: Dictionary = {}
	for estado in estados:
		if str(estado.get("id", "")) == id:
			estado_nodo = estado
			break
	if str(estado_nodo.get("estado", "")) != "disponible":
		return {
			"ok": false,
			"motivo": "nodo_no_disponible",
			"estado": str(estado_nodo.get("estado", "desconocido")),
			"faltantes": (estado_nodo.get("faltantes", []) as Array).duplicate()
		}
	var raiz_variant: Variant = flags.get(FLAG_KEY, {})
	var raiz: Dictionary = (raiz_variant as Dictionary).duplicate(true) if raiz_variant is Dictionary else {}
	var registros_variant: Variant = raiz.get("aprendidos", {})
	var registros: Dictionary = (registros_variant as Dictionary).duplicate(true) if registros_variant is Dictionary else {}
	registros[id] = {
		"dominio_id": str(nodo_en_catalogo.get("dominio_id", "")).strip_edges(),
		"aprendido_en_unix": int(Time.get_unix_time_from_system())
	}
	raiz["version"] = 1
	raiz["aprendidos"] = registros
	flags[FLAG_KEY] = raiz
	return {"ok": true, "ya_aprendido": false, "nodo_id": id, "dominio_id": str(nodo_en_catalogo.get("dominio_id", ""))}
