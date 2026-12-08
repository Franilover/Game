extends Node

const EVIDENCE_SCRIPT = preload("res://scripts/gameplay/progression/player_progression_evidence.gd")


func _ready() -> void:
	var descubrimientos := {
		"biomas": {"bosque": true, "desierto": true},
		"ecosistemas": {"bosque_humedo": true},
		"habitats": {"claro": true, "rio": true},
		"criaturas": {"slime": true, "ave": true},
		"mapa_terreno_explorado": {"1,2": true, "2,2": true},
		"observaciones_criaturas": {
			"slime": {"estudiada": true, "evidencia": "comparacion"},
			"ave": {"estudiada": false}
		},
		"diario_campo": {
			"criatura:slime": {"tipo": "criatura"},
			"estudio_criatura:slime": {"tipo": "estudio_criatura"}
		}
	}
	var expedicion := {
		"id": "bosque_01",
		"estado_ciclo": "pausada",
		"hitos_registrados": [
			{"id": "entrada"},
			{"id": "refugio"},
			{"id": "entrada"}
		]
	}
	var resumen: Dictionary = EVIDENCE_SCRIPT.construir_resumen(descubrimientos, expedicion)
	var errores: Array[String] = []
	var exploracion: Dictionary = resumen.get("exploracion", {})
	var investigacion: Dictionary = resumen.get("investigacion", {})
	var expediciones: Dictionary = resumen.get("expediciones", {})
	if int(exploracion.get("biomas_descubiertos", 0)) != 2:
		errores.append("El resumen de exploración no cuenta biomas únicos.")
	if int(exploracion.get("tiles_explorados", 0)) != 2:
		errores.append("El resumen de exploración no cuenta tiles únicos.")
	if int(investigacion.get("criaturas_avistadas", 0)) != 2:
		errores.append("El resumen naturalista no refleja avistamientos reales.")
	if int(investigacion.get("criaturas_estudiadas", 0)) != 1:
		errores.append("El resumen naturalista contó una criatura no estudiada.")
	if int(expediciones.get("hitos_registrados", 0)) != 2:
		errores.append("El resumen de expedición duplicó hitos.")
	if str(expediciones.get("estado_ciclo", "")) != "pausada":
		errores.append("El resumen perdió el estado de la expedición.")
	for dominio in ["oficios", "combate", "relaciones_comercio"]:
		var datos: Dictionary = resumen.get(dominio, {})
		if str(datos.get("estado_fuente", "")) != "sin_fuente_validada" or not (datos.get("evidencias", []) as Array).is_empty():
			errores.append("El dominio %s inventó evidencias que no están validadas." % dominio)
	var vacio: Dictionary = EVIDENCE_SCRIPT.construir_resumen({})
	if str((vacio.get("expediciones", {}) as Dictionary).get("estado_fuente", "")) != "sin_evidencia":
		errores.append("Una partida sin expediciones fue marcada como si tuviera evidencia.")
	var resumen_partida: Dictionary = GameState.obtener_evidencias_progresion()
	for dominio in ["exploracion", "investigacion", "expediciones", "oficios", "combate", "relaciones_comercio"]:
		if not resumen_partida.has(dominio):
			errores.append("GameState no expuso el dominio de progresión %s." % dominio)
	if errores.is_empty():
		print("PlayerProgressionEvidenceContract: PASS")
	else:
		for error in errores:
			push_error(error)
		print("PlayerProgressionEvidenceContract: FAIL")
	get_tree().quit(1 if not errores.is_empty() else 0)
