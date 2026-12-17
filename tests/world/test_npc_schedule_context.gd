extends Node

const CreatureScene = preload("res://scenes/creatures/creature.tscn")
const NPCScheduleScript = preload("res://scripts/world/npc/npc_schedule_system.gd")
const NPCConversationScript = preload("res://scripts/world/npc/npc_conversation_system.gd")
const WorldAtmosphereScript = preload("res://scripts/world/climate/world_atmosphere.gd")
const NPCNavigationScript = preload("res://scripts/world/npc/npc_navigation_system.gd")
const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")


class ZoneManagerPrueba extends Node:
	var tipo_actual := "reino_torres"
	var zona_actual: Node2D

	func obtener_tipo_actual() -> String:
		return tipo_actual

	func obtener_zona_actual() -> Node2D:
		return zona_actual


class MindSocialStub extends Node:
	var objetivo_completado := false
	var exito := true

	func completar_objetivo(_personaje_id: String, _objetivo_id: String, resultado: bool) -> void:
		objetivo_completado = true
		exito = resultado

class DialogueOpenStub extends Node:
	func esta_abierto() -> bool:
		return true


class ZonaDestinosPrueba extends Node2D:
	var destinos: Dictionary = {"panaderia": Vector2(31.0, 47.0)}
	var consultas := 0

	func obtener_destino_rutina_local(ubicacion_clave: String) -> Vector2:
		consultas += 1
		var destino: Variant = destinos.get(ubicacion_clave, Vector2.ZERO)
		return destino if destino is Vector2 else Vector2.ZERO


class ZonaInteriorPrueba extends Node2D:
	var _interior_activo := true
	var _entrada_interior_id := "panaderia"
	var sincronizaciones := 0

	func sincronizar_npcs_del_interior() -> void:
		sincronizaciones += 1


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	_comprobar_interaccion_panaderia(errores)
	_comprobar_presentador_animacion(errores)
	_comprobar_ficha_ocupacion_edificios(errores)
	_comprobar_cache_destinos_ubicacion(errores)
	_comprobar_reintento_social_tras_reconstruccion(errores)
	if NPCScheduleScript.resolver_actividad_paseo_interior("trabajar", "dormir") != "trabajar":
		errores.append("La producción debe conservar la actividad reservada del puesto interior.")
	if NPCScheduleScript.resolver_actividad_paseo_interior("", "Atender_Panaderia") != "atender_panaderia":
		errores.append("Si falta la actividad reservada, debe recuperarse la actividad programada normalizada.")
	if NPCScheduleScript.resolver_actividad_paseo_interior("  ", "  ") != "":
		errores.append("Una actividad realmente ausente debe permanecer vacía.")
	if NPCScheduleScript.resolver_actividad_animacion_interior("dormir", "comer", true) != "comer":
		errores.append("La animación debe conservar la actividad reservada mientras el puesto siga en uso.")
	if NPCScheduleScript.resolver_actividad_animacion_interior("dormir", "comer", false) != "dormir":
		errores.append("Al liberar el puesto, la animación debe adoptar la nueva actividad programada.")
	if NPCScheduleScript.resolver_actividad_animacion_interior("dormir", "", true) != "dormir":
		errores.append("Una reserva sin actividad debe usar la actividad programada como respaldo.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("dormir") != 180:
		errores.append("Dormir debe mantener una actividad prolongada.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("leer") != 18:
		errores.append("Leer debe usar una duración intermedia.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("comer") != 12:
		errores.append("Comer debe usar una duración breve.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("comerciar") == 12:
		errores.append("Comerciar no debe heredar la duración breve de una comida.")
	if NPCScheduleScript.obtener_postura_actividad_interior("comer", 720) != "sentado":
		errores.append("Las comidas deben usar una postura sentada y buscar una silla/asiento.")
	if NPCScheduleScript.obtener_postura_actividad_interior("cenar", 1140) != "sentado":
		errores.append("La cena debe conservar la postura sentada durante la noche.")
	if NPCScheduleScript.obtener_postura_actividad_interior("comerciar", 720) != "":
		errores.append("Comerciar no debe confundirse con comer ni activar una postura sentada.")
	if NPCScheduleScript.obtener_postura_actividad_interior("descansar", 720) != "sentado":
		errores.append("El descanso diurno debe conservar la postura sentada.")
	if NPCScheduleScript.obtener_postura_actividad_interior("descansar", 1320) != "dormir":
		errores.append("El descanso nocturno debe priorizar la postura de dormir.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("ordenar_sus_espacios", true) != 42:
		errores.append("Una tarea doméstica debe durar lo suficiente para que el NPC no cambie de actividad constantemente.")
	if NPCScheduleScript.obtener_duracion_actividad_interior("leer") != 18:
		errores.append("La lectura en un edificio público debe conservar su duración normal.")

	# El mismo inicio debe funcionar si el NPC llega caminando o si ya estaba
	# junto al mueble cuando se asignó la tarea.
	var npc_ya_en_puesto := CreatureScene.instantiate() as Creature
	add_child(npc_ya_en_puesto)
	NPCScheduleScript._iniciar_actividad_puesto_interior(
		npc_ya_en_puesto,
		"leer",
		1500,
		false,
		Vector2(120.0, 80.0),
		Vector2(100.0, 60.0)
	)
	if not npc_ya_en_puesto.get_meta("rutina_paseo_interior_activo", false):
		errores.append("Un NPC que ya está junto al puesto no inició su actividad interior.")
	if not npc_ya_en_puesto.get_meta("rutina_puesto_interior_en_uso", false):
		errores.append("El puesto no quedó marcado como ocupado al iniciar directamente.")
	if npc_ya_en_puesto.get_meta("rutina_en_transito", true):
		errores.append("Un NPC que ya estaba en el puesto siguió marcado en tránsito.")
	if int(npc_ya_en_puesto.get_meta("rutina_puesto_interior_inicio_minuto", -1)) != 60:
		errores.append("El inicio de actividad no normalizó el minuto al cruzar medianoche.")
	if int(npc_ya_en_puesto.get_meta("rutina_puesto_interior_duracion_minutos", 0)) != 18:
		errores.append("El inicio directo no asignó la duración de lectura.")
	if npc_ya_en_puesto.get_meta("rutina_puesto_interior_reservado", Vector2.ZERO) != Vector2(120.0, 80.0):
		errores.append("El inicio directo no conservó la reserva del puesto.")
	if npc_ya_en_puesto.get_meta("rutina_puesto_interior_mueble_posicion", Vector2.ZERO) != Vector2(100.0, 60.0):
		errores.append("El inicio directo no conservó el mueble seleccionado.")
	npc_ya_en_puesto.queue_free()
	if NPCScheduleScript.minutos_entre_instantes_dia(1190, 1210) != 20:
		errores.append("La pausa de una conversación debe contabilizar correctamente los minutos transcurridos.")
	if NPCScheduleScript.minutos_entre_instantes_dia(1435, 5) != 10:
		errores.append("La pausa de una conversación debe funcionar al cruzar la medianoche.")
	var puesto_hogar_manana := NPCScheduleScript.obtener_indice_puesto_interior("mara", "vivienda_oeste_01", "ordenar_sus_espacios", 600, 4)
	var puesto_hogar_tarde := NPCScheduleScript.obtener_indice_puesto_interior("mara", "vivienda_oeste_01", "ordenar_sus_espacios", 900, 4)
	if puesto_hogar_manana != puesto_hogar_tarde:
		errores.append("Las actividades domésticas deben conservar un puesto estable y no hacer vagar al NPC por la vivienda.")
	var rutinas_domesticas := {
		"elian": "preparar_comida",
		"bruna": "revisar_sus_herramientas",
		"darven": "revisar_su_equipo",
		"saira": "organizar_sus_registros",
		"narel": "leer",
		"mara": "ordenar_sus_espacios",
		"ivo": "descansar",
		"nima": "revisar_apuntes"
	}
	for personaje in rutinas_domesticas:
		var rutina_domestica := NPCScheduleScript.NPC_SCHEDULE_RULES.seleccionar_rutina_dia_libre(personaje, 1200)
		if str(rutina_domestica.get("ubicacion_clave", "")) != NPCScheduleScript.obtener_clave_hogar(personaje):
			errores.append("La actividad doméstica de %s debe ocurrir en su propio hogar." % personaje)
		if str(rutina_domestica.get("actividad_clave", "")) != str(rutinas_domesticas[personaje]):
			errores.append("La actividad doméstica de %s debe ser estable y reconocible." % personaje)
	var preferencias_lectura_hogar := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar("revisar_apuntes")
	if preferencias_lectura_hogar.is_empty() or preferencias_lectura_hogar[0] != "mesa_documentos":
		errores.append("La lectura doméstica debe priorizar la mesa de documentos.")
	var preferencias_cocina_hogar := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar("preparar_comida")
	if preferencias_cocina_hogar.is_empty() or preferencias_cocina_hogar[0] != "fogon":
		errores.append("La preparación de comida debe priorizar el fogón doméstico.")
	var puesto_comercio_manana := NPCScheduleScript.obtener_indice_puesto_interior("saira", "casa_comercio", "ordenar_mercancia", 600, 4)
	var puesto_comercio_tarde := NPCScheduleScript.obtener_indice_puesto_interior("saira", "casa_comercio", "ordenar_mercancia", 900, 4)
	if puesto_comercio_manana == puesto_comercio_tarde:
		# El comercio de Saira no es su hogar; mantiene variación por tramo.
		# No exigimos índices distintos porque el hash puede coincidir, sólo
		# comprobamos que el selector sea válido.
		if puesto_comercio_manana < 0 or puesto_comercio_manana >= 4:
			errores.append("El selector de puestos comerciales devolvió un índice inválido.")
	if not NPCScheduleScript.actividad_interior_terminada(1435, 5, 10):
		errores.append("La duración de una actividad debe cruzar medianoche correctamente.")
	if NPCScheduleScript.actividad_interior_terminada(100, 105, 10):
		errores.append("Una actividad no debe terminar antes de cumplir su duración.")
	if NPCScheduleScript.actividad_interior_terminada(-1, 105, 10):
		errores.append("La duración debe rechazar minutos de inicio inválidos.")

	var minuto_dia_final := NPCScheduleScript.calcular_minuto_absoluto_mundo(1, 60, 1430, 60)
	var minuto_anio_siguiente := NPCScheduleScript.calcular_minuto_absoluto_mundo(2, 1, 10, 60)
	if minuto_anio_siguiente - minuto_dia_final != 20:
		errores.append("La mente NPC debe contabilizar correctamente el cambio de año y día.")
	var minuto_dia_siguiente := NPCScheduleScript.calcular_minuto_absoluto_mundo(1, 2, 15, 60)
	var minuto_dia_anterior := NPCScheduleScript.calcular_minuto_absoluto_mundo(1, 1, 1430, 60)
	if minuto_dia_siguiente - minuto_dia_anterior != 25:
		errores.append("La mente NPC debe conservar el tiempo transcurrido al cruzar medianoche.")
	if NPCScheduleScript.calcular_minuto_absoluto_mundo(1, 61, 0, 60) != -1:
		errores.append("El reloj absoluto debe rechazar días fuera del calendario cargado.")


	var refugios: Array[Dictionary] = [
		{"clave":"castillo", "tipo":"castillo", "posicion":Vector2(100.0, 0.0), "seguro":true, "ruta_segura":true},
		{"clave":"vivienda_oeste_01", "tipo":"hogar", "posicion":Vector2(260.0, 0.0), "seguro":true, "ruta_segura":true},
		{"clave":"panaderia", "tipo":"comercio", "posicion":Vector2(40.0, 0.0), "seguro":true, "ruta_segura":true},
		{"clave":"forja", "tipo":"comercio", "posicion":Vector2(20.0, 0.0), "seguro":false, "ruta_segura":true}
	]
	var refugio_castillo := NPCScheduleScript.seleccionar_refugio_invasion(Vector2.ZERO, refugios, false, "mara")
	if str(refugio_castillo.get("clave", "")) != "castillo":
		errores.append("Con ruta segura y cerca, el castillo debe ser el primer refugio.")
	var refugio_hogar := NPCScheduleScript.seleccionar_refugio_invasion(Vector2(-900.0, 0.0), refugios, false, "mara", 300.0)
	if str(refugio_hogar.get("clave", "")) != "vivienda_oeste_01":
		errores.append("Si el castillo queda lejos, el NPC debe preferir su propia vivienda.")
	var comercios_sin_hogar: Array[Dictionary] = [
		{"clave":"carpinteria", "tipo":"comercio", "posicion":Vector2(90.0, 0.0), "seguro":true, "ruta_segura":true},
		{"clave":"panaderia", "tipo":"comercio", "posicion":Vector2(35.0, 0.0), "seguro":true, "ruta_segura":true}
	]
	var refugio_comercio := NPCScheduleScript.seleccionar_refugio_invasion(Vector2.ZERO, comercios_sin_hogar, false, "habitante_sin_hogar", 10.0)
	if str(refugio_comercio.get("clave", "")) != "panaderia":
		errores.append("Sin vivienda propia, debe elegir el comercio seguro más cercano, no el primero de la lista.")
	var refugio_interior := NPCScheduleScript.seleccionar_refugio_invasion(Vector2.ZERO, refugios, true, "mara")
	if str(refugio_interior.get("clave", "")) != "panaderia":
		errores.append("Con amenaza dentro del reino, debe elegirse el refugio seguro más cercano.")
	var refugios_bloqueados: Array[Dictionary] = [
		{"clave":"castillo", "tipo":"castillo", "posicion":Vector2(10.0, 0.0), "seguro":true, "ruta_segura":false}
	]
	if not NPCScheduleScript.seleccionar_refugio_invasion(Vector2.ZERO, refugios_bloqueados).is_empty():
		errores.append("Nunca debe enviarse un NPC por una ruta marcada como peligrosa.")
	var destino_origen := NPCScheduleScript.resolver_destino_reintento(Vector2.ZERO, Vector2(80.0, 40.0))
	if destino_origen != Vector2.ZERO:
		errores.append("La recuperación de rutas debe conservar Vector2.ZERO como destino válido.")
	var destino_respaldo := NPCScheduleScript.resolver_destino_reintento(null, Vector2(80.0, 40.0))
	if destino_respaldo != Vector2(80.0, 40.0):
		errores.append("La recuperación de rutas no usa el destino alternativo cuando no hay uno guardado.")

	if NPCConversationScript.seleccionar_reaccion_proximidad(10.0, 5.0, 0.0, "elian") != "asentir":
		errores.append("Un vínculo cercano y sin tensión debe recibir un gesto de reconocimiento.")
	if NPCConversationScript.seleccionar_reaccion_proximidad(0.0, 0.0, 5.0, "mara") != "evitar_mirada":
		errores.append("Una relación muy tensa debe evitar un saludo cercano automático.")
	if NPCConversationScript.seleccionar_reaccion_proximidad(0.0, 0.0, 0.0, "bruna") != "mirada_rapida":
		errores.append("Una relación neutral debe recibir una reacción discreta.")
	if NPCConversationScript.seleccionar_reaccion_proximidad(10.0, 10.0, 0.0, "darven", true) != "sobresalto":
		errores.append("Un dash debe conservar prioridad sobre el gesto social.")

	var recuerdos_jugador: Array = [
		{"tipo": "tema_conversacion", "momento": "2024-01-09T12:00:00"},
		{"tipo": "dialogo", "momento": "2024-01-01T12:00:00"}
	]
	var ahora_recuerdo := float(Time.get_unix_time_from_datetime_string("2024-01-10T12:00:00"))
	var dias_sin_hablar := NPCConversationScript.obtener_dias_desde_ultimo_dialogo(
		recuerdos_jugador, ahora_recuerdo
	)
	if not is_equal_approx(dias_sin_hablar, 9.0):
		errores.append("La memoria debe calcular la antigüedad desde el último diálogo, no desde cualquier recuerdo.")
	if NPCConversationScript.seleccionar_reaccion_proximidad(10.0, 5.0, 0.0, "elian", false, dias_sin_hablar) != "mirada_rapida":
		errores.append("Un vínculo cercano puede mostrar un reconocimiento prudente tras una larga ausencia.")
	if NPCConversationScript.seleccionar_reaccion_proximidad(10.0, 5.0, 0.0, "elian", false, 2.0) != "asentir":
		errores.append("Un vínculo cercano y reciente debe conservar un gesto familiar.")
	if not is_equal_approx(NPCConversationScript.obtener_dias_desde_ultimo_dialogo([], ahora_recuerdo), -1.0):
		errores.append("La ausencia de recuerdos debe distinguirse de una conversación antigua.")

	var momento_real := Time.get_datetime_string_from_system(true)
	var dias_momento_real := NPCConversationScript.obtener_dias_desde_ultimo_dialogo(
		[{"tipo": "dialogo", "momento": momento_real}],
		float(Time.get_unix_time_from_system())
	)
	if dias_momento_real < 0.0 or dias_momento_real > 0.01:
		errores.append("La memoria debe aceptar el formato horario real que guarda RelationshipSystem.")

	if NPCConversationScript.seleccionar_estilo_saludo("bruna", 8.0, 0.0) != "breve":
		errores.append("Bruna debe mantener un saludo breve incluso con vínculos cercanos.")
	if NPCConversationScript.seleccionar_estilo_saludo("elian", 8.0, 0.0) != "doble":
		errores.append("Elian puede corresponder con un saludo más cálido cuando existe cercanía.")
	if NPCConversationScript.seleccionar_estilo_saludo("mara", 0.0, 0.0) != "discreto":
		errores.append("Mara debe conservar un reconocimiento discreto cuando aún no hay confianza.")
	if NPCConversationScript.seleccionar_estilo_saludo("narel", 0.0, 5.0) != "ninguno":
		errores.append("Narel debe poder omitir el saludo cuando existe tensión y no hay cercanía.")
	if NPCConversationScript.seleccionar_estilo_saludo("darven", 0.0, 5.0) != "ninguno":
		errores.append("Una relación muy deteriorada debe poder omitir el saludo.")

	var relacion_a_favor := {"amistad": 3.0, "confianza": 2.0, "afecto": 1.0, "tension": 0.0}
	var relacion_b_distante := {"amistad": 0.0, "confianza": 0.0, "afecto": 0.0, "tension": 0.0}
	if NPCConversationScript.seleccionar_estilo_saludo_desde_relacion("elian", relacion_a_favor) != "doble":
		errores.append("El saludo de A debe reflejar su propia cercanía hacia B.")
	if NPCConversationScript.seleccionar_estilo_saludo_desde_relacion("elian", relacion_b_distante) != "breve":
		errores.append("El saludo de B debe poder ser más distante que el de A.")

	var candidatos_mirada: Array[Dictionary] = [
		{"id": "quieto", "posicion": Vector2(35.0, 0.0), "moviendo": false},
		{"id": "lejos", "posicion": Vector2(180.0, 0.0), "moviendo": true},
		{"id": "pasando", "posicion": Vector2(72.0, 0.0), "moviendo": true},
		{"id": "cercano", "posicion": Vector2(42.0, 0.0), "moviendo": true}
	]
	var objetivo_mirada := NPCScheduleScript.seleccionar_objetivo_mirada(
		Vector2.ZERO, candidatos_mirada, 116.0, 28.0
	)
	if str(objetivo_mirada.get("id", "")) != "cercano":
		errores.append("La mirada ambiental debe elegir al transeúnte móvil más cercano dentro del radio.")
	var sin_transeuntes: Array[Dictionary] = [
		{"id": "quieto", "posicion": Vector2(40.0, 0.0), "moviendo": false}
	]
	if not NPCScheduleScript.seleccionar_objetivo_mirada(Vector2.ZERO, sin_transeuntes).is_empty():
		errores.append("Un NPC no debe fijar la mirada en alguien que está quieto sin interactuar.")
	var demasiado_cerca: Array[Dictionary] = [
		{"id": "solapado", "posicion": Vector2(12.0, 0.0), "moviendo": true}
	]
	if not NPCScheduleScript.seleccionar_objetivo_mirada(Vector2.ZERO, demasiado_cerca).is_empty():
		errores.append("La mirada ambiental no debe fijarse en un personaje que ya está prácticamente encima.")
	if not NPCScheduleScript.ruta_sin_progreso(Vector2(10.0, 10.0), Vector2(10.0, 10.0), 5000, 1000):
		errores.append("La vigilancia no detecta una ruta inmóvil tras superar el tiempo límite.")
	if NPCScheduleScript.ruta_sin_progreso(Vector2(20.0, 10.0), Vector2(10.0, 10.0), 5000, 1000):
		errores.append("La vigilancia marca como atascado a un NPC que sí avanzó.")
	if NPCScheduleScript.ruta_sin_progreso(Vector2(10.0, 10.0), Vector2(10.0, 10.0), 3000, 1000):
		errores.append("La vigilancia interrumpe una ruta antes del tiempo de tolerancia.")
	if NPCScheduleScript.reintentos_ruta_agotados(4):
		errores.append("La ruta no debe agotarse antes de completar los intentos de recuperación.")
	if not NPCScheduleScript.reintentos_ruta_agotados(5):
		errores.append("Una ruta imposible debe dejar de reintentarse tras cinco intentos por rutina.")
	if not NPCScheduleScript.reintentos_ruta_agotados(20):
		errores.append("El límite de reintentos debe mantenerse estable aunque se acumulen fallos.")
	var espera_1 := NPCScheduleScript.obtener_espera_reintento_ruta_ms(1, "elian")
	var espera_2 := NPCScheduleScript.obtener_espera_reintento_ruta_ms(2, "elian")
	var espera_3 := NPCScheduleScript.obtener_espera_reintento_ruta_ms(3, "elian")
	var espera_maxima := NPCScheduleScript.obtener_espera_reintento_ruta_ms(99, "elian")
	if espera_1 < 1200 or espera_1 > 1800:
		errores.append("El primer reintento debe ser breve y tener un desfase acotado.")
	if espera_2 < 2400 or espera_2 > 3000 or espera_3 < 4800 or espera_3 > 5400:
		errores.append("Los reintentos repetidos deben aplicar una espera progresiva.")
	if espera_maxima < 12000 or espera_maxima > 12600:
		errores.append("El backoff debe tener un límite para no abandonar la rutina indefinidamente.")
	if espera_2 != NPCScheduleScript.obtener_espera_reintento_ruta_ms(2, "elian"):
		errores.append("El desfase de reintento debe ser determinista para cada NPC.")
	var espera_social_1 := NPCScheduleScript.obtener_espera_reintento_social_ms(1, "bruna")
	var espera_social_2 := NPCScheduleScript.obtener_espera_reintento_social_ms(2, "bruna")
	var espera_social_final := NPCScheduleScript.obtener_espera_reintento_social_ms(99, "bruna")
	if espera_social_1 < 1800 or espera_social_1 > 2500:
		errores.append("El primer reintento social debe permitir una recuperación breve.")
	if espera_social_2 < 3600 or espera_social_2 > 4300:
		errores.append("Los reintentos sociales deben espaciarse progresivamente.")
	if espera_social_final < 9000 or espera_social_final > 9700:
		errores.append("La espera social debe tener un límite.")
	if espera_social_2 != NPCScheduleScript.obtener_espera_reintento_social_ms(2, "bruna"):
		errores.append("El reintento social debe mantener un desfase determinista.")
	if not NPCScheduleScript.ha_llegado_a_destino(Vector2(100.0, 100.0), Vector2(106.0, 100.0)):
		errores.append("La llegada física dentro del umbral debe reconocerse.")
	if NPCScheduleScript.ha_llegado_a_destino(Vector2(100.0, 100.0), Vector2(125.0, 100.0)):
		errores.append("Estar cerca de una puerta no equivale a haber llegado al umbral.")
	if NPCScheduleScript.ha_llegado_a_destino(Vector2(100.0, 100.0), null):
		errores.append("Un destino ausente nunca debe interpretarse como llegada.")
	var agenda := NPCScheduleScript.new() as NPCScheduleSystem
	var npc_a := CreatureScene.instantiate() as Creature
	var npc_b := CreatureScene.instantiate() as Creature
	if agenda == null or npc_a == null or npc_b == null:
		_fail(["No se pudieron crear las instancias para el contrato de agenda NPC."])
		return

	add_child(agenda)
	agenda.add_to_group("npc_schedule_system")
	add_child(npc_a)
	add_child(npc_b)
	npc_a.add_to_group("torres_game_npc")
	npc_b.add_to_group("torres_game_npc")
	await get_tree().process_frame

	_comprobar_evacuacion_solo_bajo_amenaza(agenda, npc_a, errores)
	_comprobar_contexto_compartido(agenda, npc_a, npc_b, errores)
	_comprobar_orientacion_social(npc_a, npc_b, errores)
	_comprobar_pausa_actividad_social(npc_a, errores)
	_comprobar_mirada_dialogo(agenda, npc_a, errores)
	_comprobar_reanudacion_dialogo_sin_reloj(agenda, npc_a, errores)
	_comprobar_reservas_sociales(agenda, npc_a, npc_b, errores)
	_comprobar_cancelacion_objetivo_social_limpia_reintentos(agenda, npc_a, npc_b, errores)
	_comprobar_limpieza_npc_muerto(agenda, errores)
	_comprobar_rechazo_npc_en_eliminacion(errores)
	_comprobar_memoria_diaria(agenda, npc_a, errores)
	_comprobar_seleccion_rutina_y_copia(agenda, npc_a, errores)
	_comprobar_destinos_rutina(npc_a, errores)
	_comprobar_deteccion_ubicaciones(errores)
	_comprobar_ubicacion_desconocida_limpia_estado(agenda, npc_a, errores)
	_comprobar_destinos_reales_ubicaciones(errores)
	_comprobar_busqueda_muebles(errores)
	_comprobar_reservas_puestos_interiores(npc_a, npc_b, errores)
	_comprobar_llegada_con_interior_activo(agenda, npc_a, errores)
	_comprobar_interrupcion_cinematica(agenda, npc_a, errores)
	_comprobar_cancelacion_acercamiento_sin_contexto(agenda, npc_b, errores)
	await _comprobar_retorno_a_rutina_con_contexto(agenda, npc_b, errores)

	npc_a.remove_from_group("torres_game_npc")
	npc_b.remove_from_group("torres_game_npc")
	npc_a.queue_free()
	npc_b.queue_free()
	agenda.queue_free()
	await get_tree().process_frame

	if not errores.is_empty():
		_fail(errores)
		return

	print("NPCScheduleContext: PASS")
	get_tree().quit(0)


func _comprobar_evacuacion_solo_bajo_amenaza(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	# Sin amenaza próxima, la consulta periódica no debe alterar la rutina
	# ni marcar como evacuando a un habitante que está lejos de las criaturas.
	var iniciada := agenda.iniciar_evacuacion_invasion(npc, [], false)
	if iniciada:
		errores.append("Un NPC sin amenaza cercana inició una evacuación.")
	if bool(npc.get_meta("invasion_evacuando", false)):
		errores.append("Un NPC fuera de peligro quedó marcado como evacuando.")


func _comprobar_contexto_compartido(
	agenda: NPCScheduleSystem,
	npc_a: Creature,
	npc_b: Creature,
	errores: Array[String]
) -> void:
	agenda._npcs_actualizacion = [npc_a]
	agenda._actualizacion_en_curso = true
	var snapshot_tick: Array = agenda._obtener_npcs_torres()
	if snapshot_tick.size() != 1 or snapshot_tick[0] != npc_a:
		errores.append("Durante un tick debe reutilizarse la instantánea compartida de NPC.")

	agenda._tiempo_mundo_actualizacion = {"anio": 3, "dia": 12}
	var tiempo_tick: Dictionary = agenda._obtener_tiempo_actual()
	if int(tiempo_tick.get("anio", 0)) != 3 or int(tiempo_tick.get("dia", 0)) != 12:
		errores.append("Durante un tick debe reutilizarse la instantánea temporal del mundo.")

	agenda._actualizacion_en_curso = false
	var snapshot_fuera: Array = agenda._obtener_npcs_torres()
	if snapshot_fuera.size() != 2 or not snapshot_fuera.has(npc_a) or not snapshot_fuera.has(npc_b):
		errores.append("Fuera del tick debe consultarse el grupo actual de NPC.")
	if not agenda._obtener_tiempo_actual().is_empty():
		errores.append("Sin WorldAtmosphere, el contexto temporal externo debe devolver un diccionario vacío.")


func _comprobar_orientacion_social(
	npc_a: Creature,
	npc_b: Creature,
	errores: Array[String]
) -> void:
	npc_a.global_position = Vector2.ZERO
	npc_b.global_position = Vector2(100.0, 0.0)
	npc_a.mirar_hacia(npc_b.global_position)
	npc_b.mirar_hacia(npc_a.global_position)
	if npc_a.obtener_direccion_visual() != Vector2.RIGHT:
		errores.append("El NPC que saluda debe orientar su vista hacia la persona cercana.")
	if npc_b.obtener_direccion_visual() != Vector2.LEFT:
		errores.append("La otra persona debe devolver la orientación del saludo.")
	npc_b.global_position = Vector2(0.0, 100.0)
	npc_a.mirar_hacia(npc_b.global_position)
	if npc_a.obtener_direccion_visual() != Vector2.DOWN:
		errores.append("La orientación social también debe reconocer encuentros verticales.")


func _comprobar_pausa_actividad_social(npc: Creature, errores: Array[String]) -> void:
	if NPCScheduleScript.actividad_social_bloqueada(npc):
		errores.append("Una actividad social normal no debe iniciar bloqueada.")
	if not NPCScheduleScript.rutina_permite_objetivo_social("dia_libre_ocio"):
		errores.append("Un NPC libre debe poder aceptar una iniciativa social.")
	if NPCScheduleScript.rutina_permite_objetivo_social("trabajo_panaderia"):
		errores.append("Una iniciativa social no debe interrumpir una rutina de trabajo.")
	if NPCScheduleScript.rutina_permite_objetivo_social("reunion_nocturna_castillo"):
		errores.append("Una iniciativa social no debe retener al NPC durante una reunión programada.")

	for meta_clave in [
		"_conversacion_ambiental_activa",
		"conversacion_npc_bloqueada",
		"cinematica_npc_activa"
	]:
		npc.set_meta(meta_clave, true)
		if not NPCScheduleScript.actividad_social_bloqueada(npc):
			errores.append("La actividad social debe pausarse durante %s." % meta_clave)
		npc.remove_meta(meta_clave)

	var otro := CreatureScene.instantiate() as Creature
	if otro == null:
		errores.append("No se pudo crear el NPC secundario para probar reservas de puestos.")
		return
	add_child(otro)
	otro.add_to_group("torres_game_npc")
	var destino := Vector2(120.0, 80.0)
	otro.global_position = destino + Vector2(8.0, 0.0)
	if not NPCScheduleScript.puesto_interior_ocupado(npc, [npc, otro], destino):
		errores.append("Un puesto interior ocupado físicamente debe rechazarse.")
	otro.global_position = Vector2(500.0, 500.0)
	otro.set_meta("rutina_paseo_interior_activo", true)
	otro.set_meta("rutina_puesto_interior_reservado", destino)
	var movimiento_otro := otro.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento_otro):
		movimiento_otro.establecer_ruta(PackedVector2Array([destino]))
	if not NPCScheduleScript.puesto_interior_ocupado(npc, [npc, otro], destino):
		errores.append("Un puesto reservado por un NPC en tránsito debe rechazarse.")
	if is_instance_valid(movimiento_otro):
		movimiento_otro.detener_por_rutina()
	otro.remove_meta("rutina_paseo_interior_activo")
	otro.remove_meta("rutina_puesto_interior_reservado")
	if NPCScheduleScript.puesto_interior_ocupado(npc, [npc, otro], destino):
		errores.append("Un puesto libre no debe bloquearse sin ocupante ni reserva.")
	otro.remove_from_group("torres_game_npc")
	otro.queue_free()


func _comprobar_mirada_dialogo(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var jugador := Node2D.new()
	jugador.name = "JugadorPruebaMiradaDialogo"
	jugador.add_to_group("player")
	add_child(jugador)
	npc.global_position = Vector2.ZERO
	jugador.global_position = Vector2(-64.0, 0.0)
	var direccion_original := npc.obtener_direccion_visual()
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.establecer_ruta(PackedVector2Array([Vector2(100.0, 0.0)]))
	npc.pausar_movimiento_temporal()
	if not is_instance_valid(movimiento) or not movimiento._pausado_temporalmente:
		errores.append("La preparación de diálogo debe pausar el movimiento temporal.")
	agenda.pausar_npc_por_dialogo(npc)
	if not bool(npc.get_meta("dialogo_rutina_pausada", false)):
		errores.append("Abrir una conversación debe pausar la rutina del NPC.")
	if not NPCScheduleScript.actividad_social_bloqueada(npc):
		errores.append("Una conversación con el jugador debe pausar también el reloj de una actividad social.")
	npc.set_meta("rutina_ubicacion", "plaza")
	npc.set_meta("rutina_paseo_exterior_siguiente", 720)
	npc.remove_meta("rutina_paseo_exterior_activo")
	agenda._actualizar_paseo_ambiental_exterior(npc, 720)
	if bool(npc.get_meta("rutina_paseo_exterior_activo", false)):
		errores.append("Un diálogo abierto no debe iniciar un paseo ambiental en paralelo.")
	var firma_rutina_previa := str(npc.get_meta("rutina_firma", ""))
	npc.set_meta("rutina_firma", "rutina_congelada_por_dialogo")
	agenda._aplicar_rutina(npc, 0, 12 * 60)
	if str(npc.get_meta("rutina_firma", "")) != "rutina_congelada_por_dialogo":
		errores.append("La agenda no debe sustituir la rutina mientras el diálogo del jugador está abierto.")
	if firma_rutina_previa.is_empty():
		npc.remove_meta("rutina_firma")
	else:
		npc.set_meta("rutina_firma", firma_rutina_previa)
	if npc.obtener_direccion_visual() != Vector2.LEFT:
		errores.append("Al conversar, el NPC debe orientar su mirada hacia el jugador.")
	agenda.reanudar_npc_por_dialogo(npc)
	if npc.obtener_direccion_visual() != direccion_original:
		errores.append("Al terminar la conversación, el NPC debe recuperar su orientación previa.")
	if npc.has_meta("dialogo_direccion_visual_previa"):
		errores.append("La orientación temporal del diálogo debe liberarse al reanudar.")
	if is_instance_valid(movimiento) and movimiento._pausado_temporalmente:
		errores.append("Al cerrar el diálogo, el movimiento temporal del NPC debe reanudarse.")
	if is_instance_valid(movimiento) and not movimiento.rutina_en_ejecucion():
		errores.append("Reanudar el diálogo debe conservar la ruta que el NPC tenía antes de hablar.")
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	jugador.remove_from_group("player")
	jugador.queue_free()


func _comprobar_reanudacion_dialogo_sin_reloj(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var atmosfera_previa: Variant = agenda.get("_world_atmosphere")
	agenda.set("_world_atmosphere", null)
	npc.set_meta("dialogo_rutina_pausada", true)
	npc.set_meta("dialogo_rutina_pausa_minuto", 600)
	npc.set_meta("npc_mind_decision_minuto_inicio", 540)
	npc.set_meta("npc_mind_reconsideracion_reintento_minuto", 630)
	npc.pausar_movimiento_temporal()

	agenda.reanudar_npc_por_dialogo(npc)

	if int(npc.get_meta("npc_mind_decision_minuto_inicio", -1)) != 540:
		errores.append("Sin reloj de mundo, reanudar el diálogo no debe desplazar el inicio de la decisión autónoma.")
	if int(npc.get_meta("npc_mind_reconsideracion_reintento_minuto", -1)) != 630:
		errores.append("Sin reloj de mundo, reanudar el diálogo no debe adelantar el reintento de autonomía.")
	if npc.get_meta("dialogo_rutina_pausada", false):
		errores.append("La falta del reloj no debe impedir liberar la pausa del diálogo.")
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento) and movimiento._pausado_temporalmente:
		errores.append("La falta del reloj no debe dejar el movimiento bloqueado al cerrar el diálogo.")

	npc.remove_meta("npc_mind_decision_minuto_inicio")
	npc.remove_meta("npc_mind_reconsideracion_reintento_minuto")
	npc.remove_meta("dialogo_rutina_pausa_minuto")
	agenda.set("_world_atmosphere", atmosfera_previa)


func _comprobar_reservas_sociales(
	agenda: NPCScheduleSystem,
	npc_a: Creature,
	npc_b: Creature,
	errores: Array[String]
) -> void:
	npc_a.datos = {"personaje_game_id": "habitante_a"}
	npc_b.datos = {"personaje_game_id": "habitante_b"}
	npc_b.set_meta("npc_objetivo_social_reservado_por", "habitante_a")
	var objetivo_a: Dictionary = {
		"id": "encuentro_a_b",
		"objetivo_personaje": "habitante_b"
	}
	npc_a.set_meta("npc_objetivo_social", objetivo_a)
	if not agenda._tiene_reserva_social_activa(npc_b):
		errores.append("Una reserva respaldada por un objetivo social activo debe mantenerse.")
	agenda._liberar_reserva_objetivo_social(npc_a, "habitante_b")
	if npc_b.has_meta("npc_objetivo_social_reservado_por"):
		errores.append("Al cancelar el objetivo debe liberarse la reserva de la pareja.")
	npc_b.set_meta("npc_objetivo_social_reservado_por", "habitante_a")
	npc_a.remove_meta("npc_objetivo_social")
	if agenda._tiene_reserva_social_activa(npc_b):
		errores.append("Una reserva cuyo propietario ya no tiene objetivo debe limpiarse.")
	if npc_b.has_meta("npc_objetivo_social_reservado_por"):
		errores.append("La limpieza de reservas obsoletas debe quitar su metadata.")


func _comprobar_cancelacion_objetivo_social_limpia_reintentos(
	agenda: NPCScheduleSystem,
	npc: Creature,
	pareja: Creature,
	errores: Array[String]
) -> void:
	npc.datos = {"personaje_game_id": "habitante_a"}
	pareja.datos = {"personaje_game_id": "habitante_b"}
	var mind_stub := MindSocialStub.new()
	add_child(mind_stub)
	npc.set_meta("npc_objetivo_social", {
		"id": "objetivo_anterior",
		"objetivo_personaje": "habitante_b"
	})
	npc.set_meta("npc_objetivo_social_tiempo", 8.0)
	npc.set_meta("npc_objetivo_social_espera", 31.0)
	npc.set_meta("npc_objetivo_social_en_curso", true)
	npc.set_meta("npc_objetivo_social_intentos_ruta", 4)
	npc.set_meta("npc_objetivo_social_reintento_ms", Time.get_ticks_msec() + 9000)
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	pareja.set_meta("npc_objetivo_social_reservado_por", "habitante_a")

	agenda._cancelar_objetivo_social_npc(npc, mind_stub, "habitante_a")
	if not mind_stub.objetivo_completado or mind_stub.exito:
		errores.append("La cancelación debe marcar el objetivo anterior como fallido.")
	for clave in [
		"npc_objetivo_social", "npc_objetivo_social_tiempo", "npc_objetivo_social_espera",
		"npc_objetivo_social_en_curso", "npc_objetivo_social_ultima_posicion",
		"npc_objetivo_social_ultimo_progreso_ms", "npc_objetivo_social_intentos_ruta",
		"npc_objetivo_social_reintento_ms"
	]:
		if npc.has_meta(clave):
			errores.append("La cancelación dejó estado obsoleto: %s." % clave)
	if bool(npc.get_meta("npc_objetivo_social_ruta_fallida", true)):
		errores.append("La cancelación conservó la marca de ruta social fallida.")
	if pareja.has_meta("npc_objetivo_social_reservado_por"):
		errores.append("La cancelación no liberó la reserva de la pareja.")
	if bool(npc.get_meta("rutina_en_transito", true)) or str(npc.get_meta("rutina_firma", "x")) != "":
		errores.append("La cancelación conservó el tránsito o la firma de la iniciativa anterior.")
	mind_stub.queue_free()




func _comprobar_rechazo_npc_en_eliminacion(errores: Array[String]) -> void:
	var conversaciones := NPCConversationScript.new() as NPCConversationSystem
	var npc_social := CreatureScene.instantiate() as Creature
	var npc_reunion := CreatureScene.instantiate() as Creature
	if not is_instance_valid(conversaciones) or not is_instance_valid(npc_social) or not is_instance_valid(npc_reunion):
		errores.append("No se pudieron crear los participantes para probar el descarte de conversaciones.")
		return
	add_child(conversaciones)
	add_child(npc_social)
	add_child(npc_reunion)
	npc_social.is_alive = true
	npc_reunion.is_alive = true
	if not NPCScheduleScript.npc_en_arbol_y_no_eliminado(npc_social):
		errores.append("Un NPC vivo en escena debe figurar como instancia activa.")
	if not conversaciones._npc_puede_conversar(npc_social):
		errores.append("Un NPC vivo y presente debe poder participar en una conversación normal.")
	npc_social.queue_free()
	if NPCScheduleScript.npc_en_arbol_y_no_eliminado(npc_social):
		errores.append("La agenda debe excluir inmediatamente un NPC marcado para eliminación.")
	if conversaciones._npc_puede_conversar(npc_social):
		errores.append("Un NPC marcado para eliminación no debe continuar una conversación social.")

	npc_reunion.set_meta("rutina_en_edificio", true)
	npc_reunion.set_meta("rutina_edificio_id", "castillo")
	npc_reunion.set_meta("rutina_actual", "reunion_nocturna_castillo")
	if not conversaciones._npc_puede_participar_reunion(npc_reunion):
		errores.append("Un NPC válido en la reunión del castillo debe poder participar.")
	npc_reunion.queue_free()
	if NPCScheduleScript.npc_en_arbol_y_no_eliminado(npc_reunion):
		errores.append("El grupo de NPCs activos debe descartar instancias en retirada.")
	if conversaciones._npc_puede_participar_reunion(npc_reunion):
		errores.append("Un NPC marcado para eliminación no debe continuar en la reunión.")
	conversaciones.queue_free()


func _comprobar_limpieza_npc_muerto(
	agenda: NPCScheduleSystem,
	errores: Array[String]
) -> void:
	var npc := CreatureScene.instantiate() as Creature
	var pareja := CreatureScene.instantiate() as Creature
	if not is_instance_valid(npc) or not is_instance_valid(pareja):
		errores.append("No se pudieron crear NPC para probar la limpieza tras una muerte.")
		return
	add_child(npc)
	add_child(pareja)
	npc.add_to_group("torres_game_npc")
	pareja.add_to_group("torres_game_npc")
	npc.datos = {"personaje_game_id": "muerto_prueba"}
	pareja.datos = {"personaje_game_id": "pareja_prueba"}
	var mind_stub := MindSocialStub.new()
	add_child(mind_stub)
	npc.set_meta("npc_objetivo_social", {
		"id": "encuentro_interrumpido",
		"objetivo_personaje": "pareja_prueba"
	})
	npc.set_meta("npc_objetivo_social_intentos_ruta", 2)
	npc.set_meta("npc_objetivo_social_reintento_ms", Time.get_ticks_msec() + 8000)
	npc.set_meta("actividad_social_activa", true)
	npc.set_meta("actividad_social_tiempo", 9.0)
	npc.set_meta("actividad_social_destino_global", Vector2(200.0, 200.0))
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_puesto_interior_reservado", Vector2(120.0, 80.0))
	npc.set_meta("rutina_puesto_interior_en_uso", true)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_firma", "rutina_vieja")
	pareja.set_meta("npc_objetivo_social_reservado_por", "muerto_prueba")
	npc.is_alive = false
	agenda._limpiar_estado_npc_muerto(npc, mind_stub)
	if not mind_stub.objetivo_completado or mind_stub.exito:
		errores.append("La muerte debe cancelar el objetivo social sin registrarlo como exitoso.")
	if pareja.has_meta("npc_objetivo_social_reservado_por"):
		errores.append("La muerte debe liberar la reserva del compañero.")
	for clave in [
		"npc_objetivo_social", "npc_objetivo_social_intentos_ruta",
		"npc_objetivo_social_reintento_ms", "actividad_social_activa",
		"actividad_social_tiempo", "actividad_social_destino_global",
		"acercamiento_social_activo", "rutina_puesto_interior_reservado",
		"rutina_puesto_interior_en_uso", "rutina_en_transito"
	]:
		if npc.has_meta(clave):
			errores.append("La muerte dejó estado temporal activo: %s." % clave)
	if str(npc.get_meta("rutina_firma", "x")) != "":
		errores.append("La muerte conservó la firma de la rutina anterior.")
	# La limpieza es idempotente y no debe volver a completar el mismo objetivo.
	agenda._limpiar_estado_npc_muerto(npc, mind_stub)
	if mind_stub.objetivo_completado and mind_stub.exito:
		errores.append("La segunda limpieza alteró el resultado del objetivo.")
	npc.remove_from_group("torres_game_npc")
	pareja.remove_from_group("torres_game_npc")
	npc.queue_free()
	pareja.queue_free()
	mind_stub.queue_free()


func _comprobar_memoria_diaria(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	agenda._actualizar_resumen_diario_reunion(
		npc, {"anio": 1, "dia": 4}, "trabajo_forja", "trabajar_en_la_forja", "forja"
	)
	if str(npc.get_meta("resumen_dia_reunion_actividad", "")) != "trabajar_en_la_forja":
		errores.append("La actividad significativa debe guardarse para el resumen nocturno.")

	agenda._actualizar_resumen_diario_reunion(
		npc, {"anio": 1, "dia": 4}, "descanso_tarde", "descansar", "casa_bruna"
	)
	if str(npc.get_meta("resumen_dia_reunion_actividad", "")) != "trabajar_en_la_forja":
		errores.append("El descanso no debe borrar la última actividad significativa.")

	npc.set_meta("actividad_actual", "conversar_con_vecinos")
	npc.set_meta("rutina_actual", "reunion_nocturna_castillo")
	npc.set_meta("rutina_ubicacion", "castillo")
	agenda._actualizar_resumen_diario_reunion(
		npc, {"anio": 1, "dia": 5}, "reunion_nocturna_castillo", "conversar", "castillo"
	)
	if str(npc.get_meta("resumen_dia_reunion_clave", "")) != "1:5":
		errores.append("La memoria diaria debe reiniciarse al cambiar de fecha.")
	if str(npc.get_meta("resumen_dia_reunion_actividad", "")) != "conversar_con_vecinos":
		errores.append("La reunión debe recuperar la actividad actual si aún no hay resumen del día.")
	if str(npc.get_meta("resumen_dia_reunion_ubicacion", "")) != "castillo":
		errores.append("La reunión debe conservar la ubicación de la actividad recuperada.")


func _comprobar_destinos_rutina(npc: Creature, errores: Array[String]) -> void:
	npc.nombre_individual = "Elian"
	npc.datos["posicion_hogar_local"] = Vector2(25.0, 50.0)
	var destino_hogar: Vector2 = NPCScheduleScript._resolver_destino_rutina_local(
		npc, {}, "casa_elian", false, {}, Vector2.ZERO
	)
	if destino_hogar != Vector2(25.0, 50.0):
		errores.append("Una rutina sin actividad debe priorizar la posición local guardada del hogar.")

	var destino_edificio: Vector2 = NPCScheduleScript._resolver_destino_rutina_local(
		npc, {}, "panaderia", true, {"id": "panaderia", "pos": Vector2(-360.0, -86.0)}, Vector2.ZERO
	)
	if destino_edificio != Vector2(-360.0, -58.0):
		errores.append("El destino de un edificio debe quedar 28 px fuera de la puerta.")

	var rutina_plaza_absoluta := {"posicion_absoluta_plaza": Vector2(11.0, 22.0)}
	var destino_plaza_absoluto: Vector2 = NPCScheduleScript._resolver_destino_rutina_local(
		npc, rutina_plaza_absoluta, "plaza", true, {}, Vector2(5.0, 6.0)
	)
	if destino_plaza_absoluto != Vector2(11.0, 22.0):
		errores.append("La posición absoluta de plaza debe prevalecer sobre los desplazamientos.")

	var destino_plaza_elian: Vector2 = NPCScheduleScript._resolver_destino_rutina_local(
		npc, {}, "plaza", true, {}, Vector2(5.0, 6.0)
	)
	if destino_plaza_elian != Vector2(-67.0, 30.0):
		errores.append("La plaza debe conservar el punto estable de Elian y sumar su variación.")

	npc.nombre_individual = "Habitante sin catálogo"
	var destino_npc_adicional: Vector2 = NPCScheduleScript._resolver_destino_rutina_local(
		npc, {}, "plaza", true, {}, Vector2.ZERO
	)
	if not is_equal_approx(destino_npc_adicional.length(), 118.0):
		errores.append("Los NPC sin posición propia deben distribuirse en el perímetro de la plaza.")



func _comprobar_destinos_reales_ubicaciones(errores: Array[String]) -> void:
	var destinos_esperados := {
		"panaderia": Vector2(-360.0, -58.0),
		"forja": Vector2(-500.0, 242.0),
		"archivo_real": Vector2(-170.0, -217.0),
		"plaza": Vector2.ZERO,
		"vivienda_oeste_02": Vector2(-1000.0, -46.0)
	}
	for clave_variant in destinos_esperados:
		var clave := str(clave_variant)
		var destino: Vector2 = NPCScheduleScript.obtener_destino_local_ubicacion(clave)
		if destino != destinos_esperados[clave]:
			errores.append("El destino exterior de %s no coincide con el umbral real: %s." % [clave, str(destino)])
	var desconocido := NPCScheduleScript.obtener_destino_local_ubicacion("lugar_inexistente")
	if desconocido != Vector2.ZERO:
		errores.append("Una ubicación desconocida debe devolver un punto neutro y validarse antes de usarlo.")


func _comprobar_deteccion_ubicaciones(errores: Array[String]) -> void:
	var puerta_panaderia := Vector2(-360.0, -58.0)
	var panaderia := NPCScheduleScript.detectar_ubicacion_cercana(puerta_panaderia)
	if str(panaderia.get("clave", "")) != "panaderia":
		errores.append("La detección física no reconoce la llegada al umbral de la panadería.")
	if str(panaderia.get("tipo", "")) != "exterior_edificio":
		errores.append("La llegada a una puerta no se clasificó como ubicación exterior.")
	var panaderia_interior := NPCScheduleScript.detectar_ubicacion_cercana(
		Vector2(9000.0, 9000.0), "panaderia"
	)
	if str(panaderia_interior.get("clave", "")) != "panaderia" or str(panaderia_interior.get("tipo", "")) != "interior":
		errores.append("La detección interior debe priorizar el identificador real del edificio.")
	var plaza := NPCScheduleScript.detectar_ubicacion_cercana(Vector2.ZERO)
	if str(plaza.get("clave", "")) != "plaza":
		errores.append("La plaza no se detectó desde su área central.")

	# Bruna y Narel tienen entradas cercanas. Un pequeño cambio de posición
	# no debe hacer que la ubicación observada oscile entre ambas puertas.
	var posicion_transicion := Vector2(-917.0, -296.0)
	var deteccion_transicion := NPCScheduleScript.detectar_ubicacion_cercana(posicion_transicion)
	var deteccion_estable := NPCScheduleScript.estabilizar_deteccion_ubicacion(
		posicion_transicion, deteccion_transicion, "casa_bruna"
	)
	if str(deteccion_estable.get("clave", "")) != "casa_bruna":
		errores.append("La detección debe conservar brevemente la entrada anterior ante pequeñas oscilaciones.")
	var posicion_salida := Vector2(-900.0, -296.0)
	var deteccion_salida := NPCScheduleScript.estabilizar_deteccion_ubicacion(
		posicion_salida,
		NPCScheduleScript.detectar_ubicacion_cercana(posicion_salida),
		"casa_bruna"
	)
	if str(deteccion_salida.get("clave", "")) != "casa_narel":
		errores.append("La estabilización no debe retener una ubicación después de alejarse de su entrada.")
	var lugar_desconocido := NPCScheduleScript.detectar_ubicacion_cercana(Vector2(9000.0, 9000.0))
	if not lugar_desconocido.is_empty():
		errores.append("Una posición lejana se asignó falsamente a un lugar conocido.")


func _comprobar_ubicacion_desconocida_limpia_estado(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var zona := Node2D.new()
	add_child(zona)
	agenda._zona = zona
	npc.global_position = Vector2(-360.0, -58.0)
	agenda._actualizar_deteccion_ubicacion(npc)
	if str(npc.get_meta("ubicacion_real_clave", "")) != "panaderia":
		errores.append("La detección física debe registrar la ubicación observada válida.")

	npc.global_position = Vector2(9000.0, 9000.0)
	agenda._actualizar_deteccion_ubicacion(npc)
	if str(npc.get_meta("ubicacion_real_clave", "x")) != "":
		errores.append("Una ubicación desconocida no debe conservar el lugar anterior como ubicación actual.")
	if str(npc.get_meta("ubicacion_real_ultima_clave", "")) != "panaderia":
		errores.append("Al perder la detección debe conservarse por separado la última ubicación válida.")
	if float(npc.get_meta("ubicacion_real_confianza", 1.0)) != 0.0:
		errores.append("Una ubicación desconocida debe tener confianza cero.")
	if float(npc.get_meta("ubicacion_real_duracion_segundos", -1.0)) != 0.0:
		errores.append("La duración de estancia debe reiniciarse al perder la detección.")
	agenda._zona = null
	zona.queue_free()


 
func _comprobar_cache_destinos_ubicacion(errores: Array[String]) -> void:
	var agenda: Node = NPCScheduleScript.new()
	var zona := ZonaDestinosPrueba.new()
	agenda.set("_zona", zona)
	agenda.call("_preparar_destinos_ubicacion_tick")
	var consultas_durante_preparacion := zona.consultas
	var primer_destino: Variant = agenda.call("_obtener_destino_ubicacion_deteccion", "panaderia")
	var segundo_destino: Variant = agenda.call("_obtener_destino_ubicacion_deteccion", "panaderia")
	if primer_destino != Vector2(31.0, 47.0) or segundo_destino != primer_destino:
		errores.append("La caché de ubicación no conserva el marcador de puerta de la escena.")
	if zona.consultas != consultas_durante_preparacion:
		errores.append("La detección de ubicación volvió a consultar la escena por cada NPC.")
	zona.destinos["panaderia"] = Vector2(63.0, 79.0)
	agenda.call("_preparar_destinos_ubicacion_tick")
	var destino_siguiente_tick: Variant = agenda.call("_obtener_destino_ubicacion_deteccion", "panaderia")
	if destino_siguiente_tick != Vector2(63.0, 79.0):
		errores.append("La caché de ubicación no se renovó al comenzar el siguiente tick.")
	agenda.free()
	zona.free()


func _comprobar_reintento_social_tras_reconstruccion(errores: Array[String]) -> void:
	var npc := CreatureScene.instantiate() as Creature
	add_child(npc)
	npc.add_to_group("torres_game_npc")
	npc.set_meta("npc_objetivo_social", {"id": "visitar:bruna", "objetivo_personaje": "bruna"})
	npc.set_meta("npc_objetivo_social_ruta_fallida", true)
	npc.set_meta("npc_objetivo_social_intentos_ruta", 3)
	npc.set_meta("npc_objetivo_social_reintento_ms", Time.get_ticks_msec() + 12000)
	var sistema := NPCScheduleScript.new()
	add_child(sistema)
	sistema._reiniciar_rutas_npc_tras_reconstruccion([Vector2(64.0, 64.0)])
	if bool(npc.get_meta("npc_objetivo_social_ruta_fallida", true)):
		errores.append("Una reconstrucción de navegación no liberó el backoff del objetivo social.")
	if npc.has_meta("npc_objetivo_social_intentos_ruta") or npc.has_meta("npc_objetivo_social_reintento_ms"):
		errores.append("El objetivo social conservó intentos o temporizador de una geometría anterior.")
	if (npc.get_meta("npc_objetivo_social", {}) as Dictionary).is_empty():
		errores.append("La reconstrucción de navegación eliminó el objetivo social en vez de permitir recuperarlo.")
	npc.remove_from_group("torres_game_npc")
	npc.queue_free()
	sistema.queue_free()


func _comprobar_interaccion_panaderia(errores: Array[String]) -> void:
	if not NPCScheduleScript.debe_animar_interaccion_panaderia(true, "panaderia", true, true, true):
		errores.append("La interacción de panadería debe activarse con ambos habitantes visibles dentro del local.")
	if NPCScheduleScript.debe_animar_interaccion_panaderia(false, "panaderia", true, true, true):
		errores.append("La interacción no debe animar NPC ocultos cuando el interior está cerrado.")
	if NPCScheduleScript.debe_animar_interaccion_panaderia(true, "forja", true, true, true):
		errores.append("La interacción de panadería no debe ejecutarse dentro de otro edificio.")
	if NPCScheduleScript.debe_animar_interaccion_panaderia(true, "panaderia", true, false, true):
		errores.append("La escena de compra compartida requiere que Elian e Ivo estén en la panadería.")
	if NPCScheduleScript.debe_animar_interaccion_panaderia(true, "panaderia", true, true, false):
		errores.append("La interacción no debe animar personajes que no están visibles en la habitación.")


func _comprobar_busqueda_muebles(errores: Array[String]) -> void:
	var contenedor := Node2D.new()
	var cama := Sprite2D.new()
	cama.name = "Cama_Madera"
	var litera := Sprite2D.new()
	litera.name = "Litera_Superior"
	var asiento := Sprite2D.new()
	asiento.name = "Asiento_Plaza"
	var decoracion := Node2D.new()
	contenedor.add_child(cama)
	contenedor.add_child(decoracion)
	contenedor.add_child(litera)
	contenedor.add_child(asiento)

	var camas := NPCScheduleScript._obtener_muebles_por_tokens(contenedor, ["cama", "litera"])
	if camas.size() != 2 or camas[0] != cama or camas[1] != litera:
		errores.append("La búsqueda de muebles debe conservar el orden de hijos y todos los elementos coincidentes.")

	var asientos := NPCScheduleScript._obtener_muebles_por_tokens(contenedor, ["silla", "asiento"])
	if asientos.size() != 1 or asientos[0] != asiento:
		errores.append("La búsqueda compartida debe reconocer los tokens de silla/asiento.")
	var mesa := Sprite2D.new()
	mesa.name = "Mesa_Trabajo"
	var yunque := Sprite2D.new()
	yunque.name = "Yunque_Forja"
	contenedor.add_child(mesa)
	contenedor.add_child(yunque)
	var puestos_forja := NPCScheduleScript._obtener_muebles_por_tokens(contenedor, ["yunque", "mesa"])
	if puestos_forja.size() != 2 or puestos_forja[0] != yunque or puestos_forja[1] != mesa:
		errores.append("La prioridad de estación debe prevalecer sobre el orden visual de los muebles.")

	if not NPCScheduleScript._obtener_muebles_por_tokens(contenedor, []).is_empty():
		errores.append("Una búsqueda sin tokens no debe devolver mobiliario.")
	var puestos_ordenar := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar("ordenar_sus_espacios")
	if puestos_ordenar.is_empty() or puestos_ordenar[0] != "armario":
		errores.append("Ordenar la vivienda debe priorizar armarios y mobiliario doméstico.")
	var puestos_herramientas_hogar := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar("revisar_sus_herramientas")
	if puestos_herramientas_hogar.is_empty() or puestos_herramientas_hogar[0] != "mesa":
		errores.append("Revisar herramientas en casa debe utilizar una mesa, no el yunque de la forja.")
	var puestos_herramientas_forja := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad("revisar_herramientas")
	if puestos_herramientas_forja.is_empty() or puestos_herramientas_forja[0] != "yunque":
		errores.append("Revisar herramientas en la forja debe conservar la prioridad del yunque.")
	var puestos_cocina := NPCScheduleScript.NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar("preparar_comida")
	if puestos_cocina.is_empty() or puestos_cocina[0] != "fogon":
		errores.append("Preparar comida debe priorizar el fogón doméstico.")
	if not NPCScheduleScript._actividad_usa_puesto_de_trabajo("leer_apuntes"):
		errores.append("La lectura debe activar la interacción con un puesto de trabajo.")
	if not NPCScheduleScript._actividad_usa_puesto_de_trabajo("trabajar_en_la_forja"):
		errores.append("El trabajo debe activar la interacción con un puesto.")
	if NPCScheduleScript._actividad_usa_puesto_de_trabajo("pasear"):
		errores.append("Un paseo no debe intentar usar mobiliario de trabajo.")

	var npc_prueba := CreatureScene.instantiate() as Creature
	if is_instance_valid(npc_prueba):
		contenedor.add_child(npc_prueba)
		var mesa_cercana := Sprite2D.new()
		mesa_cercana.name = "Mesa_A"
		mesa_cercana.position = Vector2(20.0, 0.0)
		var mesa_reservada := Sprite2D.new()
		mesa_reservada.name = "Mesa_B"
		mesa_reservada.position = Vector2(80.0, 0.0)
		contenedor.add_child(mesa_cercana)
		contenedor.add_child(mesa_reservada)
		npc_prueba.set_meta("rutina_puesto_interior_mueble_posicion", mesa_reservada.position)
		var mesas: Array[Sprite2D] = [mesa_cercana, mesa_reservada]
		if NPCScheduleScript._buscar_mueble_reservado(npc_prueba, mesas) != mesa_reservada:
			errores.append("La animación debe utilizar el mueble que el NPC reservó, no el primero de la habitación.")
		npc_prueba.free()
	else:
		errores.append("No se pudo crear un NPC para probar el mueble reservado.")
	contenedor.free()

	var comedor := Node2D.new()
	var mesa_comedor := Sprite2D.new()
	mesa_comedor.name = "Mesa_Comedor"
	var silla_cercana := Sprite2D.new()
	silla_cercana.name = "Silla_Comedor"
	silla_cercana.position = Vector2(72.0, 0.0)
	var asiento_alejado := Sprite2D.new()
	asiento_alejado.name = "Asiento_Rincon"
	asiento_alejado.position = Vector2(180.0, 0.0)
	comedor.add_child(mesa_comedor)
	comedor.add_child(silla_cercana)
	comedor.add_child(asiento_alejado)
	var asientos_comedor := NPCScheduleScript._obtener_asientos_junto_a_mesa(comedor)
	if asientos_comedor.size() != 1 or asientos_comedor[0] != silla_cercana:
		errores.append("Una comida debe elegir asientos próximos a una mesa y descartar los asientos aislados.")
	if not NPCScheduleScript._es_actividad_comida("comer") or not NPCScheduleScript._es_actividad_comida("cenar"):
		errores.append("Las actividades de comida deben activar la selección de comedor.")
	if NPCScheduleScript._es_actividad_comida("comerciar"):
		errores.append("Comerciar no debe activar la búsqueda de asientos de comedor.")
	comedor.free()


func _comprobar_cancelacion_acercamiento_sin_contexto(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		errores.append("La cancelación de iniciativa requiere CreatureMovement.")
		return

	var conversaciones := NPCConversationScript.new() as Node
	add_child(conversaciones)
	npc.set_meta("dialogo_rutina_pausada", true)
	if bool(conversaciones.call("_npc_puede_conversar", npc)):
		errores.append("Un NPC que conversa con el jugador no debe ser elegido para una conversación ambiental simultánea.")
	var zona_dialogo := ZonaInteriorPrueba.new()
	add_child(zona_dialogo)
	var manager_dialogo := ZoneManagerPrueba.new()
	manager_dialogo.zona_actual = zona_dialogo
	add_child(manager_dialogo)
	conversaciones.set("_zone_manager", manager_dialogo)
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_edificio_id", "panaderia")
	var npc_historia := CreatureScene.instantiate() as Creature
	add_child(npc_historia)
	npc_historia.set_meta("rutina_en_edificio", true)
	npc_historia.set_meta("rutina_edificio_id", "panaderia")
	if bool(conversaciones.call("_npc_puede_participar_historia", npc, npc_historia)):
		errores.append("Un NPC que habla con el jugador no debe iniciar una cinemática de historia en el interior.")
	npc.set_meta("rutina_edificio_id", "castillo")
	npc.set_meta("rutina_actual", "reunion_nocturna_castillo")
	if bool(conversaciones.call("_npc_puede_participar_reunion", npc)):
		errores.append("Un NPC que habla con el jugador no debe iniciar una conversación de reunión en el castillo.")
	npc.remove_meta("dialogo_rutina_pausada")
	npc.remove_meta("rutina_en_edificio")
	npc.remove_meta("rutina_edificio_id")
	npc_historia.queue_free()
	manager_dialogo.queue_free()
	zona_dialogo.queue_free()
	conversaciones.set("_zone_manager", null)
	movimiento.establecer_ruta(PackedVector2Array([npc.global_position + Vector2(120.0, 0.0)]))
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_firma", "acercamiento_anterior")

	# Reproduce el cierre del diálogo: el movimiento temporal se reanuda
	# antes de que el sistema de conversación cancele el acercamiento.
	npc.pausar_movimiento_temporal()
	npc.reanudar_movimiento_temporal()
	conversaciones.set("_acercamiento_activo", {
		"npc": npc,
		"personaje_id": "",
		"dialogo_iniciado": false
	})
	conversaciones.call("_cancelar_acercamiento")

	if movimiento.rutina_en_ejecucion() or npc.velocity.length_squared() > 0.001:
		errores.append("La cancelación dejó activa la ruta de acercamiento sin contexto de mundo.")
	if bool(npc.get_meta("acercamiento_social_activo", false)):
		errores.append("La cancelación conservó la marca de acercamiento social.")
	if bool(npc.get_meta("rutina_en_transito", true)):
		errores.append("La cancelación conservó el estado de tránsito sin una ruta válida.")
	if str(npc.get_meta("rutina_firma", "x")) != "":
		errores.append("La cancelación conservó la firma de la rutina anterior.")
	if not (conversaciones.get("_acercamiento_activo") as Dictionary).is_empty():
		errores.append("El sistema de conversación no liberó su estado de acercamiento.")
	conversaciones.queue_free()

	# Si el NPC muere mientras su diálogo sigue abierto, el acercamiento
	# debe liberarse inmediatamente y no esperar al cierre de la ventana.
	var dialogo_abierto := DialogueOpenStub.new()
	add_child(dialogo_abierto)
	var jugador_prueba := Node2D.new()
	add_child(jugador_prueba)
	npc.is_alive = false
	conversaciones.set("_acercamiento_activo", {
		"npc": npc,
		"personaje_id": "",
		"dialogo_iniciado": true
	})
	conversaciones.call("_actualizar_acercamiento", 0.1, jugador_prueba, dialogo_abierto)
	if not (conversaciones.get("_acercamiento_activo") as Dictionary).is_empty():
		errores.append("La muerte de un NPC dejó bloqueado el acercamiento mientras el diálogo seguía abierto.")
	if bool(npc.get_meta("acercamiento_social_activo", false)):
		errores.append("La muerte de un NPC conservó la marca de acercamiento social.")
	npc.is_alive = true
	jugador_prueba.queue_free()
	dialogo_abierto.queue_free()

	# Una conversación ambiental también debe liberarse si un participante
	# desaparece mientras el jugador mantiene abierto un diálogo modal.
	var npc_secundario := CreatureScene.instantiate() as Creature
	add_child(npc_secundario)
	npc.nombre_individual = "NPC Prueba A"
	npc_secundario.nombre_individual = "NPC Prueba B"
	var nombre_principal := npc.get_nombre_visual().strip_edges().to_lower()
	var nombre_secundario := npc_secundario.get_nombre_visual().strip_edges().to_lower()
	npc.set_meta("_conversacion_ambiental_activa", true)
	npc_secundario.set_meta("_conversacion_ambiental_activa", true)
	npc.is_alive = false
	conversaciones.set("_npc_por_nombre", {
		nombre_principal: npc,
		nombre_secundario: npc_secundario
	})
	conversaciones.set("_conversacion_activa", {
		"npc_a": nombre_principal,
		"npc_b": nombre_secundario,
		"lineas": []
	})
	var jugador_modal := Node2D.new()
	add_child(jugador_modal)
	var dialogo_modal := DialogueOpenStub.new()
	add_child(dialogo_modal)
	conversaciones.call("_actualizar_conversacion", 0.1, jugador_modal, dialogo_modal)
	if not (conversaciones.get("_conversacion_activa") as Dictionary).is_empty():
		errores.append("La muerte de un participante dejó una conversación ambiental activa detrás de un diálogo modal.")
	if npc_secundario.has_meta("_conversacion_ambiental_activa"):
		errores.append("La cancelación no liberó el estado ambiental del participante superviviente.")
	npc.is_alive = true
	jugador_modal.queue_free()
	dialogo_modal.queue_free()

	# Si el gestor de zona desaparece, la conversación también debe cerrarse.
	# Es distinto de perder el reloj: este camino ocurría antes de consultar
	# la atmósfera y dejaba a ambos participantes marcados como ocupados.
	var sistema_sin_zona := NPCConversationScript.new() as Node
	add_child(sistema_sin_zona)
	sistema_sin_zona.set("_npc_por_nombre", {
		nombre_principal: npc,
		nombre_secundario: npc_secundario
	})
	npc.set_meta("_conversacion_ambiental_activa", true)
	npc_secundario.set_meta("_conversacion_ambiental_activa", true)
	sistema_sin_zona.set("_conversacion_activa", {
		"npc_a": nombre_principal,
		"npc_b": nombre_secundario,
		"lineas": []
	})
	sistema_sin_zona.call("actualizar", 0.1, jugador_modal, dialogo_modal, null)
	if not (sistema_sin_zona.get("_conversacion_activa") as Dictionary).is_empty():
		errores.append("La retirada del gestor de zona dejó una conversación ambiental activa.")
	if npc.has_meta("_conversacion_ambiental_activa") or npc_secundario.has_meta("_conversacion_ambiental_activa"):
		errores.append("La retirada del gestor de zona no liberó a los participantes.")
	sistema_sin_zona.queue_free()

	# Un participante que deja de estar presente (por entrar en un edificio,
	# ocultarse o retirarse de la escena) tampoco puede mantener la charla viva
	# detrás de un diálogo modal.
	npc.visible = false
	npc.set_meta("_conversacion_ambiental_activa", true)
	npc_secundario.set_meta("_conversacion_ambiental_activa", true)
	conversaciones.set("_conversacion_activa", {
		"npc_a": nombre_principal,
		"npc_b": nombre_secundario,
		"lineas": []
	})
	conversaciones.call("_actualizar_conversacion", 0.1, jugador_modal, dialogo_modal)
	if not (conversaciones.get("_conversacion_activa") as Dictionary).is_empty():
		errores.append("Un participante oculto mantuvo activa una conversación ambiental.")
	if npc_secundario.has_meta("_conversacion_ambiental_activa"):
		errores.append("La salida de un participante no liberó al interlocutor visible.")
	npc.visible = true

	# La retirada del reloj de mundo debe cerrar encuentros y liberar marcas
	# ambientales en vez de dejar el sistema congelado en estado activo.
	var sistema_sin_reloj := NPCConversationScript.new() as Node
	add_child(sistema_sin_reloj)
	var zona_sin_reloj := ZoneManagerPrueba.new()
	add_child(zona_sin_reloj)
	sistema_sin_reloj.set("_zone_manager", zona_sin_reloj)
	sistema_sin_reloj.set("_npc_por_nombre", {
		nombre_principal: npc,
		nombre_secundario: npc_secundario
	})
	npc.is_alive = true
	npc.set_meta("_conversacion_ambiental_activa", true)
	npc_secundario.set_meta("_conversacion_ambiental_activa", true)
	sistema_sin_reloj.set("_conversacion_activa", {
		"npc_a": nombre_principal,
		"npc_b": nombre_secundario,
		"lineas": []
	})
	var jugador_sin_reloj := Node2D.new()
	var dialogo_sin_reloj := DialogueOpenStub.new()
	add_child(jugador_sin_reloj)
	add_child(dialogo_sin_reloj)
	sistema_sin_reloj.call("actualizar", 0.1, jugador_sin_reloj, dialogo_sin_reloj, null)
	if not (sistema_sin_reloj.get("_conversacion_activa") as Dictionary).is_empty():
		errores.append("La ausencia del reloj de mundo dejó una conversación ambiental congelada.")
	if npc.has_meta("_conversacion_ambiental_activa") or npc_secundario.has_meta("_conversacion_ambiental_activa"):
		errores.append("La retirada del reloj de mundo no liberó las marcas de los participantes.")
	jugador_sin_reloj.queue_free()
	dialogo_sin_reloj.queue_free()
	sistema_sin_reloj.queue_free()
	zona_sin_reloj.queue_free()
	npc_secundario.queue_free()
	conversaciones.queue_free()



func _comprobar_retorno_a_rutina_con_contexto(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var zona := Node2D.new()
	zona.name = "ZonaPruebaRetornoRutina"
	add_child(zona)
	var zona_manager := ZoneManagerPrueba.new()
	add_child(zona_manager)
	var atmosfera := WorldAtmosphereScript.new() as WorldAtmosphere
	var modulacion := CanvasModulate.new()
	modulacion.name = "DayNightModulation"
	atmosfera.add_child(modulacion)
	atmosfera.set("_calendario_cargado", true)
	atmosfera.hora_del_dia = 10.0
	atmosfera.dia_del_anio = 0
	atmosfera.anio = 2
	atmosfera.dias_por_anio = 100
	add_child(atmosfera)

	var navegacion := NPCNavigationScript.new() as NPCNavigationSystem
	add_child(navegacion)
	var malla := AStarGrid2D.new()
	malla.region = Rect2i(Vector2i.ZERO, Vector2i(104, 68))
	malla.cell_size = Vector2(32.0, 32.0)
	malla.offset = Vector2(-1648.0, -1072.0)
	malla.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	malla.update()
	navegacion.set("_zona", zona)
	navegacion.set("_malla", malla)
	navegacion.set("_malla_lista", true)

	agenda.configurar(atmosfera, zona_manager, null, navegacion)
	agenda._zona = zona
	npc.nombre_individual = "Habitante de prueba"
	npc.global_position = Vector2.ZERO
	npc.datos = {
		"rutinas": [{
			"clave": "prueba_retomar_rutina",
			"hora_inicio": "09:00",
			"hora_fin": "17:00",
			"dias_semana": [0],
			"actividad_clave": "pasear_y_saludar",
			"ubicacion_clave": "plaza"
		}]
	}
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if movimiento == null:
		errores.append("La recuperación de rutina requiere el ejecutor CreatureMovement real.")
		return

	movimiento.establecer_ruta(PackedVector2Array([npc.global_position + Vector2(96.0, 0.0)]))
	npc.set_meta("acercamiento_social_activo", true)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("rutina_firma", "ruta_temporal_anterior")
	npc.set_meta("rutina_cambio_pendiente", "prueba_retomar_rutina|plaza|pasear_y_saludar|(0.0, 0.0)")
	npc.set_meta("rutina_cambio_inicio", -1000000)
	agenda.finalizar_acercamiento_social(npc)

	var destino_local := NPCScheduleScript._resolver_destino_rutina_local(
		npc, {"actividad_clave": "pasear_y_saludar"}, "plaza", true, {}, Vector2.ZERO
	)
	var destino_global := zona.to_global(destino_local)
	if bool(npc.get_meta("acercamiento_social_activo", false)):
		errores.append("La recuperación de rutina conservó la marca de acercamiento.")
	if str(npc.get_meta("rutina_actual", "")) != "prueba_retomar_rutina":
		errores.append("Con mundo disponible, el cierre de iniciativa no recuperó la rutina programada.")
	if str(npc.get_meta("rutina_ubicacion", "")) != "plaza":
		errores.append("La rutina recuperada no conservó su ubicación programada.")
	if not bool(npc.get_meta("rutina_en_transito", false)) or not movimiento.rutina_en_ejecucion():
		errores.append("La rutina recuperada no volvió a poner en marcha la navegación.")
	if movimiento._ruta_rutina.is_empty() or movimiento._ruta_rutina[-1].distance_to(destino_global) > 36.0:
		errores.append("La ruta recuperada no termina en el destino canónico de la rutina.")
	if str(npc.get_meta("rutina_firma", "")).begins_with("ruta_temporal"):
		errores.append("La firma temporal anterior sobrevivió a la recuperación de la rutina.")

	agenda._zona = null
	npc.remove_meta("rutina_cambio_pendiente")
	npc.remove_meta("rutina_cambio_inicio")
	npc.remove_meta("rutina_firma")
	npc.remove_meta("rutina_actual")
	npc.remove_meta("rutina_ubicacion")
	npc.remove_meta("rutina_en_transito")
	npc.remove_meta("rutina_error_firma")
	npc.datos = {}
	atmosfera.queue_free()
	navegacion.queue_free()
	zona_manager.queue_free()
	zona.queue_free()
	await get_tree().process_frame




func _comprobar_presentador_animacion(errores: Array[String]) -> void:
	var agenda := NPCScheduleScript.new() as NPCScheduleSystem
	var npc := CreatureScene.instantiate() as Creature
	add_child(agenda)
	add_child(npc)
	var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite):
		errores.append("El NPC de prueba necesita Sprite2D para validar el presentador.")
		agenda.queue_free()
		npc.queue_free()
		return

	var posicion_inicial := sprite.position
	var rotacion_inicial := sprite.rotation
	agenda._actualizar_animacion_ocio_exterior(npc)
	if npc.get_meta("animacion_ocio_exterior_activa", false) != true:
		errores.append("El presentador no inició la animación exterior.")
	if not npc.get_meta("animacion_ocio_exterior_tween", null) is Tween:
		errores.append("La animación exterior debe pertenecer a un Tween del NPC.")
	agenda._detener_animacion_ocio_exterior(npc)
	if npc.has_meta("animacion_ocio_exterior_activa"):
		errores.append("Detener la animación exterior debe limpiar su estado.")
	if sprite.position != posicion_inicial or not is_equal_approx(sprite.rotation, rotacion_inicial):
		errores.append("La animación exterior debe restaurar el transform visual original.")

	npc.set_meta("actividad_actual", "leer")
	agenda._actualizar_animacion_actividad_interior(npc)
	if npc.get_meta("animacion_actividad_interior_activa", false) != true:
		errores.append("El presentador no inició la animación de actividad interior.")
	agenda._detener_animacion_actividad_interior(npc)
	if npc.has_meta("animacion_actividad_interior_activa"):
		errores.append("Detener la animación interior debe limpiar su estado.")
	if sprite.position != posicion_inicial or not is_equal_approx(sprite.rotation, rotacion_inicial):
		errores.append("La animación interior debe restaurar el transform visual original.")
	agenda.queue_free()
	npc.queue_free()


func _comprobar_ficha_ocupacion_edificios(errores: Array[String]) -> void:
	var reino := Node2D.new()
	add_child(reino)
	# Adjuntar el script después de entrar al árbol evita ejecutar _ready()
	# de la escena completa: esta prueba sólo necesita el contrato de datos.
	reino.set_script(ReinoTorresScript)
	var bruna := CreatureScene.instantiate() as Creature
	bruna.nombre_individual = "Bruna"
	if bruna.obtener_textura_retrato_head() == null:
		errores.append("El retrato head de Bruna debe resolverse usando el nombre visible y el archivo Bruna.png.")
	bruna.datos = {
		"rutinas": [{
			"clave": "forja_manana",
			"activo": true,
			"actividad_clave": "trabajar_en_forja",
			"ubicacion_clave": "forja"
		}]
	}
	bruna.add_to_group("torres_game_npc")
	bruna.set_meta("rutina_en_edificio", true)
	bruna.set_meta("rutina_edificio_id", "forja")
	bruna.set_meta("actividad_actual", "trabajar_en_forja")
	reino.add_child(bruna)
	var info_forja: Dictionary = reino.call("obtener_info_edificio_mapa", "forja")
	var trabajadores: Array = info_forja.get("trabajadores", [])
	var dentro: Array = info_forja.get("dentro", [])
	if trabajadores.size() != 1 or str(trabajadores[0].get("nombre", "")) != "Bruna":
		errores.append("La ficha de la forja debe obtener a Bruna desde rutinas[].ubicacion_clave.")
	if dentro.size() != 1 or str(dentro[0].get("nombre", "")) != "Bruna":
		errores.append("La ficha debe incluir a Bruna cuando rutina_en_edificio/rutina_edificio_id confirman su llegada.")
	if not bool(trabajadores[0].get("trabajando", false)):
		errores.append("La presencia física y la actividad de trabajo deben marcar el retrato como activo.")

	var casa := reino.call("obtener_info_edificio_mapa", "casa_bruna") as Dictionary
	var residentes: Array = casa.get("residentes", [])
	if residentes.size() != 1 or str(residentes[0].get("nombre", "")) != "Bruna":
		errores.append("La ficha de la casa debe resolver la residencia mediante el mapa canónico de hogares.")
	bruna.remove_from_group("torres_game_npc")
	bruna.queue_free()
	reino.queue_free()
	await get_tree().process_frame


func _fail(errores: Array[String]) -> void:
	for error in errores:
		push_error("NPCScheduleContext: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_seleccion_rutina_y_copia(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var rutinas_originales: Array = [
		{
			"clave": "cerrar_panaderia",
			"hora_inicio": "09:00",
			"hora_fin": "16:00",
			"dias_semana": [0],
			"actividad_clave": "atender_panaderia",
			"ubicacion_clave": "panaderia"
		}
	]
	npc.nombre_individual = "Elian"
	npc.datos = {"rutinas": rutinas_originales}
	var resultado: Dictionary = agenda._resolver_rutina_base_y_eventos(npc, 0, 16 * 60 + 30, "elian")
	var rutinas_resueltas: Array = resultado.get("rutinas", [])
	var rutina_elegida: Dictionary = resultado.get("rutina", {})
	if str(rutina_elegida.get("clave", "")) != "cerrar_panaderia":
		errores.append("La extensión del turno de Elian debe conservar la rutina de cierre.")
	if str(rutinas_resueltas[0].get("hora_fin", "")) != "17:00":
		errores.append("La copia local del calendario de Elian debe extender el cierre hasta las 17:00.")
	if str(rutinas_originales[0].get("hora_fin", "")) != "16:00":
		errores.append("La extensión local de Elian no debe mutar el calendario original.")
	if not (resultado.get("evento_comunitario", {}) as Dictionary).is_empty():
		errores.append("Sin calendario mundial disponible no debe inventarse un evento comunitario.")
	if str(npc.get_meta("evento_comunitario_actual", "x")) != "":
		errores.append("La ausencia de evento debe limpiar la metadata de evento anterior.")


func _comprobar_reservas_puestos_interiores(
	npc_a: Creature,
	npc_b: Creature,
	errores: Array[String]
) -> void:
	var movimiento := npc_b.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		errores.append("La prueba de reservas necesita CreatureMovement.")
		return

	npc_a.global_position = Vector2.ZERO
	npc_b.global_position = Vector2(320.0, 0.0)
	var puesto := Vector2(160.0, 0.0)
	npc_b.set_meta("rutina_paseo_interior_activo", true)
	npc_b.set_meta("rutina_puesto_interior_reservado", puesto)
	movimiento.establecer_ruta(PackedVector2Array([puesto]))
	if not NPCScheduleScript.reserva_puesto_interior_vigente(npc_b):
		errores.append("Una reserva con ruta activa debe considerarse vigente.")
	if not NPCScheduleScript.puesto_interior_ocupado(npc_a, [npc_b], puesto):
		errores.append("Un puesto reservado durante el desplazamiento debe considerarse ocupado.")

	movimiento.detener_por_rutina()
	if NPCScheduleScript.reserva_puesto_interior_vigente(npc_b):
		errores.append("Una reserva sin ruta y lejos del puesto debe considerarse caducada.")
	if NPCScheduleScript.puesto_interior_ocupado(npc_a, [npc_b], puesto):
		errores.append("Una reserva caducada no debe bloquear el puesto.")
	if npc_b.has_meta("rutina_puesto_interior_reservado"):
		errores.append("La consulta de ocupación debe limpiar la reserva caducada.")

	# La presencia física sí ocupa el lugar, aunque el NPC no tenga una ruta.
	npc_b.global_position = puesto
	if not NPCScheduleScript.puesto_interior_ocupado(npc_a, [npc_b], puesto):
		errores.append("Un NPC físicamente situado en el puesto debe seguir ocupándolo.")

	# Una baja no puede dejar bloqueado un mueble compartido ni una reserva
	# que sobreviva al ciclo de vida del NPC.
	npc_b.set_meta("rutina_paseo_interior_activo", true)
	npc_b.set_meta("rutina_puesto_interior_reservado", puesto)
	npc_b.is_alive = false
	if NPCScheduleScript.reserva_puesto_interior_vigente(npc_b):
		errores.append("Un NPC fuera de servicio no debe conservar una reserva de puesto.")
	if NPCScheduleScript.puesto_interior_ocupado(npc_a, [npc_b], puesto):
		errores.append("Un NPC fuera de servicio no debe bloquear físicamente un mueble.")
	if npc_b.has_meta("rutina_puesto_interior_reservado"):
		errores.append("La comprobación de disponibilidad no limpió la reserva de un NPC fuera de servicio.")
	npc_b.is_alive = true
	npc_b.global_position = Vector2(320.0, 0.0)
	npc_b.remove_meta("rutina_paseo_interior_activo")
	npc_b.remove_meta("rutina_puesto_interior_reservado")


func _comprobar_llegada_con_interior_activo(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var zona := ZonaInteriorPrueba.new()
	add_child(zona)
	agenda._zona = zona
	agenda._marcar_npc_dentro_edificio(npc, "panaderia")
	if zona.sincronizaciones != 1:
		errores.append("Un NPC que llega a la panadería debe incorporarse al interior que el jugador ya tiene abierto.")
	agenda._marcar_npc_dentro_edificio(npc, "forja")
	if zona.sincronizaciones != 1:
		errores.append("La llegada a otro edificio no debe sincronizar la habitación que el jugador tiene abierta.")
	npc.remove_meta("rutina_en_edificio")
	npc.remove_meta("rutina_edificio_id")
	npc.visible = true
	agenda._zona = null
	zona.queue_free()


func _comprobar_interrupcion_cinematica(
	agenda: NPCScheduleSystem,
	npc: Creature,
	errores: Array[String]
) -> void:
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if not is_instance_valid(movimiento):
		errores.append("La prueba de interrupción requiere CreatureMovement.")
		return

	movimiento.establecer_ruta(PackedVector2Array([npc.global_position + Vector2(100.0, 0.0)]))
	npc.set_meta("rutina_paseo_interior_activo", true)
	npc.set_meta("rutina_puesto_interior_reservado", npc.global_position + Vector2(100.0, 0.0))
	npc.set_meta("rutina_paseo_interior_siguiente", 90)
	npc.set_meta("rutina_en_transito", true)
	npc.set_meta("cinematica_npc_activa", true)
	agenda._actualizar_rutina_interior(npc, "panaderia", 60, "trabajar")

	if movimiento.rutina_en_ejecucion() or npc.velocity.length_squared() > 0.001:
		errores.append("Una cinemática dejó activo el desplazamiento de la rutina interior.")
	if npc.has_meta("rutina_paseo_interior_activo") or bool(npc.get_meta("rutina_en_transito", true)):
		errores.append("La interrupción cinematográfica no liberó el control de locomoción.")
	if npc.has_meta("rutina_puesto_interior_reservado"):
		errores.append("La interrupción cinematográfica dejó reservado el puesto anterior.")
	if int(npc.get_meta("rutina_paseo_interior_siguiente", -1)) != 90:
		errores.append("La interrupción cinematográfica perdió el siguiente horario del paseo.")

	# La interrupción no debe consumir el próximo horario. Al terminar la
	# cinemática, la agenda debe poder reactivar el paseo desde la habitación.
	npc.remove_meta("cinematica_npc_activa")
	var zona := ZonaInteriorPrueba.new()
	zona.name = "ZonaPrueba"
	add_child(zona)
	var habitacion := Node2D.new()
	habitacion.name = "Habitacion_panaderia"
	zona.add_child(habitacion)
	npc.reparent(habitacion, true)
	agenda._zona = zona
	agenda._actualizar_rutina_interior(npc, "panaderia", 90, "trabajar")
	if not movimiento.rutina_en_ejecucion():
		errores.append("El paseo interior pendiente no se reanudó después de terminar la cinemática.")
	if not bool(npc.get_meta("rutina_paseo_interior_activo", false)) or not bool(npc.get_meta("rutina_en_transito", false)):
		errores.append("La reanudación no restauró el estado activo de la rutina interior.")
	if int(npc.get_meta("rutina_paseo_interior_siguiente", -1)) != 90:
		errores.append("La reanudación alteró el horario pendiente del paseo.")

	# Si cambia la actividad pero el NPC permanece en el mismo edificio,
	# no debe terminar el recorrido hacia el puesto de la tarea anterior.
	agenda._actualizar_rutina_interior(npc, "panaderia", 91, "dormir")
	if str(npc.get_meta("rutina_paseo_interior_actividad", "")) != "dormir":
		errores.append("El cambio de actividad no reemplazó el destino del paseo interior anterior.")
	if not movimiento.rutina_en_ejecucion() or not bool(npc.get_meta("rutina_en_transito", false)):
		errores.append("El cambio de actividad no inició una nueva ruta interior.")
	if int(npc.get_meta("rutina_paseo_interior_siguiente", -1)) != 91:
		errores.append("El cambio de actividad no actualizó el próximo intento de paseo.")

	# Una ruta que no avanza debe liberar el puesto y programar un nuevo intento.
	npc.set_meta("rutina_puesto_interior_reservado", npc.global_position + Vector2(100.0, 0.0))
	npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
	npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", Time.get_ticks_msec() - 4000)
	agenda._actualizar_rutina_interior(npc, "panaderia", 92, "dormir")
	if npc.has_meta("rutina_puesto_interior_reservado") or npc.has_meta("rutina_paseo_interior_activo"):
		errores.append("Una ruta interior estancada no liberó su reserva.")
	if movimiento.rutina_en_ejecucion():
		errores.append("Una ruta interior estancada continuó ejecutándose después del watchdog.")
	if int(npc.get_meta("rutina_paseo_interior_siguiente", -1)) != 94:
		errores.append("Una ruta interior estancada no programó el reintento con demora.")

	agenda._zona = null
	npc.reparent(self, true)
	zona.queue_free()
	npc.remove_meta("rutina_paseo_interior_siguiente")
