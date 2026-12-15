extends Node2D
class_name AbismoExpedition

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ROOM_HALF_SIZE := Vector2(250.0, 180.0)
const GATE_DISTANCE := 260.0
const PLAYER_GATE_RADIUS := 64.0
const ANOMALY_RADIUS := 180.0
const CREATURE_SCENE: PackedScene = preload("res://scenes/creatures/creature.tscn")

const MEJORAS: Array[Dictionary] = [
	{"id": "manto", "nombre": "Manto de Eterium", "descripcion": "Reduce un 25 % el daño de las anomalías."},
	{"id": "eco", "nombre": "Eco de recuperación", "descripcion": "Recupera 4 de reserva al superar cada sala."},
	{"id": "fortuna", "nombre": "Resonancia favorable", "descripcion": "Obtiene 1 fragmento adicional por recompensa."}
]

var _rng := RandomNumberGenerator.new()
var _salas: Array[Dictionary] = []
var _indice_sala: Dictionary = {}
var _sala_actual_id := "entrada"
var _jugador: Player
var _estado_run: Dictionary = {}
var _resolviendo := false
var _mensaje_temporal := ""
var _panel: PanelContainer
var _detalle: Label
var _acciones: VBoxContainer
var _mapa_label: Label
var _guardian: Node2D
var _guardian_dano_tiempo := 0.0
var _enemigos: Array[Creature] = []
var _trampa_tiempo := 0.0
var _trampa_activa := false
var _fragmentos_sala: Array[Area2D] = []


func _enter_tree() -> void:
	var estado: Variant = GameState.world_state.flags.get("expedicion_abismo_estado", {})
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	if estado is Dictionary and is_instance_valid(generador):
		var semilla := int((estado as Dictionary).get("semilla", 0))
		if semilla != 0:
			generador.map_seed = semilla
			generador.usar_semilla_fija = true


func _ready() -> void:
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	var semilla := generador.map_seed if is_instance_valid(generador) else 1
	_rng.seed = semilla if semilla != 0 else 1
	_jugador = get_tree().get_first_node_in_group("player") as Player
	_estado_run = (GameState.world_state.flags.get("expedicion_abismo_estado", {}) as Dictionary).duplicate(true)
	_construir_ruta()
	_dibujar_ruta()
	_crear_interfaz()
	_guardar_progreso_run()
	_entrar_sala("entrada", false)


func _process(delta: float) -> void:
	_actualizar_guardian(delta)
	_actualizar_encuentro()
	_actualizar_trampas(delta)
	_actualizar_fragmentos()
	if _resolviendo or _salas.is_empty():
		return
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Player
	if not is_instance_valid(_jugador):
		return
	var sala := _obtener_sala(_sala_actual_id)
	if sala.is_empty() or not bool(sala.get("resuelta", false)):
		return
	var salidas: Array = sala.get("salidas", [])
	for destino_variant in salidas:
		var destino := str(destino_variant)
		var posicion_puerta := _obtener_posicion_puerta(_sala_actual_id, destino)
		if _jugador.global_position.distance_to(posicion_puerta) <= PLAYER_GATE_RADIUS:
			_entrar_sala(destino, true)
			return


func obtener_spawn_inicial() -> Vector2:
	return Vector2(512.0, 512.0)


func _construir_ruta() -> void:
	var desafios_iniciales := ["combate", "emboscada", "nido", "trampa", "mecanismo", "sello", "altar", "anomalia"]
	var tipo_superior: String = desafios_iniciales[_rng.randi_range(0, desafios_iniciales.size() - 1)]
	var desafios_inferiores := desafios_iniciales.duplicate()
	desafios_inferiores.erase(tipo_superior)
	var tipo_inferior: String = desafios_inferiores[_rng.randi_range(0, desafios_inferiores.size() - 1)]
	var tipo_tesoro := "tesoro" if _rng.randi_range(0, 1) == 0 else "descanso"
	var tipo_descanso := "descanso" if tipo_tesoro == "tesoro" else "tesoro"
	var desafios_finales := ["combate", "emboscada", "nido", "trampa", "mecanismo", "sello", "altar", "anomalia"]
	var tipo_superior_final: String = desafios_finales[_rng.randi_range(0, desafios_finales.size() - 1)]
	var desafios_finales_inferiores := desafios_finales.duplicate()
	desafios_finales_inferiores.erase(tipo_superior_final)
	var tipo_inferior_final: String = desafios_finales_inferiores[_rng.randi_range(0, desafios_finales_inferiores.size() - 1)]

	_salas = [
		{"id": "entrada", "tipo": "entrada", "posicion": Vector2(512, 512), "salidas": ["rama_a", "rama_b"], "resuelta": true},
		{"id": "rama_a", "tipo": tipo_superior, "posicion": Vector2(1400, 160), "salidas": ["tesoro", "reposo"], "resuelta": false},
		{"id": "rama_b", "tipo": tipo_inferior, "posicion": Vector2(1400, 864), "salidas": ["tesoro", "reposo"], "resuelta": false},
		{"id": "tesoro", "tipo": tipo_tesoro, "posicion": Vector2(2288, 160), "salidas": ["comerciante"], "resuelta": false},
		{"id": "reposo", "tipo": tipo_descanso, "posicion": Vector2(2288, 864), "salidas": ["comerciante"], "resuelta": false},
		{"id": "comerciante", "tipo": "comerciante", "posicion": Vector2(3176, 512), "salidas": ["rama_c", "rama_d"], "resuelta": false},
		{"id": "rama_c", "tipo": tipo_superior_final, "posicion": Vector2(4064, 160), "salidas": ["jefe"], "resuelta": false},
		{"id": "rama_d", "tipo": tipo_inferior_final, "posicion": Vector2(4064, 864), "salidas": ["jefe"], "resuelta": false},
		{"id": "jefe", "tipo": "jefe", "posicion": Vector2(4952, 512), "salidas": ["extraccion"], "resuelta": false},
		{"id": "extraccion", "tipo": "extraccion", "posicion": Vector2(5840, 512), "salidas": [], "resuelta": false}
	]
	_indice_sala.clear()
	for i in range(_salas.size()):
		_indice_sala[str(_salas[i].get("id", ""))] = i
		_configurar_desafio_sala(_salas[i])
	_estado_run["ruta"] = _serializar_ruta()
	_estado_run["salas_visitadas"] = ["entrada"]
	_estado_run["fragmentos"] = int(_estado_run.get("fragmentos", 0))
	_estado_run["mejoras"] = _estado_run.get("mejoras", []) if _estado_run.get("mejoras", []) is Array else []


func _configurar_desafio_sala(sala: Dictionary) -> void:
	var tipo := str(sala.get("tipo", ""))
	if tipo == "mecanismo":
		sala["palancas"] = [false, false]
		sala["progreso"] = 0
	elif tipo in ["combate", "emboscada", "nido"]:
		sala["encuentro"] = tipo
		sala["limpio"] = false
	elif tipo == "trampa":
		sala["trampa_superada"] = false
	elif tipo == "sello":
		var inicio := "eterium" if _rng.randi_range(0, 1) == 0 else "garin"
		var opuesto := "garin" if inicio == "eterium" else "eterium"
		sala["secuencia"] = [inicio, opuesto, inicio]
		sala["progreso"] = 0
	elif tipo == "anomalia":
		sala["patron"] = "fractura" if _rng.randi_range(0, 1) == 0 else "pulso"
		sala["progreso"] = 0


func _dibujar_elemento_sala(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	match str(sala.get("tipo", "")):
		"combate", "emboscada", "nido":
			_dibujar_arena_combate(centro, str(sala.get("tipo", "")))
		"trampa":
			_dibujar_suelo_trampa(centro)
		"mecanismo":
			_dibujar_mueble(centro + Vector2(0, -92), Vector2(92, 42), Color(0.30, 0.23, 0.17), Color(0.62, 0.46, 0.27))
			_dibujar_caja(centro + Vector2(0, 112), Color(0.43, 0.29, 0.17))
			_dibujar_palanca(centro + Vector2(-118, 76), false)
			_dibujar_palanca(centro + Vector2(118, 76), false)
			for desplazamiento in [Vector2(-112, -62), Vector2(112, -62), Vector2(-112, 62), Vector2(112, 62)]:
				var pilar := Polygon2D.new()
				pilar.position = centro + desplazamiento
				pilar.polygon = PackedVector2Array([Vector2(0, -28), Vector2(24, 0), Vector2(0, 28), Vector2(-24, 0)])
				pilar.color = Color(0.25, 0.43, 0.55, 0.95)
				pilar.z_index = -4
				add_child(pilar)
			_dibujar_linea_elemento(centro + Vector2(-112, 0), centro + Vector2(112, 0), Color(0.34, 0.68, 0.78, 0.9), 5.0)
			_dibujar_linea_elemento(centro + Vector2(0, -62), centro + Vector2(0, 62), Color(0.34, 0.68, 0.78, 0.9), 5.0)
			_dibujar_rombo_elemento(centro, 22.0, Color(0.68, 0.84, 0.9, 0.95))
		"sello":
			for radio in [48.0, 78.0, 108.0]:
				_dibujar_circulo_elemento(centro, radio, Color(0.45, 0.56, 0.82, 0.75), 4.0)
			for i in range(3):
				var angulo := TAU * float(i) / 3.0 - PI * 0.5
				_dibujar_rombo_elemento(centro + Vector2(cos(angulo), sin(angulo)) * 88.0, 18.0, Color(0.72, 0.78, 0.98, 0.95))
		"altar":
			var base := Polygon2D.new()
			base.position = centro + Vector2(0, 48)
			base.polygon = PackedVector2Array([Vector2(-92, 28), Vector2(92, 28), Vector2(66, -18), Vector2(-66, -18)])
			base.color = Color(0.20, 0.24, 0.31, 0.98)
			base.z_index = -4
			add_child(base)
			var columna := Polygon2D.new()
			columna.position = centro + Vector2(0, 4)
			columna.polygon = PackedVector2Array([Vector2(-34, 32), Vector2(34, 32), Vector2(22, -40), Vector2(-22, -40)])
			columna.color = Color(0.34, 0.39, 0.49, 0.98)
			columna.z_index = -3
			add_child(columna)
			_dibujar_rombo_elemento(centro + Vector2(0, -54), 30.0, Color(0.56, 0.78, 0.98, 0.98))
		"tesoro":
			_dibujar_caja(centro, Color(0.56, 0.39, 0.18))
		"descanso":
			_dibujar_mueble(centro, Vector2(104, 52), Color(0.26, 0.30, 0.38), Color(0.72, 0.72, 0.76))
		"comerciante":
			_dibujar_mueble(centro + Vector2(0, 42), Vector2(138, 54), Color(0.34, 0.25, 0.17), Color(0.68, 0.51, 0.30))
		"extraccion":
			_dibujar_circulo_elemento(centro, 74.0, Color(0.48, 0.76, 0.92, 0.95), 9.0)
		"anomalia":
			_dibujar_circulo_elemento(centro, 58.0, Color(0.44, 0.68, 0.91, 0.9), 7.0)
			_dibujar_circulo_elemento(centro, 104.0, Color(0.30, 0.48, 0.72, 0.65), 4.0)
			_dibujar_linea_elemento(centro + Vector2(-126, -92), centro + Vector2(-34, -18), Color(0.48, 0.68, 0.9, 0.85), 6.0)
			_dibujar_linea_elemento(centro + Vector2(24, 18), centro + Vector2(126, 94), Color(0.48, 0.68, 0.9, 0.85), 6.0)


func _dibujar_arena_combate(centro: Vector2, tipo: String) -> void:
	for desplazamiento in [Vector2(-172, -108), Vector2(172, -108), Vector2(-172, 108), Vector2(172, 108)]:
		_dibujar_mueble(centro + desplazamiento, Vector2(52, 42), Color(0.22, 0.24, 0.29), Color(0.38, 0.43, 0.52))
	if tipo == "nido":
		_dibujar_circulo_elemento(centro, 52.0, Color(0.48, 0.32, 0.28, 0.9), 8.0)
		_dibujar_rombo_elemento(centro, 26.0, Color(0.78, 0.43, 0.31, 0.95))
	elif tipo == "emboscada":
		for desplazamiento in [Vector2(-150, 0), Vector2(150, 0), Vector2(0, -112), Vector2(0, 112)]:
			_dibujar_rombo_elemento(centro + desplazamiento, 16.0, Color(0.76, 0.42, 0.34, 0.9))
	else:
		_dibujar_circulo_elemento(centro, 34.0, Color(0.47, 0.61, 0.78, 0.8), 5.0)


func _dibujar_suelo_trampa(centro: Vector2) -> void:
	for fila in range(3):
		for columna in range(5):
			var posicion := centro + Vector2(-160.0 + float(columna) * 80.0, -80.0 + float(fila) * 80.0)
			_dibujar_rombo_elemento(posicion, 18.0, Color(0.58, 0.39, 0.34, 0.8))
			_dibujar_circulo_elemento(posicion, 25.0, Color(0.54, 0.34, 0.31, 0.55), 3.0)


func _dibujar_mueble(centro: Vector2, tamano: Vector2, madera: Color, detalle: Color) -> void:
	var cuerpo := Polygon2D.new()
	cuerpo.position = centro
	cuerpo.polygon = PackedVector2Array([Vector2(-tamano.x * 0.5, -tamano.y * 0.5), Vector2(tamano.x * 0.5, -tamano.y * 0.5), Vector2(tamano.x * 0.5, tamano.y * 0.5), Vector2(-tamano.x * 0.5, tamano.y * 0.5)])
	cuerpo.color = madera
	cuerpo.z_index = -2
	add_child(cuerpo)
	var tapa := Polygon2D.new()
	tapa.position = centro + Vector2(0, -tamano.y * 0.18)
	tapa.polygon = PackedVector2Array([Vector2(-tamano.x * 0.43, -tamano.y * 0.24), Vector2(tamano.x * 0.43, -tamano.y * 0.24), Vector2(tamano.x * 0.5, tamano.y * 0.24), Vector2(-tamano.x * 0.5, tamano.y * 0.24)])
	tapa.color = detalle
	tapa.z_index = -1
	add_child(tapa)


func _dibujar_caja(centro: Vector2, color: Color) -> void:
	_dibujar_mueble(centro, Vector2(64, 48), color, color.lightened(0.25))
	_dibujar_linea_elemento(centro + Vector2(-28, -4), centro + Vector2(28, -4), Color(0.16, 0.13, 0.11), 5.0)
	_dibujar_linea_elemento(centro, centro + Vector2(0, 20), Color(0.16, 0.13, 0.11), 4.0)


func _dibujar_palanca(centro: Vector2, activa: bool) -> void:
	_dibujar_mueble(centro + Vector2(0, 18), Vector2(44, 28), Color(0.24, 0.28, 0.34), Color(0.48, 0.53, 0.61))
	var brazo := Line2D.new()
	brazo.points = PackedVector2Array([centro + Vector2(0, 8), centro + Vector2(0, -28 if activa else -8)])
	brazo.width = 9.0
	brazo.default_color = Color(0.85, 0.72, 0.43) if activa else Color(0.62, 0.66, 0.72)
	brazo.z_index = -1
	add_child(brazo)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo():
		_interactuar_objeto_cercano()
		get_viewport().set_input_as_handled()


func _interactuar_objeto_cercano() -> void:
	if not is_instance_valid(_jugador) or _resolviendo:
		return
	var sala := _obtener_sala(_sala_actual_id)
	var tipo := str(sala.get("tipo", ""))
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	if bool(sala.get("resuelta", false)):
		if tipo == "extraccion":
			_extraer()
		return
	if tipo == "mecanismo":
		var palancas: Array = sala.get("palancas", [false, false])
		var p0 := centro + Vector2(-118, 76)
		var p1 := centro + Vector2(118, 76)
		var d0 := _jugador.global_position.distance_to(p0)
		var d1 := _jugador.global_position.distance_to(p1)
		var indice := 0 if d0 <= d1 else 1
		if minf(d0, d1) > 76.0 or bool(palancas[indice]):
			return
		palancas[indice] = true
		sala["palancas"] = palancas
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		_dibujar_palanca(p0 if indice == 0 else p1, true)
		if not is_instance_valid(_guardian):
			_invocar_guardian(centro + Vector2(0, -118))
		if bool(palancas[0]) and bool(palancas[1]):
			if is_instance_valid(_guardian):
				_guardian.queue_free()
				_guardian = null
			_completar_sala(4)
		_guardar_progreso_run()
		return
	if _jugador.global_position.distance_to(centro) > 96.0:
		return
	match tipo:
		"tesoro": _abrir_reserva()
		"descanso": _descansar()
		"altar":
			_jugador.heal(24)
			_jugador.eterium.restaurar(8)
			_crear_fragmento(centro + Vector2(48, 0), 2)
			_completar_sala(0)
		"comerciante": _comprar_mejora()
		"extraccion": _extraer()
		"evento": _resolver_evento_fragmentos()
		"anomalia": _ejecutar_anomalia(3, 8, 3, str(sala.get("patron", "pulso")))


func _invocar_guardian(posicion: Vector2) -> void:
	_guardian = Node2D.new()
	_guardian.name = "CriaturaCentinela"
	_guardian.position = posicion
	_guardian.z_index = 3
	add_child(_guardian)
	var cuerpo := Polygon2D.new()
	cuerpo.polygon = PackedVector2Array([Vector2(-24, -18), Vector2(-12, -34), Vector2(14, -32), Vector2(28, -8), Vector2(20, 22), Vector2(-18, 26), Vector2(-30, 2)])
	cuerpo.color = Color(0.24, 0.31, 0.42)
	_guardian.add_child(cuerpo)
	for x in [-9.0, 10.0]:
		var ojo := Polygon2D.new()
		ojo.position = Vector2(x, -9)
		ojo.polygon = PackedVector2Array([Vector2(-5, -4), Vector2(5, -4), Vector2(5, 4), Vector2(-5, 4)])
		ojo.color = Color(0.86, 0.38, 0.32)
		_guardian.add_child(ojo)


func _actualizar_guardian(delta: float) -> void:
	if not is_instance_valid(_guardian) or not is_instance_valid(_jugador):
		return
	var direccion := _guardian.global_position.direction_to(_jugador.global_position)
	_guardian.global_position += direccion * 72.0 * delta
	_guardian_dano_tiempo = maxf(0.0, _guardian_dano_tiempo - delta)
	if _guardian.global_position.distance_to(_jugador.global_position) < 42.0 and _guardian_dano_tiempo <= 0.0:
		_jugador.take_damage(5, "criatura centinela")
		_guardian_dano_tiempo = 1.2


func _dibujar_linea_elemento(inicio: Vector2, fin: Vector2, color: Color, grosor: float) -> void:
	var linea := Line2D.new()
	linea.points = PackedVector2Array([inicio, fin])
	linea.default_color = color
	linea.width = grosor
	linea.z_index = -4
	add_child(linea)


func _dibujar_circulo_elemento(centro: Vector2, radio: float, color: Color, grosor: float) -> void:
	var linea := Line2D.new()
	var puntos := PackedVector2Array()
	for i in range(49):
		var angulo := TAU * float(i) / 48.0
		puntos.append(centro + Vector2(cos(angulo), sin(angulo)) * radio)
	linea.points = puntos
	linea.width = grosor
	linea.default_color = color
	linea.z_index = -4
	add_child(linea)


func _dibujar_rombo_elemento(centro: Vector2, radio: float, color: Color) -> void:
	var rombo := Polygon2D.new()
	rombo.position = centro
	rombo.polygon = PackedVector2Array([Vector2(0, -radio), Vector2(radio * 0.7, 0), Vector2(0, radio), Vector2(-radio * 0.7, 0)])
	rombo.color = color
	rombo.z_index = -3
	add_child(rombo)


func _mostrar_mecanismo() -> void:
	pass

func _mostrar_sello() -> void:
	pass

func _mostrar_altar() -> void:
	pass

func _combinar_detalle(_detalle_texto: String) -> String:
	return ""

func _dibujar_ruta() -> void:
	for sala in _salas:
		var origen := str(sala.get("id", ""))
		for destino_variant in sala.get("salidas", []):
			var destino := str(destino_variant)
			var linea := Line2D.new()
			linea.name = "Ruta_%s_%s" % [origen, destino]
			linea.width = 150.0
			linea.default_color = Color(0.12, 0.16, 0.22, 0.88)
			linea.z_index = -20
			linea.points = PackedVector2Array([
				sala.get("posicion", Vector2.ZERO),
				_obtener_sala(destino).get("posicion", Vector2.ZERO)
			])
			add_child(linea)

	for sala in _salas:
		_dibujar_sala(sala)


func _dibujar_sala(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var fondo := Polygon2D.new()
	fondo.name = "Sala_%s" % str(sala.get("id", ""))
	fondo.position = centro
	fondo.polygon = PackedVector2Array([
		Vector2(-ROOM_HALF_SIZE.x, -ROOM_HALF_SIZE.y),
		Vector2(ROOM_HALF_SIZE.x, -ROOM_HALF_SIZE.y),
		Vector2(ROOM_HALF_SIZE.x, ROOM_HALF_SIZE.y),
		Vector2(-ROOM_HALF_SIZE.x, ROOM_HALF_SIZE.y)
	])
	fondo.color = Color(0.045, 0.055, 0.075, 0.78)
	fondo.z_index = -10
	add_child(fondo)

	var borde := Line2D.new()
	borde.position = centro
	borde.width = 8.0
	borde.default_color = Color(0.38, 0.48, 0.62, 0.9)
	borde.closed = true
	borde.points = fondo.polygon
	borde.z_index = -9
	add_child(borde)

	var nombre := Label.new()
	nombre.position = centro + Vector2(-ROOM_HALF_SIZE.x + 22.0, -ROOM_HALF_SIZE.y + 16.0)
	nombre.text = _nombre_tipo(str(sala.get("tipo", ""))).to_upper()
	nombre.add_theme_font_size_override("font_size", 18)
	nombre.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	nombre.z_index = -8
	add_child(nombre)

	for destino_variant in sala.get("salidas", []):
		var destino := str(destino_variant)
		var puerta := _obtener_posicion_puerta(str(sala.get("id", "")), destino)
		var marca := Polygon2D.new()
		marca.position = puerta
		marca.polygon = PackedVector2Array([
			Vector2(0, -22), Vector2(18, 0), Vector2(0, 22), Vector2(-18, 0)
		])
		marca.color = Color(0.58, 0.72, 0.9, 0.95)
		marca.z_index = -7
		add_child(marca)

	_dibujar_elemento_sala(sala)


func _crear_interfaz() -> void:
	# Sin panel flotante: la sala comunica el progreso mediante objetos y animaciones.
	pass

func _actualizar_interfaz() -> void:
	pass

func _texto_estado_ruta(_sala: Dictionary) -> String:
	return ""

func _agregar_boton(_texto: String, _accion: Callable, _deshabilitado: bool = false) -> void:
	pass

func _entrar_sala(id: String, mover_jugador: bool) -> void:
	_mensaje_temporal = ""
	var sala := _obtener_sala(id)
	if sala.is_empty():
		return
	_sala_actual_id = id
	if mover_jugador and is_instance_valid(_jugador):
		var origen := _obtener_sala_previa(id)
		var destino: Vector2 = sala.get("posicion", Vector2.ZERO)
		var direccion := (destino - origen).normalized()
		_jugador.global_position = destino - direccion * (GATE_DISTANCE - 50.0)
		_jugador.velocity = Vector2.ZERO
	var visitadas: Array = _estado_run.get("salas_visitadas", [])
	if not visitadas.has(id):
		visitadas.append(id)
	_estado_run["salas_visitadas"] = visitadas
	_guardar_progreso_run()
	_actualizar_interfaz()
	if bool(sala.get("resuelta", false)):
		return
	match str(sala.get("tipo", "")):
		"entrada":
			_completar_sala(0)
		"combate":
			_iniciar_encuentro(2, 18, ["Flaxis", "Waarin"])
		"emboscada":
			_iniciar_encuentro(3, 13, ["Zlish", "Flaxis", "Waarin"])
		"nido":
			_iniciar_encuentro(4, 11, ["Lesfleeng", "Lesfleeng", "Flaxis", "Flaxis"])
		"jefe":
			_iniciar_encuentro(1, 72, ["Dramarias"], true)
		"sello":
			_iniciar_encuentro(2, 20, ["Waarin", "Zlish"])
		"trampa":
			_iniciar_trampa()
		"anomalia":
			_iniciar_anomalia_ambiental()
		"evento", "tesoro", "descanso", "comerciante", "extraccion", "mecanismo", "sello", "altar":
			pass


func _iniciar_encuentro(cantidad: int, vida_base: int, nombres: Array, es_jefe: bool = false) -> void:
	_limpiar_enemigos()
	var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
	for i in range(cantidad):
		var criatura := CREATURE_SCENE.instantiate() as Creature
		if not is_instance_valid(criatura):
			continue
		var nombre := str(nombres[i % nombres.size()])
		criatura.move_speed = 42.0 if es_jefe else 28.0 + float(i % 2) * 8.0
		criatura.mostrar_nombre_debug = false
		criatura.configurar({
			"id": "abismo_%s_%d" % [_sala_actual_id, i],
			"nombre": nombre,
			"stats_dnd": {"hp_max": vida_base + i * 3, "defensa": 0}
		})
		add_child(criatura)
		criatura.global_position = centro + Vector2(cos(TAU * float(i) / float(maxi(cantidad, 1))), sin(TAU * float(i) / float(maxi(cantidad, 1)))) * (118.0 if not es_jefe else 150.0)
		criatura.activar_como_proxy()
		criatura.iniciar_seguimiento_jugador(_jugador)
		_enemigos.append(criatura)
	if _enemigos.is_empty():
		_completar_sala(2 if not es_jefe else 8)


func _actualizar_encuentro() -> void:
	if _enemigos.is_empty() or _resolviendo:
		return
	var vivos := 0
	for criatura in _enemigos:
		if is_instance_valid(criatura) and criatura.is_alive:
			vivos += 1
	if vivos > 0:
		return
	_limpiar_enemigos()
	_completar_sala(8 if _sala_actual_id == "jefe" else 4)


func _limpiar_enemigos() -> void:
	for criatura in _enemigos:
		if is_instance_valid(criatura):
			criatura.queue_free()
	_enemigos.clear()


func _iniciar_trampa() -> void:
	_trampa_tiempo = 0.0
	_trampa_activa = true


func _actualizar_trampas(delta: float) -> void:
	if not _trampa_activa:
		return
	_trampa_tiempo += delta
	var sala := _obtener_sala(_sala_actual_id)
	if bool(sala.get("trampa_superada", false)):
		_trampa_activa = false
		return
	var fase := fposmod(_trampa_tiempo, 2.8)
	if fase > 1.15 and fase < 2.15 and is_instance_valid(_jugador):
		var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
		var fila := int(floor((_jugador.global_position.y - (centro.y - 120.0)) / 80.0))
		var columna := int(floor((_jugador.global_position.x - (centro.x - 200.0)) / 80.0))
		if fila >= 0 and fila < 3 and columna >= 0 and columna < 5:
			var golpe := int(floor(_trampa_tiempo / 2.8))
			if int(sala.get("ultimo_golpe_trampa", -1)) != golpe:
				_jugador.take_damage(7, "trampa del Abismo")
				sala["ultimo_golpe_trampa"] = golpe
				_salas[int(_indice_sala[_sala_actual_id])] = sala
	if _trampa_tiempo >= 18.0:
		sala["trampa_superada"] = true
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		_trampa_activa = false
		_completar_sala(4)


func _iniciar_anomalia_ambiental() -> void:
	if _resolviendo:
		return
	_resolviendo = true
	_resolver_anomalia_ambiental()


func _resolver_anomalia_ambiental() -> void:
	var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
	for i in range(4):
		if not is_inside_tree():
			return
		var angulo := TAU * float(i) / 4.0
		var zona := centro + Vector2(cos(angulo), sin(angulo)) * 112.0
		_crear_onda_visual(zona, "pulso")
		await get_tree().create_timer(1.0).timeout
		if is_instance_valid(_jugador) and _jugador.global_position.distance_to(zona) < 54.0:
			_jugador.take_damage(6, "anomalía del Abismo")
		await get_tree().create_timer(0.45).timeout
	_resolviendo = false
	_completar_sala(4)


func _crear_fragmento(posicion: Vector2, valor: int = 1) -> void:
	var recogible := Area2D.new()
	recogible.position = posicion
	var dibujo := Polygon2D.new()
	dibujo.polygon = PackedVector2Array([Vector2(0, -10), Vector2(8, 0), Vector2(0, 10), Vector2(-8, 0)])
	dibujo.color = Color(0.48, 0.83, 0.96)
	recogible.add_child(dibujo)
	add_child(recogible)
	recogible.set_meta("valor", valor)
	_fragmentos_sala.append(recogible)


func _actualizar_fragmentos() -> void:
	if not is_instance_valid(_jugador):
		return
	for fragmento in _fragmentos_sala.duplicate():
		if not is_instance_valid(fragmento):
			_fragmentos_sala.erase(fragmento)
			continue
		fragmento.rotation += get_process_delta_time() * 1.6
		if fragmento.global_position.distance_to(_jugador.global_position) <= 26.0:
			_sumar_fragmentos(int(fragmento.get_meta("valor", 1)))
			fragmento.queue_free()
			_fragmentos_sala.erase(fragmento)
			_guardar_progreso_run()


func _ejecutar_anomalia(ondas: int, dano: int, recompensa: int, patron: String = "pulso") -> void:
	_resolviendo = true
	_actualizar_interfaz()
	for i in range(ondas):
		if not is_inside_tree():
			return
		if patron == "fractura":
			_mensaje_temporal = "Fractura %d/%d: evita la línea que cruza la sala." % [i + 1, ondas]
		else:
			_mensaje_temporal = "Pulso %d/%d: aléjate del núcleo." % [i + 1, ondas]
		_actualizar_interfaz()
		var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
		var linea_y := centro.y + (80.0 if i % 2 == 0 else -80.0)
		_crear_onda_visual(centro, patron, linea_y)
		await get_tree().create_timer(1.25).timeout
		if is_instance_valid(_jugador):
			var recibe_dano := false
			if patron == "fractura":
				recibe_dano = absf(_jugador.global_position.y - linea_y) <= 42.0 and absf(_jugador.global_position.x - centro.x) <= ROOM_HALF_SIZE.x
			else:
				recibe_dano = _jugador.global_position.distance_to(centro) <= ANOMALY_RADIUS
			if recibe_dano:
				_jugador.take_damage(dano, "anomalía del Abismo")
		await get_tree().create_timer(0.35).timeout
	_resolviendo = false
	_mensaje_temporal = ""
	_completar_sala(recompensa)


func _crear_onda_visual(centro: Vector2, patron: String = "pulso", linea_y: float = 0.0) -> void:
	var onda := Line2D.new()
	onda.width = 7.0
	onda.default_color = Color(0.62, 0.78, 0.98, 0.9)
	if patron == "fractura":
		onda.points = PackedVector2Array([Vector2(centro.x - ROOM_HALF_SIZE.x, linea_y), Vector2(centro.x - 80.0, linea_y - 12.0), Vector2(centro.x + 40.0, linea_y + 10.0), Vector2(centro.x + ROOM_HALF_SIZE.x, linea_y)])
	else:
		onda.position = centro
		var puntos := PackedVector2Array()
		for i in range(49):
			var angulo := TAU * float(i) / 48.0
			puntos.append(Vector2(cos(angulo), sin(angulo)) * ANOMALY_RADIUS)
		onda.points = puntos
	add_child(onda)
	var tween := create_tween()
	if patron == "fractura":
		tween.tween_property(onda, "width", 18.0, 0.55)
	else:
		onda.scale = Vector2(0.15, 0.15)
		tween.tween_property(onda, "scale", Vector2.ONE * 1.2, 1.1)
	tween.parallel().tween_property(onda, "modulate:a", 0.0, 1.1)
	tween.finished.connect(onda.queue_free)


func _resolver_evento_estudio() -> void:
	if not is_instance_valid(_jugador) or not _jugador.eterium.gastar(8):
		Events.notification_pushed.emit("No tienes suficiente Eterium.")
		return
	_ofrecer_mejora()


func _resolver_evento_fragmentos() -> void:
	_completar_sala(2)


func _abrir_reserva() -> void:
	var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
	_crear_fragmento(centro + Vector2(-36, -12), 2)
	_crear_fragmento(centro + Vector2(0, -34), 2)
	_crear_fragmento(centro + Vector2(36, -12), 2)
	_completar_sala(0)


func _ofrecer_mejora() -> void:
	var disponibles: Array[String] = []
	for mejora in MEJORAS:
		var id := str(mejora.get("id", ""))
		if not _tiene_mejora(id):
			disponibles.append(id)
	if disponibles.is_empty():
		_sumar_fragmentos(3)
		_completar_sala(0)
		return
	var elegido := disponibles[_rng.randi_range(0, disponibles.size() - 1)]
	_seleccionar_mejora(elegido)


func _actualizar_interfaz_sin_acciones() -> void:
	pass


func _seleccionar_mejora(id: String) -> void:
	var mejoras: Array = _estado_run.get("mejoras", [])
	if not mejoras.has(id):
		mejoras.append(id)
	_estado_run["mejoras"] = mejoras
	_completar_sala(0)


func _comprar_mejora() -> void:
	if int(_estado_run.get("fragmentos", 0)) < 3:
		Events.notification_pushed.emit("Necesitas 3 fragmentos para comerciar.")
		return
	_sumar_fragmentos(-3)
	_ofrecer_mejora()


func _descansar() -> void:
	_restaurar_reserva(18)
	var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
	_crear_fragmento(centro + Vector2(0, -52), 1)
	_completar_sala(0)


func _completar_sala(recompensa: int) -> void:
	var indice := int(_indice_sala.get(_sala_actual_id, -1))
	if indice < 0:
		return
	var sala := _salas[indice]
	sala["resuelta"] = true
	_salas[indice] = sala
	var fortuna := 1 if _tiene_mejora("fortuna") and recompensa > 0 else 0
	_sumar_fragmentos(recompensa + fortuna)
	if _tiene_mejora("eco"):
		_restaurar_reserva(4)
	_estado_run["ruta"] = _serializar_ruta()
	_guardar_progreso_run()
	_actualizar_interfaz()


func _sumar_fragmentos(cantidad: int) -> void:
	_estado_run["fragmentos"] = maxi(0, int(_estado_run.get("fragmentos", 0)) + cantidad)


func _restaurar_reserva(cantidad: int) -> void:
	if not is_instance_valid(_jugador):
		return
	if _jugador.eterium.vida_eterium_compartidos():
		_jugador.eterium.restaurar(cantidad)
	else:
		_jugador.heal(cantidad)
		_jugador.eterium.restaurar(cantidad)


func _tiene_mejora(id: String) -> bool:
	var mejoras: Variant = _estado_run.get("mejoras", [])
	return mejoras is Array and (mejoras as Array).has(id)


func _obtener_sala(id: String) -> Dictionary:
	var indice := int(_indice_sala.get(id, -1))
	return _salas[indice] if indice >= 0 and indice < _salas.size() else {}


func _obtener_sala_previa(id: String) -> Vector2:
	for sala in _salas:
		var salidas: Array = sala.get("salidas", [])
		if salidas.has(id):
			return sala.get("posicion", Vector2.ZERO)
	return obtener_spawn_inicial()


func _obtener_posicion_puerta(origen_id: String, destino_id: String) -> Vector2:
	var origen := _obtener_sala(origen_id)
	var destino := _obtener_sala(destino_id)
	if origen.is_empty() or destino.is_empty():
		return Vector2.ZERO
	var origen_pos: Vector2 = origen.get("posicion", Vector2.ZERO)
	var destino_pos: Vector2 = destino.get("posicion", Vector2.ZERO)
	return origen_pos + (destino_pos - origen_pos).normalized() * GATE_DISTANCE


func _obtener_profundidad(id: String) -> int:
	var orden := ["entrada", "rama_a", "rama_b", "tesoro", "reposo", "comerciante", "rama_c", "rama_d", "jefe", "extraccion"]
	return orden.find(id) + 1


func _nombre_tipo(tipo: String) -> String:
	match tipo:
		"entrada": return "Umbral"
		"combate": return "Anomalía"
		"evento": return "Suceso"
		"tesoro": return "Reserva"
		"descanso": return "Refugio"
		"comerciante": return "Intercambio"
		"jefe": return "Convergencia"
		"mecanismo": return "Puerta de símbolos"
		"sello": return "Sello de polaridad"
		"altar": return "Altar de Eterium"
		"anomalia": return "Anomalía fracturada"
		"extraccion": return "Salida"
		_: return "Sala"


func _nombres_mejoras(mejoras: Array) -> Array[String]:
	var nombres: Array[String] = []
	for id_variant in mejoras:
		for mejora in MEJORAS:
			if str(mejora.get("id", "")) == str(id_variant):
				nombres.append(str(mejora.get("nombre", id_variant)))
	return nombres


func _serializar_ruta() -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for sala in _salas:
		resultado.append({
			"id": str(sala.get("id", "")),
			"tipo": str(sala.get("tipo", "")),
			"resuelta": bool(sala.get("resuelta", false)),
			"secuencia": sala.get("secuencia", []).duplicate(true) if sala.get("secuencia", []) is Array else [],
			"progreso": int(sala.get("progreso", 0)),
			"patron": str(sala.get("patron", ""))
		})
	return resultado


func _guardar_progreso_run() -> void:
	_estado_run["sala_actual"] = _sala_actual_id
	_estado_run["fragmentos"] = int(_estado_run.get("fragmentos", 0))
	GameState.world_state.flags["expedicion_abismo_estado"] = _estado_run.duplicate(true)


func _extraer() -> void:
	_estado_run["resultado"] = {
		"completada": true,
		"semilla": int(_estado_run.get("semilla", 0)),
		"fragmentos": int(_estado_run.get("fragmentos", 0)),
		"mejoras": _estado_run.get("mejoras", []).duplicate(true),
		"salas_visitadas": _estado_run.get("salas_visitadas", []).duplicate(true)
	}
	_guardar_progreso_run()
	_solicitar_retirada()


func _solicitar_retirada() -> void:
	var gestor := get_tree().get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor) and gestor.has_method("salir_expedicion_abismo"):
		gestor.call("salir_expedicion_abismo")
	else:
		Events.notification_pushed.emit("No se pudo regresar desde el Abismo.")
