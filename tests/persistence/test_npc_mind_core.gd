extends Node

const MindScript = preload("res://scripts/gameplay/social/npc_mind.gd")
const ScheduleScript = preload("res://scripts/world/npc/npc_schedule_system.gd")
const Rules = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const RelationshipScript = preload("res://scripts/gameplay/social/relationship_system.gd")
const VoiceProfileScript = preload("res://scripts/gameplay/dialogue/npc_voice_profile.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const SaveRepositoryScript = preload("res://scripts/infrastructure/save_file_repository.gd")


class FakeGameState:
	extends Node
	var saved: Dictionary = {}
	var save_count: int = 0
	var conversations: Dictionary = {}
	var memories: Dictionary = {}
	var social_relations: Dictionary = {}

	func obtener_mentes_npc() -> Dictionary:
		return saved.duplicate(true)

	func guardar_mentes_npc(mentes: Dictionary) -> void:
		save_count += 1
		saved = mentes.duplicate(true)

	func obtener_conversaciones_npc() -> Dictionary:
		return conversations.duplicate(true)

	func guardar_conversaciones_npc(value: Dictionary) -> void:
		conversations = value.duplicate(true)

	func obtener_recuerdos_sociales() -> Dictionary:
		return memories.duplicate(true)

	func guardar_recuerdos_sociales(value: Dictionary) -> void:
		memories = value.duplicate(true)

	func obtener_relaciones_sociales() -> Dictionary:
		return social_relations.duplicate(true)

	func guardar_relaciones_sociales(value: Dictionary) -> void:
		social_relations = value.duplicate(true)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var dialogo_ivo: Array[Dictionary] = VoiceProfileScript.construir_dialogo_social(
		"ivo", "mara", "buscar_compania", 0
	)
	var dialogo_bruna: Array[Dictionary] = VoiceProfileScript.construir_dialogo_social(
		"bruna", "mara", "buscar_compania", 0
	)
	if dialogo_ivo.size() != 4 or dialogo_bruna.size() != 4:
		errores.append("Las conversaciones sociales no generaron cuatro intervenciones.")
	elif str(dialogo_ivo[0].get("texto", "")) == str(dialogo_bruna[0].get("texto", "")):
		errores.append("Ivo y Bruna recibieron la misma voz en una conversación cotidiana.")
	var noticia_dialogo: Array[Dictionary] = VoiceProfileScript.construir_dialogo_social(
		"narel", "saira", "compartir_noticia", 0, "cordial", "el mercado cerrará temprano"
	)
	if noticia_dialogo.size() != 4 or not str(noticia_dialogo[2].get("texto", "")).contains("el mercado cerrará temprano"):
		errores.append("La conversación de noticias no incorporó el dato conocido.")
	var dialogo_con_historia: Array[Dictionary] = VoiceProfileScript.construir_dialogo_social(
		"mara", "nima", "visitar_amigo", 0, "cercana", "", "Me quedé pensando en lo que hablamos la última vez."
	)
	if dialogo_con_historia.is_empty() or str(dialogo_con_historia[0].get("texto", "")) != "Me quedé pensando en lo que hablamos la última vez.":
		errores.append("La conversación no retomó la historia compartida de la pareja.")
	var dialogo_variante: Array[Dictionary] = VoiceProfileScript.construir_dialogo_social(
		"ivo", "mara", "buscar_compania", 1
	)
	if dialogo_variante.is_empty() or str(dialogo_variante[0].get("texto", "")) == str(dialogo_ivo[0].get("texto", "")):
		errores.append("La selección de variantes repitió la misma apertura.")
	var game_state := FakeGameState.new()
	var mind := MindScript.new() as NPCMindService
	mind.configurar(game_state)

	# Varias actualizaciones de NPC en el mismo tick deben producir una sola
	# copia persistente del conjunto de mentes, sin perder ningún habitante.
	game_state.save_count = 0
	mind.procesar_intervalo("batch_a", 0.25)
	mind.procesar_intervalo("batch_b", 0.25)
	mind.procesar_intervalo("batch_c", 0.25)
	await get_tree().process_frame
	if game_state.save_count != 1:
		errores.append("Las actualizaciones de varias mentes en un frame no se agruparon en una sola escritura.")
	for id_batch in ["batch_a", "batch_b", "batch_c"]:
		if not game_state.saved.has(id_batch):
			errores.append("La escritura agrupada perdió la mente de %s." % id_batch)

	# El camino sin snapshot debe producir exactamente el mismo avance temporal,
	# sin obligar al planificador a copiar la mente completa para descartar el retorno.
	var estado_normal := FakeGameState.new()
	var estado_rapido := FakeGameState.new()
	var mente_normal := MindScript.new() as NPCMindService
	var mente_rapida := MindScript.new() as NPCMindService
	mente_normal.configurar(estado_normal)
	mente_rapida.configurar(estado_rapido)
	var perfil_paridad := {
		"necesidades": {"socializacion": 42.0, "descanso": 18.0, "curiosidad": 26.0},
		"rasgos": {"sociabilidad": 0.75, "prudencia": 0.3}
	}
	mente_normal.registrar_personaje("paridad", perfil_paridad)
	mente_rapida.registrar_personaje("paridad", perfil_paridad)
	var satisfacciones_paridad := {"socializacion": 1.2, "descanso": 0.4}
	mente_normal.procesar_intervalo("paridad", 0.75, satisfacciones_paridad)
	mente_rapida.procesar_intervalo_sin_snapshot("paridad", 0.75, satisfacciones_paridad)
	var snapshot_normal := mente_normal.obtener_estado("paridad")
	var snapshot_rapido := mente_rapida.obtener_estado("paridad")
	if snapshot_normal.get("necesidades", {}) != snapshot_rapido.get("necesidades", {}):
		errores.append("El procesamiento sin snapshot cambió el cálculo de necesidades.")
	if snapshot_normal.get("estado_emocional", {}) != snapshot_rapido.get("estado_emocional", {}):
		errores.append("El procesamiento sin snapshot cambió el estado emocional.")
	var necesidades_aisladas := mente_rapida.obtener_necesidades("paridad")
	necesidades_aisladas["socializacion"] = 0.0
	if float(mente_rapida.obtener_necesidades("paridad").get("socializacion", -1.0)) <= 0.0:
		errores.append("obtener_necesidades expuso una referencia mutable del estado guardado.")
	await get_tree().process_frame
	if estado_normal.saved.get("paridad", {}).get("necesidades", {}) != estado_rapido.saved.get("paridad", {}).get("necesidades", {}):
		errores.append("La persistencia del camino sin snapshot no coincide con el camino público.")
	mente_normal.free()
	mente_rapida.free()
	estado_normal.free()
	estado_rapido.free()

	var perfil := {
		"rasgos": {"sociabilidad": 0.9, "curiosidad": 0.8},
		"necesidades": {"socializacion": 70.0, "descanso": 15.0}
	}
	var estado := mind.registrar_personaje("Ivo", perfil)

	var perfil_social := mind.registrar_personaje("Narel", {"rasgos": {"sociabilidad": 80.0}})
	if not is_equal_approx(float(perfil_social.get("rasgos", {}).get("sociabilidad", 0.0)), 0.8):
		errores.append("Los rasgos sociales en escala 0-100 no se normalizaron.")
	if not is_equal_approx(float(estado.get("necesidades", {}).get("socializacion", 0.0)), 70.0):
		errores.append("El perfil inicial no aplicó sus necesidades.")
	if not is_equal_approx(float(estado.get("rasgos", {}).get("sociabilidad", 0.0)), 0.9):
		errores.append("El perfil inicial no aplicó sus rasgos.")
	if estado.get("aprendizaje", {}) != {}:
		errores.append("Un personaje nuevo debe empezar sin preferencias aprendidas.")

	# Supabase conserva autoridad sobre la identidad; la partida conserva
	# las experiencias individuales al refrescar esos rasgos.
	mind.registrar_personaje("perfil_actualizable", {"rasgos": {"sociabilidad": 20.0, "prudencia": 80.0, "independencia": 95.0}})
	mind.registrar_resultado_actividad("perfil_actualizable", "leer", 0.8, "ocio", "2026:11:16")
	var perfil_refrescado := mind.registrar_personaje(
		"perfil_actualizable",
		{"rasgos": {"sociabilidad": 75.0, "prudencia": 35.0}}
	)
	var rasgos_refrescados: Dictionary = perfil_refrescado.get("rasgos", {})
	if not is_equal_approx(float(rasgos_refrescados.get("sociabilidad", 0.0)), 0.75):
		errores.append("El perfil canónico no actualizó la sociabilidad tras cambiar en Supabase.")
	if not is_equal_approx(float(rasgos_refrescados.get("prudencia", 0.0)), 0.35):
		errores.append("El perfil canónico no actualizó la prudencia tras cambiar en Supabase.")
	if not is_equal_approx(float(rasgos_refrescados.get("independencia", 0.0)), 0.5):
		errores.append("Un rasgo ausente del perfil canónico conservó un valor antiguo en vez de volver a neutral.")
	if not is_equal_approx(mind.obtener_preferencia_actividad("perfil_actualizable", "leer"), 0.2):
		errores.append("Actualizar la identidad borró o alteró el aprendizaje acumulado.")
	if mind.obtener_fuerza_habito("perfil_actualizable", "leer", "ocio") <= 0.0:
		errores.append("Actualizar la identidad borró el hábito aprendido.")

	# Dos NPC con las mismas necesidades pueden preferir actividades distintas
	# cuando sus rasgos canónicos difieren.
	mind.registrar_personaje("perfil_independiente", {
		"rasgos": {"independencia": 95.0, "sociabilidad": 10.0}
	})
	mind.registrar_personaje("perfil_social", {
		"rasgos": {"independencia": 10.0, "sociabilidad": 95.0}
	})
	var actividad_independiente := {
		"id": "actividad_independiente",
		"necesidades": {"autonomia": 0.5},
		"afinidad_rasgos": {"independencia": 0.95}
	}
	var actividad_social := {
		"id": "actividad_social",
		"necesidades": {"autonomia": 0.5},
		"afinidad_rasgos": {"sociabilidad": 0.95}
	}
	var afinidad_independiente := mind.evaluar_actividad(
		"perfil_independiente", actividad_independiente
	)
	var afinidad_social_para_independiente := mind.evaluar_actividad(
		"perfil_independiente", actividad_social
	)
	var afinidad_social := mind.evaluar_actividad("perfil_social", actividad_social)
	var afinidad_independiente_para_social := mind.evaluar_actividad(
		"perfil_social", actividad_independiente
	)
	if float(afinidad_independiente.get("componentes", {}).get("personalidad", 0.0)) <= float(afinidad_social_para_independiente.get("componentes", {}).get("personalidad", 0.0)):
		errores.append("La independencia alta no favoreció la actividad autónoma.")
	if float(afinidad_social.get("componentes", {}).get("personalidad", 0.0)) <= float(afinidad_independiente_para_social.get("componentes", {}).get("personalidad", 0.0)):
		errores.append("La sociabilidad alta no favoreció la actividad social.")

	# Declarar más rasgos no puede inflar la puntuación por acumulación.
	var afinidad_varios_rasgos := mind.evaluar_actividad("perfil_independiente", {
		"id": "afinidad_varios_rasgos",
		"afinidad_rasgos": {
			"independencia": 0.95,
			"sociabilidad": 0.1,
			"curiosidad": 0.5
		}
	})
	var afinidad_un_rasgo := mind.evaluar_actividad("perfil_independiente", {
		"id": "afinidad_un_rasgo",
		"afinidad_rasgos": {"independencia": 0.95}
	})
	if not is_equal_approx(
		float(afinidad_varios_rasgos.get("componentes", {}).get("personalidad", 0.0)),
		float(afinidad_un_rasgo.get("componentes", {}).get("personalidad", 0.0))
	):
		errores.append("Añadir afinidades coincidentes no debe multiplicar artificialmente el peso de personalidad.")

	# El empate no depende del orden accidental del catálogo. La identidad y
	# el número de decisión producen el mismo desempate estable en ambas copias.
	var estado_empate_a := FakeGameState.new()
	var estado_empate_b := FakeGameState.new()
	var mente_empate_a := MindScript.new() as NPCMindService
	var mente_empate_b := MindScript.new() as NPCMindService
	mente_empate_a.configurar(estado_empate_a)
	mente_empate_b.configurar(estado_empate_b)
	mente_empate_a.registrar_personaje("npc_empate")
	mente_empate_b.registrar_personaje("npc_empate")
	var opciones_empate := [{"id": "alternativa_a"}, {"id": "alternativa_b"}]
	var decision_empate_a := mente_empate_a.elegir_actividad("npc_empate", opciones_empate)
	var opciones_empate_invertidas := [{"id": "alternativa_b"}, {"id": "alternativa_a"}]
	var decision_empate_b := mente_empate_b.elegir_actividad("npc_empate", opciones_empate_invertidas)
	if str(decision_empate_a.get("actividad", "")) != str(decision_empate_b.get("actividad", "")):
		errores.append("El desempate de actividades equivalentes dependió del orden del catálogo.")
	mente_empate_a.free()
	mente_empate_b.free()
	estado_empate_a.free()
	estado_empate_b.free()

	# Comprueba la decisión final, no sólo el componente de puntuación:
	# dos habitantes con necesidades iguales deben poder escoger alternativas distintas.
	var alternativas_personalidad := [
		{
			"id": "tarea_independiente",
			"necesidades": {"autonomia": 0.5},
			"afinidad_rasgos": {"independencia": 0.95}
		},
		{
			"id": "actividad_social",
			"necesidades": {"autonomia": 0.5},
			"afinidad_rasgos": {"sociabilidad": 0.95}
		}
	]
	var decision_independiente := mind.elegir_actividad(
		"perfil_independiente", alternativas_personalidad
	)
	var decision_social := mind.elegir_actividad("perfil_social", alternativas_personalidad)
	if str(decision_independiente.get("actividad", "")) != "tarea_independiente":
		errores.append("La personalidad independiente no cambió la elección autónoma.")
	if str(decision_social.get("actividad", "")) != "actividad_social":
		errores.append("La personalidad sociable no cambió la elección social.")

	# La personalidad orienta entre alternativas, pero no debe imponerse a una
	# necesidad crítica. Se enfrenta una actividad muy afín con otra que cubre descanso urgente.
	mind.modificar_necesidad("perfil_independiente", "descanso", 90.0)
	mind.establecer_objetivo("perfil_independiente", {
		"id": "meta_personal",
		"actividad": "actividad_de_su_personalidad",
		"prioridad": 1.0
	})
	var decision_necesidad_urgente := mind.elegir_actividad("perfil_independiente", [
		{
			"id": "actividad_de_su_personalidad",
			"necesidades": {"autonomia": 0.5},
			"afinidad_rasgos": {"independencia": 1.0, "curiosidad": 1.0}
		},
		{"id": "descanso_critico", "necesidades": {"descanso": 1.0}}
	])
	if str(decision_necesidad_urgente.get("actividad", "")) != "descanso_critico":
		errores.append("La personalidad desplazó una necesidad de descanso crítica.")

	# La cantidad de etiquetas de necesidad no debe inflar una actividad:
	# varias necesidades con la misma presión producen una media ponderada.
	mind.registrar_personaje("necesidades_equilibradas", {
		"necesidades": {"curiosidad": 40.0, "diversion": 40.0}
	})
	var necesidad_unica := mind.evaluar_actividad("necesidades_equilibradas", {
		"id": "necesidad_unica",
		"necesidades": {"curiosidad": 1.0}
	})
	var necesidades_combinadas := mind.evaluar_actividad("necesidades_equilibradas", {
		"id": "necesidades_combinadas",
		"necesidades": {"curiosidad": 1.0, "diversion": 1.0}
	})
	if not is_equal_approx(
		float(necesidad_unica.get("componentes", {}).get("necesidades", 0.0)),
		float(necesidades_combinadas.get("componentes", {}).get("necesidades", 0.0))
	):
		errores.append("Añadir etiquetas de necesidades equivalentes infló artificialmente la actividad.")

	# La urgencia debe crecer más deprisa en el tramo crítico para que una
	# necesidad al 95% no compita en igualdad con una al 70%.
	mind.registrar_personaje("necesidad_moderada", {"necesidades": {"descanso": 70.0}})
	mind.registrar_personaje("necesidad_critica", {"necesidades": {"descanso": 95.0}})
	var puntuacion_moderada := mind.evaluar_actividad("necesidad_moderada", {
		"id": "descansar",
		"necesidades": {"descanso": 1.0}
	})
	var puntuacion_critica := mind.evaluar_actividad("necesidad_critica", {
		"id": "descansar",
		"necesidades": {"descanso": 1.0}
	})
	if float(puntuacion_critica.get("componentes", {}).get("necesidades", 0.0)) <= float(puntuacion_moderada.get("componentes", {}).get("necesidades", 0.0)):
		errores.append("La presión crítica no recibió más prioridad que una necesidad moderada.")

	# Prudencia y agresividad modifican la tolerancia al riesgo sin anularla.
	mind.registrar_personaje("perfil_prudente", {
		"rasgos": {"prudencia": 0.95, "agresividad": 0.1}
	})
	mind.registrar_personaje("perfil_impulsivo", {
		"rasgos": {"prudencia": 0.1, "agresividad": 0.95}
	})
	var riesgo_prudente := mind.evaluar_actividad("perfil_prudente", {
		"id": "explorar_riesgoso",
		"riesgo": 60.0
	})
	var riesgo_impulsivo := mind.evaluar_actividad("perfil_impulsivo", {
		"id": "explorar_riesgoso",
		"riesgo": 60.0
	})
	var penalizacion_prudente := float(riesgo_prudente.get("componentes", {}).get("riesgo", 0.0))
	var penalizacion_impulsiva := float(riesgo_impulsivo.get("componentes", {}).get("riesgo", 0.0))
	if penalizacion_prudente >= penalizacion_impulsiva:
		errores.append("La prudencia no aumentó la cautela ante una actividad arriesgada.")
	if penalizacion_impulsiva >= 0.0:
		errores.append("Un perfil impulsivo no debe ignorar por completo el riesgo.")
	var opciones_riesgo := [
		{"id": "explorar_riesgoso", "riesgo": 60.0, "prioridad": 100.0},
		{"id": "actividad_segura", "riesgo": 0.0}
	]
	var eleccion_prudente := mind.elegir_actividad("perfil_prudente", opciones_riesgo)
	var eleccion_impulsiva := mind.elegir_actividad("perfil_impulsivo", opciones_riesgo)
	if str(eleccion_prudente.get("actividad", "")) != "actividad_segura":
		errores.append("El perfil prudente no eligió la alternativa segura ante una recompensa comparable.")
	if str(eleccion_impulsiva.get("actividad", "")) != "explorar_riesgoso":
		errores.append("El perfil impulsivo no mostró una tolerancia al riesgo distinta en la decisión final.")

	# La capa de agenda debe transferir todos los rasgos disponibles, pero no
	# completar con valores inventados los que el perfil canónico no contiene.
	var rasgos_transferidos := ScheduleScript.obtener_rasgos_personalidad({
		"sociabilidad": 80.0,
		"independencia": 90.0,
		"disciplina": 75.0,
		"prudencia": 95.0,
		"agresividad": 10.0,
		"rasgo_no_reconocido": 100.0
	})
	if not rasgos_transferidos.has("independencia") or not rasgos_transferidos.has("disciplina"):
		errores.append("La agenda descartó independencia o disciplina al transferir la personalidad.")
	if not rasgos_transferidos.has("prudencia") or not rasgos_transferidos.has("agresividad"):
		errores.append("La agenda descartó los rasgos que modulan la tolerancia al riesgo.")
	if rasgos_transferidos.has("rasgo_no_reconocido") or rasgos_transferidos.has("curiosidad"):
		errores.append("La agenda inventó o aceptó un rasgo no presente en el perfil.")

	mind.avanzar_tiempo("ivo", 2.0)
	var tras_tiempo := mind.obtener_necesidades("ivo")
	if float(tras_tiempo.get("descanso", 0.0)) <= 15.0:
		errores.append("El descanso no aumentó con el paso del tiempo.")

	mind.aplicar_satisfaccion("ivo", {"descanso": 12.0, "socializacion": 20.0})
	var tras_descanso := mind.obtener_necesidades("ivo")
	if float(tras_descanso.get("descanso", 100.0)) >= float(tras_tiempo.get("descanso", 0.0)):
		errores.append("La satisfacción no redujo la necesidad.")

	var antes_intervalo := mind.obtener_necesidades("ivo")
	mind.procesar_intervalo("ivo", 1.0, {"descanso": 2.0, "socializacion": 1.0})
	var despues_intervalo := mind.obtener_necesidades("ivo")
	if float(despues_intervalo.get("descanso", 0.0)) >= float(antes_intervalo.get("descanso", 100.0)):
		errores.append("La actividad de descanso no redujo la presión durante el intervalo.")
	if float(despues_intervalo.get("curiosidad", 0.0)) <= float(antes_intervalo.get("curiosidad", 0.0)):
		errores.append("Las necesidades sin satisfacción no evolucionaron con el tiempo.")
	var emociones: Dictionary = mind.obtener_estado("ivo").get("estado_emocional", {})
	if not emociones.has("animo") or not emociones.has("estres") or not emociones.has("energia"):
		errores.append("El estado emocional no se actualizó con las necesidades.")

	var actividades: Array = [
		{"id": "leer", "necesidades": {"curiosidad": 1.0}, "afinidad_rasgos": {"curiosidad": 0.8}},
		{"id": "charlar", "necesidades": {"socializacion": 1.0}, "afinidad_rasgos": {"sociabilidad": 0.9}},
		{"id": "trabajar", "prioridad": 10.0, "coste": 20.0}
	]
	var eleccion := mind.elegir_actividad("ivo", actividades)
	if str(eleccion.get("actividad", "")) != "charlar":
		errores.append("La selección no priorizó la necesidad social y la personalidad.")
	var afinidad_emocional := mind.evaluar_actividad("ivo", {
		"id": "descansar",
		"afinidad_emocional": {"animo": 0.5, "estres": 0.1, "energia": 0.75}
	})
	if float(afinidad_emocional.get("componentes", {}).get("estado_emocional", 0.0)) <= 0.0:
		errores.append("El estado emocional no influyó en la afinidad de una actividad.")

	var lugar_sin_experiencia := mind.evaluar_actividad("ivo", {
		"id": "pasear",
		"ubicacion_clave": "plaza"
	})
	var afinidad_lugar_inicial := float(lugar_sin_experiencia.get("componentes", {}).get("memoria_lugar", 0.0))
	mind.registrar_resultado_lugar("ivo", "plaza", 1.0)
	var afinidad_lugar_positiva := mind.evaluar_actividad("ivo", {
		"id": "pasear_despues",
		"ubicacion_clave": "plaza"
})
	var afinidad_lugar_negativa := mind.evaluar_actividad("ivo", {
		"id": "visitar_otro_sitio",
		"ubicacion_clave": "forja"
	})
	if afinidad_lugar_inicial != 0.0:
		errores.append("Un NPC nuevo no debe tener preferencias previas por lugares.")
	if float(afinidad_lugar_positiva.get("componentes", {}).get("memoria_lugar", 0.0)) <= 0.0:
		errores.append("Una experiencia positiva no aumentó la afinidad por el lugar.")
	if float(afinidad_lugar_negativa.get("componentes", {}).get("memoria_lugar", 0.0)) != 0.0:
		errores.append("La experiencia en un lugar afectó a otro lugar distinto.")
	mind.registrar_resultado_lugar("ivo", "plaza", -1.0)
	if mind.obtener_preferencia_lugar("ivo", "plaza") >= 0.0:
		errores.append("Una experiencia negativa no redujo la preferencia por el lugar.")
	# La persistencia se agrupa al final del frame; esperar antes de simular
	# una recarga evita confundir una escritura diferida con pérdida de datos.
	await get_tree().process_frame
	var mind_lugar_recargada := MindScript.new() as NPCMindService
	mind_lugar_recargada.configurar(game_state)
	if not is_equal_approx(mind_lugar_recargada.obtener_preferencia_lugar("ivo", "plaza"), mind.obtener_preferencia_lugar("ivo", "plaza")):
		errores.append("La memoria de lugares no sobrevivió a la recarga.")
	mind_lugar_recargada.free()


	var eleccion_variedad_1 := mind.elegir_actividad("ivo", [
		{"id": "leer"},
		{"id": "pasear"}
	])
	var eleccion_variedad_2 := mind.elegir_actividad("ivo", [
		{"id": "leer"},
		{"id": "pasear"}
	])
	var actividad_variedad_1 := str(eleccion_variedad_1.get("actividad", ""))
	var actividad_variedad_2 := str(eleccion_variedad_2.get("actividad", ""))
	if actividad_variedad_1.is_empty() or actividad_variedad_2.is_empty() or actividad_variedad_1 == actividad_variedad_2:
		errores.append("La memoria reciente no favoreció una alternativa equivalente.")
	var penalizacion_repeticion := mind.evaluar_actividad("ivo", {"id": "pasear"})
	if float(penalizacion_repeticion.get("componentes", {}).get("variedad", 0.0)) >= 0.0:
		errores.append("La actividad recién elegida no recibió una penalización de repetición.")
	var historial_variedad: Array = mind.obtener_estado("ivo").get("historial_actividades", [])
	if historial_variedad.size() > 4 or str(historial_variedad[0]) != actividad_variedad_2:
		errores.append("El historial reciente no conservó el orden de las decisiones ni su límite.")
	mind.modificar_necesidad("ivo", "descanso", 80.0)
	var eleccion_urgente := mind.elegir_actividad("ivo", [
		{"id": "descansar_urgente", "necesidades": {"descanso": 1.0}},
		{"id": "actividad_ligera"}
	])
	if str(eleccion_urgente.get("actividad", "")) != "descansar_urgente":
		errores.append("La variedad desplazó una necesidad claramente urgente.")


	var fuerza_habito_inicial := mind.obtener_fuerza_habito("ivo", "pasear", "manana")
	for dia_habito in ["100", "101", "102"]:
		mind.registrar_resultado_actividad("ivo", "pasear", 0.8, "manana", dia_habito)
	var fuerza_habito_consolidado := mind.obtener_fuerza_habito("ivo", "pasear", "manana")
	if fuerza_habito_inicial != 0.0 or fuerza_habito_consolidado <= 0.0:
		errores.append("La repetición en días distintos no consolidó un hábito.")
	if mind.obtener_fuerza_habito("ivo", "pasear", "noche") != 0.0:
		errores.append("Un hábito de mañana influyó indebidamente en el contexto nocturno.")
	var dias_antes_repeticion := int(mind.obtener_estado("ivo").get("habitos", {}).get("pasear|manana", {}).get("dias_practicados", 0))
	mind.registrar_resultado_actividad("ivo", "pasear", 0.8, "manana", "102")
	var dias_despues_repeticion := int(mind.obtener_estado("ivo").get("habitos", {}).get("pasear|manana", {}).get("dias_practicados", 0))
	if dias_antes_repeticion != dias_despues_repeticion:
		errores.append("Varias ejecuciones en un mismo día contaron como días de hábito distintos.")

	mind.registrar_resultado_actividad("ivo", "pasear", 0.7, "archivo", "102")
	mind.registrar_resultado_actividad("ivo", "pasear", 0.7, "archivo", "120")
	var habito_antiguo: Dictionary = mind.obtener_estado("ivo").get("habitos", {}).get("pasear|manana", {})
	if int(habito_antiguo.get("dias_sin_practicar", 0)) != 18:
		errores.append("Los hábitos no acumularon todos los días transcurridos sin práctica.")
	if mind.obtener_fuerza_habito("ivo", "pasear", "manana") != 0.0:
		errores.append("Un hábito no perdió vigencia después de más de catorce días sin práctica.")
	if MindScript.calcular_dias_transcurridos_habito("120", "110") != 0:
		errores.append("Un retroceso del calendario no debe envejecer los hábitos.")
	mind.actualizar_dia_habitos("ivo", "140")
	var dias_sin_practicar := int(
		mind.obtener_estado("ivo").get("habitos", {}).get("pasear|manana", {}).get(
			"dias_sin_practicar", 0
		)
	)
	if dias_sin_practicar != 38:
		errores.append("El cambio de día no envejeció los hábitos aunque no hubiera otra experiencia.")
	mind.actualizar_dia_habitos("ivo", "140")
	var dias_tras_mismo_dia := int(
		mind.obtener_estado("ivo").get("habitos", {}).get("pasear|manana", {}).get(
			"dias_sin_practicar", 0
		)
	)
	if dias_tras_mismo_dia != 38:
		errores.append("El mismo día del mundo envejeció los hábitos más de una vez.")
	mind.actualizar_dia_habitos("ivo", "110")
	var estado_reanclado: Dictionary = mind.obtener_estado("ivo")
	var habito_reanclado: Dictionary = estado_reanclado.get("habitos", {}).get("pasear|manana", {})
	if (
		int(habito_reanclado.get("dias_sin_practicar", 0)) != 38
		or str(estado_reanclado.get("ultimo_dia_habitos", "")) != "110"
	):
		errores.append("Retroceder el calendario debe reanclar la fecha sin penalizar hábitos.")
	mind.actualizar_dia_habitos("ivo", "111")
	var estado_tras_reanclaje: Dictionary = mind.obtener_estado("ivo")
	var habito_tras_reanclaje: Dictionary = estado_tras_reanclaje.get("habitos", {}).get("pasear|manana", {})
	if int(habito_tras_reanclaje.get("dias_sin_practicar", 0)) != 39:
		errores.append("El desgaste de hábitos no se reanudó tras reanclar el calendario.")

	await get_tree().process_frame
	var mind_habito_recargada := MindScript.new() as NPCMindService
	mind_habito_recargada.configurar(game_state)
	var habito_recargado: Dictionary = mind_habito_recargada.obtener_estado(
		"ivo"
	).get("habitos", {}).get("pasear|manana", {})
	if (
		int(habito_recargado.get("dias_practicados", 0)) != 3
		or int(habito_recargado.get("dias_sin_practicar", 0)) != 39
	):
		errores.append("El historial y el desgaste del hábito no sobrevivieron a la recarga.")

	var preferencia_inicial := mind.registrar_resultado_actividad("ivo", "charlar", 1.0)
	if preferencia_inicial <= 0.0 or preferencia_inicial >= 1.0:
		errores.append("Una experiencia positiva no produjo aprendizaje gradual.")
	var preferencia_negativa := mind.registrar_resultado_actividad("ivo", "charlar", -1.0)
	if preferencia_negativa >= preferencia_inicial:
		errores.append("Una experiencia negativa no modificó la preferencia aprendida.")

	# El aprendizaje debe adaptarse a una etapa nueva aunque acumule muchas
	# experiencias antiguas en sentido contrario.
	mind.registrar_personaje("aprendizaje_adaptable")
	for _i in range(12):
		mind.registrar_resultado_actividad("aprendizaje_adaptable", "actividad", 1.0)
	var preferencia_tras_etapa_positiva := mind.obtener_preferencia_actividad(
		"aprendizaje_adaptable", "actividad"
	)
	for _i in range(6):
		mind.registrar_resultado_actividad("aprendizaje_adaptable", "actividad", -1.0)
	var preferencia_tras_etapa_negativa := mind.obtener_preferencia_actividad(
		"aprendizaje_adaptable", "actividad"
	)
	if preferencia_tras_etapa_positiva <= 0.0 or preferencia_tras_etapa_negativa >= 0.0:
		errores.append("El aprendizaje quedó anclado a experiencias antiguas en vez de adaptarse a la etapa reciente.")
	for _i in range(6):
		mind.registrar_resultado_actividad("aprendizaje_adaptable", "actividad", 1.0)
	if mind.obtener_preferencia_actividad("aprendizaje_adaptable", "actividad") <= 0.0:
		errores.append("El aprendizaje no recuperó la preferencia tras una etapa reciente positiva.")

	if not mind.establecer_objetivo("ivo", {"id": "visitar_mara", "prioridad": 0.8, "tipo": "social"}):
		errores.append("No se pudo establecer un objetivo.")
	var actividad_objetivo := mind.evaluar_actividad("ivo", {
		"id": "visitar_mara",
		"prioridad": 0.0
	})
	if float(actividad_objetivo.get("componentes", {}).get("objetivos", 0.0)) <= 0.0:
		errores.append("Un objetivo activo no influyó en la evaluación de una actividad relacionada.")

	mind.registrar_personaje("objetivo_etiquetado")
	mind.establecer_objetivo("objetivo_etiquetado", {
		"id": "objetivo_vida",
		"prioridad": 0.7,
		"etiquetas": [" TRABAJO "]
	})
	var actividad_etiquetada := mind.evaluar_actividad("objetivo_etiquetado", {
		"id": "tarea_del_taller",
		"etiquetas": ["Trabajo"]
	})
	if float(actividad_etiquetada.get("componentes", {}).get("objetivos", 0.0)) <= 0.0:
		errores.append("Las etiquetas de objetivos no coincidieron al variar mayúsculas o espacios.")

	if mind.obtener_objetivos_activos("ivo").size() != 1:
		errores.append("El objetivo activo no se conservó.")
	if not mind.completar_objetivo("ivo", "visitar_mara"):
		errores.append("No se pudo completar el objetivo.")
	if not mind.obtener_objetivos_activos("ivo").is_empty():
		errores.append("Un objetivo completado siguió activo.")
	for indice_objetivo in range(7):
		var id_objetivo := "objetivo_social_%s" % indice_objetivo
		if not mind.establecer_objetivo("ivo", {"id": id_objetivo, "tipo": "social", "prioridad": 0.6}):
			errores.append("No se pudo registrar el objetivo social %s." % indice_objetivo)
			break
		if not mind.completar_objetivo("ivo", id_objetivo):
			errores.append("No se pudo cerrar el objetivo social %s." % indice_objetivo)
			break
	if not mind.establecer_objetivo("ivo", {"id": "visitar_ivo_amigo", "tipo": "visitar_amigo", "prioridad": 0.8}):
		errores.append("Los objetivos completados bloquearon nuevos objetivos sociales.")

	await get_tree().process_frame
	var persistido: Dictionary = game_state.saved.get("ivo", {})
	if persistido.is_empty():
		errores.append("El estado mental no se escribió en GameState.")

	var mind_recargada := MindScript.new() as NPCMindService
	mind_recargada.configurar(game_state)
	var estado_recargado := mind_recargada.obtener_estado("ivo")
	if estado_recargado != mind.obtener_estado("ivo"):
		errores.append("El estado mental no sobrevivió a la recarga desde GameState.")

	var cantidad_preferencias := (estado_recargado.get("aprendizaje", {}) as Dictionary).size()
	if cantidad_preferencias != 2:
		errores.append("Las dos preferencias aprendidas no se persistieron correctamente.")

	var relationship := RelationshipScript.new() as RelationshipSystemService
	relationship._game_state = game_state
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "festival_plaza",
		"tipo": "noticia",
		"compartible": true,
		"titulo": "Preparativos del festival",
		"fuente": "ivo"
	})
	if relationship.conoce_conocimiento_npc("mara", "festival_plaza"):
		errores.append("Un NPC conoció una noticia que nunca recibió.")
	if not relationship.transmitir_conocimiento_npc("ivo", "mara", "festival_plaza", {"motivo": "test"}):
		errores.append("No se pudo transmitir una noticia entre habitantes.")
	if not relationship.conoce_conocimiento_npc("mara", "festival_plaza"):
		errores.append("La noticia compartida no quedó registrada en la memoria del destinatario.")
	if str(relationship.obtener_evaluacion_creencia_npc("mara", "festival_plaza").get("estado", "")) != "sospecha":
		errores.append("Una noticia transmitida se registró como testimonio confirmado en vez de sospecha.")
	var confianza_testimonio_inicial := float(relationship.obtener_evaluacion_creencia_npc("mara", "festival_plaza").get("confianza", 0.0))
	if not relationship.transmitir_conocimiento_npc("ivo", "mara", "festival_plaza", {"motivo": "repeticion"}):
		errores.append("Repetir una noticia ya conocida se informó como fallo de transmisión.")
	var confianza_testimonio_repetido := float(relationship.obtener_evaluacion_creencia_npc("mara", "festival_plaza").get("confianza", 0.0))
	if not is_equal_approx(confianza_testimonio_inicial, confianza_testimonio_repetido):
		errores.append("Repetir el testimonio de la misma persona aumentó la confianza.")

	# Las transmisiones desde fuentes distintas conservan sus rutas de procedencia.
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "rutas_independientes",
		"tipo": "noticia",
		"compartible": true,
		"fuente": "viajero_1",
		"cadena_transmision": [{"de": "viajero_1", "a": "ivo"}]
	})
	if not relationship.transmitir_conocimiento_npc("ivo", "mara", "rutas_independientes"):
		errores.append("No se transmitió la primera ruta de conocimiento.")
	relationship.registrar_conocimiento_npc("narel", {
		"clave": "rutas_independientes",
		"tipo": "noticia",
		"compartible": true,
		"fuente": "guardia_2",
		"cadena_transmision": [{"de": "guardia_2", "a": "narel"}]
	})
	if not relationship.transmitir_conocimiento_npc("narel", "mara", "rutas_independientes"):
		errores.append("No se transmitió la segunda ruta de conocimiento.")
	var conocimiento_rutas := relationship.obtener_conocimiento_npc("mara", "rutas_independientes")
	var rutas_variant: Variant = conocimiento_rutas.get("rutas_transmision", [])
	if not rutas_variant is Array or (rutas_variant as Array).size() != 2:
		errores.append("La segunda fuente reemplazó la ruta de transmisión que Mara ya conocía.")
	else:
		var firmas_rutas := JSON.stringify(rutas_variant)
		if not firmas_rutas.contains("viajero_1") or not firmas_rutas.contains("guardia_2"):
			errores.append("Las rutas conservadas no identifican ambas fuentes originales.")
	if not relationship.transmitir_conocimiento_npc("ivo", "mara", "rutas_independientes"):
		errores.append("Repetir una transmisión válida se informó como fallo.")
	var rutas_tras_repeticion: Variant = relationship.obtener_conocimiento_npc(
		"mara", "rutas_independientes"
	).get("rutas_transmision", [])
	if not rutas_tras_repeticion is Array or (rutas_tras_repeticion as Array).size() != 2:
		errores.append("Repetir una ruta creó una procedencia duplicada.")

	# La asistencia a un evento comunitario produce conocimiento por observación directa.
	var observacion_evento := {
		"clave": "mercado_vecinal",
		"evento_id": "mercado_vecinal:2026:18",
		"nombre": "Mercado vecinal",
		"aviso": "Los vecinos se reunieron en la plaza."
	}
	if not relationship.registrar_observacion_evento_npc("mara", observacion_evento, "2026:18"):
		errores.append("La asistencia al mercado no generó una observación directa.")
	if relationship.registrar_observacion_evento_npc("mara", observacion_evento, "2026:18"):
		errores.append("La misma asistencia generó dos observaciones independientes.")
	var recuerdo_evento := relationship.obtener_evaluacion_creencia_npc(
		"mara", "evento_comunitario:mercado_vecinal:2026:18"
	)
	if str(recuerdo_evento.get("estado", "")) != "conocimiento_sostenido":
		errores.append("La observación directa no quedó diferenciada de un rumor.")

	# La confianza de cada NPC depende de evidencias independientes, no de ecos.
	if not relationship.registrar_evidencia_conocimiento_npc("mara", "festival_plaza", {
		"fuente_id": "viajero_1",
		"tipo": "rumor",
		"direccion": "apoya"
	}):
		errores.append("No se registró la primera evidencia del rumor.")
	if relationship.registrar_evidencia_conocimiento_npc("mara", "festival_plaza", {
		"fuente_id": "viajero_1",
		"tipo": "testimonio",
		"direccion": "apoya"
	}):
		errores.append("Una misma fuente aumentó la confianza al repetir su relato.")
	if not relationship.registrar_evidencia_conocimiento_npc("mara", "festival_plaza", {
		"fuente_id": "guardia_2",
		"tipo": "observacion",
		"direccion": "apoya"
	}):
		errores.append("No se registró una observación independiente.")
	var creencia_corroborrada := relationship.obtener_evaluacion_creencia_npc("mara", "festival_plaza")
	if str(creencia_corroborrada.get("estado", "")) != "conocimiento_sostenido":
		errores.append("Evidencias independientes no elevaron la creencia corroborada.")
	if not relationship.registrar_evidencia_conocimiento_npc("mara", "festival_plaza", {
		"fuente_id": "inspector_3",
		"tipo": "prueba",
		"direccion": "contradice"
	}):
		errores.append("No se registró evidencia contradictoria.")
	var creencia_revisada := relationship.obtener_evaluacion_creencia_npc("mara", "festival_plaza")
	if float(creencia_revisada.get("confianza", 1.0)) >= float(creencia_corroborrada.get("confianza", 0.0)):
		errores.append("La evidencia contradictoria no redujo la confianza del NPC.")
	# La privacidad y el consentimiento se respetan al retransmitir información.
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "secreto_mara",
		"tipo": "confidencia",
		"compartible": true,
		"privacidad": "confidencial",
		"fuente": "mara"
	})
	if relationship.transmitir_conocimiento_npc("ivo", "narel", "secreto_mara"):
		errores.append("Un NPC retransmitió una confidencia marcada como confidencial.")
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "asunto_personal",
		"tipo": "noticia",
		"compartible": true,
		"privacidad": "personal",
		"permiso_transmision": true,
		"fuente": "ivo"
	})
	if relationship.transmitir_conocimiento_npc("ivo", "narel", "asunto_personal"):
		errores.append("Se compartió información personal sin suficiente confianza.")
	relationship.registrar_interaccion_entre_npc("ivo", "narel", {"confianza": 35.0})
	if not relationship.transmitir_conocimiento_npc("ivo", "narel", "asunto_personal"):
		errores.append("No se pudo compartir información personal con permiso y confianza suficientes.")

	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "nota_sin_permiso",
		"tipo": "nota_personal",
		"titulo": "Una nota privada"
	})
	if relationship.transmitir_conocimiento_npc("ivo", "narel", "nota_sin_permiso"):
		errores.append("Una nota personal sin permiso se retransmitió automáticamente.")

	# Los temas recordados quedan ligados a la persona con quien se hablaron.
	relationship.registrar_tema_conversacion_npc("mara", "ivo", "la cantera", "2026-11-16T12:00:00")
	if relationship.obtener_ultimo_tema_conversacion_npc("mara", "ivo").get("tema", "") != "la cantera":
		errores.append("Mara no recordó un tema conversado con Ivo.")
	if not relationship.obtener_ultimo_tema_conversacion_npc("mara", "narel").is_empty():
		errores.append("Mara atribuyó a Narel un tema que sólo conversó con Ivo.")

	var promesa_id := relationship.registrar_promesa_entre_npc("ivo", "mara", {
		"clave": "devolver_libro",
		"descripcion": "Devolver el libro prestado"
	})
	if promesa_id.is_empty() or relationship.obtener_promesas_pendientes_npc("ivo", "mara").size() != 1:
		errores.append("La promesa entre habitantes no quedó pendiente.")
	if not relationship.resolver_promesa_entre_npc(promesa_id, true):
		errores.append("No se pudo cumplir una promesa entre habitantes.")
	if not relationship.obtener_promesas_pendientes_npc("ivo", "mara").is_empty():
		errores.append("Una promesa cumplida siguió pendiente.")

	var asunto_id := relationship.registrar_asunto_pendiente_npc("ivo", {
		"clave": "reparar_carro",
		"personaje_relacionado": "mara",
		"descripcion": "Necesita ayuda con una rueda"
	})
	if asunto_id.is_empty() or relationship.obtener_asuntos_pendientes_npc("ivo", "mara").size() != 1:
		errores.append("El asunto pendiente no se conservó.")
	if not relationship.resolver_asunto_pendiente_npc(asunto_id):
		errores.append("No se pudo resolver el asunto pendiente.")
	if not relationship.obtener_asuntos_pendientes_npc("ivo", "mara").is_empty():
		errores.append("Un asunto resuelto siguió pendiente.")

	var schedule := ScheduleScript.new() as NPCScheduleSystem
	schedule._relationship_system = relationship
	# Los valores sociales canónicos vienen del perfil Supabase, no del aprendizaje.
	relationship._reglas["mara"] = {"sociabilidad": 30.0}
	relationship._reglas["ivo"] = {"sociabilidad": 90.0}
	var vinculo_desconocido := {"amistad": 0.0, "confianza": 0.0, "afecto": 0.0}
	var vinculo_cercano := {"amistad": 15.0, "confianza": 8.0, "afecto": 10.0}
	if schedule._puede_iniciar_encuentro_social("mara", vinculo_desconocido):
		errores.append("Un NPC reservado aceptó buscar compañía sin vínculo ni motivo.")
	if not schedule._puede_iniciar_encuentro_social("ivo", vinculo_desconocido):
		errores.append("La sociabilidad alta no permitió iniciar un encuentro casual.")
	if not schedule._puede_iniciar_encuentro_social("mara", vinculo_cercano):
		errores.append("Un NPC reservado no pudo buscar a alguien con quien tiene un vínculo.")
	if not schedule._puede_iniciar_encuentro_social("mara", vinculo_desconocido, true):
		errores.append("Un motivo concreto no permitió una excepción al perfil reservado.")
	if schedule._obtener_umbral_social("mara") <= schedule._obtener_umbral_social("ivo"):
		errores.append("La sociabilidad no modificó el umbral de necesidad social.")

	# La memoria personal puede frenar encuentros casuales tras experiencias
	# negativas repetidas, pero no bloquea resolver una promesa o un asunto.
	for indice_recuerdo in range(3):
		relationship.registrar_recuerdo("mara", {
			"tipo": "experiencia_npc",
			"evento": "mal_trato",
			"con_personaje": "narel",
			"resultado": -1.0,
			"importancia": 3.0,
			"momento": "2026:11:16"
		})
	var memoria_negativa_mara := schedule._calcular_influencia_recuerdos_sociales("mara", "narel", "2026:11:16")
	if memoria_negativa_mara > -8.0:
		errores.append("Las experiencias negativas repetidas no consolidaron cautela hacia esa persona.")
	if schedule._puede_iniciar_encuentro_social("mara", vinculo_cercano, false, memoria_negativa_mara):
		errores.append("Un NPC reservado ignoró recuerdos negativos repetidos al evaluar un encuentro.")
	if not schedule._puede_iniciar_encuentro_social("mara", vinculo_desconocido, true, memoria_negativa_mara):
		errores.append("Un motivo concreto no permitió resolver una situación con alguien que generó desconfianza.")
	relationship.registrar_recuerdo("mara", {
		"tipo": "experiencia_npc",
		"evento": "ayuda_antigua",
		"con_personaje": "bruna",
		"resultado": 1.0,
		"importancia": 3.0,
		"momento": "2026:10:01"
	})
	var influencia_recuerdo_antiguo := schedule._calcular_influencia_recuerdos_sociales(
		"mara", "bruna", "2026:11:16"
	)
	relationship.registrar_recuerdo("ivo", {
		"tipo": "experiencia_npc",
		"evento": "ayuda_reciente",
		"con_personaje": "bruna",
		"resultado": 1.0,
		"importancia": 3.0,
		"momento": "2026:11:16"
	})
	var influencia_recuerdo_reciente := schedule._calcular_influencia_recuerdos_sociales(
		"ivo", "bruna", "2026:11:16"
	)
	if influencia_recuerdo_reciente <= influencia_recuerdo_antiguo:
		errores.append("Un recuerdo antiguo conservó la misma influencia que uno reciente.")
	if schedule._calcular_influencia_recuerdos_sociales("mara", "bruna", "fecha_invalida") <= 0.0:
		errores.append("Una fecha inválida eliminó el recuerdo en lugar de usar su orden como respaldo.")
	relationship.registrar_recuerdo("ivo", {
		"tipo": "experiencia_npc",
		"evento": "ayudar",
		"con_personaje": "mara",
		"resultado": 0.8,
		"importancia": 2.5
	})
	var recuerdo_positivo := schedule._calcular_influencia_recuerdos_sociales("ivo", "mara")
	var recuerdo_ajeno := schedule._calcular_influencia_recuerdos_sociales("ivo", "narel")
	if recuerdo_positivo <= 0.0:
		errores.append("Una experiencia positiva no reforzó la preferencia social por esa persona.")
	if not is_zero_approx(recuerdo_ajeno):
		errores.append("Un recuerdo social influyó en la elección de una persona distinta.")
	relationship.registrar_recuerdo("ivo", {
		"tipo": "experiencia_npc",
		"evento": "desacuerdo",
		"con_personaje": "bruna",
		"resultado": -0.8,
		"importancia": 2.5
	})
	if schedule._calcular_influencia_recuerdos_sociales("ivo", "bruna") >= 0.0:
		errores.append("Una experiencia negativa no redujo la preferencia social por esa persona.")
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "detalle_puente",
		"tipo": "nota_personal",
		"promesa_para": "mara",
		"clave_promesa": "contar_detalle_puente",
		"clave_conocimiento": "detalle_puente",
		"promesa": "Contar lo que averiguó del puente",
		"fuente": "ivo"
	})
	var motivo_promesa_generada: Dictionary = schedule.call(
		"_seleccionar_motivo_encuentro_social",
		"ivo",
		"mara",
		relationship.obtener_relacion_entre_npc("ivo", "mara")
	)
	if str(motivo_promesa_generada.get("tipo", "")) != "cumplir_promesa":
		errores.append("Una promesa guardada en los recuerdos no generó un objetivo de cumplimiento.")
	var promesa_auto_id := str(motivo_promesa_generada.get("promesa_id", ""))
	if promesa_auto_id.is_empty() or not relationship.resolver_promesa_entre_npc(promesa_auto_id, true):
		errores.append("No se pudo cerrar la promesa recuperada desde el recuerdo.")

	var promesa_motivo_id := relationship.registrar_promesa_entre_npc("ivo", "mara", {
		"clave": "contar_noticia",
		"descripcion": "Contar una noticia pendiente"
	})
	var relacion_social: Dictionary = relationship.obtener_relacion_entre_npc("ivo", "mara")
	var motivo_promesa: Dictionary = schedule.call("_seleccionar_motivo_encuentro_social", "ivo", "mara", relacion_social)
	if str(motivo_promesa.get("tipo", "")) != "cumplir_promesa" or str(motivo_promesa.get("promesa_id", "")) != promesa_motivo_id:
		errores.append("El NPC no priorizó una promesa pendiente con su destinataria.")

	relationship.resolver_promesa_entre_npc(promesa_motivo_id, true)
	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "herramienta_rota",
		"tipo": "problema",
		"requiere_ayuda": true,
		"personaje_relacionado": "mara",
		"asunto": "Necesita ayuda con una herramienta",
		"fuente": "ivo"
	})
	var motivo_asunto_generado: Dictionary = schedule.call(
		"_seleccionar_motivo_encuentro_social",
		"ivo",
		"mara",
		relacion_social
	)
	if str(motivo_asunto_generado.get("tipo", "")) != "resolver_asunto":
		errores.append("Un problema que requiere ayuda no generó un asunto social.")
	var motivo_asunto: Dictionary = schedule.call("_seleccionar_motivo_encuentro_social", "ivo", "mara", relacion_social)
	if str(motivo_asunto.get("tipo", "")) != "resolver_asunto":
		errores.append("El NPC no eligió resolver un asunto pendiente con la persona indicada.")

	relationship.registrar_conocimiento_npc("ivo", {
		"clave": "mercado_cerrado",
		"tipo": "noticia",
		"compartible": true,
		"titulo": "El mercado cerrará temprano",
		"fuente": "ivo"
	})
	relationship.resolver_asunto_pendiente_npc(str(motivo_asunto.get("asunto_id", "")), true)
	var motivo_noticia: Dictionary = schedule.call("_seleccionar_motivo_encuentro_social", "ivo", "mara", relacion_social)
	if str(motivo_noticia.get("tipo", "")) != "compartir_noticia" or str(motivo_noticia.get("clave_conocimiento", "")) != "mercado_cerrado":
		errores.append("El NPC no eligió compartir una noticia que la otra persona desconoce.")

	relationship.registrar_interaccion_entre_npc("ivo", "mara", {"tension": 22.0})
	relationship.transmitir_conocimiento_npc("ivo", "mara", "mercado_cerrado", {"motivo": "test"})
	var relacion_tensa: Dictionary = relationship.obtener_relacion_entre_npc("ivo", "mara")
	var motivo_desacuerdo: Dictionary = schedule.call("_seleccionar_motivo_encuentro_social", "ivo", "mara", relacion_tensa)
	if str(motivo_desacuerdo.get("tipo", "")) != "resolver_desacuerdo":
		errores.append("Los NPC no detectaron un desacuerdo cuando no quedaban noticias pendientes.")

	# Los huecos entre compromisos laborales se aprovechan sin desplazar
	# el siguiente turno. El cálculo respeta días concretos y el ciclo de cinco días.
	var agenda_huecos := [
		{"clave":"turno_manana","hora_inicio":"09:00","hora_fin":"12:00","dias_semana":[0]},
		{"clave":"turno_tarde","hora_inicio":"15:00","hora_fin":"18:00","dias_semana":[0]}
	]
	var hueco_entre_turnos := int(schedule.call(
		"_obtener_minutos_hasta_siguiente_rutina", agenda_huecos, 0, 12 * 60
	))
	if hueco_entre_turnos != 180:
		errores.append("El sistema no detectó las tres horas libres entre dos turnos.")
	var hueco_antes_del_turno := int(schedule.call(
		"_obtener_minutos_hasta_siguiente_rutina", agenda_huecos, 0, 8 * 60
	))
	if hueco_antes_del_turno != 60:
		errores.append("El sistema no detectó el margen previo al primer turno.")
	var sin_compromisos_hoy := int(schedule.call(
		"_obtener_minutos_hasta_siguiente_rutina", agenda_huecos, 1, 8 * 60
	))
	if sin_compromisos_hoy <= 0:
		errores.append("El calendario no buscó el siguiente compromiso en el ciclo semanal.")

	# Las tareas interiores deben preferir puestos físicos coherentes con su intención.
	var puestos_descanso := Rules.obtener_preferencias_mueble_actividad("descansar")
	var puestos_estudio := Rules.obtener_preferencias_mueble_actividad("estudiar_documentos")
	var puestos_trabajo := Rules.obtener_preferencias_mueble_actividad("hornear_pan")
	if not puestos_descanso.has("cama") or not puestos_descanso.has("litera"):
		errores.append("El descanso interior no reconoce camas ni literas.")
	if not puestos_estudio.has("mesa") or not puestos_trabajo.has("horno"):
		errores.append("Las tareas de estudio y trabajo no reconocen sus puestos de mobiliario.")
	if not Rules.obtener_preferencias_mueble_actividad("pasear").is_empty():
		errores.append("Un paseo interior recibió un mueble obligatorio sin corresponderle.")
	if Rules.obtener_preferencias_mueble_actividad("sentarse") != ["silla", "asiento"]:
		errores.append("Sentarse debe preferir sillas y asientos.")
	if Rules.obtener_preferencias_mueble_actividad("atender_puesto_comercio") != ["puesto"]:
		errores.append("La atención de un puesto debe preferir el mobiliario de puesto.")
	if ScheduleScript.obtener_preferencias_mueble_actividad("descansar") != puestos_descanso:
		errores.append("El punto de compatibilidad de NPCScheduleSystem cambió el resultado.")

	var opciones_ocio_mixtas: Array = ScheduleScript.filtrar_opciones_ocio_validas([
		{"id": "pasear", "ubicacion_clave": "plaza"},
		{"id": "leer", "ubicacion_clave": "archivo_real"},
		{"id": "destino_inexistente", "ubicacion_clave": "bosque_que_no_existe"},
		{"id": "", "ubicacion_clave": "plaza"},
		{"id": "sin_destino_valido", "ubicacion_clave": " "}
	])
	if opciones_ocio_mixtas.size() != 2:
		errores.append("El catálogo de ocio no descartó actividades inválidas o destinos inexistentes.")
	else:
		if str(opciones_ocio_mixtas[0].get("id", "")) != "pasear" or str(opciones_ocio_mixtas[1].get("ubicacion_clave", "")) != "archivo_real":
			errores.append("La validación del catálogo alteró una actividad o su destino válido.")

	var ocio_ivo: Dictionary = schedule.call("_obtener_opciones_ocio_npc", "ivo")
	var ocio_mara: Dictionary = schedule.call("_obtener_opciones_ocio_npc", "mara")
	var opciones_ivo: Array = ocio_ivo.get("opciones", [])
	var opciones_mara: Array = ocio_mara.get("opciones", [])
	if opciones_ivo.size() != 3 or opciones_mara.size() != 3:
		errores.append("No se registraron tres alternativas de ocio para cada habitante.")
	else:
		var actividades_ivo: Array[String] = []
		for opcion in opciones_ivo:
			actividades_ivo.append(str((opcion as Dictionary).get("id", "")))
		if actividades_ivo.has("pasear_sin_prisa") or not actividades_ivo.has("sentarse_un_rato"):
			errores.append("El perfil de ocio de Ivo no conserva sus alternativas propias.")
		var actividades_mara: Array[String] = []
		for opcion in opciones_mara:
			actividades_mara.append(str((opcion as Dictionary).get("id", "")))
		if not actividades_mara.has("pasear_sin_prisa") or actividades_mara.has("sentarse_un_rato"):
			errores.append("El perfil de ocio de Mara no conserva sus alternativas propias.")
	await _comprobar_roundtrip_mentes_real(errores)
	mind_habito_recargada.free()
	schedule.free()
	relationship.free()
	mind.free()
	mind_recargada.free()
	game_state.free()
	# Permite que Godot procese las liberaciones diferidas antes de cerrar el test.
	await get_tree().process_frame
	if not errores.is_empty():
		for error in errores:
			push_error("NPCMindCore: FAIL: " + error)
		get_tree().quit(1)
		return
	print("NPCMindCore: PASS")
	get_tree().quit(0)

## Comprueba que la mente y sus hábitos atraviesan el GameState y el JSON real,
## sin instanciar escenas visuales ni depender de recursos del jugador.
func _comprobar_roundtrip_mentes_real(errores: Array[String]) -> void:
	var game_state := GameStateScript.new() as GameStateService
	var mind_origen := MindScript.new() as NPCMindService
	mind_origen.configurar(game_state)
	mind_origen.registrar_personaje("ivo")
	mind_origen.registrar_resultado_actividad("ivo", "pasear", 0.8, "manana", "100")
	mind_origen.registrar_resultado_actividad("ivo", "pasear", 0.8, "manana", "101")
	mind_origen.actualizar_dia_habitos("ivo", "120")
	var decision_rutina := {
		"npc_mind_rutina_decidida": {"clave": "ocio_intervalo_libre", "actividad_clave": "pasear", "ubicacion_clave": "plaza"},
		"npc_mind_decision_minuto_inicio": 600,
		"npc_mind_actividad_duracion_minutos": 75,
		"npc_mind_necesidades_actividad": {"curiosidad": 0.8},
		"npc_mind_actividad": "pasear",
		"npc_mind_contexto_habito": "ocio_intervalo_laboral",
		"npc_mind_ubicacion": "plaza",
		"npc_mind_necesidades_inicio_actividad": {"curiosidad": 42.0},
		"npc_mind_necesidad_clave": "curiosidad",
		"npc_mind_necesidad_inicio": 42.0
	}
	if not mind_origen.guardar_decision_rutina("ivo", "2026:11:16|100", decision_rutina):
		errores.append("No se pudo guardar la decisión autónoma del intervalo.")
	mind_origen.forzar_guardado_mentes()

	var repositorio := SaveRepositoryScript.new() as SaveFileRepository
	var directorio := "user://contracts/npc_mind_roundtrip"
	repositorio.configurar(directorio)
	repositorio.asegurar_directorio()
	repositorio.eliminar_partida("npc_mind_roundtrip")
	var snapshot := game_state._serializar_estado()
	var archivo := {
		"id": "npc_mind_roundtrip",
		"version": GameStateScript.SAVE_VERSION,
		"estado": snapshot
	}
	if not repositorio.escribir_partida("npc_mind_roundtrip", archivo):
		errores.append("La mente NPC no pudo escribirse en el repositorio JSON real.")
	else:
		var reabierto := repositorio.leer_partida("npc_mind_roundtrip")
		var estado_reabierto: Dictionary = reabierto.get("estado", {})
		var game_state_recargado := GameStateScript.new() as GameStateService
		game_state_recargado._aplicar_estado_memoria(estado_reabierto)
		var mind_recargada := MindScript.new() as NPCMindService
		mind_recargada.configurar(game_state_recargado)
		var estado_ivo := mind_recargada.obtener_estado("ivo")
		var decision_recuperada := mind_recargada.obtener_decision_rutina("ivo", "2026:11:16|100")
		var rutina_recuperada: Dictionary = decision_recuperada.get("npc_mind_rutina_decidida", {})
		var necesidades_recuperadas: Dictionary = decision_recuperada.get("npc_mind_necesidades_actividad", {})
		var necesidades_inicio_recuperadas: Dictionary = decision_recuperada.get("npc_mind_necesidades_inicio_actividad", {})
		if (
			str(decision_recuperada.get("npc_mind_actividad", "")) != "pasear"
			or int(decision_recuperada.get("npc_mind_decision_minuto_inicio", -1)) != 600
			or int(decision_recuperada.get("npc_mind_actividad_duracion_minutos", -1)) != 75
			or str(decision_recuperada.get("npc_mind_contexto_habito", "")) != "ocio_intervalo_laboral"
			or str(decision_recuperada.get("npc_mind_ubicacion", "")) != "plaza"
			or float(necesidades_recuperadas.get("curiosidad", -1.0)) != 0.8
			or float(necesidades_inicio_recuperadas.get("curiosidad", -1.0)) != 42.0
			or str(rutina_recuperada.get("actividad_clave", "")) != "pasear"
			or str(rutina_recuperada.get("ubicacion_clave", "")) != "plaza"
			or str(decision_recuperada.get("npc_mind_necesidad_clave", "")) != "curiosidad"
			or float(decision_recuperada.get("npc_mind_necesidad_inicio", -1.0)) != 42.0
		):
			errores.append("La decisión autónoma y sus anclajes no sobrevivieron al roundtrip JSON.")
		if not mind_recargada.obtener_decision_rutina("ivo", "2026:11:16|101").is_empty():
			errores.append("Una decisión de otro intervalo se recuperó como si siguiera vigente.")
		var habito: Dictionary = estado_ivo.get("habitos", {}).get("pasear|manana", {})
		if (
			int(habito.get("dias_practicados", 0)) != 2
			or int(habito.get("dias_sin_practicar", 0)) != 19
			or str(estado_ivo.get("ultimo_dia_habitos", "")) != "120"
		):
			errores.append("El aprendizaje y desgaste de hábitos no sobrevivieron al roundtrip JSON.")
		mind_recargada.free()
		game_state_recargado.free()
	if not repositorio.eliminar_partida("npc_mind_roundtrip"):
		errores.append("No pudo limpiarse el archivo temporal de la mente NPC.")
	# SaveFileRepository hereda de RefCounted: no requiere ni admite free().
	repositorio = null
	mind_origen.free()
	game_state.free()

