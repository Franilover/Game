extends Node

const SESSION_SERVICE := preload("res://scripts/world/expeditions/expedition_session_service.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var flags: Dictionary = {
		"expedicion_estado": {
			"id": "primera_expedicion",
			"activa": true,
			"origen_tipo": "reino_torres",
			"origen_posicion": {"x": 900.0, "y": 12.0},
			"objetivo_id": "mision:contrato",
			"carga_preparada": [{"item_id": "herramienta", "cantidad": 2}],
			"fecha_inicio_unix": 100,
			"hitos_registrados": []
		}
	}
	var bosque := SESSION_SERVICE.sincronizar_desde_legado(flags, "bosque", "primera_expedicion")
	if str(bosque.get("destino_id", "")) != "bosque" or str(bosque.get("tipo_zona", "")) != "expedicion:bosque":
		_fail("La migración Bosque no creó una sesión identificable.")
		return
	if not bool(bosque.get("activa", false)) or str(bosque.get("estado_ciclo", "")) != "en_curso":
		_fail("La migración Bosque no normalizó el estado activo.")
		return
	if not SESSION_SERVICE.registrar_hito(flags, "bosque", "primera_expedicion", "ruta:borde", {"x": 10.0}, false):
		_fail("No se pudo registrar un hito común.")
		return
	if SESSION_SERVICE.registrar_hito(flags, "bosque", "primera_expedicion", "ruta:borde", {}, false):
		_fail("Se permitió duplicar un hito.")
		return
	var bosque_actual := SESSION_SERVICE.obtener_sesion(flags, "bosque", "primera_expedicion")
	if (bosque_actual.get("hitos_registrados", []) as Array).size() != 1:
		_fail("El hito no sobrevivió a la lectura de la sesión.")
		return
	var resumen := {"destino_id": "bosque", "hitos": ["ruta:borde"]}
	SESSION_SERVICE.marcar_salida(flags, bosque_actual, false, resumen)
	var pausada := SESSION_SERVICE.obtener_sesion(flags, "bosque", "primera_expedicion")
	if bool(pausada.get("activa", true)) or str(pausada.get("estado_ciclo", "")) != "pausada":
		_fail("La salida no convirtió el ciclo en una pausa.")
		return
	if not bool(pausada.get("retorno_pendiente", false)):
		_fail("La salida no registró el retorno pendiente.")
		return
	var retorno := SESSION_SERVICE.consumir_retorno(flags, "bosque")
	if not bool(retorno.get("valido", false)) or (retorno.get("posicion", Vector2.ZERO) as Vector2).distance_to(Vector2(900.0, 12.0)) > 0.01:
		_fail("El retorno no reconstruyó el origen.")
		return
	if not SESSION_SERVICE.consumir_retorno(flags, "bosque").is_empty():
		_fail("El mismo retorno se consumió dos veces.")
		return

	# Saltus: los datos propios del destino sobreviven en el contrato compartido.
	flags["expedicion_saltus_estado"] = {
		"activa": true,
		"origen_tipo": "reino:froslia",
		"origen_posicion": {"x": 120.0, "y": 80.0},
		"checkpoint_posicion": {"x": 1536.0, "y": 424.0},
		"impulso_aereo": true
	}
	var saltus := SESSION_SERVICE.sincronizar_desde_legado(flags, "saltus", "saltus")
	if not bool(saltus.get("impulso_aereo", false)) or not (saltus.get("checkpoint_posicion", {}) is Dictionary):
		_fail("La migración Saltus perdió checkpoint o habilidad.")
		return
	SESSION_SERVICE.marcar_salida(flags, saltus, false)
	var saltus_pausada := SESSION_SERVICE.obtener_sesion(flags, "saltus", "saltus")
	if str(saltus_pausada.get("estado_ciclo", "")) != "pausada":
		_fail("Saltus no usa el estado común de pausa.")
		return

	# Abismo: semilla, ruta, sala y recompensas quedan en el espejo histórico.
	var ruta := [{"id": "entrada", "tipo": "entrada", "resuelta": true}, {"id": "jefe", "tipo": "jefe", "resuelta": false}]
	flags["expedicion_abismo_estado"] = {
		"activa": true,
		"semilla": 24680,
		"sala_actual": "jefe",
		"salas_visitadas": ["entrada", "jefe"],
		"ruta": ruta,
		"fragmentos": 17,
		"mejoras": ["manto"]
	}
	var abismo := SESSION_SERVICE.sincronizar_desde_legado(flags, "abismo", "abismo")
	if int(abismo.get("semilla", 0)) != 24680 or str(abismo.get("sala_actual", "")) != "jefe":
		_fail("La migración Abismo perdió el estado de la partida.")
		return
	var abismo_ruta: Array = abismo.get("ruta", [])
	if abismo_ruta.size() != 2 or int(abismo.get("fragmentos", 0)) != 17:
		_fail("La migración Abismo perdió ruta o recompensas.")
		return
	if not flags.has("expediciones_sesiones_v1"):
		_fail("No se creó el índice compartido de sesiones.")
		return
	if not flags.has("expedicion_sesion_actual_v1"):
		_fail("No se identificó la sesión activa más reciente.")
		return

	# Los proveedores de debug pueden sobrevivir en el registro después de que
	# ZoneManager descargue su escena. El snapshot debe descartar referencias muertas.
	var debug := get_node_or_null("/root/GarliaDebug")
	if not is_instance_valid(debug):
		_fail("No se pudo localizar GarliaDebug para comprobar proveedores liberados.")
		return
	var proveedor_listado := Node.new()
	debug.call("registrar_proveedor", "expedition_contract_stale", "Contrato", proveedor_listado)
	proveedor_listado.free()
	var proveedores_variant: Variant = debug.call("obtener_proveedores")
	if not proveedores_variant is Array:
		_fail("GarliaDebug no devolvió el catálogo de proveedores.")
		return
	for proveedor_variant in proveedores_variant as Array:
		if proveedor_variant is Dictionary and str((proveedor_variant as Dictionary).get("id", "")) == "expedition_contract_stale":
			_fail("GarliaDebug conservó un proveedor cuyo nodo ya fue liberado.")
			return

	var render_manager_stale := Node.new()
	debug.call("registrar_proveedor", "render_manager", "Render Manager", render_manager_stale)
	render_manager_stale.free()
	var rendimiento_variant: Variant = debug.call("obtener_rendimiento")
	if not rendimiento_variant is Dictionary:
		_fail("El snapshot de rendimiento no devolvió un diccionario.")
		return
	var rendimiento: Dictionary = rendimiento_variant as Dictionary
	if not (rendimiento.get("render_manager", {}) is Dictionary) or not (rendimiento.get("render_manager", {}) as Dictionary).is_empty():
		_fail("El snapshot intentó leer un render manager liberado.")
		return

	print("ExpeditionSessionContract: PASS")
	get_tree().quit(0)


func _fail(message: String) -> void:
	push_error("ExpeditionSessionContract: FAIL: " + message)
	get_tree().quit(1)
