extends Node
class_name CreatureAI

const CreaturePerceptionScript = preload("res://scripts/creatures/creature_perception.gd")
const CreatureTargetSelectorScript = preload("res://scripts/creatures/creature_target_selector.gd")
const CreatureStateDecisionScript = preload("res://scripts/creatures/creature_state_decision.gd")
const CreatureUtilityAIScript = preload("res://scripts/creatures/creature_utility_ai.gd")
const CreatureInteractionMemoryScript = preload("res://scripts/creatures/creature_interaction_memory.gd")


signal estado_cambiado(anterior: int, nuevo: int)


enum Estado {
	IDLE,
	EXPLORANDO,
	INVESTIGANDO,
	PERSIGUIENDO,
	ATACANDO,
	HUYENDO,
	RECUPERANDO,
	ADHERIDO,
	SALTANDO_LEJOS
}


enum Perfil {
	GENERICO,
	FLAXIS,
	ZLISH,
	LIGNIANOS,
	DRAMARIAS,
	CAMBIAFORMAS,
	ESPIRITU_ESTELAR,
	RANCRODEEN,
	GUARDIAN,
	CAZADOR
}


@export_category("State Machine")
@export var estado_inicial: Estado = Estado.EXPLORANDO
@export var mostrar_estado_debug: bool = false
@export var intervalo_pensamiento: float = 0.12
## La máquina de estados no necesita recalcularse cada frame.
## El movimiento continúa a la frecuencia física normal; aquí sólo
## reducimos la frecuencia de las decisiones costosas.
@export var intervalo_estado: float = 0.08
@export var duracion_investigacion: float = 1.20


@export_category("Compatibilidad de IA antiguas")
@export var distancia_deteccion: float = 150.0
@export var distancia_contacto: float = 12.0


@export_category("Flaxis")
@export var velocidad_persecucion: float = 50.0
@export var velocidad_lanzamiento: float = 220.0
@export var duracion_lanzamiento: float = 0.70
@export var dano_mordida: int = 8
@export var enfriamiento_ataque: float = 1.50
@export var enfriamiento_fallido: float = 1.20


@export_category("Zlish")
@export var zlish_distancia_huida: float = 130.0
@export var zlish_velocidad_huida: float = 65.0
@export var zlish_distancia_segura: float = 220.0


@export_category("Dramarias")
@export var dramarias_distancia_ataque: float = 14.0
@export var dramarias_dano_contacto: int = 6
@export var dramarias_enfriamiento: float = 1.0

@export_category("Lignianos")
@export var ligniano_velocidad_carga: float = 45.0
@export var ligniano_dano_contacto: int = 6
@export var ligniano_duracion_slow: float = 2.0
@export var ligniano_enfriamiento: float = 2.0


var criatura: Creature = null
var objetivo: Node2D = null
var configuracion_ia: Dictionary = {}
var relaciones_ecologicas: Array = []
var _relaciones_ecologicas_por_par: Dictionary = {}
var jugador: Node2D = null
var entity_manager: WorldEntityManager = null
var inventory: GarliaInventory = null
var combat_system: CombatSystem = null
var world_items: GarliaWorldItems = null
var world_atmosphere: WorldAtmosphere = null

var actividad_horaria: String = "explorar"
var _brillo_horario_activo: bool = false
var _objetivo_alimento: WorldItem = null
var _ids_alimento_cache: Array[String] = []
var _ids_alimento_cache_valido: bool = false
var _tiempo_busqueda_alimento: float = 0.0
var _alimentacion_realizada: bool = false
var _hambre_actual: float = 0.0
var _fatiga_actual: float = 0.0
var _descanso_por_fatiga: bool = false
var _memoria_interaccion: CreatureInteractionMemory = CreatureInteractionMemoryScript.new()


func configurar_dependencias(
	nuevo_jugador: Node,
	nuevo_entity_manager: WorldEntityManager,
	nuevo_inventory: GarliaInventory,
	nuevo_combat_system: CombatSystem,
	nuevo_world_items: GarliaWorldItems,
	nuevas_relaciones_ecologicas: Array = [],
	nuevo_world_atmosphere: WorldAtmosphere = null
) -> void:
	jugador = nuevo_jugador as Node2D
	entity_manager = nuevo_entity_manager
	inventory = nuevo_inventory
	combat_system = nuevo_combat_system
	world_items = nuevo_world_items
	world_atmosphere = nuevo_world_atmosphere
	_climate_system_node = null
	_estado_ambiental_cache_valido = false
	# WorldEntityFactory mantiene una instantánea aislada y la reemplaza al
	# actualizar las reglas. Las IA sólo la consultan: compartirla evita una
	# copia profunda completa por cada criatura materializada.
	relaciones_ecologicas = nuevas_relaciones_ecologicas
	_reconstruir_indice_relaciones_ecologicas()




var estado: Estado = Estado.IDLE
var perfil: Perfil = Perfil.GENERICO


var ultima_posicion_objetivo: Vector2 = Vector2.ZERO
var objetivo_detectado: bool = false
var _hay_ultima_posicion_objetivo: bool = false


var _tiempo_pensamiento: float = 0.0
var _tiempo_estado: float = 0.0
var _tiempo_estado_proceso: float = 0.0
var _tiempo_rutina_auxiliar: float = 0.0
const INTERVALO_RUTINA_AUXILIAR: float = 0.20
const CLAVES_CONTEXTO_AMBIENTAL := ["bioma_id", "ecosistema_id", "habitat_id"]
var _tiempo_accion: float = 0.0
var _tiempo_recuperacion: float = 0.0
var _tiempo_adherido: float = 0.0
var _tiempo_danio_adherido: float = 0.0
var _tiempo_teleport: float = 0.0
var _tiempo_preparacion_flaxis: float = 0.0
var _tiempo_preparacion_rancrodeen: float = 0.0
var _rancrodeen_preparacion_completada: bool = false
var _tiempo_preparacion_ligniano: float = 0.0


var _objetivo_ataque: Vector2 = Vector2.ZERO
var _direccion_salto: Vector2 = Vector2.ZERO
var _ataque_resuelto: bool = false


var _movimiento: CreatureMovement = null
var _velocidad_normal: float = 20.0
var _velocidad_base_actual: float = 20.0
var _ultimo_modificador_ambiental: float = -1.0
var _tiempo_revision_ambiental: float = 0.0
var _debug_performance_node: Node = null
var _climate_system_node: Node = null
var _estado_ambiental_cache: Dictionary = {}
var _estado_ambiental_cache_valido: bool = false
var objeto_robado: Dictionary = {}


func _ready() -> void:
	_configurar_desde_padre()

	if criatura == null:
		push_error(
			"CreatureAI: el nodo padre no es una Creature."
		)
		set_physics_process(false)
		return

	# GarliaDebug es un autoload estable: resolverlo una vez evita una
	# búsqueda de ruta absoluta por cada sección medida y por cada criatura.
	_debug_performance_node = get_node_or_null("/root/GarliaDebug")

	if not criatura.configuracion_actualizada.is_connected(configurar_criatura):
		criatura.configuracion_actualizada.connect(configurar_criatura)
	if not criatura.danio_recibido.is_connected(al_recibir_danio):
		criatura.danio_recibido.connect(al_recibir_danio)

	_encontrar_movimiento()
	_refrescar_configuracion()
	_restaurar_necesidades_runtime()
	_inicializar_fases_de_actualizacion()
	_aplicar_configuracion_movimiento()
	_cambiar_estado_forzado(estado_inicial)


func _inicializar_fases_de_actualizacion() -> void:
	# Los chunks materializan muchas criaturas en el mismo frame. Distribuir
	# sus primeros ticks de percepción, decisión y rutina evita que todas
	# recorran candidatos/estados simultáneamente sin reducir la frecuencia
	# media ni detener necesidades, memoria o locomoción.
	var fase := calcular_fase_inicial(get_instance_id())
	_tiempo_pensamiento = fase * maxf(intervalo_pensamiento, 0.02)
	_tiempo_estado_proceso = fase * maxf(intervalo_estado, 0.02)
	_tiempo_rutina_auxiliar = fase * INTERVALO_RUTINA_AUXILIAR


static func calcular_fase_inicial(instance_id: int) -> float:
	# La razón áurea distribuye IDs consecutivos por todo el intervalo
	# sin depender del RNG ni de la especie o de la posición en el mundo.
	return fposmod(float(instance_id) * 0.61803398875, 1.0)


func configurar_relaciones_ecologicas(nuevas_relaciones_ecologicas: Array) -> void:
	# La fábrica publica una nueva instantánea; esta referencia es de sólo lectura.
	relaciones_ecologicas = nuevas_relaciones_ecologicas
	_reconstruir_indice_relaciones_ecologicas()


func configurar_criatura() -> void:
	_estado_ambiental_cache_valido = false
	_refrescar_configuracion()
	_aplicar_configuracion_movimiento()

	if criatura == null:
		return

	if not criatura.is_alive:
		_cambiar_estado(Estado.IDLE)


func _physics_process(delta: float) -> void:
	if criatura == null:
		return

	if not is_instance_valid(criatura):
		return

	if not criatura.is_alive:
		if estado != Estado.IDLE:
			_cambiar_estado(Estado.IDLE)
		return

	_tiempo_teleport = maxf(
		_tiempo_teleport - delta,
		0.0
	)

	_tiempo_revision_ambiental += delta
	if _tiempo_revision_ambiental >= 0.75:
		_tiempo_revision_ambiental = 0.0
		_refrescar_estado_ambiental_cache()
		_actualizar_velocidad_ambiental()

	_actualizar_memoria_interaccion(delta)
	if _debe_actualizar_rutina_auxiliar(delta):
		_actualizar_rutina()
		_aplicar_prioridad_necesidades()
		_publicar_actividad_rutina()
	_actualizar_necesidades(delta)

	# La locomoción corre en otro nodo y en cada frame físico; detenerla aquí
	# evita que avance entre dos ticks de decisión de la máquina de estados.
	if not _movimiento_permitido():
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()

	var en_descanso_programado := actividad_horaria == "dormir" or actividad_horaria == "reposar"

	_tiempo_pensamiento -= delta

	if _tiempo_pensamiento <= 0.0:
		_tiempo_pensamiento = maxf(
			intervalo_pensamiento,
			0.01
		)
		_medir_debug_seccion("CreatureAI/Percepcion", func() -> void:
			_actualizar_percepcion()
		)

	# Dormir o reposar no desactiva la percepción, pero un objetivo cualquiera
	# tampoco basta para interrumpir el descanso: debe estar detectado y la
	# especie debe tener una respuesta definida ante él.
	var interrupcion_relevante := false
	if objetivo_detectado and objetivo != null and is_instance_valid(objetivo):
		var respuesta := _obtener_respuesta_a_objetivo()
		interrupcion_relevante = respuesta in ["atacar", "huir", "perseguir", "investigar"]
	if en_descanso_programado and not interrupcion_relevante:
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()
		return

	# El movimiento de CreatureMovement sigue ejecutándose en cada
	# physics frame. Sólo la lógica de decisión se agrupa en ticks.
	_tiempo_estado_proceso += delta
	var intervalo_decision := maxf(intervalo_estado, 0.02)
	if _tiempo_estado_proceso >= intervalo_decision:
		var delta_decision := _tiempo_estado_proceso
		_tiempo_estado_proceso = 0.0
		_medir_debug_seccion("CreatureAI/Estado", func() -> void:
			_procesar_estado(delta_decision)
		)


func _debe_actualizar_rutina_auxiliar(delta: float) -> bool:
	# El horario y la selección de prioridades no requieren frecuencia física.
	# Se agrupan en un tick corto; necesidades y memoria siguen acumulando delta
	# en cada paso para no alterar su evolución temporal.
	_tiempo_rutina_auxiliar += maxf(delta, 0.0)
	if _tiempo_rutina_auxiliar + 0.000001 < INTERVALO_RUTINA_AUXILIAR:
		return false
	_tiempo_rutina_auxiliar = fposmod(_tiempo_rutina_auxiliar, INTERVALO_RUTINA_AUXILIAR)
	return true


func _medir_debug_seccion(nombre: String, accion: Callable) -> void:
	var debug := _debug_performance_node
	if not is_instance_valid(debug) or not debug.has_method("rendimiento_acumular"):
		accion.call()
		return

	var inicio := Time.get_ticks_usec()
	accion.call()
	var milisegundos := float(Time.get_ticks_usec() - inicio) / 1000.0
	debug.rendimiento_acumular(nombre, milisegundos)




# ============================================================
# STATE MACHINE
# ============================================================

func _cambiar_estado(nuevo_estado: Estado) -> void:
	if estado == nuevo_estado:
		return

	var anterior := estado

	_salir_estado(anterior)

	estado = nuevo_estado
	_tiempo_estado = 0.0

	_entrar_estado(nuevo_estado)

	estado_cambiado.emit(
		int(anterior),
		int(nuevo_estado)
	)

	if mostrar_estado_debug and criatura != null:
		print(
			"CreatureAI [",
			criatura.get_nombre(),
			"] ",
			_obtener_nombre_estado(anterior),
			" → ",
			_obtener_nombre_estado(nuevo_estado)
		)


func _cambiar_estado_forzado(nuevo_estado: Estado) -> void:
	estado = Estado.IDLE
	_cambiar_estado(nuevo_estado)


func get_estado() -> Estado:
	return estado


func get_estado_nombre() -> String:
	return _obtener_nombre_estado(estado)


func _obtener_nombre_estado(valor: Estado) -> String:
	match valor:
		Estado.IDLE:
			return "IDLE"
		Estado.EXPLORANDO:
			return "EXPLORANDO"
		Estado.INVESTIGANDO:
			return "INVESTIGANDO"
		Estado.PERSIGUIENDO:
			return "PERSIGUIENDO"
		Estado.ATACANDO:
			return "ATACANDO"
		Estado.HUYENDO:
			return "HUYENDO"
		Estado.RECUPERANDO:
			return "RECUPERANDO"
		Estado.ADHERIDO:
			return "ADHERIDO"
		Estado.SALTANDO_LEJOS:
			return "SALTANDO_LEJOS"

	return "DESCONOCIDO"


func _entrar_estado(nuevo_estado: Estado) -> void:
	match nuevo_estado:
		Estado.IDLE:
			criatura.detener_movimiento()

		Estado.EXPLORANDO:
			_hay_ultima_posicion_objetivo = false
			_establecer_velocidad(_velocidad_normal)
			criatura.liberar_control_movimiento()

		Estado.INVESTIGANDO:
			_establecer_velocidad(_velocidad_normal)
			criatura.tomar_control_movimiento()
			_tiempo_estado = 0.0

		Estado.PERSIGUIENDO:
			_iniciar_persecucion()

		Estado.ATACANDO:
			_iniciar_ataque()

		Estado.HUYENDO:
			_iniciar_huida()

		Estado.RECUPERANDO:
			criatura.detener_movimiento()

		Estado.ADHERIDO:
			_iniciar_estado_adherido()

		Estado.SALTANDO_LEJOS:
			_iniciar_estado_saltando_lejos()

	# Algunas entradas de estado toman el control o fijan una dirección.
	# La política de inmovilidad se reafirma después de cada transición.
	if not _movimiento_permitido():
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()


func _salir_estado(anterior: Estado) -> void:
	if anterior == Estado.ATACANDO and criatura != null and is_instance_valid(criatura):
		# El propio Creature controla la duración de la secuencia y restaura
		# el sprite original cuando termina.
		pass
	if anterior == Estado.ATACANDO:
		if perfil == Perfil.FLAXIS:
			_tiempo_preparacion_flaxis = 0.0
		if perfil == Perfil.RANCRODEEN:
			_tiempo_preparacion_rancrodeen = 0.0
			_rancrodeen_preparacion_completada = false
		if perfil == Perfil.LIGNIANOS:
			_tiempo_preparacion_ligniano = 0.0
		if criatura != null and is_instance_valid(criatura):
			criatura.modulate = Color.WHITE

	match anterior:
		Estado.INVESTIGANDO:
			_establecer_velocidad(_velocidad_normal)

		Estado.PERSIGUIENDO:
			_establecer_velocidad(_velocidad_normal)

		Estado.ATACANDO:
			_establecer_velocidad(_velocidad_normal)

		Estado.HUYENDO:
			_establecer_velocidad(_velocidad_normal)

		Estado.ADHERIDO:
			_establecer_velocidad(_velocidad_normal)


func _procesar_estado(delta: float) -> void:
	# Aplicar la política de movimiento antes de cualquier estado: explorar,
	# investigar, perseguir, huir y rutinas especiales no pueden saltársela.
	# Se conserva la percepción y se permite atacar únicamente desde el sitio.
	if not _movimiento_permitido():
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()

		if estado == Estado.ATACANDO:
			_procesar_atacando(delta)
		elif estado == Estado.RECUPERANDO:
			_procesar_recuperando(delta)
		elif (
			objetivo_detectado
			and objetivo != null
			and is_instance_valid(objetivo)
			and _obtener_respuesta_a_objetivo() == "atacar"
			and criatura.global_position.distance_to(objetivo.global_position)
				<= _obtener_distancia_contacto()
		):
			_cambiar_estado(Estado.ATACANDO)
		return

	_tiempo_estado += delta

	if actividad_horaria == "proteger":
		_procesar_proteccion(delta)
		return

	# La alimentación sólo se activa si la especie declara alimentos concretos.
	# Una amenaza con respuesta válida siempre tiene prioridad sobre comer.
	if actividad_horaria == "alimentarse" and _obtener_ids_alimento().size() > 0:
		var respuesta_amenaza := _obtener_respuesta_a_objetivo() if objetivo_detectado else ""
		var interrumpe_comida := respuesta_amenaza in ["atacar", "huir", "investigar"]
		if respuesta_amenaza == "perseguir" and not _es_seguimiento_ecologico(objetivo):
			interrumpe_comida = true
		if not interrumpe_comida:
			_procesar_alimentacion(delta)
			return

	match estado:
		Estado.IDLE:
			_procesar_idle()

		Estado.EXPLORANDO:
			_procesar_explorando()

		Estado.INVESTIGANDO:
			_procesar_investigando()

		Estado.PERSIGUIENDO:
			_procesar_persiguiendo()

		Estado.ATACANDO:
			_procesar_atacando(delta)

		Estado.HUYENDO:
			_procesar_huyendo()

		Estado.RECUPERANDO:
			_procesar_recuperando(delta)

		Estado.ADHERIDO:
			_procesar_adherido(delta)

		Estado.SALTANDO_LEJOS:
			_procesar_saltando_lejos(delta)


func _procesar_idle() -> void:
	criatura.detener_movimiento()

	if criatura.is_alive:
		_cambiar_estado(Estado.EXPLORANDO)


func _cambiar_a_respuesta_atacar() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	# Los ataques de contacto no deben empezar y terminar fuera de alcance.
	# Flaxis, Dramarias, Cambiaformas, Espíritu Estelar y Rancrodeen conservan
	# sus aproximaciones o ataques especializados.
	if perfil in [Perfil.GENERICO, Perfil.LIGNIANOS, Perfil.GUARDIAN, Perfil.CAZADOR]:
		var distancia := criatura.global_position.distance_to(objetivo.global_position)
		if distancia > _obtener_distancia_contacto():
			_cambiar_estado(Estado.PERSIGUIENDO)
			return

	_cambiar_estado(Estado.ATACANDO)


func _aplicar_decision_respuesta(
	respuesta: String,
	permitir_perseguir: bool,
	permitir_investigar: bool,
	estado_sin_respuesta: Estado
) -> void:
	# La política decide una intención; CreatureAI conserva la ejecución
	# concreta, incluida la comprobación de alcance antes de atacar.
	var decision := CreatureStateDecisionScript.resolver(
		respuesta,
		permitir_perseguir,
		permitir_investigar
	)

	match decision:
		CreatureStateDecisionScript.Decision.HUIR:
			_cambiar_estado(Estado.HUYENDO)
		CreatureStateDecisionScript.Decision.ATACAR:
			_cambiar_a_respuesta_atacar()
		CreatureStateDecisionScript.Decision.PERSEGUIR:
			_cambiar_estado(Estado.PERSIGUIENDO)
		CreatureStateDecisionScript.Decision.INVESTIGAR:
			_cambiar_estado(Estado.INVESTIGANDO)
		_:
			if estado != estado_sin_respuesta:
				_cambiar_estado(estado_sin_respuesta)


func _procesar_explorando() -> void:
	if perfil == Perfil.LIGNIANOS and not _movimiento_permitido():
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()

	if objetivo_detectado:
		_aplicar_decision_respuesta(
			_obtener_respuesta_a_objetivo(),
			true,
			true,
			Estado.EXPLORANDO
		)
	elif perfil != Perfil.LIGNIANOS or _movimiento_permitido():
		criatura.liberar_control_movimiento()


func _procesar_investigando() -> void:
	if perfil == Perfil.LIGNIANOS and not _movimiento_permitido():
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()

	if objetivo_detectado:
		_aplicar_decision_respuesta(
			_obtener_respuesta_a_objetivo(),
			false,
			false,
			Estado.EXPLORANDO
		)
		return

	# La memoria espacial sobrevive a la desaparición del nodo objetivo.
	# La criatura investiga la última posición conocida aunque el objetivo
	# haya muerto, salido del chunk o sido liberado del árbol.
	if not _hay_ultima_posicion_objetivo or _tiempo_estado >= duracion_investigacion:
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var direccion := criatura.global_position.direction_to(
		ultima_posicion_objetivo
	)

	if direccion.length_squared() <= 0.01:
		_cambiar_estado(Estado.EXPLORANDO)
		return

	criatura.tomar_control_movimiento()
	criatura.establecer_direccion_movimiento(direccion)


func _procesar_persiguiendo() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(
			Estado.INVESTIGANDO if _hay_ultima_posicion_objetivo else Estado.EXPLORANDO
		)
		return

	if not objetivo_detectado:
		_cambiar_estado(Estado.INVESTIGANDO)
		return

	var respuesta := _obtener_respuesta_a_objetivo()
	if respuesta == "huir":
		_cambiar_estado(Estado.HUYENDO)
		return
	if respuesta == "investigar":
		ultima_posicion_objetivo = objetivo.global_position
		_hay_ultima_posicion_objetivo = true
		_cambiar_estado(Estado.INVESTIGANDO)
		return
	if respuesta not in ["atacar", "perseguir"]:
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)

	if _es_objetivo_refugio() and distancia <= 28.0:
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()
		return

	# Una relación ecológica explícita de seguimiento acompaña sin atacar;
	# las persecuciones heredadas de perfiles agresivos conservan el combate.
	var seguimiento_ecologico := respuesta == "perseguir" and _es_seguimiento_ecologico(objetivo)
	if seguimiento_ecologico:
		var interaccion_variant: Variant = configuracion_ia.get("interaccion_ecologica", {})
		var interaccion: Dictionary = interaccion_variant if interaccion_variant is Dictionary else {}
		var distancia_seguimiento := maxf(float(interaccion.get("distancia_seguimiento", 36.0)), 8.0)
		if distancia <= distancia_seguimiento:
			criatura.detener_movimiento()
			criatura.tomar_control_movimiento()
			return

	var maxima := _obtener_distancia_maxima_persecucion()
	if maxima > 0.0 and distancia > maxima:
		_cambiar_estado(Estado.INVESTIGANDO)
		return

	_establecer_velocidad(
		_obtener_velocidad_persecucion()
	)
	criatura.tomar_control_movimiento()

	var direccion := criatura.global_position.direction_to(
		objetivo.global_position
	)

	criatura.establecer_direccion_movimiento(direccion)

	if perfil == Perfil.ZLISH and criatura != null and bool(criatura.get_meta("invasion_evento_activo", false)) and distancia <= _obtener_distancia_contacto():
		# Durante una incursión el Zlish se acerca, se adhiere brevemente y roba comida;
		# no entra en el estado de ataque ni aplica daño.
		_cambiar_estado(Estado.ADHERIDO)
		return
	if (respuesta == "atacar" or (respuesta == "perseguir" and not seguimiento_ecologico)) and distancia <= _obtener_distancia_contacto():
		_cambiar_estado(Estado.ATACANDO)


func _procesar_atacando(delta: float) -> void:
	match perfil:
		Perfil.DRAMARIAS:			_procesar_ataque_dramarias()
		Perfil.FLAXIS:
			_procesar_ataque_flaxis(delta)

		Perfil.LIGNIANOS:
			_procesar_ataque_lignianos(delta)

		Perfil.CAMBIAFORMAS:
			_procesar_ataque_cambiaformas()

		Perfil.ESPIRITU_ESTELAR:
			_procesar_ataque_contacto(
				delta,
				_obtener_danio_ataque(),
				_obtener_enfriamiento_ataque(),
				false
			)

		Perfil.RANCRODEEN:
			_procesar_ataque_rancrodeen(delta)

		Perfil.GUARDIAN:
			_procesar_ataque_contacto(
				delta,
				_obtener_danio_ataque(),
				_obtener_enfriamiento_ataque(),
				false
			)

		Perfil.CAZADOR:
			_procesar_ataque_contacto(
				delta,
				_obtener_danio_ataque(),
				_obtener_enfriamiento_ataque(),
				false
			)

		Perfil.GENERICO:
			_procesar_ataque_contacto(
				delta,
				_obtener_danio_ataque(),
				_obtener_enfriamiento_ataque(),
				false
			)

		_:
			_cambiar_estado(Estado.RECUPERANDO)


func _procesar_huyendo() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)

	var segura := _obtener_distancia_segura_huida()

	if distancia > segura:
		_cambiar_estado(Estado.EXPLORANDO)
		return

	_establecer_velocidad(
		_obtener_velocidad_huida()
	)
	criatura.tomar_control_movimiento()

	var direccion := objetivo.global_position.direction_to(
		criatura.global_position
	)

	criatura.establecer_direccion_movimiento(direccion)


func _procesar_recuperando(delta: float) -> void:
	criatura.detener_movimiento()

	_tiempo_recuperacion -= delta

	if _tiempo_recuperacion > 0.0:
		return

	_tiempo_recuperacion = 0.0

	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	if objetivo_detectado:
		_aplicar_decision_respuesta(
			_obtener_respuesta_a_objetivo(),
			true,
			true,
			Estado.EXPLORANDO
		)
	else:
		_cambiar_estado(Estado.INVESTIGANDO)


# ============================================================
# PERCEPCIÓN
# ============================================================

func _actualizar_percepcion() -> void:
	var candidatos := _obtener_candidatos_entidad()
	_refrescar_objetivo(candidatos, true)
	# La familiaridad no depende de que exista un objetivo hostil seleccionado.
	_registrar_avistamientos_cercanos(
		_obtener_distancia_deteccion(),
		candidatos,
		true
	)

	objetivo_detectado = false

	if objetivo == null or not is_instance_valid(objetivo):
		return

	if "is_alive" in objetivo:
		if not bool(objetivo.is_alive):
			return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)

	var deteccion := _obtener_distancia_deteccion()

	if _es_objetivo_refugio():
		var horario_variant: Variant = configuracion_ia.get("horario", {})
		if horario_variant is Dictionary:
			var radio_refugio := maxf(float((horario_variant as Dictionary).get("radio_refugio", 180.0)), 1.0)
			deteccion = maxf(deteccion, radio_refugio)
	if distancia <= deteccion:
		objetivo_detectado = true
		ultima_posicion_objetivo = objetivo.global_position
		_hay_ultima_posicion_objetivo = true




func _registrar_avistamientos_cercanos(radio: float, candidatos: Array[Node2D] = [], usar_candidatos_provistos: bool = false) -> void:
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)) or criatura == null:
		return
	var intensidad := CreatureUtilityAIScript.leer_numero(memoria, "familiaridad_por_encuentro", CreatureUtilityAIScript.leer_numero(memoria, "familiaridad_por_avistamiento", 0.25))
	var duracion := CreatureUtilityAIScript.leer_numero(memoria, "duracion_familiaridad", 120.0)
	var intervalo := CreatureUtilityAIScript.leer_numero(memoria, "intervalo_encuentro", CreatureUtilityAIScript.leer_numero(memoria, "intervalo_avistamiento", 4.0))
	var entidades := candidatos if usar_candidatos_provistos else _obtener_candidatos_entidad()
	for candidato in entidades:
		if candidato == null or not is_instance_valid(candidato) or candidato == criatura:
			continue
		if not candidato.is_inside_tree() or candidato.is_queued_for_deletion():
			continue
		if "is_alive" in candidato and not bool(candidato.get("is_alive")):
			continue
		if criatura.global_position.distance_squared_to(candidato.global_position) > radio * radio:
			continue
		_memoria_interaccion.registrar_encuentro_cercano(
			candidato,
			intensidad,
			duracion,
			intervalo
		)


func _obtener_candidatos_entidad() -> Array[Node2D]:
	return CreaturePerceptionScript.obtener_candidatos(
		criatura,
		jugador,
		entity_manager
	)

func _refrescar_objetivo(candidatos: Array[Node2D] = [], usar_candidatos_provistos: bool = false) -> void:
	# Los Lesfleeng liberados por un Ligniano protegen al objetivo que lo atacó.
	var objetivo_liberacion: Variant = null
	if criatura != null and criatura.has_meta("garlia_objetivo_liberacion"):
		objetivo_liberacion = criatura.get_meta("garlia_objetivo_liberacion")
	if objetivo_liberacion is Node2D and is_instance_valid(objetivo_liberacion) and (objetivo_liberacion as Node2D).is_inside_tree() and not objetivo_liberacion.is_in_group("garumis"):
		if not ("is_alive" in objetivo_liberacion) or bool(objetivo_liberacion.get("is_alive")):
			objetivo = objetivo_liberacion as Node2D
			return
		if criatura.has_meta("garlia_objetivo_liberacion"):
			criatura.remove_meta("garlia_objetivo_liberacion")
	elif criatura != null and criatura.has_meta("garlia_objetivo_liberacion"):
		criatura.remove_meta("garlia_objetivo_liberacion")

	# Sólo las especies reactivas necesitan consultar candidatos antes de
	# las decisiones de refugio. Si ya vienen de percepción, se reutilizan.
	var entidades: Array[Node2D] = []
	if usar_candidatos_provistos:
		# El parámetro ya es Array[Node2D]; compartirlo evita duplicar y volver
		# a recorrer todos los candidatos en cada ciclo de percepción.
		entidades = candidatos
	var candidatos_listos := usar_candidatos_provistos

	# Las respuestas especiales del bosque se asignan al jugador conectado
	# que realmente provocó la reacción, no al ancla oculta de Main.
	if _es_reactivo_bosque():
		if not usar_candidatos_provistos:
			entidades = _obtener_candidatos_entidad()
			candidatos_listos = true
		var jugador_bosque := _buscar_jugador_reactivo_bosque(entidades)
		if is_instance_valid(jugador_bosque):
			objetivo = jugador_bosque
			return

	if actividad_horaria == "proteger":
		objetivo = _buscar_amenaza_para_refugio()
		return

	if _debe_buscar_refugio():
		var refugio := _buscar_refugio()
		if refugio != null:
			objetivo = refugio
			return

	if not candidatos_listos:
		entidades = _obtener_candidatos_entidad()
	objetivo = CreatureTargetSelectorScript.seleccionar_mas_cercano(
		criatura,
		entidades,
		Callable(self, "_es_candidato_objetivo_valido")
	)



func _es_candidato_objetivo_valido(candidato: Node2D) -> bool:
	# La percepción puede incluir Garumis, pero la política hostil nunca.
	if candidato == null or not is_instance_valid(candidato) or candidato.is_in_group("garumis"):
		return false
	var es_jugador_conectado := candidato.is_in_group("player") or candidato == jugador
	if not es_jugador_conectado and not _es_objetivo_permitido(candidato):
		return false
	return _obtener_respuesta_para_objetivo(candidato) in ["atacar", "huir", "perseguir", "investigar"]


func _es_reactivo_bosque() -> bool:
	var nombre := criatura.get_nombre().strip_edges().to_lower()
	return nombre in ["feerin", "lignianos", "seiloris"]


func _es_seiloris() -> bool:
	return criatura.get_nombre().strip_edges().to_lower() == "seiloris"


func _jugador_es_agresor_bosque(jugador_objetivo: Node = null) -> bool:
	var candidato: Node = jugador_objetivo if is_instance_valid(jugador_objetivo) else jugador
	if not is_instance_valid(candidato):
		return false
	return bool(candidato.get_meta("garlia_bosque_agresor", false))


func _jugador_es_asesino_bosque(jugador_objetivo: Node = null) -> bool:
	var candidato: Node = jugador_objetivo if is_instance_valid(jugador_objetivo) else jugador
	if not is_instance_valid(candidato):
		return false
	return bool(candidato.get_meta("garlia_bosque_asesino", false))


func _jugador_debe_reaccionar_en_bosque(jugador_objetivo: Node = null) -> bool:
	if not _es_reactivo_bosque():
		return false

	if _es_seiloris():
		return _jugador_es_agresor_bosque(jugador_objetivo)

	return _jugador_es_asesino_bosque(jugador_objetivo)


func _buscar_jugador_reactivo_bosque(candidatos: Array[Node2D]) -> Node2D:
	if not _es_reactivo_bosque():
		return null
	var mejor: Node2D = null
	var mejor_distancia := INF
	for candidato in candidatos:
		if candidato != jugador and not candidato.is_in_group("player"):
			continue
		if not is_instance_valid(candidato) or not candidato.is_inside_tree():
			continue
		if "is_alive" in candidato and not bool(candidato.get("is_alive")):
			continue
		if not _jugador_debe_reaccionar_en_bosque(candidato):
			continue
		var distancia := criatura.global_position.distance_to(candidato.global_position)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = candidato
	return mejor


func _es_objetivo_permitido(candidato: Node2D) -> bool:
	var objetivos := str(
		configuracion_ia.get("objetivos", "")
	).strip_edges().to_lower()

	match objetivos:
		"todo":
			return true
		"presa":
			return _es_objetivo_ecologico_valido(candidato)
		_:
			return _es_objetivo_ecologico_valido(candidato)


func _es_objetivo_ecologico_valido(candidato: Node2D) -> bool:
	if candidato == null or not is_instance_valid(candidato) or candidato.is_in_group("garumis"):
		return false
	if not candidato is Creature:
		return false
	var tipo_relacion := _obtener_relacion_ecologica(candidato as Creature)
	return not _obtener_respuesta_ecologica(tipo_relacion).is_empty()


func _es_seguimiento_ecologico(candidato: Node2D) -> bool:
	if candidato == null or not is_instance_valid(candidato) or candidato.is_in_group("garumis"):
		return false
	if not candidato is Creature:
		return false
	var relacion := _obtener_relacion_ecologica(candidato as Creature)
	if relacion.is_empty():
		return false
	var respuestas_variant: Variant = configuracion_ia.get("respuestas_ecologicas", {})
	if not respuestas_variant is Dictionary:
		return false
	var respuestas := respuestas_variant as Dictionary
	return respuestas.has(relacion) and str(respuestas.get(relacion, "")).strip_edges().to_lower() == "perseguir"


func _obtener_respuesta_ecologica(tipo_relacion: String) -> String:
	var tipo := tipo_relacion.strip_edges().to_lower()
	if tipo.is_empty():
		return ""

	# Compatibilidad: las relaciones depredación/parasitismo mantienen
	# su respuesta histórica si no existe una regla específica.
	var respuestas: Variant = configuracion_ia.get("respuestas_ecologicas", {})
	if respuestas is Dictionary and (respuestas as Dictionary).has(tipo):
		var respuesta := str((respuestas as Dictionary).get(tipo, "")).strip_edges().to_lower()
		if respuesta in ["atacar", "huir", "perseguir", "investigar"]:
			return respuesta
		return ""

	if tipo in ["depredacion", "parasitismo"]:
		return "atacar"
	return ""


func _obtener_relacion_ecologica(
	candidato: Creature
) -> String:
	if criatura == null or candidato == null:
		return ""

	var origen_id := criatura.criatura_id
	var destino_id := candidato.criatura_id

	if origen_id.is_empty() or destino_id.is_empty():
		return ""

	var ecosistema_id := str(
		criatura.datos.get("ecosistema_id", "")
	)

	var mejor_tipo := ""
	var mejor_prioridad := -1

	for relacion_variant in relaciones_ecologicas:
		if not relacion_variant is Dictionary:
			continue

		var relacion := relacion_variant as Dictionary

		if str(relacion.get("criatura_origen_id", "")) != origen_id:
			continue
		if str(relacion.get("criatura_destino_id", "")) != destino_id:
			continue

		var relacion_ecosistema := str(
			relacion.get("ecosistema_id", "")
		)

		var prioridad := 0
		if not ecosistema_id.is_empty() and relacion_ecosistema == ecosistema_id:
			prioridad = 2
		elif relacion_ecosistema.is_empty():
			prioridad = 1
		else:
			continue

		if prioridad > mejor_prioridad:
			mejor_prioridad = prioridad
			mejor_tipo = str(
				relacion.get("tipo_relacion", "")
			).strip_edges().to_lower()

	return mejor_tipo



func _al_recibir_relaciones_ecologicas(
	relaciones: Array
) -> void:
	# El emisor conserva la propiedad de la instantánea y la reemplaza al cambiarla.
	relaciones_ecologicas = relaciones
	_reconstruir_indice_relaciones_ecologicas()


func _buscar_nodo_jugador(nodo: Node) -> Node:
	if nodo.name == "Player":
		return nodo

	for child in nodo.get_children():
		var encontrado := _buscar_nodo_jugador(child)

		if encontrado != null:
			return encontrado

	return null


# ============================================================
# CONFIGURACIÓN CANÓNICA
# ============================================================

func _refrescar_configuracion() -> void:
	_ids_alimento_cache_valido = false
	if criatura == null:
		configuracion_ia = {}
		perfil = Perfil.GENERICO
		return

	configuracion_ia = criatura.obtener_config_ia()

	if not configuracion_ia.is_empty():
		var perfil_texto := str(
			configuracion_ia.get("perfil", "")
		).strip_edges().to_lower()

		perfil = _perfil_desde_texto(perfil_texto)

		if perfil != Perfil.GENERICO:
			return

	var comportamiento := criatura.comportamiento.strip_edges().to_lower()

	if comportamiento.is_empty():
		# En snapshots donde ia_config y comportamiento vienen vacíos, el
		# nombre de especie sigue siendo una señal de identidad disponible.
		# Evita que Lignianos caiga al perfil genérico y herede movimiento.
		var nombre_criatura := criatura.get_nombre().strip_edges().to_lower()
		perfil = _perfil_desde_texto(nombre_criatura)
		if perfil != Perfil.GENERICO:
			return
		perfil = Perfil.GENERICO
		return

	perfil = _perfil_desde_texto(comportamiento)


func _perfil_desde_texto(texto: String) -> Perfil:
	match texto:
		"dramarias":
			return Perfil.DRAMARIAS
		"flaxis":
			return Perfil.FLAXIS
		"zlish":
			return Perfil.ZLISH
		"lignianos":
			return Perfil.LIGNIANOS
		"cambiaformas":
			return Perfil.CAMBIAFORMAS
		"espiritu_estelar", "espiritu estelar":
			return Perfil.ESPIRITU_ESTELAR
		"rancrodeen":
			return Perfil.RANCRODEEN
		"guardian":
			return Perfil.GUARDIAN
		"cazador":
			return Perfil.CAZADOR

	return Perfil.GENERICO


func _obtener_respuesta_a_objetivo() -> String:
	return _obtener_respuesta_para_objetivo(objetivo)


func _obtener_config_memoria_interaccion() -> Dictionary:
	var valor: Variant = configuracion_ia.get("memoria_interaccion", {})
	if valor is Dictionary:
		return valor as Dictionary
	return {}


func _registrar_agresion_interaccion(atacante: Node) -> void:
	if atacante == null or not is_instance_valid(atacante):
		return
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)):
		return
	_memoria_interaccion.registrar_agresion(
		atacante,
		CreatureUtilityAIScript.leer_numero(memoria, "intensidad_agresion", 1.0),
		CreatureUtilityAIScript.leer_numero(memoria, "duracion_segundos", 45.0)
	)

func registrar_interaccion_positiva(actor: Node, intensidad: float = 0.5, duracion: float = 180.0) -> void:
	## Punto de entrada para eventos de juego confirmados (ayuda/intercambio).
	if actor == null or not is_instance_valid(actor) or actor.is_in_group("garumis"):
		return
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)) or not bool(memoria.get("aceptar_interacciones_positivas", false)):
		return
	_memoria_interaccion.registrar_interaccion_positiva(actor, intensidad, duracion)


func _actualizar_memoria_interaccion(delta: float) -> void:
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)):
		if _memoria_interaccion.cantidad_recuerdos() > 0:
			_memoria_interaccion.limpiar()
		return
	# La mayoría de las criaturas no mantiene recuerdos de actores entre ticks.
	# Evitar keys()/recorrido cuando el registro está vacío ahorra trabajo por
	# criatura sin cambiar decaimiento ni expiración de recuerdos existentes.
	if _memoria_interaccion.cantidad_recuerdos() == 0:
		return
	_memoria_interaccion.actualizar(
		delta,
		CreatureUtilityAIScript.leer_numero(memoria, "decaimiento_por_segundo", 0.2)
	)


func _obtener_respuesta_memoria(candidato: Node2D) -> String:
	if candidato == null or not is_instance_valid(candidato) or candidato.is_in_group("garumis"):
		return ""
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)):
		return ""
	var umbral := maxf(CreatureUtilityAIScript.leer_numero(memoria, "umbral_agresion", 1.0), 0.0)
	var agresion := _memoria_interaccion.obtener_agresion(candidato)
	if agresion >= umbral:
		var umbral_repetido := maxf(
			CreatureUtilityAIScript.leer_numero(memoria, "umbral_agresion_repetida", INF),
			umbral
		)
		if agresion >= umbral_repetido:
			var respuesta_repetida := str(memoria.get("respuesta_agresion_repetida", "")).strip_edges().to_lower()
			if respuesta_repetida in ["atacar", "huir", "perseguir", "investigar"]:
				return respuesta_repetida
		var respuesta_agresion := str(memoria.get("respuesta_agresion", "huir")).strip_edges().to_lower()
		if respuesta_agresion in ["atacar", "huir", "perseguir", "investigar"]:
			return respuesta_agresion
	var personalidad := _obtener_personalidad_individual()
	var curiosidad := clampf(CreatureUtilityAIScript.leer_numero(personalidad, "curiosidad", 0.0), -0.5, 0.5)
	var umbral_confianza := maxf(CreatureUtilityAIScript.leer_numero(memoria, "umbral_confianza", 1.0), 0.0)
	umbral_confianza *= 1.0 - curiosidad * 0.5
	var peso_confianza := maxf(CreatureUtilityAIScript.leer_numero(memoria, "peso_respuesta_confianza", 0.5), 0.0)
	var puntuacion_confianza := CreatureUtilityAIScript.puntuar_urgencia(
		_memoria_interaccion.obtener_confianza(candidato),
		umbral_confianza,
		peso_confianza
	)
	puntuacion_confianza = CreatureUtilityAIScript.aplicar_preferencia(
		puntuacion_confianza,
		CreatureUtilityAIScript.leer_numero(personalidad, "curiosidad", 0.0)
	)
	if puntuacion_confianza > 0.0 and bool(memoria.get("aceptar_interacciones_positivas", false)):
		var respuesta_confianza := str(memoria.get("respuesta_confianza", "investigar")).strip_edges().to_lower()
		# La confianza sólo puede habilitar aproximación/investigación, nunca agresión.
		if respuesta_confianza == "investigar":
			return respuesta_confianza
	return ""


func _obtener_respuesta_familiaridad(candidato: Node2D) -> String:
	if candidato == null or not is_instance_valid(candidato) or candidato.is_in_group("garumis"):
		return ""
	var memoria := _obtener_config_memoria_interaccion()
	if not bool(memoria.get("activo", false)):
		return ""
	var respuesta := str(memoria.get("respuesta_familiaridad", "")).strip_edges().to_lower()
	# La familiaridad sólo puede provocar curiosidad/investigación; nunca combate.
	if respuesta != "investigar":
		return ""
	var personalidad := _obtener_personalidad_individual()
	var curiosidad := CreatureUtilityAIScript.leer_numero(personalidad, "curiosidad", 0.0)
	var umbral := maxf(CreatureUtilityAIScript.leer_numero(memoria, "umbral_familiaridad", 1.0), 0.0)
	umbral *= 1.0 - clampf(curiosidad, -0.5, 0.5) * 0.5
	var peso := maxf(CreatureUtilityAIScript.leer_numero(memoria, "peso_respuesta_familiaridad", 0.5), 0.0)
	var puntuacion := CreatureUtilityAIScript.puntuar_urgencia(
		_memoria_interaccion.obtener_familiaridad(candidato),
		umbral,
		peso
	)
	puntuacion = CreatureUtilityAIScript.aplicar_preferencia(puntuacion, curiosidad)
	return "investigar" if puntuacion > 0.0 else ""


func _obtener_respuesta_para_objetivo(candidato: Node2D) -> String:
	if candidato == null or not is_instance_valid(candidato):
		return ""

	if criatura != null and criatura.has_meta("garlia_objetivo_liberacion"):
		if criatura.get_meta("garlia_objetivo_liberacion") == candidato:
			return "atacar"

	if _es_reactivo_bosque() and (candidato.is_in_group("player") or candidato == jugador):
		# La conducta se evalúa sobre el jugador concreto detectado por la IA.
		if _es_seiloris():
			return "huir" if _jugador_es_agresor_bosque(candidato) else ""
		return "atacar" if _jugador_es_asesino_bosque(candidato) else ""

	var respuesta_memoria := _obtener_respuesta_memoria(candidato)
	if not respuesta_memoria.is_empty():
		return respuesta_memoria

	if candidato is Creature and bool((candidato as Creature).get_meta("atractor_refugio", false)):
		return "perseguir"

	if candidato is Creature:
		var relacion := _obtener_relacion_ecologica(
			candidato as Creature
		)
		var respuesta_ecologica := _obtener_respuesta_ecologica(relacion)
		if not respuesta_ecologica.is_empty():
			return respuesta_ecologica

	var respuesta_familiaridad := _obtener_respuesta_familiaridad(candidato)
	if not respuesta_familiaridad.is_empty():
		return respuesta_familiaridad

	match perfil:
		Perfil.DRAMARIAS:
			return "atacar"

		Perfil.ZLISH:
			return "perseguir" if criatura != null and bool(criatura.get_meta("invasion_evento_activo", false)) else "huir"

		Perfil.FLAXIS:
			return "atacar"

		Perfil.LIGNIANOS:
			return "atacar"

		Perfil.CAMBIAFORMAS:
			return "perseguir"

		Perfil.ESPIRITU_ESTELAR:
			return "perseguir"

		Perfil.RANCRODEEN:
			return "perseguir"

	var comportamiento := ""
	if criatura != null:
		comportamiento = criatura.comportamiento.strip_edges().to_lower()

	if comportamiento.is_empty():
		return ""

	if (
		"huir" in comportamiento
		or "huid" in comportamiento
		or "evita" in comportamiento
	):
		return "huir"

	if (
		"agres" in comportamiento
		or "atac" in comportamiento
		or "caz" in comportamiento
	):
		return "perseguir"

	return ""



# ============================================================
# RUTINAS Y RELOJ BIOLÓGICO
# ============================================================

func _actualizar_rutina() -> void:
	# La rutina representa el ciclo propio de la criatura; los estímulos de IA
	# pueden interrumpir su acción actual, pero no deben reescribir este horario.
	var horario_variant: Variant = configuracion_ia.get("horario", {})
	var horario: Dictionary = horario_variant if horario_variant is Dictionary else {}
	var actividad_por_defecto := str(horario.get("actividad_por_defecto", "explorar")).strip_edges().to_lower()
	actividad_horaria = actividad_por_defecto if not actividad_por_defecto.is_empty() else "explorar"

	if not horario.is_empty() and world_atmosphere != null and is_instance_valid(world_atmosphere):
		# La rutina sólo necesita la hora. obtener_tiempo() construye un
		# Dictionary completo (incluida una copia de estación) por criatura.
		# Leer la propiedad evita esa asignación en cada physics tick.
		var hora := fposmod(world_atmosphere.hora_del_dia, 24.0)
		var bloques_variant: Variant = horario.get("bloques", [])
		if bloques_variant is Array:
			for bloque_variant in bloques_variant as Array:
				if not bloque_variant is Dictionary:
					continue
				var bloque := bloque_variant as Dictionary
				if not bloque.has("actividad"):
					continue
				var inicio := fposmod(float(bloque.get("inicio", 0.0)), 24.0)
				var fin_bruto := float(bloque.get("fin", 24.0))
				var fin := fposmod(fin_bruto, 24.0)
				# 24:00 es el límite del día, no 00:00 si el bloque comienza antes.
				if is_equal_approx(fin_bruto, 24.0):
					fin = 24.0
				if _hora_en_bloque(hora, inicio, fin):
					var actividad_bloque := str(bloque.get("actividad", "")).strip_edges().to_lower()
					if not actividad_bloque.is_empty():
						actividad_horaria = actividad_bloque
					break

	_aplicar_respuesta_ambiental_rutina()

	# La alimentación programada queda limitada a una unidad por bloque.
	# Las necesidades fisiológicas son opcionales y sólo operan si la especie las declara.
	if actividad_horaria != "alimentarse":
		_alimentacion_realizada = false
		_objetivo_alimento = null



func _publicar_actividad_rutina() -> void:
	if criatura == null or not is_instance_valid(criatura):
		return
	# Publicar siempre el estado horario, incluso si falta o está mal formada
	# la configuración; así no quedan metadatos de una rutina anterior.
	criatura.set_meta("actividad_horaria", actividad_horaria)
	_actualizar_atraccion_refugio(actividad_horaria in ["proteger", "atraer"])


func _obtener_personalidad_individual() -> Dictionary:
	if criatura == null or not is_instance_valid(criatura):
		return {}
	var personalidad: Variant = criatura.datos.get("personalidad", {})
	return personalidad if personalidad is Dictionary else {}

func _obtener_config_necesidades() -> Dictionary:
	var valor: Variant = configuracion_ia.get("necesidades", {})
	# Los consumidores de necesidades sólo leen este bloque; devolver la
	# referencia evita copias profundas repetidas en el ciclo físico.
	return valor as Dictionary if valor is Dictionary else {}


func _actualizar_necesidades(delta: float) -> void:
	var necesidades := _obtener_config_necesidades()
	if necesidades.is_empty():
		return
	var hambre_rate: Variant = necesidades.get("hambre_por_segundo", null)
	if hambre_rate is int or hambre_rate is float:
		_hambre_actual = clampf(_hambre_actual + maxf(float(hambre_rate), 0.0) * delta, 0.0, 100.0)
	var fatiga_rate: Variant = necesidades.get("fatiga_por_segundo", null)
	if actividad_horaria not in ["dormir", "reposar"] and (fatiga_rate is int or fatiga_rate is float):
		_fatiga_actual = clampf(_fatiga_actual + maxf(float(fatiga_rate), 0.0) * delta, 0.0, 100.0)
	if actividad_horaria in ["dormir", "reposar"] and criatura != null and is_instance_valid(criatura):
		# Caminar hasta un refugio no cuenta como descanso; la recuperación
		# comienza al detenerse y puede mejorar si el refugio ofrece cobertura.
		if criatura.velocity.length_squared() <= 1.0:
			var recuperacion: Variant = necesidades.get("recuperacion_fatiga_por_segundo", null)
			if recuperacion is int or recuperacion is float:
				var multiplicador := 1.0
				if _es_objetivo_refugio() and criatura.global_position.distance_to(objetivo.global_position) <= 28.0:
					multiplicador = maxf(float(necesidades.get("multiplicador_recuperacion_en_refugio", 1.0)), 0.0)
				_fatiga_actual = clampf(_fatiga_actual - maxf(float(recuperacion), 0.0) * multiplicador * delta, 0.0, 100.0)


func _aplicar_prioridad_necesidades() -> void:
	var necesidades := _obtener_config_necesidades()
	if necesidades.is_empty():
		return
	var umbral_fatiga := clampf(CreatureUtilityAIScript.leer_numero(necesidades, "umbral_fatiga", 75.0), 0.0, 100.0)
	var umbral_hambre := clampf(CreatureUtilityAIScript.leer_numero(necesidades, "umbral_hambre", 70.0), 0.0, 100.0)
	var actividad_descanso := str(necesidades.get("actividad_descanso", "reposar")).strip_edges().to_lower()
	var actividad_comida := str(necesidades.get("actividad_alimentacion", "alimentarse")).strip_edges().to_lower()
	var recuperacion: Variant = necesidades.get("recuperacion_fatiga_por_segundo", null)
	var puede_recuperar := (recuperacion is int or recuperacion is float) and float(recuperacion) > 0.0
	if _descanso_por_fatiga:
		var umbral_salida := clampf(CreatureUtilityAIScript.leer_numero(necesidades, "umbral_fatiga_salida", umbral_fatiga * 0.5), 0.0, umbral_fatiga)
		if _fatiga_actual <= umbral_salida:
			_descanso_por_fatiga = false
		else:
			actividad_horaria = actividad_descanso
			return

	# Sólo se ofrecen acciones que la especie puede ejecutar realmente.
	# Los pesos permiten modular urgencias sin cambiar sus umbrales fisiológicos.
	var puntuaciones: Dictionary = {}
	var personalidad := _obtener_personalidad_individual()
	if puede_recuperar and actividad_descanso in ["reposar", "dormir"] and _fatiga_actual >= umbral_fatiga:
		var puntuacion_descanso := CreatureUtilityAIScript.puntuar_urgencia(
			_fatiga_actual,
			umbral_fatiga,
			CreatureUtilityAIScript.leer_numero(necesidades, "peso_prioridad_fatiga", 1.0)
		)
		puntuaciones["descansar"] = CreatureUtilityAIScript.aplicar_preferencia(
			puntuacion_descanso,
			CreatureUtilityAIScript.leer_numero(personalidad, "preferencia_descanso", 0.0)
		)
	if actividad_comida == "alimentarse" and not _obtener_ids_alimento().is_empty() and _hambre_actual >= umbral_hambre:
		var puntuacion_comida := CreatureUtilityAIScript.puntuar_urgencia(
			_hambre_actual,
			umbral_hambre,
			CreatureUtilityAIScript.leer_numero(necesidades, "peso_prioridad_hambre", 1.0)
		)
		puntuaciones["alimentarse"] = CreatureUtilityAIScript.aplicar_preferencia(
			puntuacion_comida,
			CreatureUtilityAIScript.leer_numero(personalidad, "preferencia_alimentacion", 0.0)
		)

	match CreatureUtilityAIScript.seleccionar_accion(puntuaciones):
		"descansar":
			_descanso_por_fatiga = true
			actividad_horaria = actividad_descanso
		"alimentarse":
			actividad_horaria = actividad_comida

func _obtener_estado_necesidades() -> Dictionary:
	if _obtener_config_necesidades().is_empty():
		return {}
	return {"hambre": _hambre_actual, "fatiga": _fatiga_actual}


func _restaurar_necesidades_runtime() -> void:
	if criatura == null or not is_instance_valid(criatura):
		return
	if _obtener_config_necesidades().is_empty():
		return
	var estado_variant: Variant = criatura.datos.get("necesidades_runtime", {})
	if not estado_variant is Dictionary:
		return
	var estado_guardado := estado_variant as Dictionary
	_hambre_actual = clampf(float(estado_guardado.get("hambre", 0.0)), 0.0, 100.0)
	_fatiga_actual = clampf(float(estado_guardado.get("fatiga", 0.0)), 0.0, 100.0)



func _obtener_ids_alimento() -> Array[String]:
	if _ids_alimento_cache_valido:
		return _ids_alimento_cache

	var resultado: Array[String] = []
	var alimentacion_variant: Variant = configuracion_ia.get("alimentacion", {})
	if alimentacion_variant is Dictionary:
		var ids_variant: Variant = (alimentacion_variant as Dictionary).get("item_ids", [])
		if ids_variant is String:
			var id_unico := (ids_variant as String).strip_edges()
			if not id_unico.is_empty():
				resultado.append(id_unico)
		elif ids_variant is Array:
			for id_variant in ids_variant as Array:
				var item_id := str(id_variant).strip_edges()
				if not item_id.is_empty() and item_id not in resultado:
					resultado.append(item_id)

	_ids_alimento_cache = resultado
	_ids_alimento_cache_valido = true
	return _ids_alimento_cache


func _es_alimento_configurado(item: WorldItem) -> bool:
	if item == null or not is_instance_valid(item) or item.is_queued_for_deletion():
		return false
	var ids := _obtener_ids_alimento()
	if ids.is_empty():
		return false
	# obtener_datos() crea una copia profunda para proteger a consumidores
	# externos. La IA sólo consulta y WorldItem expone su Dictionary de estado;
	# leerlo directamente evita una asignación por candidato inspeccionado.
	var datos_item: Dictionary = item.datos_objeto
	var item_id := str(datos_item.get("item_id", datos_item.get("id", ""))).strip_edges()
	return not item_id.is_empty() and item_id in ids and int(datos_item.get("cantidad", 1)) > 0


func _buscar_alimento() -> WorldItem:
	if entity_manager == null or not is_instance_valid(entity_manager):
		return null
	var radio := 180.0
	var alimentacion_variant: Variant = configuracion_ia.get("alimentacion", {})
	if alimentacion_variant is Dictionary:
		radio = maxf(float((alimentacion_variant as Dictionary).get("radio_busqueda", radio)), 1.0)
	var mejor: WorldItem = null
	var radio_cuadrado := radio * radio
	var mejor_distancia_cuadrada := INF
	for entidad_variant in entity_manager.obtener_entidades_activas():
		if not entidad_variant is WorldItem:
			continue
		var candidata := entidad_variant as WorldItem
		if not _es_alimento_configurado(candidata):
			continue
		var distancia_cuadrada := criatura.global_position.distance_squared_to(candidata.global_position)
		if distancia_cuadrada <= radio_cuadrado and distancia_cuadrada < mejor_distancia_cuadrada:
			mejor = candidata
			mejor_distancia_cuadrada = distancia_cuadrada
	return mejor


func _debe_buscar_alimento(delta: float) -> bool:
	_tiempo_busqueda_alimento = maxf(
		_tiempo_busqueda_alimento - maxf(delta, 0.0),
		0.0
	)
	if _tiempo_busqueda_alimento > 0.0:
		return false
	# Sin alimento disponible, espaciar el barrido de entidades a 4 Hz.
	# Al iniciar la rutina o invalidarse el objetivo, la búsqueda sigue siendo inmediata.
	_tiempo_busqueda_alimento = 0.25
	return true


func _procesar_alimentacion(delta: float) -> void:
	if _alimentacion_realizada:
		criatura.detener_movimiento()
		criatura.tomar_control_movimiento()
		return
	if _objetivo_alimento != null and not _es_alimento_configurado(_objetivo_alimento):
		_objetivo_alimento = null
		_tiempo_busqueda_alimento = 0.0
	if _objetivo_alimento == null and _debe_buscar_alimento(delta):
		_objetivo_alimento = _buscar_alimento()
	if _objetivo_alimento == null:
		# Sin alimento a la vista, la criatura sigue recorriendo su entorno
		# en vez de quedarse inmóvil durante todo el bloque de alimentación.
		_establecer_velocidad(_velocidad_normal)
		criatura.liberar_control_movimiento()
		return
	var alimentacion_variant: Variant = configuracion_ia.get("alimentacion", {})
	var config: Dictionary = alimentacion_variant if alimentacion_variant is Dictionary else {}
	var distancia_consumo := maxf(float(config.get("distancia_consumo", 20.0)), 1.0)
	var distancia := criatura.global_position.distance_to(_objetivo_alimento.global_position)
	criatura.tomar_control_movimiento()
	if distancia > distancia_consumo:
		_establecer_velocidad(_obtener_velocidad_persecucion())
		criatura.establecer_direccion_movimiento(
			criatura.global_position.direction_to(_objetivo_alimento.global_position)
		)
		return
	criatura.detener_movimiento()
	if _objetivo_alimento.consumir_por_criatura(_obtener_ids_alimento()):
		_alimentacion_realizada = true
		var necesidades := _obtener_config_necesidades()
		if not necesidades.is_empty():
			var reduccion := maxf(float(necesidades.get("hambre_reducida_por_comida", 35.0)), 0.0)
			_hambre_actual = clampf(_hambre_actual - reduccion, 0.0, 100.0)
		_objetivo_alimento = null
		_establecer_velocidad(_velocidad_normal)
	else:
		_objetivo_alimento = null


func _hora_en_bloque(hora: float, inicio: float, fin: float) -> bool:
	if is_equal_approx(inicio, fin):
		return true
	if inicio < fin:
		return hora >= inicio and hora < fin
	return hora >= inicio or hora < fin

func _debe_buscar_refugio() -> bool:
	var horario_variant: Variant = configuracion_ia.get("horario", {})
	if not horario_variant is Dictionary:
		return false
	var horario := horario_variant as Dictionary
	return bool(horario.get("buscar_refugio", false)) and actividad_horaria != "cazar"


func _es_objetivo_refugio() -> bool:
	return (
		objetivo is Node2D
		and is_instance_valid(objetivo)
		and bool(objetivo.get_meta("atractor_refugio", false))
	)


func _buscar_refugio() -> Node2D:
	if entity_manager == null or not is_instance_valid(entity_manager):
		return null

	var horario_variant: Variant = configuracion_ia.get("horario", {})
	if not horario_variant is Dictionary:
		return null
	var horario := horario_variant as Dictionary
	var nombres_refugio: Array[String] = []
	var nombre_unico := str(horario.get("refugio_objetivo", "")).strip_edges().to_lower()
	if not nombre_unico.is_empty():
		nombres_refugio.append(nombre_unico)
	var nombres_variant: Variant = horario.get("refugio_objetivos", [])
	if nombres_variant is Array:
		for nombre_variant in nombres_variant as Array:
			var nombre := str(nombre_variant).strip_edges().to_lower()
			if not nombre.is_empty() and nombre not in nombres_refugio:
				nombres_refugio.append(nombre)
	if nombres_refugio.is_empty():
		return null

	var radio := maxf(float(horario.get("radio_refugio", 180.0)), 1.0)
	var radio_cuadrado := radio * radio
	var mejor: Node2D = null
	var mejor_distancia_cuadrada := INF
	for entidad_variant in entity_manager.obtener_entidades_activas():
		if not entidad_variant is Node2D:
			continue
		var candidata := entidad_variant as Node2D
		if candidata == criatura or not is_instance_valid(candidata):
			continue
		if not bool(candidata.get_meta("atractor_refugio", false)):
			continue
		if "is_alive" in candidata and not bool(candidata.get("is_alive")):
			continue
		var datos_candidata: Dictionary = {}
		if candidata is Creature:
			datos_candidata = (candidata as Creature).datos
		elif candidata is WorldProp:
			datos_candidata = (candidata as WorldProp).datos
		else:
			continue
		var claves_refugio := [
			str(datos_candidata.get("nombre", "")).strip_edges().to_lower(),
			str(datos_candidata.get("refugio_clave", "")).strip_edges().to_lower(),
			str(candidata.get_meta("refugio_clave", "")).strip_edges().to_lower(),
			str(candidata.name).strip_edges().to_lower()
		]
		if candidata is WorldProp:
			claves_refugio.append(str((candidata as WorldProp).tipo).strip_edges().to_lower())
		var coincide := false
		for clave in claves_refugio:
			if not clave.is_empty() and clave in nombres_refugio:
				coincide = true
				break
		if not coincide:
			continue
		var distancia_cuadrada := criatura.global_position.distance_squared_to(candidata.global_position)
		if distancia_cuadrada <= radio_cuadrado and distancia_cuadrada < mejor_distancia_cuadrada:
			mejor = candidata
			mejor_distancia_cuadrada = distancia_cuadrada
	return mejor

func _obtener_distancia_deteccion() -> float:
	var valor: Variant = configuracion_ia.get("deteccion", distancia_deteccion)
	var distancia_base := maxf(float(valor), 0.0) if valor is int or valor is float else distancia_deteccion
	var estado_ambiental := _obtener_estado_ambiental()
	var clima_variant: Variant = estado_ambiental.get("clima", {})
	if clima_variant is Dictionary:
		var visibilidad := clampf(float((clima_variant as Dictionary).get("visibilidad", 1.0)), 0.15, 1.0)
		return distancia_base * visibilidad
	return distancia_base


func _obtener_estado_ambiental() -> Dictionary:
	if not _estado_ambiental_cache_valido:
		return _refrescar_estado_ambiental_cache()
	return _estado_ambiental_cache


func _refrescar_estado_ambiental_cache() -> Dictionary:
	_estado_ambiental_cache = _consultar_estado_ambiental()
	_estado_ambiental_cache_valido = true
	return _estado_ambiental_cache


func _consultar_estado_ambiental() -> Dictionary:
	if criatura == null or world_atmosphere == null or not is_instance_valid(world_atmosphere):
		return {}
	var sistema := _climate_system_node
	if not is_instance_valid(sistema):
		sistema = world_atmosphere.get_node_or_null("ClimateSystem")
		_climate_system_node = sistema
	if not is_instance_valid(sistema) or not sistema.has_method("obtener_estado_para_contexto"):
		return {}
	var contexto: Dictionary = {}
	for clave in CLAVES_CONTEXTO_AMBIENTAL:
		var valor := str(criatura.datos.get(clave, "")).strip_edges()
		if not valor.is_empty():
			contexto[clave] = valor
	if not contexto.is_empty():
		return sistema.call("obtener_estado_para_contexto", contexto)
	if sistema.has_method("obtener_estado_para_posicion"):
		return sistema.call("obtener_estado_para_posicion", criatura.global_position, criatura.entorno)
	return sistema.call("obtener_estado_para_contexto", {})


func _obtener_respuesta_ambiental() -> Dictionary:
	var valor: Variant = configuracion_ia.get("respuesta_ambiental", {})
	# Los consumidores leen el bloque y ya aplican sus valores por defecto
	# mediante Dictionary.get(); no hace falta duplicarlo ni completarlo.
	if valor is Dictionary:
		return valor as Dictionary
	return {}


func _obtener_modificador_velocidad_ambiental() -> float:
	var estado := _obtener_estado_ambiental()
	var ambiente_variant: Variant = estado.get("ambiente", {})
	var modificador := 1.0
	if ambiente_variant is Dictionary:
		var temperatura: Variant = (ambiente_variant as Dictionary).get("temperatura_c", null)
		if temperatura is int or temperatura is float:
			var respuesta := _obtener_respuesta_ambiental()
			if float(temperatura) < float(respuesta.get("temperatura_minima_c", 0.0)):
				modificador *= clampf(float(respuesta.get("velocidad_bajo_minimo", 0.78)), 0.1, 1.0)
			elif float(temperatura) > float(respuesta.get("temperatura_maxima_c", 28.0)):
				modificador *= clampf(float(respuesta.get("velocidad_sobre_maximo", 0.82)), 0.1, 1.0)
	for evento_variant in estado.get("eventos", []):
		if not evento_variant is Dictionary:
			continue
		var efectos_variant: Variant = (evento_variant as Dictionary).get("efectos", {})
		if efectos_variant is Dictionary:
			modificador *= clampf(float((efectos_variant as Dictionary).get("modificador_velocidad_criaturas", 1.0)), 0.1, 2.0)
	return clampf(modificador, 0.1, 2.0)


func _aplicar_respuesta_ambiental_rutina() -> void:
	var estado := _obtener_estado_ambiental()
	var ambiente_variant: Variant = estado.get("ambiente", {})
	if ambiente_variant is Dictionary:
		var respuesta := _obtener_respuesta_ambiental()
		var temperatura: Variant = (ambiente_variant as Dictionary).get("temperatura_c", null)
		if temperatura is int or temperatura is float:
			if float(temperatura) < float(respuesta.get("temperatura_minima_c", 0.0)):
				var actividad_frio := str(respuesta.get("actividad_con_frio", "reposar")).strip_edges().to_lower()
				if not actividad_frio.is_empty():
					actividad_horaria = actividad_frio
			elif float(temperatura) > float(respuesta.get("temperatura_maxima_c", 28.0)):
				var actividad_calor := str(respuesta.get("actividad_con_calor", "reposar")).strip_edges().to_lower()
				if not actividad_calor.is_empty():
					actividad_horaria = actividad_calor
		var clima_variant: Variant = estado.get("clima", {})
		if clima_variant is Dictionary:
			var clima := clima_variant as Dictionary
			var precipitacion := float(clima.get("precipitacion", 0.0))
			var viento := float(clima.get("viento", 0.0))
			var visibilidad := float(clima.get("visibilidad", 1.0))
			var actividad_clima := ""
			if precipitacion >= float(respuesta.get("umbral_lluvia", 0.65)):
				actividad_clima = str(respuesta.get("actividad_con_lluvia", ""))
			elif viento >= float(respuesta.get("umbral_viento", 0.75)):
				actividad_clima = str(respuesta.get("actividad_con_viento", ""))
			elif visibilidad <= float(respuesta.get("umbral_visibilidad_baja", 0.35)):
				actividad_clima = str(respuesta.get("actividad_con_baja_visibilidad", ""))
			if not actividad_clima.strip_edges().is_empty():
				actividad_horaria = actividad_clima.strip_edges().to_lower()
	for evento_variant in estado.get("eventos", []):
		if not evento_variant is Dictionary:
			continue
		var efectos_variant: Variant = (evento_variant as Dictionary).get("efectos", {})
		if efectos_variant is Dictionary:
			var actividad_evento := str((efectos_variant as Dictionary).get("actividad_criaturas", "")).strip_edges().to_lower()
			if not actividad_evento.is_empty():
				actividad_horaria = actividad_evento


func _movimiento_permitido() -> bool:
	# La configuración canónica puede habilitar o deshabilitar explícitamente
	# el movimiento. Si falta, Lignianos se mantiene inmóvil por seguridad:
	# no debe inferirse permiso de movimiento por ausencia de datos.
	var valor: Variant = configuracion_ia.get(
		"movimiento_permitido",
		perfil != Perfil.LIGNIANOS
	)

	if valor is bool:
		return bool(valor)

	# Una configuración mal formada tampoco debe habilitar movimiento
	# accidentalmente para Lignianos.
	return perfil != Perfil.LIGNIANOS


func _obtener_distancia_maxima_persecucion() -> float:
	if perfil == Perfil.LIGNIANOS:
		var distancia_lignianos: Variant = _obtener_config_ataque().get("distancia_maxima_persecucion", null)
		if distancia_lignianos is int or distancia_lignianos is float:
			return maxf(float(distancia_lignianos), 0.0)
		return _obtener_distancia_deteccion() * 1.3

	var ataque := _obtener_config_ataque()

	if ataque.has("distancia_maxima_persecucion"):
		var valor: Variant = ataque.get(
			"distancia_maxima_persecucion"
		)

		if valor is int or valor is float:
			return maxf(float(valor), 0.0)

	return _obtener_distancia_deteccion()


# ============================================================
# ATAQUES BASE
# ============================================================

func _iniciar_ataque() -> void:
	_ataque_resuelto = false

	# Flaxis usa su animación de caminar también durante persecución y ataque.
	# Las demás criaturas mantienen la animación específica <nombre>_ataque.png.
	if perfil == Perfil.FLAXIS:
		criatura.iniciar_animacion_caminando()
	else:
		criatura.iniciar_animacion_ataque()

	match perfil:
		Perfil.FLAXIS:
			_iniciar_ataque_flaxis()

		Perfil.LIGNIANOS:
			_tiempo_preparacion_ligniano = _obtener_float_ataque("anticipacion", 0.62)
			criatura.detener_movimiento()
			criatura.tomar_control_movimiento()
			criatura.modulate = Color("#A9B77A")

		Perfil.CAMBIAFORMAS:
			criatura.tomar_control_movimiento()
			_establecer_velocidad(
				_obtener_velocidad_ataque()
			)

		Perfil.ESPIRITU_ESTELAR:
			criatura.tomar_control_movimiento()
			_establecer_velocidad(
				_obtener_velocidad_ataque()
			)

		Perfil.RANCRODEEN:
			criatura.tomar_control_movimiento()
			_establecer_velocidad(
				_obtener_velocidad_ataque()
			)
			_tiempo_preparacion_rancrodeen = 0.0
			_rancrodeen_preparacion_completada = false

		Perfil.DRAMARIAS:
			# Dramarias resuelve el ataque en _procesar_atacando().
			# No debe pasar inmediatamente a RECUPERANDO.
			criatura.tomar_control_movimiento()
			_establecer_velocidad(
				_obtener_velocidad_persecucion()
			)

		Perfil.GENERICO, Perfil.GUARDIAN, Perfil.CAZADOR:
			# Estos perfiles usan ataque de contacto; el selector se asegura
			# de acercarlos antes de entrar en este estado.
			criatura.tomar_control_movimiento()
			_establecer_velocidad(_obtener_velocidad_ataque())

		_:
			_cambiar_estado(Estado.RECUPERANDO)


func _procesar_ataque_contacto(
	_delta: float,
	danio: int,
	enfriamiento: float,
	copiar_skin: bool
) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)

	if distancia > _obtener_distancia_contacto():
		_establecer_velocidad(
			_obtener_velocidad_ataque()
		)
		criatura.tomar_control_movimiento()

		var direccion := criatura.global_position.direction_to(
			objetivo.global_position
		)

		criatura.establecer_direccion_movimiento(direccion)
		return

	if _ataque_resuelto:
		return

	_ataque_resuelto = true
	criatura.detener_movimiento()

	_aplicar_danio_objetivo(objetivo, danio, "CreatureAI/Contacto")

	if copiar_skin:
		criatura.copiar_skin_de(objetivo)

	_iniciar_recuperacion(enfriamiento)


func _obtener_velocidad_ataque() -> float:
	return _obtener_velocidad_persecucion()


func _iniciar_ataque_generico_contacto() -> void:
	_cambiar_estado(Estado.ATACANDO)


func _obtener_distancia_ataque_dramarias() -> float:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"distancia_ataque",
		dramarias_distancia_ataque
	)

	if valor is int or valor is float:
		return maxf(float(valor), 1.0)

	return dramarias_distancia_ataque


func _obtener_danio_dramarias() -> int:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"danio",
		dramarias_dano_contacto
	)

	if valor is int or valor is float:
		return maxi(int(valor), 0)

	return dramarias_dano_contacto


func _obtener_distancia_contacto() -> float:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"distancia_contacto",
		distancia_contacto
	)

	if perfil == Perfil.DRAMARIAS:
		valor = ataque.get(
			"distancia_ataque",
			valor
		)

	if valor is int or valor is float:
		return maxf(float(valor), 1.0)

	return distancia_contacto


func _obtener_enfriamiento_fallido() -> float:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"enfriamiento_fallido",
		enfriamiento_fallido
	)

	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return enfriamiento_fallido


func _obtener_enfriamiento_dramarias() -> float:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"enfriamiento",
		dramarias_enfriamiento
	)

	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return dramarias_enfriamiento


# ============================================================
# DRAMARIAS
# ============================================================

func _procesar_ataque_dramarias() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)
	var alcance := _obtener_distancia_ataque_dramarias()

	if distancia > alcance:
		_establecer_velocidad(_obtener_velocidad_persecucion())
		criatura.tomar_control_movimiento()
		var direccion := criatura.global_position.direction_to(
			objetivo.global_position
		)
		criatura.establecer_direccion_movimiento(direccion)
		return

	if _ataque_resuelto:
		return

	_ataque_resuelto = true
	criatura.detener_movimiento()

	_aplicar_danio_objetivo(
		objetivo,
		_obtener_danio_dramarias(),
		"CreatureAI/Dramarias"
	)

	_iniciar_recuperacion(_obtener_enfriamiento_dramarias())


# ============================================================
# FLAXIS
# ============================================================

## La entrada de una invasión Flaxis aprovecha su salto de ataque como una
## acometida aérea rápida; después continúa con su IA nativa.
func iniciar_entrada_invasion_aerea(destino: Node2D) -> void:
	if perfil != Perfil.FLAXIS or not is_instance_valid(criatura) or not is_instance_valid(destino):
		return
	objetivo = destino
	objetivo_detectado = true
	ultima_posicion_objetivo = destino.global_position
	_ataque_resuelto = false
	_cambiar_estado(Estado.ATACANDO)
	_iniciar_ataque_flaxis()


func _iniciar_ataque_flaxis() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	# El Flaxis anuncia la embestida deteniéndose brevemente antes de lanzarse.
	# Durante esta ventana el jugador puede leer la intención y esquivar.
	_tiempo_preparacion_flaxis = _obtener_float_ataque("anticipacion", 0.24)
	_objetivo_ataque = objetivo.global_position
	ultima_posicion_objetivo = _objetivo_ataque
	_tiempo_accion = 0.0

	criatura.detener_movimiento()
	criatura.tomar_control_movimiento()
	_establecer_velocidad(_velocidad_normal)


func _ejecutar_lanzamiento_flaxis() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	_tiempo_accion = maxf(
		_obtener_float_movimiento("duracion_lanzamiento", duracion_lanzamiento),
		0.01
	)
	_objetivo_ataque = objetivo.global_position
	ultima_posicion_objetivo = _objetivo_ataque

	_establecer_velocidad(
		_obtener_float_movimiento("velocidad_lanzamiento", velocidad_lanzamiento)
	)
	var direccion := criatura.global_position.direction_to(_objetivo_ataque)
	criatura.establecer_direccion_movimiento(direccion)
	_animar_salto()


func _procesar_ataque_flaxis(delta: float) -> void:
	if _ataque_resuelto:
		return

	if _tiempo_preparacion_flaxis > 0.0:
		_tiempo_preparacion_flaxis = maxf(_tiempo_preparacion_flaxis - delta, 0.0)
		if _tiempo_preparacion_flaxis > 0.0:
			criatura.detener_movimiento()
			return
		_ejecutar_lanzamiento_flaxis()
		if estado != Estado.ATACANDO:
			return

	_tiempo_accion -= delta

	var distancia_punto := criatura.global_position.distance_to(
		_objetivo_ataque
	)

	if distancia_punto <= _obtener_distancia_contacto():
		_resolver_ataque_flaxis()
		return

	var direccion := criatura.global_position.direction_to(
		_objetivo_ataque
	)

	criatura.establecer_direccion_movimiento(direccion)

	if _tiempo_accion <= 0.0:
		_resolver_ataque_flaxis()


func _resolver_ataque_flaxis() -> void:
	if _ataque_resuelto:
		return

	_ataque_resuelto = true
	criatura.detener_movimiento()
	_establecer_velocidad(_velocidad_normal)

	if objetivo != null and is_instance_valid(objetivo):
		var distancia_impacto := criatura.global_position.distance_to(
			objetivo.global_position
		)

		if distancia_impacto <= _obtener_distancia_contacto():
			var resultado_golpe: CombatAttackResult = _aplicar_danio_objetivo(
				objetivo,
				_obtener_danio_ataque(),
				"CreatureAI/Flaxis"
			)
			if (
				bool(criatura.get_meta("invasion_evento_activo", false))
				and resultado_golpe.contacto_registrado
			):
				_robar_alimento_de_inventario(inventory)

			_iniciar_recuperacion(_obtener_enfriamiento_ataque())
			return

	_iniciar_recuperacion(_obtener_enfriamiento_fallido())


# ============================================================
# LIGNIANOS
# ============================================================

func _iniciar_ataque_ligniano() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return
	_tiempo_preparacion_ligniano = _obtener_float_ataque("anticipacion", 0.62)
	criatura.detener_movimiento()
	criatura.tomar_control_movimiento()
	criatura.modulate = Color("#A9B77A")


func _resolver_ataque_ligniano() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return
	var distancia: float = criatura.global_position.distance_to(objetivo.global_position)
	if distancia > _obtener_distancia_contacto():
		criatura.modulate = Color.WHITE
		_cambiar_estado(Estado.PERSIGUIENDO)
		return
	if _puede_recibir_danio(objetivo):
		var resultado: CombatAttackResult = _aplicar_danio_objetivo(
			objetivo,
			_obtener_danio_ataque(),
			"CreatureAI/Lignianos"
		)

		var jugador_objetivo := objetivo as Player
		if (
			jugador_objetivo != null
			and resultado.contacto_registrado
			and criatura.is_alive
			and jugador_objetivo.is_alive
		):
			jugador_objetivo.aplicar_efecto_slow(
				_obtener_float_ataque(
					"duracion_slow",
					ligniano_duracion_slow
				)
			)

	_iniciar_recuperacion(
		_obtener_float_ataque(
			"enfriamiento",
			ligniano_enfriamiento
		)
	)


func _procesar_ataque_lignianos(delta: float) -> void:
	if _ataque_resuelto:
		return
	_tiempo_preparacion_ligniano = maxf(0.0, _tiempo_preparacion_ligniano - delta)
	if _tiempo_preparacion_ligniano > 0.0:
		return
	criatura.modulate = Color.WHITE
	_ataque_resuelto = true
	_resolver_ataque_ligniano()
	if estado == Estado.ATACANDO:
		_cambiar_estado(Estado.RECUPERANDO)


# ============================================================
# CAMBIAFORMAS
# ============================================================

func _procesar_ataque_cambiaformas() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	if _ataque_resuelto:
		return

	var arma: Dictionary = _obtener_arma_cambiaformas()

	if arma.is_empty():
		_iniciar_recuperacion(_obtener_enfriamiento_ataque())
		return

	var alcance: float = _obtener_alcance_arma_combate(arma)
	var distancia: float = criatura.global_position.distance_to(
		objetivo.global_position
	)

	if distancia > alcance:
		criatura.tomar_control_movimiento()
		_establecer_velocidad(
			_obtener_velocidad_ataque()
		)

		var direccion: Vector2 = criatura.global_position.direction_to(
			objetivo.global_position
		)

		criatura.establecer_direccion_movimiento(direccion)
		return

	_ataque_resuelto = true
	criatura.detener_movimiento()

	var combate: CombatSystem = _obtener_combat_system()

	if combate == null:
		_iniciar_recuperacion(_obtener_enfriamiento_ataque())
		return

	var resultado: CombatAttackResult = combate.solicitar_ataque_con_arma(
		criatura,
		objetivo,
		arma
	)

	if resultado.solicitud_aceptada and _copiar_skin_configurado():
		criatura.copiar_skin_de(objetivo)
		criatura.ocultar_nombre_debug()

	_iniciar_recuperacion(_obtener_enfriamiento_ataque())


func _obtener_arma_cambiaformas() -> Dictionary:
	var ataque: Dictionary = _obtener_config_ataque()

	var tipo: String = str(
		ataque.get("tipo", "")	).strip_edges().to_lower()

	if tipo != "arma":
		return {}

	var item_id: String = str(
		ataque.get("item_id", "")
	).strip_edges()

	if item_id.is_empty():
		return {}

	if world_items != null and is_instance_valid(world_items):
		var item: Dictionary = world_items.buscar_item_por_id(item_id)

		if not item.is_empty():
			return item

	return {
		"item_id": item_id,
		"tipo": "arma"
	}


func _copiar_skin_configurado() -> bool:
	var reaccion_variant: Variant = configuracion_ia.get(
		"al_golpear",
		{}
	)

	if not reaccion_variant is Dictionary:
		return false

	var reaccion := reaccion_variant as Dictionary
	return bool(reaccion.get("copiar_skin", false))

func _buscar_amenaza_para_refugio() -> Creature:
	if entity_manager == null or not is_instance_valid(entity_manager):
		return null
	var horario_variant: Variant = configuracion_ia.get("horario", {})
	var radio := 180.0
	if horario_variant is Dictionary:
		radio = maxf(float((horario_variant as Dictionary).get("radio_proteccion", 180.0)), 1.0)

	var radio_cuadrado := radio * radio
	var criaturas_activas: Array[Creature] = []
	for entidad_variant in entity_manager.obtener_entidades_activas():
		if entidad_variant is Creature:
			var candidata := entidad_variant as Creature
			if candidata != criatura and is_instance_valid(candidata) and candidata.is_alive and not candidata.is_in_group("garumis"):
				criaturas_activas.append(candidata)

	# Perfil y actividad no cambian durante este barrido. Resolverlos una vez
	# por criatura evita repetir lecturas de configuración/meta en cada par.
	var cazador_por_instancia: Dictionary = {}
	var actividad_por_instancia: Dictionary = {}
	for candidata in criaturas_activas:
		var instance_id := candidata.get_instance_id()
		cazador_por_instancia[instance_id] = _es_cazador_por_configuracion(candidata)
		actividad_por_instancia[instance_id] = str(
			candidata.get_meta("actividad_horaria", "explorar")
		).to_lower()

	var mejor: Creature = null
	var mejor_distancia_cuadrada := INF
	for presa in criaturas_activas:
		if criatura.global_position.distance_squared_to(presa.global_position) > radio_cuadrado:
			continue
		for depredador in criaturas_activas:
			if depredador == presa:
				continue
			var depredador_id := depredador.get_instance_id()
			var actividad_depredador := str(
				actividad_por_instancia.get(depredador_id, "explorar")
			)
			if actividad_depredador == "dormir" or actividad_depredador == "reposar":
				continue
			var distancia_cuadrada := depredador.global_position.distance_squared_to(presa.global_position)
			if distancia_cuadrada > radio_cuadrado:
				continue
			if bool(cazador_por_instancia.get(depredador_id, false)):
				if distancia_cuadrada < mejor_distancia_cuadrada:
					mejor = depredador
					mejor_distancia_cuadrada = distancia_cuadrada
				continue
			var relacion := _obtener_relacion_ecologica_ids(depredador, presa)
			if relacion != "depredacion" and relacion != "parasitismo":
				continue
			if distancia_cuadrada < mejor_distancia_cuadrada:
				mejor = depredador
				mejor_distancia_cuadrada = distancia_cuadrada
	return mejor


func _reconstruir_indice_relaciones_ecologicas() -> void:
	_relaciones_ecologicas_por_par.clear()
	for relacion_variant in relaciones_ecologicas:
		if not relacion_variant is Dictionary:
			continue
		var relacion := relacion_variant as Dictionary
		var origen_id := str(relacion.get("criatura_origen_id", ""))
		var destino_id := str(relacion.get("criatura_destino_id", ""))
		if origen_id.is_empty() or destino_id.is_empty():
			continue
		var clave_par := origen_id + "\u001f" + destino_id
		var por_ecosistema: Dictionary = _relaciones_ecologicas_por_par.get(clave_par, {})
		var ecosistema_id := str(relacion.get("ecosistema_id", ""))
		# Mantener la primera regla por par/ecosistema conserva el desempate
		# original, que sólo reemplazaba una regla al encontrar mayor prioridad.
		if not por_ecosistema.has(ecosistema_id):
			por_ecosistema[ecosistema_id] = str(
				relacion.get("tipo_relacion", "")
			).strip_edges().to_lower()
		_relaciones_ecologicas_por_par[clave_par] = por_ecosistema


func _obtener_relacion_ecologica_ids(origen: Creature, destino: Creature) -> String:
	if origen == null or destino == null:
		return ""
	var origen_id := origen.criatura_id
	var destino_id := destino.criatura_id
	if origen_id.is_empty() or destino_id.is_empty():
		return ""
	var clave_par := origen_id + "\u001f" + destino_id
	var por_ecosistema_variant: Variant = _relaciones_ecologicas_por_par.get(clave_par, {})
	if not por_ecosistema_variant is Dictionary:
		return ""
	var por_ecosistema := por_ecosistema_variant as Dictionary
	var ecosistema_id := str(origen.datos.get("ecosistema_id", ""))
	if not ecosistema_id.is_empty() and por_ecosistema.has(ecosistema_id):
		return str(por_ecosistema[ecosistema_id])
	return str(por_ecosistema.get("", ""))



func _es_cazador_por_configuracion(candidato: Creature) -> bool:
	if candidato == null:
		return false

	# Esta consulta se ejecuta dentro del barrido de pares presa/depredador.
	# Leer las dos claves directamente evita duplicar profundamente ia_config
	# para cada par evaluado.
	var config_variant: Variant = candidato.datos.get("ia_config", {})
	if not config_variant is Dictionary:
		return false
	var config := config_variant as Dictionary
	if config.is_empty():
		return false

	var perfil_texto := str(config.get("perfil", "")).strip_edges().to_lower()
	if perfil_texto == "cazador" or perfil_texto == "flaxis":
		return true

	var objetivos := str(config.get("objetivos", "")).strip_edges().to_lower()
	return objetivos == "presa"


func _procesar_proteccion(delta: float) -> void:
	var amenaza := _buscar_amenaza_para_refugio()
	if amenaza == null:
		# Sin amenaza, cancelar acciones dirigidas a un objetivo inexistente y
		# devolver el control a la patrulla. Los estados especiales se limpian
		# con sus propios procesadores para no dejar un parásito adherido.
		objetivo = null
		objetivo_detectado = false
		match estado:
			Estado.RECUPERANDO:
				_procesar_recuperando(delta)
				return
			Estado.ADHERIDO:
				_procesar_adherido(delta)
				return
			Estado.SALTANDO_LEJOS:
				_procesar_saltando_lejos(delta)
				return
			Estado.ATACANDO, Estado.PERSIGUIENDO, Estado.INVESTIGANDO, Estado.HUYENDO:
				_cambiar_estado(Estado.EXPLORANDO)
		criatura.liberar_control_movimiento()
		_establecer_velocidad(_velocidad_normal)
		return

	objetivo = amenaza
	objetivo_detectado = true
	ultima_posicion_objetivo = amenaza.global_position
	var distancia := criatura.global_position.distance_to(amenaza.global_position)

	# La protección no debe saltarse los ciclos de ataque/recuperación:
	# los procesadores especializados dependen de haber entrado en el estado.
	match estado:
		Estado.RECUPERANDO:
			_procesar_recuperando(delta)
			return
		Estado.ADHERIDO:
			_procesar_adherido(delta)
			return
		Estado.SALTANDO_LEJOS:
			_procesar_saltando_lejos(delta)
			return
		Estado.ATACANDO:
			_procesar_atacando(delta)
			return

	if distancia <= _obtener_distancia_contacto():
		_cambiar_estado(Estado.ATACANDO)
		return

	if estado != Estado.PERSIGUIENDO:
		_cambiar_estado(Estado.PERSIGUIENDO)
	_establecer_velocidad(_obtener_velocidad_persecucion())
	criatura.tomar_control_movimiento()
	criatura.establecer_direccion_movimiento(
		criatura.global_position.direction_to(amenaza.global_position)
	)


func _actualizar_atraccion_refugio(activa: bool) -> void:
	if criatura == null or not is_instance_valid(criatura):
		return
	criatura.set_meta("atractor_refugio", activa)
	criatura.set_meta("brillo_horario", activa)
	if _brillo_horario_activo != activa:
		_brillo_horario_activo = activa
		criatura.modulate = Color(1.0, 0.92, 0.55) if activa else Color.WHITE


func _obtener_config_movimiento() -> Dictionary:
	var valor: Variant = configuracion_ia.get(
		"movimiento",
		{}
	)

	if valor is Dictionary:
		return valor as Dictionary

	return {}


func _obtener_float_movimiento(
	clave: String,
	por_defecto: float
) -> float:
	var movimiento := _obtener_config_movimiento()
	var valor: Variant = movimiento.get(
		clave,
		por_defecto
	)

	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return por_defecto


func _aplicar_configuracion_movimiento() -> void:
	if _movimiento == null:
		_encontrar_movimiento()

	if _movimiento == null:
		return

	var movimiento := _obtener_config_movimiento()

	if movimiento.is_empty():
		_velocidad_normal = maxf(
			_movimiento.move_speed,
			0.0
		)
		_velocidad_base_actual = _velocidad_normal
		_ultimo_modificador_ambiental = -1.0
		_actualizar_velocidad_ambiental()
		return

	_velocidad_normal = _obtener_float_movimiento(
		"velocidad",
		_movimiento.move_speed
	)
	_velocidad_base_actual = _velocidad_normal
	_ultimo_modificador_ambiental = -1.0
	_actualizar_velocidad_ambiental()
	_movimiento.min_move_time = _obtener_float_movimiento(
		"exploracion_min",
		_movimiento.min_move_time
	)
	_movimiento.max_move_time = maxf(
		_obtener_float_movimiento(
			"exploracion_max",
			_movimiento.max_move_time
		),
		_movimiento.min_move_time
	)


func _obtener_config_ataque() -> Dictionary:
	var valor: Variant = configuracion_ia.get(
		"ataque",
		{}
	)

	if valor is Dictionary:
		return valor as Dictionary

	return {}


func _obtener_danio_ataque() -> int:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get("danio", dano_mordida)

	if valor is int or valor is float:
		return maxi(int(valor), 0)

	return dano_mordida


func _obtener_enfriamiento_ataque() -> float:
	var ataque := _obtener_config_ataque()
	var valor: Variant = ataque.get(
		"enfriamiento",
		enfriamiento_ataque
	)

	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return enfriamiento_ataque

func _teletransportar_espiritu_estelar(
	reaccion: Dictionary
) -> void:
	var origen := criatura.global_position

	var minimo := maxf(
		float(reaccion.get("distancia_minima", 70.0)),
		1.0
	)

	var maximo := maxf(
		float(reaccion.get("distancia_maxima", 110.0)),
		minimo
	)

	var direccion := Vector2.RIGHT

	if objetivo != null and is_instance_valid(objetivo):
		direccion = objetivo.global_position.direction_to(
			origen
		)

	if direccion.length_squared() <= 0.01:
		direccion = Vector2.RIGHT

	direccion = direccion.rotated(
		randf_range(-0.9, 0.9)
	).normalized()

	var destino := (
		origen
		+ direccion * randf_range(minimo, maximo)
	)

	if criatura.limites_chunk.size.x > 0.0:
		var limites := criatura.limites_chunk.grow(-12.0)

		destino.x = clampf(
			destino.x,
			limites.position.x,
			limites.end.x
		)

		destino.y = clampf(
			destino.y,
			limites.position.y,
			limites.end.y
		)

	var rastro_variant: Variant = reaccion.get(
		"rastro",
		{}
	)

	var rastro: Dictionary = {}

	if rastro_variant is Dictionary:
		rastro = rastro_variant as Dictionary

	criatura.crear_rastro_teleport(
		origen,
		destino,
		maxf(float(rastro.get("duracion", 0.7)), 0.1),
		maxi(int(rastro.get("puntos", 18)), 4)
	)

	criatura.global_position = destino



# ============================================================
# HELPERS DE MOVIMIENTO, ESTADO Y COMBATE
# ============================================================

func _configurar_desde_padre() -> void:
	criatura = get_parent() as Creature


func _encontrar_movimiento() -> void:
	if criatura == null:
		return

	_movimiento = criatura.get_node_or_null(
		"CreatureMovement"
	) as CreatureMovement

	if _movimiento != null:
		_velocidad_normal = maxf(
			_movimiento.move_speed,
			0.0
		)


func _establecer_velocidad(
	nueva_velocidad: float
) -> void:
	if _movimiento == null:
		_encontrar_movimiento()

	if _movimiento == null:
		return

	_velocidad_base_actual = maxf(nueva_velocidad, 0.0)
	_ultimo_modificador_ambiental = -1.0
	_actualizar_velocidad_ambiental()


func _actualizar_velocidad_ambiental() -> void:
	if _movimiento == null or not is_instance_valid(_movimiento):
		return
	var modificador := _obtener_modificador_velocidad_ambiental()
	if is_equal_approx(modificador, _ultimo_modificador_ambiental):
		return
	_ultimo_modificador_ambiental = modificador
	_movimiento.move_speed = maxf(_velocidad_base_actual * modificador, 0.0)


func _iniciar_persecucion() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	criatura.tomar_control_movimiento()
	_establecer_velocidad(
		_obtener_velocidad_persecucion()
	)


func _iniciar_huida() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	criatura.tomar_control_movimiento()
	_establecer_velocidad(
		_obtener_velocidad_huida()
	)


func _iniciar_estado_adherido() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	if perfil == Perfil.ZLISH:
		_tiempo_adherido = _obtener_float_reaccion(
			"duracion_adherido",
			2.0
		)
	else:
		_tiempo_adherido = _obtener_float_ataque(
			"duracion_adherido",
			5.0
		)

	_tiempo_danio_adherido = 0.0

	criatura.detener_movimiento()
	criatura.establecer_colision(false)


func _iniciar_estado_saltando_lejos() -> void:
	_tiempo_accion = maxf(
		_obtener_float_ataque(
			"duracion_salto",
			0.38
		),
		0.01
	)

	var distancia := _obtener_float_ataque(
		"distancia_salto",
		72.0
	)

	_objetivo_ataque = (
		criatura.global_position
		+ _direccion_salto * distancia
	)

	criatura.establecer_colision(true)
	criatura.tomar_control_movimiento()
	_establecer_velocidad(
		_obtener_float_ataque(
			"velocidad_salto",
			190.0
		)
	)
	criatura.establecer_direccion_movimiento(
		_direccion_salto
	)


func _procesar_adherido(delta: float) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_desprender_rancrodeen()
		return

	_tiempo_adherido -= delta

	criatura.global_position = (
		objetivo.global_position
		+ Vector2(0.0, -16.0)
	)

	if perfil == Perfil.ZLISH:
		if _tiempo_adherido <= 0.0:
			_robar_objeto_zlish()
			criatura.establecer_colision(true)
			_cambiar_estado(Estado.HUYENDO)
		return

	var entidad_objetivo := objetivo as Entity
	if not CombatTargeting.es_objetivo_valido(criatura, entidad_objetivo):
		_desprender_rancrodeen()
		return

	_tiempo_danio_adherido -= delta

	if _tiempo_danio_adherido <= 0.0:
		_tiempo_danio_adherido = maxf(
			_obtener_float_ataque(
				"intervalo_danio",
				1.0
			),
			0.05
		)

		_aplicar_danio_objetivo(
			objetivo,
			_obtener_danio_ataque(),
			"CreatureAI/Rancrodeen"
		)

	if _tiempo_adherido <= 0.0:
		_iniciar_salto_lejos()


func _iniciar_salto_lejos() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_desprender_rancrodeen()
		return

	var direccion := objetivo.global_position.direction_to(
		criatura.global_position
	)

	if direccion.length_squared() <= 0.01:
		direccion = Vector2.RIGHT.rotated(
			randf_range(-PI, PI)
		)

	_direccion_salto = direccion.normalized()
	_cambiar_estado(Estado.SALTANDO_LEJOS)


func _procesar_saltando_lejos(delta: float) -> void:
	_tiempo_accion -= delta

	if (
		criatura.global_position.distance_to(
			_objetivo_ataque
		) <= _obtener_distancia_contacto()
		or _tiempo_accion <= 0.0
	):
		if perfil == Perfil.ZLISH:
			_establecer_velocidad(0.0)
			_cambiar_estado(Estado.ADHERIDO)
			return

		_establecer_velocidad(
			_obtener_velocidad_ataque()
		)
		_cambiar_estado(Estado.PERSIGUIENDO)
		return

	var direccion := criatura.global_position.direction_to(
		_objetivo_ataque
	)

	criatura.establecer_direccion_movimiento(direccion)


# ============================================================
# ESPIRITU ESTELAR

func _liberar_lesfleengs_al_ser_atacado(atacante: Node = null) -> void:
	if criatura == null or not is_instance_valid(criatura):
		return

	var config_ia := criatura.obtener_config_ia()
	var defensa_variant: Variant = config_ia.get("defensa", {})
	if not defensa_variant is Dictionary:
		return
	var defensa := defensa_variant as Dictionary
	var reaccion_variant: Variant = defensa.get("al_ser_atacado", {})
	if not reaccion_variant is Dictionary:
		return
	var reaccion := reaccion_variant as Dictionary
	if str(reaccion.get("evento", "")).strip_edges().to_lower() != "liberar_lesfleengs":
		return

	if entity_manager == null or not is_instance_valid(entity_manager):
		push_warning("CreatureAI: Lignianos recibió un ataque, pero WorldEntityManager no está disponible para liberar Lesfleeng.")
		return
	var factory := entity_manager._entity_factory as WorldEntityFactory
	if factory == null or not is_instance_valid(factory):
		push_warning("CreatureAI: no hay WorldEntityFactory para liberar Lesfleeng.")
		return

	var datos_lesfleeng: Dictionary = WorldData.buscar_criatura_por_nombre("Lesfleeng")
	if datos_lesfleeng.is_empty():
		push_warning("CreatureAI: Supabase/WorldData no entregó la ficha canónica de Lesfleeng.")
		return

	var lesfleeng := factory.crear_criatura(datos_lesfleeng)
	if lesfleeng == null:
		return

	lesfleeng.chunk_coord = criatura.chunk_coord
	if not entity_manager.registrar(lesfleeng, criatura.chunk_coord):
		lesfleeng.queue_free()
		return

	# La cantidad y el radio aún figuran como por_definir en el canon.
	# Hasta que se concreten, se libera un Lesfleeng junto al Ligniano.
	var angulo := randf_range(0.0, TAU)
	lesfleeng.global_position = criatura.global_position + Vector2.from_angle(angulo) * 18.0
	var objetivo_real := atacante as Node2D if is_instance_valid(atacante) else null
	if is_instance_valid(objetivo_real) and objetivo_real.is_inside_tree():
		lesfleeng.set_meta("garlia_objetivo_liberacion", objetivo_real)
	elif jugador != null and is_instance_valid(jugador) and jugador.is_inside_tree() and jugador.is_in_group("player"):
		lesfleeng.set_meta("garlia_objetivo_liberacion", jugador)

	print("CreatureAI: Lignianos liberó un Lesfleeng al recibir un ataque.")


func al_recibir_danio(cantidad: int, atacante: Node = null) -> void:
	_registrar_agresion_interaccion(atacante)
	if criatura != null and is_instance_valid(criatura):
		var nombre_especie := criatura.get_nombre().strip_edges().to_lower()
		if nombre_especie == "lignianos":
			_liberar_lesfleengs_al_ser_atacado(atacante)
		# Una Sirena sólo simula la muerte si sigue viva; las demás reacciones
		# defensivas tampoco deben mover una criatura ya muerta.
		if not criatura.is_alive:
			return
		if nombre_especie in ["sirena", "gloarin"]:
			var config_ia := criatura.obtener_config_ia()
			var ilusiones_variant: Variant = config_ia.get("ilusiones", {})
			if ilusiones_variant is Dictionary:
				var ilusiones := ilusiones_variant as Dictionary
				if bool(ilusiones.get("activo", false)):
					_ejecutar_reaccion_ilusoria(ilusiones, cantidad)

	if perfil != Perfil.ESPIRITU_ESTELAR:
		return
	if _tiempo_teleport > 0.0:
		return
	var reaccion_variant: Variant = configuracion_ia.get("al_recibir_danio", {})
	if not reaccion_variant is Dictionary:
		return
	var reaccion := reaccion_variant as Dictionary
	if str(reaccion.get("tipo", "")).to_lower() != "teletransportarse":
		return
	_teletransportar_espiritu_estelar(reaccion)
	_tiempo_teleport = maxf(float(reaccion.get("inmunidad", 0.45)), 0.0)


func _ejecutar_reaccion_ilusoria(ilusiones: Dictionary, cantidad: int) -> void:
	if criatura == null or not is_instance_valid(criatura) or not criatura.is_alive:
		return
	if _tiempo_teleport > 0.0:
		return

	# La duplicación es visual y efímera; nunca crea una entidad jugable.
	criatura.crear_senuelo_ilusorio_azulado(0.85)

	var formas_variant: Variant = ilusiones.get("formas", [])
	var formas: Array = formas_variant if formas_variant is Array else []
	var permite_muerte_simulada := formas.has("muerte_simulada")
	var permite_escape := formas.has("señuelo_de_escape") or formas.has("senuelo_de_escape")
	var salud_baja := criatura.max_health > 0 and float(criatura.health) / float(criatura.max_health) <= 0.35

	# La muerte simulada sólo cambia la apariencia: no altera salud, estado vital,
	# colisión ni recompensas. Se reserva para heridas graves y tiene duración breve.
	if permite_muerte_simulada and salud_baja:
		criatura.ejecutar_muerte_simulada_visual(1.0)
		if permite_escape:
			_iniciar_escape_ilusorio()
		_tiempo_teleport = 2.5
		return

	if permite_escape:
		_iniciar_escape_ilusorio()
		_tiempo_teleport = 1.5
	else:
		_tiempo_teleport = 0.65


func _iniciar_escape_ilusorio() -> void:
	if criatura == null or not is_instance_valid(criatura):
		return
	var referencia: Node2D = objetivo if objetivo != null and is_instance_valid(objetivo) else jugador
	var direccion := Vector2.RIGHT
	if referencia != null and is_instance_valid(referencia):
		direccion = referencia.global_position.direction_to(criatura.global_position)
	if direccion.length_squared() < 0.01:
		direccion = Vector2.RIGHT
	criatura.tomar_control_movimiento()
	_establecer_velocidad(maxf(_obtener_velocidad_persecucion() * 1.35, 35.0))
	criatura.establecer_direccion_movimiento(direccion.normalized())
	_cambiar_estado(Estado.HUYENDO)
# ============================================================


func _procesar_ataque_rancrodeen(delta: float) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_cambiar_estado(Estado.EXPLORANDO)
		return

	var distancia := criatura.global_position.distance_to(
		objetivo.global_position
	)

	if distancia <= _obtener_distancia_contacto():
		if not _rancrodeen_preparacion_completada:
			if _tiempo_preparacion_rancrodeen <= 0.0:
				_tiempo_preparacion_rancrodeen = _obtener_float_ataque("anticipacion", 0.48)
				criatura.detener_movimiento()
				criatura.modulate = Color("#E8B978")
			_tiempo_preparacion_rancrodeen = maxf(0.0, _tiempo_preparacion_rancrodeen - delta)
			if _tiempo_preparacion_rancrodeen > 0.0:
				return
			_rancrodeen_preparacion_completada = true
			criatura.modulate = Color.WHITE
		_cambiar_estado(Estado.ADHERIDO)
		return
	_tiempo_preparacion_rancrodeen = 0.0
	_rancrodeen_preparacion_completada = false
	criatura.modulate = Color.WHITE

	criatura.tomar_control_movimiento()
	_establecer_velocidad(
		_obtener_velocidad_ataque()
	)

	var direccion := criatura.global_position.direction_to(
		objetivo.global_position
	)

	criatura.establecer_direccion_movimiento(direccion)


func _robar_alimento_de_inventario(inventario: GarliaInventory) -> bool:
	if not is_instance_valid(inventario):
		return false
	for indice in range(inventario.items.size()):
		var alimento := inventario.obtener_objeto(indice)
		if alimento.is_empty():
			continue
		var categoria := str(alimento.get("categoria_clave", "")).strip_edges().to_lower()
		if categoria != "alimentos_bebidas":
			var categoria_variant: Variant = alimento.get("categoria", {})
			if categoria_variant is Dictionary:
				categoria = str((categoria_variant as Dictionary).get("clave", "")).strip_edges().to_lower()
		if categoria != "alimentos_bebidas":
			continue
		if inventario.quitar_objeto(indice):
			objeto_robado = alimento.duplicate(true)
			var especie_invasion := str(criatura.get_meta("invasion_especie", "")).to_lower() if is_instance_valid(criatura) else ""
			if especie_invasion == "zlish":
				Events.notification_pushed.emit("Un Zlish te ha robado " + str(alimento.get("nombre", "un alimento")) + ".")
			elif especie_invasion == "flaxis":
				Events.notification_pushed.emit("Un Flaxis te ha arrebatado " + str(alimento.get("nombre", "un alimento")) + ".")
			return true
	return false


func _obtener_distancia_segura_huida() -> float:
	if perfil == Perfil.ZLISH:
		var distancia_config: Variant = configuracion_ia.get(
			"al_recibir_ataque",
			{}
		)

		if distancia_config is Dictionary:
			var reaccion: Dictionary = (
				distancia_config as Dictionary
			)

			var distancia_segura: Variant = reaccion.get(
				"distancia_segura",
				zlish_distancia_segura
			)

			if distancia_segura is int or distancia_segura is float:
				return maxf(
					float(distancia_segura),
					0.0
				)

		return zlish_distancia_segura

	return _obtener_distancia_deteccion()


func _animar_salto() -> void:
	if criatura == null:
		return

	var escala_original := criatura.scale

	var tween := criatura.create_tween()

	tween.tween_property(
		criatura,
		"scale",
		escala_original * 1.18,
		0.08
	)

	tween.tween_property(
		criatura,
		"scale",
		escala_original * 0.92,
		0.10
	)

	tween.tween_property(
		criatura,
		"scale",
		escala_original,
		0.14
	)

# Estado sincronizado: configuración de IA canónica en Supabase.





func _aplicar_danio_objetivo(
	objetivo_danio: Node,
	cantidad: int,
	origen: String
) -> CombatAttackResult:
	var entidad := objetivo_danio as Entity
	if entidad == null or not is_instance_valid(entidad):
		return CombatAttackResult.rechazado(&"objetivo_invalido")

	var combate := _obtener_combat_system()
	if combate == null:
		return CombatAttackResult.rechazado(&"combat_system_no_disponible")

	return combate.solicitar_danio_desde_entidad(
		criatura,
		entidad,
		cantidad,
		origen
	)


func _iniciar_recuperacion(duracion: float) -> void:
	_tiempo_recuperacion = maxf(
		duracion,
		0.0
	)
	_cambiar_estado(Estado.RECUPERANDO)


func _obtener_float_ataque(
	clave: String,
	por_defecto: float
) -> float:
	var ataque := _obtener_config_ataque()

	var valor: Variant = ataque.get(
		clave,
		por_defecto
	)

	if valor is int or valor is float:
		return maxf(
			float(valor),
			0.0
		)

	return por_defecto


func al_recibir_ataque_con_arma(arma: Dictionary) -> void:
	if perfil != Perfil.ZLISH:
		return

	if arma.is_empty():
		return

	var reaccion_variant: Variant = configuracion_ia.get(
		"al_recibir_ataque",
		{}
	)

	if not reaccion_variant is Dictionary:
		return

	var reaccion: Dictionary = reaccion_variant as Dictionary

	if str(reaccion.get("tipo", "")).to_lower() != "huir_y_robar_arma":
		return

	if not objeto_robado.is_empty():
		return

	var jugador_actual := jugador
	if jugador_actual == null or not is_instance_valid(jugador_actual):
		return

	objetivo = jugador_actual
	objetivo_detectado = true
	ultima_posicion_objetivo = jugador_actual.global_position
	_objetivo_ataque = jugador_actual.global_position

	var direccion := criatura.global_position.direction_to(
		jugador_actual.global_position
	)
	if direccion.length_squared() <= 0.01:
		direccion = Vector2.DOWN

	_direccion_salto = direccion.normalized()
	_cambiar_estado(Estado.SALTANDO_LEJOS)


func _puede_recibir_danio(objetivo_danio: Node) -> bool:
	return objetivo_danio is Entity and is_instance_valid(objetivo_danio)


func _obtener_alcance_arma_combate(
	arma: Dictionary
) -> float:
	var combate: CombatSystem = _obtener_combat_system()

	if combate != null:
		return maxf(
			combate.obtener_alcance_arma(arma),
			_obtener_distancia_contacto()
		)

	return maxf(
		_obtener_distancia_contacto(),
		64.0
	)


func _obtener_combat_system() -> CombatSystem:
	if combat_system != null and is_instance_valid(combat_system):
		return combat_system
	return null

func _obtener_velocidad_persecucion() -> float:
	var movimiento := _obtener_config_movimiento()
	var valor: Variant = movimiento.get(
		"velocidad_persecucion",
		movimiento.get("velocidad", velocidad_persecucion)
	)

	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return velocidad_persecucion


func _obtener_velocidad_huida() -> float:
	if perfil == Perfil.ZLISH:
		var movimiento := _obtener_config_movimiento()
		var velocidad_config: Variant = movimiento.get(
			"velocidad_huida",
			zlish_velocidad_huida
		)

		if velocidad_config is int or velocidad_config is float:
			return maxf(float(velocidad_config), 0.0)

		return zlish_velocidad_huida

	return maxf(
		_obtener_velocidad_persecucion(),
		_velocidad_normal
	)


func _obtener_float_reaccion(clave: String, por_defecto: float) -> float:
	var reaccion_variant: Variant = configuracion_ia.get(
		"al_recibir_ataque",
		{}
	)
	if not reaccion_variant is Dictionary:
		return por_defecto

	var reaccion: Dictionary = reaccion_variant as Dictionary
	var valor: Variant = reaccion.get(clave, por_defecto)
	if valor is int or valor is float:
		return maxf(float(valor), 0.0)

	return por_defecto


func _desprender_rancrodeen() -> void:
	criatura.establecer_colision(true)
	_cambiar_estado(Estado.EXPLORANDO)


func _robar_objeto_zlish() -> void:
	if perfil != Perfil.ZLISH or objetivo == null or not is_instance_valid(objetivo):
		return

	var inventario: GarliaInventory = inventory
	if inventario == null:
		return
	if criatura != null and bool(criatura.get_meta("invasion_evento_activo", false)):
		_robar_alimento_de_inventario(inventario)
		return

	var indice_hotbar: int = inventario.obtener_indice_hotbar_activo()
	var indice_inventario: int = inventario.obtener_indice_inventario_hotbar(indice_hotbar)
	var objeto_hotbar: Dictionary = inventario.obtener_objeto(indice_inventario)

	if not objeto_hotbar.is_empty():
		if inventario.quitar_objeto(indice_inventario):
			objeto_robado = objeto_hotbar.duplicate(true)
			return

	for clave in ["cabeza", "torso", "pies"]:
		var objeto_armadura: Dictionary = inventario.obtener_objeto_equipado(clave)
		if objeto_armadura.is_empty():
			continue

		var robado_variant: Variant = inventario.robar_objeto_equipado(clave)
		if robado_variant is Dictionary:
			var robado: Dictionary = robado_variant as Dictionary
			if not robado.is_empty():
				objeto_robado = robado.duplicate(true)
				return
