extends RefCounted
class_name DialoguePersonalityResolver

## Selecciona variantes narrativas según personalidad y relación social.
## No modifica la conversación ni consulta datos canónicos: recibe los valores
## del servicio social y las variantes entregadas por la línea de diálogo.

static func resolver_texto_por_personalidad(
	relationship_system: Node,
	texto_base: String,
	variantes_personalidad_variant: Variant,
	variantes_relacion_variant: Variant,
	npc_hablante: Creature = null
) -> String:
	var texto := texto_base
	var personaje_id := npc_hablante.get_personaje_game_id().strip_edges() if is_instance_valid(npc_hablante) else ""
	if personaje_id.is_empty() or relationship_system == null:
		return texto

	var personalidad: Dictionary = relationship_system.obtener_personalidad(personaje_id)
	var relacion: Dictionary = relationship_system.obtener_relacion(personaje_id)
	var candidatos: Array[Dictionary] = []
	var variantes_relacion: Dictionary = variantes_relacion_variant if variantes_relacion_variant is Dictionary else {}
	var ejes_relacion := ["amistad", "confianza", "respeto", "afecto"]
	for eje in ejes_relacion:
		var valor_relacion := float(relacion.get(eje, 0.0))
		var clave_alta: String = str(eje) + "_alta"
		var clave_baja: String = str(eje) + "_baja"
		if valor_relacion >= 25.0 and variantes_relacion.has(clave_alta):
			candidatos.append({"clave": clave_alta, "peso": valor_relacion - 25.0, "orden": candidatos.size()})
		elif valor_relacion <= -15.0 and variantes_relacion.has(clave_baja):
			candidatos.append({"clave": clave_baja, "peso": absf(valor_relacion) - 15.0, "orden": candidatos.size()})

	var variantes_personalidad: Dictionary = variantes_personalidad_variant if variantes_personalidad_variant is Dictionary else {}
	var ejes_personalidad := ["sociabilidad", "curiosidad", "generosidad", "prudencia", "agresividad"]
	for eje in ejes_personalidad:
		var valor_personalidad := float(personalidad.get(eje, 50.0))
		var clave_alta: String = str(eje) + "_alta"
		var clave_baja: String = str(eje) + "_baja"
		if valor_personalidad >= 65.0 and variantes_personalidad.has(clave_alta):
			candidatos.append({"clave": clave_alta, "peso": valor_personalidad - 65.0, "orden": candidatos.size()})
		elif valor_personalidad <= 35.0 and variantes_personalidad.has(clave_baja):
			candidatos.append({"clave": clave_baja, "peso": 35.0 - valor_personalidad, "orden": candidatos.size()})

	if candidatos.is_empty():
		return texto
	candidatos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a.get("peso", 0.0)), float(b.get("peso", 0.0))):
			return float(a.get("peso", 0.0)) > float(b.get("peso", 0.0))
		return int(a.get("orden", 0)) < int(b.get("orden", 0))
	)
	var clave_elegida := str(candidatos[0].get("clave", ""))
	if variantes_relacion.has(clave_elegida):
		var texto_relacion := str(variantes_relacion.get(clave_elegida, "")).strip_edges()
		if not texto_relacion.is_empty():
			return texto_relacion
	if variantes_personalidad.has(clave_elegida):
		var texto_personalidad := str(variantes_personalidad.get(clave_elegida, "")).strip_edges()
		if not texto_personalidad.is_empty():
			return texto_personalidad
	return texto

