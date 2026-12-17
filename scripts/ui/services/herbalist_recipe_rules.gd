extends RefCounted
class_name HerbalistRecipeRules

## Reglas canónicas compartidas por las mesas de elaboración y secado.
## Sólo clasifica recetas, materiales y requisitos; no modifica inventario.

static func receta_es_de_estacion(receta: Dictionary, estacion_buscada: String) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	return str(propiedades.get("estacion", "")).strip_edges().to_lower() == estacion_buscada


static func receta_usa_item(receta: Dictionary, item_id: String) -> bool:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array:
		return false
	for ingrediente_variant in ingredientes_variant as Array:
		if ingrediente_variant is Dictionary and str((ingrediente_variant as Dictionary).get("item_id", "")) == item_id:
			return true
	return false


static func receta_es_botanica(receta: Dictionary, world_items: GarliaWorldItems) -> bool:
	var categoria := str(receta.get("categoria", "")).to_lower()
	if categoria.contains("botan") or categoria.contains("herbol"):
		return true
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if ingredientes_variant is Array:
		for ingrediente_variant in ingredientes_variant as Array:
			if not ingrediente_variant is Dictionary:
				continue
			var ingrediente := ingrediente_variant as Dictionary
			var item := world_items.buscar_item_por_id(str(ingrediente.get("item_id", "")))
			if not item.is_empty() and _es_muestra_botanica(item):
				return true
	var resultado_variant: Variant = receta.get("resultado", {})
	if resultado_variant is Dictionary:
		var resultado := world_items.buscar_item_por_id(str((resultado_variant as Dictionary).get("item_id", "")))
		if not resultado.is_empty() and _es_muestra_botanica(resultado):
			return true
	return false


static func obtener_requisitos_receta_estacion(receta: Dictionary) -> Dictionary:
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return {"valida": false, "requisitos": []}
	var cantidades: Dictionary = {}
	var orden_ids: Array[String] = []
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return {"valida": false, "requisitos": []}
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", "")).strip_edges()
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0:
			return {"valida": false, "requisitos": []}
		if not cantidades.has(item_id):
			cantidades[item_id] = 0
			orden_ids.append(item_id)
		cantidades[item_id] = int(cantidades[item_id]) + cantidad
	var requisitos: Array[Dictionary] = []
	for item_id in orden_ids:
		requisitos.append({"item_id": item_id, "cantidad": int(cantidades[item_id])})
	return {"valida": true, "requisitos": requisitos}


static func es_muestra_botanica(objeto: Dictionary) -> bool:
	var identidad := (str(objeto.get("nombre", "")) + " " + str(objeto.get("categoria_clave", ""))).to_lower()
	for termino in ["flor", "planta", "hoja", "hierba", "semilla", "raiz", "raíz", "botan"]:
		if identidad.contains(termino):
			return true
	return false
