extends Node2D
class_name AbismoExpedition

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ROOM_HALF_SIZE := Vector2(250.0, 180.0)
const GATE_DISTANCE := 260.0
const PLAYER_GATE_RADIUS := 64.0
const ANOMALY_RADIUS := 180.0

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


func _process(_delta: float) -> void:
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
	var desafios_iniciales := ["mecanismo", "sello", "altar", "anomalia"]
	var tipo_superior := desafios_iniciales[_rng.randi_range(0, desafios_iniciales.size() - 1)]
	var desafios_inferiores := desafios_iniciales.duplicate()
	desafios_inferiores.erase(tipo_superior)
	var tipo_inferior := desafios_inferiores[_rng.randi_range(0, desafios_inferiores.size() - 1)]
	var tipo_tesoro := "tesoro" if _rng.randi_range(0, 1) == 0 else "descanso"
	var tipo_descanso := "descanso" if tipo_tesoro == "tesoro" else "tesoro"
	var desafios_finales := ["mecanismo", "sello", "altar", "anomalia"]
	var tipo_superior_final := desafios_finales[_rng.randi_range(0, desafios_finales.size() - 1)]
	var desafios_finales_inferiores := desafios_finales.duplicate()
	desafios_finales_inferiores.erase(tipo_superior_final)
	var tipo_inferior_final := desafios_finales_inferiores[_rng.randi_range(0, desafios_finales_inferiores.size() - 1)]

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
		var nodos := ["T", "A", "S", "I"]
		var secuencia: Array[String] = []
		for _i in range(3):
			secuencia.append(nodos[_rng.randi_range(0, nodos.size() - 1)])
		sala["secuencia"] = secuencia
		sala["progreso"] = 0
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
		"mecanismo":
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
		"anomalia":
			_dibujar_circulo_elemento(centro, 58.0, Color(0.44, 0.68, 0.91, 0.9), 7.0)
			_dibujar_circulo_elemento(centro, 104.0, Color(0.30, 0.48, 0.72, 0.65), 4.0)
			_dibujar_linea_elemento(centro + Vector2(-126, -92), centro + Vector2(-34, -18), Color(0.48, 0.68, 0.9, 0.85), 6.0)
			_dibujar_linea_elemento(centro + Vector2(24, 18), centro + Vector2(126, 94), Color(0.48, 0.68, 0.9, 0.85), 6.0)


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
	var sala := _obtener_sala(_sala_actual_id)
	var progreso := int(sala.get("progreso", 0))
	var secuencia: Array = sala.get("secuencia", [])
	var pista := "%s → ? → %s" % [str(secuencia[0]), str(secuencia[2])] if secuencia.size() >= 3 else "pista incompleta"
	var detalle := "Alinea los nodos TASI.\nPista: %s\nProgreso: %d/3. Cada error provoca un retroceso." % [pista, progreso]
	_detalle.text = _combinar_detalle(detalle)
	for simbolo in ["T", "A", "S", "I"]:
		var elegido := str(simbolo)
		_agregar_boton(_nombre_tasi(elegido), func(): _registrar_nodo_tasi(elegido))
	if is_instance_valid(_jugador):
		var proceso := _jugador.obtener_estado_ium()
		_agregar_boton("Canalizar proceso IUM equipado", _canalizar_mecanismo_ium, proceso.is_empty())


func _registrar_nodo_tasi(simbolo: String) -> void:
	var sala := _obtener_sala(_sala_actual_id)
	var secuencia: Array = sala.get("secuencia", [])
	var progreso := int(sala.get("progreso", 0))
	if progreso >= secuencia.size():
		return
	if simbolo != str(secuencia[progreso]):
		sala["progreso"] = 0
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		if is_instance_valid(_jugador):
			_jugador.take_damage(4, "retroceso del mecanismo TASI")
		_mensaje_temporal = "El mecanismo rechazó la secuencia. Vuelve a intentarlo."
		_guardar_progreso_run()
		_actualizar_interfaz()
		return
	progreso += 1
	sala["progreso"] = progreso
	_salas[int(_indice_sala[_sala_actual_id])] = sala
	if progreso >= secuencia.size():
		_completar_sala(4)
	else:
		_mensaje_temporal = "Nodo alineado. Continúa con el siguiente."
		_guardar_progreso_run()
		_actualizar_interfaz()


func _canalizar_mecanismo_ium() -> void:
	if not is_instance_valid(_jugador):
		return
	var proceso := _jugador.obtener_estado_ium()
	if proceso.is_empty():
		_mensaje_temporal = "Necesitas tener un proceso IUM equipado."
		_actualizar_interfaz()
		return
	if not _jugador.eterium.gastar(6):
		_mensaje_temporal = "No tienes suficiente Eterium para canalizar el proceso."
		_actualizar_interfaz()
		return
	var efecto := str(proceso.get("efecto_tipo", "")).to_lower()
	match efecto:
		"daño", "damage":
			_jugador.take_damage(5, "sobrecarga del mecanismo")
			_completar_sala(5)
		"curar", "heal":
			_jugador.heal(12)
			_completar_sala(2)
		"slow":
			_completar_sala(4)
		_:
			_jugador.eterium.restaurar(6)
			_mensaje_temporal = "El proceso no encuentra una resonancia compatible. Prueba la secuencia TASI."
			_actualizar_interfaz()


func _mostrar_sello() -> void:
	var sala := _obtener_sala(_sala_actual_id)
	var progreso := int(sala.get("progreso", 0))
	var secuencia: Array = sala.get("secuencia", [])
	var inicio := str(secuencia[0]) if not secuencia.is_empty() else "eterium"
	var nombre_inicio := "Eterium" if inicio == "eterium" else "Garin"
	var detalle := "El sello alterna entre las dos polaridades.\nPulso inicial: %s\nResonancias correctas: %d/3" % [nombre_inicio, progreso]
	_detalle.text = _combinar_detalle(detalle)
	_agregar_boton("Eterium · Emisión +→−", func(): _registrar_polaridad("eterium"))
	_agregar_boton("Garin · Recepción −→+", func(): _registrar_polaridad("garin"))
	if is_instance_valid(_jugador):
		var proceso := _jugador.obtener_estado_ium()
		if not proceso.is_empty():
			var nombre_proceso := str(proceso.get("nombre", "proceso IUM"))
			_agregar_boton("Canalizar %s · 6 Eterium" % nombre_proceso, _canalizar_sello_ium)


func _canalizar_sello_ium() -> void:
	if not is_instance_valid(_jugador):
		return
	var proceso := _jugador.obtener_estado_ium()
	if proceso.is_empty():
		_mensaje_temporal = "Necesitas tener un proceso IUM equipado."
		_actualizar_interfaz()
		return
	var efecto := str(proceso.get("efecto_tipo", "")).to_lower()
	if efecto not in ["daño", "damage", "curar", "heal", "slow"]:
		_mensaje_temporal = "Este proceso no puede estabilizar el sello. Usa las polaridades Eterium y Garin."
		_actualizar_interfaz()
		return
	if not _jugador.eterium.gastar(6):
		_mensaje_temporal = "No tienes suficiente Eterium para canalizar el proceso."
		_actualizar_interfaz()
		return
	match efecto:
		"daño", "damage":
			_jugador.take_damage(5, "ruptura del sello de polaridad")
			_completar_sala(5)
		"curar", "heal":
			_jugador.heal(12)
			_jugador.eterium.restaurar(3)
			_completar_sala(2)
		"slow":
			_completar_sala(4)


func _registrar_polaridad(polaridad: String) -> void:
	var sala := _obtener_sala(_sala_actual_id)
	var secuencia: Array = sala.get("secuencia", [])
	var progreso := int(sala.get("progreso", 0))
	if progreso >= secuencia.size():
		return
	if polaridad != str(secuencia[progreso]):
		sala["progreso"] = 0
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		if is_instance_valid(_jugador):
			_jugador.take_damage(6, "descarga del sello de polaridad")
		_mensaje_temporal = "La polaridad fue rechazada. El sello reinició su ciclo."
		_guardar_progreso_run()
		_actualizar_interfaz()
		return
	progreso += 1
	sala["progreso"] = progreso
	_salas[int(_indice_sala[_sala_actual_id])] = sala
	if progreso >= secuencia.size():
		_completar_sala(4)
	else:
		_mensaje_temporal = "La resonancia encajó. Mantén la alternancia."
		_guardar_progreso_run()
		_actualizar_interfaz()


func _mostrar_altar() -> void:
	var detalle := "El altar conserva una reserva de Eterium.\nPuedes ofrecer energía o tomar los fragmentos por la fuerza."
	_detalle.text = _combinar_detalle(detalle)
	_agregar_boton("Ofrecer 10 Eterium · Recuperar vida", _ofrendar_altar)
	_agregar_boton("Saquear · +5 fragmentos, despertar la anomalía", _saquear_altar)
	_agregar_boton("Dejar el altar intacto", func(): _completar_sala(0))


func _ofrendar_altar() -> void:
	if not is_instance_valid(_jugador) or not _jugador.eterium.gastar(10):
		_mensaje_temporal = "No tienes suficiente Eterium para realizar la ofrenda."
		_actualizar_interfaz()
		return
	_jugador.heal(24)
	_jugador.eterium.restaurar(4)
	_completar_sala(3)


func _saquear_altar() -> void:
	_sumar_fragmentos(5)
	_mensaje_temporal = "El altar se quebró. La anomalía está despertando."
	_ejecutar_anomalia(2, 6, 0, "fractura")


func _combinar_detalle(detalle: String) -> String:
	return detalle if _mensaje_temporal.is_empty() else _mensaje_temporal + "\n" + detalle


func _nombre_tasi(simbolo: String) -> String:
	match simbolo:
		"T": return "T · Cinético"
		"A": return "A · Masa"
		"S": return "S · Emisión"
		"I": return "I · Recepción"
		_: return simbolo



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
	var capa := CanvasLayer.new()
	capa.name = "AbismoExpeditionUI"
	capa.layer = 30
	add_child(capa)

	_panel = PanelContainer.new()
	_panel.position = Vector2(12.0, 12.0)
	_panel.custom_minimum_size = Vector2(300.0, 0.0)
	_panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(_panel, false)
	capa.add_child(_panel)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	_panel.add_child(columna)

	var titulo := Label.new()
	titulo.text = "EXPEDICIÓN AL ABISMO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	columna.add_child(titulo)

	_detalle = Label.new()
	_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_detalle)

	_mapa_label = Label.new()
	_mapa_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mapa_label.add_theme_color_override("font_color", Color(0.68, 0.76, 0.88))
	columna.add_child(_mapa_label)

	_acciones = VBoxContainer.new()
	_acciones.add_theme_constant_override("separation", 4)
	columna.add_child(_acciones)

	var salir := Button.new()
	salir.text = "Retirarse"
	salir.custom_minimum_size = Vector2(0.0, 34.0)
	salir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(salir, false)
	salir.pressed.connect(_solicitar_retirada)
	columna.add_child(salir)


func _actualizar_interfaz() -> void:
	if not is_instance_valid(_detalle):
		return
	var sala := _obtener_sala(_sala_actual_id)
	var tipo := str(sala.get("tipo", ""))
	var nivel := _obtener_profundidad(_sala_actual_id)
	var fragmentos := int(_estado_run.get("fragmentos", 0))
	var mejoras: Array = _estado_run.get("mejoras", [])
	var detalle_sala := "%s · Tramo %d/6\nFragmentos: %d\nMejoras: %s" % [
		_nombre_tipo(tipo), nivel, fragmentos,
		", ".join(_nombres_mejoras(mejoras))
	]
	_detalle.text = _mensaje_temporal if not _mensaje_temporal.is_empty() else detalle_sala
	var salidas: Array = sala.get("salidas", [])
	var nombres_salidas: Array[String] = []
	for salida in salidas:
		nombres_salidas.append(_nombre_tipo(str(_obtener_sala(str(salida)).get("tipo", ""))))
	_mapa_label.text = "Rutas disponibles: %s" % (", ".join(nombres_salidas) if not nombres_salidas.is_empty() else "ninguna")

	for hijo in _acciones.get_children():
		hijo.queue_free()

	if _resolviendo:
		_agregar_boton("La anomalía está activa...", Callable(), true)
		return
	if not bool(sala.get("resuelta", false)):
		match tipo:
			"evento":
				_agregar_boton("Estudiar resonancia (-8 Eterium)", _resolver_evento_estudio)
				_agregar_boton("Recolectar fragmentos (+2)", _resolver_evento_fragmentos)
			"tesoro":
				_agregar_boton("Abrir reserva", _abrir_reserva)
			"descanso":
				_agregar_boton("Descansar y recuperar", _descansar)
			"comerciante":
				_agregar_boton("Intercambiar 3 fragmentos por una mejora", _comprar_mejora)
			"mecanismo":
				_mostrar_mecanismo()
			"sello":
				_mostrar_sello()
			"altar":
				_mostrar_altar()
			"anomalia":
				_agregar_boton("La anomalía está inestable...", Callable(), true)
			"extraccion":
				_agregar_boton("Extraer y cerrar incursión", _extraer)
			"combate", "jefe":
				_agregar_boton("Esquiva las ondas de la anomalía", Callable(), true)


func _agregar_boton(texto: String, accion: Callable, deshabilitado: bool = false) -> void:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(0.0, 34.0)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = deshabilitado
	PIXEL_UI_THEME.apply(boton, false)
	if accion.is_valid():
		boton.pressed.connect(accion)
	_acciones.add_child(boton)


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
			_ejecutar_anomalia(3, 8, 2)
		"jefe":
			_ejecutar_anomalia(5, 12, 5, "pulso")
		"anomalia":
			_ejecutar_anomalia(3, 8, 3, str(sala.get("patron", "pulso")))
		"evento", "tesoro", "descanso", "comerciante", "extraccion", "mecanismo", "sello", "altar":
			pass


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
		_detalle.text = "No tienes suficiente Eterium para estudiar el patrón."
		return
	_ofrecer_mejora()


func _resolver_evento_fragmentos() -> void:
	_completar_sala(2)


func _abrir_reserva() -> void:
	_ofrecer_mejora()


func _ofrecer_mejora() -> void:
	for hijo in _acciones.get_children():
		hijo.queue_free()
	var disponibles: Array[Dictionary] = []
	for mejora in MEJORAS:
		if not _tiene_mejora(str(mejora.get("id", ""))):
			disponibles.append(mejora)
	if disponibles.is_empty():
		_sumar_fragmentos(3)
		_completar_sala(0)
		return
	var elegidas: Array[Dictionary] = []
	while elegidas.size() < mini(3, disponibles.size()):
		var indice := _rng.randi_range(0, disponibles.size() - 1)
		elegidas.append(disponibles.pop_at(indice))
	for mejora in elegidas:
		var id := str(mejora.get("id", ""))
		var texto := "%s — %s" % [str(mejora.get("nombre", "")), str(mejora.get("descripcion", ""))]
		_agregar_boton(texto, func(): _seleccionar_mejora(id))
	_actualizar_interfaz_sin_acciones()


func _actualizar_interfaz_sin_acciones() -> void:
	var sala := _obtener_sala(_sala_actual_id)
	_detalle.text = "Elige una mejora temporal para esta incursión.\nFragmentos: %d" % int(_estado_run.get("fragmentos", 0))
	var salidas: Array = sala.get("salidas", [])
	var nombres: Array[String] = []
	for salida in salidas:
		nombres.append(_nombre_tipo(str(_obtener_sala(str(salida)).get("tipo", ""))))
	_mapa_label.text = "Rutas disponibles: %s" % (", ".join(nombres) if not nombres.is_empty() else "ninguna")


func _seleccionar_mejora(id: String) -> void:
	var mejoras: Array = _estado_run.get("mejoras", [])
	if not mejoras.has(id):
		mejoras.append(id)
	_estado_run["mejoras"] = mejoras
	_completar_sala(0)


func _comprar_mejora() -> void:
	if int(_estado_run.get("fragmentos", 0)) < 3:
		_detalle.text = "Necesitas 3 fragmentos para comerciar."
		return
	_sumar_fragmentos(-3)
	_ofrecer_mejora()


func _descansar() -> void:
	_restaurar_reserva(18)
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
		"mecanismo": return "Mecanismo TASI"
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
