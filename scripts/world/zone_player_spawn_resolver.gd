extends RefCounted
class_name ZonePlayerSpawnResolver

## Resuelve las coordenadas finales del jugador al entrar en una zona.
## Centraliza hogar, historias, reinos y retornos de expedición/entrenamiento.

const ZONE_MANAGER_SCRIPT = preload("res://scripts/world/zone_manager.gd")


static func resolver_posicion_entrada_jugador(jugador: Player, zone_manager: Node) -> String:
	var tipo_zona_actual: String = str(zone_manager.obtener_tipo_actual())
		if tipo_zona_actual == "hogar":
			if zone_manager.has_method("consumir_entrada_hogar_desde_torres") and bool(zone_manager.call("consumir_entrada_hogar_desde_torres")):
				jugador.global_position = Vector2(1100.0, 0.0)
				jugador.velocity = Vector2.ZERO
			else:
				var estado_hogar_variant: Variant = GameState.world_state.flags.get("hogar_estado", {})	
				var posicion_hogar := Vector2.ZERO
				var tiene_posicion_hogar := false
				if estado_hogar_variant is Dictionary:
					var jugador_hogar_variant: Variant = (estado_hogar_variant as Dictionary).get("jugador", {})
					if jugador_hogar_variant is Dictionary:
						var jugador_hogar := jugador_hogar_variant as Dictionary
						posicion_hogar = Vector2(float(jugador_hogar.get("x", 0.0)), float(jugador_hogar.get("y", 180.0)))
						tiene_posicion_hogar = jugador_hogar.has("x") and jugador_hogar.has("y")
				if tiene_posicion_hogar:
					jugador.global_position = posicion_hogar
				elif str(GameState.world_state.flags.get("zona_actual_tipo", "")) == "hogar" and GameState.player_state.position_valida:
					# Respaldo sólo si la partida se guardó estando en Hogar. No reutilizar
					# coordenadas antiguas de Torres o Mundo Abierto al entrar por primera vez.
					jugador.global_position = GameState.player_state.position
				else:
					var zona_hogar: Node = zone_manager.obtener_zona_actual()
					var spawn_hogar: Node2D = zona_hogar.get_node_or_null("PlayerSpawn") as Node2D if is_instance_valid(zona_hogar) else null
					jugador.global_position = spawn_hogar.global_position if is_instance_valid(spawn_hogar) else Vector2(0, 180)
		elif tipo_zona_actual == "historia:reserva_carmesi" or tipo_zona_actual == "historia:omnisia":
			var zona_historia: Node = zone_manager.obtener_zona_actual()
			var spawn_historia_nodo: Node2D = zona_historia.get_node_or_null("PlayerSpawn") as Node2D if is_instance_valid(zona_historia) else null
			var spawn_historia := spawn_historia_nodo.global_position if is_instance_valid(spawn_historia_nodo) else Vector2.ZERO
			jugador.global_position = ZONE_MANAGER_SCRIPT.resolver_posicion_reanudacion(
				tipo_zona_actual,
				str(GameState.world_state.flags.get("zona_actual_tipo", "")),
				GameState.player_state.position_valida,
				GameState.player_state.position,
				spawn_historia
			)
		elif tipo_zona_actual == "reino_torres" or tipo_zona_actual.begins_with("reino:"):
			var zona_actual: Node = zone_manager.obtener_zona_actual()
			if tipo_zona_actual == "reino_torres" and zone_manager.has_method("consumir_retorno_hogar_a_torres") and bool(zone_manager.call("consumir_retorno_hogar_a_torres")):
				jugador.global_position = Vector2(-1120.0, 0.0)
				jugador.velocity = Vector2.ZERO
			else:
				var punto_aparicion: Node2D = zona_actual.get_node_or_null("PlayerSpawn") as Node2D if is_instance_valid(zona_actual) else null
				var spawn_reino := punto_aparicion.global_position if is_instance_valid(punto_aparicion) else Vector2(0, 120)
				jugador.global_position = ZONE_MANAGER_SCRIPT.resolver_posicion_reanudacion(
					tipo_zona_actual,
					str(GameState.world_state.flags.get("zona_actual_tipo", "")),
					GameState.player_state.position_valida,
					GameState.player_state.position,
					spawn_reino
				)
				# Las partidas nuevas comienzan directamente en la plaza de Torres.
				if tipo_zona_actual == "reino_torres" and not GameState.player_state.position_valida:
					jugador.global_position = Vector2(0.0, 120.0)
			# Una expedición conserva el punto exacto desde el que el jugador salió
			# de Torres. Se aplica después del spawn predeterminado del reino.
			if zone_manager.has_method("consumir_retorno_expedicion"):
				var retorno: Dictionary = zone_manager.call("consumir_retorno_expedicion")
				if bool(retorno.get("valido", false)):
					var posicion_retorno: Variant = retorno.get("posicion", Vector2.ZERO)
					if posicion_retorno is Vector2:
						jugador.global_position = posicion_retorno
			if zone_manager.has_method("consumir_retorno_viaje_exterior"):
				var retorno_pasaje: Dictionary = zone_manager.call("consumir_retorno_viaje_exterior")
				if bool(retorno_pasaje.get("valido", false)):
					var posicion_pasaje: Variant = retorno_pasaje.get("posicion", Vector2.ZERO)
					if posicion_pasaje is Vector2:
						jugador.global_position = posicion_pasaje
			jugador.velocity = Vector2.ZERO
	return tipo_zona_actual


static func aplicar_retorno_entrenamiento(jugador: Player, zone_manager: Node) -> void:
		# Consumir el retorno de entrenamiento al final de TODA la resolución de
		# spawn, sin importar si Main clasificó el origen como reino o interior.
		if zone_manager.has_method("consumir_retorno_entrenamiento"):
			var retorno_entrenamiento: Dictionary = zone_manager.call("consumir_retorno_entrenamiento")
			if bool(retorno_entrenamiento.get("valido", false)):
				var posicion_entrenamiento: Variant = retorno_entrenamiento.get("posicion", Vector2.ZERO)
				if posicion_entrenamiento is Vector2:
					jugador.global_position = posicion_entrenamiento
				var velocidad_entrenamiento: Variant = retorno_entrenamiento.get("velocidad", Vector2.ZERO)
				if velocidad_entrenamiento is Vector2:
					jugador.velocity = velocidad_entrenamiento
				# Torres reconstruye sus interiores dinámicamente al cargar la zona.
				# Restaurar el edificio activo después de recuperar las coordenadas del jugador.
				var estado_zona_entrenamiento: Variant = retorno_entrenamiento.get("estado_zona", {})
				var zona_retorno: Node = zone_manager.call("obtener_zona_actual") if zone_manager.has_method("obtener_zona_actual") else null
				if estado_zona_entrenamiento is Dictionary and not (estado_zona_entrenamiento as Dictionary).is_empty():
					if is_instance_valid(zona_retorno) and zona_retorno.has_method("restaurar_estado_guardado"):
						zona_retorno.call("restaurar_estado_guardado", (estado_zona_entrenamiento as Dictionary).duplicate(true))


static func resolver_inicio_posada(jugador: Player, zone_manager: Node, tipo_zona_actual: String) -> void:
		# Una partida nueva de Torres comienza en la habitación del jugador.
		# Las partidas cargadas conservan su posición válida y nunca se fuerzan a la cama.
		if (
			tipo_zona_actual == "reino_torres"
			and not GameState.player_state.position_valida
			and not bool(GameState.world_state.flags.get("posada_inicio_resuelto", false))
		):
			var zona_inicio_posada: Node = zone_manager.obtener_zona_actual()
			if is_instance_valid(zona_inicio_posada) and zona_inicio_posada.has_method("iniciar_en_habitacion_jugador"):
				if bool(zona_inicio_posada.call("iniciar_en_habitacion_jugador")):
					GameState.world_state.flags["posada_inicio_resuelto"] = true
					GameState.world_state.flags["zona_actual_tipo"] = tipo_zona_actual
					GameState.player_state.position = jugador.global_position
					GameState.player_state.position_valida = true
