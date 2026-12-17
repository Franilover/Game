extends RefCounted
class_name ZoneSocialCutsceneCoordinator

## Orquesta las escenas sociales de Torres y su cola de proximidad.
## Main conserva las señales externas y delega aquí validación, prioridad y ejecución.

const ZONE_CUTSCENE_QUEUE_RULES = preload("res://scripts/world/world_cutscene_queue_rules.gd")

var _jugador: Player
var _camara: Camera2D
var _gestor_zonas: Node
var _director: Variant
var _dialogos: Node
var _conversaciones: Node
var _pendientes: Array[Dictionary] = []
var _procesando := false
var _elapsed := 0.0


func configurar(
	jugador: Player,
	camara: Camera2D,
	gestor_zonas: Node,
	director: Variant,
	dialogos: Node,
	conversaciones: Node
) -> void:
	_jugador = jugador
	_camara = camara
	_gestor_zonas = gestor_zonas
	_director = director
	_dialogos = dialogos
	_conversaciones = conversaciones


func _obtener_arbol() -> SceneTree:
	if not is_instance_valid(_jugador):
		return null
	return _jugador.get_tree()


func actualizar(delta: float) -> void:
	if _procesando and is_instance_valid(_director) and not bool(_director.call("esta_activo")):
		_procesando = false
	_elapsed += delta
	if _elapsed >= 0.25:
		_elapsed = 0.0
		if not _procesando:
			call_deferred("_procesar_cinematicas_pendientes")


func _buscar_npc_cinematica(nombre: String) -> Creature:
	var buscado := nombre.strip_edges().to_lower()
	if buscado.is_empty():
		return null
	for nodo in _obtener_arbol().get_nodes_in_group("torres_game_npc"):
		if not nodo is Creature or not is_instance_valid(nodo):
			continue
		var npc := nodo as Creature
		if npc.get_nombre_visual().strip_edges().to_lower() == buscado:
			return npc
	return null


func _distancia_cinematica_historia_valida(npc_a: Creature, npc_b: Creature) -> bool:
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b):
		return false
	if npc_a.global_position.distance_to(npc_b.global_position) <= 180.0:
		return true
	var zona: Node = _gestor_zonas.call("obtener_zona_actual") as Node if is_instance_valid(_gestor_zonas) else null
	if not is_instance_valid(zona) or not bool(zona.get("_interior_activo")):
		return false
	var edificio_actual := str(zona.get("_entrada_interior_id")).strip_edges()
	if edificio_actual.is_empty():
		return false
	for npc in [npc_a, npc_b]:
		if not bool(npc.get_meta("rutina_en_edificio", false)) or str(npc.get_meta("rutina_edificio_id", "")) != edificio_actual:
			return false
	return npc_a.global_position.distance_to(npc_b.global_position) <= 360.0


func _npc_libre_para_cinematica_historia(npc_a: Creature, npc_b: Creature) -> bool:
	if _npc_libre_para_cinematica(npc_a) and _npc_libre_para_cinematica(npc_b):
		return true
	var zona: Node = _gestor_zonas.call("obtener_zona_actual") as Node if is_instance_valid(_gestor_zonas) else null
	if not is_instance_valid(zona) or not bool(zona.get("_interior_activo")):
		return false
	var edificio_actual := str(zona.get("_entrada_interior_id")).strip_edges()
	if edificio_actual.is_empty():
		return false
	for npc in [npc_a, npc_b]:
		if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
			return false
		if not bool(npc.get_meta("rutina_en_edificio", false)) or str(npc.get_meta("rutina_edificio_id", "")) != edificio_actual:
			return false
		for meta_clave in ["rutina_en_transito", "actividad_social_activa", "acercamiento_social_activo", "conversacion_npc_bloqueada", "cinematica_npc_activa"]:
			if bool(npc.get_meta(meta_clave, false)):
				return false
		if npc.velocity.length() > 5.0:
			return false
	return true


func _npc_libre_para_cinematica(npc: Creature, permitir_actividad_social: bool = false) -> bool:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.is_visible_in_tree() or not npc.is_alive:
		return false
	if bool(npc.get_meta("rutina_en_edificio", false)):
		return false
	var actividad_social := permitir_actividad_social and bool(npc.get_meta("actividad_social_activa", false))
	if bool(npc.get_meta("acercamiento_social_activo", false)) and not actividad_social:
		return false
	if bool(npc.get_meta("conversacion_npc_bloqueada", false)) or bool(npc.get_meta("cinematica_npc_activa", false)):
		return false
	if bool(npc.get_meta("rutina_en_transito", false)) and not actividad_social:
		return false
	if not permitir_actividad_social and bool(npc.get_meta("actividad_social_activa", false)):
		return false
	return npc.velocity.length() <= 5.0


func _abortar_cinematica_narrativa(clave: String, motivo: String) -> void:
	push_warning("Main: se cancela la presentación narrativa '%s': %s" % [clave, motivo])
	if is_instance_valid(_conversaciones) and _conversaciones.has_method("finalizar_cinematica_historia"):
		_conversaciones.call("finalizar_cinematica_historia", clave, false)


func _al_cinematica_narrativa_solicitada(
	clave: String,
	nombre_a: String,
	nombre_b: String,
	posicion_global: Vector2,
	etapa: int,
	duracion: float = 12.0,
	desde_cola: bool = false
) -> void:
	if not desde_cola:
		_encolar_cinematica_proximidad("narrativa", clave, nombre_a, nombre_b, posicion_global, etapa, duracion)
		return
	if not is_instance_valid(_jugador) or not is_instance_valid(_camara):
		_abortar_cinematica_narrativa(clave, "no hay jugador o cámara disponibles")
		return
	if not is_instance_valid(_director) or bool(_director.call("esta_activo")):
		_abortar_cinematica_narrativa(clave, "el director cinematográfico no está disponible")
		return
	if is_instance_valid(_dialogos) and bool(_dialogos.call("esta_abierto")):
		_abortar_cinematica_narrativa(clave, "hay otro diálogo activo")
		return
	if not is_instance_valid(_gestor_zonas) or str(_gestor_zonas.call("obtener_tipo_actual")) != "reino_torres":
		_abortar_cinematica_narrativa(clave, "el jugador ya no está en Torres")
		return
	var npc_a := _buscar_npc_cinematica(nombre_a)
	var npc_b := _buscar_npc_cinematica(nombre_b)
	if not _npc_libre_para_cinematica_historia(npc_a, npc_b):
		_abortar_cinematica_narrativa(clave, "los participantes dejaron de estar disponibles")
		return
	if npc_a == npc_b or not _distancia_cinematica_historia_valida(npc_a, npc_b):
		_abortar_cinematica_narrativa(clave, "los participantes ya no están juntos")
		return
	var centro_real := (npc_a.global_position + npc_b.global_position) * 0.5
	if _jugador.global_position.distance_to(centro_real) > 520.0:
		_abortar_cinematica_narrativa(clave, "el jugador se alejó antes de iniciar la escena")
		return

	var escenas: Dictionary = {
		"elian_saira_hornada": {"gesto_a":"asentir","gesto_b":"saludar"},
		"bruna_darven_camino": {"gesto_a":"negar","gesto_b":"asentir"},
		"bruna_narel_evidencia": {"gesto_a":"trabajar","gesto_b":"asentir"},
		"darven_saira_avisos": {"gesto_a":"asentir","gesto_b":"saludar"},
		"elian_narel_hornada": {"gesto_a":"saludar","gesto_b":"asentir"}
	}
	var escena_variant: Variant = escenas.get(clave, {"gesto_a":"asentir","gesto_b":"asentir"})
	var escena: Dictionary = escena_variant
	var datos_dialogo_historia: Dictionary = {}
	if is_instance_valid(_conversaciones) and _conversaciones.has_method("obtener_dialogo_historia"):
		datos_dialogo_historia = _conversaciones.call("obtener_dialogo_historia", clave)
	if datos_dialogo_historia.is_empty():
		_abortar_cinematica_narrativa(clave, "no se pudo preparar el diálogo de historia")
		return
	var zoom_actual := _camara.zoom.x
	var completada := await _ejecutar_cinematica_intercambio_social(
		"relacion_%s_etapa_%d" % [clave, etapa], nombre_a, nombre_b, centro_real,
		zoom_actual * (1.08 if etapa == 1 else 1.14),
		str(escena.get("gesto_a", "asentir")), str(escena.get("gesto_b", "asentir")),
		0.75, 0.25, 0.25, 0.6,
		{"npc": nombre_a, "datos": datos_dialogo_historia}
	)
	if is_instance_valid(_conversaciones):
		_conversaciones.call("finalizar_cinematica_historia", clave, completada)
	if not completada:
		push_warning("Main: la cinemática narrativa '%s' no llegó a completarse." % clave)



## Un acontecimiento cotidiano puede recibir un breve plano de presentación.
## Sólo se muestra si el jugador está cerca y no hay otra interfaz abierta.
func _al_cinematica_acontecimiento_solicitada(
	clave: String,
	nombre_a: String,
	nombre_b: String,
	posicion_global: Vector2,
	desde_cola: bool = false
) -> void:
	if not desde_cola:
		_encolar_cinematica_proximidad("acontecimiento", clave, nombre_a, nombre_b, posicion_global)
		return
	if not is_instance_valid(_jugador) or not is_instance_valid(_camara):
		return
	if not is_instance_valid(_director) or bool(_director.call("esta_activo")):
		return
	if is_instance_valid(_dialogos) and bool(_dialogos.call("esta_abierto")):
		return
	if str(_gestor_zonas.call("obtener_tipo_actual")) != "reino_torres":
		return
	var npc_a := _buscar_npc_cinematica(nombre_a)
	var npc_b := _buscar_npc_cinematica(nombre_b)
	if not _npc_libre_para_cinematica(npc_a, true) or not _npc_libre_para_cinematica(npc_b, true):
		return
	if not desde_cola and (not bool(npc_a.get_meta("actividad_social_activa", false)) or not bool(npc_b.get_meta("actividad_social_activa", false))):
		return
	if npc_a == npc_b or npc_a.global_position.distance_to(npc_b.global_position) > 110.0:
		return
	var centro_real := (npc_a.global_position + npc_b.global_position) * 0.5
	if _jugador.global_position.distance_to(centro_real) > 320.0:
		return

	var zoom_actual := _camara.zoom.x
	await _ejecutar_cinematica_intercambio_social(
		"acontecimiento_%s" % clave, nombre_a, nombre_b, centro_real,
		zoom_actual * 1.12, "asentir", "saludar", 0.9, 0.0, 0.45, 0.6
	)


## Escenas breves que acompañan algunas conversaciones de la reunión nocturna.
## Se ejecutan dentro del salón y no interrumpen el diálogo ambiental de las burbujas.
func _al_cinematica_reunion_nocturna_solicitada(
	clave: String,
	nombre_a: String,
	nombre_b: String,
	posicion_global: Vector2,
	desde_cola: bool = false
) -> void:
	if not desde_cola:
		_encolar_cinematica_proximidad("reunion", clave, nombre_a, nombre_b, posicion_global)
		return
	if not is_instance_valid(_jugador) or not is_instance_valid(_camara):
		return
	if not is_instance_valid(_director) or bool(_director.call("esta_activo")):
		return
	if is_instance_valid(_dialogos) and bool(_dialogos.call("esta_abierto")):
		return
	if not is_instance_valid(_gestor_zonas) or str(_gestor_zonas.call("obtener_tipo_actual")) != "reino_torres":
		return
	var zona: Node = _gestor_zonas.call("obtener_zona_actual")
	if not is_instance_valid(zona) or not bool(zona.get("_interior_activo")) or str(zona.get("_entrada_interior_id")) != "castillo":
		return
	var npc_a := _buscar_npc_cinematica(nombre_a)
	var npc_b := _buscar_npc_cinematica(nombre_b)
	if not is_instance_valid(npc_a) or not is_instance_valid(npc_b) or npc_a == npc_b:
		return
	for npc in [npc_a, npc_b]:
		if not bool(npc.get_meta("rutina_en_edificio", false)) or str(npc.get_meta("rutina_edificio_id", "")) != "castillo":
			return
		if not npc.is_visible_in_tree() or not npc.is_alive:
			return
	var centro := (npc_a.global_position + npc_b.global_position) * 0.5
	if _jugador.global_position.distance_to(centro) > 520.0:
		return
	var gesto_a := "asentir"
	var gesto_b := "asentir"
	match clave:
		"noche_darven_saira_rumores":
			gesto_a = "negar"
			gesto_b = "asentir"
		"noche_mara_darven_puerta":
			gesto_a = "sorpresa"
			gesto_b = "asentir"
		"noche_ivo_elian_mesa":
			gesto_a = "asentir"
			gesto_b = "saludar"
	var zoom_actual := _camara.zoom.x
	await _ejecutar_cinematica_intercambio_social(
		"reunion_nocturna_%s" % clave, nombre_a, nombre_b, centro,
		zoom_actual * 1.12, gesto_a, gesto_b, 0.8, 0.2, 0.35, 0.65
	)


func _buscar_tercero_cinematica(nombre_a: String, nombre_b: String, centro: Vector2) -> Creature:
	var npc_a := nombre_a.strip_edges().to_lower()
	var npc_b := nombre_b.strip_edges().to_lower()
	var mejor: Creature = null
	var distancia_mejor := 115.0
	for nodo in _obtener_arbol().get_nodes_in_group("torres_game_npc"):
		if not nodo is Creature or not is_instance_valid(nodo):
			continue
		var candidato := nodo as Creature
		var nombre := candidato.get_nombre_visual().strip_edges().to_lower()
		if nombre.is_empty() or nombre == npc_a or nombre == npc_b:
			continue
		if not _npc_libre_para_cinematica(candidato):
			continue
		var distancia := candidato.global_position.distance_to(centro)
		if distancia < distancia_mejor:
			distancia_mejor = distancia
			mejor = candidato
	return mejor


func _ejecutar_cinematica_intercambio_social(
	clave: String,
	nombre_a: String,
	nombre_b: String,
	centro: Vector2,
	zoom: float,
	gesto_a: String,
	gesto_b: String,
	duracion_camara: float,
	pausa_antes: float,
	pausa_despues: float,
	duracion_gesto: float,
	dialogo_extra: Dictionary = {}
) -> bool:
	if not is_instance_valid(_director):
		return false
	var es_encuentro_trio := clave.contains("encuentro_trio_mara_ivo_nima")
	var tercero: Creature
	if es_encuentro_trio:
		tercero = _buscar_npc_cinematica("nima")
		if not is_instance_valid(tercero) or tercero.global_position.distance_to(centro) > 150.0:
			tercero = null
	else:
		tercero = _buscar_tercero_cinematica(nombre_a, nombre_b, centro)
	var usar_tercero := is_instance_valid(tercero) and (es_encuentro_trio or posmod(hash(clave + "|" + nombre_a + "|" + nombre_b), 3) == 1)
	var usar_interrupcion := posmod(hash(clave + "|" + nombre_a + "|" + nombre_b), 3) == 0
	if es_encuentro_trio and is_instance_valid(tercero):
		var npc_a_grupo := _buscar_npc_cinematica(nombre_a)
		var npc_b_grupo := _buscar_npc_cinematica(nombre_b)
		var centro_grupo := (npc_a_grupo.global_position + npc_b_grupo.global_position + tercero.global_position) / 3.0
		var secuencia_grupo := load("res://resources/cutscenes/reunion_trio.tres") as CutsceneSequence
		if is_instance_valid(secuencia_grupo):
			return await _director.call("ejecutar_recurso", secuencia_grupo, {
				"clave": clave,
				"npc_a": nombre_a,
				"npc_b": nombre_b,
				"tercero": tercero.get_nombre_visual(),
				"x": centro_grupo.x,
				"y": centro_grupo.y,
				"zoom": zoom,
				"duracion_camara": duracion_camara
			}, "planeada", dialogo_extra)
			return false
	var ruta_secuencia := "res://resources/cutscenes/intercambio_con_tercero.tres" if usar_tercero else ("res://resources/cutscenes/intercambio_interrumpido.tres" if usar_interrupcion else "res://resources/cutscenes/intercambio_social.tres")
	var invertir_turno := posmod(hash(nombre_a + "|" + nombre_b + "|" + clave), 2) == 1
	var interrumpe := nombre_a if invertir_turno else nombre_b
	var interrumpido := nombre_b if invertir_turno else nombre_a
	var secuencia := load(ruta_secuencia) as CutsceneSequence
	if not is_instance_valid(secuencia):
		push_warning("Main: no se pudo cargar la secuencia de intercambio social.")
		return false
	var centro_encuadre := centro
	if usar_tercero:
		# El tercer participante conserva la posición que tenía al capturar la escena.
		var npc_a_obj := _buscar_npc_cinematica(nombre_a)
		var npc_b_obj := _buscar_npc_cinematica(nombre_b)
		centro_encuadre = (npc_a_obj.global_position + npc_b_obj.global_position + tercero.global_position) / 3.0
	var parametros := {
		"clave": clave,
		"npc_a": nombre_a,
		"npc_b": nombre_b,
		"interrumpe": interrumpe,
		"interrumpido": interrumpido,
		"x": centro_encuadre.x,
		"y": centro_encuadre.y,
		"zoom": zoom,
		"gesto_a": gesto_a,
		"gesto_b": gesto_b,
		"duracion_camara": duracion_camara,
		"pausa_antes": pausa_antes,
		"pausa_despues": pausa_despues,
		"duracion_gesto": duracion_gesto
	}
	if usar_tercero:
		parametros["tercero"] = tercero.get_nombre_visual()
	return await _director.call("ejecutar_recurso", secuencia, parametros, "planeada", dialogo_extra)

## Las señales cinematográficas no se descartan por estar el jugador lejos,
## ocupado en otra escena o entrando a un interior. Se conservan hasta que
## el jugador llega al lugar y los participantes siguen disponibles.
func _prioridad_cinematica(tipo: String) -> int:
	return ZONE_CUTSCENE_QUEUE_RULES.obtener_prioridad(tipo)


func _caducidad_cinematica_ms(tipo: String) -> int:
	return ZONE_CUTSCENE_QUEUE_RULES.obtener_caducidad_ms(tipo)


func _encolar_cinematica_proximidad(
	tipo: String,
	clave: String,
	nombre_a: String,
	nombre_b: String,
	posicion_global: Vector2,
	etapa: int = 0,
	duracion: float = 12.0
) -> void:
	var clave_pendiente := ZONE_CUTSCENE_QUEUE_RULES.crear_id_pendiente(
		tipo, clave, nombre_a, nombre_b, etapa
	)
	if ZONE_CUTSCENE_QUEUE_RULES.contiene_id(_pendientes, clave_pendiente):
		return
	var creada_ms := Time.get_ticks_msec()
	_pendientes.append(ZONE_CUTSCENE_QUEUE_RULES.crear_pendiente(
		clave_pendiente, tipo, clave, nombre_a, nombre_b,
		posicion_global, etapa, duracion, creada_ms
	))
	# La cola descarta primero la escena opcional menos prioritaria y más antigua.
	while _pendientes.size() > ZONE_CUTSCENE_QUEUE_RULES.LIMITE_PENDIENTES:
		var indice_descartar := ZONE_CUTSCENE_QUEUE_RULES.obtener_indice_descartar(
			_pendientes
		)
		if indice_descartar < 0:
			break
		_pendientes.remove_at(indice_descartar)


func _procesar_pendientes() -> void:
	if _procesando or _pendientes.is_empty():
		return
	if not is_instance_valid(_jugador) or not is_instance_valid(_camara):
		return
	if not is_instance_valid(_director) or bool(_director.call("esta_activo")):
		return
	if is_instance_valid(_dialogos) and bool(_dialogos.call("esta_abierto")):
		return
	if not is_instance_valid(_gestor_zonas) or str(_gestor_zonas.call("obtener_tipo_actual")) != "reino_torres":
		return

	var ahora_ms := Time.get_ticks_msec()
	var mejor_indice := -1
	var mejor_puntuacion := -INF
	var momento_mejor := 2147483647

	# Recorremos de atrás hacia delante para poder limpiar entradas sin alterar
	# los índices que todavía quedan por revisar.
	for indice in range(_pendientes.size() - 1, -1, -1):
		var pendiente: Dictionary = _pendientes[indice]
		var tipo := str(pendiente.get("tipo", ""))
		var creada_ms := int(pendiente.get("creada_ms", ahora_ms))
		var caducidad_ms := _caducidad_cinematica_ms(tipo)
		if tipo != "narrativa" and (caducidad_ms <= 0 or ahora_ms - creada_ms > caducidad_ms):
			_pendientes.remove_at(indice)
			continue

		var nombre_a := str(pendiente.get("npc_a", ""))
		var nombre_b := str(pendiente.get("npc_b", ""))
		var clave := str(pendiente.get("clave", ""))
		var posicion: Vector2 = pendiente.get("posicion", Vector2.ZERO)
		var npc_a := _buscar_npc_cinematica(nombre_a)
		var npc_b := _buscar_npc_cinematica(nombre_b)
		if not is_instance_valid(npc_a) or not is_instance_valid(npc_b) or npc_a == npc_b:
			_pendientes.remove_at(indice)
			if tipo == "narrativa":
				_abortar_cinematica_narrativa(clave, "uno de los participantes ya no existe")
			continue

		var centro_actual := (npc_a.global_position + npc_b.global_position) * 0.5
		# Las escenas opcionales caducan si el acontecimiento ya pasó; las
		# narrativas siguen a sus participantes para que el jugador no las pierda.
		if centro_actual.distance_to(posicion) > 240.0:
			if tipo == "narrativa":
				posicion = centro_actual
				pendiente["posicion"] = centro_actual
				_pendientes[indice] = pendiente
			else:
				_pendientes.remove_at(indice)
				continue

		var distancia_activacion := 0.0
		match tipo:
			"narrativa":
				if not _npc_libre_para_cinematica_historia(npc_a, npc_b):
					continue
				if not _distancia_cinematica_historia_valida(npc_a, npc_b):
					continue
				distancia_activacion = 520.0
			"acontecimiento":
				if not _npc_libre_para_cinematica(npc_a, true) or not _npc_libre_para_cinematica(npc_b, true):
					continue
				if npc_a.global_position.distance_to(npc_b.global_position) > 110.0:
					continue
				distancia_activacion = 320.0
			"reunion":
				var zona: Node = _gestor_zonas.call("obtener_zona_actual")
				if not is_instance_valid(zona) or not bool(zona.get("_interior_activo")) or str(zona.get("_entrada_interior_id")) != "castillo":
					continue
				var participantes_validos := true
				for npc in [npc_a, npc_b]:
					if not bool(npc.get_meta("rutina_en_edificio", false)) or str(npc.get_meta("rutina_edificio_id", "")) != "castillo" or not npc.is_visible_in_tree() or not npc.is_alive:
						participantes_validos = false
						break
				if not participantes_validos:
					continue
				distancia_activacion = 520.0
			_:
				_pendientes.remove_at(indice)
				continue

		var distancia_jugador := _jugador.global_position.distance_to(posicion)
		if distancia_jugador > distancia_activacion:
			continue

		# La prioridad evita que una escena cotidiana tape una secuencia narrativa
		# importante. La distancia desempata para mostrar lo que sucede cerca.
		var puntuacion := ZONE_CUTSCENE_QUEUE_RULES.calcular_puntuacion(pendiente, distancia_jugador)
		if (
			puntuacion > mejor_puntuacion
			or (is_equal_approx(puntuacion, mejor_puntuacion) and creada_ms < momento_mejor)
		):
			mejor_puntuacion = puntuacion
			momento_mejor = creada_ms
			mejor_indice = indice

	if mejor_indice < 0:
		return

	var pendiente_elegida: Dictionary = _pendientes[mejor_indice]
	_pendientes.remove_at(mejor_indice)
	var tipo_elegido := str(pendiente_elegida.get("tipo", ""))
	var clave_elegida := str(pendiente_elegida.get("clave", ""))
	var nombre_a_elegido := str(pendiente_elegida.get("npc_a", ""))
	var nombre_b_elegido := str(pendiente_elegida.get("npc_b", ""))
	var posicion_elegida: Vector2 = pendiente_elegida.get("posicion", Vector2.ZERO)
	_procesando = true
	match tipo_elegido:
		"narrativa":
			await _al_cinematica_narrativa_solicitada(
				clave_elegida, nombre_a_elegido, nombre_b_elegido, posicion_elegida,
				int(pendiente_elegida.get("etapa", 0)),
				float(pendiente_elegida.get("duracion", 12.0)),
				true
			)
		"acontecimiento":
			await _al_cinematica_acontecimiento_solicitada(
				clave_elegida, nombre_a_elegido, nombre_b_elegido, posicion_elegida, true
			)
		"reunion":
			await _al_cinematica_reunion_nocturna_solicitada(
				clave_elegida, nombre_a_elegido, nombre_b_elegido, posicion_elegida, true
			)
	_procesando = false