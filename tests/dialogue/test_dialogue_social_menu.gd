extends Node

const CreatureScene = preload("res://scenes/creatures/creature.tscn")
const DialogueSystemScript = preload("res://scripts/gameplay/dialogue/dialogue_system.gd")
const DialoguePortraitResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_portrait_resolver.gd")
const DialoguePersonalityResolverScript = preload("res://scripts/gameplay/dialogue/dialogue_personality_resolver.gd")
const NPCVoiceProfileScript = preload("res://scripts/gameplay/dialogue/npc_voice_profile.gd")
const NPCConversationSystemScript = preload("res://scripts/world/npc/npc_conversation_system.gd")
const RelationshipSystemScript = preload("res://scripts/gameplay/social/relationship_system.gd")
const CutsceneDirectorScript = preload("res://scripts/gameplay/cutscenes/cutscene_director.gd")
const PlayerScene = preload("res://scenes/characters/player.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []

	# Un acontecimiento ambiental sólo se consume después de completar el diálogo.
	var diario_inicial := {
		"ultimo_dia": "2:4",
		"ultimo_evento": "evento_anterior",
		"historial": [{"dia": "2:4", "clave": "evento_anterior"}]
	}
	var diario_interrumpido := NPCConversationSystemScript.actualizar_historial_acontecimiento_diario(
		diario_inicial, "", "evento_nuevo"
	)
	if diario_interrumpido != diario_inicial:
		errores.append("Un acontecimiento sin fecha válida no debe alterar el historial.")
	var diario_completado := NPCConversationSystemScript.actualizar_historial_acontecimiento_diario(
		diario_inicial, "2:5", "bruna_darven_cartel"
	)
	if str(diario_completado.get("ultimo_evento", "")) != "bruna_darven_cartel":
		errores.append("Un acontecimiento completado debe quedar registrado.")
	if (diario_completado.get("historial", []) as Array).size() != 2:
		errores.append("El acontecimiento completado debe añadirse al historial sin borrar el anterior.")
	var diario_duplicado := NPCConversationSystemScript.actualizar_historial_acontecimiento_diario(
		diario_completado, "2:5", "otro_evento"
	)
	if str(diario_duplicado.get("ultimo_evento", "")) != "bruna_darven_cartel":
		errores.append("El mismo día no debe reemplazar un acontecimiento ya completado.")
	var historial_largo: Array = []
	for indice in range(14):
		historial_largo.append({"dia": "2:%d" % indice, "clave": "evento_%d" % indice})
	var diario_limitado := NPCConversationSystemScript.actualizar_historial_acontecimiento_diario(
		{"historial": historial_largo}, "3:1", "evento_final"
	)
	if (diario_limitado.get("historial", []) as Array).size() != 12:
		errores.append("El historial diario debe conservar su límite de doce acontecimientos.")

	# Una historia se marca como vista sólo al completarse; una interrupción
	# conserva intacto el registro para permitir un nuevo encuentro ese mismo día.
	var vistas_anteriores := {"dia": "4:2", "historia_ya_vista": true}
	var vistas_sin_completar := NPCConversationSystemScript.actualizar_vistas_diarias(
		vistas_anteriores, "", "historia_nueva"
	)
	if vistas_sin_completar != vistas_anteriores:
		errores.append("Una historia sin fecha válida no debe alterar las vistas diarias.")
	var vistas_completadas := NPCConversationSystemScript.actualizar_vistas_diarias(
		vistas_anteriores, "4:2", "historia_nueva"
	)
	if not vistas_completadas.get("historia_nueva", false):
		errores.append("Una historia completada debe quedar marcada como vista.")
	if vistas_completadas.get("historia_ya_vista", false) != true:
		errores.append("Marcar una historia no debe borrar otras vistas del mismo día.")
	var vistas_nuevo_dia := NPCConversationSystemScript.actualizar_vistas_diarias(
		vistas_completadas, "4:3", "historia_siguiente"
	)
	if vistas_nuevo_dia.has("historia_nueva") or not vistas_nuevo_dia.get("historia_siguiente", false):
		errores.append("El cambio de día debe reiniciar las vistas anteriores.")

	# Un acontecimiento sólo bloquea el intento diario si quedó abierto realmente.
	var vistas_sin_evento := NPCConversationSystemScript.actualizar_vista_acontecimiento_diario(
		vistas_anteriores,
		{"_acontecimiento_diario": true, "_dia_acontecimiento": "4:2", "_clave_acontecimiento": "evento"},
		"4:2"
	)
	if not vistas_sin_evento.get("acontecimiento_diario", false):
		errores.append("Un acontecimiento iniciado debe bloquear duplicados durante el mismo día.")
	var vistas_inicio_fallido := NPCConversationSystemScript.actualizar_vista_acontecimiento_diario(
		vistas_anteriores,
		{},
		"4:2"
	)
	if vistas_inicio_fallido != vistas_anteriores:
		errores.append("Un inicio fallido no debe consumir el intento diario del acontecimiento.")
	var vistas_fecha_incorrecta := NPCConversationSystemScript.actualizar_vista_acontecimiento_diario(
		vistas_anteriores,
		{"_acontecimiento_diario": true, "_dia_acontecimiento": "4:1", "_clave_acontecimiento": "evento"},
		"4:2"
	)
	if vistas_fecha_incorrecta != vistas_anteriores:
		errores.append("Un acontecimiento de otro día no debe bloquear el día actual.")

	# Las rutinas compartidas sólo avanzan su contador al completar el encuentro.
	var rutina_base := {"intervalo_dias": 5, "veces_realizada": 0, "proximo_dia": 10}
	var rutina_primera := NPCConversationSystemScript.calcular_progreso_rutina_compartida(
		rutina_base, {}, 12
	)
	if int(rutina_primera.get("veces_realizada", 0)) != 1 or int(rutina_primera.get("proximo_dia", 0)) != 13:
		errores.append("La primera rutina completada debe contar una vez y volver a habilitarse al día siguiente.")
	var rutina_siguiente := NPCConversationSystemScript.calcular_progreso_rutina_compartida(
		rutina_base, {"veces_realizada": 3}, 20
	)
	if int(rutina_siguiente.get("veces_realizada", 0)) != 4 or int(rutina_siguiente.get("proximo_dia", 0)) != 25:
		errores.append("Una rutina repetida debe respetar su intervalo y acumular sólo una realización.")

	var clave_rutina_desde_evento := NPCConversationSystemScript.obtener_clave_rutina_compartida({
		"_rutina_compartida_clave": "paseo_bruna_elian",
		"rutina_compartida": {"veces_realizada": 0}
	})
	if clave_rutina_desde_evento != "paseo_bruna_elian":
		errores.append("La rutina debe recuperar su clave aunque el objeto de datos no la repita.")
	var clave_rutina_legacy := NPCConversationSystemScript.obtener_clave_rutina_compartida({
		"rutina_compartida": {"clave": "visita_saira_elian"}
	})
	if clave_rutina_legacy != "visita_saira_elian":
		errores.append("Las rutinas antiguas deben conservar compatibilidad con su clave interna.")

	var tema_explicito := NPCConversationSystemScript.obtener_tema_memoria_conversacional({
		"tema_memoria": "El estado del vivero",
		"clave": "evento_interno_042"
	})
	if tema_explicito != "El estado del vivero":
		errores.append("La memoria conversacional debe priorizar el tema legible declarado.")
	var tema_motivo := NPCConversationSystemScript.obtener_tema_memoria_conversacional({
		"motivo": {"titulo": "Una reparación pendiente"},
		"clave": "reunion_tecnica_003"
	})
	if tema_motivo != "Una reparación pendiente":
		errores.append("La memoria debe poder recuperar el título del motivo.")
	var tema_sin_contenido := NPCConversationSystemScript.obtener_tema_memoria_conversacional({
		"clave": "social_autonoma_mara_ivo_buscar_compania_12"
	})
	if not tema_sin_contenido.is_empty():
		errores.append("Una clave técnica no debe convertirse en tema recordado por los NPC.")

	# Un tema recurrente actualizado in situ debe ganar a uno más nuevo por índice.
	var recuerdos_temas := [
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "El vivero", "momento": "2026-12-01T10:00:00"},
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "La reparación", "momento": "2026-12-05T10:00:00"},
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "El vivero", "momento": "2026-12-06T10:00:00"},
		{"tipo": "tema_conversacion", "con_personaje": "npc_c", "tema": "Otro NPC", "momento": "2026-12-07T10:00:00"}
	]
	var tema_mas_reciente := RelationshipSystemScript.seleccionar_ultimo_tema_conversacion(
		recuerdos_temas, "NPC_B"
	)
	if str(tema_mas_reciente.get("tema", "")) != "El vivero":
		errores.append("La recuperación debe elegir el tema con fecha más reciente, aunque su índice sea antiguo.")
	var temas_sin_fecha := [
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "Primero"},
		{"tipo": "tema_conversacion", "con_personaje": "npc_b", "tema": "Último"}
	]
	var tema_legacy := RelationshipSystemScript.seleccionar_ultimo_tema_conversacion(
		temas_sin_fecha, "npc_b"
	)
	if str(tema_legacy.get("tema", "")) != "Último":
		errores.append("Los recuerdos antiguos sin fecha deben conservar el orden previo como respaldo.")

	# Las reuniones nocturnas sólo se incorporan al historial al completarse.
	var reuniones_iniciales := {
		"ultimo_dia": "5:2",
		"ultimo_evento": "reunion_anterior",
		"historial": [{"dia": "5:2", "clave": "reunion_anterior"}],
		"eventos_dia": {"dia": "5:2", "claves": ["reunion_anterior"], "parejas": ["elian|bruna"]}
	}
	var reuniones_interrumpidas := NPCConversationSystemScript.actualizar_registro_reunion_castillo(
		reuniones_iniciales, "", "reunion_nueva", ["bruna|darven"]
	)
	if reuniones_interrumpidas != reuniones_iniciales:
		errores.append("Una reunión sin día válido no debe alterar el historial.")
	var reuniones_completadas := NPCConversationSystemScript.actualizar_registro_reunion_castillo(
		reuniones_iniciales, "5:3", "reunion_nueva", ["bruna|darven", "bruna|narel"]
	)
	var eventos_reunion: Dictionary = reuniones_completadas.get("eventos_dia", {})
	if str(eventos_reunion.get("dia", "")) != "5:3" or not (eventos_reunion.get("claves", []) as Array).has("reunion_nueva"):
		errores.append("Una reunión completada debe quedar registrada en el día correcto.")
	if (eventos_reunion.get("parejas", []) as Array).size() != 2:
		errores.append("Una reunión grupal debe registrar todos sus vínculos sin duplicarlos.")
	var reuniones_duplicadas := NPCConversationSystemScript.actualizar_registro_reunion_castillo(
		reuniones_completadas, "5:3", "reunion_nueva", ["bruna|darven"]
	)
	if (reuniones_duplicadas.get("historial", []) as Array).size() != (reuniones_completadas.get("historial", []) as Array).size():
		errores.append("Reintentar el registro no debe duplicar una reunión completada.")

	var texto_base_personalidad := DialoguePersonalityResolverScript.resolver_texto_por_personalidad(
		null,
		"Texto base",
		{"curiosidad_alta": "Variante curiosa"},
		{"amistad_alta": "Variante amistosa"}
	)
	if texto_base_personalidad != "Texto base":
		errores.append("El resolver de personalidad debe conservar el texto base sin un NPC identificado.")

	# Las voces se adaptan por personaje, sin imponer el mismo registro a todos.
	var voz_mara := NPCVoiceProfileScript.adaptar("Podemos quedarnos aquí. No hay ninguna prisa.", "Mara")
	if voz_mara != "Si quieres, nos quedamos aquí. No tenemos apuro.":
		errores.append("Mara no conserva su tono tranquilo y reservado.")
	var voz_ivo := NPCVoiceProfileScript.adaptar("Se me acabó la energía antes de llegar a la otra punta de la plaza.", "Ivo")
	if voz_ivo != "Me quedé sin fuerzas antes de llegar al otro lado de la plaza.":
		errores.append("Ivo no conserva su forma directa y cotidiana de hablar.")
	var voz_nima := NPCVoiceProfileScript.adaptar("No quiero inventar una explicación. Sólo reunir observaciones y ver si aparece algún patrón.", "Nima")
	if voz_nima != "No quiero sacar conclusiones sin pruebas. Quiero juntar observaciones y ver si aparece algún patrón.":
		errores.append("Nima no conserva su curiosidad cuidadosa sin sonar como un informe.")
	var voz_darven := NPCVoiceProfileScript.adaptar("¿Te apetece hablar?", "Darven")
	if voz_darven != "¿Te apetece hablar?":
		errores.append("El perfil común impuso un modismo que no corresponde a todas las voces.")

	# Intervenir en una charla debe respetar quién está hablando y no inventar
	# que el NPC está conversando con una persona concreta.
	var sistema_conversaciones := NPCConversationSystemScript.new()
	var respuestas_elian: Array[Dictionary] = sistema_conversaciones._crear_respuestas_intervencion("elian")
	if respuestas_elian.size() != 4:
		errores.append("La intervención social no ofrece las cuatro opciones esperadas.")
	elif str(respuestas_elian[1].get("respuesta", "")).contains("Darven"):
		errores.append("Elian menciona a Darven aunque no sabemos con quién está conversando.")
	var respuestas_mara: Array[Dictionary] = sistema_conversaciones._crear_respuestas_intervencion("mara")
	var respuestas_ivo: Array[Dictionary] = sistema_conversaciones._crear_respuestas_intervencion("ivo")
	var respuestas_nima: Array[Dictionary] = sistema_conversaciones._crear_respuestas_intervencion("nima")
	for conjunto in [respuestas_mara, respuestas_ivo, respuestas_nima]:
		if conjunto.size() != 4 or str(conjunto[1].get("respuesta", "")).is_empty():
			errores.append("Un NPC local no tiene respuestas completas al recibir una intervención.")
			break
	if str(respuestas_mara[1].get("respuesta", "")) == str(respuestas_ivo[1].get("respuesta", "")) or str(respuestas_ivo[1].get("respuesta", "")) == str(respuestas_nima[1].get("respuesta", "")):
		errores.append("Mara, Ivo y Nima comparten una respuesta genérica al recibir preguntas.")
	sistema_conversaciones.free()

	# Las escenas de Ivo y Nima deben avanzar por consentimiento y hechos,
	# no por amenazas o conflictos que ninguno de los dos ha provocado.
	var conversaciones: Array = NPCConversationSystemScript.CONVERSACIONES_HABITANTES
	var investigacion_ivo: Dictionary = {}
	var contacto_saira_ivo: Dictionary = {}
	for conversacion_variant in conversaciones:
		if not conversacion_variant is Dictionary:
			continue
		var conversacion := conversacion_variant as Dictionary
		match str(conversacion.get("clave", "")):
			"nima_ivo_investigacion":
				investigacion_ivo = conversacion
			"saira_ivo_contacto":
				contacto_saira_ivo = conversacion
	if investigacion_ivo.is_empty() or contacto_saira_ivo.is_empty():
		errores.append("No se encontraron las conversaciones de Ivo con Nima y Saira.")
	else:
		for etapa_clave in ["lineas", "lineas_siguientes", "lineas_tercera_etapa"]:
			var etapa_variant: Variant = investigacion_ivo.get(etapa_clave, [])
			if not etapa_variant is Array:
				continue
			var textos: Array[String] = []
			for linea_variant in etapa_variant as Array:
				if linea_variant is Dictionary:
					textos.append(str((linea_variant as Dictionary).get("texto", "")))
			var intercambio := " ".join(textos).to_lower()
			if intercambio.contains("caso de estudio") or intercambio.contains("me voy"):
				errores.append("La etapa %s de Nima e Ivo inventa una amenaza o una ofensa." % etapa_clave)
		if not str(investigacion_ivo.get("lineas", [])).contains("te cuento lo que recuerde"):
			errores.append("Ivo no responde con naturalidad a la petición respetuosa de Nima.")
		var contacto_lineas: Array = contacto_saira_ivo.get("lineas", [])
		var contacto_texto := ""
		for linea_variant in contacto_lineas:
			if linea_variant is Dictionary:
				contacto_texto += " " + str((linea_variant as Dictionary).get("texto", ""))
		if contacto_texto.contains("todo Torres está hablando de mí"):
			errores.append("Ivo supone que todo el pueblo habla de él sin que la escena lo justifique.")
		if not contacto_texto.contains("¿Quién te lo comentó?"):
			errores.append("Ivo no pregunta de forma concreta por el origen de la información.")

	# Las cinemáticas también deben evitar frases grandilocuentes que no
	# corresponden a la situación concreta.
	var reuniones: Array = NPCConversationSystemScript.CONVERSACIONES_REUNION_CASTILLO
	var escena_mara_darven: Dictionary = {}
	var escena_ivo_elian: Dictionary = {}
	for reunion_variant in reuniones:
		if not reunion_variant is Dictionary:
			continue
		var reunion := reunion_variant as Dictionary
		match str(reunion.get("clave", "")):
			"noche_mara_darven_puerta":
				escena_mara_darven = reunion
			"noche_ivo_elian_mesa":
				escena_ivo_elian = reunion
	if escena_mara_darven.is_empty() or escena_ivo_elian.is_empty():
		errores.append("No se encontraron las cinemáticas de Mara-Darven e Ivo-Elian.")
	else:
		var escena_mara_texto := str(escena_mara_darven.get("lineas", []))
		if escena_mara_texto.contains("entregues la vida de alguien") or escena_mara_texto.contains("No te pediré que mientas"):
			errores.append("La escena de Mara y Darven dramatiza innecesariamente una petición de información.")
		var escena_ivo_texto := str(escena_ivo_elian.get("lineas", []))
		if escena_ivo_texto.contains("todos cambiaran sus planes por mí") or escena_ivo_texto.contains("la comida no se va a marchar"):
			errores.append("La escena de Ivo y Elian conserva una respuesta demasiado escrita para la situación.")

	# Las cadenas con etapas son historia; reuniones y sucesos diarios
	# siguen siendo opcionales y pueden volver a aparecer.
	var historia_principal: Dictionary = NPCConversationSystemScript.CONVERSACIONES[0]
	var historia_local: Dictionary = NPCConversationSystemScript.CONVERSACIONES_HABITANTES[0]
	var charla_reunion: Dictionary = NPCConversationSystemScript.CONVERSACIONES_REUNION_CASTILLO[0]
	var acontecimiento: Dictionary = NPCConversationSystemScript.ACONTECIMIENTOS_DIARIOS[0]
	if not NPCConversationSystemScript.es_conversacion_historia(historia_principal):
		errores.append("Las cadenas principales deben clasificarse como historia.")
	if not NPCConversationSystemScript.es_conversacion_historia(historia_local):
		errores.append("Las historias locales de habitantes deben clasificarse como historia.")
	# Las historias de Ivo forman una cadena: cada hilo debe terminar sus
	# tres etapas antes de desbloquear el siguiente, no basta con iniciarlo.
	var requisito_nima: Dictionary = investigacion_ivo.get("requiere_progreso", {})
	var requisito_saira: Dictionary = contacto_saira_ivo.get("requiere_progreso", {})
	if str(requisito_nima.get("clave", "")) != "mara_ivo_apoyo" or int(requisito_nima.get("etapa", 0)) != 3:
		errores.append("La investigación de Nima debe esperar a que concluya la historia de apoyo de Mara e Ivo.")
	if str(requisito_saira.get("clave", "")) != "nima_ivo_investigacion" or int(requisito_saira.get("etapa", 0)) != 3:
		errores.append("El contacto de Saira debe esperar a que concluya la investigación de Nima e Ivo.")
	if not NPCConversationSystemScript.es_conversacion_opcional(charla_reunion):
		errores.append("Las reuniones ambientales deben ser opcionales.")
	if not NPCConversationSystemScript.es_conversacion_opcional(acontecimiento):
		errores.append("Los acontecimientos diarios deben ser opcionales.")

	# Las historias pueden esperar a un día y una franja concretos.
	var historia_programada := historia_local.duplicate(true)
	historia_programada["activacion_historia"] = {"anio": 2, "dia": 7, "hora_desde": 9.0, "hora_hasta": 12.0}
	if not NPCConversationSystemScript.cumple_activacion_historia(historia_programada, {"anio": 2, "dia": 7, "hora_del_dia": 10.0}):
		errores.append("La historia programada no se activa dentro de su día y horario.")
	if NPCConversationSystemScript.cumple_activacion_historia(historia_programada, {"anio": 2, "dia": 8, "hora_del_dia": 10.0}):
		errores.append("La historia programada se activa fuera del día acordado.")

	var npc := CreatureScene.instantiate() as Creature
	var dialogo := DialogueSystemScript.new() as DialogueSystem
	if npc == null or dialogo == null:
		_fail(["No se pudieron crear los objetos de prueba."])
		return

	add_child(npc)
	add_child(dialogo)

	# La resolución de hablantes conserva la prioridad del NPC que inició el diálogo.
	npc.nombre_individual = "Mara"
	dialogo._fuente = npc
	var respuesta_social_mara := dialogo._resolver_respuesta_npc(
		{"respuesta_variantes_personalidad": {}, "respuesta_variantes_relacion": {}},
		"Podemos quedarnos aquí. No hay ninguna prisa."
	)
	if respuesta_social_mara != "Si quieres, nos quedamos aquí. No tenemos apuro.":
		errores.append("Las respuestas elegidas desde el menú social no aplican el perfil de voz de Mara.")
	npc.nombre_individual = "Mara"
	dialogo._lineas = [{"texto": "Una última frase para leer."}]
	dialogo._indice_linea = 0
	dialogo._respuestas.clear()
	dialogo._acciones.clear()
	dialogo._respuestas = []
	dialogo._acciones.clear()
	if not dialogo._puede_cerrar_automaticamente():
		errores.append("Un diálogo final sin decisiones no quedó habilitado para cierre automático.")
	dialogo._respuestas = [{"texto": "Una pregunta", "jugador": "¿Qué tal?", "respuesta": "Bien."}]
	if dialogo._puede_cerrar_automaticamente():
		errores.append("El temporizador no debe cerrar el diálogo mientras espera una respuesta.")
	dialogo._respuestas.clear()
	if dialogo._obtener_tiempo_lectura_cierre() < DialogueSystemScript.TIEMPO_LECTURA_CIERRE_MINIMO:
		errores.append("La última línea no conserva un tiempo mínimo de lectura.")
	dialogo._abierto = true
	dialogo._texto_completo = "Una frase final."
	dialogo._indice_caracter = dialogo._texto_completo.length()
	dialogo._indice_linea = 0
	dialogo._lineas = [{"texto": dialogo._texto_completo}]
	dialogo._cierre_breve_pendiente = true
	dialogo._avanzar()
	if dialogo._indice_linea != 0 or not dialogo._abierto:
		errores.append("El avance general no debe cerrar una charla que espera el botón Cerrar.")
	dialogo._cierre_breve_pendiente = false
	dialogo._abierto = false
	if DialoguePortraitResolverScript.buscar_npc_hablante(get_tree(), npc, "") != npc:
		errores.append("El resolver de retratos no conserva la fuente para un hablante vacío.")
	if DialoguePortraitResolverScript.buscar_npc_hablante(get_tree(), npc, "Mara") != npc:
		errores.append("El resolver de retratos no encuentra al NPC por su nombre individual.")
	var conversacion_visual := NPCConversationSystemScript.new() as NPCConversationSystem
	add_child(conversacion_visual)
	var npc_ivo_historia := CreatureScene.instantiate() as Creature
	add_child(npc_ivo_historia)
	npc.nombre_individual = "Mara"
	npc_ivo_historia.nombre_individual = "Ivo"
	conversacion_visual._npc_por_nombre = {"mara": npc, "ivo": npc_ivo_historia}
	# Si una cinemática narrativa se aborta, debe liberar a ambos NPC y no
	# dejar la historia activa en un estado que impida nuevas conversaciones.
	var clave_historia_abortada := "historia_abortada_test"
	npc.set_meta("_conversacion_ambiental_activa", true)
	npc_ivo_historia.set_meta("_conversacion_ambiental_activa", true)
	conversacion_visual._conversacion_activa = {
		"clave": clave_historia_abortada,
		"tipo_contenido": "historia",
		"npc_a": "mara",
		"npc_b": "ivo",
		"lineas": [{"npc": "mara", "texto": "La escena no pudo comenzar."}]
	}
	conversacion_visual.finalizar_cinematica_historia(clave_historia_abortada, false)
	if not conversacion_visual._conversacion_activa.is_empty():
		errores.append("Una cinemática abortada dejó una historia bloqueando el sistema de conversaciones.")
	if npc.has_meta("_conversacion_ambiental_activa") or npc_ivo_historia.has_meta("_conversacion_ambiental_activa"):
		errores.append("Una cinemática abortada dejó participantes bloqueados.")
	conversacion_visual._conversacion_activa = {
		"clave": "historia_dialogo_compartido_test",
		"tipo_contenido": "historia",
		"lineas": [
			{"npc": "mara", "texto": "Esta escena debe usar el diálogo normal."},
			{"npc": "ivo", "texto": "Y conservar el cambio de hablante."}
		],
		"fondo": "res://assets/art/backgrounds/historia_test.png"
	}
	var datos_historia := conversacion_visual.obtener_dialogo_historia("historia_dialogo_compartido_test")
	var lineas_historia: Array = datos_historia.get("lineas", [])
	if lineas_historia.size() != 2:
		errores.append("La historia no se convirtió en una secuencia completa de diálogo compartido.")
	elif str(lineas_historia[0].get("hablante", "")) != "Mara" or str(lineas_historia[1].get("hablante", "")) != "Ivo":
		errores.append("La conversión de historia no conservó los hablantes de cada intervención.")
	if str(datos_historia.get("fondo", "")) != "res://assets/art/backgrounds/historia_test.png":
		errores.append("La conversión de historia perdió la referencia opcional a su imagen de fondo.")
	conversacion_visual._conversacion_activa.clear()
	var burbuja_prueba := conversacion_visual._obtener_burbuja(npc)
	var texto_burbuja := burbuja_prueba.get_node_or_null("Text") as Label
	if texto_burbuja == null or texto_burbuja.has_theme_font_override("font"):
		errores.append("Las burbujas ambientales deben heredar la tipografía normal, no Pixelgrafia.")
	if ResourceLoader.exists("res://assets/art/UI/Menus/button_normal.png"):
		if not burbuja_prueba.get_theme_stylebox("panel") is StyleBoxTexture:
			errores.append("Las burbujas ambientales no usan el fondo button_normal.")
	# Ivo, Mara y Nima deben recorrer la misma política de opciones que
	# cualquier otro habitante, incluso cuando el NPC inicia la conversación.
	dialogo._fuente = npc
	# Una segunda interacción no debe sustituir el diálogo activo ni dejar
	# pausado al NPC que estaba hablando.
	var npc_alternativo := CreatureScene.instantiate() as Creature
	add_child(npc_alternativo)
	dialogo._abierto = true
	dialogo._fuente = npc
	var reemplazo_dialogo_aceptado := dialogo.abrir(
		{"lineas": [{"hablante": "Otro NPC", "texto": "No debería reemplazar la conversación."}]},
		npc_alternativo
	)
	if reemplazo_dialogo_aceptado or dialogo._fuente != npc:
		errores.append("Una interacción nueva sustituyó una conversación que seguía abierta.")
	dialogo._abierto = false
	dialogo._fuente = npc
	# Una intervención terminal siempre muestra una salida explícita.
	var dialogo_prueba_cierre := DialogueSystemScript.new() as DialogueSystem
	add_child(dialogo_prueba_cierre)
	var boton_cierre_prueba := Button.new()
	var respuestas_prueba := GridContainer.new()
	dialogo_prueba_cierre.add_child(boton_cierre_prueba)
	dialogo_prueba_cierre.add_child(respuestas_prueba)
	dialogo_prueba_cierre.action_button = boton_cierre_prueba
	dialogo_prueba_cierre.cancel_button = Button.new()
	dialogo_prueba_cierre.add_child(dialogo_prueba_cierre.cancel_button)
	dialogo_prueba_cierre._respuestas_container = respuestas_prueba
	var lineas_terminal: Array[Dictionary] = [{"hablante": "Mara", "texto": "Hasta luego."}]
	dialogo_prueba_cierre._lineas = lineas_terminal
	dialogo_prueba_cierre._indice_linea = 0
	dialogo_prueba_cierre._texto_completo = "Hasta luego."
	dialogo_prueba_cierre._indice_caracter = dialogo_prueba_cierre._texto_completo.length()
	dialogo_prueba_cierre._respuestas.clear()
	dialogo_prueba_cierre._acciones.clear()
	dialogo_prueba_cierre._abierto = true
	dialogo_prueba_cierre._actualizar_boton_accion()
	if not dialogo_prueba_cierre.esta_abierto() or boton_cierre_prueba.visible:
		errores.append("La última frase se cerró antes de dar tiempo para leerla.")
	dialogo_prueba_cierre._process(dialogo_prueba_cierre._obtener_tiempo_lectura_cierre() + 0.1)
	if dialogo_prueba_cierre.esta_abierto():
		errores.append("Una conversación sin despedida ni opciones no se cerró al terminar su tiempo de lectura.")
	# Una acción desconocida o fallida no puede dejar el diálogo bloqueado.
	var accion_desconocida: Array[Dictionary] = [{"tipo": "accion_no_registrada"}]
	dialogo_prueba_cierre._acciones = accion_desconocida
	dialogo_prueba_cierre._ejecutar_accion_dialogo()
	if not dialogo_prueba_cierre._acciones.is_empty() or dialogo_prueba_cierre.esta_abierto() or boton_cierre_prueba.visible:
		errores.append("Una acción no resuelta no cerró automáticamente el diálogo.")
	# La tecla de avanzar debe ejecutar la acción terminal en vez de saltarla.
	dialogo_prueba_cierre._abierto = true
	dialogo_prueba_cierre._lineas = [{"hablante": "Mara", "texto": "Hasta luego."}]
	dialogo_prueba_cierre._indice_linea = 0
	dialogo_prueba_cierre._texto_completo = "Hasta luego."
	dialogo_prueba_cierre._indice_caracter = dialogo_prueba_cierre._texto_completo.length()
	dialogo_prueba_cierre._acciones = accion_desconocida.duplicate(true)
	dialogo_prueba_cierre._avanzar()
	if not dialogo_prueba_cierre._acciones.is_empty() or dialogo_prueba_cierre.esta_abierto() or boton_cierre_prueba.visible:
		errores.append("Avanzar con teclado no cerró el diálogo tras resolver la acción final.")
	dialogo_prueba_cierre._respuestas = [{"texto": "Preguntar", "jugador": "¿Qué tal?", "respuesta": "Bien."}]
	dialogo_prueba_cierre._abierto = true
	dialogo_prueba_cierre._seleccionar_respuesta(0)
	if dialogo_prueba_cierre.esta_abierto() or boton_cierre_prueba.visible:
		errores.append("Una respuesta seleccionada después de desaparecer el NPC no cerró el diálogo.")
	# Si las opciones no tienen un contenedor visible, el avance debe cerrar.
	dialogo_prueba_cierre._abierto = true
	var lineas_sin_respuestas_visibles: Array[Dictionary] = [{"hablante": "Mara", "texto": "Nos vemos."}]
	dialogo_prueba_cierre._lineas = lineas_sin_respuestas_visibles
	dialogo_prueba_cierre._indice_linea = 0
	dialogo_prueba_cierre._texto_completo = "Nos vemos."
	dialogo_prueba_cierre._indice_caracter = dialogo_prueba_cierre._texto_completo.length()
	var respuestas_invisibles: Array[Dictionary] = [{"texto": "Opción invisible"}]
	dialogo_prueba_cierre._respuestas = respuestas_invisibles
	dialogo_prueba_cierre._respuestas_container = null
	dialogo_prueba_cierre._avanzar()
	if dialogo_prueba_cierre.esta_abierto():
		errores.append("El diálogo queda abierto cuando sus opciones no pueden mostrarse.")
	dialogo_prueba_cierre._respuestas_container = respuestas_prueba
	# Toda ubicación que puede recibir una rutina debe tener un nombre natural
	# en los diálogos de tránsito; no dejar destinos válidos como "su próximo destino".
	var destinos_rutina: Array[String] = [
		"plaza", "panaderia", "posada", "forja", "herbolario", "vivero",
		"cuartel", "registro", "casa_comercio", "archivo_real", "sala_consejo",
		"casa_estudio", "casa_elian", "casa_bruna", "casa_darven",
		"casa_saira", "casa_narel", "castillo", "vivienda_oeste_01",
		"vivienda_oeste_02", "vivienda_oeste_03", "vivienda_oeste_04",
		"vivienda_oeste_05", "vivienda_oeste_06", "vivienda_oeste_07",
		"vivienda_oeste_08", "vivienda_oeste_10", "vivienda_oeste_11",
		"casa_granjeros", "biblioteca", "centro_expediciones", "taberna",
		"escuela", "clinica", "reparaciones", "carpinteria", "granero",
		"molino", "corrales"
	]
	for destino_rutina in destinos_rutina:
		var nombre_destino := dialogo._nombre_ubicacion_rutina(destino_rutina)
		if nombre_destino == "un lugar de Torres" or nombre_destino == "su próximo destino":
			errores.append("El diálogo no reconoce el destino de rutina: %s." % destino_rutina)
	dialogo._dialogo_en_transito = false
	for nombre_iniciativa in ["Elian", "Bruna", "Darven", "Saira", "Narel", "Mara", "Ivo", "Nima", "Abel", "Liam"]:
		npc.nombre_individual = nombre_iniciativa
		var iniciativa_amigo := conversacion_visual._crear_dialogo_iniciativa_amigo(
			npc,
			{"anio": 1, "dia": 1, "hora_del_dia": 12.0}
		)
		var opciones_iniciativa: Array = iniciativa_amigo.get("respuestas", [])
		if iniciativa_amigo.has("_continuar_menu_social"):
			errores.append("%s conserva una marca del antiguo menú social." % nombre_iniciativa)
		if opciones_iniciativa.size() < 3:
			errores.append("%s no recibió las opciones iniciales de su iniciativa." % nombre_iniciativa)
		else:
			for indice_opcion in range(3):
				if bool((opciones_iniciativa[indice_opcion] as Dictionary).get("despedida", false)):
					errores.append("%s termina prematuramente una respuesta de conversación amistosa." % nombre_iniciativa)
		var respuestas_mision := conversacion_visual._crear_respuestas_iniciativa(npc, "mision", false)
		for respuesta_mision in respuestas_mision:
			if not bool(respuesta_mision.get("despedida", false)):
				errores.append("El seguimiento de misión de %s debe conservar su cierre explícito." % nombre_iniciativa)

	dialogo._dialogo_en_transito = false
	if not dialogo._debe_generar_conversacion_social_breve({"clave": "principal"}):
		errores.append("Un diálogo cotidiano debe ofrecer temas contextuales.")
	if dialogo._debe_generar_conversacion_social_breve({"tipo_contenido": "historia"}):
		errores.append("Una escena de historia no debe generar temas contextuales.")
	if dialogo._debe_generar_conversacion_social_breve({"_sin_menu_social": true}):
		errores.append("La marca explícita sin opciones contextuales debe respetarse.")
	if dialogo._debe_generar_conversacion_social_breve({"respuestas": [{"texto": "Elección"}]}):
		errores.append("Las respuestas escritas para una escena deben prevalecer sobre los temas generados.")
	if dialogo._debe_generar_conversacion_social_breve({"acciones": [{"tipo": "evento_social"}]}):
		errores.append("Las acciones propias de una escena no deben mezclarse con temas cotidianos.")
	# Una opción incompleta no puede dejar una conversación esperando una
	# respuesta que no tiene texto para mostrar.
	if dialogo._respuesta_es_utilizable({"texto": "Opción sin respuesta", "jugador": "¿Qué tal?"}):
		errores.append("Una respuesta sin reacción del NPC se considera seleccionable.")
	if not dialogo._respuesta_es_utilizable({"texto": "Tema", "jugador": "¿Qué tal?", "respuesta": "Todo bien."}):
		errores.append("Una opción contextual completa debe poder seleccionarse.")
	npc.nombre_individual = "Ivo"
	var recuerdo_ivo := dialogo._crear_dialogo_recuerdo_social({
		"tipo": "tema_conversacion",
		"titulo": "los viajes de Saira",
		"frase_jugador": "¿Crees que Saira debería viajar menos?",
		"respuesta_npc": "No quiero decidir eso por ella."
	})
	var texto_recuerdo_ivo := str(recuerdo_ivo.get("lineas", [{}])[0].get("texto", ""))
	if not texto_recuerdo_ivo.contains("los viajes de Saira") or not texto_recuerdo_ivo.contains("¿Cómo te fue con eso al final?"):
		errores.append("Ivo no retoma el tema anterior con una pregunta cotidiana.")
	if texto_recuerdo_ivo.contains("Dijiste:") or texto_recuerdo_ivo.contains("¿Crees que Saira debería viajar menos?"):
		errores.append("Ivo repite literalmente la frase anterior en vez de continuar la charla.")
	npc.nombre_individual = "Mara"
	var recuerdo_mara := dialogo._crear_dialogo_recuerdo_social({
		"tipo": "tema_conversacion",
		"titulo": "su vida en Torres",
		"frase_jugador": "Me gusta este pueblo.",
		"respuesta_npc": "Me alegra que te sientas a gusto."
	})
	var texto_recuerdo_mara := str(recuerdo_mara.get("lineas", [{}])[0].get("texto", ""))
	if not texto_recuerdo_mara.contains("Si todavía quieres hablar de eso, te escucho"):
		errores.append("Mara no conserva su forma prudente de retomar un tema personal.")
	npc.nombre_individual = "Nima"
	var recuerdo_nima := dialogo._crear_dialogo_recuerdo_social({
		"tipo": "tema_conversacion",
		"titulo": "las observaciones Oris",
		"frase_jugador": "Vi algo extraño cerca del río.",
		"respuesta_npc": "Habría que comprobarlo."
	})
	var texto_recuerdo_nima := str(recuerdo_nima.get("lineas", [{}])[0].get("texto", ""))
	if not texto_recuerdo_nima.contains("¿Averiguaste algo más?"):
		errores.append("Nima no formula una continuación coherente con su curiosidad.")
	npc.set_meta("rutina_en_transito", true)
	dialogo._fuente = npc

	# La frase de Nima sobre ordenar notas en casa debe terminar en opciones
	# sociales y no quedarse como una intervención sin continuación.
	npc.nombre_individual = "Nima"
	npc.set_meta("rutina_actual", "estudiar")
	npc.set_meta("rutina_ubicacion", "casa_narel")
	npc.set_meta("rutina_en_transito", false)
	npc.set_meta("rutina_en_edificio", false)
	npc.datos["actividad_actual"] = "estudiar"
	var dialogo_rutina_nima := dialogo._crear_dialogo_rutina_contextual()
	var texto_rutina_nima := str(dialogo_rutina_nima.get("lineas", [{}])[0].get("texto", ""))
	if not texto_rutina_nima.contains("Estoy ordenando algunas notas en casa"):
		errores.append("Nima no genera el diálogo contextual de sus notas en casa.")

	# La opción cotidiana de respaldo conserva la voz y el ritmo de cada habitante.
	npc.nombre_individual = "Mara"
	var dia_mara := str(dialogo._crear_opcion_dia_social().get("respuesta", ""))
	if not dia_mara.contains("No suelo quedarme mucho rato fuera"):
		errores.append("Mara recibió una respuesta sobre su día que no refleja su preferencia por la tranquilidad.")
	npc.nombre_individual = "Ivo"
	var dia_ivo := str(dialogo._crear_opcion_dia_social().get("respuesta", ""))
	if not dia_ivo.contains("parar un par de veces para descansar"):
		errores.append("La respuesta de Ivo sobre su día no considera que necesita hacer pausas.")
	npc.nombre_individual = "Nima"
	var dia_nima := str(dialogo._crear_opcion_dia_social().get("respuesta", ""))
	if not dia_nima.contains("fenómenos Oris"):
		errores.append("La respuesta de Nima sobre su día no refleja su investigación Oris.")
	npc.nombre_individual = "Bruna"

	if dialogo._es_dialogo_en_transito({"clave": "rutina_contextual"}):
		errores.append("Una conversación cotidiana se clasificó como diálogo de tránsito por la marca de movimiento.")
	if dialogo._es_dialogo_en_transito({"clave": "rutina_en_transito"}):
		errores.append("Una rutina en tránsito siguió tratándose como cierre automático sin declarar ese modo.")
	if not dialogo._es_dialogo_en_transito({"_dialogo_breve_sin_opciones": true}):
		errores.append("Un diálogo breve explícito dejó de reconocerse.")

	# El contexto de rutina distingue movimiento, trabajo y presencia en interiores.
	npc.nombre_individual = "Bruna"
	npc._world_data_dependency = null
	if not dialogo._actividad_es_desplazamiento("caminar") or not dialogo._actividad_es_desplazamiento("caminando") or not dialogo._actividad_es_desplazamiento("paseando") or not dialogo._actividad_es_desplazamiento("recorriendo") or dialogo._actividad_impide_una_conversacion_larga("caminar"):
		errores.append("Caminar se clasificó como una actividad que impide conversar.")
	var saludo_en_transito := dialogo._obtener_texto_rutina_personaje("bruna", "rutina", "caminar", "la plaza", true, false, false)
	if saludo_en_transito.contains("no puedo parar") or saludo_en_transito.contains("ocupado") or not (saludo_en_transito.contains("¿Qué necesitas?") or saludo_en_transito.contains("¿qué pasa?")):
		errores.append("El saludo de tránsito de Bruna no suena como una interrupción natural.")
	var saludo_en_edificio := dialogo._obtener_texto_rutina_personaje("bruna", "rutina", "caminar", "la plaza", true, true, false)
	if saludo_en_edificio.contains("plaza") or saludo_en_edificio.contains("Voy hacia") or saludo_en_edificio.contains("Tengo que llegar"):
		errores.append("Un NPC que camina dentro de un edificio anunció un destino exterior.")
	dialogo._contexto_rutina_conversacion = {"actividad": "caminar"}
	if not dialogo._dialogo_requiere_lectura_lenta():
		errores.append("Un NPC que camina no activa el ritmo de lectura pausado.")
	if DialogueSystemScript.INTERVALO_CARACTER_CAMINANDO >= 0.01 or DialogueSystemScript.INTERVALO_CARACTER_NORMAL >= 0.005:
		errores.append("La escritura de los diálogos no se aceleró lo suficiente.")
	dialogo._contexto_rutina_conversacion["actividad"] = "trabajar"
	if dialogo._dialogo_requiere_lectura_lenta():
		errores.append("Un NPC que trabaja recibió el ajuste de lectura reservado al desplazamiento.")
	if not dialogo._obtener_descripcion_actividad_dialogo("pasear").is_empty():
		errores.append("Pasear debe quedar fuera de las descripciones de trabajo.")
	var descripcion_descanso := dialogo._obtener_descripcion_actividad_dialogo("descansar")
	if not descripcion_descanso.contains("descanso"):
		errores.append("El contexto de diálogo debe poder describir que el NPC está descansando.")

	# Preguntar por el día debe reflejar la actividad actual y el momento.
	npc.nombre_individual = "Bruna"
	npc.datos["actividad_actual"] = "forjar"
	var dia_forjando := dialogo._crear_opcion_dia_social()
	if not str(dia_forjando.get("respuesta", "")).contains("trabajando en la forja"):
		errores.append("La respuesta sobre el día ignora que Bruna está trabajando en la forja.")
	npc.datos["actividad_actual"] = "caminar"
	var dia_caminando := dialogo._crear_opcion_dia_social()
	if str(dia_caminando.get("respuesta", "")).contains("estoy caminando"):
		errores.append("La respuesta sobre el día presenta caminar como una tarea laboral.")
	npc.datos["actividad_actual"] = "pasear"


	# El generador selecciona hasta cuatro frases sin añadir despedida ni cumplido fijo.
	var generador_breve := DialogueSystemScript.new()
	var candidatas_breves: Array[Dictionary] = [
		{"clave": "evento", "texto": "Un acontecimiento", "jugador": "¿Qué ocurrió?", "respuesta": "Te lo cuento.", "importancia": 5.0},
		{"clave": "personal", "texto": "Un asunto personal", "jugador": "¿Cómo te has sentido?", "respuesta": "He estado bien.", "importancia": 3.0},
		{"clave": "mundo", "texto": "Sobre Torres", "jugador": "¿Qué opinas de Torres?", "respuesta": "Es un buen lugar.", "importancia": 2.0},
		{"clave": "oficio", "texto": "Sobre su oficio", "jugador": "¿Cómo va tu trabajo?", "respuesta": "Todo marcha bien.", "importancia": 1.5},
		{"clave": "extra", "texto": "Otra pregunta", "jugador": "¿Qué haces en tu tiempo libre?", "respuesta": "Me gusta descansar.", "importancia": 1.0}
	]
	var opciones_breves := generador_breve._completar_opciones_conversacion(candidatas_breves, {})
	if opciones_breves.size() != 4:
		errores.append("El generador debe seleccionar hasta cuatro opciones.")
	for opcion_breve in opciones_breves:
		if str(opcion_breve.get("clave", "")) == "despedirse" or bool(opcion_breve.get("despedida", false)):
			errores.append("La despedida debe realizarse al cerrar, no como una opción.")
		if str(opcion_breve.get("clave", "")) in ["cumplido", "cumplido_personal"]:
			errores.append("No debe aparecer el antiguo cumplido genérico como opción fija.")
	generador_breve.free()

	# La apertura del diálogo no debe ejecutar el resolver social: se prepara
	# después de que el saludo haya terminado de mostrarse.
	var apertura_diferida := DialogueSystemScript.new()
	apertura_diferida._modo_conversacion_breve = true
	apertura_diferida._opciones_breves_pendientes = true
	apertura_diferida._texto_completo = "Saludo"
	apertura_diferida._indice_caracter = 0
	apertura_diferida._indice_linea = 0
	apertura_diferida._lineas = [{"texto": "Saludo"}]
	apertura_diferida._respuestas = []
	apertura_diferida._actualizar_boton_accion()
	if not apertura_diferida._opciones_breves_pendientes:
		errores.append("Las opciones sociales no deben prepararse antes de terminar el saludo.")
	apertura_diferida.free()

	# La respuesta final exige un avance explícito y no se cierra por temporizador.
	var cierre_breve_prueba := DialogueSystemScript.new()
	cierre_breve_prueba._cierre_breve_pendiente = true
	cierre_breve_prueba._lineas = [{"texto": "Respuesta del NPC"}]
	cierre_breve_prueba._indice_linea = 0
	cierre_breve_prueba._texto_completo = "Respuesta del NPC"
	cierre_breve_prueba._indice_caracter = cierre_breve_prueba._texto_completo.length()
	cierre_breve_prueba.action_button = Button.new()
	cierre_breve_prueba.cancel_button = Button.new()
	cierre_breve_prueba._respuestas_container = GridContainer.new()
	cierre_breve_prueba.add_child(cierre_breve_prueba.action_button)
	cierre_breve_prueba.add_child(cierre_breve_prueba.cancel_button)
	cierre_breve_prueba.add_child(cierre_breve_prueba._respuestas_container)
	cierre_breve_prueba._actualizar_boton_accion()
	if not cierre_breve_prueba._respuestas_container.visible or cierre_breve_prueba._respuestas_container.get_child_count() != 1:
		errores.append("La respuesta final debe mostrar Cerrar dentro de las opciones.")
	else:
		var opcion_cerrar := cierre_breve_prueba._respuestas_container.get_child(0) as Button
		if opcion_cerrar.name != "DialogueCloseOption" or opcion_cerrar.text != "Cerrar":
			errores.append("Cerrar debe compartir el aspecto y contenedor de las opciones.")
	if cierre_breve_prueba.action_button.visible:
		errores.append("El botón independiente no debe usarse para cerrar la charla social.")
	if cierre_breve_prueba._puede_cerrar_automaticamente():
		errores.append("La respuesta final no debe desaparecer automáticamente.")
	cierre_breve_prueba.free()

	# Una escena debe devolver la cámara, el estado de locomoción y el bloqueo modal.
	var jugador_prueba := PlayerScene.instantiate() as Player
	var camara_prueba := Camera2D.new()
	var director_prueba := CutsceneDirectorScript.new() as CutsceneDirector
	add_child(jugador_prueba)
	add_child(camara_prueba)
	add_child(director_prueba)
	await get_tree().process_frame
	camara_prueba.zoom = Vector2(2.0, 2.0)
	director_prueba.configurar(jugador_prueba, dialogo, camara_prueba)
	# Un NPC sin la metadata opcional cinematica_npc_activa debe poder
	# congelarse y restaurarse sin provocar errores de Object.get_meta().
	if npc.has_meta("cinematica_npc_activa"):
		npc.remove_meta("cinematica_npc_activa")
	# La rutina previa se conserva tal como estaba antes de la cinemática.
	npc.set_meta("rutina_en_transito", true)
	director_prueba._guardar_estado_npc(npc)
	if not npc.has_meta("cinematica_npc_activa"):
		errores.append("La captura no marcó al NPC durante la cinemática.")
	director_prueba._restaurar_estado_temporal()
	if npc.has_meta("cinematica_npc_activa"):
		errores.append("La restauración dejó metadata cinematica_npc_activa que antes no existía.")
	if not npc.has_meta("rutina_en_transito") or not bool(npc.get_meta("rutina_en_transito")):
		errores.append("La restauración no conservó la metadata previa de la rutina del NPC.")
	# Incluso si un recurso antiguo solicita el modo en vivo, se normaliza a escena congelada.
	if director_prueba._normalizar_modo_cinematica("en_vivo") != "planeada":
		errores.append("El director todavía permite cinematográficas en tiempo real.")
	for ruta_recurso in [
		"res://resources/cutscenes/intercambio_social.tres",
		"res://resources/cutscenes/intercambio_interrumpido.tres",
		"res://resources/cutscenes/intercambio_con_tercero.tres",
		"res://resources/cutscenes/reunion_trio.tres"
	]:
		var secuencia := load(ruta_recurso) as CutsceneSequence
		if not is_instance_valid(secuencia) or secuencia.modo != "planeada":
			errores.append("La secuencia %s no está configurada como reproducción congelada." % ruta_recurso)
	jugador_prueba.velocity = Vector2(25.0, 0.0)
	jugador_prueba.state = Player.State.RUN
	camara_prueba.global_position = Vector2(600.0, 400.0)
	camara_prueba.zoom = Vector2(0.7, 0.7)
	director_prueba._ocupado = true
	director_prueba._clave_actual = "test_restauracion"
	director_prueba._modo_cinematica = "en_vivo"
	director_prueba.add_to_group("modal_ui")
	director_prueba._finalizar()
	if director_prueba.esta_activo() or director_prueba.is_in_group("modal_ui"):
		errores.append("La finalización de la cinemática dejó activo el bloqueo modal.")
	if camara_prueba.global_position.distance_to(jugador_prueba.global_position) > 0.01 or camara_prueba.zoom.distance_to(Vector2(2.0, 2.0)) > 0.01:
		errores.append("La finalización no devolvió la cámara y su zoom al jugador.")
	if jugador_prueba.velocity.length_squared() > 0.01 or jugador_prueba.state != Player.State.IDLE:
		errores.append("La finalización no restableció la locomoción del jugador.")

	dialogo_prueba_cierre.queue_free()
	conversacion_visual.queue_free()
	npc_ivo_historia.queue_free()
	director_prueba.queue_free()
	camara_prueba.queue_free()
	jugador_prueba.queue_free()
	npc.queue_free()
	dialogo.queue_free()
	await get_tree().process_frame

	if not errores.is_empty():
		_fail(errores)
		return

	print("DialogueSocialFlow: PASS")
	get_tree().quit(0)


func _fail(errores: Array[String]) -> void:
	for error in errores:
		push_error("DialogueSocialMenu: FAIL: " + error)
	get_tree().quit(1)
