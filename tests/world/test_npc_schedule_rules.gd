extends Node

const Rules = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const ScheduleSystem = preload("res://scripts/world/npc/npc_schedule_system.gd")


func _ready() -> void:
	var errores: Array[String] = []

	_comprobar_hora("09:30", 570, errores)
	_comprobar_hora("00:00", 0, errores)
	_comprobar_hora("23:59", 1439, errores)
	_comprobar_hora(" 08:05 ", 485, errores)
	_comprobar_hora("24:00", -1, errores)
	_comprobar_hora("12:60", -1, errores)
	_comprobar_hora("abc", -1, errores)
	_comprobar_hora("12", -1, errores)
	_comprobar_hora("12:30:45", 750, errores)
	_comprobar_horario_nocturno(errores)
	_comprobar_pausa_reloj_actividad(errores)
	_comprobar_produccion_con_interior_cerrado(errores)
	_comprobar_vigencia_reserva_puesto(errores)
	_comprobar_limpieza_metadatos_muerte(errores)
	_comprobar_normalizacion_reubicacion_interior(errores)
	_comprobar_diagnostico_produccion(errores)
	_comprobar_preferencias_mueble_estacion(errores)

	_comprobar_seleccion_rutina(errores)
	_comprobar_rutinas_dia_libre(errores)
	_comprobar_calendario_comunitario(errores)
	_comprobar_eventos_comunitarios_sin_objetos_visual(errores)
	_comprobar_siguiente_rutina(errores)
	_comprobar_ciclo_semanal_continuo(errores)
	_comprobar_tramo_intervalo_libre(errores)
	_comprobar_orden_puestos_por_distancia(errores)
	_comprobar_actividad_cabe_en_intervalo(errores)
	_comprobar_fin_actividad_ocio(errores)
	_comprobar_estimacion_tiempo_viaje(errores)
	_comprobar_satisfaccion_y_eventos(errores)
	_comprobar_reconsideracion_ocio(errores)
	_comprobar_aprendizaje_actividad(errores)
	_comprobar_resultado_ponderado(errores)
	_comprobar_respaldo_castillo(errores)
	_comprobar_catalogo_ocio(errores)
	_comprobar_normalizacion_opciones_ocio(errores)
	_comprobar_desplazamiento_ocio(errores)
	_comprobar_desplazamiento_evento(errores)
	_comprobar_turnos_comercio(errores)
	_comprobar_evaluacion_invitacion(errores)
	_comprobar_requisitos_encuentro_trio(errores)
	_comprobar_ubicaciones_hogar(errores)
	_comprobar_patrones_paseo_exterior(errores)

	_comprobar_dia([], 2, true, errores)
	_comprobar_dia(null, 2, true, errores)
	_comprobar_dia([0, 2, 4], 2, true, errores)
	_comprobar_dia([0.0, 2.0, 4.0], 2, true, errores)
	_comprobar_dia(["0", "2", "4"], 2, true, errores)
	_comprobar_dia([" 2 "], 2, true, errores)
	_comprobar_dia([0, 1, 3], 2, false, errores)
	_comprobar_dia(["martes"], 2, false, errores)
	_comprobar_dia("2", 2, true, errores)

	if errores.is_empty():
		print("NPCScheduleRules: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("NPCScheduleRules: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_horario_nocturno(errores: Array[String]) -> void:
	var casos: Array[Dictionary] = [
		{"minutos": -1, "esperado": false},
		{"minutos": 0, "esperado": true},
		{"minutos": 359, "esperado": true},
		{"minutos": 360, "esperado": false},
		{"minutos": 1259, "esperado": false},
		{"minutos": 1260, "esperado": true},
		{"minutos": 1439, "esperado": true},
		{"minutos": 1440, "esperado": false}
	]
	for caso in casos:
		var minutos := int(caso["minutos"])
		var esperado := bool(caso["esperado"])
		if Rules.es_horario_nocturno(minutos) != esperado:
			errores.append("es_horario_nocturno(%d) debe ser %s." % [minutos, str(esperado)])


func _comprobar_pausa_reloj_actividad(errores: Array[String]) -> void:
	# Una conversación de 25 minutos desplaza el inicio de la tarea 25 minutos,
	# incluso cuando la pausa cruza medianoche.
	if Rules.desplazar_minuto_por_pausa(600, 25) != 625:
		errores.append("El reloj de una actividad debe excluir la duración del diálogo.")
	if Rules.desplazar_minuto_por_pausa(1430, 20) != 10:
		errores.append("La pausa debe desplazar correctamente el anclaje al cruzar medianoche.")
	if Rules.desplazar_minuto_por_pausa(600, -5) != 600:
		errores.append("Una pausa negativa no debe retroceder el reloj de actividad.")
	if Rules.calcular_minutos_pausa(600, 625) != 25:
		errores.append("La reanudación debe medir correctamente una pausa dentro del mismo día.")
	if Rules.calcular_minutos_pausa(1430, 10) != 20:
		errores.append("La reanudación debe medir correctamente una pausa que cruza medianoche.")
	if Rules.calcular_minutos_pausa(10, 10) != 0:
		errores.append("Una conversación sin tiempo transcurrido no debe desplazar la actividad.")


func _comprobar_produccion_con_interior_cerrado(errores: Array[String]) -> void:
	if not ScheduleSystem.interior_objetivo_activo(true, "panaderia", "PANADERIA"):
		errores.append("Debe reconocer como abierto el interior concreto del NPC.")
	if ScheduleSystem.interior_objetivo_activo(true, "forja", "panaderia"):
		errores.append("Abrir la forja no debe bloquear la producción en la panadería cerrada.")
	if ScheduleSystem.interior_objetivo_activo(false, "panaderia", "panaderia"):
		errores.append("Un interior cerrado no debe marcarse como activo.")
	var casos: Array[Dictionary] = [
		{"activo": false, "dentro": true, "puesto": true, "terminada": true, "esperado": true},
		{"activo": false, "dentro": true, "puesto": true, "terminada": false, "esperado": false},
		{"activo": false, "dentro": false, "puesto": true, "terminada": true, "esperado": false},
		{"activo": false, "dentro": true, "puesto": false, "terminada": true, "esperado": false},
		{"activo": true, "dentro": true, "puesto": true, "terminada": true, "esperado": false}
	]
	for caso in casos:
		var obtenido := ScheduleSystem.debe_completar_produccion_con_interior_cerrado(
			bool(caso["activo"]), bool(caso["dentro"]),
			bool(caso["puesto"]), bool(caso["terminada"])
		)
		if obtenido != bool(caso["esperado"]):
			errores.append("La producción en interior cerrado no respetó las condiciones de trabajo real: %s." % str(caso))


func _comprobar_diagnostico_produccion(errores: Array[String]) -> void:
	var receta := {"id": "receta_prueba"}
	var completada := Rules.crear_diagnostico_produccion(
		" Panaderia ", " HORNEAR ", 1500, "completada", receta
	)
	if str(completada.get("estado", "")) != "completada" or not bool(completada.get("completada", false)):
		errores.append("Una producción exitosa debe registrar un estado completado explícito.")
	if str(completada.get("edificio_id", "")) != "panaderia" or str(completada.get("actividad_clave", "")) != "hornear":
		errores.append("El diagnóstico debe normalizar edificio y actividad.")
	if int(completada.get("minuto", -1)) != 60 or str(completada.get("receta_id", "")) != "receta_prueba":
		errores.append("El diagnóstico debe conservar receta y minuto dentro del día.")

	var estados := [
		"catalogo_no_disponible", "receta_no_configurada",
		"game_state_no_disponible", "ejecucion_rechazada"
	]
	for estado in estados:
		var diagnostico := Rules.crear_diagnostico_produccion("forja", "reparar", 90, estado)
		if str(diagnostico.get("estado", "")) != estado:
			errores.append("El diagnóstico debe conservar el motivo: %s." % estado)
		if bool(diagnostico.get("completada", true)):
			errores.append("Un intento no completado no debe registrarse como exitoso: %s." % estado)
		if not str(diagnostico.get("receta_id", "x")).is_empty():
			errores.append("Un intento sin receta no debe inventar un identificador.")


func _comprobar_preferencias_mueble_estacion(errores: Array[String]) -> void:
	var forja := Rules.obtener_preferencias_mueble_actividad("revisar_herramientas")
	if forja.is_empty() or forja[0] != "yunque":
		errores.append("Revisar herramientas debe priorizar el yunque de la forja.")
	var reparacion := Rules.obtener_preferencias_mueble_actividad("trabajar_en_la_forja")
	if reparacion.is_empty() or reparacion[0] != "yunque":
		errores.append("El trabajo de forja debe priorizar el yunque, no el horno.")
	var horneado := Rules.obtener_preferencias_mueble_actividad("hornear_pan")
	if horneado.is_empty() or horneado[0] != "horno":
		errores.append("Hornear debe priorizar el horno de la panadería.")
	var compra := Rules.obtener_preferencias_mueble_actividad("comprar_pan")
	if compra.is_empty() or compra[0] != "mostrador":
		errores.append("Comprar pan debe dirigir al NPC al mostrador de la panadería.")
	var lectura := Rules.obtener_preferencias_mueble_actividad("leer_apuntes")
	if lectura.is_empty() or lectura[0] != "mesa":
		errores.append("La lectura debe conservar la prioridad de mesas.")
	var fogon_hogar := Rules.obtener_preferencias_mueble_hogar("preparar_comida")
	if fogon_hogar.is_empty() or fogon_hogar[0] != "fogon":
		errores.append("La preparación de comida en una vivienda debe usar su fogón, no un horno de producción.")
	var armario_hogar := Rules.obtener_preferencias_mueble_hogar("ordenar_sus_espacios")
	if armario_hogar.is_empty() or armario_hogar[0] != "armario":
		errores.append("Ordenar una vivienda debe priorizar el armario doméstico.")


func _comprobar_hora(valor: Variant, esperado: int, errores: Array[String]) -> void:
	var obtenido: int = Rules.hora_a_minutos(valor)
	if obtenido != esperado:
		errores.append("hora_a_minutos(%s): esperado %d, obtenido %d" % [str(valor), esperado, obtenido])


func _comprobar_dia(
	dias: Variant,
	dia: int,
	esperado: bool,
	errores: Array[String]
) -> void:
	var obtenido: bool = Rules.coincide_dia(dias, dia)
	if obtenido != esperado:
		errores.append("coincide_dia(%s, %d): esperado %s, obtenido %s" % [
			str(dias), dia, str(esperado), str(obtenido)
	])


func _comprobar_seleccion_rutina(errores: Array[String]) -> void:
	var rutinas: Array = [
		{"clave": "trabajo", "hora_inicio": "09:00", "hora_fin": "17:00", "dias_semana": [1], "prioridad": 2},
		{"clave": "guardia", "hora_inicio": "10:00", "hora_fin": "12:00", "dias_semana": [1], "prioridad": 5},
		{"clave": "inactiva", "hora_inicio": "10:00", "hora_fin": "12:00", "dias_semana": [1], "prioridad": 99, "activo": false},
		{"clave": "hora_invalida", "hora_inicio": "25:00", "hora_fin": "12:00", "dias_semana": [1], "prioridad": 100}
	]
	var resultado: Dictionary = Rules.seleccionar_rutina(rutinas, 1, 10 * 60 + 30)
	var elegida: Dictionary = resultado.get("rutina", {})
	if str(elegida.get("clave", "")) != "guardia":
		errores.append("La rutina activa de mayor prioridad no fue seleccionada.")

	var empate: Array = [
		{"clave": "primera", "hora_inicio": "09:00", "hora_fin": "13:00", "prioridad": 3},
		{"clave": "inicio_tardio", "hora_inicio": "10:00", "hora_fin": "14:00", "prioridad": 3}
	]
	resultado = Rules.seleccionar_rutina(empate, 0, 11 * 60)
	elegida = resultado.get("rutina", {})
	if str(elegida.get("clave", "")) != "inicio_tardio":
		errores.append("En empate de prioridad debe ganar la rutina con inicio más tardío.")

	var empate_exacto: Array = [
		{"clave": "primera", "hora_inicio": "09:00", "hora_fin": "13:00"},
		{"clave": "segunda", "hora_inicio": "09:00", "hora_fin": "14:00"}
	]
	resultado = Rules.seleccionar_rutina(empate_exacto, 0, 10 * 60)
	elegida = resultado.get("rutina", {})
	if str(elegida.get("clave", "")) != "primera":
		errores.append("Un empate exacto debe conservar el primer elemento de la lista.")

	var turno_nocturno: Array = [
		{"clave": "guardia_noche", "hora_inicio": "22:00", "hora_fin": "06:00", "dias_semana": [2]}
	]
	resultado = Rules.seleccionar_rutina(turno_nocturno, 2, 23 * 60)
	elegida = resultado.get("rutina", {})
	if str(elegida.get("clave", "")) != "guardia_noche":
		errores.append("El tramo nocturno posterior al inicio debe usar el día actual.")
	resultado = Rules.seleccionar_rutina(turno_nocturno, 3, 2 * 60)
	elegida = resultado.get("rutina", {})
	if str(elegida.get("clave", "")) != "guardia_noche":
		errores.append("El tramo nocturno anterior al fin debe usar el día anterior.")
	resultado = Rules.seleccionar_rutina(turno_nocturno, 3, 2 * 60)
	if not (resultado.get("rechazos", []) as Array).is_empty():
		errores.append("Una rutina nocturna válida no debe generar rechazos.")

	var dia_incorrecto: Dictionary = Rules.seleccionar_rutina(turno_nocturno, 2, 2 * 60)
	if not (dia_incorrecto.get("rutina", {}) as Dictionary).is_empty():
		errores.append("Una rutina nocturna no debe atribuir la madrugada al día equivocado.")

	var original: Array = [{"clave": "copia", "hora_inicio": "08:00", "hora_fin": "12:00", "datos": {"valor": 1}}]
	resultado = Rules.seleccionar_rutina(original, 0, 9 * 60)
	elegida = resultado.get("rutina", {})
	elegida["datos"]["valor"] = 99
	if int(original[0]["datos"]["valor"]) != 1:
		errores.append("La rutina devuelta debe ser una copia profunda y no mutar los datos originales.")


func _comprobar_rutinas_dia_libre(errores: Array[String]) -> void:
	var casos_manana: Array[Dictionary] = [
		{"npc": "Darven", "ubicacion": "cuartel", "actividad": "recorrer_alrededores"},
		{"npc": "Narel", "ubicacion": "archivo_real", "actividad": "leer"},
		{"npc": "Mara", "ubicacion": "vivienda_oeste_01", "actividad": "ordenar_sus_espacios"},
		{"npc": "Ivo", "ubicacion": "vivienda_oeste_02", "actividad": "descansar"},
		{"npc": "Nima", "ubicacion": "casa_estudio", "actividad": "revisar_apuntes"},
		{"npc": "Abel", "ubicacion": "castillo", "actividad": "atender_asuntos_del_castillo"},
		{"npc": "Liam", "ubicacion": "castillo", "actividad": "atender_asuntos_del_castillo"},
		{"npc": "Saira", "ubicacion": "plaza", "actividad": "pasear"},
		{"npc": "Elian", "ubicacion": "plaza", "actividad": "pasear"},
		{"npc": "Bruna", "ubicacion": "plaza", "actividad": "pasear"}
	]
	for caso in casos_manana:
		var rutina: Dictionary = Rules.seleccionar_rutina_dia_libre(caso["npc"], 600)
		if str(rutina.get("ubicacion_clave", "")) != str(caso["ubicacion"]):
			errores.append("Destino matutino incorrecto para %s." % caso["npc"])
		if str(rutina.get("actividad_clave", "")) != str(caso["actividad"]):
			errores.append("Actividad matutina incorrecta para %s." % caso["npc"])

	var casos_tarde: Array[Dictionary] = [
		{"npc": "Saira", "ubicacion": "casa_comercio", "actividad": "visitar_comerciantes"},
		{"npc": "Narel", "ubicacion": "casa_estudio", "actividad": "visitar_estudio"},
		{"npc": "Nima", "ubicacion": "casa_estudio", "actividad": "visitar_estudio"},
		{"npc": "Darven", "ubicacion": "plaza", "actividad": "descansar"},
		{"npc": "Mara", "ubicacion": "plaza", "actividad": "pasear_sin_prisa"},
		{"npc": "Ivo", "ubicacion": "plaza", "actividad": "descansar_y_saludar"},
		{"npc": "Elian", "ubicacion": "casa_elian", "actividad": "descansar_del_trabajo"},
		{"npc": "Bruna", "ubicacion": "casa_bruna", "actividad": "revisar_sus_herramientas"},
		{"npc": "Abel", "ubicacion": "castillo", "actividad": "organizar_asuntos_internos"},
		{"npc": "Liam", "ubicacion": "castillo", "actividad": "organizar_asuntos_internos"}
	]
	for caso in casos_tarde:
		var rutina: Dictionary = Rules.seleccionar_rutina_dia_libre(caso["npc"], 900)
		if str(rutina.get("ubicacion_clave", "")) != str(caso["ubicacion"]):
			errores.append("Destino vespertino incorrecto para %s." % caso["npc"])
		if str(rutina.get("actividad_clave", "")) != str(caso["actividad"]):
			errores.append("Actividad vespertina incorrecta para %s." % caso["npc"])

	var encuentro := Rules.seleccionar_rutina_dia_libre("Mara", 1020)
	if str(encuentro.get("clave", "")) != "dia_libre_encuentro" or str(encuentro.get("actividad_clave", "")) != "conversar":
		errores.append("El tramo de encuentro del día libre debe comenzar a las 17:00.")

	var regreso := Rules.seleccionar_rutina_dia_libre("Mara", 1200)
	if str(regreso.get("clave", "")) != "dia_libre_regreso" or str(regreso.get("ubicacion_clave", "")) != "vivienda_oeste_01":
		errores.append("El regreso al hogar debe comenzar a las 20:00.")
	var actividad_hogar_regreso := {
		"Elian": "preparar_comida", "Bruna": "revisar_sus_herramientas",
		"Darven": "revisar_su_equipo", "Saira": "organizar_sus_registros",
		"Narel": "leer", "Mara": "ordenar_sus_espacios",
		"Ivo": "descansar", "Nima": "revisar_apuntes"
	}
	for personaje in actividad_hogar_regreso:
		var rutina_hogar := Rules.seleccionar_rutina_dia_libre(personaje, 1200)
		if str(rutina_hogar.get("ubicacion_clave", "")) != ScheduleSystem.obtener_clave_hogar(personaje):
			errores.append("El bloque nocturno de %s debe permanecer en su vivienda." % personaje)
		if str(rutina_hogar.get("actividad_clave", "")) != str(actividad_hogar_regreso[personaje]):
			errores.append("El bloque nocturno de %s debe conservar su actividad doméstica." % personaje)

	var nombre_normalizado := Rules.seleccionar_rutina_dia_libre("  MARA  ", 600)
	if str(nombre_normalizado.get("actividad_clave", "")) != "ordenar_sus_espacios":
		errores.append("El nombre del NPC debe normalizar espacios y mayúsculas.")


func _comprobar_calendario_comunitario(errores: Array[String]) -> void:
	var evento := Rules.obtener_evento_comunitario(1, 0, 840)
	if str(evento.get("clave", "")) != "celebracion_estacional":
		errores.append("La celebración estacional debe comenzar a las 14:00 del primer día de estación.")
	evento = Rules.obtener_evento_comunitario(1, 4, 900)
	if str(evento.get("clave", "")) != "celebracion_estacional":
		errores.append("La celebración estacional debe tener prioridad sobre el mercado vecinal.")
	evento = Rules.obtener_evento_comunitario(2, 4, 540)
	if str(evento.get("clave", "")) != "mercado_vecinal":
		errores.append("El mercado vecinal debe comenzar a las 09:00 del quinto día.")
	if str(evento.get("nombre", "")) != "Mercado Vecinal" or str(evento.get("ubicacion", "")) != "la Plaza":
		errores.append("El mercado debe proporcionar el nombre y ubicación para su aviso visual.")
	evento = Rules.obtener_evento_comunitario(2, 4, 1019)
	if str(evento.get("clave", "")) != "mercado_vecinal":
		errores.append("El mercado vecinal debe mantenerse hasta antes de las 17:00.")
	evento = Rules.obtener_evento_comunitario(2, 4, 1020)
	if str(evento.get("clave", "")) != "comida_comunitaria":
		errores.append("La comida comunitaria debe comenzar a las 17:00.")
	evento = Rules.obtener_evento_comunitario(2, 4, 1200)
	if not evento.is_empty():
		errores.append("No debe haber eventos comunitarios desde las 20:00.")
	evento = Rules.obtener_evento_comunitario(2, 3, 900)
	if not evento.is_empty():
		errores.append("El mercado y la comida comunitaria sólo ocurren en el quinto día.")
	evento = Rules.obtener_evento_comunitario(2, 0, 900)
	if not evento.is_empty():
		errores.append("No debe haber evento ordinario fuera del quinto día.")


## Los eventos comunitarios describen actividades sociales; no generan objetos
## de utilería ni sustitutos geométricos en el suelo.
func _comprobar_eventos_comunitarios_sin_objetos_visual(errores: Array[String]) -> void:
	var casos: Array[Dictionary] = [
		Rules.obtener_evento_comunitario(1, 0, 840),
		Rules.obtener_evento_comunitario(2, 4, 540),
		Rules.obtener_evento_comunitario(2, 4, 1020)
	]
	var claves_visuales_obsoletas := [
		"objeto_visual", "tipo_visual", "sprite", "sprite_path",
		"asset_path", "objeto_dia", "objeto_etiqueta",
		"objeto_tipo", "objeto_posicion"
	]
	for evento in casos:
		if evento.is_empty():
			errores.append("Cada franja comunitaria debe conservar su evento social.")
			continue
		for clave in claves_visuales_obsoletas:
			if evento.has(clave):
				errores.append("El evento %s no debe definir utilería visual (%s)." % [
					str(evento.get("clave", "desconocido")), clave
				])



func _comprobar_siguiente_rutina(errores: Array[String]) -> void:
	var rutinas: Array = [
		{"clave": "trabajo_tarde", "hora_inicio": "15:00", "hora_fin": "18:00", "dias_semana": [0]}
	]
	var minutos := Rules.obtener_minutos_hasta_siguiente_rutina(rutinas, 0, 10 * 60)
	if minutos != 300:
		errores.append("El siguiente inicio del mismo día debe calcularse en minutos reales.")

	var siguiente_dia: Array = [
		{"clave": "trabajo_manana", "hora_inicio": "09:00", "hora_fin": "12:00", "dias_semana": [1]}
	]
	minutos = Rules.obtener_minutos_hasta_siguiente_rutina(siguiente_dia, 0, 10 * 60)
	if minutos != 23 * 60:
		errores.append("El inicio del día siguiente debe considerar el cambio de día.")

	var vuelta_ciclo: Array = [
		{"clave": "rutina_dia_cero", "hora_inicio": "06:00", "hora_fin": "08:00", "dias_semana": [0]}
	]
	minutos = Rules.obtener_minutos_hasta_siguiente_rutina(vuelta_ciclo, 4, 1300)
	if minutos != 500:
		errores.append("El cálculo debe envolver correctamente el ciclo de cinco días.")

	var sin_dia: Array = [
		{"clave": "rutina_diaria", "hora_inicio": "08:00", "hora_fin": "09:00"}
	]
	minutos = Rules.obtener_minutos_hasta_siguiente_rutina(sin_dia, 0, 10 * 60)
	if minutos != 22 * 60:
		errores.append("Una rutina sin días específicos debe considerarse diaria.")

	var ignorar_invalidas: Array = [
		{"clave": "inactiva", "hora_inicio": "11:00", "hora_fin": "12:00", "activo": false},
		{"clave": "mal_formada", "hora_inicio": "xx", "hora_fin": "12:00"}
	]
	minutos = Rules.obtener_minutos_hasta_siguiente_rutina(ignorar_invalidas, 0, 10 * 60)
	if minutos != 0:
		errores.append("Las rutinas inactivas o inválidas no deben producir un próximo inicio.")

	if Rules.obtener_minutos_hasta_siguiente_rutina([], 0, 600) != 0:
		errores.append("Una lista de rutinas vacía debe devolver cero.")

	var rutina_semanal_unica: Array = [
		{
			"clave": "turno_semanal",
			"hora_inicio": "08:00",
			"hora_fin": "12:00",
			"dias_semana": [4]
		}
	]
	minutos = Rules.obtener_minutos_hasta_siguiente_rutina(
		rutina_semanal_unica, 4, 13 * 60
	)
	if minutos != 5 * 1440 - 13 * 60 + 8 * 60:
		errores.append(
			"Un único compromiso semanal debe volver a encontrarse la semana siguiente."
		)




## Recorre el ciclo semanal completo mediante muestras de 15 minutos. Comprueba
## turnos diurnos, una guardia que cruza medianoche, el quinto día libre y
## que cada próximo inicio calculado realmente activa una rutina.
func _comprobar_ciclo_semanal_continuo(errores: Array[String]) -> void:
	var agenda: Array = [
		{"clave": "turno_dia_0", "hora_inicio": "08:00", "hora_fin": "12:00", "dias_semana": [0]},
		{"clave": "turno_dia_1", "hora_inicio": "09:00", "hora_fin": "12:00", "dias_semana": [1]},
		{"clave": "guardia_nocturna", "hora_inicio": "22:00", "hora_fin": "06:00", "dias_semana": [2]},
		{"clave": "cita_dia_3", "hora_inicio": "13:00", "hora_fin": "15:00", "dias_semana": [3]}
	]
	for dia in range(5):
		for minuto in range(0, 1440, 15):
			var esperado := ""
			if dia == 0 and minuto >= 480 and minuto < 720:
				esperado = "turno_dia_0"
			elif dia == 1 and minuto >= 540 and minuto < 720:
				esperado = "turno_dia_1"
			elif dia == 2 and minuto >= 1320:
				esperado = "guardia_nocturna"
			elif dia == 3 and minuto < 360:
				esperado = "guardia_nocturna"
			elif dia == 3 and minuto >= 780 and minuto < 900:
				esperado = "cita_dia_3"

			var seleccion: Dictionary = Rules.seleccionar_rutina(agenda, dia, minuto)
			var rutina: Dictionary = seleccion.get("rutina", {})
			var clave_obtenida := str(rutina.get("clave", ""))
			if clave_obtenida != esperado:
				errores.append(
					"Agenda semanal incorrecta en día %d, minuto %d: esperado '%s', obtenido '%s'."
					% [dia, minuto, esperado, clave_obtenida]
				)
				return

			var hasta_siguiente := Rules.obtener_minutos_hasta_siguiente_rutina(
				agenda, dia, minuto
			)
			if hasta_siguiente <= 0:
				errores.append(
					"El calendario perdió el próximo compromiso en día %d, minuto %d."
					% [dia, minuto]
				)
				return
			var minuto_absoluto_siguiente := dia * 1440 + minuto + hasta_siguiente
			var dia_siguiente := posmod(int(minuto_absoluto_siguiente / 1440), 5)
			var hora_siguiente := posmod(minuto_absoluto_siguiente, 1440)
			var seleccion_siguiente: Dictionary = Rules.seleccionar_rutina(
				agenda, dia_siguiente, hora_siguiente
			)
			if str((seleccion_siguiente.get("rutina", {}) as Dictionary).get("clave", "")).is_empty():
				errores.append(
					"El próximo inicio calculado no activa ninguna rutina: día %d, minuto %d."
					% [dia_siguiente, hora_siguiente]
				)
				return

	# El quinto día no hereda turnos del cuarto ni pierde el siguiente ciclo.
	var descanso := Rules.seleccionar_rutina(agenda, 4, 10 * 60)
	if not (descanso.get("rutina", {}) as Dictionary).is_empty():
		errores.append("El quinto día debe permanecer libre de los turnos laborales semanales.")
	var siguiente_semana := Rules.obtener_minutos_hasta_siguiente_rutina(
		agenda, 4, 23 * 60
	)
	if siguiente_semana != 9 * 60:
		errores.append("El calendario no regresó al primer turno al completar el quinto día.")
	var primer_turno_nueva_semana := Rules.seleccionar_rutina(agenda, 0, 8 * 60)
	var rutina_inicio_semana: Dictionary = primer_turno_nueva_semana.get("rutina", {})
	if str(rutina_inicio_semana.get("clave", "")) != "turno_dia_0":
		errores.append("El primer turno no se reactivó al comenzar una nueva semana.")

	# La misma franja libre debe conservar su clave al cruzar el límite semanal.
	var tramo_antes_del_cambio := Rules.obtener_tramo_intervalo_libre(4, 23 * 60, 9 * 60)
	var tramo_despues_del_cambio := Rules.obtener_tramo_intervalo_libre(0, 7 * 60, 60)
	if tramo_antes_del_cambio != tramo_despues_del_cambio:
		errores.append(
			"Un intervalo libre que cruza el límite semanal cambió de identidad "
			+ "antes del compromiso."
		)


func _comprobar_satisfaccion_y_eventos(errores: Array[String]) -> void:
	var descanso := Rules.obtener_satisfaccion_actividad("descansar en casa")
	if not is_equal_approx(float(descanso.get("descanso", 0.0)), 2.0):
		errores.append("Descansar debe satisfacer descanso con valor 2.0.")

	var social := Rules.obtener_satisfaccion_actividad("conversar con amigos")
	if not is_equal_approx(float(social.get("socializacion", 0.0)), 1.8):
		errores.append("Conversar debe satisfacer socialización con valor 1.8.")
	if not is_equal_approx(float(social.get("diversion", 0.0)), 0.6):
		errores.append("Conversar debe satisfacer diversión con valor 0.6.")

	var lectura := Rules.obtener_satisfaccion_actividad("leer informes")
	if not is_equal_approx(float(lectura.get("curiosidad", 0.0)), 1.8):
		errores.append("Leer informes debe satisfacer curiosidad con valor 1.8.")

	var paseo := Rules.obtener_satisfaccion_actividad("visitar la plaza")
	if not is_equal_approx(float(paseo.get("autonomia", 0.0)), 1.3):
		errores.append("Visitar debe satisfacer autonomía con valor 1.3.")
	if not is_equal_approx(float(paseo.get("diversion", 0.0)), 1.0):
		errores.append("Visitar debe satisfacer diversión con valor 1.0.")

	var vigilancia := Rules.obtener_satisfaccion_actividad("vigilar la entrada")
	if not is_equal_approx(float(vigilancia.get("seguridad", 0.0)), 0.8):
		errores.append("Vigilar debe satisfacer seguridad con valor 0.8.")

	var saludo := Rules.obtener_satisfaccion_actividad("saludar_comerciantes")
	if not is_equal_approx(float(saludo.get("socializacion", 0.0)), 1.8):
		errores.append("Saludar comerciantes debe satisfacer socialización.")
	var herramientas := Rules.obtener_satisfaccion_actividad("revisar_herramientas")
	if not is_equal_approx(float(herramientas.get("curiosidad", 0.0)), 1.8):
		errores.append("Revisar herramientas debe satisfacer curiosidad.")
	if herramientas.has("seguridad"):
		errores.append("Revisar herramientas no debe confundirse con vigilar o proteger.")
	var sin_coincidencias := Rules.obtener_satisfaccion_actividad("mirar las nubes")
	if not sin_coincidencias.is_empty():
		errores.append("Una actividad sin palabras clave no debe inventar satisfacciones.")

	# Las decisiones autónomas aportan su mapa explícito de necesidades.
	var necesidades_ocio := Rules.obtener_satisfaccion_necesidades({
		"curiosidad": 0.8,
		"autonomia": 0.3,
		"necesidad_desconocida": 1.0
	})
	if not is_equal_approx(float(necesidades_ocio.get("curiosidad", 0.0)), 1.44):
		errores.append("El ocio de investigación debe aliviar curiosidad según el peso elegido.")
	if not is_equal_approx(float(necesidades_ocio.get("autonomia", 0.0)), 0.39):
		errores.append("El ocio de investigación debe aliviar autonomía según el peso elegido.")
	if necesidades_ocio.has("necesidad_desconocida") or necesidades_ocio.has("seguridad"):
		errores.append("El mapa de necesidades autónomo no debe inventar necesidades ajenas al catálogo.")

	if not Rules.puede_participar_en_evento({}):
		errores.append("Una rutina vacía debe permitir participar en eventos.")
	if not Rules.puede_participar_en_evento({"clave": " DIA_LIBRE_MANANA "}):
		errores.append("Una rutina de día libre debe permitir participar en eventos.")
	if Rules.puede_participar_en_evento({"clave": "trabajo_herreria"}):
		errores.append("Una rutina de trabajo no debe permitir participar en eventos.")
	if Rules.puede_participar_en_evento({"clave": "guardia"}):
		errores.append("Una rutina de guardia no debe permitir participar en eventos.")


func _comprobar_resultado_ponderado(errores: Array[String]) -> void:
	var mejora_mixta := Rules.calcular_resultado_experiencia_actividad(
		{"curiosidad": 80.0, "autonomia": 60.0},
		{"curiosidad": 70.0, "autonomia": 35.0},
		{"curiosidad": 0.8, "autonomia": 0.2}
	)
	var esperado := ((10.0 / 25.0) * 0.8 + (25.0 / 25.0) * 0.2) / 1.0
	if not is_equal_approx(mejora_mixta, esperado):
		errores.append("El aprendizaje debe ponderar todas las necesidades atendidas por la actividad.")

	var sin_datos := Rules.calcular_resultado_experiencia_actividad(
		{"curiosidad": 50.0}, {}, {"curiosidad": 1.0}
	)
	if not is_zero_approx(sin_datos):
		errores.append("Sin medición final no debe inventarse un resultado de actividad.")
	var sin_pesos := Rules.calcular_resultado_experiencia_actividad(
		{"curiosidad": 50.0}, {"curiosidad": 20.0}, {"necesidad_desconocida": 1.0}
	)
	if not is_zero_approx(sin_pesos):
		errores.append("Una ponderación desconocida no debe influir en el aprendizaje.")


func _comprobar_aprendizaje_actividad(errores: Array[String]) -> void:
	if not Rules.debe_reutilizar_decision_ocio(true, true, false):
		errores.append("Una decisión válida del mismo tramo debe conservarse.")
	if Rules.debe_reutilizar_decision_ocio(true, true, true):
		errores.append("Una reconsideración explícita debe permitir una nueva elección.")
	if Rules.debe_reutilizar_decision_ocio(false, true, false):
		errores.append("Una decisión de otro tramo no debe reutilizarse.")
	if Rules.debe_reutilizar_decision_ocio(true, false, false):
		errores.append("Una decisión vacía o inválida no debe reutilizarse.")

	if not Rules.bloquea_reconsideracion_ocio(true, false, false, false, false, false):
		errores.append("Un NPC marcado en tránsito no debe cambiar de destino.")
	if not Rules.bloquea_reconsideracion_ocio(false, true, false, false, false, false):
		errores.append("Una ruta activa debe proteger el destino aunque el indicador de tránsito esté desincronizado.")
	if not Rules.bloquea_reconsideracion_ocio(false, false, false, true, false, false):
		errores.append("Un NPC que está usando un puesto no debe reconsiderar su actividad.")
	if not Rules.bloquea_reconsideracion_ocio(false, false, false, false, false, true):
		errores.append("Una interacción social activa debe conservar su destino.")
	if Rules.bloquea_reconsideracion_ocio(false, false, false, false, false, false):
		errores.append("Un NPC libre y sin ruta activa debe poder reconsiderar una necesidad urgente.")

	if not Rules.puede_aprender_experiencia_actividad("plaza", "plaza", 20.0):
		errores.append("Una estancia real de 20 segundos debe permitir aprendizaje.")
	if Rules.puede_aprender_experiencia_actividad("forja", "plaza", 60.0):
		errores.append("Una ruta que termina en otro lugar no debe enseñar sobre la actividad.")
	if Rules.puede_aprender_experiencia_actividad("forja", "forja", 19.9):
		errores.append("Una estancia demasiado breve no debe contar como experiencia.")
	if Rules.puede_aprender_experiencia_actividad("", "plaza", 60.0):
		errores.append("Una actividad sin destino esperado no debe atribuir aprendizaje.")


func _comprobar_reconsideracion_ocio(errores: Array[String]) -> void:
	if not Rules.necesita_reconsiderar_ocio(
		{"descanso": 91.0, "curiosidad": 30.0},
		{"curiosidad": 0.9}
	):
		errores.append("Un ocio que no cubre descanso debe reconsiderarse si esa necesidad es urgente.")
	if Rules.necesita_reconsiderar_ocio(
		{"descanso": 84.9},
		{"descanso": 0.0}
	):
		errores.append("Una necesidad por debajo del umbral no debe provocar cambios.")
	if Rules.necesita_reconsiderar_ocio(
		{"curiosidad": 95.0},
		{"curiosidad": 0.8}
	):
		errores.append("Una actividad que ya cubre la necesidad urgente debe conservarse.")
	if Rules.necesita_reconsiderar_ocio(
		{"necesidad_desconocida": 100.0},
		{}
	):
		errores.append("Una necesidad desconocida no debe forzar una reconsideración.")

	if Rules.destino_ocio_es_alternativa("plaza", "plaza", "dia:1|100", "dia:1|100"):
		errores.append("El lugar cuya ruta agotó sus reintentos debe excluirse en la misma decisión.")
	if not Rules.destino_ocio_es_alternativa("biblioteca", "plaza", "dia:1|100", "dia:1|100"):
		errores.append("Un destino alternativo viable debe seguir disponible.")
	if not Rules.destino_ocio_es_alternativa("plaza", "plaza", "dia:1|101", "dia:1|100"):
		errores.append("Un lugar fallido debe volver a considerarse en un intervalo nuevo.")
	if not Rules.destino_ocio_es_alternativa("plaza", "", "dia:1|100", "dia:1|100"):
		errores.append("Sin un destino fallido registrado, ninguna opción debe excluirse.")


func _comprobar_respaldo_castillo(errores: Array[String]) -> void:
	var antes := Rules.seleccionar_rutina_respaldo_castillo(479)
	var inicio := Rules.seleccionar_rutina_respaldo_castillo(480)
	var fin := Rules.seleccionar_rutina_respaldo_castillo(1199)
	var despues := Rules.seleccionar_rutina_respaldo_castillo(1200)

	if str(antes.get("clave", "")) != "regreso_nocturno_castillo":
		errores.append("Antes de las 08:00 debe mantenerse el regreso nocturno al castillo.")
	if str(inicio.get("clave", "")) != "salida_diurna_castillo":
		errores.append("A las 08:00 debe comenzar la salida diurna del castillo.")
	if str(fin.get("ubicacion_clave", "")) != "plaza":
		errores.append("La salida diurna debe mantenerse hasta las 19:59.")
	if str(despues.get("ubicacion_clave", "")) != "castillo":
		errores.append("A las 20:00 debe volver el destino del castillo.")



func _comprobar_normalizacion_opciones_ocio(errores: Array[String]) -> void:
	var origen: Array = [
		{"id": "  CONVERSAR_CON_VECINOS ", "necesidades": {"socializacion": 0.9}},
		{"id": " ", "ubicacion_clave": "plaza"},
		"opcion_invalida",
		{"id": "  VISITAR_PLAZA  "}
	]
	var normalizadas := Rules.normalizar_opciones_ocio(origen)
	if normalizadas.size() != 2:
		errores.append("La normalización debe descartar opciones mal formadas o sin identificador.")
		return
	if str(normalizadas[0].get("id", "")) != "conversar_con_vecinos":
		errores.append("La normalización debe limpiar y convertir el identificador a minúsculas.")
	if str(normalizadas[0].get("ubicacion_clave", "")) != "plaza":
		errores.append("Una opción sin destino debe conservar plaza como destino predeterminado.")
	if str(normalizadas[1].get("ubicacion_clave", "")) != "plaza":
		errores.append("La normalización debe aplicar plaza cuando no se declara una ubicación.")
	if str((origen[0] as Dictionary).get("id", "")) != "  CONVERSAR_CON_VECINOS ":
		errores.append("La normalización no debe modificar el catálogo de origen.")
	var destino_desconocido := Rules.normalizar_opciones_ocio([
		{"id": "visitar_un_lugar", "ubicacion_clave": "lugar_que_no_existe"}
	])
	if destino_desconocido.size() != 1:
		errores.append("La normalización pura no debe decidir si una ubicación existe en el mapa.")
	if not ScheduleSystem.filtrar_opciones_ocio_validas([
		{"id": "visitar_un_lugar", "ubicacion_clave": "lugar_que_no_existe"}
	]).is_empty():
		errores.append("La capa de mundo debe descartar destinos que no existen.")


func _comprobar_catalogo_ocio(errores: Array[String]) -> void:
	var nombres: Array[String] = [
		"elian", "bruna", "darven", "saira", "narel",
		"mara", "ivo", "nima", "abel", "liam"
	]
	for nombre in nombres:
		var catalogo: Dictionary = Rules.obtener_opciones_ocio_npc(nombre)
		var opciones: Variant = catalogo.get("opciones", null)
		if not opciones is Array:
			errores.append("El catálogo de %s debe devolver una lista de opciones." % nombre)
			continue
		if (opciones as Array).size() != 3:
			errores.append("El catálogo de %s debe conservar sus tres opciones." % nombre)
		for opcion_variant in opciones as Array:
			if not opcion_variant is Dictionary:
				errores.append("Las opciones de %s deben ser diccionarios." % nombre)
				continue
			var opcion: Dictionary = opcion_variant
			if str(opcion.get("id", "")).strip_edges().is_empty():
				errores.append("Toda opción de %s debe tener identificador." % nombre)
			if not opcion.get("necesidades", {}) is Dictionary:
				errores.append("Las necesidades de %s deben ser un diccionario." % nombre)

	var desconocido: Dictionary = Rules.obtener_opciones_ocio_npc("npc_inexistente")
	if not (desconocido.get("opciones", []) as Array).is_empty():
		errores.append("Un NPC sin catálogo no debe recibir actividades ajenas.")

	var mayusculas: Dictionary = Rules.obtener_opciones_ocio_npc("ELIAN")
	if not (mayusculas.get("opciones", []) as Array).is_empty():
		errores.append("La normalización del nombre debe seguir en la capa llamadora.")


func _comprobar_desplazamiento_ocio(errores: Array[String]) -> void:
	var primero: Vector2 = Rules.obtener_desplazamiento_ocio("Mara", "1:2:3", 1)
	var repetido: Vector2 = Rules.obtener_desplazamiento_ocio("Mara", "1:2:3", 1)
	if primero != repetido:
		errores.append("El desplazamiento de ocio debe ser estable para las mismas entradas.")

	var permitidos: Array[Vector2] = [
		Vector2(-20.0, -12.0),
		Vector2(16.0, -16.0),
		Vector2(20.0, 12.0),
		Vector2(-16.0, 16.0),
		Vector2(0.0, -20.0)
	]
	if not permitidos.has(primero):
		errores.append("El desplazamiento de ocio debe usar uno de los puntos locales permitidos.")
	if Rules.DESPLAZAMIENTOS_OCIO != permitidos:
		errores.append("Cambió el catálogo de desplazamientos de ocio.")


func _comprobar_desplazamiento_evento(errores: Array[String]) -> void:
	var primero: Vector2 = Rules.obtener_desplazamiento_evento(" Mara ", "mercado_vecinal", "3|12|primavera")
	var repetido: Vector2 = Rules.obtener_desplazamiento_evento(" Mara ", "mercado_vecinal", "3|12|primavera")
	var permitidos: Array[Vector2] = [
		Vector2(-112.0, -72.0), Vector2(-72.0, -104.0),
		Vector2(-24.0, -112.0), Vector2(32.0, -108.0),
		Vector2(88.0, -80.0), Vector2(112.0, -24.0),
		Vector2(96.0, 48.0), Vector2(48.0, 96.0),
		Vector2(-16.0, 112.0), Vector2(-80.0, 88.0),
		Vector2(-120.0, 32.0), Vector2(-48.0, -40.0),
		Vector2(16.0, -48.0), Vector2(64.0, 16.0),
		Vector2(8.0, 56.0), Vector2(-64.0, 8.0)
	]
	if primero != repetido:
		errores.append("El desplazamiento de evento debe ser estable para las mismas entradas.")

	var otro_npc: Vector2 = Rules.obtener_desplazamiento_evento("Ivo", "mercado_vecinal", "3|12|primavera")
	var otra_fecha: Vector2 = Rules.obtener_desplazamiento_evento("Mara", "mercado_vecinal", "3|13|primavera")
	if not permitidos.has(otro_npc) or not permitidos.has(otra_fecha):
		errores.append("Cada combinación de NPC y fecha debe producir un punto permitido.")
	if not permitidos.has(primero):
		errores.append("El desplazamiento de evento debe usar uno de los 16 puntos permitidos.")
	if Rules.POSICIONES_EVENTO != permitidos:
		errores.append("Cambió el catálogo de posiciones de eventos comunitarios.")

func _comprobar_turnos_comercio(errores: Array[String]) -> void:
	var libre := {"clave": "dia_libre", "actividad_clave": "pasear"}
	if not Rules.debe_asignar_turno_comercio("bruna", libre, 0, 9 * 60):
		errores.append("El primer vendedor asignado debe cubrir la franja inicial del lunes.")
	if Rules.debe_asignar_turno_comercio("saira", libre, 0, 9 * 60):
		errores.append("Saira coordina el mercado y no debe entrar en los turnos rotativos.")
	if Rules.debe_asignar_turno_comercio("bruna", {"clave": "trabajo", "actividad_clave": "hornear"}, 0, 9 * 60):
		errores.append("Un turno laboral existente no debe ser sustituido.")
	if Rules.debe_asignar_turno_comercio("bruna", {"clave": "evento_mercado", "actividad_clave": "participar"}, 0, 9 * 60):
		errores.append("Un evento comunitario debe conservar prioridad.")
	if Rules.debe_asignar_turno_comercio("bruna", libre, 0, 8 * 60 + 59):
		errores.append("El mercado no debe asignar turnos antes de las 09:00.")
	if Rules.debe_asignar_turno_comercio("bruna", libre, 0, 18 * 60):
		errores.append("El mercado no debe asignar turnos desde las 18:00.")
	if Rules.debe_asignar_turno_comercio("npc_desconocido", libre, 0, 10 * 60):
		errores.append("Un NPC fuera del catálogo no debe recibir un turno comercial.")

func _comprobar_evaluacion_invitacion(errores: Array[String]) -> void:
	var aceptada := {
		"anio": 3,
		"dia": 12,
		"estado": "aceptada",
		"hora_inicio": 17.0,
		"hora_fin": 19.0,
		"ubicacion_clave": " Plaza "
	}
	var activa := Rules.evaluar_invitacion_npc(aceptada, 3, 12, 17 * 60)
	if not bool(activa.get("activa", false)):
		errores.append("Una invitación aceptada debe activarse al inicio de su franja.")
	if str(activa.get("ubicacion_clave", "")) != "plaza":
		errores.append("La evaluación debe normalizar la ubicación sin modificar la invitación.")

	var antes := Rules.evaluar_invitacion_npc(aceptada, 3, 12, 16 * 60 + 59)
	var fin := Rules.evaluar_invitacion_npc(aceptada, 3, 12, 19 * 60)
	if not antes.is_empty() or not fin.is_empty():
		errores.append("La invitación debe respetar los límites de su franja horaria.")

	var futura := Rules.evaluar_invitacion_npc(aceptada, 3, 11, 17 * 60)
	if not futura.is_empty():
		errores.append("Una invitación de otro día no debe activarse.")

	var pendiente := aceptada.duplicate(true)
	pendiente["estado"] = "pendiente"
	if not Rules.evaluar_invitacion_npc(pendiente, 3, 12, 18 * 60).is_empty():
		errores.append("Una invitación no aceptada no debe activarse.")

	var caducada := Rules.evaluar_invitacion_npc(aceptada, 3, 13, 17 * 60)
	if not bool(caducada.get("caducada", false)):
		errores.append("Una invitación de un día anterior debe marcarse como caducada.")

	if str(aceptada.get("ubicacion_clave", "")) != " Plaza ":
		errores.append("La evaluación pura no debe modificar el diccionario original.")


func _comprobar_requisitos_encuentro_trio(errores: Array[String]) -> void:
	var progreso := {
		"mara_ivo_apoyo": {"etapa": 1},
		"nima_ivo_investigacion": {"etapa": 1}
	}
	var relacion_valida := {
		"interacciones": 1,
		"amistad": 0.2,
		"confianza": 0.2,
		"afecto": 0.1,
		"colaboracion": 0.0,
		"tension": 0.0
	}
	var relaciones: Array[Dictionary] = [
		relacion_valida.duplicate(true),
		relacion_valida.duplicate(true),
		relacion_valida.duplicate(true)
	]
	if not Rules.cumple_requisitos_encuentro_trio(progreso, relaciones):
		errores.append("El encuentro debe habilitarse cuando progreso y los tres vínculos cumplen sus requisitos.")

	var historia_incompleta := progreso.duplicate(true)
	(historia_incompleta["nima_ivo_investigacion"] as Dictionary)["etapa"] = 0
	if Rules.cumple_requisitos_encuentro_trio(historia_incompleta, relaciones):
		errores.append("El encuentro no debe habilitarse antes de completar ambas líneas narrativas.")

	var sin_interacciones := relaciones.duplicate(true)
	(sin_interacciones[1] as Dictionary)["interacciones"] = 0
	if Rules.cumple_requisitos_encuentro_trio(progreso, sin_interacciones):
		errores.append("Cada pareja debe tener al menos una interacción registrada.")

	var vinculo_insuficiente := relaciones.duplicate(true)
	(vinculo_insuficiente[2] as Dictionary)["amistad"] = 0.1
	(vinculo_insuficiente[2] as Dictionary)["confianza"] = 0.1
	(vinculo_insuficiente[2] as Dictionary)["afecto"] = 0.1
	if Rules.cumple_requisitos_encuentro_trio(progreso, vinculo_insuficiente):
		errores.append("Un vínculo inferior al umbral conjunto no debe habilitar el encuentro.")

	var tension_alta := relaciones.duplicate(true)
	(tension_alta[0] as Dictionary)["tension"] = 4.0
	if Rules.cumple_requisitos_encuentro_trio(progreso, tension_alta):
		errores.append("Una tensión de 4.0 o superior debe impedir el encuentro.")

	if Rules.cumple_requisitos_encuentro_trio(progreso, relaciones.slice(0, 2)):
		errores.append("El encuentro requiere exactamente las tres relaciones entre participantes.")

	if int((progreso["mara_ivo_apoyo"] as Dictionary).get("etapa", 0)) != 1:
		errores.append("La evaluación del encuentro no debe modificar el progreso narrativo.")


func _comprobar_patrones_paseo_exterior(errores: Array[String]) -> void:
	var esperados: Dictionary = {
		"elian": [Vector2(-24.0, -8.0), Vector2(-12.0, 22.0), Vector2(18.0, 12.0), Vector2(8.0, -24.0)],
		"bruna": [Vector2(-14.0, 8.0), Vector2(12.0, -10.0), Vector2(18.0, 18.0)],
		"darven": [Vector2(-30.0, -18.0), Vector2(28.0, -16.0), Vector2(30.0, 20.0), Vector2(-26.0, 24.0)],
		"saira": [Vector2(26.0, -22.0), Vector2(34.0, 8.0), Vector2(-18.0, 26.0), Vector2(-30.0, -8.0)],
		"narel": [Vector2(-22.0, -26.0), Vector2(8.0, -34.0), Vector2(24.0, 6.0)],
		"mara": [Vector2(-34.0, -12.0), Vector2(-26.0, 22.0), Vector2(12.0, 32.0)],
		"ivo": [Vector2(-12.0, 8.0), Vector2(12.0, -8.0), Vector2(18.0, 12.0)],
		"nima": [Vector2(0.0, -30.0), Vector2(24.0, -18.0), Vector2(-18.0, -20.0), Vector2(12.0, 24.0)]
	}
	for nombre in esperados:
		if ScheduleSystem.DESPLAZAMIENTOS_PASEO_EXTERIOR.get(nombre, []) != esperados[nombre]:
			errores.append("Cambió el recorrido exterior estable de %s." % nombre)


	var respaldo_esperado: Array[Vector2] = [
		Vector2(-28.0, -12.0), Vector2(24.0, -18.0),
		Vector2(32.0, 10.0), Vector2(-18.0, 28.0),
		Vector2(4.0, -34.0), Vector2(18.0, 32.0),
		Vector2(-34.0, 12.0)
	]
	if ScheduleSystem.DESPLAZAMIENTOS_PASEO_EXTERIOR_DEFAULT != respaldo_esperado:
		errores.append("Cambió el recorrido exterior de respaldo para NPC adicionales.")


func _comprobar_ubicaciones_hogar(errores: Array[String]) -> void:
	var posiciones_esperadas := {
		"elian": Vector2(-72.0, 24.0),
		"bruna": Vector2(64.0, 32.0),
		"darven": Vector2(-24.0, -64.0),
		"saira": Vector2(76.0, -52.0),
		"narel": Vector2(-88.0, -48.0),
		"abel": Vector2(12.0, 76.0),
		"liam": Vector2(104.0, 20.0),
		"mara": Vector2(-132.0, -28.0),
		"ivo": Vector2(18.0, 132.0),
		"nima": Vector2(132.0, -18.0)
	}
	for nombre in posiciones_esperadas:
		if ScheduleSystem.POSICIONES_PLAZA.get(nombre) != posiciones_esperadas[nombre]:
			errores.append("Cambió la posición estable de %s en la plaza." % nombre)
	var casos := {
		"Elian": "casa_elian",
		"Bruna": "casa_bruna",
		"Darven": "casa_darven",
		"Saira": "casa_saira",
		"Narel": "casa_narel",
		"Abel": "castillo",
		"Liam": "castillo",
		"Mara": "vivienda_oeste_01",
		"Ivo": "vivienda_oeste_02",
		"Nima": "vivienda_oeste_03"
	}
	for nombre in casos:
		var obtenido := ScheduleSystem.obtener_clave_hogar("  %s  " % nombre)
		if obtenido != casos[nombre]:
			errores.append("El hogar de %s cambió: esperado %s, obtenido %s." % [nombre, casos[nombre], obtenido])
	if ScheduleSystem.obtener_clave_hogar("NPC desconocido") != "plaza":
		errores.append("Un NPC desconocido debe conservar el hogar de respaldo por defecto.")
	if ScheduleSystem.obtener_clave_hogar("NPC desconocido", "casa_bruna") != "casa_bruna":
		errores.append("Un NPC desconocido debe respetar una ubicación de respaldo válida.")
	if ScheduleSystem.obtener_clave_hogar("NPC desconocido", "ubicacion_invalida") != "plaza":
		errores.append("Una ubicación de respaldo inválida debe volver a la plaza.")


func _comprobar_tramo_intervalo_libre(errores: Array[String]) -> void:
	# El reloj avanza, pero el mismo hueco conserva la clave mientras el
	# próximo compromiso del calendario no cambie.
	var primera := Rules.obtener_tramo_intervalo_libre(0, 9 * 60, 180)
	var despues := Rules.obtener_tramo_intervalo_libre(0, 10 * 60, 120)
	if primera != despues:
		errores.append("La decisión autónoma debe conservarse durante el mismo intervalo libre.")
	var otro_compromiso := Rules.obtener_tramo_intervalo_libre(0, 10 * 60, 240)
	if primera == otro_compromiso:
		errores.append("Dos intervalos libres separados por compromisos distintos deben tener claves distintas.")
	var clave_antes_medianoche := Rules.obtener_clave_intervalo_libre(40, 23 * 60, 8 * 60, Rules.obtener_tramo_intervalo_libre(4, 23 * 60, 8 * 60))
	var clave_despues_medianoche := Rules.obtener_clave_intervalo_libre(41, 0, 7 * 60, Rules.obtener_tramo_intervalo_libre(0, 0, 7 * 60))
	if clave_antes_medianoche != clave_despues_medianoche:
		errores.append("La clave de ocio debe mantenerse al cruzar medianoche dentro del mismo intervalo.")
	var clave_semana_siguiente := Rules.obtener_clave_intervalo_libre(45, 23 * 60, 8 * 60, Rules.obtener_tramo_intervalo_libre(4, 23 * 60, 8 * 60))
	if clave_antes_medianoche == clave_semana_siguiente:
		errores.append("Dos semanas distintas no deben compartir la clave de una decisión autónoma.")
	if not Rules.obtener_clave_intervalo_libre(40, 600, 0, 100).is_empty():
		errores.append("Sin próximo compromiso no debe crearse una clave persistente de intervalo.")
	var cruce_dia := Rules.obtener_tramo_intervalo_libre(4, 23 * 60, 8 * 60)
	if cruce_dia != 100 + 7 * 60:
		errores.append("Un intervalo libre que cruza el cambio de día debe conservar la clave del compromiso del día siguiente.")
	if Rules.obtener_tramo_intervalo_libre(0, 10 * 60, 0) != -1:
		errores.append("Sin próximo compromiso no debe inventarse una clave de intervalo.")


func _comprobar_orden_puestos_por_distancia(errores: Array[String]) -> void:
	var puestos: Array[Vector2] = [
		Vector2(200.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(-20.0, 0.0),
		Vector2(80.0, 0.0)
	]
	var orden := Rules.ordenar_indices_puestos_por_distancia(puestos, Vector2.ZERO, 0)
	if orden.size() != puestos.size() or orden[0] != 1:
		errores.append("El puesto más cercano debe probarse antes que los más lejanos.")
	if orden.size() >= 3 and (orden[1] != 2 or orden[2] != 3):
		errores.append("Las distancias crecientes deben ordenar los puestos de forma natural.")
	var empate := Rules.ordenar_indices_puestos_por_distancia(puestos, Vector2.ZERO, 2)
	if empate.size() >= 2 and empate[0] != 2:
		errores.append("El desempate debe conservar el orden preferido del NPC.")
	if not Rules.ordenar_indices_puestos_por_distancia([], Vector2.ZERO, 0).is_empty():
		errores.append("Sin puestos disponibles, el orden debe quedar vacío.")


func _comprobar_actividad_cabe_en_intervalo(errores: Array[String]) -> void:
	if not Rules.actividad_cabe_en_intervalo(18, 30):
		errores.append("Una actividad corta debe caber con margen suficiente.")
	if Rules.actividad_cabe_en_intervalo(42, 50):
		errores.append("Una actividad larga no debe empezar si invade el margen de transición.")
	if not Rules.actividad_cabe_en_intervalo(30, 42):
		errores.append("Una actividad debe poder terminar exactamente antes del margen reservado.")
	if Rules.actividad_cabe_en_intervalo(0, 60):
		errores.append("Una actividad sin duración válida no debe ser seleccionable.")
	if Rules.actividad_cabe_en_intervalo(15, 0):
		errores.append("No debe iniciarse ocio sin tiempo disponible.")
	if not Rules.actividad_cabe_en_intervalo(15, 15, 0):
		errores.append("El margen configurable debe poder desactivarse explícitamente.")


func _comprobar_fin_actividad_ocio(errores: Array[String]) -> void:
	if Rules.actividad_ocio_terminada(41, 42):
		errores.append("Una actividad no debe terminar antes de completar su bloque.")
	if not Rules.actividad_ocio_terminada(42, 42):
		errores.append("Una actividad debe poder avanzar al completar exactamente su duración.")
	if not Rules.actividad_ocio_terminada(55, 42):
		errores.append("Una actividad que superó su duración debe quedar lista para la transición.")
	if Rules.actividad_ocio_terminada(90, 0):
		errores.append("Una duración inválida no debe provocar una transición espontánea.")


func _comprobar_estimacion_tiempo_viaje(errores: Array[String]) -> void:
	var viaje_corto := Rules.estimar_minutos_viaje(100.0, 20.0, 12.0)
	if viaje_corto != 13:
		errores.append("El tiempo de viaje debe convertir distancia y velocidad a minutos del reloj mundial.")
	var viaje_con_multiplicador := Rules.estimar_minutos_viaje(100.0, 20.0, 12.0, 2)
	if viaje_con_multiplicador != 25:
		errores.append("El multiplicador del reloj debe aumentar el tiempo de mundo consumido por el trayecto.")
	if Rules.estimar_minutos_viaje(100.0, 0.0, 12.0) != -1:
		errores.append("Un NPC sin velocidad no debe recibir una estimación de viaje válida.")
	if Rules.estimar_minutos_viaje(0.0, 20.0, 12.0) != 0:
		errores.append("Un destino ya alcanzado no debe consumir tiempo de viaje.")


func _comprobar_vigencia_reserva_puesto(errores: Array[String]) -> void:
	var casos: Array[Dictionary] = [
		{"distancia": 0.0, "umbral": 20.0, "en_uso": true, "ruta": false, "esperado": true},
		{"distancia": 19.0, "umbral": 20.0, "en_uso": true, "ruta": false, "esperado": true},
		{"distancia": 25.0, "umbral": 20.0, "en_uso": true, "ruta": true, "esperado": false},
		{"distancia": 25.0, "umbral": 20.0, "en_uso": false, "ruta": true, "esperado": true},
		{"distancia": 25.0, "umbral": 20.0, "en_uso": false, "ruta": false, "esperado": false},
		{"distancia": 0.0, "umbral": -1.0, "en_uso": false, "ruta": false, "esperado": true}
	]
	for caso in casos:
		var obtenido := ScheduleSystem.reserva_puesto_sigue_ocupada(
			float(caso["distancia"]), float(caso["umbral"]),
			bool(caso["en_uso"]), bool(caso["ruta"])
		)
		if obtenido != bool(caso["esperado"]):
			errores.append("La reserva del puesto no coincide con el estado real del NPC: %s." % str(caso))


func _comprobar_normalizacion_reubicacion_interior(errores: Array[String]) -> void:
	var npc := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.position = Vector2(9.0, 12.0)
	sprite.scale = Vector2.ONE
	sprite.rotation = 0.25
	npc.add_child(sprite)
	npc.set_meta("rutina_paseo_interior_activo", true)
	npc.set_meta("rutina_puesto_interior_reservado", Vector2(900.0, 800.0))
	npc.set_meta("rutina_puesto_interior_en_uso", true)
	npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", 123)
	npc.set_meta("rutina_destino_global", Vector2(500.0, 500.0))
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_ruta_reintentos_agotados", true)
	npc.set_meta("postura_npc", "sentado")
	npc.set_meta("animacion_actividad_interior_activa", true)
	npc.set_meta("animacion_actividad_interior_posicion", Vector2(2.0, 3.0))
	npc.set_meta("animacion_actividad_interior_escala", Vector2(1.2, 1.2))
	npc.set_meta("animacion_actividad_interior_rotacion", 0.0)
	sprite.position = Vector2(30.0, 40.0)
	sprite.scale = Vector2(1.2, 1.2)
	ScheduleSystem.normalizar_npc_tras_reubicacion_interior(npc)
	for clave in [
		"rutina_paseo_interior_activo", "rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso", "rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_destino_global", "rutina_en_transito", "rutina_ruta_reintentos_agotados",
		"postura_npc", "animacion_actividad_interior_activa"
	]:
		if npc.has_meta(clave):
			errores.append("La reubicación debe invalidar el estado temporal: %s." % clave)
	if sprite.position != Vector2(2.0, 3.0) or sprite.scale != Vector2(1.2, 1.2) or not is_zero_approx(sprite.rotation):
		errores.append("La reubicación debe restaurar el sprite antes de reiniciar su animación.")
	# No debe borrar una pausa de diálogo legítima ni alterar el estado de vida.
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("npc_estado_vivo", true)
	ScheduleSystem.normalizar_npc_tras_reubicacion_interior(npc)
	if not npc.get_meta("dialogo_rutina_pausada", false) or not npc.get_meta("npc_estado_vivo", false):
		errores.append("La normalización no debe borrar estado ajeno a la ruta interior.")
	npc.free()


func _comprobar_limpieza_metadatos_muerte(errores: Array[String]) -> void:
	var claves: Array[String] = ScheduleSystem.METADATOS_RUTINA_TEMPORALES_MUERTE
	var obligatorias: Array[String] = [
		"rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso",
		"rutina_puesto_interior_ultima_posicion",
		"rutina_puesto_interior_ultimo_progreso_ms",
		"rutina_paseo_interior_siguiente",
		"dialogo_rutina_pausada",
		"dialogo_rutina_pausa_minuto"
	]
	for clave in obligatorias:
		if not claves.has(clave):
			errores.append("La muerte del NPC debe limpiar metadata temporal: %s." % clave)
	if claves.size() != claves.duplicate().size():
		errores.append("La lista de metadata temporal no debe contener claves duplicadas.")
