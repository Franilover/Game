extends Node
## Controla el ciclo de interiores de Torres y la presencia, colisiones y refugio de NPC.

const NPC_SCHEDULE_SYSTEM_SCRIPT = preload("res://scripts/world/npc/npc_schedule_system.gd")
const POSICIONES_NPC_CASTILLO_INTERIOR: Array[Vector2] = [
	Vector2(-210.0, -140.0), Vector2(-150.0, -140.0),
	Vector2(-90.0, -140.0), Vector2(90.0, -140.0),
	Vector2(150.0, -140.0), Vector2(210.0, -140.0),
	Vector2(-225.0, -70.0), Vector2(-165.0, -70.0),
	Vector2(165.0, -70.0), Vector2(225.0, -70.0),
	Vector2(-225.0, 5.0), Vector2(-165.0, 5.0),
	Vector2(165.0, 5.0), Vector2(225.0, 5.0),
	Vector2(-225.0, 80.0), Vector2(-165.0, 80.0),
	Vector2(165.0, 80.0), Vector2(225.0, 80.0),
	Vector2(-180.0, 135.0), Vector2(-120.0, 135.0),
	Vector2(120.0, 135.0), Vector2(180.0, 135.0)
]
const POSICIONES_NPC_INTERIOR: Array[Vector2] = [
	Vector2(-90.0, 20.0), Vector2(85.0, 20.0),
	Vector2(-10.0, -5.0), Vector2(135.0, 70.0)
]

var _torres: Node2D = null
var _posicion_exterior: Vector2 = Vector2.ZERO
var _visibilidad_exterior: Dictionary = {}
var _visibilidad_npcs_exterior: Dictionary = {}
var _contenedor_npcs_exterior: Node = null
var _estados_colision_exterior: Dictionary = {}
var _limites_camara_anteriores: Dictionary = {}

var _jugador: Node2D:
	get:
		return _torres.get("_jugador") as Node2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_jugador", value)
var _interior_activo: bool:
	get:
		return bool(_torres.get("_interior_activo")) if is_instance_valid(_torres) else false
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_activo", value)
var _entrada_interior_id: String:
	get:
		return str(_torres.get("_entrada_interior_id")) if is_instance_valid(_torres) else ""
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_entrada_interior_id", value)
var _capa_interior: Node2D:
	get:
		return _torres.get("_capa_interior") as Node2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_capa_interior", value)
var _camara_interior: Camera2D:
	get:
		return _torres.get("_camara_interior") as Camera2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_camara_interior", value)
var _interior_ancho_actual: float:
	get:
		return float(_torres.get("_interior_ancho_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_ancho_actual", value)
var _interior_alto_actual: float:
	get:
		return float(_torres.get("_interior_alto_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_alto_actual", value)
var _interior_centro_y_actual: float:
	get:
		return float(_torres.get("_interior_centro_y_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_centro_y_actual", value)


func configurar(torres: Node2D) -> void:
	_torres = torres


func obtener_posicion_exterior() -> Vector2:
	return _posicion_exterior


func _obtener_entrada_por_id(entrada_id: String) -> Dictionary:
	if not is_instance_valid(_torres):
		return {}
	var resultado: Variant = _torres.call("_obtener_entrada_por_id", entrada_id)
	if resultado is Dictionary:
		return resultado
	return {}


func _obtener_posicion_entrada_global(entrada: Dictionary) -> Vector2:
	if not is_instance_valid(_torres):
		return Vector2.ZERO
	var posicion: Vector2 = _torres.call("_obtener_posicion_entrada_global", entrada)
	return posicion


func _obtener_posada_system() -> Node:
	if not is_instance_valid(_torres):
		return null
	return _torres.call("_obtener_posada_system") as Node


func _entrar_al_interior(entrada: Dictionary) -> void:
	if _interior_activo or not is_instance_valid(_jugador):
		return
	_ocultar_npcs_exteriores(get_tree().get_nodes_in_group("torres_game_npc"))
	_posicion_exterior = _jugador.global_position
	_entrada_interior_id = str(entrada.get("id", ""))
	_visibilidad_exterior.clear()
	_estados_colision_exterior.clear()
	for child: Node in _torres.get_children():
		if child == _capa_interior:
			continue
		if child is CanvasItem:
			_visibilidad_exterior[child.get_instance_id()] = (child as CanvasItem).visible
			(child as CanvasItem).visible = false
	_guardar_y_desactivar_colisiones(self)
	_capa_interior.visible = true
	_capa_interior.process_mode = Node.PROCESS_MODE_INHERIT
	_torres.call("_construir_habitacion", entrada)
	if _entrada_interior_id == "posada":
		_obtener_posada_system().call("_crear_control_editor_posada")
	_ubicar_npcs_del_edificio_en_interior(entrada)
	_jugador.global_position = _torres.to_global(Vector2(0, 70))
	_limitar_camara_a_interior()
	_interior_activo = true


## Registra NPCs creados después de entrar a un edificio. La entidad sigue
## perteneciendo al contenedor exterior y debe permanecer oculta/no interactuable
## hasta que el jugador vuelva a salir del interior.
func desactivar_colision_npc_exterior(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CollisionObject2D:
		return
	var cuerpo := npc as CollisionObject2D
	if not npc.has_meta("rutina_colision_original"):
		npc.set_meta("rutina_colision_original", {
			"layer": cuerpo.collision_layer,
			"mask": cuerpo.collision_mask
		})
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 0


func restaurar_colision_npc(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CollisionObject2D:
		return
	var estado_variant: Variant = npc.get_meta("rutina_colision_original", {})
	if not estado_variant is Dictionary:
		return
	var estado := estado_variant as Dictionary
	var cuerpo := npc as CollisionObject2D
	cuerpo.collision_layer = int(estado.get("layer", cuerpo.collision_layer))
	cuerpo.collision_mask = int(estado.get("mask", cuerpo.collision_mask))
	npc.remove_meta("rutina_colision_original")


func _restaurar_formas_colision_npc(npc: Node) -> void:
	if not is_instance_valid(npc):
		return
	for forma_variant in npc.find_children("*", "CollisionShape2D", true, false):
		if not forma_variant is CollisionShape2D:
			continue
		var forma := forma_variant as CollisionShape2D
		var deshabilitada := bool(_estados_colision_exterior.get(forma.get_instance_id(), forma.disabled))
		forma.set_deferred("disabled", deshabilitada)
	for poligono_variant in npc.find_children("*", "CollisionPolygon2D", true, false):
		if not poligono_variant is CollisionPolygon2D:
			continue
		var poligono := poligono_variant as CollisionPolygon2D
		var deshabilitado := bool(_estados_colision_exterior.get(poligono.get_instance_id(), poligono.disabled))
		poligono.set_deferred("disabled", deshabilitado)


func _guardar_estado_visibilidad_npc(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is CanvasItem:
		return
	var visual := npc as CanvasItem
	var instance_id := visual.get_instance_id()
	if _visibilidad_npcs_exterior.has(instance_id):
		return
	_visibilidad_npcs_exterior[instance_id] = {
		"visible": visual.visible,
		"interactable": npc.is_in_group("interactable")
	}


func registrar_npc_materializado(npc: Node) -> void:
	if not _interior_activo or not is_instance_valid(npc):
		return
	_guardar_estado_visibilidad_npc(npc)
	if _contenedor_npcs_exterior == null:
		_contenedor_npcs_exterior = npc.get_parent()
	if is_instance_valid(_contenedor_npcs_exterior) and npc.get_parent() != _contenedor_npcs_exterior:
		npc.reparent(_contenedor_npcs_exterior, true)
	desactivar_colision_npc_exterior(npc)
	if npc is CanvasItem:
		(npc as CanvasItem).visible = false
	npc.remove_from_group("interactable")
	# Si el habitante aparece mientras el jugador está dentro del mismo
	# edificio al que ya llegó como refugio, incorporarlo a esa habitación.
	# En cualquier otro caso permanece oculto en el exterior hasta que el
	# jugador salga, como el resto de entidades exteriores.
	if npc_ha_llegado_a_entrada(npc, _entrada_interior_id):
		var entrada_refugio := _obtener_entrada_por_id(_entrada_interior_id)
		if not entrada_refugio.is_empty():
			_ubicar_npcs_del_edificio_en_interior(entrada_refugio)


func _ocultar_npcs_exteriores(npcs: Array) -> void:
	_visibilidad_npcs_exterior.clear()
	for npc in npcs:
		if not is_instance_valid(npc) or not npc is CanvasItem:
			continue
		if _contenedor_npcs_exterior == null:
			_contenedor_npcs_exterior = npc.get_parent()
		_guardar_estado_visibilidad_npc(npc)
		(npc as CanvasItem).visible = false
		# Ocultarlo no basta: el sistema de clics sigue encontrándolo
		# mientras pertenezca al grupo interactable.
		npc.remove_from_group("interactable")


func _restaurar_npcs_exteriores(npcs: Array) -> void:
	for npc in npcs:
		if not is_instance_valid(npc) or not npc is CanvasItem:
			continue
		var visual := npc as CanvasItem
		var sigue_dentro := bool(npc.get_meta("rutina_en_edificio", false))
		var estado_variant: Variant = _visibilidad_npcs_exterior.get(visual.get_instance_id(), {})
		var visible_antes := not sigue_dentro
		var interactuable_antes := npc is Creature
		if estado_variant is Dictionary:
			var estado := estado_variant as Dictionary
			visible_antes = bool(estado.get("visible", visible_antes))
			interactuable_antes = bool(estado.get("interactable", interactuable_antes))
		if sigue_dentro:
			desactivar_colision_npc_exterior(npc)
		else:
			restaurar_colision_npc(npc)
		visual.visible = not sigue_dentro and visible_antes
		if visual.visible and interactuable_antes:
			npc.add_to_group("interactable")
		else:
			npc.remove_from_group("interactable")
	_visibilidad_npcs_exterior.clear()


func refugiar_npc_en_edificio(npc: Node, entrada_id: String) -> bool:
	if not is_instance_valid(npc) or not npc is Creature or not npc.is_in_group("torres_game_npc"):
		return false
	var entrada := _obtener_entrada_por_id(entrada_id)
	if entrada.is_empty():
		return false
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	if is_instance_valid(movimiento):
		movimiento.detener_por_rutina()
	npc.set_meta("rutina_en_edificio", true)
	npc.set_meta("rutina_edificio_id", entrada_id)
	npc.set_meta("rutina_en_transito", false)
	npc.remove_meta("viajando")
	if _interior_activo and _entrada_interior_id == entrada_id:
		_ubicar_npcs_del_edificio_en_interior(entrada)
	else:
		desactivar_colision_npc_exterior(npc)
		npc.visible = false
		npc.remove_from_group("interactable")
	return true


## Al terminar la emergencia, devuelve al habitante al exterior y permite que
## su horario normal se calcule desde su posición real.
func liberar_npc_de_refugio(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc is Creature:
		return
	var entrada_id := str(npc.get_meta("rutina_edificio_id", ""))
	var entrada := _obtener_entrada_por_id(entrada_id)
	if is_instance_valid(_capa_interior) and _capa_interior.is_ancestor_of(npc):
		_devolver_npc_al_exterior(npc)
	elif not entrada.is_empty():
		npc.global_position = _obtener_posicion_entrada_global(entrada) + Vector2(0.0, 28.0)
		restaurar_colision_npc(npc)
		_restaurar_formas_colision_npc(npc)
		npc.visible = not _interior_activo
		if npc.visible:
			npc.add_to_group("interactable")
	npc.remove_meta("rutina_en_edificio")
	npc.remove_meta("rutina_edificio_id")
	npc.set_meta("rutina_en_transito", false)


func sincronizar_npcs_del_interior() -> void:
	if not _interior_activo:
		return
	var entrada := _obtener_entrada_por_id(_entrada_interior_id)
	if not entrada.is_empty():
		_ubicar_npcs_del_edificio_en_interior(entrada)


static func npc_ha_llegado_a_entrada(npc: Node, entrada_id: String) -> bool:
	return (
		is_instance_valid(npc)
		and bool(npc.get_meta("rutina_en_edificio", false))
		and str(npc.get_meta("rutina_edificio_id", "")) == entrada_id
	)


## Distribuye habitantes adicionales sin reutilizar las cuatro plazas base.
## Las filas extra se mantienen dentro del área útil de las habitaciones normales.
static func obtener_posicion_npc_interior(indice: int, posiciones_base: Array[Vector2]) -> Vector2:
	var indice_seguro := maxi(indice, 0)
	if indice_seguro < posiciones_base.size():
		return posiciones_base[indice_seguro]
	var extra := indice_seguro - posiciones_base.size()
	var columnas: Array[float] = [-180.0, -60.0, 60.0, 180.0]
	var columna := posmod(extra, columnas.size())
	var fila := int(extra / columnas.size())
	return Vector2(columnas[columna], 112.0 + fila * 34.0)


func _ubicar_npcs_del_edificio_en_interior(entrada: Dictionary) -> void:
	var entrada_id := str(entrada.get("id", ""))
	var cuarto := _capa_interior.get_node_or_null("Habitacion_" + entrada_id) as Node2D
	if not is_instance_valid(cuarto):
		return
	# El castillo reúne a muchos más habitantes que una vivienda normal.
	# Los distribuimos alrededor del perímetro, dejando libre el centro y las
	# dos mesas para que puedan circular y conversar sin formar una pila.
	# Sólo los NPC que ya alcanzaron el umbral pueden materializarse aquí.
	var indice := 0
	for npc in get_tree().get_nodes_in_group("torres_game_npc"):
		if not is_instance_valid(npc) or not npc is Node2D:
			continue
		var ya_asignado_a_esta_puerta := npc_ha_llegado_a_entrada(npc, entrada_id)
		# Tener este edificio como destino no significa haber llegado. Si el
		# jugador entra mientras el NPC sigue caminando, permanece en el mundo
		# exterior (oculto junto al resto del exterior) y conserva su ruta y
		# posición. Sólo entra en la habitación tras alcanzar físicamente el
		# umbral y quedar marcado por NPCScheduleSystem.
		if not ya_asignado_a_esta_puerta:
			continue
		# La sincronización puede ejecutarse cada ciclo de horarios. No reiniciar
		# la posición ni interrumpir paseos de NPCs que ya están en esta sala.
		if ya_asignado_a_esta_puerta and npc.get_parent() == cuarto:
			# El NPC ya ocupa una plaza de la habitación. Contarlo evita que
			# otro habitante que acaba de llegar reciba la misma coordenada.
			indice += 1
			continue
		if npc.get_parent() != cuarto:
			npc.reparent(cuarto, true)
		restaurar_colision_npc(npc)
		_restaurar_formas_colision_npc(npc)
		NPC_SCHEDULE_SYSTEM_SCRIPT.normalizar_npc_tras_reubicacion_interior(npc)
		npc.set_meta("rutina_en_edificio", true)
		npc.set_meta("rutina_edificio_id", entrada_id)
		npc.set_meta("rutina_en_transito", false)
		npc.remove_meta("viajando")
		if entrada_id == "castillo":
			npc.datos["actividad_actual"] = "conversando con los demás"
			npc.set_meta("actividad_actual", "conversando con los demás")
		var actor := npc as Node2D
		if entrada_id == "castillo":
			if indice < POSICIONES_NPC_CASTILLO_INTERIOR.size():
				actor.position = POSICIONES_NPC_CASTILLO_INTERIOR[indice]
			else:
				# Respaldo para reuniones con más asistentes que plazas
				# predefinidas: añade filas laterales sin reutilizar coordenadas.
				var extra := indice - POSICIONES_NPC_CASTILLO_INTERIOR.size()
				var columna := posmod(extra, 6)
				var fila := int(extra / 6)
				var lado := -1.0 if columna < 3 else 1.0
				var desplazamiento := posmod(columna, 3) * 52.0
				actor.position = Vector2(lado * (105.0 + desplazamiento), -20.0 + fila * 42.0)
		elif entrada_id == "panaderia":
			var nombre_panaderia := (npc as Creature).get_nombre_visual().strip_edges().to_lower()
			match nombre_panaderia:
				"elian":
					actor.position = Vector2(-42.0, 34.0)
				"ivo":
					actor.position = Vector2(42.0, 34.0)
				_:
					actor.position = obtener_posicion_npc_interior(indice, POSICIONES_NPC_INTERIOR)
		else:
			actor.position = obtener_posicion_npc_interior(indice, POSICIONES_NPC_INTERIOR)
		actor.visible = true
		# Los NPC trasladados al cuarto sí pueden recibir interacciones.
		npc.add_to_group("interactable")
		indice += 1


func teletransportar_jugador_a_npc(npc: Node) -> bool:
	if not is_instance_valid(npc) or not is_instance_valid(_jugador):
		return false
	if not npc.is_in_group("torres_game_npc"):
		return false

	var esta_en_edificio := bool(npc.get_meta("rutina_en_edificio", false))
	var edificio_destino := str(npc.get_meta("rutina_edificio_id", ""))
	if _interior_activo and esta_en_edificio and _entrada_interior_id == edificio_destino:
		_jugador.global_position = (npc as Node2D).global_position + Vector2(42.0, 28.0)
		return true

	# Salir del interior actual antes de cambiar de edificio o ir al exterior.
	if _interior_activo:
		_salir_del_interior()

	if esta_en_edificio:
		var entrada := _obtener_entrada_por_id(edificio_destino)
		if entrada.is_empty():
			return false
		_entrar_al_interior(entrada)
		if not _interior_activo or not is_instance_valid(npc):
			return false
		_jugador.global_position = (npc as Node2D).global_position + Vector2(42.0, 28.0)
		return true

	if not npc is Node2D:
		return false
	_jugador.global_position = (npc as Node2D).global_position + Vector2(36.0, 24.0)
	return true


func sacar_npc_del_interior(npc: Node) -> void:
	if not is_instance_valid(npc) or _contenedor_npcs_exterior == null:
		return
	if not is_instance_valid(_capa_interior) or not _capa_interior.is_ancestor_of(npc):
		return
	_devolver_npc_al_exterior(npc)


func _devolver_npc_al_exterior(npc: Node, desplazamiento_lateral: float = 0.0) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_contenedor_npcs_exterior):
		return
	var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
	var entrada := _obtener_entrada_por_id(edificio_id)
	npc.reparent(_contenedor_npcs_exterior, true)
	desactivar_colision_npc_exterior(npc)
	if not entrada.is_empty() and npc is Node2D:
		(npc as Node2D).global_position = (
			_obtener_posicion_entrada_global(entrada)
			+ Vector2(desplazamiento_lateral, 28.0)
		)
	if npc is CanvasItem:
		(npc as CanvasItem).visible = false
	npc.remove_from_group("interactable")


func _devolver_npcs_del_interior_al_exterior(npcs: Array) -> void:
	if not is_instance_valid(_contenedor_npcs_exterior) or not is_instance_valid(_capa_interior):
		return
	# Agrupar por puerta y repartir en una fila lateral. Sin esto, los
	# habitantes de una misma habitación reaparecen en una sola coordenada.
	var grupos_por_entrada: Dictionary = {}
	for npc in npcs:
		if not is_instance_valid(npc) or not _capa_interior.is_ancestor_of(npc):
			continue
		var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
		if not grupos_por_entrada.has(edificio_id):
			grupos_por_entrada[edificio_id] = []
		grupos_por_entrada[edificio_id].append(npc)
	for edificio_id in grupos_por_entrada:
		var grupo: Array = grupos_por_entrada[edificio_id]
		grupo.sort_custom(func(a: Node, b: Node) -> bool:
			return a.get_instance_id() < b.get_instance_id()
		)
		for indice in range(grupo.size()):
			var desplazamiento := (float(indice) - float(grupo.size() - 1) * 0.5) * 40.0
			_devolver_npc_al_exterior(grupo[indice], desplazamiento)


func _salir_del_interior() -> void:
	if not _interior_activo or not is_instance_valid(_jugador):
		return
	var posada_system := _obtener_posada_system()
	if is_instance_valid(posada_system):
		posada_system.call("al_salir_del_interior")
	var npcs_actuales := get_tree().get_nodes_in_group("torres_game_npc")
	_devolver_npcs_del_interior_al_exterior(npcs_actuales)
	_restaurar_npcs_exteriores(npcs_actuales)
	_capa_interior.visible = false
	_capa_interior.process_mode = Node.PROCESS_MODE_DISABLED
	for child: Node in _torres.get_children():
		if child == _capa_interior:
			continue
		if child is CanvasItem and _visibilidad_exterior.has(child.get_instance_id()):
			(child as CanvasItem).visible = bool(_visibilidad_exterior[child.get_instance_id()])
	_restaurar_colisiones(self)
	_restaurar_limites_camara()
	_jugador.global_position = _posicion_exterior
	for hijo: Node in _capa_interior._torres.get_children():
		hijo.free()
	_interior_activo = false
	_entrada_interior_id = ""


func obtener_estado_guardado() -> Dictionary:
	var posicion_interior := _jugador.global_position if _interior_activo and is_instance_valid(_jugador) else Vector2.ZERO
	return {
		"interior_activo": _interior_activo,
		"entrada_id": _entrada_interior_id,
		"posicion_interior": {
			"x": posicion_interior.x,
			"y": posicion_interior.y
		},
		"posicion_exterior": {
			"x": _posicion_exterior.x,
			"y": _posicion_exterior.y
		}
	}


func restaurar_estado_guardado(estado: Dictionary) -> void:
	if not bool(estado.get("interior_activo", false)):
		return
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return

	var entrada_id := str(estado.get("entrada_id", "")).strip_edges()
	var entrada_guardada := _obtener_entrada_por_id(entrada_id)
	if entrada_id == "posada_habitacion":
		# Saves antiguos que apuntaban a la habitación separada vuelven al vestíbulo.
		entrada_guardada = {"id": "posada", "nombre": "Posada", "tipo": "posada", "pos": Vector2(360, -53)}
	if entrada_guardada.is_empty():
		push_warning("ReinoTorres: no se pudo restaurar el interior; entrada desconocida: " + entrada_id)
		return

	# El estado de la zona guarda por separado las coordenadas interiores.
	# Al reconstruir Torres, Main puede haber aplicado temporalmente el spawn
	# exterior; nunca debemos confundirlo con la posición dentro del edificio.
	var posicion_interior := _jugador.global_position
	var interior_variant: Variant = estado.get("posicion_interior", {})
	if interior_variant is Dictionary:
		var interior := interior_variant as Dictionary
		if interior.has("x") and interior.has("y"):
			posicion_interior = Vector2(
				float(interior.get("x", posicion_interior.x)),
				float(interior.get("y", posicion_interior.y))
			)
	var posicion_exterior_guardada := Vector2.ZERO
	var tiene_posicion_exterior := false
	var exterior_variant: Variant = estado.get("posicion_exterior", {})
	if exterior_variant is Dictionary:
		var exterior := exterior_variant as Dictionary
		if exterior.has("x") and exterior.has("y"):
			posicion_exterior_guardada = Vector2(
				float(exterior.get("x", 0.0)),
				float(exterior.get("y", 0.0))
			)
			tiene_posicion_exterior = true

	_entrar_al_interior(entrada_guardada)
	if tiene_posicion_exterior:
		# _entrar_al_interior captura la posición actual como salida; sustituirla
		# por la posición exterior original guardada, no por la interior.
		_posicion_exterior = posicion_exterior_guardada
	else:
		# Compatibilidad con saves antiguos sin coordenadas exteriores:
		# volver a la puerta del edificio en vez de quedar en el interior.
		_posicion_exterior = _obtener_posicion_entrada_global(entrada_guardada)
	_jugador.global_position = posicion_interior


func _limitar_camara_a_interior() -> void:
	_camara_interior = get_viewport().get_camera_2d()
	if not is_instance_valid(_camara_interior):
		push_warning("ReinoTorres: no se encontró Camera2D para limitar el interior.")
		return

	_limites_camara_anteriores = {
		"left": _camara_interior.limit_left,
		"top": _camara_interior.limit_top,
		"right": _camara_interior.limit_right,
		"bottom": _camara_interior.limit_bottom,
		"enabled": _camara_interior.limit_enabled,
	}
	_aplicar_limites_camara_interior()


func _aplicar_limites_camara_interior() -> void:
	if not is_instance_valid(_camara_interior):
		return
	# Actualizar los límites no debe reemplazar el respaldo exterior que se
	# capturó al entrar. Así una ampliación no convierte los límites viejos del
	# cuarto en el nuevo "exterior" al salir.
	var centro_interior := Vector2(0.0, _interior_centro_y_actual)
	var esquina_superior_izquierda := _torres.to_global(centro_interior + Vector2(-_interior_ancho_actual / 2.0, -_interior_alto_actual / 2.0))
	var esquina_inferior_derecha := _torres.to_global(centro_interior + Vector2(_interior_ancho_actual / 2.0, _interior_alto_actual / 2.0))
	_camara_interior.limit_left = floori(esquina_superior_izquierda.x)
	_camara_interior.limit_top = floori(esquina_superior_izquierda.y)
	_camara_interior.limit_right = ceili(esquina_inferior_derecha.x)
	_camara_interior.limit_bottom = ceili(esquina_inferior_derecha.y)
	_camara_interior.limit_enabled = true
	_camara_interior.reset_smoothing()


func _restaurar_limites_camara() -> void:
	if not is_instance_valid(_camara_interior) or _limites_camara_anteriores.is_empty():
		_camara_interior = null
		_limites_camara_anteriores.clear()
		return

	_camara_interior.limit_left = int(_limites_camara_anteriores.get("left", -10000000))
	_camara_interior.limit_top = int(_limites_camara_anteriores.get("top", -10000000))
	_camara_interior.limit_right = int(_limites_camara_anteriores.get("right", 10000000))
	_camara_interior.limit_bottom = int(_limites_camara_anteriores.get("bottom", 10000000))
	_camara_interior.limit_enabled = bool(_limites_camara_anteriores.get("enabled", false))
	_camara_interior.reset_smoothing()
	_camara_interior = null
	_limites_camara_anteriores.clear()


func _guardar_y_desactivar_colisiones(nodo: Node) -> void:
	for hijo: Node in nodo._torres.get_children():
		if hijo == _capa_interior:
			continue
		if hijo is CollisionShape2D:
			var forma := hijo as CollisionShape2D
			_estados_colision_exterior[forma.get_instance_id()] = forma.disabled
			forma.set_deferred("disabled", true)
		elif hijo is CollisionPolygon2D:
			var poligono := hijo as CollisionPolygon2D
			_estados_colision_exterior[poligono.get_instance_id()] = poligono.disabled
			poligono.set_deferred("disabled", true)
		_guardar_y_desactivar_colisiones(hijo)


func _restaurar_colisiones(nodo: Node) -> void:
	for hijo: Node in nodo._torres.get_children():
		if hijo == _capa_interior:
			continue
		if hijo is CollisionShape2D:
			var forma := hijo as CollisionShape2D
			if _estados_colision_exterior.has(forma.get_instance_id()):
				forma.set_deferred("disabled", bool(_estados_colision_exterior[forma.get_instance_id()]))
		elif hijo is CollisionPolygon2D:
			var poligono := hijo as CollisionPolygon2D
			if _estados_colision_exterior.has(poligono.get_instance_id()):
				poligono.set_deferred("disabled", bool(_estados_colision_exterior[poligono.get_instance_id()]))
		_restaurar_colisiones(hijo)



