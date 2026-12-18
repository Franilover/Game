extends Node2D
class_name AbismoExpedition

const ROOM_HALF_SIZE := Vector2(250.0, 180.0)
const PROCEDURAL_MIN_BRANCH_ROOMS := 2
const PROCEDURAL_MAX_BRANCH_ROOMS := 3
const PROCEDURAL_EXTRA_LINK_CHANCE := 0.35
const PROCEDURAL_LANES_Y := [-544.0, 160.0, 864.0, 1568.0]
const ANOMALY_RADIUS := 180.0
const CREATURE_SCENE: PackedScene = preload("res://scenes/creatures/creature.tscn")
const MESA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa.png")
const MESA_DOCUMENTOS_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa documentos.png")
const COFRE_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cofre.png")
const CAMA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cama.png")
const MURO_CUARTEL_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Paredes y Suelos/Muro de Cuartel.png")
const MURO_CUARTEL_LATERAL_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Torres/Paredes y Suelos/Muro de Cuartel Lateral.png")
const PALANCA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Palanca_derecha.png")
const PALANCA_PRESIONADA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Palanca_derecha_presionada.png")
const BOTON_ARRIBA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Boton_arriba.png")
const BOTON_ARRIBA_PRESIONADO_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Boton_arriba_presionado.png")
const BOTON_DERECHA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Boton_derecha.png")
const BOTON_DERECHA_PRESIONADO_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Boton_derecha_presionado.png")
const PEDESTAL_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Dungeons/Pedestal.png")
const HONGO_LUMINOSO_ALTO: Texture2D = preload("res://assets/art/props/Fungi/Hongo_Luminoso_Alto.png")
const HONGO_LUMINOSO_MEDIANO: Texture2D = preload("res://assets/art/props/Fungi/Hongo_Luminoso_Mediano.png")
const HONGO_LUMINOSO_PEQUENO: Texture2D = preload("res://assets/art/props/Fungi/Hongo_Luminoso_Pequeño.png")

@export_group("Diseño de mazmorra")
@export var layout_autorado: AbismoDungeonLayout

const MEJORAS: Array[Dictionary] = [
	{"id": "manto", "nombre": "Manto", "descripcion": "Reduce el daño de las anomalías."},
	{"id": "eco", "nombre": "Eco", "descripcion": "Recupera reserva al superar salas."},
	{"id": "fortuna", "nombre": "Fortuna", "descripcion": "Aumenta los fragmentos obtenidos."},
	{"id": "brasa", "nombre": "Brasa", "descripcion": "Recupera vida al superar encuentros."},
	{"id": "reserva", "nombre": "Reserva", "descripcion": "Encuentra más fragmentos en tesoros."},
	{"id": "vigor", "nombre": "Vigor", "descripcion": "Mejora la recuperación en refugios."}
]

var _rng := RandomNumberGenerator.new()
var _salas: Array[Dictionary] = []
var _indice_sala: Dictionary = {}
var _sala_actual_id := "entrada"
var _jugador: Player
var _estado_run: Dictionary = {}
var _resolviendo := false
var _guardian: Node2D
var _enemigos: Array[Creature] = []
var _trampa_tiempo := 0.0
var _trampa_activa := false
var _fragmentos_sala: Array[Area2D] = []
var _ultima_posicion_jugador := Vector2.ZERO
var _bloqueos_puerta: Dictionary = {}
var _puerta_entrada_actual := ""
var _celdas_mapa: Dictionary = {}


func _enter_tree() -> void:
	var estado: Variant = GameState.world_state.flags.get("expedicion_abismo_estado", {})
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	if estado is Dictionary and is_instance_valid(generador):
		var semilla := int((estado as Dictionary).get("semilla", 0))
		if semilla != 0:
			generador.map_seed = semilla
			generador.usar_semilla_fija = true


func _exit_tree() -> void:
	Events.abismo_objective_changed.emit("")


func _ready() -> void:
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	_estado_run = (GameState.world_state.flags.get("expedicion_abismo_estado", {}) as Dictionary).duplicate(true)
	var semilla_guardada := int(_estado_run.get("semilla", 0))
	var semilla_mundo := generador.map_seed if is_instance_valid(generador) else 0
	var semilla_run := semilla_guardada if semilla_guardada != 0 else semilla_mundo
	if semilla_run == 0:
		semilla_run = absi(int(Time.get_unix_time_from_system()) ^ int(get_instance_id()))
	if semilla_run == 0:
		semilla_run = 1
	_rng.seed = semilla_run
	_estado_run["semilla"] = semilla_run
	if is_instance_valid(generador) and generador.map_seed == 0:
		generador.map_seed = semilla_run
		generador.usar_semilla_fija = true
	_jugador = get_tree().get_first_node_in_group("player") as Player
	if is_instance_valid(_jugador):
		_ultima_posicion_jugador = _jugador.global_position
	var ruta_previa_variant: Variant = _estado_run.get("ruta", [])
	var run_reanudable := ruta_previa_variant is Array and not (ruta_previa_variant as Array).is_empty()
	_construir_ruta()
	_dibujar_ruta()
	var sala_guardada := str(_estado_run.get("sala_actual", "entrada")) if run_reanudable else "entrada"
	if not _indice_sala.has(sala_guardada):
		sala_guardada = "entrada"
	if is_instance_valid(_jugador):
		var sala_spawn := _obtener_sala(sala_guardada)
		var posicion_spawn: Variant = sala_spawn.get("posicion", obtener_spawn_inicial())
		if posicion_spawn is Vector2:
			_jugador.global_position = posicion_spawn
	_sala_actual_id = ""
	_guardar_progreso_run()
	_entrar_sala(sala_guardada)
	if is_instance_valid(generador):
		# WorldGenerator puede terminar su inicialización antes de que esta
		# escena alcance _ready(). En ese caso la señal ya pasó y conectarse
		# ahora dejaría al Abismo sin suelo para toda la expedición.
		if generador.is_world_ready():
			call_deferred("_construir_terreno_mazmorra")
		elif not generador.mundo_inicializado.is_connected(_construir_terreno_mazmorra):
			generador.mundo_inicializado.connect(_construir_terreno_mazmorra, CONNECT_ONE_SHOT)


func _construir_terreno_mazmorra() -> void:
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	if not is_instance_valid(generador) or not is_instance_valid(generador.terrain):
		push_error("Abismo: no se pudo obtener el terreno para construir las salas.")
		return
	var visual := generador.terrain.visual
	if not is_instance_valid(visual):
		push_error("Abismo: WorldTerrainVisual no está disponible.")
		return

	# El Abismo utiliza exclusivamente el atlas de Montaña. Las celdas
	# que no forman parte de salas o pasillos quedan transparentes.
	var celdas: Dictionary = {}
	var conexiones_procesadas: Dictionary = {}
	for sala in _salas:
		var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
		var centro_celda := Vector2i(roundi(centro.x / 32.0), roundi(centro.y / 32.0))
		var semiextension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
		var mitad_x := ceili(semiextension.x / 32.0)
		var mitad_y := ceili(semiextension.y / 32.0)
		for y in range(centro_celda.y - mitad_y, centro_celda.y + mitad_y + 1):
			for x in range(centro_celda.x - mitad_x, centro_celda.x + mitad_x + 1):
				celdas[Vector2i(x, y)] = true

	# Pasillos ortogonales de tres tiles de ancho, conectados a cada sala.
	for sala in _salas:
		var origen_id := str(sala.get("id", ""))
		var indice_origen := int(_indice_sala.get(origen_id, -1))
		for destino_variant in sala.get("salidas", []):
			var destino_id := str(destino_variant)
			var indice_destino := int(_indice_sala.get(destino_id, -1))
			# Cada conexión física se construye una sola vez, incluso si
			# el diseñador creó enlaces que apuntan hacia una sala anterior.
			if indice_origen < 0 or indice_destino < 0:
				continue
			var clave_conexion := "%d:%d" % [
				mini(indice_origen, indice_destino),
				maxi(indice_origen, indice_destino)
			]
			if conexiones_procesadas.has(clave_conexion):
				continue
			conexiones_procesadas[clave_conexion] = true
			var destino_sala := _obtener_sala(destino_id)
			if destino_sala.is_empty():
				continue
			var puerta_origen := _obtener_puerta_geometria(origen_id, destino_id)
			var puerta_destino := _obtener_puerta_geometria(destino_id, origen_id)
			if puerta_origen.is_empty() or puerta_destino.is_empty():
				continue
			var celda_origen: Vector2i = puerta_origen["celda"]
			var celda_destino: Vector2i = puerta_destino["celda"]
			var normal_origen: Vector2i = puerta_origen["normal"]
			var normal_destino: Vector2i = puerta_destino["normal"]
			var salida_origen := celda_origen + normal_origen
			var salida_destino := celda_destino + normal_destino
			# Primero prolongar cada puerta hacia fuera de su sala.
			_agregar_pasillo_celdas(celdas, celda_origen, salida_origen, 1)
			_agregar_pasillo_celdas(celdas, celda_destino, salida_destino, 1)
			if normal_origen.x == 0 and normal_destino.x == 0:
				# Las conexiones entre ramas opuestas pasan por el espacio
				# central, sin rozar ni abrir accidentalmente las otras salas.
				var carril_y := roundi((salida_origen.y + salida_destino.y) * 0.5)
				var punto_origen := Vector2i(salida_origen.x, carril_y)
				var punto_destino := Vector2i(salida_destino.x, carril_y)
				_agregar_pasillo_celdas(celdas, salida_origen, punto_origen, 1)
				_agregar_pasillo_celdas(celdas, punto_origen, punto_destino, 1)
				_agregar_pasillo_celdas(celdas, punto_destino, salida_destino, 1)
			else:
				var esquina := Vector2i(salida_destino.x, salida_origen.y)
				_agregar_pasillo_celdas(celdas, salida_origen, esquina, 1)
				_agregar_pasillo_celdas(celdas, esquina, salida_destino, 1)

	for celda_variant in celdas.keys():
		var celda: Vector2i = celda_variant
		visual.set_zone(
			celda,
			2,
			2,
			"Montaña",
			"res://assets/tilesets/Montaña.png"
		)
	visual.flush()
	_celdas_mapa = celdas.duplicate()
	_construir_paredes_limite(celdas)
	_construir_bloqueos_puertas()


func obtener_datos_mapa() -> Dictionary:
	var min_x := 2147483647
	var min_y := 2147483647
	var max_x := -2147483648
	var max_y := -2147483648
	for celda_variant in _celdas_mapa.keys():
		var celda: Vector2i = celda_variant
		min_x = mini(min_x, celda.x)
		min_y = mini(min_y, celda.y)
		max_x = maxi(max_x, celda.x)
		max_y = maxi(max_y, celda.y)
	var limites := Rect2()
	if not _celdas_mapa.is_empty():
		limites = Rect2(
			Vector2(min_x * 32.0 - 16.0, min_y * 32.0 - 16.0),
			Vector2((max_x - min_x + 1) * 32.0, (max_y - min_y + 1) * 32.0)
		)
	else:
		# El mapa puede abrirse durante la carga del terreno; calcular límites
		# desde la ruta permite que el encuadre ya esté listo.
		for sala in _salas:
			var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
			var extension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
			var rect_sala := Rect2(centro - extension, extension * 2.0)
			limites = rect_sala if limites.size == Vector2.ZERO else limites.merge(rect_sala)
	var salas_mapa: Array[Rect2] = []
	var sala_actual := Rect2()
	for sala in _salas:
		var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
		var extension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
		var rect_sala := Rect2(centro - extension, extension * 2.0)
		salas_mapa.append(rect_sala)
		if str(sala.get("id", "")) == _sala_actual_id:
			sala_actual = rect_sala
	return {
		"celdas": _celdas_mapa.keys(),
		"limites": limites,
		"salas": salas_mapa,
		"sala_actual": sala_actual
	}


func _construir_paredes_limite(celdas: Dictionary) -> void:
	# Las paredes siguen el contorno real del suelo. Se agrupan los bordes
	# contiguos para evitar cientos de cuerpos físicos individuales.
	# Las aberturas de las puertas se reservan explícitamente: así una
	# pequeña diferencia de redondeo entre el borde de la sala y el pasillo
	# nunca puede cerrar el único acceso con una muralla.
	var aperturas: Dictionary = {}
	for sala in _salas:
		var sala_id := str(sala.get("id", ""))
		for destino in _obtener_conexiones_sala(sala_id):
			var puerta := _obtener_puerta_geometria(sala_id, destino)
			if puerta.is_empty():
				continue
			var celda_puerta: Vector2i = puerta["celda"]
			var normal_puerta: Vector2i = puerta["normal"]
			if normal_puerta.x != 0:
				var clave_vertical := "V:%d" % (celda_puerta.x * 32 + normal_puerta.x * 16)
				for desplazamiento in range(-1, 2):
					aperturas["%s:%d" % [clave_vertical, celda_puerta.y + desplazamiento]] = true
			else:
				var clave_horizontal := "H:%d" % (celda_puerta.y * 32 + normal_puerta.y * 16)
				for desplazamiento in range(-1, 2):
					aperturas["%s:%d" % [clave_horizontal, celda_puerta.x + desplazamiento]] = true

	var tramos: Dictionary = {}
	for celda_variant in celdas.keys():
		var celda: Vector2i = celda_variant
		var borde_superior := "H:%d:%d" % [celda.y * 32 - 16, celda.x]
		var borde_inferior := "H:%d:%d" % [celda.y * 32 + 16, celda.x]
		var borde_izquierdo := "V:%d:%d" % [celda.x * 32 - 16, celda.y]
		var borde_derecho := "V:%d:%d" % [celda.x * 32 + 16, celda.y]
		if not celdas.has(celda + Vector2i(0, -1)) and not aperturas.has(borde_superior):
			_registrar_borde_pared(tramos, "H:%d" % (celda.y * 32 - 16), celda.x)
		if not celdas.has(celda + Vector2i(0, 1)) and not aperturas.has(borde_inferior):
			_registrar_borde_pared(tramos, "H:%d" % (celda.y * 32 + 16), celda.x)
		if not celdas.has(celda + Vector2i(-1, 0)) and not aperturas.has(borde_izquierdo):
			_registrar_borde_pared(tramos, "V:%d" % (celda.x * 32 - 16), celda.y)
		if not celdas.has(celda + Vector2i(1, 0)) and not aperturas.has(borde_derecho):
			_registrar_borde_pared(tramos, "V:%d" % (celda.x * 32 + 16), celda.y)

	var paredes := StaticBody2D.new()
	paredes.name = "ParedesLimiteAbismo"
	paredes.collision_layer = 1
	paredes.collision_mask = 0
	add_child(paredes)

	for clave_variant in tramos.keys():
		var partes := str(clave_variant).split(":")
		var horizontal := partes[0] == "H"
		var coordenada := float(int(partes[1]))
		var posiciones: Array = tramos[clave_variant]
		posiciones.sort()
		var indice := 0
		while indice < posiciones.size():
			var primero := int(posiciones[indice])
			var ultimo := primero
			var inicio_segmento := indice
			indice += 1
			while indice < posiciones.size() and int(posiciones[indice]) <= ultimo + 1:
				ultimo = maxi(ultimo, int(posiciones[indice]))
				indice += 1

			var desde := float(primero * 32 - 16)
			var hasta := float(ultimo * 32 + 16)
			var medio := (desde + hasta) * 0.5
			var largo := hasta - desde + 4.0
			var colision := CollisionShape2D.new()
			var forma := RectangleShape2D.new()
			forma.size = Vector2(largo, 18.0)
			colision.shape = forma
			if horizontal:
				colision.position = Vector2(medio, coordenada)
			else:
				colision.position = Vector2(coordenada, medio)
				colision.rotation = PI * 0.5
			paredes.add_child(colision)

			# La muralla visual usa los sprites de Cuartel ya existentes.
			# Cada pieza mide 32x32, igual que una celda del suelo.
			var textura_muro := MURO_CUARTEL_TEXTURE if horizontal else MURO_CUARTEL_LATERAL_TEXTURE
			for indice_visual in range(inicio_segmento, indice):
				var posicion_tile := float(int(posiciones[indice_visual]) * 32)
				var muro_visual := Sprite2D.new()
				muro_visual.texture = textura_muro
				muro_visual.position = Vector2(posicion_tile, coordenada) if horizontal else Vector2(coordenada, posicion_tile)
				# Mantener la profundidad por Y: el muro tapa al jugador desde
				# el lado exterior y queda detrás cuando camina por su interior.
				muro_visual.z_index = clampi(1000 + int(muro_visual.position.y), -4096, 4096)
				add_child(muro_visual)


func _construir_bloqueos_puertas() -> void:
	_bloqueos_puerta.clear()
	var bloqueos := Node2D.new()
	bloqueos.name = "BloqueosPuertasAbismo"
	add_child(bloqueos)
	for sala in _salas:
		var origen_id := str(sala.get("id", ""))
		var indice_origen := int(_indice_sala.get(origen_id, -1))
		for destino_variant in sala.get("salidas", []):
			var destino_id := str(destino_variant)
			var indice_destino := int(_indice_sala.get(destino_id, -1))
			if indice_origen < 0 or indice_destino < 0 or indice_origen >= indice_destino:
				continue
			# Cada extremo tiene su propio umbral físico. Las puertas de dos
			# salas no siempre quedan alineadas cuando sus tamaños varían;
			# compartir un único collider dejaba bloqueos invisibles en medio
			# del pasillo o dentro de la sala vecina.
			_crear_bloqueo_puerta(bloqueos, origen_id, destino_id)
			_crear_bloqueo_puerta(bloqueos, destino_id, origen_id)


func _crear_bloqueo_puerta(padre: Node2D, sala_id: String, destino_id: String) -> void:
	var puerta := _obtener_puerta_geometria(sala_id, destino_id)
	if puerta.is_empty():
		return
	var normal := Vector2(puerta["normal"])
	var plano := Vector2(puerta["celda"]) * 32.0 + normal * 16.0
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "Bloqueo_%s_%s" % [sala_id, destino_id]
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	cuerpo.position = plano
	padre.add_child(cuerpo)
	var forma := RectangleShape2D.new()
	forma.size = Vector2(18.0, 96.0) if normal.x != 0.0 else Vector2(96.0, 18.0)
	var colision := CollisionShape2D.new()
	colision.shape = forma
	colision.disabled = true
	cuerpo.add_child(colision)

	# Cuando el reto mantiene cerrada una puerta, representar el bloqueo con
	# las mismas murallas del escenario. Así no quedan colisiones invisibles.
	var visual := Node2D.new()
	visual.name = "BarreraVisual"
	visual.visible = false
	cuerpo.add_child(visual)
	var textura := MURO_CUARTEL_LATERAL_TEXTURE if normal.x != 0.0 else MURO_CUARTEL_TEXTURE
	var tangente := Vector2(-normal.y, normal.x)
	for desplazamiento in [-32.0, 0.0, 32.0]:
		var muro := Sprite2D.new()
		muro.texture = textura
		muro.position = tangente * desplazamiento
		muro.z_index = 1000 + int(plano.y)
		visual.add_child(muro)
	_bloqueos_puerta["%s>%s" % [sala_id, destino_id]] = colision

func _actualizar_bloqueos_puertas() -> void:
	if _bloqueos_puerta.is_empty():
		return
	var sala := _obtener_sala(_sala_actual_id)
	var bloquear_puertas := not sala.is_empty() and not bool(sala.get("resuelta", false))
	for destino in _obtener_conexiones_sala(_sala_actual_id):
		var clave := "%s>%s" % [_sala_actual_id, destino]
		var colision := _bloqueos_puerta.get(clave) as CollisionShape2D
		if not is_instance_valid(colision):
			continue
		var bloquear := bloquear_puertas
		if bloquear and clave == _puerta_entrada_actual and is_instance_valid(_jugador):
			var puerta := _obtener_puerta_geometria(_sala_actual_id, destino)
			if not puerta.is_empty():
				var normal := Vector2(puerta["normal"])
				var plano := Vector2(puerta["celda"]) * 32.0 + normal * 16.0
				# La normal apunta hacia la sala anterior; el jugador debe
				# avanzar 48 px hacia el interior antes de cerrar el umbral.
				var distancia_interior := (_jugador.global_position - plano).dot(-normal)
				bloquear = distancia_interior >= 48.0
		var debe_estar_deshabilitada := not bloquear
		if colision.disabled != debe_estar_deshabilitada:
			colision.set_deferred("disabled", debe_estar_deshabilitada)
		var barrera_visual := colision.get_parent().get_node_or_null("BarreraVisual") as Node2D
		if is_instance_valid(barrera_visual) and barrera_visual.visible != bloquear:
			barrera_visual.visible = bloquear


func _registrar_borde_pared(tramos: Dictionary, clave: String, posicion: int) -> void:
	if not tramos.has(clave):
		tramos[clave] = []
	var posiciones: Array = tramos[clave]
	if not posiciones.has(posicion):
		posiciones.append(posicion)


func _agregar_pasillo_celdas(celdas: Dictionary, inicio: Vector2i, fin: Vector2i, radio: int) -> void:
	if inicio.x == fin.x:
		for y in range(mini(inicio.y, fin.y), maxi(inicio.y, fin.y) + 1):
			for x in range(inicio.x - radio, inicio.x + radio + 1):
				celdas[Vector2i(x, y)] = true
	else:
		for x in range(mini(inicio.x, fin.x), maxi(inicio.x, fin.x) + 1):
			for y in range(inicio.y - radio, inicio.y + radio + 1):
				celdas[Vector2i(x, y)] = true


func _process(delta: float) -> void:
	_actualizar_guardian(delta)
	_actualizar_encuentro()
	_actualizar_trampas(delta)
	_actualizar_fragmentos()
	if _salas.is_empty():
		return
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Player
		if is_instance_valid(_jugador):
			_ultima_posicion_jugador = _jugador.global_position
		return
	var posicion_actual := _jugador.global_position
	_actualizar_bloqueos_puertas()
	# Mientras se resuelve una sala no se procesan puertas. Sincronizar la
	# posición evita detectar después un cruce ocurrido durante la animación.
	if _resolviendo:
		_ultima_posicion_jugador = posicion_actual
		return
	var sala := _obtener_sala(_sala_actual_id)
	if sala.is_empty() or not bool(sala.get("resuelta", false)):
		_ultima_posicion_jugador = posicion_actual
		return
	# Detectar el cruce del plano de la puerta evita activaciones por
	# proximidad y permite volver caminando a una sala ya visitada.
	for destino in _obtener_conexiones_sala(_sala_actual_id):
		var puerta := _obtener_puerta_geometria(_sala_actual_id, destino)
		if puerta.is_empty():
			continue
		var celda: Vector2i = puerta["celda"]
		var normal_celda: Vector2i = puerta["normal"]
		var normal := Vector2(normal_celda)
		var centro_puerta := Vector2(celda) * 32.0
		var plano_puerta := centro_puerta + normal * 16.0
		var distancia_anterior := (_ultima_posicion_jugador - plano_puerta).dot(normal)
		var distancia_actual := (posicion_actual - plano_puerta).dot(normal)
		var tangente := Vector2(-normal.y, normal.x)
		if distancia_anterior <= 0.0 and distancia_actual > 0.0:
			# Medir dónde cruza realmente el centro del jugador el umbral.
			# Así una diagonal rápida no activa puertas desde una esquina.
			var avance := distancia_actual - distancia_anterior
			var proporcion := -distancia_anterior / avance
			var punto_cruce := _ultima_posicion_jugador.lerp(posicion_actual, proporcion)
			var desplazamiento_lateral := absf((punto_cruce - centro_puerta).dot(tangente))
			# Dejar margen al collider dentro de la abertura de 96 px.
			if desplazamiento_lateral <= 40.0:
				_ultima_posicion_jugador = posicion_actual
				# Sólo cambia la sala lógica; nunca mueve al jugador.
				_entrar_sala(destino)
				return
	_ultima_posicion_jugador = posicion_actual


func obtener_spawn_inicial() -> Vector2:
	return Vector2(512.0, 512.0)


func _construir_ruta() -> void:
	var capas: Array = []
	var usar_layout_autorado := is_instance_valid(layout_autorado) and not layout_autorado.rooms.is_empty()
	if usar_layout_autorado:
		var errores_layout := layout_autorado.get_validation_errors()
		if not errores_layout.is_empty():
			for error_layout in errores_layout:
				push_error("Abismo: diseño manual inválido: " + error_layout)
			# Un diseño incompleto no debe dejar la expedición sin salas.
			# Conservamos el recorrido procedural como alternativa segura.
			usar_layout_autorado = false

	if usar_layout_autorado:
		# El orden del recurso es el orden estable de las salas para la partida.
		# Sus conexiones y geometría se conservan sin volver a sortearlas.
		for definicion in layout_autorado.rooms:
			capas.append([_crear_sala_desde_layout(definicion)])
	else:
		# Sin un recurso válido, Abismo mantiene su recorrido procedural.
		# Cada capa define el ritmo; carriles, desafíos y conexiones cambian
		# con la semilla de esta partida.
		var entrada := _crear_sala_procedural("entrada", "entrada", Vector2(512.0, 512.0))
		capas.append([entrada])

		var desafios := ["combate", "emboscada", "nido", "trampa", "mecanismo", "sello", "altar", "anomalia", "reliquia"]
		var retos_iniciales := _crear_capa_procedural(1, _rng.randi_range(PROCEDURAL_MIN_BRANCH_ROOMS, PROCEDURAL_MAX_BRANCH_ROOMS), desafios, 1400.0)
		capas.append(retos_iniciales)

		var recompensas := _crear_capa_procedural(2, 2, ["tesoro", "descanso", "altar", "reliquia"], 2288.0)
		capas.append(recompensas)

		var comerciante := _crear_sala_procedural("comerciante", "comerciante", Vector2(3176.0, 512.0))
		capas.append([comerciante])

		var retos_finales := _crear_capa_procedural(4, _rng.randi_range(PROCEDURAL_MIN_BRANCH_ROOMS, PROCEDURAL_MAX_BRANCH_ROOMS), desafios, 4064.0)
		capas.append(retos_finales)

		var jefe := _crear_sala_procedural("jefe", "jefe", Vector2(4952.0, 512.0))
		capas.append([jefe])

		var extraccion := _crear_sala_procedural("extraccion", "extraccion", Vector2(5840.0, 512.0))
		capas.append([extraccion])

		# El generador conecta capas consecutivas; el trazado físico sigue
		# trabajando con las mismas salidas que usa un diseño manual.
		for indice_capa in range(capas.size() - 1):
			_conectar_capas_procedurales(capas[indice_capa], capas[indice_capa + 1])

	_salas.clear()
	for capa in capas:
		for sala in capa:
			_salas.append(sala)

	_estado_run["fragmentos"] = int(_estado_run.get("fragmentos", 0))
	_estado_run["mejoras"] = _estado_run.get("mejoras", []) if _estado_run.get("mejoras", []) is Array else []
	var ruta_guardada_variant: Variant = _estado_run.get("ruta", [])
	var ruta_guardada: Array = ruta_guardada_variant as Array if ruta_guardada_variant is Array else []
	var salas_guardadas: Dictionary = {}
	for sala_guardada_variant in ruta_guardada:
		if sala_guardada_variant is Dictionary:
			var sala_guardada := sala_guardada_variant as Dictionary
			var sala_id := str(sala_guardada.get("id", ""))
			if not sala_id.is_empty():
				salas_guardadas[sala_id] = sala_guardada
	_indice_sala.clear()
	for i in range(_salas.size()):
		var sala := _salas[i]
		var sala_id := str(sala.get("id", ""))
		_indice_sala[sala_id] = i
		_configurar_desafio_sala(sala)
		if salas_guardadas.has(sala_id):
			var guardada: Dictionary = salas_guardadas[sala_id]
			for campo in ["resuelta", "progreso", "patron", "ofertas_reliquia", "aparicion"]:
				if guardada.has(campo):
					var valor: Variant = guardada[campo]
					sala[campo] = valor.duplicate(true) if valor is Dictionary or valor is Array else valor
		_estado_run["ruta"] = _serializar_ruta()
	var visitadas_variant: Variant = _estado_run.get("salas_visitadas", [])
	var visitadas: Array = visitadas_variant.duplicate(true) if visitadas_variant is Array else []
	if visitadas.is_empty():
		visitadas.append("entrada")
	_estado_run["salas_visitadas"] = visitadas


func _crear_sala_procedural(id: String, tipo: String, posicion: Vector2) -> Dictionary:
	var tamanos := [Vector2(224.0, 160.0), Vector2(256.0, 192.0), Vector2(288.0, 224.0)]
	var semiextension: Vector2 = tamanos[_rng.randi_range(0, tamanos.size() - 1)]
	return {
		"id": id,
		"tipo": tipo,
		"posicion": posicion,
		"semiextension": semiextension,
		"modulo": _elegir_modulo_sala(tipo),
		"rotacion_modulo": _rng.randi_range(0, 3),
		"salidas": [],
		"resuelta": tipo == "entrada"
	}


func _crear_sala_desde_layout(definicion: AbismoRoomPlacement) -> Dictionary:
	var tipo := definicion.room_type
	var modulo := definicion.module.strip_edges()
	if modulo.is_empty():
		modulo = _elegir_modulo_sala(tipo)
	var salidas: Array[String] = []
	for destino in definicion.connections:
		salidas.append(String(destino))
	return {
		"id": String(definicion.room_id),
		"tipo": tipo,
		"posicion": definicion.position,
		"semiextension": definicion.half_size,
		"modulo": modulo,
		"rotacion_modulo": clampi(definicion.module_rotation, 0, 3),
		"salidas": salidas,
		"resuelta": tipo == "entrada"
	}


func _elegir_modulo_sala(tipo: String) -> String:
	var variantes: Dictionary = {
		"entrada": ["umbral_antiguo", "refugio_rocoso"],
		"combate": ["arena_abierta", "flancos_ocupados", "restos_centrales"],
		"emboscada": ["paso_estrecho", "flancos_ocupados", "restos_centrales"],
		"nido": ["nido_periferico", "nido_doble", "nido_abierto"],
		"trampa": ["carril_doble", "paso_quebrado", "zona_expuesta"],
		"mecanismo": ["mesa_operativa", "palancas_separadas", "maquinaria_dañada"],
		"sello": ["sello_central", "sello_desplazado", "sello_amplio"],
		"altar": ["altar_resguardado", "altar_abierto"],
		"tesoro": ["tesoro_protegido", "tesoro_expuesto", "deposito"],
		"reliquia": ["pedestales_triples", "pedestal_resguardado"],
		"descanso": ["refugio_corto", "refugio_amplio"],
		"comerciante": ["puesto_rocoso", "puesto_deposito"],
		"anomalia": ["fractura_diagonal", "pulso_central", "fractura_lateral"],
		"jefe": ["arena_jefe_abierta", "arena_jefe_fragmentada"],
		"extraccion": ["salida_antigua", "salida_luminosa"]
	}
	var opciones: Array = variantes.get(tipo, ["sala_abierta"])
	return str(opciones[_rng.randi_range(0, opciones.size() - 1)])


func _crear_capa_procedural(indice_capa: int, cantidad: int, tipos: Array, posicion_x: float) -> Array[Dictionary]:
	var carriles_disponibles := [0, 1, 2, 3]
	var carriles_elegidos: Array[int] = []
	while carriles_elegidos.size() < cantidad and not carriles_disponibles.is_empty():
		var indice := _rng.randi_range(0, carriles_disponibles.size() - 1)
		carriles_elegidos.append(int(carriles_disponibles.pop_at(indice)))
	carriles_elegidos.sort()

	var tipos_disponibles := tipos.duplicate()
	var resultado: Array[Dictionary] = []
	for indice_sala in range(carriles_elegidos.size()):
		if tipos_disponibles.is_empty():
			tipos_disponibles = tipos.duplicate()
		var indice_tipo := _rng.randi_range(0, tipos_disponibles.size() - 1)
		var tipo := str(tipos_disponibles.pop_at(indice_tipo))
		var carril := carriles_elegidos[indice_sala]
		var posicion_y: float = PROCEDURAL_LANES_Y[carril]
		var id := "sala_%d_%d" % [indice_capa, indice_sala]
		resultado.append(_crear_sala_procedural(id, tipo, Vector2(posicion_x, posicion_y)))
	return resultado


func _conectar_capas_procedurales(origenes: Array, destinos: Array) -> void:
	if origenes.is_empty() or destinos.is_empty():
		return

	# Cada origen se conecta con su destino más cercano en vertical.
	for origen in origenes:
		var destino_cercano: Dictionary = {}
		var distancia_minima := INF
		for destino in destinos:
			var distancia := absf(float(origen["posicion"].y) - float(destino["posicion"].y))
			if distancia < distancia_minima:
				distancia_minima = distancia
				destino_cercano = destino
		if not destino_cercano.is_empty():
			var salidas: Array = origen["salidas"]
			if not salidas.has(str(destino_cercano["id"])):
				salidas.append(str(destino_cercano["id"]))
				origen["salidas"] = salidas

	# Garantizar que tampoco quede aislado ningún destino.
	for destino in destinos:
		var origen_cercano: Dictionary = {}
		var distancia_minima := INF
		for origen in origenes:
			var distancia := absf(float(destino["posicion"].y) - float(origen["posicion"].y))
			if distancia < distancia_minima:
				distancia_minima = distancia
				origen_cercano = origen
		if not origen_cercano.is_empty():
			var salidas: Array = origen_cercano["salidas"]
			if not salidas.has(str(destino["id"])):
				salidas.append(str(destino["id"]))
				origen_cercano["salidas"] = salidas

	# Algunas expediciones generan una conexión lateral adicional, creando
	# rutas alternativas sin convertir cada capa en una red de pasillos.
	for origen in origenes:
		if destinos.size() < 2 or _rng.randf() > PROCEDURAL_EXTRA_LINK_CHANCE:
			continue
		var candidatas: Array = []
		for destino in destinos:
			if not (origen["salidas"] as Array).has(str(destino["id"])):
				candidatas.append(destino)
		if candidatas.is_empty():
			continue
		candidatas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return absf(float(origen["posicion"].y) - float(a["posicion"].y)) < absf(float(origen["posicion"].y) - float(b["posicion"].y))
		)
		var adicional: Dictionary = candidatas[0]
		var salidas: Array = origen["salidas"]
		salidas.append(str(adicional["id"]))
		origen["salidas"] = salidas

func _configurar_desafio_sala(sala: Dictionary) -> void:
	var tipo := str(sala.get("tipo", ""))
	if tipo == "mecanismo":
		sala["palancas"] = [false, false]
		sala["progreso"] = 0
	elif tipo in ["combate", "emboscada", "nido", "sello", "jefe"]:
		sala["encuentro"] = tipo
		sala["limpio"] = false
		sala["aparicion"] = _configurar_aparicion_criaturas(sala)
		if tipo == "nido":
			sala["oleada"] = 0
	elif tipo == "trampa":
		sala["trampa_superada"] = false
	elif tipo == "anomalia":
		sala["patron"] = "fractura" if _rng.randi_range(0, 1) == 0 else "pulso"
		sala["progreso"] = 0
	elif tipo == "reliquia":
		sala["ofertas_reliquia"] = _generar_ofertas_reliquia()


func _dibujar_elemento_sala(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	match str(sala.get("tipo", "")):
		"combate", "emboscada", "nido":
			_dibujar_arena_combate(centro, str(sala.get("tipo", "")))
		"trampa":
			_dibujar_suelo_trampa(centro)
		"mecanismo":
			_colocar_sprite(MESA_DOCUMENTOS_TEXTURE, centro + Vector2(0, -92), 0.9)
			_dibujar_caja(centro + Vector2(0, 112), Color(0.43, 0.29, 0.17))
			_dibujar_palanca(centro + Vector2(-118, 76), false)
			_dibujar_palanca(centro + Vector2(118, 76), false)
			_dibujar_boton_mecanismo(centro + Vector2(-58, -18), 0, false)
			_dibujar_boton_mecanismo(centro + Vector2(58, -18), 1, false)

		"sello":
			for radio in [48.0, 78.0, 108.0]:
				_dibujar_circulo_elemento(centro, radio, Color(0.45, 0.56, 0.82, 0.75), 4.0)
		"altar":
			_colocar_sprite(MESA_TEXTURE, centro + Vector2(0, 24), 1.0)
		"tesoro":
			_dibujar_caja(centro, Color(0.56, 0.39, 0.18))
		"reliquia":
			_dibujar_ofertas_reliquia(sala)
		"descanso":
			_colocar_sprite(CAMA_TEXTURE, centro, 1.0)
		"comerciante":
			_colocar_sprite(MESA_TEXTURE, centro + Vector2(0, 42), 1.15)
			_colocar_sprite(COFRE_TEXTURE, centro + Vector2(0, -24), 0.65)
		"extraccion":
			_dibujar_circulo_elemento(centro, 74.0, Color(0.48, 0.76, 0.92, 0.95), 9.0)
		"anomalia":
			_dibujar_circulo_elemento(centro, 58.0, Color(0.44, 0.68, 0.91, 0.9), 7.0)
			_dibujar_circulo_elemento(centro, 104.0, Color(0.30, 0.48, 0.72, 0.65), 4.0)
			_dibujar_linea_elemento(centro + Vector2(-126, -92), centro + Vector2(-34, -18), Color(0.48, 0.68, 0.9, 0.85), 6.0)
			_dibujar_linea_elemento(centro + Vector2(24, 18), centro + Vector2(126, 94), Color(0.48, 0.68, 0.9, 0.85), 6.0)


func _dibujar_arena_combate(centro: Vector2, tipo: String) -> void:
	if tipo == "nido":
		_dibujar_circulo_elemento(centro, 52.0, Color(0.48, 0.32, 0.28, 0.9), 8.0)
	else:
		_dibujar_circulo_elemento(centro, 34.0, Color(0.47, 0.61, 0.78, 0.8), 5.0)


func _dibujar_suelo_trampa(_centro: Vector2) -> void:
	# El suelo lo aporta el TileMap de montaña del WorldGenerator.
	# Las líneas de peligro aparecen sólo cuando la trampa se activa.
	pass


func _colocar_sprite(textura: Texture2D, posicion: Vector2, escala: float = 1.0, profundidad: int = -2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = Vector2.ONE * escala
	sprite.z_index = profundidad
	add_child(sprite)
	return sprite


func _dibujar_caja(centro: Vector2, _color: Color) -> void:
	_colocar_sprite(COFRE_TEXTURE, centro, 0.85)


func _dibujar_palanca(centro: Vector2, activa: bool) -> void:
	var nombre := "Palanca_%d_%d" % [roundi(centro.x), roundi(centro.y)]
	var anterior := get_node_or_null(nombre)
	if is_instance_valid(anterior):
		anterior.free()
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = PALANCA_PRESIONADA_TEXTURE if activa else PALANCA_TEXTURE
	sprite.position = centro
	sprite.z_index = -2
	add_child(sprite)


func _dibujar_boton_mecanismo(centro: Vector2, indice: int, activo: bool) -> void:
	var nombre := "BotonMecanismo_%d_%d" % [roundi(centro.x), roundi(centro.y)]
	var anterior := get_node_or_null(nombre)
	if is_instance_valid(anterior):
		anterior.free()
	var sprite := Sprite2D.new()
	sprite.name = nombre
	if indice == 0:
		sprite.texture = BOTON_ARRIBA_PRESIONADO_TEXTURE if activo else BOTON_ARRIBA_TEXTURE
	else:
		sprite.texture = BOTON_DERECHA_PRESIONADO_TEXTURE if activo else BOTON_DERECHA_TEXTURE
	sprite.position = centro
	sprite.z_index = -3
	add_child(sprite)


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
	if tipo == "reliquia":
		_elegir_reliquia_cercana(sala, centro)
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
		var primera_palanca := not bool(palancas[0]) and not bool(palancas[1])
		if not primera_palanca and is_instance_valid(_guardian) and _guardian.is_alive:
			Events.notification_pushed.emit("Derrota al centinela para activar la otra palanca.")
			return
		palancas[indice] = true
		sala["palancas"] = palancas
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		_dibujar_palanca(p0 if indice == 0 else p1, true)
		_dibujar_boton_mecanismo(centro + Vector2(-58, -18), 0, bool(palancas[0]))
		_dibujar_boton_mecanismo(centro + Vector2(58, -18), 1, bool(palancas[1]))
		if primera_palanca:
			Events.abismo_objective_changed.emit("Derrota al centinela")
			_invocar_guardian(centro + Vector2(0, -118))
		if bool(palancas[0]) and bool(palancas[1]) and not is_instance_valid(_guardian):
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
	var criatura := CREATURE_SCENE.instantiate() as Creature
	if not is_instance_valid(criatura):
		return
	criatura.name = "CriaturaCentinela"
	criatura.move_speed = 34.0
	criatura.mostrar_nombre_debug = false
	add_child(criatura)
	criatura.global_position = posicion
	criatura.configurar({
		"id": "abismo_guardian_%s" % _sala_actual_id,
		"nombre": "Flaxis",
		"stats_dnd": {"hp_max": 26, "defensa": 0}
	})
	criatura.activar_como_proxy()
	criatura.iniciar_seguimiento_jugador(_jugador)
	_guardian = criatura


func _actualizar_guardian(_delta: float) -> void:
	if not is_instance_valid(_guardian):
		_guardian = null
		return
	if not _guardian.is_alive:
		_guardian.queue_free()
		_guardian = null
		var sala := _obtener_sala(_sala_actual_id)
		if str(sala.get("tipo", "")) == "mecanismo":
			Events.abismo_objective_changed.emit("Activa la otra palanca")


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






func _dibujar_ruta() -> void:
	# Las conexiones se representan con suelo real de Montaña,
	# generado como pasillos entre salas. No dibujar líneas decorativas.
	for sala in _salas:
		_dibujar_sala(sala)


func _dibujar_sala(sala: Dictionary) -> void:
	# La superficie y sus transiciones provienen del TileMap de montaña.
	# El módulo añade una composición distinta sin tapar los accesos.
	_dibujar_elemento_sala(sala)
	_dibujar_modulo_sala(sala)
	_dibujar_decoracion_sala(sala)


func _dibujar_modulo_sala(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var modulo := str(sala.get("modulo", "sala_abierta"))
	var semiextension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
	var margen_x := minf(semiextension.x - 72.0, 184.0)
	var margen_y := minf(semiextension.y - 64.0, 128.0)
	var puntos: Array[Vector2] = []
	var texturas: Array[Texture2D] = []
	var escalas: Array[float] = []

	match modulo:
		"umbral_antiguo":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, -margen_y)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE]
			escalas = [0.85, 0.85]
		"refugio_rocoso", "refugio_corto":
			puntos = [Vector2(-margen_x, margen_y), Vector2(margen_x, -margen_y)]
			texturas = [MESA_TEXTURE, COFRE_TEXTURE]
			escalas = [0.72, 0.58]
		"arena_abierta", "arena_jefe_abierta", "nido_abierto", "sala_abierta":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, margen_y)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE]
			escalas = [0.7, 0.7]
		"flancos_ocupados", "paso_estrecho", "arena_jefe_fragmentada":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(-margen_x, margen_y), Vector2(margen_x, -margen_y), Vector2(margen_x, margen_y)]
			texturas = [MESA_TEXTURE, COFRE_TEXTURE, COFRE_TEXTURE, MESA_TEXTURE]
			escalas = [0.62, 0.52, 0.52, 0.62]
		"restos_centrales", "maquinaria_dañada":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, margen_y), Vector2(margen_x, -margen_y)]
			texturas = [COFRE_TEXTURE, MESA_TEXTURE, COFRE_TEXTURE]
			escalas = [0.5, 0.58, 0.48]
		"nido_periferico", "nido_doble":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, -margen_y), Vector2(-margen_x, margen_y), Vector2(margen_x, margen_y)]
			texturas = [HONGO_LUMINOSO_ALTO, HONGO_LUMINOSO_MEDIANO, HONGO_LUMINOSO_ALTO, HONGO_LUMINOSO_PEQUENO]
			escalas = [1.0, 1.0, 1.0, 1.0]
		"carril_doble", "paso_quebrado", "zona_expuesta":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, margen_y)]
			texturas = [COFRE_TEXTURE, COFRE_TEXTURE]
			escalas = [0.5, 0.5]
		"mesa_operativa", "puesto_rocoso", "puesto_deposito":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, margen_y)]
			texturas = [MESA_DOCUMENTOS_TEXTURE, COFRE_TEXTURE]
			escalas = [0.72, 0.58]
		"palancas_separadas":
			puntos = [Vector2(-margen_x, margen_y), Vector2(margen_x, margen_y)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE]
			escalas = [0.75, 0.75]
		"deposito", "tesoro_expuesto", "tesoro_protegido":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, -margen_y), Vector2(-margen_x, margen_y), Vector2(margen_x, margen_y)]
			texturas = [COFRE_TEXTURE, COFRE_TEXTURE, COFRE_TEXTURE, COFRE_TEXTURE]
			escalas = [0.52, 0.52, 0.52, 0.52]
		"pedestales_triples", "pedestal_resguardado":
			puntos = [Vector2(-margen_x, 0), Vector2(0, -margen_y), Vector2(margen_x, 0)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE, PEDESTAL_TEXTURE]
			escalas = [0.8, 0.8, 0.8]
		"refugio_amplio", "altar_resguardado", "altar_abierto":
			puntos = [Vector2(-margen_x, margen_y), Vector2(margen_x, -margen_y)]
			texturas = [CAMA_TEXTURE, MESA_TEXTURE]
			escalas = [0.62, 0.62]
		"fractura_diagonal", "fractura_lateral", "pulso_central":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, margen_y), Vector2(-margen_x, margen_y)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE, COFRE_TEXTURE]
			escalas = [0.65, 0.65, 0.45]
		"salida_antigua", "salida_luminosa":
			puntos = [Vector2(-margen_x, -margen_y), Vector2(margen_x, -margen_y)]
			texturas = [PEDESTAL_TEXTURE, PEDESTAL_TEXTURE]
			escalas = [0.85, 0.85]
		_:
			return

	var rotacion := int(sala.get("rotacion_modulo", 0))
	for i in range(mini(puntos.size(), texturas.size())):
		var offset := puntos[i]
		for giro in range(rotacion):
			offset = Vector2(-offset.y, offset.x)
		# La rotación nunca debe desplazar una pieza fuera del perímetro útil
		# ni invadir el umbral de una puerta.
		offset.x = clampf(offset.x, -margen_x, margen_x)
		offset.y = clampf(offset.y, -margen_y, margen_y)
		var sprite := _colocar_sprite(texturas[i], centro + offset, escalas[i], -2)
		sprite.z_index = -2


func _dibujar_decoracion_sala(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var posiciones := [
		Vector2(-194, -126), Vector2(194, 122),
		Vector2(-188, 126), Vector2(188, -126),
		Vector2(-210, 0), Vector2(210, 0)
	]
	var texturas: Array[Texture2D] = [
		HONGO_LUMINOSO_ALTO,
		HONGO_LUMINOSO_MEDIANO,
		HONGO_LUMINOSO_PEQUENO
	]
	var cantidad := _rng.randi_range(2, 4)
	for i in range(cantidad):
		if posiciones.is_empty():
			break
		var indice_posicion := _rng.randi_range(0, posiciones.size() - 1)
		var offset: Vector2 = posiciones.pop_at(indice_posicion)
		var textura: Texture2D = texturas[_rng.randi_range(0, texturas.size() - 1)]
		var sprite := Sprite2D.new()
		sprite.texture = textura
		sprite.position = centro + offset
		sprite.z_index = -5
		add_child(sprite)






func _entrar_sala(id: String) -> void:
	var sala := _obtener_sala(id)
	if sala.is_empty():
		return
	# No modificar global_position ni velocity: el recorrido entre salas
	# es continuo y depende únicamente del movimiento del jugador.
	var sala_anterior_id := _sala_actual_id
	if sala_anterior_id != id:
		# La puerta de entrada permanece abierta hasta que el personaje
		# termina de cruzarla; después se cierra mientras el reto siga activo.
		_puerta_entrada_actual = "%s>%s" % [id, sala_anterior_id]
	_sala_actual_id = id
	var visitadas: Array = _estado_run.get("salas_visitadas", [])
	if not visitadas.has(id):
		visitadas.append(id)
	_estado_run["salas_visitadas"] = visitadas
	_guardar_progreso_run()
	Events.abismo_objective_changed.emit(_texto_objetivo_sala(sala))
	if bool(sala.get("resuelta", false)):
		return
	match str(sala.get("tipo", "")):
		"entrada":
			_completar_sala(0)
		"combate", "emboscada", "nido", "sello", "jefe":
			_iniciar_encuentro_sala(sala)
		"trampa":
			_iniciar_trampa()
		"anomalia":
			_iniciar_anomalia_ambiental()


func _texto_objetivo_sala(sala: Dictionary) -> String:
	if bool(sala.get("resuelta", false)):
		return ""
	match str(sala.get("tipo", "")):
		"combate", "emboscada", "nido", "sello", "jefe":
			return "Derrota a las criaturas"
		"trampa":
			return "Sobrevive a la trampa"
		"anomalia":
			return "Evita la anomalía"
		"mecanismo":
			return "Activa las palancas"
		"tesoro":
			return "Abre el cofre"
		"descanso":
			return "Descansa"
		"altar":
			return "Activa el altar"
		"comerciante":
			return "Compra una mejora"
		"reliquia":
			return "Activa un pedestal"
		"extraccion":
			return "Activa la salida"
		"evento":
			return "Reclama los fragmentos"
	return ""


func _configurar_aparicion_criaturas(sala: Dictionary) -> Dictionary:
	var tipo := str(sala.get("tipo", ""))
	var modulo := str(sala.get("modulo", ""))
	var cantidad := 2
	var vida_base := 18
	var nombres: Array[String] = ["Flaxis", "Waarin"]
	var jefe := tipo == "jefe"
	match tipo:
		"combate":
			cantidad = _rng.randi_range(2, 3)
			vida_base = _rng.randi_range(16, 20)
			nombres = ["Flaxis", "Waarin", "Zlish"]
		"emboscada":
			cantidad = _rng.randi_range(3, 4)
			vida_base = _rng.randi_range(12, 15)
			nombres = ["Zlish", "Flaxis", "Waarin"]
		"nido":
			cantidad = _rng.randi_range(2, 3)
			vida_base = _rng.randi_range(10, 13)
			nombres = ["Lesfleeng", "Lesfleeng", "Flaxis"]
		"sello":
			cantidad = _rng.randi_range(2, 3)
			vida_base = _rng.randi_range(18, 22)
			nombres = ["Waarin", "Zlish"]
		"jefe":
			cantidad = 1
			vida_base = 72
			nombres = ["Dramarias"]

	var formaciones := ["anillo", "flancos", "linea", "dispersa"]
	if modulo in ["paso_estrecho", "carril_doble"]:
		formaciones = ["linea", "flancos"]
	elif modulo in ["nido_doble", "nido_periferico"]:
		formaciones = ["flancos", "dispersa", "anillo"]
	elif modulo in ["arena_jefe_fragmentada", "restos_centrales"]:
		formaciones = ["flancos", "dispersa"]
	elif jefe:
		formaciones = ["anillo", "dispersa"]
	var formacion := str(formaciones[_rng.randi_range(0, formaciones.size() - 1)])
	return {
		"cantidad": cantidad,
		"vida_base": vida_base,
		"nombres": nombres,
		"jefe": jefe,
		"formacion": formacion,
		"rotacion": _rng.randf_range(0.0, TAU),
		"variacion_posicion": _rng.randf_range(0.85, 1.15)
	}


func _iniciar_encuentro_sala(sala: Dictionary) -> void:
	var aparicion: Dictionary = sala.get("aparicion", _configurar_aparicion_criaturas(sala))
	var nombres: Array = aparicion.get("nombres", ["Flaxis", "Waarin"])
	_iniciar_encuentro(
		int(aparicion.get("cantidad", 2)),
		int(aparicion.get("vida_base", 18)),
		nombres,
		bool(aparicion.get("jefe", false)),
		str(aparicion.get("formacion", "anillo")),
		float(aparicion.get("rotacion", 0.0)),
		float(aparicion.get("variacion_posicion", 1.0))
	)


func _iniciar_encuentro(cantidad: int, vida_base: int, nombres: Array, es_jefe: bool = false, formacion: String = "anillo", rotacion: float = 0.0, variacion_posicion: float = 1.0) -> void:
	_limpiar_enemigos()
	var sala := _obtener_sala(_sala_actual_id)
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var semiextension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
	var radio_x := minf(semiextension.x - 76.0, 142.0) * variacion_posicion
	var radio_y := minf(semiextension.y - 64.0, 112.0) * variacion_posicion
	for i in range(cantidad):
		var criatura := CREATURE_SCENE.instantiate() as Creature
		if not is_instance_valid(criatura):
			continue
		var nombre := str(nombres[i % nombres.size()])
		criatura.move_speed = 42.0 if es_jefe else 28.0 + float(i % 2) * 8.0
		criatura.mostrar_nombre_debug = false
		add_child(criatura)
		var angulo := rotacion + TAU * float(i) / float(maxi(cantidad, 1))
		var offset := Vector2.ZERO
		match formacion:
			"linea":
				offset = Vector2(lerpf(-radio_x, radio_x, float(i) / float(maxi(cantidad - 1, 1))), 0.0)
			"flancos":
				offset = Vector2(-radio_x if i % 2 == 0 else radio_x, sin(angulo) * radio_y * 0.72)
			"dispersa":
				var factor := 0.68 + 0.32 * float((i * 3) % maxi(cantidad, 1)) / float(maxi(cantidad - 1, 1))
				offset = Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y) * factor
			_:
				offset = Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y)
		if es_jefe:
			offset *= 1.12
		criatura.global_position = centro + offset
		criatura.configurar({
			"id": "abismo_%s_%d" % [_sala_actual_id, i],
			"nombre": nombre,
			"stats_dnd": {"hp_max": vida_base + i * 3, "defensa": 0}
		})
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
	var sala := _obtener_sala(_sala_actual_id)
	if str(sala.get("tipo", "")) == "nido" and int(sala.get("oleada", 0)) == 0:
		sala["oleada"] = 1
		_salas[int(_indice_sala[_sala_actual_id])] = sala
		var aparicion: Dictionary = sala.get("aparicion", {})
		var rotacion := float(aparicion.get("rotacion", 0.0)) + PI * 0.5
		_iniciar_encuentro(3, 14, ["Lesfleeng", "Flaxis", "Flaxis"], false, "flancos", rotacion, 0.9)
		return
	_completar_sala(8 if str(sala.get("tipo", "")) == "jefe" else 4)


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
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var ciclo := int(floor(_trampa_tiempo / 2.8))
	var fila_activa := posmod(ciclo, 3)
	var linea_y := centro.y - 80.0 + float(fila_activa) * 80.0
	var fase := fposmod(_trampa_tiempo, 2.8)
	if fase < 0.08 and int(sala.get("ultimo_aviso_trampa", -1)) != ciclo:
		_crear_onda_visual(centro, "fractura", linea_y)
		sala["ultimo_aviso_trampa"] = ciclo
		_salas[int(_indice_sala[_sala_actual_id])] = sala
	if fase > 1.15 and fase < 2.15 and is_instance_valid(_jugador):
		var semiextension: Vector2 = sala.get("semiextension", ROOM_HALF_SIZE)
		var dentro_x := absf(_jugador.global_position.x - centro.x) <= semiextension.x
		if dentro_x and absf(_jugador.global_position.y - linea_y) <= 28.0:
			if int(sala.get("ultimo_golpe_trampa", -1)) != ciclo:
				_jugador.take_damage(7, "trampa del Abismo")
				sala["ultimo_golpe_trampa"] = ciclo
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


func _generar_ofertas_reliquia() -> Array[String]:
	var disponibles: Array[String] = []
	for mejora in MEJORAS:
		var id := str(mejora.get("id", ""))
		if not _tiene_mejora(id):
			disponibles.append(id)
	var ofertas: Array[String] = []
	while not disponibles.is_empty() and ofertas.size() < 3:
		var indice := _rng.randi_range(0, disponibles.size() - 1)
		ofertas.append(str(disponibles.pop_at(indice)))
	return ofertas


func _dibujar_ofertas_reliquia(sala: Dictionary) -> void:
	var centro: Vector2 = sala.get("posicion", Vector2.ZERO)
	var ofertas: Array = sala.get("ofertas_reliquia", [])
	var posiciones := [Vector2(-112, 0), Vector2(0, 0), Vector2(112, 0)]
	for i in range(ofertas.size()):
		var posicion: Vector2 = centro + posiciones[i]
		_colocar_sprite(PEDESTAL_TEXTURE, posicion + Vector2(0, 18), 1.0)


func _elegir_reliquia_cercana(sala: Dictionary, centro: Vector2) -> void:
	var ofertas: Array = sala.get("ofertas_reliquia", [])
	if ofertas.is_empty():
		_sumar_fragmentos(3)
		_completar_sala(0)
		return
	var posiciones := [Vector2(-112, 0), Vector2(0, 0), Vector2(112, 0)]
	var elegido := -1
	var distancia := 84.0
	for i in range(ofertas.size()):
		var actual := _jugador.global_position.distance_to(centro + posiciones[i])
		if actual < distancia:
			distancia = actual
			elegido = i
	if elegido < 0:
		return
	_seleccionar_mejora(str(ofertas[elegido]))


func _crear_fragmento(posicion: Vector2, valor: int = 1) -> void:
	var recogible := Area2D.new()
	recogible.position = posicion
	var brillo := Polygon2D.new()
	var puntos := PackedVector2Array()
	for i in range(12):
		var angulo := TAU * float(i) / 12.0
		puntos.append(Vector2(cos(angulo), sin(angulo)) * 7.0)
	brillo.polygon = puntos
	brillo.color = Color(0.48, 0.83, 0.96)
	recogible.add_child(brillo)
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
	var centro: Vector2 = _obtener_sala(_sala_actual_id).get("posicion", Vector2.ZERO)
	for i in range(ondas):
		if not is_inside_tree():
			_resolviendo = false
			return
		var linea_y := centro.y + (80.0 if i % 2 == 0 else -80.0)
		_crear_onda_visual(centro, patron, linea_y)
		await get_tree().create_timer(1.25).timeout
		if is_instance_valid(_jugador):
			var recibe_dano := false
			var semiextension: Vector2 = _obtener_sala(_sala_actual_id).get("semiextension", ROOM_HALF_SIZE)
			if patron == "fractura":
				recibe_dano = absf(_jugador.global_position.y - linea_y) <= 42.0 and absf(_jugador.global_position.x - centro.x) <= semiextension.x
			else:
				recibe_dano = _jugador.global_position.distance_to(centro) <= ANOMALY_RADIUS
			if recibe_dano:
				_jugador.take_damage(dano, "anomalía del Abismo")
		await get_tree().create_timer(0.35).timeout
	_resolviendo = false
	_completar_sala(recompensa)


func _crear_onda_visual(centro: Vector2, patron: String = "pulso", linea_y: float = 0.0) -> void:
	var onda := Line2D.new()
	onda.width = 7.0
	onda.default_color = Color(0.62, 0.78, 0.98, 0.9)
	if patron == "fractura":
		var semiextension: Vector2 = _obtener_sala(_sala_actual_id).get("semiextension", ROOM_HALF_SIZE)
		onda.points = PackedVector2Array([Vector2(centro.x - semiextension.x, linea_y), Vector2(centro.x - 80.0, linea_y - 12.0), Vector2(centro.x + 40.0, linea_y + 10.0), Vector2(centro.x + semiextension.x, linea_y)])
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
	var bonus := 2 if _tiene_mejora("reserva") else 0
	_crear_fragmento(centro + Vector2(-36, -12), 2 + bonus)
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




func _seleccionar_mejora(id: String) -> void:
	var mejoras: Array = _estado_run.get("mejoras", [])
	if mejoras.has(id):
		return
	for mejora in MEJORAS:
		if str(mejora.get("id", "")) == id:
			Events.notification_pushed.emit("%s: %s" % [str(mejora.get("nombre", id)), str(mejora.get("descripcion", ""))])
			break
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
	_restaurar_reserva(18 + (10 if _tiene_mejora("vigor") else 0))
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
	Events.abismo_objective_changed.emit("")
	var fortuna := 1 if _tiene_mejora("fortuna") and recompensa > 0 else 0
	_sumar_fragmentos(recompensa + fortuna)
	if _tiene_mejora("eco"):
		_restaurar_reserva(4)
	if _tiene_mejora("brasa") and str(sala.get("tipo", "")) in ["combate", "emboscada", "nido", "sello", "jefe"] and is_instance_valid(_jugador):
		_jugador.heal(3)
	_estado_run["ruta"] = _serializar_ruta()
	_guardar_progreso_run()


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


func _obtener_puerta_geometria(origen_id: String, destino_id: String) -> Dictionary:
	var origen := _obtener_sala(origen_id)
	var destino := _obtener_sala(destino_id)
	if origen.is_empty() or destino.is_empty():
		return {}
	var origen_pos: Vector2 = origen.get("posicion", Vector2.ZERO)
	var destino_pos: Vector2 = destino.get("posicion", Vector2.ZERO)
	var direccion := destino_pos - origen_pos
	if direccion.is_zero_approx():
		return {}
	direccion = direccion.normalized()
	var semiextension: Vector2 = origen.get("semiextension", ROOM_HALF_SIZE)
	var mitad_x := ceili(semiextension.x / 32.0)
	var mitad_y := ceili(semiextension.y / 32.0)
	var distancia_x := INF if is_zero_approx(direccion.x) else float(mitad_x * 32) / absf(direccion.x)
	var distancia_y := INF if is_zero_approx(direccion.y) else float(mitad_y * 32) / absf(direccion.y)
	var centro := Vector2i(roundi(origen_pos.x / 32.0), roundi(origen_pos.y / 32.0))
	var celda: Vector2i
	var normal: Vector2i
	if distancia_x <= distancia_y:
		normal = Vector2i(signi(roundi(direccion.x)), 0)
		var desplazamiento_y := clampi(roundi(direccion.y * distancia_x / 32.0), -mitad_y, mitad_y)
		celda = Vector2i(centro.x + normal.x * mitad_x, centro.y + desplazamiento_y)
	else:
		normal = Vector2i(0, signi(roundi(direccion.y)))
		var desplazamiento_x := clampi(roundi(direccion.x * distancia_y / 32.0), -mitad_x, mitad_x)
		celda = Vector2i(centro.x + desplazamiento_x, centro.y + normal.y * mitad_y)
	return {"celda": celda, "normal": normal}


func _obtener_conexiones_sala(id: String) -> Array[String]:
	var conexiones: Array[String] = []
	var sala := _obtener_sala(id)
	if sala.is_empty():
		return conexiones
	for destino_variant in sala.get("salidas", []):
		var destino := str(destino_variant)
		if not conexiones.has(destino):
			conexiones.append(destino)
	for posible_origen in _salas:
		var salidas: Array = posible_origen.get("salidas", [])
		var origen_id := str(posible_origen.get("id", ""))
		if salidas.has(id) and not conexiones.has(origen_id):
			conexiones.append(origen_id)
	return conexiones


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
		"reliquia": return "Cámara de reliquias"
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
			"progreso": int(sala.get("progreso", 0)),
			"patron": str(sala.get("patron", "")),
			"ofertas_reliquia": sala.get("ofertas_reliquia", []).duplicate(true),
			"posicion": sala.get("posicion", Vector2.ZERO),
			"semiextension": sala.get("semiextension", ROOM_HALF_SIZE),
			"modulo": str(sala.get("modulo", "sala_abierta")),
			"rotacion_modulo": int(sala.get("rotacion_modulo", 0)),
			"aparicion": sala.get("aparicion", {}).duplicate(true),
			"salidas": sala.get("salidas", []).duplicate(true)
		})
	return resultado


func _guardar_progreso_run() -> void:
	_estado_run["sala_actual"] = _sala_actual_id
	_estado_run["fragmentos"] = int(_estado_run.get("fragmentos", 0))
	_estado_run["ruta"] = _serializar_ruta()
	GameState.world_state.flags["expedicion_abismo_estado"] = _estado_run.duplicate(true)

func _extraer() -> void:
	Events.abismo_objective_changed.emit("")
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
