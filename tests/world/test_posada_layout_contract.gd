extends Node

const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")
const PosadaSystemScript = preload("res://scripts/world/kingdoms/posada_system.gd")

var _errores: Array[String] = []


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	_comprobar_huella_alpha_y_transformacion()
	_comprobar_registro_muebles_base()
	_comprobar_restricciones_de_colocacion()
	_comprobar_expansion_habitacion()
	_comprobar_rechazo_de_arrastre()
	await _comprobar_apertura_de_puerta()
	if _errores.is_empty():
		print("PosadaLayoutContract: PASS")
		get_tree().quit(0)
		return
	for error in _errores:
		push_error("PosadaLayoutContract: FAIL: " + error)
	get_tree().quit(1)


func _comprobar_huella_alpha_y_transformacion() -> void:
	var imagen := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	imagen.fill_rect(Rect2i(4, 2, 8, 12), Color.WHITE)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(imagen)
	sprite.centered = true
	sprite.position = Vector2(100.0, 50.0)
	sprite.scale = Vector2(2.0, 1.0)
	var cuarto := Node2D.new()
	add_child(cuarto)
	cuarto.add_child(sprite)
	var controlador := ReinoTorresScript.new()
	controlador.call("_registrar_huella_mueble_posada", sprite, sprite.texture)
	var huella := ReinoTorresScript.obtener_rectangulo_huella_mueble(sprite, cuarto)
	_comprobar(huella.position.distance_to(Vector2(92.0, 44.0)) < 0.01, "La huella debe respetar el margen transparente y la escala del sprite.")
	_comprobar(huella.size.distance_to(Vector2(16.0, 12.0)) < 0.01, "La huella debe transformar el tamaño real del área opaca.")
	controlador.free()
	cuarto.queue_free()


func _comprobar_registro_muebles_base() -> void:
	var sistema := PosadaSystemScript.new() as Node
	add_child(sistema)
	var cuarto := Node2D.new()
	add_child(cuarto)
	var imagen := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	var textura := ImageTexture.create_from_image(imagen)

	var cama := Sprite2D.new()
	cama.name = "CamaHabitacionPropia"
	cama.texture = textura
	cama.centered = true
	cuarto.add_child(cama)
	var reserva_cama := bool(sistema.call(
		"registrar_mueble_base_posada", cama, cama.name, textura, Vector2(10.0, 20.0)
	))
	_comprobar(reserva_cama, "Posada debe conservar la interacción dedicada de la cama propia.")
	_comprobar(bool(cama.get_meta("posada_mueble_ocupa_espacio", false)), "La cama propia debe registrar una huella ocupable.")
	_comprobar(bool(cama.get_meta("posada_mueble_editable", false)), "La cama propia debe seguir siendo editable.")
	_comprobar(str(cama.get_meta("posada_mueble_id", "")) == "cama", "La cama propia debe conservar su ID canónico.")
	_comprobar(cama.get_meta("posada_posicion_base", Vector2.ZERO) == Vector2(10.0, 20.0), "La cama debe guardar su posición base.")

	var cofre := Sprite2D.new()
	cofre.name = "CofreHabitacionPropia"
	cofre.texture = textura
	cuarto.add_child(cofre)
	var reserva_cofre := bool(sistema.call(
		"registrar_mueble_base_posada", cofre, cofre.name, textura, Vector2(30.0, 40.0)
	))
	_comprobar(reserva_cofre, "Posada debe conservar la interacción dedicada del cofre propio.")
	_comprobar(str(cofre.get_meta("posada_mueble_id", "")) == "cofre", "El cofre propio debe conservar su ID canónico.")

	var mostrador := Sprite2D.new()
	mostrador.name = "MostradorRecepcion"
	mostrador.texture = textura
	cuarto.add_child(mostrador)
	var reserva_mostrador := bool(sistema.call(
		"registrar_mueble_base_posada", mostrador, mostrador.name, textura, Vector2(50.0, 60.0)
	))
	_comprobar(not reserva_mostrador, "El mobiliario común no debe reservar una interacción de cama/cofre.")
	_comprobar(bool(mostrador.get_meta("posada_mueble_ocupa_espacio", false)), "El mobiliario común de Posada también debe registrar su huella.")
	_comprobar(not bool(mostrador.get_meta("posada_mueble_editable", false)), "El mostrador común no debe volverse editable por accidente.")

	sistema.free()
	cuarto.free()


func _comprobar_restricciones_de_colocacion() -> void:
	var limites := Rect2(Vector2(75.0, -245.0), Vector2(260.0, 200.0))
	var pasillo := Rect2(Vector2(182.0, -245.0), Vector2(46.0, 200.0))
	var obstaculos: Array[Rect2] = []
	var libre := Rect2(Vector2(105.0, -200.0), Vector2(32.0, 28.0))
	_comprobar(ReinoTorresScript.validar_rectangulo_mueble_posada(libre, limites, obstaculos, pasillo), "Debe aceptar una posición libre dentro de la habitación.")
	_comprobar(not ReinoTorresScript.validar_rectangulo_mueble_posada(Rect2(Vector2(195.0, -180.0), Vector2(20.0, 20.0)), limites, obstaculos, pasillo), "Debe proteger el corredor de acceso.")
	_comprobar(not ReinoTorresScript.validar_rectangulo_mueble_posada(Rect2(Vector2(70.0, -180.0), Vector2(30.0, 20.0)), limites, obstaculos, pasillo), "Debe rechazar muebles fuera de los márgenes de pared.")
	obstaculos.append(Rect2(Vector2(108.0, -198.0), Vector2(30.0, 30.0)))
	_comprobar(not ReinoTorresScript.validar_rectangulo_mueble_posada(libre, limites, obstaculos, pasillo), "Debe rechazar solapamientos con la huella de otros muebles.")
	var obstaculos_cercanos: Array[Rect2] = [Rect2(Vector2(139.0, -200.0), Vector2(30.0, 30.0))]
	_comprobar(not ReinoTorresScript.validar_rectangulo_mueble_posada(libre, limites, obstaculos_cercanos, pasillo), "Debe conservar una separación mínima entre muebles aunque sus imágenes no se toquen.")


func _comprobar_expansion_habitacion() -> void:
	var base := Vector2(1024.0, 576.0)
	var borde_inferior_base := 288.0
	for nivel in range(3):
		var geometria := ReinoTorresScript.calcular_geometria_expansion_posada(base, nivel)
		var dimensiones: Vector2 = geometria.get("dimensiones", Vector2.ZERO)
		var desplazamiento: Vector2 = geometria.get("desplazamiento", Vector2.ZERO)
		var limites: Rect2 = geometria.get("limites", Rect2())
		var extra := float(nivel) * 80.0
		var parte_superior_habitacion := -245.0 - extra
		_comprobar(is_equal_approx(dimensiones.x, base.x), "La ampliación no debe cambiar el ancho del edificio.")
		_comprobar(is_equal_approx(dimensiones.y, base.y + extra), "Cada nivel debe añadir 80 px de altura útil.")
		_comprobar(is_equal_approx(limites.end.y, borde_inferior_base), "La ampliación debe conservar el borde inferior y el acceso.")
		_comprobar(limites.position.y <= parte_superior_habitacion, "El suelo/perímetro ampliado debe cubrir toda la habitación del jugador.")
		_comprobar(is_equal_approx(desplazamiento.y, -extra * 0.5), "El centro del interior debe desplazarse hacia arriba para preservar la entrada.")


func _comprobar_rechazo_de_arrastre() -> void:
	var original := Vector2(100.0, 120.0)
	var propuesta := Vector2(210.0, -180.0)
	_comprobar(
		ReinoTorresScript.resolver_posicion_arrastre_mueble_posada(original, propuesta, false) == original,
		"Rechazar una ubicación inválida debe devolver el mueble a su posición original."
	)
	_comprobar(
		ReinoTorresScript.resolver_posicion_arrastre_mueble_posada(original, propuesta, true) == propuesta,
		"Una ubicación válida debe conservar el destino propuesto."
	)


func _comprobar_apertura_de_puerta() -> void:
	var cuarto := Node2D.new()
	add_child(cuarto)
	var puerta := _crear_cuerpo_con_colision("PuertaHabitacionPropia", cuarto)
	var visual := Sprite2D.new()
	visual.name = "PuertaVisual"
	puerta.add_child(visual)
	for nombre in ["HabitacionMuroInferiorO_205", "HabitacionMuroInferiorE_205"]:
		_crear_cuerpo_con_colision(nombre, cuarto)
	_comprobar(ReinoTorresScript.aplicar_apertura_puerta_habitacion(cuarto), "La acción de abrir debe reconocer la puerta de la habitación.")
	await get_tree().physics_frame
	var forma_puerta := puerta.get_node_or_null("CollisionShape2D") as CollisionShape2D
	_comprobar(is_instance_valid(forma_puerta), "La puerta de prueba debe contener una forma de colisión.")
	if is_instance_valid(forma_puerta):
		_comprobar(puerta.collision_layer == 0 and forma_puerta.disabled, "Abrir la puerta debe retirar la colisión de la hoja.")
	for nombre in ["HabitacionMuroInferiorO_205", "HabitacionMuroInferiorE_205"]:
		var muro := cuarto.get_node(nombre) as StaticBody2D
		var forma_muro := muro.get_node_or_null("CollisionShape2D") as CollisionShape2D
		_comprobar(is_instance_valid(forma_muro), "Cada tramo lateral debe conservar su forma de colisión.")
		if is_instance_valid(forma_muro):
			_comprobar(muro.collision_layer == 1 and not forma_muro.disabled, "Abrir la puerta no debe desactivar los tramos laterales del muro.")
	cuarto.queue_free()


func _crear_cuerpo_con_colision(nombre: String, padre: Node) -> StaticBody2D:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	var forma := CollisionShape2D.new()
	forma.name = "CollisionShape2D"
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = Vector2(40.0, 16.0)
	forma.shape = rectangulo
	cuerpo.add_child(forma)
	padre.add_child(cuerpo)
	return cuerpo


func _comprobar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		_errores.append(mensaje)
