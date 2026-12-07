extends Node
class_name KingdomInvasionEventManager

const REINO_TORRES_SCRIPT = preload("res://scripts/world/kingdoms/reino_torres.gd")
const PERFIL_INVASION_SCRIPT = preload("res://scripts/world/events/invasion_creature_profiles.gd")
const ENTITY_FACTORY_SCRIPT = preload("res://scripts/world/entities/world_entity_factory.gd")
const ENTITY_MANAGER_SCRIPT = preload("res://scripts/world/entities/world_entity_manager.gd")

signal invasion_iniciada(especie: String, cantidad: int, automatica: bool)
signal invasion_finalizada(especie: String, motivo: String)
signal estado_actualizado(estado: Dictionary)

const ESPECIES_AUTOMATICAS: Array[String] = ["Zlish", "Flaxis"]
const INTERVALO_MINIMO_DIAS := 2
const INTERVALO_MAXIMO_DIAS := 4
const CANTIDAD_AUTOMATICA_MINIMA := 3
const CANTIDAD_AUTOMATICA_MAXIMA := 5
const INTERVALO_REVISION := 2.0
const DURACION_MAXIMA_EVENTO_MINUTOS := 600

var _zone_manager: Node = null
var _atmosfera: WorldAtmosphere = null
var _npc_schedule: Node = null
var _entities_root: Node = null
var _jugador: Node = null
var _inventario: GarliaInventory = null
var _combat_system: CombatSystem = null
var _dialogue_system: DialogueSystem = null
var _world_context: WorldContext = null
var _world_items: GarliaWorldItems = null
var _factory: WorldEntityFactory = null
var _entity_manager: WorldEntityManager = null
var _criaturas_evento: Array[Creature] = []
var _especie_actual := ""
var _inicio_minuto_mundo := -1
var _proxima_invasion_minuto := -1
var _tiempo_revision := 0.0
var _evento_activo := false
var _rng := RandomNumberGenerator.new()
var _ultima_razon := ""


func configurar(
	zone_manager: Node,
	atmosfera: WorldAtmosphere,
	npc_schedule: Node,
	entities_root: Node,
	jugador: Node,
	inventario: GarliaInventory,
	combat_system: CombatSystem,
	dialogue_system: DialogueSystem,
	world_context: WorldContext,
	world_items: GarliaWorldItems
) -> void:
	_zone_manager = zone_manager
	_atmosfera = atmosfera
	_npc_schedule = npc_schedule
	_entities_root = entities_root
	_jugador = jugador
	_inventario = inventario
	_combat_system = combat_system
	_dialogue_system = dialogue_system
	_world_context = world_context
	_world_items = world_items
	_rng.randomize()
	_configurar_fabrica_compartida()


func _configurar_fabrica_compartida() -> void:
	if not is_instance_valid(_entities_root):
		push_error("InvasionEventManager: falta el contenedor de entidades.")
		return
	_entity_manager = ENTITY_MANAGER_SCRIPT.new() as WorldEntityManager
	_entity_manager.name = "InvasionEntityManager"
	add_child(_entity_manager)
	_factory = ENTITY_FACTORY_SCRIPT.new() as WorldEntityFactory
	_factory.name = "InvasionEntityFactory"
	add_child(_factory)
	_entity_manager.configurar(_entities_root, _factory)
	_factory.configurar_dependencias(
		_jugador,
		_entity_manager,
		_inventario,
		_combat_system,
		_dialogue_system,
		MissionManager,
		_entities_root,
		_world_context,
		_world_items,
		WorldData,
		[],
		_atmosfera
	)


func _process(delta: float) -> void:
	_tiempo_revision += delta
	if _tiempo_revision < INTERVALO_REVISION:
		return
	_tiempo_revision = 0.0
	if _evento_activo and not _es_torres():
		finalizar_invasion("La zona cambió durante la invasión.")
		return
	if not _calendario_disponible():
		return
	var minuto_actual := _obtener_minuto_mundo()
	if minuto_actual < 0:
		return
	if _evento_activo:
		_actualizar_evento(minuto_actual)
		return
	if _proxima_invasion_minuto < 0:
		if _es_torres():
			_programar_siguiente_invasion(minuto_actual)
		return
	if minuto_actual >= _proxima_invasion_minuto:
		if not _es_torres():
			# Las incursiones no se acumulan mientras el jugador está en otra zona.
			# Se pospone el siguiente intento para evitar una aparición inmediata
			# al regresar a Torres.
			_programar_siguiente_invasion(minuto_actual)
			return
		var especie := ESPECIES_AUTOMATICAS[_rng.randi_range(0, ESPECIES_AUTOMATICAS.size() - 1)]
		var cantidad := _rng.randi_range(CANTIDAD_AUTOMATICA_MINIMA, CANTIDAD_AUTOMATICA_MAXIMA)
		var resultado := iniciar_invasion(especie, cantidad, true)
		if not bool(resultado.get("ok", false)):
			# Si el catálogo aún no está disponible o falta un punto de entrada,
			# no se repite el intento cada dos segundos.
			_programar_siguiente_invasion(minuto_actual)


func iniciar_invasion(especie: String, cantidad: int = 3, automatica: bool = false) -> Dictionary:
	if _evento_activo:
		return {"ok": false, "mensaje": "Ya hay una invasión activa."}
	if not _es_torres():
		return {"ok": false, "mensaje": "Las invasiones sólo pueden comenzar en Torres."}
	if not is_instance_valid(_factory) or not is_instance_valid(_entity_manager):
		return {"ok": false, "mensaje": "La fábrica de criaturas no está preparada."}
	var nombre := especie.strip_edges()
	if nombre.is_empty():
		return {"ok": false, "mensaje": "Selecciona una especie."}
	var datos_criatura := WorldData.buscar_criatura_por_nombre(nombre)
	if datos_criatura.is_empty():
		return {"ok": false, "mensaje": "La especie no existe en el catálogo de WorldData."}
	if str(datos_criatura.get("categoria_entidad", "")).to_lower() == "garumi":
		return {"ok": false, "mensaje": "Los Garumis no participan en invasiones."}
	var perfil := PERFIL_INVASION_SCRIPT.obtener_perfil(nombre)
	var cantidad_final := clampi(cantidad, 1, 12)
	var punto_entrada := _obtener_punto_entrada()
	if punto_entrada == Vector2.INF:
		return {"ok": false, "mensaje": "No se encontró la entrada oriental de Torres."}
	_especie_actual = nombre
	_inicio_minuto_mundo = _obtener_minuto_mundo()
	_criaturas_evento.clear()
	for indice in range(cantidad_final):
		var datos_instancia := datos_criatura.duplicate(true)
		datos_instancia["nombre_individual"] = str(datos_criatura.get("nombre", nombre)) + " · " + str(indice + 1)
		var criatura := _factory.crear_criatura(datos_instancia)
		if not is_instance_valid(criatura):
			continue
		criatura.set_meta("invasion_evento_activo", true)
		criatura.set_meta("invasion_especie", nombre.to_lower())
		criatura.set_meta("invasion_perfil", perfil.duplicate(true))
		if nombre.to_lower() == "flaxis":
			var ia_flaxis := criatura.get_node_or_null("AIController") as CreatureAI
			if is_instance_valid(ia_flaxis):
				var multiplicador := PERFIL_INVASION_SCRIPT.obtener_multiplicador_velocidad(nombre)
				ia_flaxis.velocidad_persecucion *= multiplicador
				ia_flaxis.velocidad_lanzamiento *= multiplicador
		if not _entity_manager.registrar_global(criatura):
			criatura.queue_free()
			continue
		var separacion := Vector2(float(indice % 3) * 24.0, float(indice / 3) * 24.0)
		criatura.global_position = punto_entrada + separacion
		_criaturas_evento.append(criatura)
		if nombre.to_lower() == "flaxis" and _jugador is Node2D:
			var ia_entrada := criatura.get_node_or_null("AIController") as CreatureAI
			if is_instance_valid(ia_entrada):
				ia_entrada.iniciar_entrada_invasion_aerea(_jugador as Node2D)
	if _criaturas_evento.is_empty():
		_especie_actual = ""
		return {"ok": false, "mensaje": "No se pudo materializar ninguna criatura."}
	_evento_activo = true
	_ultima_razon = "En curso"
	if automatica:
		# Reservar el siguiente ciclo ahora evita que, al terminar este evento,
		# el minuto programado ya vencido dispare otra invasión inmediatamente.
		_programar_siguiente_invasion(maxi(_inicio_minuto_mundo, 0))
	Events.notification_pushed.emit("¡Una incursión de " + _especie_actual + " se acerca a Torres!")
	_evacuacionar_habitantes(false)
	invasion_iniciada.emit(_especie_actual, _criaturas_evento.size(), automatica)
	_emitir_estado()
	return {"ok": true, "mensaje": "Invasión iniciada.", "cantidad": _criaturas_evento.size(), "especie": _especie_actual}


func finalizar_invasion(motivo: String = "Finalizada por administración") -> void:
	if not _evento_activo:
		return
	var especie := _especie_actual
	for criatura in _criaturas_evento:
		if is_instance_valid(criatura):
			criatura.set_meta("invasion_evento_activo", false)
			criatura.queue_free()
	_criaturas_evento.clear()
	_evento_activo = false
	_especie_actual = ""
	_inicio_minuto_mundo = -1
	_ultima_razon = motivo
	Events.notification_pushed.emit("La incursión de " + especie + " ha terminado.")
	if is_instance_valid(_npc_schedule) and _npc_schedule.has_method("finalizar_evacuacion_invasion"):
		_npc_schedule.call("finalizar_evacuacion_invasion")
	invasion_finalizada.emit(especie, motivo)
	_emitir_estado()


func obtener_estado() -> Dictionary:
	var vivas := 0
	for criatura in _criaturas_evento:
		if is_instance_valid(criatura) and criatura.is_alive:
			vivas += 1
	return {
		"activa": _evento_activo,
		"especie": _especie_actual,
		"criaturas_activas": vivas,
		"ultima_razon": _ultima_razon,
		"proxima_invasion_minuto": _proxima_invasion_minuto
	}


func _actualizar_evento(minuto_actual: int) -> void:
	var vivas := 0
	var amenaza_interior := false
	var reino := _obtener_reino_torres()
	for criatura in _criaturas_evento:
		if not is_instance_valid(criatura) or not criatura.is_alive:
			continue
		vivas += 1
		if is_instance_valid(reino) and reino.to_local(criatura.global_position).length() <= 420.0:
			amenaza_interior = true
	# Revisa la proximidad individual en cada pulso del evento. Así los NPC
	# que aún no estaban amenazados también reaccionan cuando una criatura se
	# aproxima a su calle o vivienda, sin hacer comprobaciones cada frame.
	_evacuacionar_habitantes(amenaza_interior)
	if vivas == 0:
		finalizar_invasion("Las criaturas fueron derrotadas o abandonaron el reino.")
		return
	if _inicio_minuto_mundo >= 0 and minuto_actual - _inicio_minuto_mundo >= DURACION_MAXIMA_EVENTO_MINUTOS:
		finalizar_invasion("La incursión terminó al agotarse su duración.")
		return
	_emitir_estado()


func _evacuacionar_habitantes(hay_amenaza_interior: bool) -> void:
	if not is_instance_valid(_npc_schedule) or not _npc_schedule.has_method("iniciar_evacuacion_invasion"):
		return
	var reino := _obtener_reino_torres()
	if not is_instance_valid(reino):
		return
	var refugios := _obtener_refugios_locales(reino)
	for npc_variant in get_tree().get_nodes_in_group("torres_game_npc"):
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if bool(npc.get_meta("invasion_evacuando", false)):
			continue
		var amenaza_cercana := hay_amenaza_interior
		if not amenaza_cercana:
			for criatura_evento in _criaturas_evento:
				if is_instance_valid(criatura_evento) and criatura_evento.is_alive and criatura_evento.global_position.distance_to(npc.global_position) <= 220.0:
					amenaza_cercana = true
					break
		var evacuacion_iniciada := bool(
			_npc_schedule.call("iniciar_evacuacion_invasion", npc, refugios, amenaza_cercana)
		)
		if evacuacion_iniciada:
			_registrar_recuerdo_evacuacion(npc)


## Sólo los habitantes cuya rutina fue interrumpida por la amenaza guardan
## una memoria personal. Los NPC lejanos no reciben recuerdos de algo que no vivieron.
func _registrar_recuerdo_evacuacion(npc: Creature) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(_dialogue_system):
		return
	var relaciones := _dialogue_system.relationship_system
	if not is_instance_valid(relaciones) or not relaciones.has_method("registrar_recuerdo"):
		return
	var personaje_id := npc.get_personaje_game_id().strip_edges()
	if personaje_id.is_empty():
		return
	var evento_id := "%s:%d" % [_especie_actual.to_lower(), _inicio_minuto_mundo]
	if str(npc.get_meta("invasion_recuerdo_id", "")) == evento_id:
		return
	var refugio := str(npc.get_meta("invasion_refugio_entrada_id", "")).strip_edges()
	var descripcion := "Durante la incursión de %s tuve que refugiarme." % _especie_actual
	if not refugio.is_empty():
		descripcion += " Me resguardé en %s." % refugio.replace("_", " ")
	npc.set_meta("invasion_recuerdo_id", evento_id)
	relaciones.call("registrar_recuerdo", personaje_id, {
		"tipo": "evento_social",
		"evento": "invasion_refugio",
		"evento_id": evento_id,
		"importancia": 3.0,
		"contexto": {
			"asunto": descripcion,
			"especie": _especie_actual,
			"refugio": refugio,
			"experiencia": "evacuacion"
		},
		"momento": Time.get_datetime_string_from_system(true)
	})


func _obtener_refugios_locales(reino: Node2D) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	for entrada_variant in REINO_TORRES_SCRIPT.ENTRADAS:
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		var id := str(entrada.get("id", ""))
		var clave := str(REINO_TORRES_SCRIPT.UBICACION_RUTINA_POR_ENTRADA.get(id, ""))
		if clave.is_empty() or not reino.has_method("obtener_destino_rutina_local"):
			continue
		var posicion: Variant = reino.call("obtener_destino_rutina_local", clave)
		if not posicion is Vector2 or (posicion as Vector2) == Vector2.ZERO:
			continue
		var tipo := "edificio"
		if str(entrada.get("tipo", "")) == "vivienda":
			tipo = "hogar"
		elif id in ["panaderia", "posada", "herbolario", "vivero", "forja", "casa_comercio", "carpinteria", "reparaciones", "taberna"]:
			tipo = "comercio"
		if id == "castillo":
			tipo = "castillo"
		resultado.append({
			"clave": clave,
			"entrada_id": id,
			"tipo": tipo,
			"posicion": posicion,
			"seguro": true,
			"ruta_segura": false
		})
	return resultado


func _obtener_punto_entrada() -> Vector2:
	var reino := _obtener_reino_torres()
	if not is_instance_valid(reino):
		return Vector2.INF
	for entrada_variant in REINO_TORRES_SCRIPT.ENTRADAS:
		if not entrada_variant is Dictionary:
			continue
		var entrada := entrada_variant as Dictionary
		if str(entrada.get("id", "")) != "registro":
			continue
		if reino.has_method("_obtener_posicion_entrada_global"):
			var posicion: Variant = reino.call("_obtener_posicion_entrada_global", entrada)
			if posicion is Vector2:
				return posicion + Vector2(96.0, 0.0)
	return Vector2.INF


func _obtener_reino_torres() -> Node2D:
	if not is_instance_valid(_zone_manager) or not _zone_manager.has_method("obtener_zona_actual"):
		return null
	return _zone_manager.call("obtener_zona_actual") as Node2D


func _es_torres() -> bool:
	return is_instance_valid(_zone_manager) and _zone_manager.has_method("obtener_tipo_actual") and str(_zone_manager.call("obtener_tipo_actual")) == "reino_torres"


func _calendario_disponible() -> bool:
	# El reloj global también debe avanzar fuera de Torres para posponer
	# vencimientos sin iniciar invasiones en otras zonas.
	return is_instance_valid(_atmosfera)


func _obtener_minuto_mundo() -> int:
	if not is_instance_valid(_atmosfera):
		return -1
	var tiempo := _atmosfera.obtener_tiempo()
	if not bool(tiempo.get("calendario_cargado", false)):
		return -1
	var dia := int(tiempo.get("dia", 1))
	var hora := float(tiempo.get("hora_del_dia", 0.0))
	return maxi(dia - 1, 0) * 1440 + clampi(int(floor(hora * 60.0)), 0, 1439)


func _programar_siguiente_invasion(minuto_actual: int) -> void:
	var dias := _rng.randi_range(INTERVALO_MINIMO_DIAS, INTERVALO_MAXIMO_DIAS)
	var minutos_extra := _rng.randi_range(0, 1439)
	_proxima_invasion_minuto = minuto_actual + dias * 1440 + minutos_extra
	_emitir_estado()


func _emitir_estado() -> void:
	estado_actualizado.emit(obtener_estado())
