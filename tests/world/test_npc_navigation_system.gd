extends Node

const NavigationScript = preload("res://scripts/world/npc/npc_navigation_system.gd")

var _malla_construida := false
var _cantidad_mallas := 0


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

	while navegacion._firma_revision_activa and limite.time_left > 0.0:
		await get_tree().process_frame

	if not _malla_construida or not navegacion.esta_lista():
		errores.append("La malla de Torres no terminó de construirse.")
	elif Engine.get_process_frames() - frames_inicio < 2:
		errores.append("La construcción de la malla no distribuyó sus consultas entre varios frames.")
	elif not navegacion._firma_colisiones_inicializada:
		errores.append("La firma de colisiones inicial no terminó de procesarse por lotes.")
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

	# Las formas de personajes móviles no pertenecen a la firma de obstáculos
	# estáticos: mover un NPC no debe programar una reconstrucción de la malla.
	var personaje_movil := CharacterBody2D.new()
	personaje_movil.name = "NPCMovilTest"
	personaje_movil.position = Vector2(120.0, 120.0)
	var forma_personaje := CollisionShape2D.new()
	var circulo_personaje := CircleShape2D.new()
	circulo_personaje.radius = 14.0
	forma_personaje.shape = circulo_personaje
	personaje_movil.add_child(forma_personaje)
	zona.add_child(personaje_movil)
	await get_tree().physics_frame

	var firma_base := navegacion._obtener_firma_colisiones(zona)
	var firma_puerta_cerrada := firma_base
	if firma_puerta_cerrada.is_empty():
		errores.append("La firma de colisiones no incluyó la puerta estática añadida.")

	personaje_movil.global_position += Vector2(48.0, 0.0)
	await get_tree().physics_frame
	var firma_tras_mover_npc := navegacion._obtener_firma_colisiones(zona)
	if firma_tras_mover_npc != firma_puerta_cerrada:
		errores.append("Mover un NPC no debe cambiar la firma de obstáculos estáticos.")

	forma_puerta.set_deferred("disabled", true)
	await get_tree().physics_frame
	var firma_puerta_abierta := navegacion._obtener_firma_colisiones(zona)
	if firma_puerta_abierta == firma_puerta_cerrada:
		errores.append("Desactivar la colisión de una puerta debe cambiar la firma de navegación.")

	# La firma se distribuye en lotes y no debe bloquear todo el frame.
	var obstaculo_revision := StaticBody2D.new()
	obstaculo_revision.name = "ObstaculoRevisionDiferida"
	var forma_revision := CollisionShape2D.new()
	var rect_revision := RectangleShape2D.new()
	rect_revision.size = Vector2(24.0, 24.0)
	forma_revision.shape = rect_revision
	obstaculo_revision.add_child(forma_revision)
	zona.add_child(obstaculo_revision)
	for indice_nodo in range(300):
		var nodo_auxiliar := Node2D.new()
		nodo_auxiliar.name = "NodoEscaneo_%d" % indice_nodo
		zona.add_child(nodo_auxiliar)

	for _tick in range(3):
		navegacion.actualizar(zona, 0.5)
		if navegacion._firma_revision_activa:
			errores.append("La navegación inició una revisión antes del intervalo configurado.")
			break
	navegacion.actualizar(zona, 0.5)
	if not navegacion._firma_revision_activa:
		errores.append("La navegación no inició la revisión al completar el intervalo.")
	else:
		await get_tree().process_frame
		if not navegacion._firma_revision_activa:
			errores.append("La revisión recorrió más de un lote completo en un solo frame.")
		var limite_revision := get_tree().create_timer(10.0)
		while navegacion._firma_revision_activa and limite_revision.time_left > 0.0:
			await get_tree().process_frame
		if navegacion._firma_revision_activa:
			errores.append("La revisión incremental de geometría no terminó.")
	if navegacion._tiempo_cambio_colisiones < 0.0:
		errores.append("La navegación no detectó una colisión tras completar la revisión incremental.")

	navegacion.invalidar()
	if navegacion.esta_lista():
		errores.append("Invalidar la navegación no limpió el estado de la malla.")

	# Una reconstrucción suspendida no debe publicar datos después de cambiar de zona.
	var zona_obsoleta := Node2D.new()
	zona_obsoleta.name = "TorresObsoletaTestZone"
	add_child(zona_obsoleta)
	navegacion.actualizar(zona_obsoleta, 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	navegacion.invalidar()

	var zona_actual := Node2D.new()
	zona_actual.name = "TorresCurrentTestZone"
	add_child(zona_actual)
	_malla_construida = false
	navegacion.actualizar(zona_actual, 0.5)
	var limite_restauracion := get_tree().create_timer(10.0)
	while not _malla_construida and limite_restauracion.time_left > 0.0:
		await get_tree().process_frame
	if not _malla_construida or not navegacion.esta_lista():
		errores.append("La navegación no reconstruyó la zona vigente.")
	elif navegacion._zona != zona_actual:
		errores.append("Una reconstrucción obsoleta reemplazó la zona vigente.")
	if _cantidad_mallas != 2:
		errores.append("Se publicó una malla obsoleta adicional: %d." % _cantidad_mallas)
	if errores.is_empty():
		print("NPCNavigationSystemIntegration: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("NPCNavigationSystemIntegration: FAIL: " + error)
	get_tree().quit(1)


func _al_construir_malla(_celdas_modificadas: Array[Vector2] = []) -> void:
	_cantidad_mallas += 1
	_malla_construida = true
