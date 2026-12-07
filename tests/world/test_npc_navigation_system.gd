extends Node

const NavigationScript = preload("res://scripts/world/npc/npc_navigation_system.gd")

var _reconstrucciones := 0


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
	while _reconstrucciones < 1 and limite.time_left > 0.0:
		await get_tree().process_frame

	if _reconstrucciones < 1 or not navegacion.esta_lista():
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

	# Simula una puerta/obstáculo que aparece y luego se abre. La firma de
	# colisiones debe invalidar la malla en ambos cambios, sin sondear AStar
	# desde la rutina de cada NPC.
	var puerta := StaticBody2D.new()
	puerta.name = "PuertaDinamicaTest"
	var forma_puerta := CollisionShape2D.new()
	var rectangulo_puerta := RectangleShape2D.new()
	rectangulo_puerta.size = Vector2(32.0, 32.0)
	forma_puerta.shape = rectangulo_puerta
	puerta.add_child(forma_puerta)
	zona.add_child(puerta)
	await get_tree().physics_frame
	var firma_con_puerta := navegacion._obtener_firma_colisiones(zona)
	if firma_con_puerta == navegacion._firma_colisiones:
		errores.append("La firma de colisiones debe registrar una puerta nueva.")
	for _i in range(4):
		navegacion.actualizar(zona, 0.5)
		await get_tree().physics_frame
	var limite_puerta := get_tree().create_timer(10.0)
	while _reconstrucciones < 2 and limite_puerta.time_left > 0.0:
		await get_tree().process_frame
	print("NPCNavigationSystemIntegration DEBUG puerta: reconstrucciones=", _reconstrucciones, " lista=", navegacion.esta_lista(), " firma_actual=", navegacion._obtener_firma_colisiones(zona) == navegacion._firma_colisiones)
	if _reconstrucciones < 2 or not navegacion.esta_lista():
		errores.append("Añadir una colisión de puerta debe reconstruir la malla y habilitar una nueva navegación.")

	var firma_puerta_cerrada := navegacion._obtener_firma_colisiones(zona)
	forma_puerta.set_deferred("disabled", true)
	await get_tree().physics_frame
	var firma_puerta_abierta := navegacion._obtener_firma_colisiones(zona)
	if firma_puerta_cerrada == firma_puerta_abierta:
		errores.append("La firma de colisiones debe registrar cuando se desactiva la colisión de una puerta.")
	for _i in range(4):
		navegacion.actualizar(zona, 0.5)
		await get_tree().physics_frame
	var limite_apertura := get_tree().create_timer(10.0)
	while _reconstrucciones < 3 and limite_apertura.time_left > 0.0:
		await get_tree().process_frame
	print("NPCNavigationSystemIntegration DEBUG apertura: reconstrucciones=", _reconstrucciones, " lista=", navegacion.esta_lista(), " firma_actual=", navegacion._obtener_firma_colisiones(zona) == navegacion._firma_colisiones)
	if _reconstrucciones < 3 or not navegacion.esta_lista():
		errores.append("Abrir la puerta debe detectar el cambio de colisión y reconstruir la malla.")
			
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


func _al_construir_malla() -> void:
	_reconstrucciones += 1
