extends Node

const NPCSchedule = preload("res://scripts/world/npc/npc_schedule_system.gd")
const NPCNavigation = preload("res://scripts/world/npc/npc_navigation_system.gd")
const ReinoTorresScript = preload("res://scripts/world/kingdoms/reino_torres.gd")
const InteriorControllerScript = preload("res://scripts/world/kingdoms/torres_interior_controller.gd")


class TorresInteriorStub extends Node2D:
	var _jugador: Node2D = null
	var _interior_activo := false
	var _entrada_interior_id := ""
	var _capa_interior: Node2D = null
	var _camara_interior: Camera2D = null
	var _interior_ancho_actual := 512.0
	var _interior_alto_actual := 320.0
	var _interior_centro_y_actual := 0.0

	func _obtener_entrada_por_id(_entrada_id: String) -> Dictionary:
		return {}

	func _obtener_posicion_entrada_global(_entrada: Dictionary) -> Vector2:
		return Vector2.ZERO

	func _obtener_posada_system() -> Node:
		return null


func _ready() -> void:
	var errores: Array[String] = []
	if NPCNavigation.ORIGEN_MAPA != Vector2(-1664.0, -1088.0):
		errores.append("El origen de navegación no coincide con el mapa ampliado de Torres.")
	if NPCNavigation.TAMANO_MALLA != Vector2i(104, 68):
		errores.append("La malla de navegación no cubre las 104 x 68 celdas de Torres.")

	# Cada punto de rutina más el desplazamiento de 28 px debe coincidir
	# con la posición real de la entrada publicada por ReinoTorres.
	var puertas_esperadas: Dictionary = {
		"panaderia": Vector2(-360.0, -58.0),
		"posada": Vector2(360.0, -53.0),
		"forja": Vector2(-500.0, 242.0),
		"cuartel": Vector2(520.0, -362.0),
		"registro": Vector2(1480.0, 61.0),
		"casa_comercio": Vector2(500.0, 246.0),
		"archivo_real": Vector2(-170.0, -217.0),
		"sala_consejo": Vector2(170.0, -212.0),
		"casa_estudio": Vector2(-520.0, -365.0),
		"casa_elian": Vector2(700.0, -296.0),
		"casa_bruna": Vector2(-1000.0, -296.0),
		"casa_darven": Vector2(850.0, -296.0),
		"casa_saira": Vector2(1000.0, -296.0),
		"casa_narel": Vector2(-850.0, -296.0),
		"castillo": Vector2(0.0, -738.0)
	}
	for clave in puertas_esperadas:
		var entrada_variant: Variant = NPCSchedule.ENTRADAS_INTERIORES.get(clave, {})
		if not entrada_variant is Dictionary:
			errores.append("Falta la entrada de rutina: " + clave)
			continue
		var entrada: Dictionary = entrada_variant
		var destino: Vector2 = entrada.get("pos", Vector2.ZERO) + Vector2(0.0, 28.0)
		if destino.distance_to(puertas_esperadas[clave]) > 0.1:
			errores.append("La ruta de " + clave + " no termina en su puerta real.")

	# Las habitaciones normales tienen cuatro plazas base. Si llegan más
	# habitantes, cada uno debe recibir una posición propia, sin volver al inicio.
	var posiciones_base: Array[Vector2] = [
		Vector2(-90.0, 20.0), Vector2(85.0, 20.0),
		Vector2(-10.0, -5.0), Vector2(135.0, 70.0)
	]
	var posiciones_asignadas: Array[Vector2] = []
	for indice in range(12):
		var posicion: Vector2 = ReinoTorresScript.obtener_posicion_npc_interior(indice, posiciones_base)
		for previa in posiciones_asignadas:
			if posicion.distance_to(previa) < 24.0:
				errores.append("Dos habitantes comparten espacio interior en el índice %d." % indice)
				break
		posiciones_asignadas.append(posicion)

	_comprobar_controlador_interior(errores)
	if errores.is_empty():
		print("NPCScheduleTorresNavigationBounds: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("NPCScheduleTorresNavigationBounds: FAIL: " + error)
	get_tree().quit(1)

func _comprobar_controlador_interior(errores: Array[String]) -> void:
	var torres := TorresInteriorStub.new()
	add_child(torres)
	var jugador := Node2D.new()
	jugador.position = Vector2(12.0, 24.0)
	torres.add_child(jugador)
	torres._jugador = jugador
	torres._interior_activo = true

	var controlador := InteriorControllerScript.new() as Node
	controlador.call("configurar", torres)
	torres.add_child(controlador)
	controlador.set("_posicion_exterior", Vector2(340.0, -120.0))

	var npc := CharacterBody2D.new()
	npc.collision_layer = 4
	npc.collision_mask = 2
	npc.add_to_group("interactable")
	torres.add_child(npc)

	controlador.call("desactivar_colision_npc_exterior", npc)
	if npc.collision_layer != 0 or npc.collision_mask != 0:
		errores.append("El controlador debe retirar temporalmente las colisiones de NPC exteriores.")
	controlador.call("restaurar_colision_npc", npc)
	if npc.collision_layer != 4 or npc.collision_mask != 2:
		errores.append("El controlador debe restaurar las capas y máscaras originales del NPC.")

	controlador.call("_ocultar_npcs_exteriores", [npc])
	if npc.visible or npc.is_in_group("interactable"):
		errores.append("Ocultar el exterior debe retirar visibilidad e interacción de los NPC.")
	controlador.call("_restaurar_npcs_exteriores", [npc])
	if not npc.visible or not npc.is_in_group("interactable"):
		errores.append("Salir del interior debe restaurar la visibilidad y la interacción previa.")

	var estado: Dictionary = controlador.call("obtener_estado_guardado")
	var posicion_interior: Dictionary = estado.get("posicion_interior", {})
	var posicion_exterior: Dictionary = estado.get("posicion_exterior", {})
	if not bool(estado.get("interior_activo", false)):
		errores.append("El estado guardado debe conservar si el jugador está dentro.")
	if float(posicion_interior.get("x", -1.0)) != 12.0 or float(posicion_interior.get("y", -1.0)) != 24.0:
		errores.append("El estado guardado debe conservar la posición del jugador dentro del edificio.")
	if float(posicion_exterior.get("x", -1.0)) != 340.0 or float(posicion_exterior.get("y", -1.0)) != -120.0:
		errores.append("El estado guardado debe conservar la posición exterior de regreso.")

	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_edificio_id", "panaderia")
	if not ReinoTorresScript.npc_ha_llegado_a_entrada(npc, "panaderia"):
		errores.append("El adaptador estático debe delegar la comprobación de llegada al controlador.")
	if ReinoTorresScript.npc_ha_llegado_a_entrada(npc, "forja"):
		errores.append("Un NPC no debe figurar como llegado a otra entrada.")
