extends Node

const GameStateScript = preload("res://scripts/core/game_state.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var game_state := GameStateScript.new() as GameStateService

	# Un motivo de rechazo nuevo debe quedar registrado para que los avisos
	# repetidos de la misma condición no saturen la consola.
	game_state._ultimo_motivo_fallo_guardado = "motivo anterior"
	game_state._rechazar_guardado("ya hay una escritura en curso")
	if game_state._ultimo_motivo_fallo_guardado != "ya hay una escritura en curso":
		errores.append("GameState no registró el motivo más reciente de rechazo.")

	# Las solicitudes concurrentes se condensan y conservan el snapshot más reciente.
	var primer_snapshot := {
		"id": "save_contract",
		"estado": {"revision_prueba": 1}
	}
	var ultimo_snapshot := {
		"id": "save_contract",
		"estado": {"revision_prueba": 2}
	}
	if not game_state._encolar_snapshot_guardado(primer_snapshot, "primera solicitud"):
		errores.append("No se pudo encolar el primer snapshot pendiente.")
	if not game_state._encolar_snapshot_guardado(ultimo_snapshot, "solicitud más reciente"):
		errores.append("No se pudo reemplazar el snapshot pendiente.")
	var snapshot_pendiente: Dictionary = game_state._guardado_pendiente_datos
	var estado_pendiente_variant: Variant = snapshot_pendiente.get("estado", {})
	if (
		not game_state._guardado_pendiente_despues_worker
		or not game_state._guardado_pendiente_recapturar
		or str(snapshot_pendiente.get("id", "")) != "save_contract"
		or not estado_pendiente_variant is Dictionary
		or int((estado_pendiente_variant as Dictionary).get("revision_prueba", 0)) != 1
		or game_state._guardado_pendiente_motivo != "solicitud más reciente"
	):
		errores.append("La cola no agrupó solicitudes para una sola recaptura posterior.")
	var save_valido := {
		"id": "save_contract",
		"version": 3,
		"estado": {"player": {"health": 80, "mana": 40}, "flags": {}}
	}

	if not game_state._datos_partida_cargables("save_contract", save_valido):
		errores.append("Se rechazó un save actual con estructura válida.")

	# JSON.parse puede representar los números serializados como float.
	# Las versiones enteras deben seguir siendo válidas al releer desde disco.
	var version_json := save_valido.duplicate(true)
	version_json["version"] = 3.0
	if not game_state._datos_partida_cargables("save_contract", version_json):
		errores.append("Se rechazó una versión JSON entera representada como float.")
	version_json["version"] = 3.5
	if game_state._datos_partida_cargables("save_contract", version_json):
		errores.append("Se aceptó una versión fraccionaria.")

	var legacy := {
		"id": "save_contract",
		"estado": {"player": {"health": 75, "mana": 60}}
	}
	if not game_state._datos_partida_cargables("save_contract", legacy):
		errores.append("Se rechazó un save legacy sin versión explícita.")

	if game_state._datos_partida_cargables("save_contract", {}):
		errores.append("Se aceptó un payload vacío.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "otro_save",
		"version": 3,
		"estado": {}
	}):
		errores.append("Se aceptó un ID interno distinto al archivo solicitado.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract",
		"version": 5,
		"estado": {}
	}):
		errores.append("Se aceptó una versión futura que el runtime no conoce.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract",
		"version": 3,
		"estado": []
	}):
		errores.append("Se aceptó un estado raíz que no es Dictionary.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract",
		"version": 3,
		"estado": {"player": [], "flags": {}}
	}):
		errores.append("Se aceptó un snapshot de Player con tipo incorrecto.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract",
		"version": 3,
		"estado": {"player": {}, "flags": []}
	}):
		errores.append("Se aceptó un snapshot de flags con tipo incorrecto.")

	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": "tres", "estado": {}
	}):
		errores.append("Se aceptó una versión con tipo incorrecto.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"player": {"health": "mucha vida"}}
	}):
		errores.append("Se aceptó una reserva del jugador con tipo incorrecto.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3, "mundo": "mundo_corrupto",
		"estado": {}
	}):
		errores.append("Se aceptó metadata de mundo con tipo incorrecto.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3, "mundo": {"semilla": "sin_semilla"},
		"estado": {}
	}):
		errores.append("Se aceptó una semilla con tipo incorrecto.")
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"elapsed_time": "tiempo_invalido"}
	}):
		errores.append("Se aceptó elapsed_time con tipo incorrecto.")

	var inventario_valido := {
		"items": [{"id": "item_a", "cantidad": 2}],
		"hotbar_indices": [6, 7, -1],
		"equipo": {"torso": {"id": "armor_a", "tipo": "armadura"}},
		"mano_izquierda_activa": 0,
		"mano_derecha_activa": 1
	}
	if not game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"player": {}, "flags": {"inventario_estado": inventario_valido}}
	}):
		errores.append("Se rechazó un inventario persistido válido.")

	var inventario_corrupto := inventario_valido.duplicate(true)
	inventario_corrupto["items"] = [{"id": "item_a"}, "item_roto"]
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"flags": {"inventario_estado": inventario_corrupto}}
	}):
		errores.append("Se aceptó un inventario con elementos que no son Dictionary.")

	inventario_corrupto = inventario_valido.duplicate(true)
	inventario_corrupto["hotbar_indices"] = "indices_invalidos"
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"flags": {"inventario_estado": inventario_corrupto}}
	}):
		errores.append("Se aceptó una hotbar con estructura incorrecta.")

	inventario_corrupto = inventario_valido.duplicate(true)
	inventario_corrupto["equipo"] = {"torso": "armadura_rota"}
	if game_state._datos_partida_cargables("save_contract", {
		"id": "save_contract", "version": 3,
		"estado": {"flags": {"inventario_estado": inventario_corrupto}}
	}):
		errores.append("Se aceptó equipamiento con fichas de tipo incorrecto.")


	# El stock de edificio ejecuta recetas con el contrato de recetas_game,
	# de forma atómica incluso si un ingrediente aparece más de una vez.
	var stock_inicial := {"harina": 5, "leña": 2}
	var receta_valida := {
		"ingredientes": [
			{"item_id": "harina", "cantidad": 2},
			{"item_id": "harina", "cantidad": 1},
			{"item_id": "leña", "cantidad": 1}
		],
		"resultado": {"item_id": "pan", "cantidad": 2}
	}
	var stock_calculado := GameStateScript.calcular_existencias_tras_receta(stock_inicial, receta_valida)
	if not bool(stock_calculado.get("valida", false)):
		errores.append("Rechazó una receta válida para existencias de edificio.")
	else:
		var stock_final: Dictionary = stock_calculado.get("existencias", {})
		if int(stock_final.get("harina", 0)) != 2 or int(stock_final.get("leña", 0)) != 1 or int(stock_final.get("pan", 0)) != 2:
			errores.append("La fabricación de edificio no consumió y produjo cantidades exactas.")
	if stock_inicial != {"harina": 5, "leña": 2}:
		errores.append("El cálculo de receta modificó el stock original antes de confirmarse.")

	var receta_sin_materiales := {
		"ingredientes": [{"item_id": "harina", "cantidad": 99}],
		"resultado": {"item_id": "pan", "cantidad": 1}
	}
	var stock_rechazado := GameStateScript.calcular_existencias_tras_receta(stock_inicial, receta_sin_materiales)
	if bool(stock_rechazado.get("valida", false)) or stock_rechazado.get("existencias", {}) != stock_inicial:
		errores.append("Una receta sin materiales alteró las existencias del edificio.")

	var receta_invalida := {
		"ingredientes": [{"item_id": "", "cantidad": 1}],
		"resultado": {"item_id": "pan", "cantidad": 1}
	}
	if bool(GameStateScript.calcular_existencias_tras_receta(stock_inicial, receta_invalida).get("valida", false)):
		errores.append("Aceptó una receta con ingrediente sin item_id.")

	# El API real publica el stock sólo tras validar una operación completa.
	var flags_previos := game_state.world_state.flags.duplicate(true)
	game_state.world_state.flags["existencias_edificios"] = {
		"panaderia": {"harina": 5, "leña": 2}
	}
	if not game_state.ajustar_existencias_edificio("panaderia", "harina", 1):
		errores.append("No pudo ingresar materiales al stock de un edificio.")
	if game_state.ajustar_existencias_edificio("panaderia", "harina", -99):
		errores.append("Permitió retirar más materiales de los disponibles.")
	var stock_antes_fabricar := game_state.obtener_existencias_edificio("panaderia")
	if not game_state.ejecutar_receta_en_existencias_edificio("panaderia", receta_valida):
		errores.append("El API de edificio rechazó una receta con existencias suficientes.")
	else:
		var stock_producido := game_state.obtener_existencias_edificio("panaderia")
		if int(stock_producido.get("harina", 0)) != 3 or int(stock_producido.get("leña", 0)) != 1 or int(stock_producido.get("pan", 0)) != 2:
			errores.append("El API de edificio no confirmó el nuevo stock de forma exacta.")
	if stock_antes_fabricar.get("harina", 0) != 6:
		errores.append("La lectura del stock expuso una referencia mutable.")
	var stock_antes_fallo := game_state.obtener_existencias_edificio("panaderia")
	if game_state.ejecutar_receta_en_existencias_edificio("panaderia", receta_sin_materiales):
		errores.append("El API confirmó una receta sin materiales.")
	if game_state.obtener_existencias_edificio("panaderia") != stock_antes_fallo:
		errores.append("Una receta fallida modificó el stock persistente.")
	game_state.world_state.flags = flags_previos


	game_state.free()
	_finalizar(errores)


func _finalizar(errores: Array[String]) -> void:
	if not errores.is_empty():
		for error in errores:
			push_error("GameStateSavePayloadContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("GameStateSavePayloadContract: PASS")
	get_tree().quit(0)
