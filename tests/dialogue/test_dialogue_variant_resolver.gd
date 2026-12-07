extends Node

const EvaluatorScript = preload("res://scripts/gameplay/dialogue/dialogue_condition_evaluator.gd")
const ResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_variant_resolver.gd")


class MockRelationships:
	extends RefCounted
	var primera_vez := false
	var seleccion_social: Dictionary = {}

	func obtener_estado_dialogo(_personaje_id: String) -> Dictionary:
		return {"primera_vez": primera_vez}

	func obtener_relacion(_personaje_id: String) -> Dictionary:
		return {"amistad": 50.0, "confianza": 40.0, "respeto": 30.0, "afecto": 20.0}

	func obtener_contexto_temporal() -> Dictionary:
		return {"calendario_cargado": true}

	func variante_dialogo_ya_mostrada(_personaje_id: String, _clave: String, _ciclo: String) -> bool:
		return false

	func seleccionar_variante_dialogo(_variantes: Array, _personaje_id: String) -> Dictionary:
		return seleccion_social.duplicate(true)


class MockMissions:
	extends RefCounted

	func cumple_requisito_dialogo(requisito: Dictionary) -> bool:
		return bool(requisito.get("permitido", false))


func _rutina_prueba() -> Dictionary:
	return {"clave": "rutina_test", "lineas": [{"texto": "Rutina contextual."}]}


func _ready() -> void:
	var errores: Array[String] = []
	var relaciones := MockRelationships.new()
	var misiones := MockMissions.new()
	var evaluador := EvaluatorScript.new() as DialogueConditionEvaluator
	var contexto_temporal := {
		"calendario_cargado": true,
		"anio": 2,
		"dia": 8,
		"estacion_id": "primavera",
		"periodo": "mañana",
		"hora_del_dia": 8.0
	}
	evaluador.configurar(relaciones, misiones, null, "npc_bruna", contexto_temporal)

	var resolver := ResolverScript.new() as DialogueVariantResolver
	var contexto := {
		"personaje_id": "npc_bruna",
		"relationship_system": relaciones,
		"mission_manager": misiones,
		"contexto_temporal": contexto_temporal
	}
	resolver.configurar(contexto, evaluador)

	var datos := {
		"variantes": [
			{"clave": "principal", "lineas": [{"texto": "Saludo principal."}]},
			{"clave": "mision_baja", "prioridad": 2, "requisito": {"permitido": true}, "lineas": [{"texto": "Misión baja."}]},
			{"clave": "mision_alta", "prioridad": 5, "requisito": {"permitido": true}, "lineas": [{"texto": "Misión alta."}]}
		]
	}
	var seleccion := resolver.seleccionar(datos)
	if str(seleccion.get("clave", "")) != "mision_alta":
		errores.append("La variante de misión con mayor prioridad debe ganar.")

	var datos_desempate := {
		"variantes": [
			{"clave": "zeta", "prioridad": 4, "requisito": {"permitido": true}, "lineas": [{"texto": "Zeta."}]},
			{"clave": "alfa", "prioridad": 4, "requisito": {"permitido": true}, "lineas": [{"texto": "Alfa."}]}
		]
	}
	seleccion = resolver.seleccionar(datos_desempate)
	if str(seleccion.get("clave", "")) != "alfa":
		errores.append("Los empates deben resolverse de forma estable por clave.")

	var datos_condicionados := {
		"variantes": [
			{"clave": "principal", "lineas": [{"texto": "Saludo principal."}]},
			{"clave": "condicionada", "prioridad": 4, "_condiciones": [{"tipo": "estacion", "campo": "primavera"}], "lineas": [{"texto": "Es primavera."}]},
			{"clave": "condicionada_falsa", "prioridad": 9, "_condiciones": [{"tipo": "estacion", "campo": "invierno"}], "lineas": [{"texto": "Es invierno."}]}
		]
	}
	seleccion = resolver.seleccionar(datos_condicionados)
	if str(seleccion.get("clave", "")) != "condicionada":
		errores.append("La selección condicionada debe evaluar condiciones y elegir la válida.")

	var datos_contextuales := {
		"variantes": [
			{"clave": "principal", "lineas": [{"texto": "Saludo principal."}]},
			{"clave": "contextual", "prioridad": 3, "requisito_contextual": {"estaciones": ["primavera"]}, "lineas": [{"texto": "La estación actual."}]}
		]
	}
	seleccion = resolver.seleccionar(datos_contextuales)
	if str(seleccion.get("clave", "")) != "contextual":
		errores.append("La variante contextual compatible debe elegirse.")

	relaciones.primera_vez = true
	seleccion = resolver.seleccionar(datos_condicionados)
	if str(seleccion.get("clave", "")) != "principal":
		errores.append("La primera conversación debe conservar la prioridad de la variante principal.")

	relaciones.primera_vez = false
	resolver.configurar(contexto, evaluador, Callable(self, "_rutina_prueba"))
	seleccion = resolver.seleccionar({"variantes": "formato_no_valido"})
	if str(seleccion.get("clave", "")) != "rutina_test":
		errores.append("El fallback de rutina debe recibirse como proveedor explícito.")

	resolver.configurar(contexto, evaluador)
	var datos_sin_variantes := {"lineas": [{"texto": "Diálogo directo."}]}
	seleccion = resolver.seleccionar(datos_sin_variantes)
	if str(seleccion.get("lineas", [])[0].get("texto", "")) != "Diálogo directo.":
		errores.append("Los diálogos directos sin variantes deben conservarse.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueVariantResolver: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueVariantResolver: PASS")
	get_tree().quit(0)
