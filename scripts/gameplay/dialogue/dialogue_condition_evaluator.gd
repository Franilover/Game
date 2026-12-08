extends RefCounted
class_name DialogueConditionEvaluator

## Evaluador de reglas declarativas con dependencias explícitas.
var _relationship_system: Variant = null
var _mission_manager: Variant = null
var _inventory: Variant = null
var _personaje_id: String = ""
var _contexto: Dictionary = {}


func configurar(relationship_system: Variant, mission_manager: Variant, inventory: Variant, personaje_id: String, contexto: Dictionary) -> void:
	_relationship_system = relationship_system
	_mission_manager = mission_manager
	_inventory = inventory
	_personaje_id = personaje_id
	_contexto = contexto.duplicate(true)


func evaluar_lista(condiciones: Array, operador: String = "AND") -> bool:
	var resultados: Array[bool] = []
	for condicion_variant in condiciones:
		resultados.append(evaluar_condicion(condicion_variant as Dictionary) if condicion_variant is Dictionary else false)
	if resultados.is_empty():
		return true
	if operador.strip_edges().to_upper() == "OR":
		for resultado in resultados:
			if resultado:
				return true
		return false
	for resultado in resultados:
		if not resultado:
			return false
	return true


func evaluar_condicion(condicion: Dictionary) -> bool:
	var tipo := str(condicion.get("tipo", "")).strip_edges().to_lower()
	var campo := str(condicion.get("campo", "")).strip_edges()
	var operador := str(condicion.get("operador", "==")).strip_edges()
	var valor_texto := str(condicion.get("valor", "")).strip_edges()
	var relacion: Dictionary = {}
	if _relationship_system != null and not _personaje_id.is_empty() and _relationship_system.has_method("obtener_relacion"):
		var relacion_variant: Variant = _relationship_system.call("obtener_relacion", _personaje_id)
		if relacion_variant is Dictionary:
			relacion = (relacion_variant as Dictionary).duplicate(true)
	match tipo:
		"social":
			if not relacion.has(campo) or not ["amistad", "confianza", "respeto", "afecto"].has(campo) or valor_texto.is_empty():
				return false
			return _comparar(float(relacion.get(campo, 0.0)), operador, float(valor_texto))
		"estacion":
			var estacion := str(_contexto.get("estacion_id", "")).strip_edges()
			return not campo.is_empty() and not estacion.is_empty() and estacion.to_lower() == campo.to_lower()
		"hora":
			if campo.is_empty():
				return false
			var hora := float(_contexto.get("hora_del_dia", _contexto.get("hora", -1.0)))
			if hora < 0.0:
				return false
			var periodo := "noche"
			if hora >= 5.0 and hora < 11.0:
				periodo = "mañana"
			elif hora >= 11.0 and hora < 14.0:
				periodo = "mediodía"
			elif hora >= 14.0 and hora < 19.0:
				periodo = "tarde"
			return periodo.to_lower() == campo.to_lower()
		"mision":
			if _mission_manager == null or campo.is_empty():
				return false
			var mision: Dictionary = _mission_manager.buscar_mision_por_clave(campo)
			var mision_id := str(mision.get("id", "")).strip_edges()
			if mision_id.is_empty():
				return false
			var estado_mision: Dictionary = _mission_manager.obtener_estado_mision(mision_id)
			if estado_mision.is_empty():
				return false
			var estado := str(estado_mision.get("estado", "disponible")).strip_edges().to_lower()
			return estado in ["activa", "completada"] if valor_texto.is_empty() else estado == valor_texto.to_lower()
		"tema_conversado":
			if _relationship_system == null or _personaje_id.is_empty() or campo.is_empty() or not _relationship_system.has_method("obtener_recuerdos"):
				return false
			var recuerdos: Variant = _relationship_system.call("obtener_recuerdos", _personaje_id)
			if not recuerdos is Array:
				return false
			for recuerdo_variant in recuerdos as Array:
				if recuerdo_variant is Dictionary:
					var recuerdo := recuerdo_variant as Dictionary
					if str(recuerdo.get("tipo", "")).to_lower() == "dialogo" and str(recuerdo.get("clave", "")).to_lower() == campo.to_lower():
						return true
			return false
		"objeto":
			if not is_instance_valid(_inventory) or campo.is_empty() or not _inventory.has_method("serializar"):
				return false
			var inventario: Variant = _inventory.call("serializar")
			if not inventario is Dictionary:
				return false
			var items: Variant = (inventario as Dictionary).get("items", [])
			if not items is Array:
				return false
			for item_variant in items as Array:
				if not item_variant is Dictionary:
					continue
				var item := item_variant as Dictionary
				var identificador := str(item.get("item_id", item.get("id", item.get("clave", "")))).strip_edges()
				var nombre := str(item.get("nombre", item.get("name", ""))).strip_edges()
				if identificador.to_lower() == campo.to_lower() or nombre.to_lower() == campo.to_lower():
					return true
			return false
		"descubrimiento":
			return _cumple_requisito_descubrimiento(campo, valor_texto, operador)
		"conocimiento_npc":
			return _cumple_requisito_conocimiento_npc(campo, valor_texto, operador)
		"asunto_pendiente":
			return _cumple_requisito_social_pendiente("asunto", campo, valor_texto, operador)
		"promesa_pendiente":
			return _cumple_requisito_social_pendiente("promesa", campo, valor_texto, operador)
		_:
			return false


## Comprueba lo que este NPC concreto conoce; no consulta el conocimiento global.
## operador: conoce/==, no_conoce/!= o verificacion (valor indica el estado).
func _cumple_requisito_conocimiento_npc(clave: String, valor: String, operador: String) -> bool:
	var id_personaje := _personaje_id.strip_edges()
	var clave_conocimiento := clave.strip_edges()
	if id_personaje.is_empty() or clave_conocimiento.is_empty():
		return false
	if not is_instance_valid(GameState) or not GameState.has_method("obtener_conocimientos_npc"):
		return false
	var conocimientos: Variant = GameState.call("obtener_conocimientos_npc", id_personaje)
	if not conocimientos is Array:
		return false
	var encontrado := false
	var registro: Dictionary = {}
	for conocimiento_variant in conocimientos as Array:
		if not conocimiento_variant is Dictionary:
			continue
		var conocimiento := conocimiento_variant as Dictionary
		if str(conocimiento.get("clave", "")).strip_edges().to_lower() != clave_conocimiento.to_lower():
			continue
		encontrado = true
		registro = conocimiento
		break
	var modo := operador.strip_edges().to_lower()
	match modo:
		"", "==", "conoce":
			return encontrado
		"!=", "no_conoce":
			return not encontrado
		"verificacion":
			return encontrado and not valor.strip_edges().is_empty() and str(registro.get("verificacion", "")).strip_edges().to_lower() == valor.strip_edges().to_lower()
		_:
			return false


## Consulta compromisos persistidos del NPC que habla. Para promesas, el NPC
## debe ser quien prometió; para asuntos, quien registró el asunto.
## campo: clave o ID opcional. valor: personaje relacionado opcional.
## operador: existe/== o no_existe/!=.
func _cumple_requisito_social_pendiente(tipo: String, clave: String, relacionado: String, operador: String) -> bool:
	if _relationship_system == null or _personaje_id.strip_edges().is_empty():
		return false
	var metodo := "obtener_asuntos_pendientes_npc" if tipo == "asunto" else "obtener_promesas_pendientes_npc"
	if not _relationship_system.has_method(metodo):
		return false
	var registros_variant: Variant = _relationship_system.call(metodo, _personaje_id)
	if not registros_variant is Array:
		return false
	var encontrado := false
	for registro_variant in registros_variant as Array:
		if not registro_variant is Dictionary:
			continue
		var registro := registro_variant as Dictionary
		var identidad := str(registro.get("clave", registro.get("id", ""))).strip_edges()
		if not clave.strip_edges().is_empty() and identidad.to_lower() != clave.strip_edges().to_lower() and str(registro.get("id", "")).strip_edges().to_lower() != clave.strip_edges().to_lower():
			continue
		var personaje_relacionado := str(registro.get("personaje_relacionado", registro.get("destinatario", ""))).strip_edges()
		if not relacionado.strip_edges().is_empty() and personaje_relacionado.to_lower() != relacionado.strip_edges().to_lower():
			continue
		encontrado = true
		break
	var modo := operador.strip_edges().to_lower()
	if modo in ["", "==", "existe", "pendiente"]:
		return encontrado
	if modo in ["!=", "no_existe", "ausente"]:
		return not encontrado
	return false


## Las variantes de diálogo pueden depender de hechos que el jugador descubrió.
## campo acepta biomas/ecosistemas/habitats/criaturas; valor es el ID canónico.
## operador: ==/descubierto, !=/no_descubierto o estudiado (solo criaturas).
func _cumple_requisito_descubrimiento(categoria: String, identidad: String, operador: String) -> bool:
	var nivel := categoria.strip_edges().to_lower()
	var id := identidad.strip_edges()
	if nivel in ["bioma", "biomas"]:
		nivel = "biomas"
	elif nivel in ["ecosistema", "ecosistemas"]:
		nivel = "ecosistemas"
	elif nivel in ["habitat", "habitats", "hábitat", "hábitats"]:
		nivel = "habitats"
	elif nivel in ["criatura", "criaturas"]:
		nivel = "criaturas"
	else:
		return false
	if id.is_empty() or not is_instance_valid(GameState):
		return false
	var modo := operador.strip_edges().to_lower()
	if modo == "estudiado":
		return nivel == "criaturas" and GameState.esta_criatura_estudiada(id)
	var descubierto := GameState.tiene_descubrimiento_mundo(nivel, id)
	if modo in ["!=", "no_descubierto"]:
		return not descubierto
	if modo in ["==", "descubierto", ""]:
		return descubierto
	return false


func cumple_requisito_social(requisito: Dictionary, relacion: Dictionary) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		var valor := float(relacion.get(eje, 0.0))
		if requisito.has(eje + "_min") and valor < float(requisito.get(eje + "_min")):
			return false
		if requisito.has(eje + "_max") and valor > float(requisito.get(eje + "_max")):
			return false
	return true


func cumple_requisito_contextual(requisito: Dictionary, contexto: Dictionary) -> bool:
	var datos := contexto
	var tiene_condicion := false
	if requisito.has("estaciones"):
		tiene_condicion = true
		var estaciones_valor: Variant = requisito.get("estaciones", [])
		var estaciones: Array = estaciones_valor if estaciones_valor is Array else [estaciones_valor]
		if not estaciones.has(str(datos.get("estacion_id", ""))):
			return false
	if requisito.has("dias_de_estacion"):
		tiene_condicion = true
		var dias_estacion_valor: Variant = requisito.get("dias_de_estacion", [])
		var dias_estacion: Array = dias_estacion_valor if dias_estacion_valor is Array else [dias_estacion_valor]
		if not dias_estacion.has(int(datos.get("dia_de_estacion", 0))):
			return false
	if requisito.has("dia_de_estacion_min"):
		tiene_condicion = true
		if int(datos.get("dia_de_estacion", 0)) < int(requisito.get("dia_de_estacion_min", 0)):
			return false
	if requisito.has("dia_de_estacion_max"):
		tiene_condicion = true
		if int(datos.get("dia_de_estacion", 0)) > int(requisito.get("dia_de_estacion_max", 0)):
			return false
	if requisito.has("dias_del_anio"):
		tiene_condicion = true
		var dias_anio_valor: Variant = requisito.get("dias_del_anio", [])
		var dias_anio: Array = dias_anio_valor if dias_anio_valor is Array else [dias_anio_valor]
		if not dias_anio.has(int(datos.get("dia", 0))):
			return false
	if requisito.has("periodos"):
		tiene_condicion = true
		var periodos_valor: Variant = requisito.get("periodos", [])
		var periodos: Array = periodos_valor if periodos_valor is Array else [periodos_valor]
		if not periodos.has(str(datos.get("periodo", ""))):
			return false
	return tiene_condicion


func variante_cumple_condiciones(variante: Dictionary, contexto_temporal: Dictionary) -> bool:
	var condiciones_variant: Variant = variante.get("_condiciones", [])
	if condiciones_variant is Array and not (condiciones_variant as Array).is_empty():
		return evaluar_lista(condiciones_variant as Array, str(variante.get("_operador_logico", "AND")))

	var requisito_variant: Variant = variante.get("requisito", {})
	if requisito_variant is Dictionary and not (requisito_variant as Dictionary).is_empty():
		if _mission_manager == null or not _mission_manager.cumple_requisito_dialogo(requisito_variant as Dictionary):
			return false

	var relacion: Dictionary = _obtener_relacion_actual()
	var requisito_social_variant: Variant = variante.get("requisito_social", {})
	if requisito_social_variant is Dictionary and not (requisito_social_variant as Dictionary).is_empty():
		if not cumple_requisito_social(requisito_social_variant as Dictionary, relacion):
			return false

	var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
	if requisito_contextual_variant is Dictionary and not (requisito_contextual_variant as Dictionary).is_empty():
		if contexto_temporal.is_empty() or not cumple_requisito_contextual(requisito_contextual_variant as Dictionary, contexto_temporal):
			return false
	return true


func variante_tiene_lineas_validas(variante: Dictionary) -> bool:
	var lineas_variant: Variant = variante.get("lineas", variante.get("lines", []))
	if not lineas_variant is Array:
		return not str(variante.get("texto", variante.get("text", ""))).strip_edges().is_empty()
	for linea_variant in lineas_variant as Array:
		if linea_variant is String:
			if not str(linea_variant).strip_edges().is_empty():
				return true
			continue
		if not linea_variant is Dictionary:
			continue
		var linea := linea_variant as Dictionary
		if str(linea.get("texto", linea.get("text", ""))).strip_edges().is_empty():
			continue
		var condiciones_variant: Variant = linea.get("_condiciones", [])
		if not condiciones_variant is Array or (condiciones_variant as Array).is_empty():
			return true
		if evaluar_lista(condiciones_variant as Array, str(linea.get("_operador_logico", "AND"))):
			return true
	return false


func variante_ya_mostrada(variante: Dictionary, personaje_id: String, contexto_temporal: Dictionary) -> bool:
	var clave := str(variante.get("clave", "")).strip_edges()
	var ciclo := obtener_ciclo_variante(variante, contexto_temporal)
	if clave.is_empty() or ciclo.is_empty() or _relationship_system == null:
		return false
	if not _relationship_system.has_method("variante_dialogo_ya_mostrada"):
		return false
	return bool(_relationship_system.call("variante_dialogo_ya_mostrada", personaje_id, clave, ciclo))


func obtener_ciclo_variante(variante: Dictionary, contexto: Dictionary) -> String:
	var repeticion := str(variante.get("repeticion", "")).strip_edges().to_lower()
	var anio := int(contexto.get("anio", 0))
	var dia := int(contexto.get("dia", 0))
	var calendario_cargado := bool(contexto.get("calendario_cargado", false))
	var estacion_id := str(contexto.get("estacion_id", "")).strip_edges()
	var requisito_social_variant: Variant = variante.get("requisito_social", {})
	var requisito_mision_variant: Variant = variante.get("requisito", {})
	var requisito_contextual_variant: Variant = variante.get("requisito_contextual", {})
	if repeticion == "siempre":
		return ""
	if repeticion == "unica":
		return "unica"
	if repeticion in ["diaria", "diario", "semanal", "semanalmente", "estacional", "por_estacion", "anual", "anualmente"] and not calendario_cargado:
		return ""
	if repeticion in ["diaria", "diario"]:
		return "dia:%d:%d" % [anio, dia]
	if repeticion in ["semanal", "semanalmente"]:
		var semana := int(floor(float(maxi(dia, 1) - 1) / 7.0))
		return "semana:%d:%d" % [anio, semana]
	if repeticion in ["estacional", "por_estacion"]:
		if estacion_id.is_empty():
			return ""
		return "estacion:%d:%s" % [anio, estacion_id]
	if repeticion in ["anual", "anualmente"]:
		return "anio:%d" % anio
	if repeticion == "social" or (requisito_social_variant is Dictionary and not (requisito_social_variant as Dictionary).is_empty()):
		return "unica"
	if requisito_mision_variant is Dictionary and not (requisito_mision_variant as Dictionary).is_empty():
		return "unica"
	if requisito_contextual_variant is Dictionary and not (requisito_contextual_variant as Dictionary).is_empty():
		var requisito_contextual := requisito_contextual_variant as Dictionary
		if requisito_contextual.has("dias_del_anio") or requisito_contextual.has("dias_de_estacion") or requisito_contextual.has("dia_de_estacion_min") or requisito_contextual.has("dia_de_estacion_max"):
			return "anio:%d" % anio
		if requisito_contextual.has("estaciones"):
			return "estacion:%d:%s" % [anio, estacion_id]
		if requisito_contextual.has("periodos"):
			return "periodo:%d:%s" % [anio, str(contexto.get("periodo", ""))]
		return "dia:%d:%d" % [anio, dia]
	return ""


func obtener_especificidad(variante: Dictionary) -> int:
	var especificidad := 0
	for campo in ["requisito", "requisito_contextual", "requisito_social"]:
		var requisito_variant: Variant = variante.get(campo, {})
		if requisito_variant is Dictionary:
			especificidad += (requisito_variant as Dictionary).size()
	return especificidad


func _obtener_relacion_actual() -> Dictionary:
	if _relationship_system == null or _personaje_id.is_empty() or not _relationship_system.has_method("obtener_relacion"):
		return {}
	var relacion_variant: Variant = _relationship_system.call("obtener_relacion", _personaje_id)
	return (relacion_variant as Dictionary).duplicate(true) if relacion_variant is Dictionary else {}


func _comparar(actual: float, operador: String, esperado: float) -> bool:
	match operador:
		">=": return actual >= esperado
		"<=": return actual <= esperado
		"==": return is_equal_approx(actual, esperado)
		"!=": return not is_equal_approx(actual, esperado)
		_: return false
