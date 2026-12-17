extends RefCounted
class_name NPCScheduleInteriorActivityService

## Orquesta las actividades de los NPC dentro de edificios: reservas de
## muebles, rutas, pausas, bloques de trabajo y confirmación de producción.

const NPC_SCHEDULE_RULES = preload("res://scripts/world/npc/npc_schedule_rules.gd")
const NPC_SCHEDULE_INTERIOR_RULES = preload("res://scripts/world/npc/npc_schedule_interior_rules.gd")
const NPC_SCHEDULE_FURNITURE_RULES = preload("res://scripts/world/npc/npc_schedule_furniture_rules.gd")

var _detener_animacion: Callable
var _detener_paseo: Callable
var _registrar_produccion: Callable
var _navegacion_lista: Callable
var _crear_ruta: Callable
var _obtener_npcs: Callable
var _obtener_zona: Callable
var _obtener_zona: Callable


func configurar(
	detener_animacion: Callable,
	detener_paseo: Callable,
	registrar_produccion: Callable,
	navegacion_lista: Callable,
	crear_ruta: Callable,
	obtener_npcs: Callable,
	obtener_zona: Callable
) -> void:
	_detener_animacion = detener_animacion
	_detener_paseo = detener_paseo
	_registrar_produccion = registrar_produccion
	_navegacion_lista = navegacion_lista
	_crear_ruta = crear_ruta
	_obtener_npcs = obtener_npcs
	_obtener_zona = obtener_zona
	_obtener_zona = obtener_zona


const NPC_SCHEDULE_INTERIOR_RULES.DISTANCIA_LLEGADA: float = NPC_SCHEDULE_INTERIOR_RULES.NPC_SCHEDULE_INTERIOR_RULES.DISTANCIA_LLEGADA


func actualizar(npc: Creature, edificio_id: String, minutos: int, actividad: String) -> void:
	if not is_instance_valid(npc):
		return
	if (npc.get_meta("cinematica_npc_activa", false) == true):
		_detener_animacion.call(npc)
		if (npc.get_meta("rutina_paseo_interior_activo", false) == true):
			_detener_paseo.call(npc)
		return
	if npc.get_meta("dialogo_rutina_pausada", false) == true:
		# El diálogo con el jugador congela la tarea sin borrar ruta ni reserva.
		_detener_animacion.call(npc)
		return
	if npc.get_meta("_conversacion_ambiental_activa", false) == true:
		_detener_animacion.call(npc)
		if npc.get_meta("rutina_paseo_interior_activo", false) == true:
			_detener_paseo.call(npc)
		return
	if edificio_id == "castillo":
		return
	var zona_variant: Variant = _obtener_zona.call()
	var zona: Node = zona_variant as Node if zona_variant is Node else null
	var interior_activo: bool = (zona.get("_interior_activo") == true) if is_instance_valid(zona) else false
	var interior_actual := str(zona.get("_entrada_interior_id")) if is_instance_valid(zona) else ""
	var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
	var padre_npc := npc.get_parent()
	var esta_en_cuarto := is_instance_valid(padre_npc) and str(padre_npc.name) == "Habitacion_" + edificio_id
	if not interior_activo or interior_actual != edificio_id or not esta_en_cuarto:
		var paseo_activo_cerrado: bool = bool(npc.get_meta("rutina_paseo_interior_activo", false))
		var puesto_activo_cerrado: bool = bool(npc.get_meta("rutina_puesto_interior_en_uso", false))
		if paseo_activo_cerrado and puesto_activo_cerrado and esta_en_cuarto:
			var actividad_cerrada := NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
				str(npc.get_meta("rutina_paseo_interior_actividad", "")),
				actividad
			)
			var inicio_cerrado := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minutos))
			var duracion_cerrada := int(npc.get_meta("rutina_puesto_interior_duracion_minutos", 15))
			var terminada_cerrado := NPC_SCHEDULE_INTERIOR_RULES.actividad_interior_terminada(inicio_cerrado, minutos, duracion_cerrada)
			var interior_objetivo_abierto := NPC_SCHEDULE_INTERIOR_RULES.interior_objetivo_activo(
				interior_activo, interior_actual, edificio_id
			)
			if NPC_SCHEDULE_INTERIOR_RULES.debe_completar_produccion_con_interior_cerrado(
				interior_objetivo_abierto, esta_en_cuarto, puesto_activo_cerrado, terminada_cerrado
			):
				# El NPC ya terminó su bloque real de trabajo. No depende de que
				# el jugador entre al edificio para confirmar la producción.
				_registrar_produccion.call(npc, edificio_id, actividad_cerrada, minutos)
				_detener_animacion.call(npc)
				_detener_paseo.call(npc)
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 1, 1440))
			return
		_detener_animacion.call(npc)
		if paseo_activo_cerrado:
			_detener_paseo.call(npc)
		return
	if not is_instance_valid(movimiento):
		return
	if (npc.get_meta("animacion_panaderia_activa", false) == true):
		return
	if (npc.get_meta("rutina_paseo_interior_activo", false) == true):
		var actividad_paseo := NPC_SCHEDULE_INTERIOR_RULES.resolver_actividad_paseo_interior(
			str(npc.get_meta("rutina_paseo_interior_actividad", "")),
			actividad
		)
		if npc.get_meta("rutina_puesto_interior_en_uso", false) == true:
			var inicio_actividad := int(npc.get_meta("rutina_puesto_interior_inicio_minuto", minutos))
			var duracion_actividad := int(npc.get_meta("rutina_puesto_interior_duracion_minutos", 15))
			if not NPC_SCHEDULE_INTERIOR_RULES.actividad_interior_terminada(inicio_actividad, minutos, duracion_actividad):
				# La agenda puede cambiar mientras el NPC termina su bloque.
				# Mantener también la postura de la actividad reservada evita que
				# la animación represente la tarea siguiente antes de tiempo.
				npc.set_meta(
					"postura_npc",
					NPC_SCHEDULE_INTERIOR_RULES.obtener_postura_actividad_interior(actividad_paseo, minutos)
				)
				return
			# Si una receta canónica declara esta estación y actividad, confirmar
			# el resultado en las existencias del edificio antes de liberar el puesto.
			_registrar_produccion.call(npc, edificio_id, actividad_paseo, minutos)
			_detener_animacion.call(npc)
			_detener_paseo.call(npc)
			npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 1, 1440))
			return
		if actividad_paseo != actividad.strip_edges().to_lower():
			# Un cambio de tarea dentro del mismo edificio invalida el destino
			# anterior: vuelve a elegir puesto con las preferencias actuales.
			_detener_paseo.call(npc)
			npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos, 1440))
		elif movimiento.rutina_terminada():
			var puesto_guardado: Variant = npc.get_meta("rutina_puesto_interior_reservado", null)
			if puesto_guardado is Vector2:
				var distancia_puesto := npc.global_position.distance_to(puesto_guardado)
				if distancia_puesto > NPC_SCHEDULE_INTERIOR_RULES.DISTANCIA_LLEGADA:
					# Si la ruta terminó lejos del puesto (por ejemplo, tras
					# reconstruir navegación), reintentar antes de dar la tarea
					# por completada.
					var ruta_reanudada_variant: Variant = _crear_ruta.call(npc.global_position, puesto_guardado)
					var ruta_reanudada: PackedVector2Array = ruta_reanudada_variant if ruta_reanudada_variant is PackedVector2Array else PackedVector2Array()
					if not ruta_reanudada.is_empty():
						movimiento.establecer_ruta(ruta_reanudada)
						npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
						npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", Time.get_ticks_msec())
						npc.set_meta("rutina_en_transito", true)
						return
					# No iniciar la actividad en una posición distinta del mueble:
					# si la ruta ya no existe, liberar el puesto y volver a elegirlo
					# tras una pausa breve, evitando una reserva fantasma.
					_detener_paseo.call(npc)
					npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 2, 1440))
					return
			NPC_SCHEDULE_INTERIOR_RULES.iniciar_actividad_puesto_interior(
				npc,
				actividad_paseo,
				minutos,
				NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id)
			)
			return
		else:
			var ahora_ms := Time.get_ticks_msec()
			var ultima_posicion: Variant = npc.get_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
			var ultimo_progreso_ms := int(npc.get_meta("rutina_puesto_interior_ultimo_progreso_ms", ahora_ms))
			if not ultima_posicion is Vector2:
				ultima_posicion = npc.global_position
			if (ultima_posicion as Vector2).distance_to(npc.global_position) >= 8.0:
				npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
				npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", ahora_ms)
			elif NPC_SCHEDULE_INTERIOR_RULES.ruta_sin_progreso(npc.global_position, ultima_posicion, ahora_ms, ultimo_progreso_ms):
				# Una ruta interior bloqueada no debe retener el puesto ni al NPC.
				_detener_paseo.call(npc)
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 2, 1440))
				return
			return
	var siguiente := int(npc.get_meta("rutina_paseo_interior_siguiente", -1))
	if siguiente < 0:
		var espera_inicial := 1 + posmod(hash(npc.get_nombre_visual() + "|" + edificio_id), 6)
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + espera_inicial, 1440))
		return
	if posmod(minutos - siguiente, 1440) > 720:
		return
	# Primero busca un puesto junto al mueble que corresponde a la tarea.
	# Si el edificio no tiene ese mueble, conserva los puntos de paseo generales.
	var puntos: Array[Vector2] = []
	var posiciones_muebles_por_puesto: Array[Vector2] = []
	var postura := NPC_SCHEDULE_INTERIOR_RULES.obtener_postura_actividad_interior(actividad, minutos)
	npc.set_meta("postura_npc", postura)
	if npc.has_method("_actualizar_sprite_direccional_npc"):
		npc.call("_actualizar_sprite_direccional_npc")
	var actividad_mueble := "dormir" if postura == "dormir" else ("sentarse" if postura == "sentado" else actividad)
	var preferencias: Array[String] = NPC_SCHEDULE_RULES.obtener_preferencias_mueble_hogar(actividad_mueble) if NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id) else NPC_SCHEDULE_RULES.obtener_preferencias_mueble_actividad(actividad_mueble)
	if not preferencias.is_empty():
		var muebles_candidatos: Array[Sprite2D] = []
		if NPC_SCHEDULE_FURNITURE_RULES.es_actividad_comida(actividad):
			muebles_candidatos = NPC_SCHEDULE_FURNITURE_RULES.obtener_asientos_junto_a_mesa(npc.get_parent())
			if muebles_candidatos.is_empty():
				# No convertir una comida en una pausa sentada en cualquier rincón:
				# esperar a que exista un conjunto mesa/asiento válido.
				npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
				return
		else:
			muebles_candidatos = NPC_SCHEDULE_FURNITURE_RULES.obtener_muebles_por_tokens(npc.get_parent(), preferencias)
		for mueble in muebles_candidatos:
			if not is_instance_valid(mueble.texture):
				continue
			var nombre_mueble := mueble.name.strip_edges().to_lower()
			var semiancho := mueble.texture.get_width() * absf(mueble.scale.x) * 0.5
			var semialto := mueble.texture.get_height() * absf(mueble.scale.y) * 0.5
			var puesto := mueble.position + Vector2(0.0, semialto + 12.0)
			if nombre_mueble.contains("cama") or nombre_mueble.contains("litera"):
				puesto = mueble.position + Vector2(semiancho + 12.0, 0.0)
			puntos.append(puesto)
			posiciones_muebles_por_puesto.append(mueble.position)
	if puntos.is_empty():
		puntos = [
			Vector2(-42.0, 12.0), Vector2(42.0, 12.0),
			Vector2(0.0, -18.0), Vector2(0.0, 38.0)
		]
		for _punto_respaldo in puntos:
			posiciones_muebles_por_puesto.append(Vector2(INF, INF))
	# Cada personaje usa un orden distinto y no todos parten al mismo tiempo.
	var nombre := npc.get_nombre_visual().strip_edges().to_lower()
	var indice := NPC_SCHEDULE_INTERIOR_RULES.obtener_indice_puesto_interior(nombre, edificio_id, actividad, minutos, puntos.size())
	var destino_local := Vector2.ZERO
	var mueble_seleccionado_local := Vector2(INF, INF)
	var destino_disponible := false
	var ruta_seleccionada := PackedVector2Array()
	var contenedor := npc.get_parent() as Node2D
	if not is_instance_valid(contenedor):
		return
	# Convierte una sola vez y prueba primero el puesto más cercano. El orden
	# estable sólo desempata distancias iguales; evita cruces innecesarios.
	var posiciones_globales: Array[Vector2] = []
	for punto in puntos:
		posiciones_globales.append(contenedor.to_global(punto))
	var orden_puntos := NPC_SCHEDULE_RULES.ordenar_indices_puestos_por_distancia(
		posiciones_globales, npc.global_position, indice
	)
	# La lista no cambia mientras se prueban los puntos: reutilizar una sola
	# instantánea evita volver a consultar el grupo por cada mueble candidato.
	var otros_npcs_variant: Variant = _obtener_npcs.call()
	var otros_npcs: Array = otros_npcs_variant if otros_npcs_variant is Array else []
	for indice_punto in orden_puntos:
		var candidato: Vector2 = puntos[indice_punto]
		var candidato_global: Vector2 = posiciones_globales[indice_punto]
		# Se comprueba tanto la posición actual como el puesto reservado por
		# otro NPC que todavía está caminando hacia él.
		if NPC_SCHEDULE_INTERIOR_RULES.puesto_interior_ocupado(npc, otros_npcs, candidato_global):
			continue
		if npc.global_position.distance_to(candidato_global) <= NPC_SCHEDULE_INTERIOR_RULES.DISTANCIA_LLEGADA:
			destino_local = candidato
			mueble_seleccionado_local = posiciones_muebles_por_puesto[indice_punto]
			destino_disponible = true
			break
		# No usar una ruta directa de un solo segmento: el mueble, las paredes
		# y otros obstáculos del interior también deben respetar la malla AStar.
		var ruta_candidata := PackedVector2Array()
		if bool(_navegacion_lista.call()):
			var ruta_candidata_variant: Variant = _crear_ruta.call(npc.global_position, candidato_global)
			ruta_candidata = ruta_candidata_variant if ruta_candidata_variant is PackedVector2Array else PackedVector2Array()
		else:
			# La agenda puede probarse aisladamente sin mundo ni malla. En runtime
			# actualizar() exige navegación lista antes de ejecutar estas rutinas.
			ruta_candidata.append(candidato_global)
		if ruta_candidata.is_empty():
			continue
		destino_local = candidato
		mueble_seleccionado_local = posiciones_muebles_por_puesto[indice_punto]
		ruta_seleccionada = ruta_candidata
		destino_disponible = true
		break
	if not destino_disponible:
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
		return
	var destino_global := contenedor.to_global(destino_local)
	if npc.global_position.distance_to(destino_global) <= NPC_SCHEDULE_INTERIOR_RULES.DISTANCIA_LLEGADA:
		# Si ya estaba junto al puesto, iniciar la actividad igual que al llegar
		# caminando. Antes sólo se aplazaba el intento y nunca entraba en uso.
		NPC_SCHEDULE_INTERIOR_RULES.iniciar_actividad_puesto_interior(
			npc,
			actividad,
			minutos,
			NPC_SCHEDULE_INTERIOR_RULES.es_ubicacion_hogar(edificio_id),
			destino_global,
			mueble_seleccionado_local
		)
		return
	if ruta_seleccionada.is_empty():
		npc.set_meta("rutina_paseo_interior_siguiente", posmod(minutos + 3, 1440))
		return
	movimiento.establecer_ruta(ruta_seleccionada)
	npc.set_meta("rutina_puesto_interior_reservado", destino_global)
	if mueble_seleccionado_local.is_finite():
		npc.set_meta("rutina_puesto_interior_mueble_posicion", mueble_seleccionado_local)
	else:
		npc.remove_meta("rutina_puesto_interior_mueble_posicion")
	npc.set_meta("rutina_puesto_interior_ultima_posicion", npc.global_position)
	npc.set_meta("rutina_puesto_interior_ultimo_progreso_ms", Time.get_ticks_msec())
	npc.set_meta("rutina_paseo_interior_activo", true)
	npc.set_meta("rutina_paseo_interior_actividad", actividad.strip_edges().to_lower())
	npc.set_meta("rutina_en_transito", true)


## Mientras un puesto sigue ocupado, la animación representa la actividad
## reservada aunque la agenda ya haya seleccionado la siguiente.
