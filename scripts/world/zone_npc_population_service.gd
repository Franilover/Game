extends RefCounted
class_name ZoneNPCPopulationService

## Reconcilia y materializa los habitantes de Torres y Froslia.
## Separa identidad, deduplicación y ciclo de vida NPC del nodo Main.

const NPC_SCHEDULE_SYSTEM_SCRIPT = preload("res://scripts/world/npc/npc_schedule_system.gd")

var _zone_manager: Node
var _entities: Node
var _player: Player
var _dialogue_system: DialogueSystem
var _world_items: GarliaWorldItems
var _resolver_escena_criatura: Callable
var _habitantes_locales: Array[Dictionary] = []


func configurar(
	zone_manager: Node,
	entities: Node,
	player: Player,
	dialogue_system: DialogueSystem,
	world_items: GarliaWorldItems,
	resolver_escena_criatura: Callable,
	habitantes_locales: Array[Dictionary]
) -> void:
	_zone_manager = zone_manager
	_entities = entities
	_player = player
	_dialogue_system = dialogue_system
	_world_items = world_items
	_resolver_escena_criatura = resolver_escena_criatura
	_habitantes_locales = habitantes_locales


func retirar_npcs_froslia() -> void:
	for npc in _entities.get_tree().get_nodes_in_group("froslia_game_npc"):
		if not is_instance_valid(npc):
			continue
		npc.remove_from_group("froslia_game_npc")
		npc.remove_from_group("interactable")
		if npc.is_queued_for_deletion():
			continue
		npc.queue_free()


func materializar_npcs_froslia() -> void:
	if not is_instance_valid(_zone_manager) or _zone_manager.call("obtener_tipo_actual") != "reino:froslia":
		return
	var zona := _zone_manager.call("obtener_zona_actual") as Node2D
	if not is_instance_valid(zona):
		return

	# El catálogo y la configuración espacial/visual se leen desde Supabase.
	# El script sólo materializa las entidades que el reino declara.
	var reino := WorldData.buscar_reino_game_por_clave("froslia")
	if reino.is_empty():
		push_warning("Main: Froslia todavía no está disponible en el catálogo remoto reinos_game.")
		return
	var propiedades_variant: Variant = reino.get("propiedades", {})
	if not propiedades_variant is Dictionary:
		push_warning("Main: propiedades de Froslia no tienen un formato válido.")
		return
	var habitantes_variant: Variant = (propiedades_variant as Dictionary).get("habitantes", [])
	if not habitantes_variant is Array or (habitantes_variant as Array).is_empty():
		push_warning("Main: Froslia no tiene habitantes configurados en Supabase.")
		return

	var personajes_por_id: Dictionary = {}
	for personaje in WorldData.obtener_personajes_game():
		var personaje_id := str(personaje.get("id", "")).strip_edges()
		if not personaje_id.is_empty():
			personajes_por_id[personaje_id] = personaje

	var existentes: Dictionary = {}
	for npc in _entities.get_tree().get_nodes_in_group("froslia_game_npc"):
		if not is_instance_valid(npc):
			continue
		if not npc_reutilizable_en_reconciliacion(npc):
			npc.remove_from_group("froslia_game_npc")
			npc.remove_from_group("interactable")
			continue
		existentes[str(npc.get_meta("froslia_npc_clave", ""))] = npc

	var escena_criatura := _resolver_escena_criatura.call()
	if escena_criatura == null:
		push_error("Main: no se pudo cargar Creature para los habitantes de Froslia.")
		return

	var materializados := 0
	for habitante_variant in habitantes_variant as Array:
		if not habitante_variant is Dictionary:
			continue
		var habitante := habitante_variant as Dictionary
		var personaje_game_id := str(habitante.get("personaje_game_id", "")).strip_edges()
		var clave := str(habitante.get("clave", "")).strip_edges()
		if personaje_game_id.is_empty() or clave.is_empty():
			continue
		if existentes.has(clave):
			continue
		if not personajes_por_id.has(personaje_game_id):
			push_warning("Main: el habitante configurado '%s' no existe en personajes_game." % clave)
			continue

		var personaje: Dictionary = personajes_por_id[personaje_game_id]
		var nombre := str(personaje.get("nombre", "")).strip_edges()
		var criatura_id := str(personaje.get("criatura_id", "")).strip_edges()
		var criatura := WorldData.obtener_criatura(criatura_id)
		var nombre_criatura := str(criatura.get("nombre", "")).strip_edges()
		if nombre.is_empty() or criatura_id.is_empty() or nombre_criatura.is_empty():
			push_warning("Main: el registro canónico de '%s' no contiene identidad o especie resoluble." % personaje_game_id)
			continue

		var posicion_variant: Variant = habitante.get("posicion", {})
		if not posicion_variant is Dictionary:
			push_warning("Main: el habitante '%s' no tiene posición válida en Supabase." % nombre)
			continue
		var posicion_datos := posicion_variant as Dictionary
		var posicion := Vector2(
			float(posicion_datos.get("x", 0.0)),
			float(posicion_datos.get("y", 0.0))
		)

		var stats_variant: Variant = habitante.get("stats_dnd", {})
		var stats_dnd: Dictionary = {}
		if stats_variant is Dictionary:
			stats_dnd = (stats_variant as Dictionary).duplicate(true)
		var velocidad := float(habitante.get("move_speed", 0.0))
		var datos: Dictionary = {
			"id": criatura_id,
			"nombre": nombre_criatura,
			"nombre_individual": nombre,
			"personaje_game_id": personaje_game_id,
			"sprite_path": str(habitante.get("sprite_path", "")).strip_edges(),
			"portrait_path": str(habitante.get("portrait_path", "")).strip_edges(),
			"stats_dnd": stats_dnd,
			"ubicacion_clave": str(personaje.get("ubicacion_clave", clave))
		}
		var npc := escena_criatura.instantiate() as Creature
		if npc == null:
			push_warning("Main: no se pudo instanciar a " + nombre + ".")
			continue

		npc.name = "Froslia_" + nombre
		npc.move_speed = velocidad
		npc.collision_layer = 0
		npc.collision_mask = 1
		npc.mostrar_nombre_debug = false
		npc.configurar_dependencias(_dialogue_system, MissionManager, _entities, _world_items, WorldData)
		npc.configurar(datos)
		_entities.add_child(npc)
		npc.global_position = zona.to_global(posicion)
		# La ruta del sprite procede de reinos_game.propiedades.habitantes.
		npc.call_deferred("_cargar_sprite")
		npc.call_deferred("_actualizar_profundidad")
		if is_instance_valid(_player):
			npc.add_collision_exception_with(_player)
		npc.remove_from_group("creatures")
		npc.remove_from_group("damageable")
		npc.add_to_group("froslia_game_npc")
		npc.set_meta("froslia_npc_clave", clave)
		npc.set_meta("froslia_oficio", str(habitante.get("oficio", "")))
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento != null:
			movimiento.detener_por_rutina()
			movimiento.set_process(false)
			movimiento.set_physics_process(false)
		var ai := npc.get_node_or_null("AIController")
		if ai != null:
			ai.set_process(false)
			ai.set_physics_process(false)
		materializados += 1


func retirar_npcs_reino_torres() -> void:
	for npc in _entities.get_tree().get_nodes_in_group("torres_game_npc"):
		if not is_instance_valid(npc):
			continue
		# Retirar la identidad del grupo inmediatamente: queue_free() difiere
		# la destrucción hasta el final del frame y otra materialización podría
		# encontrar todavía esta instancia durante ese intervalo.
		npc.remove_from_group("torres_game_npc")
		npc.remove_from_group("interactable")
		npc.queue_free()


static func npc_reutilizable_en_reconciliacion(npc: Node) -> bool:
	return (
		is_instance_valid(npc)
		and npc is Creature
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
	)


static func npc_reutilizable_en_reconciliacion(npc: Node) -> bool:
	return (
		is_instance_valid(npc)
		and npc is Creature
		and npc.is_inside_tree()
		and not npc.is_queued_for_deletion()
	)


func _deduplicar_npcs_reino_torres(npcs: Array) -> void:
	var identidades_vistas: Dictionary = {}
	for npc_variant in npcs:
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc_reutilizable_en_reconciliacion(npc):
			npc.remove_from_group("torres_game_npc")
			npc.remove_from_group("interactable")
			continue
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		var clave_local := str(npc.get_meta("habitante_local_clave", "")).strip_edges()
		if personaje_id.is_empty() and clave_local.is_empty():
			var nombre_local := npc.get_nombre_visual().strip_edges().to_lower()
			if nombre_local in ["mara", "ivo", "nima"]:
				clave_local = nombre_local
		var identidad := "personaje:" + personaje_id if not personaje_id.is_empty() else ("local:" + clave_local if not clave_local.is_empty() else "")
		if identidad.is_empty():
			continue
		if not identidades_vistas.has(identidad):
			identidades_vistas[identidad] = npc
			continue
		# Una identidad canónica o local sólo puede tener una instancia activa
		# dentro del reino. Se elimina del grupo antes de diferir su destrucción.
		npc.remove_from_group("torres_game_npc")
		npc.remove_from_group("interactable")
		npc.queue_free()


func _retirar_npcs_canonicos_ausentes(npcs: Array) -> void:
	# El campo es opcional en snapshots antiguos. Su ausencia no demuestra que
	# todos los personajes hayan sido eliminados; sólo una lista explícita
	# puede actuar como catálogo autoritativo para retirar instancias.
	if not WorldData.mundo.has("personajes_game"):
		return
	var identidades_canonicas: Dictionary = {}
	for personaje_variant in WorldData.obtener_personajes_game():
		if not personaje_variant is Dictionary:
			continue
		var personaje := personaje_variant as Dictionary
		if str(personaje.get("reino_clave", "")).strip_edges().to_lower() != "torres":
			continue
		var personaje_id := str(personaje.get("id", "")).strip_edges()
		if not personaje_id.is_empty():
			identidades_canonicas[personaje_id] = true

	for npc_variant in npcs:
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc := npc_variant as Creature
		if not npc.is_in_group("torres_game_npc"):
			continue
		var personaje_id := npc.get_personaje_game_id().strip_edges()
		if personaje_id.is_empty() or identidades_canonicas.has(personaje_id):
			continue
		# Los personajes locales sin registro canónico conservan su instancia;
		# sólo se retiran identidades que ya no pertenecen al catálogo de Torres.
		npc.remove_from_group("torres_game_npc")
		npc.remove_from_group("interactable")
		npc.queue_free()


func materializar_npcs_reino_torres() -> void:
	if not is_instance_valid(_zone_manager) or _zone_manager.call("obtener_tipo_actual") != "reino_torres":
		return
	if not WorldData.cargado:
		return

	var zona: Node = _zone_manager.call("obtener_zona_actual") as Node2D
	if not is_instance_valid(zona):
		return

	# Reutilizar una captura estable del grupo durante toda la reconciliación.
	# Las funciones retiran del grupo inmediatamente a los nodos descartados.
	var npcs_actuales := _entities.get_tree().get_nodes_in_group("torres_game_npc")
	_deduplicar_npcs_reino_torres(npcs_actuales)
	_retirar_npcs_canonicos_ausentes(npcs_actuales)
	var existentes: Dictionary = {}
	for npc_existente in npcs_actuales:
		if (
			npc_existente is Creature
			and npc_reutilizable_en_reconciliacion(npc_existente)
			and npc_existente.is_in_group("torres_game_npc")
		):
			existentes[(npc_existente as Creature).get_personaje_game_id()] = npc_existente

	var creados := 0
	for personaje_variant in WorldData.obtener_personajes_game():
		if not personaje_variant is Dictionary:
			continue
		var personaje := personaje_variant as Dictionary
		if str(personaje.get("reino_clave", "")).strip_edges().to_lower() != "torres":
			continue

		var personaje_id := str(personaje.get("id", "")).strip_edges()
		if personaje_id.is_empty():
			continue

		var nombre := str(personaje.get("nombre", "NPC")).strip_edges()
		var ubicacion := str(personaje.get("ubicacion_clave", "")).strip_edges().to_lower()
		if ubicacion.is_empty() or ubicacion == "null" or not NPC_SCHEDULE_SYSTEM_SCRIPT.tiene_ubicacion(ubicacion):
			ubicacion = "plaza"
		var rutinas_variant: Variant = personaje.get("rutinas", [])
		var rutinas_actualizadas: Array = rutinas_variant.duplicate(true) if rutinas_variant is Array else []

		if existentes.has(personaje_id):
			var npc_existente := existentes[personaje_id] as Creature
			if is_instance_valid(npc_existente):
				npc_existente.datos["rutinas"] = rutinas_actualizadas
				npc_existente.datos["ubicacion_clave"] = ubicacion # Lugar de trabajo/respaldo, nunca el hogar.
				npc_existente.datos["hogar_clave"] = NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_clave_hogar(npc_existente.get_nombre_visual(), "plaza")
				var hogar_existente := NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_posicion_hogar(npc_existente.get_nombre_visual(), "plaza")
				if zona.has_method("obtener_destino_rutina_local"):
					var hogar_escena: Variant = zona.call("obtener_destino_rutina_local", str(npc_existente.datos.get("hogar_clave", "plaza")))
					if hogar_escena is Vector2 and hogar_escena != Vector2.ZERO:
						hogar_existente = hogar_escena
				npc_existente.datos["posicion_hogar_local"] = hogar_existente
				if not bool(npc_existente.get_meta("hogar_inicializado", false)):
					npc_existente.global_position = zona.to_global(hogar_existente)
					npc_existente.set_meta("hogar_inicializado", true)
				var dialogo_actualizado := WorldData.obtener_dialogo_game(personaje_id)
				if not dialogo_actualizado.is_empty():
					npc_existente.datos["dialogo"] = dialogo_actualizado
				npc_existente.set_meta("rutina_firma", "")
			continue

		var criatura_id := str(personaje.get("criatura_id", "")).strip_edges()
		var criatura_data := WorldData.obtener_criatura(criatura_id).duplicate(true)
		if criatura_data.is_empty():
			push_warning("Main: no se pudo resolver el cuerpo humano del NPC " + nombre)
			continue

		criatura_data["nombre_individual"] = nombre
		criatura_data["personaje_game_id"] = personaje_id
		criatura_data["reino_game_id"] = str(personaje.get("reino_game_id", ""))
		criatura_data["reino_nombre"] = "Torres"
		criatura_data["ubicacion_clave"] = ubicacion # Lugar de trabajo/respaldo, nunca el hogar.
		criatura_data["hogar_clave"] = NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_clave_hogar(nombre, "plaza")
		criatura_data["rutinas"] = rutinas_actualizadas

		var dialogo := WorldData.obtener_dialogo_game(personaje_id)
		if not dialogo.is_empty():
			criatura_data["dialogo"] = dialogo

		var escena_criatura := _resolver_escena_criatura.call()
		if escena_criatura == null:
			push_warning("Main: no se pudo cargar la escena del NPC " + nombre)
			continue
		var npc := escena_criatura.instantiate() as Creature
		if npc == null:
			push_warning("Main: no se pudo instanciar el NPC " + nombre)
			continue

		# Los NPC usan el movimiento del cuerpo CharacterBody2D, con máscara
		# para geometría estática. No bloquean al jugador ni entre sí.
		npc.move_speed = 48.0
		npc.collision_layer = 0
		npc.collision_mask = 1
		npc.mostrar_nombre_debug = false
		npc.configurar_dependencias(
			_dialogue_system,
			MissionManager,
			_entities,
			_world_items,
			WorldData
		)
		npc.configurar(criatura_data)
		_entities.add_child(npc)
		# Los NPC civiles ignoran al jugador y no participan en combate.
		if is_instance_valid(_player):
			npc.add_collision_exception_with(_player)
		npc.remove_from_group("creatures")
		npc.remove_from_group("damageable")
		var movimiento_inicial := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento_inicial != null:
			movimiento_inicial.detener_por_rutina()

		var desplazamiento_plaza := Vector2.ZERO
		if ubicacion == "plaza":
			desplazamiento_plaza = Vector2(
				float((creados % 3) - 1) * 28.0,
				float(int(creados / 3)) * 24.0
			)
		var hogar_clave := NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_clave_hogar(nombre, "plaza")
		npc.datos["hogar_clave"] = hogar_clave
		var posicion_hogar_local: Vector2 = NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_posicion_inicial(hogar_clave) + desplazamiento_plaza
		if zona.has_method("obtener_destino_rutina_local"):
			var hogar_escena: Variant = zona.call("obtener_destino_rutina_local", hogar_clave)
			if hogar_escena is Vector2 and hogar_escena != Vector2.ZERO:
				posicion_hogar_local = hogar_escena + desplazamiento_plaza
		npc.datos["posicion_hogar_local"] = posicion_hogar_local
		npc.global_position = zona.to_global(posicion_hogar_local)
		npc.set_meta("hogar_inicializado", true)
		npc.set_meta("personaje_game_id", personaje_id)
		npc.add_to_group("torres_game_npc")
		if zona.has_method("registrar_npc_materializado"):
			zona.call("registrar_npc_materializado", npc)
		npc.remove_from_group("creatures")
		npc.remove_from_group("damageable")

		var ai := npc.get_node_or_null("AIController")
		if ai != null:
			ai.set_process(false)
			ai.set_physics_process(false)
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento != null:
			movimiento.detener_por_rutina()
			movimiento.set_process(false)
			movimiento.set_physics_process(false)

		existentes[personaje_id] = npc
		creados += 1

	_materializar_habitantes_sin_oficio(zona)
## Habitantes civiles de Torres. No tienen empleos ni registros canónicos
## en Supabase: sus hogares, preferencias y recorridos son datos locales.
func _materializar_habitantes_sin_oficio(zona: Node2D) -> void:
	if not is_instance_valid(zona):
		return
	var plantilla: Creature = null
	var existentes_locales: Dictionary = {}
	var existentes_por_nombre: Dictionary = {}
	for npc_variant in _entities.get_tree().get_nodes_in_group("torres_game_npc"):
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc_existente := npc_variant as Creature
		if not npc_reutilizable_en_reconciliacion(npc_existente):
			npc_existente.remove_from_group("torres_game_npc")
			npc_existente.remove_from_group("interactable")
			continue
		if plantilla == null:
			plantilla = npc_existente
		var clave_existente := str(npc_existente.get_meta("habitante_local_clave", ""))
		if not clave_existente.is_empty():
			existentes_locales[clave_existente] = npc_existente
		var nombre_existente := npc_existente.get_nombre_visual().strip_edges().to_lower()
		if not nombre_existente.is_empty() and not existentes_por_nombre.has(nombre_existente):
			existentes_por_nombre[nombre_existente] = npc_existente

	# Los habitantes locales no deben depender de que Supabase haya entregado
	# primero otro NPC para servir de plantilla.
	var datos_plantilla: Dictionary = {
		"id": "habitante_local",
		"nombre": "Humano",
		"stats_dnd": {"hp_max": 20, "ac": 10}
	}
	if is_instance_valid(plantilla):
		datos_plantilla = plantilla.datos.duplicate(true)
		datos_plantilla["nombre"] = "Humano"

	var habitantes: Array[Dictionary] = HABITANTES_LOCALES

	var nombres_canonicos_globales: Dictionary = {}
	for personaje_variant in WorldData.obtener_personajes_game():
		if not personaje_variant is Dictionary:
			continue
		var personaje := personaje_variant as Dictionary
		var nombre_canonico := str(personaje.get("nombre", "")).strip_edges().to_lower()
		if not nombre_canonico.is_empty():
			nombres_canonicos_globales[nombre_canonico] = true

	for habitante in habitantes:
		var clave := str(habitante.get("clave", ""))
		if existentes_locales.has(clave):
			continue

		# Mara, Ivo y Nima ya pueden venir como personajes canónicos desde
		# Supabase. En ese caso se enriquece esa misma instancia con sus datos
		# sociales locales; nunca se crea una segunda copia del personaje.
		var nombre_habitante := str(habitante.get("nombre", "Habitante")).strip_edges().to_lower()
		var npc_canonico := existentes_por_nombre.get(nombre_habitante) as Creature
		if is_instance_valid(npc_canonico):
			npc_canonico.set_meta("habitante_local_clave", clave)
			npc_canonico.set_meta("habitante_sin_oficio", true)
			npc_canonico.set_meta("perfil_personalidad", str(habitante.get("personalidad", "")))
			npc_canonico.set_meta("historia_local", str(habitante.get("historia", "")))
			var rutinas_canonicas: Variant = npc_canonico.datos.get("rutinas", [])
			if not rutinas_canonicas is Array or (rutinas_canonicas as Array).is_empty():
				npc_canonico.datos["rutinas"] = habitante.get("rutinas", []).duplicate(true)
			if clave == "ivo":
				npc_canonico.set_meta("estado_salud", "enfermedad_cronica")
				npc_canonico.set_meta("fatiga_frecuente", true)
			elif clave == "mara":
				npc_canonico.set_meta("confianza_local", int(GameState.world_state.flags.get("confianza_mara", 0)))
				npc_canonico.set_meta("identidad_protegida", true)
			continue

		# Si el personaje tiene registro canónico en otro reino, no crear aquí
		# una segunda versión local sin ID que rompa sus relaciones persistentes.
		if nombres_canonicos_globales.has(nombre_habitante):
			continue

		var datos := datos_plantilla.duplicate(true)
		datos.erase("personaje_game_id")
		datos["nombre_individual"] = str(habitante.get("nombre", "Habitante"))
		datos["sprite_key"] = str(habitante.get("sprite", ""))
		datos["ubicacion_clave"] = "plaza"
		datos["hogar_clave"] = str(habitante.get("hogar", "plaza"))
		datos["rutinas"] = habitante.get("rutinas", []).duplicate(true)
		datos["dialogo"] = {
			"variantes": [{
				"clave": "principal",
				"lineas": [{
					"hablante": str(habitante.get("nombre", "Habitante")),
					"texto": _obtener_presentacion_habitante_local(clave)
				}]
			}]
		}
		var escena_criatura := _resolver_escena_criatura.call()
		if escena_criatura == null:
			continue
		var npc := escena_criatura.instantiate() as Creature
		if npc == null:
			continue
		npc.move_speed = 30.0 if clave == "ivo" else (43.0 if clave == "mara" else 48.0)
		npc.collision_layer = 0
		npc.collision_mask = 1
		npc.mostrar_nombre_debug = false
		npc.configurar_dependencias(_dialogue_system, MissionManager, _entities, _world_items, WorldData)
		npc.configurar(datos)
		_entities.add_child(npc)
		# Reintentar con el nodo ya dentro del árbol para asegurar que Godot
		# resuelva la textura importada del personaje.
		npc.call_deferred("_cargar_sprite")
		if is_instance_valid(_player):
			npc.add_collision_exception_with(_player)
		npc.remove_from_group("creatures")
		npc.remove_from_group("damageable")
		npc.add_to_group("torres_game_npc")
		if zona.has_method("registrar_npc_materializado"):
			zona.call("registrar_npc_materializado", npc)
		npc.set_meta("habitante_sin_oficio", true)
		npc.set_meta("perfil_personalidad", str(habitante.get("personalidad", "")))
		npc.set_meta("historia_local", str(habitante.get("historia", "")))
		if clave == "ivo":
			npc.set_meta("estado_salud", "enfermedad_cronica")
			npc.set_meta("fatiga_frecuente", true)
		elif clave == "mara":
			npc.set_meta("confianza_local", int(GameState.world_state.flags.get("confianza_mara", 0)))
			npc.set_meta("identidad_protegida", true)
		npc.set_meta("habitante_local_clave", clave)
		npc.set_meta("hogar_inicializado", true)
		var hogar_clave := str(habitante.get("hogar", "plaza"))
		var hogar_local := NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_posicion_inicial(hogar_clave)
		if zona.has_method("obtener_destino_rutina_local"):
			var hogar_escena: Variant = zona.call("obtener_destino_rutina_local", hogar_clave)
			if hogar_escena is Vector2 and hogar_escena != Vector2.ZERO:
				hogar_local = hogar_escena
		npc.datos["posicion_hogar_local"] = hogar_local
		npc.global_position = zona.to_global(hogar_local)
		var ai := npc.get_node_or_null("AIController")
		if ai != null:
			ai.set_process(false)
			ai.set_physics_process(false)
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento != null:
			movimiento.detener_por_rutina()
			movimiento.set_process(false)
			movimiento.set_physics_process(false)


func _materializar_habitantes_sin_oficio(zona: Node2D) -> void:
	if not is_instance_valid(zona):
		return
	var plantilla: Creature = null
	var existentes_locales: Dictionary = {}
	var existentes_por_nombre: Dictionary = {}
	for npc_variant in _entities.get_tree().get_nodes_in_group("torres_game_npc"):
		if not npc_variant is Creature or not is_instance_valid(npc_variant):
			continue
		var npc_existente := npc_variant as Creature
		if not npc_reutilizable_en_reconciliacion(npc_existente):
			npc_existente.remove_from_group("torres_game_npc")
			npc_existente.remove_from_group("interactable")
			continue
		if plantilla == null:
			plantilla = npc_existente
		var clave_existente := str(npc_existente.get_meta("habitante_local_clave", ""))
		if not clave_existente.is_empty():
			existentes_locales[clave_existente] = npc_existente
		var nombre_existente := npc_existente.get_nombre_visual().strip_edges().to_lower()
		if not nombre_existente.is_empty() and not existentes_por_nombre.has(nombre_existente):
			existentes_por_nombre[nombre_existente] = npc_existente

	# Los habitantes locales no deben depender de que Supabase haya entregado
	# primero otro NPC para servir de plantilla.
	var datos_plantilla: Dictionary = {
		"id": "habitante_local",
		"nombre": "Humano",
		"stats_dnd": {"hp_max": 20, "ac": 10}
	}
	if is_instance_valid(plantilla):
		datos_plantilla = plantilla.datos.duplicate(true)
		datos_plantilla["nombre"] = "Humano"

	var habitantes: Array[Dictionary] = HABITANTES_LOCALES

	var nombres_canonicos_globales: Dictionary = {}
	for personaje_variant in WorldData.obtener_personajes_game():
		if not personaje_variant is Dictionary:
			continue
		var personaje := personaje_variant as Dictionary
		var nombre_canonico := str(personaje.get("nombre", "")).strip_edges().to_lower()
		if not nombre_canonico.is_empty():
			nombres_canonicos_globales[nombre_canonico] = true

	for habitante in habitantes:
		var clave := str(habitante.get("clave", ""))
		if existentes_locales.has(clave):
			continue

		# Mara, Ivo y Nima ya pueden venir como personajes canónicos desde
		# Supabase. En ese caso se enriquece esa misma instancia con sus datos
		# sociales locales; nunca se crea una segunda copia del personaje.
		var nombre_habitante := str(habitante.get("nombre", "Habitante")).strip_edges().to_lower()
		var npc_canonico := existentes_por_nombre.get(nombre_habitante) as Creature
		if is_instance_valid(npc_canonico):
			npc_canonico.set_meta("habitante_local_clave", clave)
			npc_canonico.set_meta("habitante_sin_oficio", true)
			npc_canonico.set_meta("perfil_personalidad", str(habitante.get("personalidad", "")))
			npc_canonico.set_meta("historia_local", str(habitante.get("historia", "")))
			var rutinas_canonicas: Variant = npc_canonico.datos.get("rutinas", [])
			if not rutinas_canonicas is Array or (rutinas_canonicas as Array).is_empty():
				npc_canonico.datos["rutinas"] = habitante.get("rutinas", []).duplicate(true)
			if clave == "ivo":
				npc_canonico.set_meta("estado_salud", "enfermedad_cronica")
				npc_canonico.set_meta("fatiga_frecuente", true)
			elif clave == "mara":
				npc_canonico.set_meta("confianza_local", int(GameState.world_state.flags.get("confianza_mara", 0)))
				npc_canonico.set_meta("identidad_protegida", true)
			continue

		# Si el personaje tiene registro canónico en otro reino, no crear aquí
		# una segunda versión local sin ID que rompa sus relaciones persistentes.
		if nombres_canonicos_globales.has(nombre_habitante):
			continue

		var datos := datos_plantilla.duplicate(true)
		datos.erase("personaje_game_id")
		datos["nombre_individual"] = str(habitante.get("nombre", "Habitante"))
		datos["sprite_key"] = str(habitante.get("sprite", ""))
		datos["ubicacion_clave"] = "plaza"
		datos["hogar_clave"] = str(habitante.get("hogar", "plaza"))
		datos["rutinas"] = habitante.get("rutinas", []).duplicate(true)
		datos["dialogo"] = {
			"variantes": [{
				"clave": "principal",
				"lineas": [{
					"hablante": str(habitante.get("nombre", "Habitante")),
					"texto": _obtener_presentacion_habitante_local(clave)
				}]
			}]
		}
		var escena_criatura := _resolver_escena_criatura.call()
		if escena_criatura == null:
			continue
		var npc := escena_criatura.instantiate() as Creature
		if npc == null:
			continue
		npc.move_speed = 30.0 if clave == "ivo" else (43.0 if clave == "mara" else 48.0)
		npc.collision_layer = 0
		npc.collision_mask = 1
		npc.mostrar_nombre_debug = false
		npc.configurar_dependencias(_dialogue_system, MissionManager, _entities, _world_items, WorldData)
		npc.configurar(datos)
		_entities.add_child(npc)
		# Reintentar con el nodo ya dentro del árbol para asegurar que Godot
		# resuelva la textura importada del personaje.
		npc.call_deferred("_cargar_sprite")
		if is_instance_valid(_player):
			npc.add_collision_exception_with(_player)
		npc.remove_from_group("creatures")
		npc.remove_from_group("damageable")
		npc.add_to_group("torres_game_npc")
		if zona.has_method("registrar_npc_materializado"):
			zona.call("registrar_npc_materializado", npc)
		npc.set_meta("habitante_sin_oficio", true)
		npc.set_meta("perfil_personalidad", str(habitante.get("personalidad", "")))
		npc.set_meta("historia_local", str(habitante.get("historia", "")))
		if clave == "ivo":
			npc.set_meta("estado_salud", "enfermedad_cronica")
			npc.set_meta("fatiga_frecuente", true)
		elif clave == "mara":
			npc.set_meta("confianza_local", int(GameState.world_state.flags.get("confianza_mara", 0)))
			npc.set_meta("identidad_protegida", true)
		npc.set_meta("habitante_local_clave", clave)
		npc.set_meta("hogar_inicializado", true)
		var hogar_clave := str(habitante.get("hogar", "plaza"))
		var hogar_local := NPC_SCHEDULE_SYSTEM_SCRIPT.obtener_posicion_inicial(hogar_clave)
		if zona.has_method("obtener_destino_rutina_local"):
			var hogar_escena: Variant = zona.call("obtener_destino_rutina_local", hogar_clave)
			if hogar_escena is Vector2 and hogar_escena != Vector2.ZERO:
				hogar_local = hogar_escena
		npc.datos["posicion_hogar_local"] = hogar_local
		npc.global_position = zona.to_global(hogar_local)
		var ai := npc.get_node_or_null("AIController")
		if ai != null:
			ai.set_process(false)
			ai.set_physics_process(false)
		var movimiento := npc.get_node_or_null("CreatureMovement") as CreatureMovement
		if movimiento != null:
			movimiento.detener_por_rutina()
			movimiento.set_process(false)
			movimiento.set_physics_process(false)


func _obtener_presentacion_habitante_local(clave: String) -> String:
	match clave:
		"mara":
			return "Hola. Soy Mara. Suelo estar por aquí, aunque prefiero los lugares tranquilos. Si necesitas algo, puedes preguntarme."
		"ivo":
			return "¡Buenas! Soy Ivo. Si me ves sentado un rato, no te preocupes: a veces me canso más rápido de lo que quisiera. Pero siempre tengo tiempo para conversar."
		"nima":
			return "¡Hola! Soy Nima. Estoy investigando algunos fenómenos Oris por mi cuenta, aunque intento no pasarme el día encerrada entre apuntes. ¿Qué tal va todo?"
	return "Hola. Vivo por aquí."