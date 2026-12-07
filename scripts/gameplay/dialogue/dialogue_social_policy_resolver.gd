extends RefCounted
class_name DialogueSocialPolicyResolver

## Reglas personales y selección de respuestas para los temas sociales.
## No conoce la interfaz ni depende del NPC activo: recibe su contexto explícitamente.


func obtener_importancia(tema: Dictionary) -> float:
	if tema.has("importancia"):
		return clampf(float(tema.get("importancia", 1.0)), 1.0, 5.0)
	var requisito_variant: Variant = tema.get("requisito_social", {})
	if requisito_variant is Dictionary and not (requisito_variant as Dictionary).is_empty():
		return 3.0
	if not str(tema.get("requiere_tema", "")).strip_edges().is_empty():
		return 3.0
	return 1.0


func cumple_requisitos_tema(tema: Dictionary, relacion: Dictionary, recuerdos: Array, nombre_personaje: String) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		if tema.has(eje + "_min") and float(relacion.get(eje, 0.0)) < float(tema.get(eje + "_min", 0.0)):
			return false
		if tema.has(eje + "_max") and float(relacion.get(eje, 0.0)) > float(tema.get(eje + "_max", 0.0)):
			return false
	var clave_tema := str(tema.get("clave", "")).strip_edges().to_lower()
	if nombre_personaje == "mara" and (clave_tema.contains("pasado") or clave_tema.contains("historia_personal")) and float(relacion.get("confianza", 0.0)) < 35.0:
		return false
	if nombre_personaje == "ivo" and (clave_tema == "descanso" or clave_tema.contains("fatiga") or clave_tema.contains("cansancio") or clave_tema.contains("salud")) and float(relacion.get("confianza", 0.0)) < 25.0:
		return false
	var limite_variant: Variant = tema.get("limite_personal", {})
	if limite_variant is Dictionary:
		var limite := limite_variant as Dictionary
		for eje in ["amistad", "confianza", "respeto", "afecto"]:
			if limite.has(eje + "_min") and float(relacion.get(eje, 0.0)) < float(limite.get(eje + "_min", 0.0)):
				return false
			if limite.has(eje + "_max") and float(relacion.get(eje, 0.0)) > float(limite.get(eje + "_max", 0.0)):
				return false
		var requiere_recuerdo := str(limite.get("requiere_tema", "")).strip_edges()
		if not requiere_recuerdo.is_empty() and not recuerdos_contienen_tema(recuerdos, requiere_recuerdo):
			return false
	var requisito_variant: Variant = tema.get("requisito_social", {})
	if requisito_variant is Dictionary:
		var requisito := requisito_variant as Dictionary
		if not requisito.is_empty() and not _cumple_requisito_social(requisito, relacion):
			return false
	var requiere_tema := str(tema.get("requiere_tema", "")).strip_edges()
	if not requiere_tema.is_empty() and not recuerdos_contienen_tema(recuerdos, requiere_tema):
		return false
	return true


func obtener_respuesta(
	tema: Dictionary,
	clave_tema: String,
	recuerdos: Array,
	relacion: Dictionary,
	evaluador_condiciones: Variant = null
) -> String:
	var veces_conversado := contar_veces_tema(recuerdos, clave_tema)
	var respuesta_fuente: Dictionary = tema
	var variantes_variant: Variant = tema.get("variantes_actitud", [])
	var mejor_prioridad := -2147483648
	for variante_variant in variantes_variant if variantes_variant is Array else []:
		if not variante_variant is Dictionary:
			continue
		var variante := variante_variant as Dictionary
		var requisito_variant: Variant = variante.get("requisito_social", {})
		if not requisito_variant is Dictionary:
			continue
		var requisito := requisito_variant as Dictionary
		if requisito.is_empty() or not _cumple_requisito_social(requisito, relacion):
			continue
		var prioridad := int(variante.get("prioridad", 0))
		if prioridad > mejor_prioridad:
			mejor_prioridad = prioridad
			respuesta_fuente = variante
	var respuesta_inicial := str(respuesta_fuente.get("respuesta", tema.get("respuesta", ""))).strip_edges()
	if veces_conversado <= 0:
		return respuesta_inicial
	var repetidas_variant: Variant = respuesta_fuente.get(
		"respuestas_repetidas",
		respuesta_fuente.get("respuesta_repetida", tema.get("respuestas_repetidas", tema.get("respuesta_repetida", [])))
	)
	if repetidas_variant is Array:
		var opciones_validas: Array[String] = []
		for respuesta_variant in repetidas_variant as Array:
			var texto := str(respuesta_variant).strip_edges()
			if not texto.is_empty():
				opciones_validas.append(texto)
		if not opciones_validas.is_empty():
			return opciones_validas[posmod(veces_conversado - 1, opciones_validas.size())]
	var repetida := str(repetidas_variant).strip_edges()
	return repetida if not repetida.is_empty() else respuesta_inicial


func recuerdos_contienen_tema(recuerdos: Array, clave_tema: String) -> bool:
	return contar_veces_tema(recuerdos, clave_tema) > 0


func contar_veces_tema(recuerdos: Array, clave_tema: String) -> int:
	if clave_tema.is_empty():
		return 0
	var cantidad := 0
	for recuerdo_variant in recuerdos:
		if not recuerdo_variant is Dictionary:
			continue
		var recuerdo := recuerdo_variant as Dictionary
		if str(recuerdo.get("tipo", "")) == "tema_conversacion" and str(recuerdo.get("clave", "")).strip_edges() == clave_tema:
			cantidad += maxi(1, int(recuerdo.get("veces_conversado", 1)))
	return cantidad


func _cumple_requisito_social(requisito: Dictionary, relacion: Dictionary) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		var valor := float(relacion.get(eje, 0.0))
		if requisito.has(eje + "_min") and valor < float(requisito.get(eje + "_min")):
			return false
		if requisito.has(eje + "_max") and valor > float(requisito.get(eje + "_max")):
			return false
	return true
