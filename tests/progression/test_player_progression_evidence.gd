extends Node

const EVIDENCE_SCRIPT = preload("res://scripts/gameplay/progression/player_progression_evidence.gd")
const SKILL_TREE_EVALUATOR = preload("res://scripts/gameplay/progression/domain_skill_tree_evaluator.gd")
const SKILL_TREE_STATE = preload("res://scripts/gameplay/progression/domain_skill_tree_state.gd")
const SKILL_TREE_EFFECTS = preload("res://scripts/gameplay/progression/domain_skill_tree_effect_service.gd")
const CRAFTING_SCRIPT = preload("res://scripts/ui/crafting/crafting.gd")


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
	var relaciones: Dictionary = resumen.get("relaciones_comercio", {})
	if str(relaciones.get("estado_fuente", "")) != "sin_fuente_validada" or not (relaciones.get("evidencias", []) as Array).is_empty():
		errores.append("Relaciones/comercio inventó evidencias no validadas.")

	var flags: Dictionary = {}
	var fabricacion := EVIDENCE_SCRIPT.registrar_fabricacion(
		flags,
		{"id": "receta_pan", "categoria": "panaderia"},
		{"item_id": "pan", "categoria": {"clave": "alimentos_bebidas"}}
	)
	if not bool(fabricacion.get("ok", false)) or int(fabricacion.get("fabricaciones_exitosas", 0)) != 1:
		errores.append("No registró una fabricación confirmada.")
	var segunda_fabricacion := EVIDENCE_SCRIPT.registrar_fabricacion(
		flags,
		{"id": "receta_pan", "categoria": "panaderia"},
		{"item_id": "pan", "categoria": {"clave": "alimentos_bebidas"}}
	)
	if not bool(segunda_fabricacion.get("ok", false)) or bool(segunda_fabricacion.get("nueva_receta", true)):
		errores.append("Una receta repetida se contó como receta nueva.")
	var fabricacion_invalida := EVIDENCE_SCRIPT.registrar_fabricacion(flags, {}, {})
	if bool(fabricacion_invalida.get("ok", false)):
		errores.append("Aceptó una fabricación sin identidad de producto.")

	var impacto_invalido := EVIDENCE_SCRIPT.registrar_impacto_combate(flags, {"id": "espada"}, 0)
	if bool(impacto_invalido.get("ok", false)):
		errores.append("Registró como progreso un impacto sin daño efectivo.")
	var impacto := EVIDENCE_SCRIPT.registrar_impacto_combate(flags, {"item_id": "espada_hierro"}, 7)
	if not bool(impacto.get("ok", false)) or int(impacto.get("danio_efectivo_total", 0)) != 7:
		errores.append("No registró el daño efectivo confirmado.")
	var impacto_dos := EVIDENCE_SCRIPT.registrar_impacto_combate(flags, {}, 3)
	if not bool(impacto_dos.get("ok", false)) or int(impacto_dos.get("impactos_efectivos", 0)) != 2:
		errores.append("No acumuló el segundo impacto efectivo.")

	var resumen_progresion: Dictionary = EVIDENCE_SCRIPT.construir_resumen({}, {}, flags.get("progresion_evidencias_v1", {}))
	var oficio_resumen: Dictionary = resumen_progresion.get("oficios", {})
	var combate_resumen: Dictionary = resumen_progresion.get("combate", {})
	if int(oficio_resumen.get("fabricaciones_exitosas", 0)) != 2 or int(oficio_resumen.get("recetas_practicadas", 0)) != 1:
		errores.append("El resumen de oficios no distingue práctica repetida de recetas únicas.")
	if int(combate_resumen.get("impactos_efectivos", 0)) != 2 or int(combate_resumen.get("danio_efectivo_total", 0)) != 10:
		errores.append("El resumen de combate no refleja impactos y daño efectivos.")
	var vacio: Dictionary = EVIDENCE_SCRIPT.construir_resumen({})
	if str((vacio.get("expediciones", {}) as Dictionary).get("estado_fuente", "")) != "sin_evidencia":
		errores.append("Una partida sin expediciones fue marcada como si tuviera evidencia.")
	if str((vacio.get("oficios", {}) as Dictionary).get("estado_fuente", "")) != "validada":
		errores.append("La fuente de fabricación no quedó identificada como validada.")
	if str((vacio.get("combate", {}) as Dictionary).get("estado_fuente", "")) != "validada":
		errores.append("La fuente de daño efectivo no quedó identificada como validada.")
	var resumen_partida: Dictionary = GameState.obtener_evidencias_progresion()
	for dominio in ["exploracion", "investigacion", "expediciones", "oficios", "combate", "relaciones_comercio"]:
		if not resumen_partida.has(dominio):
			errores.append("GameState no expuso el dominio de progresión %s." % dominio)

	var evidencias_completas: Dictionary = EVIDENCE_SCRIPT.construir_resumen(
		descubrimientos, expedicion, flags.get("progresion_evidencias_v1", {})
	)
	var nodos: Array[Dictionary] = [
		{
			"id": "cartografia_inicial",
			"dominio_id": "exploracion",
			"visible": true,
			"requisitos": {
				"evidencias": ["bioma:bosque"],
				"contadores": [{"dominio": "exploracion", "campo": "biomas_descubiertos", "minimo": 1}]
			}
		},
		{
			"id": "cartografia_avanzada",
			"dominio_id": "exploracion",
			"visible": true,
			"prerrequisitos": ["cartografia_inicial"],
			"requisitos": {
				"contadores": [{"dominio": "exploracion", "campo": "habitats_descubiertos", "minimo": 3}]
			}
		},
		{"id": "investigacion_oculta", "dominio_id": "investigacion", "visible": false},
		{"id": "nodo_sin_visibilidad", "dominio_id": "investigacion"},
		{
			"id": "oficio_practico",
			"dominio_id": "oficios",
			"visible": true,
			"efecto_tipo": "desbloquear_receta",
			"efecto_referencia": "receta_pan",
			"requisitos": {
				"evidencias": ["receta:receta_pan"],
				"contadores": [{"dominio": "oficios", "campo": "fabricaciones_exitosas", "minimo": 2}]
			}
		},
		{"id": "nodo_aprendido", "dominio_id": "combate", "visible": true},
		{
			"id": "tecnica_con_instructor",
			"dominio_id": "combate",
			"visible": true,
			"efecto_tipo": "desbloquear_receta",
			"efecto_referencia": "receta_tecnica",
			"fuente_aprendizaje": {"tipo": "instructor", "referencia": "maestro_combate"}
		}
	]
	var aprendidos := {"cartografia_inicial": true, "nodo_aprendido": true}
	var estados: Array[Dictionary] = SKILL_TREE_EVALUATOR.evaluar(nodos, evidencias_completas, aprendidos)
	var estados_por_id: Dictionary = {}
	for estado in estados:
		estados_por_id[str(estado.get("id", ""))] = estado
	if str(estados_por_id.get("cartografia_inicial", {}).get("estado", "")) != "aprendido":
		errores.append("El evaluador no respetó un nodo aprendido.")
	if str(estados_por_id.get("cartografia_avanzada", {}).get("estado", "")) != "bloqueado":
		errores.append("El evaluador no bloqueó un nodo con requisitos/prerrequisitos pendientes.")
	if (estados_por_id.get("cartografia_avanzada", {}).get("faltantes", []) as Array).has("prerrequisito:cartografia_inicial"):
		errores.append("El nodo avanzado marcó como faltante un prerrequisito ya aprendido.")
	if str(estados_por_id.get("investigacion_oculta", {}).get("estado", "")) != "desconocido":
		errores.append("El evaluador reveló un nodo marcado como oculto.")
	if str(estados_por_id.get("nodo_sin_visibilidad", {}).get("estado", "")) != "desconocido":
		errores.append("Un nodo sin visibilidad explícita se reveló por defecto.")
	if str(estados_por_id.get("oficio_practico", {}).get("estado", "")) != "disponible":
		errores.append("El evaluador no habilitó un nodo cuyos requisitos de oficio sí se cumplen.")
	if str(estados_por_id.get("nodo_aprendido", {}).get("estado", "")) != "aprendido":
		errores.append("El evaluador no conservó el estado aprendido.")
	var nodos_con_duplicado: Array[Dictionary] = [
		{"id": "duplicado", "visible": true},
		{"id": "duplicado", "visible": false}
	]
	if SKILL_TREE_EVALUATOR.evaluar(nodos_con_duplicado, {}, {}).size() != 1:
		errores.append("El evaluador procesó dos veces un ID de nodo duplicado.")

	var flags_efectos: Dictionary = {}
	var nodo_receta := {
		"id": "tecnica_panadera",
		"dominio_id": "oficios",
		"visible": true,
		"efecto_tipo": "desbloquear_receta",
		"efecto_referencia": "receta_pan_especial"
	}
	var receta_restringida := {
		"id": "receta_pan_especial",
		"propiedades": {"requiere_habilidad": true}
	}
	var receta_normal := {"id": "receta_pan_normal"}
	if not SKILL_TREE_EFFECTS.puede_aplicar(nodo_receta):
		errores.append("El servicio no reconoce el efecto de desbloqueo de receta.")
	if SKILL_TREE_EFFECTS.receta_disponible(receta_restringida, flags_efectos):
		errores.append("Una receta restringida apareció disponible antes de aprender la habilidad.")
	if not SKILL_TREE_EFFECTS.receta_disponible(receta_normal, flags_efectos):
		errores.append("Una receta antigua sin requisito explícito quedó bloqueada.")
	var efecto_receta: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, nodo_receta)
	if not bool(efecto_receta.get("ok", false)) or not bool(efecto_receta.get("cambiado", false)):
		errores.append("No aplicó el desbloqueo de receta en el estado de partida.")
	if not SKILL_TREE_EFFECTS.receta_disponible(receta_restringida, flags_efectos):
		errores.append("La receta siguió bloqueada después de aplicar su habilidad.")
	var efecto_repetido: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, nodo_receta)
	if not bool(efecto_repetido.get("ok", false)) or bool(efecto_repetido.get("cambiado", true)):
		errores.append("El efecto de desbloqueo no fue idempotente.")
	var efecto_desconocido: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, {
		"id": "efecto_no_disponible",
		"efecto_tipo": "volar",
		"efecto_referencia": "vuelo"
	})
	if bool(efecto_desconocido.get("ok", false)):
		errores.append("El servicio aplicó un efecto no implementado.")

	var flags_habilidades: Dictionary = {}
	var nodo_sin_efecto := {"id": "nodo_sin_efecto", "dominio_id": "oficios", "visible": true}
	var aprendizaje_sin_efecto: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, [nodo_sin_efecto], "nodo_sin_efecto", evidencias_completas
	)
	if bool(aprendizaje_sin_efecto.get("ok", false)) or aprendizaje_sin_efecto.get("motivo", "") != "efecto_no_implementado":
		errores.append("El estado permitió aprender un nodo sin efecto de gameplay implementado.")
	var aprendizaje_bloqueado: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "cartografia_avanzada", evidencias_completas
	)
	if bool(aprendizaje_bloqueado.get("ok", false)) or aprendizaje_bloqueado.get("motivo", "") != "nodo_no_disponible":
		errores.append("El estado permitió aprender una habilidad bloqueada.")
	if not SKILL_TREE_STATE.obtener_aprendidos(flags_habilidades).is_empty():
		errores.append("Un intento bloqueado modificó el estado persistente.")
	var aprendizaje_disponible: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "oficio_practico", evidencias_completas
	)
	if not bool(aprendizaje_disponible.get("ok", false)) or bool(aprendizaje_disponible.get("ya_aprendido", true)):
		errores.append("No permitió aprender un nodo con requisitos cumplidos.")
	var aprendidos_guardados := SKILL_TREE_STATE.obtener_aprendidos(flags_habilidades)
	if not bool(aprendidos_guardados.get("oficio_practico", false)):
		errores.append("El aprendizaje no quedó guardado en flags de partida.")
	var registros_guardados := SKILL_TREE_STATE.obtener_registros(flags_habilidades)
	var registro_oficio: Dictionary = registros_guardados.get("oficio_practico", {})
	if int(registro_oficio.get("aprendido_en_unix", 0)) <= 0:
		errores.append("El registro no guardó la fecha de aprendizaje.")
	var aprendizaje_repetido: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "oficio_practico", evidencias_completas
	)
	if not bool(aprendizaje_repetido.get("ok", false)) or not bool(aprendizaje_repetido.get("ya_aprendido", false)):
		errores.append("Aprender dos veces el mismo nodo no fue idempotente.")
	var fuente_ausente: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "tecnica_con_instructor", evidencias_completas
	)
	if bool(fuente_ausente.get("ok", false)) or fuente_ausente.get("motivo", "") != "fuente_aprendizaje_requerida":
		errores.append("El estado permitió aprender sin acudir a la fuente declarada.")
	var fuente_incorrecta: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "tecnica_con_instructor", evidencias_completas,
		{"tipo": "libro", "referencia": "maestro_combate"}
	)
	if bool(fuente_incorrecta.get("ok", false)):
		errores.append("El estado aceptó un tipo de fuente de aprendizaje incorrecto.")
	var fuente_correcta: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "tecnica_con_instructor", evidencias_completas,
		{"tipo": "instructor", "referencia": "maestro_combate"}
	)
	if not bool(fuente_correcta.get("ok", false)):
		errores.append("El estado rechazó la fuente de aprendizaje declarada.")
	var aprendizaje_inexistente: Dictionary = SKILL_TREE_STATE.aprender(
		flags_habilidades, nodos, "nodo_que_no_existe", evidencias_completas
	)
	if bool(aprendizaje_inexistente.get("ok", false)):
		errores.append("El estado aceptó aprender un nodo ajeno al catálogo.")
	var resumen_estado: Array[Dictionary] = SKILL_TREE_STATE.evaluar(nodos, evidencias_completas, flags_habilidades)
	var estado_oficio_final := ""
	for estado in resumen_estado:
		if str(estado.get("id", "")) == "oficio_practico":
			estado_oficio_final = str(estado.get("estado", ""))
	if estado_oficio_final != "aprendido":
		errores.append("El evaluador no reflejó el aprendizaje persistido.")

	var flags_efectos: Dictionary = {}
	var receta_bloqueada := {"id": "receta_tecnica", "propiedades": {"requiere_habilidad": true}}
	var receta_normal := {"id": "receta_comun"}
	if SKILL_TREE_EFFECTS.receta_disponible(receta_bloqueada, flags_efectos):
		errores.append("Una receta que requiere habilidad apareció antes de aprenderla.")
	if not SKILL_TREE_EFFECTS.receta_disponible(receta_normal, flags_efectos):
		errores.append("Una receta sin requisito nuevo dejó de estar disponible.")
	var nodo_desbloqueo := {
		"id": "tecnica_receta",
		"efecto_tipo": "desbloquear_receta",
		"efecto_referencia": "receta_tecnica"
	}
	if not SKILL_TREE_EFFECTS.puede_aplicar(nodo_desbloqueo):
		errores.append("El efecto de desbloqueo de receta no fue reconocido.")
	var efecto_receta: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, nodo_desbloqueo)
	if not bool(efecto_receta.get("ok", false)) or not bool(efecto_receta.get("cambiado", false)):
		errores.append("No se pudo registrar el desbloqueo de una receta.")
	if not SKILL_TREE_EFFECTS.receta_disponible(receta_bloqueada, flags_efectos):
		errores.append("La receta no quedó disponible después del efecto.")
	var flags_game_state_originales: Dictionary = GameState.world_state.flags.duplicate(true)
	GameState.world_state.flags = flags_efectos.duplicate(true)
	var crafting_ui := CRAFTING_SCRIPT.new()
	if bool(crafting_ui.call("_receta_habilitada_por_habilidad", receta_bloqueada)) != true:
		errores.append("CraftingUI no reflejó el desbloqueo de la receta.")
	if not bool(crafting_ui.call("_receta_habilitada_por_habilidad", receta_normal)):
		errores.append("CraftingUI bloqueó una receta sin requisito de habilidad.")
	crafting_ui.free()
	GameState.world_state.flags = flags_game_state_originales
	var efecto_repetido: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, nodo_desbloqueo)
	if not bool(efecto_repetido.get("ok", false)) or bool(efecto_repetido.get("cambiado", true)):
		errores.append("El desbloqueo repetido de receta no fue idempotente.")
	var flags_antes_efecto_invalido := flags_efectos.duplicate(true)
	var efecto_invalido: Dictionary = SKILL_TREE_EFFECTS.aplicar(flags_efectos, {
		"id": "efecto_no_soportado",
		"efecto_tipo": "inventar_capacidad",
		"efecto_referencia": "cualquier_cosa"
	})
	if bool(efecto_invalido.get("ok", false)) or flags_efectos != flags_antes_efecto_invalido:
		errores.append("Un efecto no implementado modificó el estado de la partida.")
	if errores.is_empty():
		print("PlayerProgressionEvidenceContract: PASS")
	else:
		for error in errores:
			push_error(error)
		print("PlayerProgressionEvidenceContract: FAIL")
	get_tree().quit(1 if not errores.is_empty() else 0)
