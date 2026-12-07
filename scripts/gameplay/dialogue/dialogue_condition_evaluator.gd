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
	var relacion: Dictionary = _relationship_system.obtener_relacion(_personaje_id) if _relationship_system != null and not _personaje_id.is_empty() else {}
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
		_:
			return false


func cumple_requisito_social(requisito: Dictionary, relacion: Dictionary) -> bool:
	for eje in ["amistad", "confianza", "respeto", "afecto"]:
		var valor := float(relacion.get(eje, 0.0))
		if requisito.has(eje + "_min") and valor < float(requisito.get(eje + "_min")):
			return false
		if requisito.has(eje + "_max") and valor > float(requisito.get(eje + "_max")):
			return false
	return true


func cumple_requisito_contextual(requisito: Dictionary, contexto: Dictionary = {}) -> bool:
	var datos := contexto if not contexto.is_empty() else _contexto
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


func _comparar(actual: float, operador: String, esperado: float) -> bool:
	match operador:
		">=": return actual >= esperado
		"<=": return actual <= esperado
		"==": return is_equal_approx(actual, esperado)
		"!=": return not is_equal_approx(actual, esperado)
		_: return false
