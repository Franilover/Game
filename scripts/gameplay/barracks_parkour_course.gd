extends Node2D
class_name BarracksParkourCourse

signal solicitar_regreso

const SALTUS_PLAYER_SCRIPT: Script = preload("res://scripts/world/expeditions/saltus_player.gd")
const PLAYER_VISUAL_SCENE: PackedScene = preload("res://scenes/characters/player_visual.tscn")
const BOSQUE_TEXTURE: Texture2D = preload("res://assets/tilesets/Bosque.png")
const CIELO_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/Cielo.png")
const MONTANA_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/Montaña.png")
const BOSQUE_LEJANO: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/Bosque lejano.png")
const BOSQUE_MEDIO: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/BOSQUE medio.png")
const BOSQUE_CERCA: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/Bosque cerca.png")
const CHECKPOINT_TEXTURE: Texture2D = preload("res://assets/art/kingdom/Saltus/2D Section/Flor Checkpoint.png")

const TILE_REGION := Rect2i(64, 32, 32, 32)
const TILE_SIZE := 32
const GRAVEDAD_CAIDA := 900.0

var _jugador: CharacterBody2D
var _curso_id := "basico"
var _longitud := 1900.0
var _checkpoint := Vector2(100.0, 390.0)
var _tiempo := 0.0
var _terminado := false
var _temporizador: Label
var _estado: Label
var _mejor_checkpoint := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func iniciar_curso(curso_id: String, apariencia: Dictionary = {}) -> void:
	_curso_id = curso_id
	_configurar_curso()
	_crear_fondo()
	_crear_terreno()
	_crear_jugador(apariencia)
	_crear_meta()
	_crear_interfaz()
	print("Cuartel Parkour: curso Saltus cargado | curso=", _curso_id, " | longitud=", _longitud)


func _configurar_curso() -> void:
	match _curso_id:
		"tecnico":
			_longitud = 2250.0
			_checkpoint = Vector2(100.0, 390.0)
		"avanzado":
			_longitud = 2600.0
			_checkpoint = Vector2(100.0, 390.0)
		_:
			_curso_id = "basico"
			_longitud = 1900.0
			_checkpoint = Vector2(100.0, 390.0)


func _crear_fondo() -> void:
	var cielo := ColorRect.new()
	cielo.color = Color("#9AB8B0")
	cielo.position = Vector2(-200.0, -500.0)
	cielo.size = Vector2(_longitud + 500.0, 1100.0)
	cielo.z_index = -120
	add_child(cielo)
	_crear_capa_fondo(CIELO_TEXTURE, -300.0, -100, 2.0)
	_crear_capa_fondo(MONTANA_TEXTURE, 190.0, -90, 2.0)
	_crear_capa_fondo(BOSQUE_LEJANO, 265.0, -80, 2.0)
	_crear_capa_fondo(BOSQUE_MEDIO, 320.0, -70, 2.0)
	_crear_capa_fondo(BOSQUE_CERCA, 370.0, -60, 2.0)


func _crear_capa_fondo(textura: Texture2D, y: float, z: int, escala: float) -> void:
	if textura == null:
		return
	var ancho := textura.get_width() * escala
	var cantidad := ceili((_longitud + 600.0) / maxf(ancho, 1.0)) + 1
	for indice in range(cantidad):
		var fondo := Sprite2D.new()
		fondo.texture = textura
		fondo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fondo.centered = false
		fondo.position = Vector2(-200.0 + indice * ancho, y)
		fondo.scale = Vector2.ONE * escala
		fondo.z_index = z
		add_child(fondo)


func _plataformas_curso() -> Array[Vector3]:
	match _curso_id:
		"tecnico":
			return [
				Vector3(270, 450, 420), Vector3(760, 450, 260), Vector3(1120, 450, 260),
				Vector3(1510, 450, 280), Vector3(1980, 450, 500),
				Vector3(500, 340, 150), Vector3(700, 285, 130), Vector3(980, 350, 130),
				Vector3(1250, 300, 140), Vector3(1510, 245, 140), Vector3(1780, 330, 150)
			]
		"avanzado":
			return [
				Vector3(260, 450, 330), Vector3(690, 450, 180), Vector3(1050, 450, 180),
				Vector3(1460, 450, 220), Vector3(1900, 450, 180), Vector3(2350, 450, 420),
				Vector3(500, 350, 120), Vector3(700, 280, 120), Vector3(930, 220, 120),
				Vector3(1180, 310, 120), Vector3(1420, 240, 120), Vector3(1660, 180, 120),
				Vector3(1880, 290, 120), Vector3(2100, 350, 120)
			]
		_:
			return [
				Vector3(300, 450, 560), Vector3(820, 450, 360), Vector3(1320, 450, 420),
				Vector3(1750, 450, 400), Vector3(450, 350, 160), Vector3(700, 300, 160),
				Vector3(1000, 360, 160), Vector3(1250, 300, 160), Vector3(1510, 350, 160)
			]


func _crear_terreno() -> void:
	for plataforma in _plataformas_curso():
		_crear_plataforma(Vector2(plataforma.x, plataforma.y), plataforma.z)
	if _curso_id != "basico":
		_crear_pared(Vector2(1120.0, 365.0), Vector2(24.0, 170.0))
	if _curso_id == "avanzado":
		_crear_pared(Vector2(1740.0, 315.0), Vector2(24.0, 270.0))
	_crear_peligros()
	_crear_checkpoint(Vector2(1050.0, 420.0), 1) if _curso_id != "basico" else null
	_crear_checkpoint(Vector2(1800.0, 420.0), 2) if _curso_id == "avanzado" else null


func _crear_plataforma(centro: Vector2, ancho: float) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.position = centro
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(ancho, 32.0)
	colision.shape = forma
	cuerpo.add_child(colision)
	add_child(cuerpo)
	var cantidad := maxi(1, ceili(ancho / TILE_SIZE))
	for indice in range(cantidad):
		var tile := Sprite2D.new()
		tile.texture = BOSQUE_TEXTURE
		tile.region_enabled = true
		tile.region_rect = TILE_REGION
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.position = Vector2(centro.x - ancho * 0.5 + indice * TILE_SIZE + TILE_SIZE * 0.5, centro.y)
		add_child(tile)


func _crear_pared(centro: Vector2, tamano: Vector2) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.position = centro
	cuerpo.collision_layer = 1
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = tamano
	colision.shape = forma
	cuerpo.add_child(colision)
	add_child(cuerpo)
	for y in range(ceili(tamano.y / TILE_SIZE)):
		var tile := Sprite2D.new()
		tile.texture = BOSQUE_TEXTURE
		tile.region_enabled = true
		tile.region_rect = TILE_REGION
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.position = Vector2(centro.x, centro.y - tamano.y * 0.5 + y * TILE_SIZE + TILE_SIZE * 0.5)
		add_child(tile)


func _crear_peligros() -> void:
	var posiciones: Array[float] = [610.0, 1055.0, 1540.0]
	if _curso_id == "tecnico":
		posiciones = [555.0, 940.0, 1310.0, 1690.0]
	elif _curso_id == "avanzado":
		posiciones = [470.0, 850.0, 1240.0, 1640.0, 2050.0]
	for x in posiciones:
		var peligro := Area2D.new()
		peligro.position = Vector2(x, 420.0)
		peligro.collision_layer = 0
		peligro.collision_mask = 2
		var colision := CollisionShape2D.new()
		var forma := RectangleShape2D.new()
		forma.size = Vector2(44.0, 26.0)
		colision.shape = forma
		peligro.add_child(colision)
		peligro.body_entered.connect(_al_tocar_peligro)
		add_child(peligro)
		var espinas := Polygon2D.new()
		espinas.color = Color("#6E5942")
		espinas.polygon = PackedVector2Array([Vector2(-22, 12), Vector2(-11, -10), Vector2(0, 12), Vector2(11, -10), Vector2(22, 12)])
		peligro.add_child(espinas)


func _crear_checkpoint(posicion: Vector2, indice: int) -> void:
	var checkpoint := Area2D.new()
	checkpoint.position = posicion
	checkpoint.collision_layer = 0
	checkpoint.collision_mask = 2
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(30.0, 80.0)
	colision.shape = forma
	checkpoint.add_child(colision)
	checkpoint.body_entered.connect(_al_activar_checkpoint.bind(posicion, indice))
	add_child(checkpoint)
	var marca := Sprite2D.new()
	marca.texture = CHECKPOINT_TEXTURE
	marca.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marca.position = Vector2(0.0, -12.0)
	marca.scale = Vector2(2.0, 2.0)
	checkpoint.add_child(marca)


func _crear_jugador(apariencia: Dictionary) -> void:
	_jugador = SALTUS_PLAYER_SCRIPT.new() as CharacterBody2D
	_jugador.name = "SaltusPlayerEntrenamiento"
	_jugador.position = Vector2(100.0, 390.0)
	_jugador.collision_layer = 2
	_jugador.collision_mask = 1
	var forma := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 9.0
	capsule.height = 28.0
	forma.position = Vector2(0.0, -11.0)
	forma.shape = capsule
	_jugador.add_child(forma)
	_jugador.add_child(PLAYER_VISUAL_SCENE.instantiate())
	var camara := Camera2D.new()
	camara.position = Vector2(0.0, -35.0)
	camara.position_smoothing_enabled = true
	camara.position_smoothing_speed = 5.5
	var origen_global := global_position
	camara.limit_left = int(origen_global.x)
	camara.limit_right = int(origen_global.x + _longitud)
	camara.limit_top = int(origen_global.y - 450.0)
	camara.limit_bottom = int(origen_global.y + 540.0)
	_jugador.add_child(camara)
	add_child(_jugador)
	# Main/GameCamera se desactiva al iniciar la sesión; esta debe ser la
	# cámara activa del viewport y arrancar centrada en el spawn del curso.
	camara.enabled = true
	camara.make_current()
	camara.reset_smoothing()
	camara.global_position = _jugador.global_position + camara.position
	_jugador.call_deferred("configurar_apariencia_visual", apariencia)


func _crear_meta() -> void:
	var meta := Area2D.new()
	meta.position = Vector2(_longitud - 80.0, 405.0)
	meta.collision_layer = 0
	meta.collision_mask = 2
	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(36.0, 90.0)
	colision.shape = forma
	meta.add_child(colision)
	meta.body_entered.connect(_al_llegar_meta)
	add_child(meta)
	var bandera := Polygon2D.new()
	bandera.color = Color("#D5C38D")
	bandera.polygon = PackedVector2Array([Vector2(0, -40), Vector2(36, -30), Vector2(0, -18)])
	meta.add_child(bandera)


func _crear_interfaz() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 20
	add_child(capa)
	var panel := PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.custom_minimum_size = Vector2(250.0, 72.0)
	capa.add_child(panel)
	var columna := VBoxContainer.new()
	panel.add_child(columna)
	var titulo := Label.new()
	titulo.text = "AGILIDAD · " + _curso_id.to_upper()
	columna.add_child(titulo)
	_temporizador = Label.new()
	_temporizador.text = "Tiempo: 0.00 s"
	columna.add_child(_temporizador)
	_estado = Label.new()
	_estado.text = "Mover: A/D o flechas · Saltar: ESPACIO · Dash: SHIFT · Agarre: CTRL"
	columna.add_child(_estado)
	var salir := Button.new()
	salir.text = "Abandonar circuito"
	salir.pressed.connect(func(): solicitar_regreso.emit())
	columna.add_child(salir)


func _process(delta: float) -> void:
	if _terminado or not is_instance_valid(_jugador):
		return
	_tiempo += delta
	if is_instance_valid(_temporizador):
		_temporizador.text = "Tiempo: %.2f s" % _tiempo
	if _jugador.global_position.y > global_position.y + 720.0:
		_reaparecer_checkpoint()


func _al_tocar_peligro(cuerpo: Node2D) -> void:
	if cuerpo != _jugador or _terminado:
		return
	_reaparecer_checkpoint()


func _al_activar_checkpoint(cuerpo: Node2D, posicion: Vector2, indice: int) -> void:
	if cuerpo != _jugador or indice <= _mejor_checkpoint:
		return
	_mejor_checkpoint = indice
	_checkpoint = Vector2(posicion.x, posicion.y - 48.0)
	if is_instance_valid(_estado):
		_estado.text = "Punto de control %d activado." % indice


func _reaparecer_checkpoint() -> void:
	var checkpoint_global := to_global(_checkpoint)
	_jugador.global_position = checkpoint_global
	_jugador.velocity = Vector2.ZERO
	_jugador.visible = true
	if _jugador.has_method("restaurar_tras_reaparicion"):
		_jugador.call("restaurar_tras_reaparicion", checkpoint_global)


func _al_llegar_meta(cuerpo: Node2D) -> void:
	if cuerpo != _jugador or _terminado:
		return
	_terminado = true
	_jugador.set_physics_process(false)
	if is_instance_valid(_estado):
		_estado.text = "Circuito completado · %.2f segundos" % _tiempo
	if is_instance_valid(_temporizador):
		_temporizador.text = "Tiempo final: %.2f s" % _tiempo
	var panel := get_node_or_null("CanvasLayer/PanelContainer/VBoxContainer")
	if panel is VBoxContainer:
		var volver := Button.new()
		volver.text = "Volver al Cuartel"
		volver.pressed.connect(func(): solicitar_regreso.emit())
		panel.add_child(volver)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		solicitar_regreso.emit()
		get_viewport().set_input_as_handled()
