extends Node

const NavigationScript = preload("res://scripts/world/npc/npc_navigation_system.gd")

var _malla_construida := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var frames_inicio := Engine.get_process_frames()
	var zona := Node2D.new()
	zona.name = "TorresTestZone"
	add_child(zona)

	var navegacion := NavigationScript.new() as NPCNavigationSystem
	add_child(navegacion)
	navegacion.malla_reconstruida.connect(_al_construir_malla)

	if navegacion.actualizar(zona, 0.5):
		errores.append("La navegación no debe estar lista antes de construir la malla.")

	var limite := get_tree().create_timer(10.0)
	while not _malla_construida and limite.time_left > 0.0:
		await get_tree().process_frame

	if not _malla_construida or not navegacion.esta_lista():
		errores.append("La malla de Torres no terminó de construirse.")
	elif Engine.get_process_frames() - frames_inicio < 2:
		errores.append("La construcción de la malla no distribuyó sus consultas entre varios frames.")
	else:
		var origen := zona.to_global(Vector2(-1500.0, -1000.0))
		var destino := zona.to_global(Vector2(-1400.0, -1000.0))
		var ruta := navegacion.crear_ruta(origen, destino)
		if ruta.is_empty():
			errores.append("La navegación no encontró una ruta entre dos puntos libres.")
		elif ruta[-1].distance_to(destino) > 0.1:
			errores.append("La ruta terminó en una celda cercana en vez del destino físico exacto.")

	# Los cambios de una puerta deben invalidar la firma de geometría. La
	# reconstrucción se agrupa en el siguiente ciclo de actualización, evitando
	# ejecutar una reconstrucción completa por cada cambio de colisión.
	var puerta := StaticBody2D.new()
	puerta.name = "PuertaDinamicaTest"
	var forma_puerta := CollisionShape2D.new()
	var rectangulo_puerta := RectangleShape2D.new()
	rectangulo_puerta.size = Vector2(32.0, 32.0)
	forma_puerta.shape = rectangulo_puerta
	puerta.add_child(forma_puerta)
	zona.add_child(puerta)
	await get_tree().physics_frame
	var firma_puerta_cerrada := navegacion._obtener_firma_colisiones(zona)
	if firma_puerta_cerrada == navegacion._firma_colisiones:
		errores.append("Añadir una colisión de puerta debe cambiar la firma de navegación.")

	forma_puerta.set_deferred("disabled", true)
	await get_tree().physics_frame
	var firma_puerta_abierta := navegacion._obtener_firma_colisiones(zona)
	if firma_puerta_abierta == firma_puerta_cerrada:
		errores.append("Desactivar la colisión de una puerta debe cambiar la firma de navegación.")

	navegacion.invalidar()
	if navegacion.esta_lista():
		errores.append("Invalidar la navegación no limpió el estado de la malla.")

	if errores.is_empty():
		print("NPCNavigationSystemIntegration: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("NPCNavigationSystemIntegration: FAIL: " + error)
	get_tree().quit(1)


func _al_construir_malla(_celdas_modificadas: Array[Vector2] = []) -> void:
	_malla_construida = true
