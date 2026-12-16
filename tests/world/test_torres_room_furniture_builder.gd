extends Node

const BUILDER = preload("res://scripts/world/kingdoms/torres_room_furniture_builder.gd")


class RoomBuilderStub extends Node2D:
	var muebles: Array[String] = []
	var decoracion: Array[String] = []
	var estaciones: Array[String] = []
	var pasillos_posada := 0
	var puestos_comercio := 0

	func _agregar_sprite_mueble(
		padre: Node,
		nombre: String,
		textura: Texture2D,
		posicion: Vector2,
		escala: Vector2 = Vector2.ONE,
		z: int = 1,
		flip_h: bool = false
	) -> void:
		var sprite := Sprite2D.new()
		sprite.name = nombre
		sprite.texture = textura
		sprite.position = posicion
		sprite.scale = escala
		sprite.z_index = z
		sprite.flip_h = flip_h
		padre.add_child(sprite)
		muebles.append(nombre)

	func _agregar_sprite_decorativo(
		padre: Node,
		nombre: String,
		textura: Texture2D,
		posicion: Vector2,
		escala: Vector2 = Vector2.ONE,
		z: int = 1
	) -> void:
		var sprite := Sprite2D.new()
		sprite.name = nombre
		sprite.texture = textura
		sprite.position = posicion
		sprite.scale = escala
		sprite.z_index = z
		padre.add_child(sprite)
		decoracion.append(nombre)

	func _agregar_estacion_posada(_padre: Node, _posicion: Vector2) -> void:
		estaciones.append("posada")

	func _construir_pasillo_posada(_cuarto: Node2D) -> void:
		pasillos_posada += 1

	func _agregar_estacion_edificio(_padre: Node, tipo: String, _texto: String, _posicion: Vector2) -> void:
		estaciones.append(tipo)

	func _agregar_puesto_comercio(_padre: Node, vendedor: String, _posicion: Vector2) -> void:
		puestos_comercio += 1
		estaciones.append("puesto:" + vendedor)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var texturas := _crear_texturas_prueba()
	_comprobar_panaderia(texturas, errores)
	_comprobar_posada(texturas, errores)
	_comprobar_forja(texturas, errores)
	_comprobar_vivienda_y_clinica(texturas, errores)
	_comprobar_comercio(texturas, errores)
	if errores.is_empty():
		print("TorresRoomFurnitureBuilder: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("TorresRoomFurnitureBuilder: FAIL: " + error)
	get_tree().quit(1)


func _crear_texturas_prueba() -> Dictionary:
	var imagen := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	imagen.fill(Color.WHITE)
	var textura := ImageTexture.create_from_image(imagen)
	var resultado := {}
	for clave in [
		"mesa_documentos", "mesa", "asiento", "armario", "horno",
		"estanteria_pan", "mesa_platos", "silla_derecha", "silla_frente",
		"cofre", "cama", "yunque"
	]:
		resultado[clave] = textura
	return resultado


func _comprobar_panaderia(texturas: Dictionary, errores: Array[String]) -> void:
	var reino := RoomBuilderStub.new()
	var cuarto := Node2D.new()
	BUILDER.construir(cuarto, "panaderia", reino, texturas)
	for nombre in ["Horno", "EstanteriaPan0", "EstanteriaPan3", "Mostrador", "MesaAmasado", "SillaPanadero", "AlmacenHarina"]:
		if not reino.muebles.has(nombre):
			errores.append("La panadería perdió el mueble %s." % nombre)
	var horno := cuarto.get_node_or_null("Horno") as Sprite2D
	if is_instance_valid(horno):
		if horno.position != Vector2(-190.0, -78.0) or horno.scale != Vector2(1.8, 1.8):
			errores.append("El horno de la panadería cambió de posición o escala.")
	else:
		errores.append("La panadería no creó el horno.")
	cuarto.free()
	reino.free()


func _comprobar_posada(texturas: Dictionary, errores: Array[String]) -> void:
	var reino := RoomBuilderStub.new()
	var cuarto := Node2D.new()
	BUILDER.construir(cuarto, "posada", reino, texturas)
	for nombre in ["MostradorRecepcion", "ArmarioPosada", "Mesa0", "SillaMesa0", "Mesa1", "SillaMesa1"]:
		if not reino.muebles.has(nombre):
			errores.append("La posada perdió el mueble %s." % nombre)
	if reino.estaciones.count("posada") != 1:
		errores.append("La posada debe crear una única estación de recepción.")
	if reino.pasillos_posada != 1:
		errores.append("La distribución de la posada debe construir su pasillo una vez.")
	cuarto.free()
	reino.free()


func _comprobar_forja(texturas: Dictionary, errores: Array[String]) -> void:
	var reino := RoomBuilderStub.new()
	var cuarto := Node2D.new()
	BUILDER.construir(cuarto, "forja", reino, texturas)
	for nombre in ["Hogar", "Yunque", "BancoHerramientas", "MesaInspeccionEquipo", "AlmacenForja"]:
		if not reino.muebles.has(nombre):
			errores.append("La forja perdió el mueble %s." % nombre)
	if not reino.estaciones.has("horno") or not reino.estaciones.has("forja"):
		errores.append("La forja debe conservar las estaciones de fundición y reparación.")
	cuarto.free()
	reino.free()


func _comprobar_vivienda_y_clinica(texturas: Dictionary, errores: Array[String]) -> void:
	var reino_vivienda := RoomBuilderStub.new()
	var vivienda := Node2D.new()
	BUILDER.construir(vivienda, "vivienda", reino_vivienda, texturas)
	for nombre in ["Cama", "Armario", "Mesa", "Silla", "Fogon", "Arcon"]:
		if not reino_vivienda.muebles.has(nombre):
			errores.append("La vivienda perdió el mueble %s." % nombre)
	vivienda.free()
	reino_vivienda.free()

	var reino_clinica := RoomBuilderStub.new()
	var clinica := Node2D.new()
	BUILDER.construir(clinica, "clinica", reino_clinica, texturas)
	for nombre in ["CamaAtencionClinicaOeste", "CamaAtencionClinicaEste"]:
		if not reino_clinica.decoracion.has(nombre):
			errores.append("La clínica perdió la cama decorativa %s." % nombre)
	if reino_clinica.muebles.has("CamaAtencionClinicaOeste") or reino_clinica.muebles.has("CamaAtencionClinicaEste"):
		errores.append("Las camas de clínica no deben convertirse en camas interactivas de descanso.")
	clinica.free()
	reino_clinica.free()


func _comprobar_comercio(texturas: Dictionary, errores: Array[String]) -> void:
	var reino := RoomBuilderStub.new()
	var cuarto := Node2D.new()
	BUILDER.construir(cuarto, "comercio", reino, texturas)
	for nombre in ["EstanteriaMercanciaOeste", "EstanteriaMercanciaEste", "MesaRecepcionImportaciones", "MesaClasificacionMercancia"]:
		if not reino.muebles.has(nombre):
			errores.append("Casa de Comercio perdió el mueble %s." % nombre)
	if reino.puestos_comercio != 1 or not reino.estaciones.has("puesto:Saira"):
		errores.append("Casa de Comercio debe conservar el puesto contextual de Saira.")
	cuarto.free()
	reino.free()
