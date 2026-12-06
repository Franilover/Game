extends Node

const FOREST_SCENE: PackedScene = preload("res://scenes/story/bosque_susurra.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var valido := true
	var bosque := FOREST_SCENE.instantiate() as Node3D
	add_child(bosque)
	await get_tree().process_frame

	var entorno := bosque.get_node_or_null("WorldEnvironment") as WorldEnvironment
	valido = _comprobar(
		is_instance_valid(entorno) and is_instance_valid(entorno.environment)
		and entorno.environment.fog_enabled and entorno.environment.fog_depth_enabled
		and entorno.environment.fog_depth_end <= 18.0,
		"La historia debe limitar la visibilidad con niebla de profundidad."
	) and valido
	var arboleda := bosque.get_node_or_null("Arboleda") as Node3D
	valido = _comprobar(is_instance_valid(arboleda), "La historia debe contener Arboleda.") and valido
	if not is_instance_valid(arboleda):
		get_tree().quit(1)
		return

	var arboles := 0
	for nodo in arboleda.get_children():
		if not nodo is Sprite3D or not nodo.name.begins_with("Arbol"):
			continue
		arboles += 1
		var arbol := nodo as Sprite3D
		var imagen := arbol.texture.get_image() if is_instance_valid(arbol.texture) else null
		valido = _comprobar(
			imagen != null,
			"Debe poder leerse la textura para anclar " + arbol.name
		) and valido
		if imagen != null:
			var rect := imagen.get_used_rect()
			var esperado := (
				float(rect.position.y + rect.size.y) - float(arbol.texture.get_height()) * 0.5
			) * arbol.pixel_size * absf(arbol.scale.y)
			valido = _comprobar(
				is_equal_approx(arbol.position.y, esperado),
				arbol.name + " no está anclado al borde opaco inferior de su textura."
			) and valido

		var cuerpo := arboleda.get_node_or_null(String(arbol.name) + "_Colision") as StaticBody3D
		valido = _comprobar(
			is_instance_valid(cuerpo),
			arbol.name + " no tiene cuerpo físico."
		) and valido
		if is_instance_valid(cuerpo):
			valido = _comprobar(
				cuerpo.collision_layer == 1 and cuerpo.get_node_or_null("CollisionShape3D") is CollisionShape3D,
				arbol.name + " no tiene una colisión en la capa del jugador."
			) and valido
			var forma := cuerpo.get_node("CollisionShape3D") as CollisionShape3D
			valido = _comprobar(
				forma.shape is CapsuleShape3D and is_equal_approx(forma.position.y - (forma.shape as CapsuleShape3D).height * 0.5, 0.0),
				arbol.name + " tiene una cápsula que no apoya sobre el suelo."
			) and valido

	valido = _comprobar(arboles == 12, "Se esperaban los 12 árboles definidos en la escena.") and valido
	var jugador := bosque.get_node_or_null("Jugador") as FirstPerson3DController
	valido = _comprobar(
		is_instance_valid(jugador) and (jugador.collision_mask & 1) == 1,
		"El jugador debe detectar la capa física de los árboles."
	) and valido

	await get_tree().physics_frame
	if is_instance_valid(jugador):
		var arbol_prueba := arboleda.get_node_or_null("Arbol01") as Sprite3D
		if is_instance_valid(arbol_prueba):
			var inicio := Vector3(arbol_prueba.position.x, 2.0, arbol_prueba.position.z)
			var fin := Vector3(arbol_prueba.position.x, -0.5, arbol_prueba.position.z)
			var consulta := PhysicsRayQueryParameters3D.create(inicio, fin)
			consulta.collision_mask = jugador.collision_mask
			var impacto := bosque.get_world_3d().direct_space_state.intersect_ray(consulta)
			var cuerpo_prueba := arboleda.get_node_or_null("Arbol01_Colision")
			valido = _comprobar(
				impacto.get("collider") == cuerpo_prueba,
				"El raycast físico del jugador no detecta la colisión de Arbol01."
			) and valido

	if valido:
		print("BosqueTreeCollisionContract: PASS")
	get_tree().quit(0 if valido else 1)


func _comprobar(condicion: bool, mensaje: String) -> bool:
	if not condicion:
		push_error("BosqueTreeCollisionContract: FAIL: " + mensaje)
	return condicion
