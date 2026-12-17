extends RefCounted
class_name NPCScheduleFurnitureRules

## Selección estable de mobiliario para actividades interiores.
## Mantiene la búsqueda fuera del orquestador de rutinas.
static func es_actividad_comida(actividad: String) -> bool:
	var texto := actividad.strip_edges().to_lower()
	return texto == "comer" or texto.begins_with("comer_") or texto in ["almorzar", "cenar", "desayunar"]


static func obtener_asientos_junto_a_mesa(contenedor: Node) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	if not is_instance_valid(contenedor):
		return resultado
	var mesas := obtener_muebles_por_tokens(contenedor, ["mesa"])
	if mesas.is_empty():
		return resultado
	var asientos := _obtener_muebles_por_tokens(contenedor, ["silla", "asiento"])
	for asiento in asientos:
		for mesa in mesas:
			if asiento.position.distance_to(mesa.position) <= 112.0:
				resultado.append(asiento)
				break
	return resultado


## Devuelve los sprites de mobiliario cuyo nombre coincide con los tokens dados.
## Prioriza el orden de los tokens y conserva el orden de hijos dentro de cada tipo.
static func obtener_muebles_por_tokens(contenedor: Node, tokens: Array) -> Array[Sprite2D]:
	var encontrados: Array[Sprite2D] = []
	if not is_instance_valid(contenedor) or tokens.is_empty():
		return encontrados
	# El orden de tokens expresa prioridad de estación; dentro de cada tipo
	# se conserva el orden de hijos para que la selección siga siendo estable.
	for token_variant in tokens:
		var token := str(token_variant).strip_edges().to_lower()
		if token.is_empty():
			continue
		for hijo in contenedor.get_children():
			if not hijo is Sprite2D:
				continue
			var mueble := hijo as Sprite2D
			if encontrados.has(mueble):
				continue
			var nombre_mueble := str(mueble.name).strip_edges().to_lower()
			if nombre_mueble.contains(token):
				encontrados.append(mueble)
	return encontrados
