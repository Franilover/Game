extends Node

const SESSION_SERVICE := preload("res://scripts/world/expeditions/expedition_session_service.gd")
const REPORT_SERVICE := preload("res://scripts/world/expeditions/expedition_report_service.gd")
const ZONE_MANAGER_SCRIPT := preload("res://scripts/world/zone_manager.gd")
const GUILD_PANEL_SCRIPT := preload("res://scripts/world/kingdoms/expedition_guild_panel.gd")
const BUILDING_SERVICE_UI_SCRIPT := preload("res://scripts/ui/services/building_service_ui.gd")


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
	var mision_prueba := {
		"id": "contrato",
		"nombre": "Reconocimiento del bosque",
		"estado": "activa",
		"objetivos": [
			{"id": "descubrir_bioma", "descripcion": "Descubrir un bioma", "progreso": 1, "cantidad_requerida": 2, "completado": false},
			{"id": "avistar_criatura", "descripcion": "Avistar una criatura", "progreso": 1, "cantidad_requerida": 1, "completado": true}
		]
	}
	var informe_prueba := REPORT_SERVICE.crear_informe({
		"id": "primera_expedicion",
		"destino_id": "bosque",
		"tipo_zona": "expedicion:bosque",
		"objetivo_id": "mision:contrato",
		"estado_ciclo": "en_curso",
		"fecha_inicio_unix": 100,
		"cantidad_reanudaciones": 0,
		"carga_preparada": [{"item_id": "herramienta", "cantidad": 2}],
		"hitos": [{"id": "ruta:borde"}],
		"hallazgos": [{"tipo": "bioma", "id": "bosque"}],
		"datos_ruta": {}
	}, mision_prueba)
	var mision_informe: Dictionary = informe_prueba.get("mision", {})
	if str(informe_prueba.get("mision_id", "")) != "contrato" or str(mision_informe.get("nombre", "")) != "Reconocimiento del bosque":
		_fail("El informe no vinculó la misión seleccionada.")
		return
	var objetivos_informe: Array = mision_informe.get("objetivos", [])
	if objetivos_informe.size() != 2 or int((objetivos_informe[0] as Dictionary).get("progreso", 0)) != 1:
		_fail("El informe no conservó el progreso exacto de los objetivos.")
		return
	var resumen := {"destino_id": "bosque", "hitos": ["ruta:borde"], "informe": informe_prueba}
	SESSION_SERVICE.marcar_salida(flags, bosque_actual, false, resumen, 999)
	var pausada := SESSION_SERVICE.obtener_sesion(flags, "bosque", "primera_expedicion")
	if bool(pausada.get("activa", true)) or str(pausada.get("estado_ciclo", "")) != "pausada":
		_fail("La salida no convirtió el ciclo en una pausa.")
		return
	if not bool(pausada.get("retorno_pendiente", false)):
		_fail("La salida no registró el retorno pendiente.")
		return
	var informe_guardado_variant: Variant = (pausada.get("resumen_final", {}) as Dictionary).get("informe", {})
	if not informe_guardado_variant is Dictionary:
		_fail("La salida no guardó el informe de expedición.")
		return
	var informe_guardado: Dictionary = informe_guardado_variant as Dictionary
	if str(informe_guardado.get("estado_ciclo", "")) != "pausada" or int(informe_guardado.get("fecha_cierre_unix", 0)) != 999:
		_fail("El informe no registró el estado y la fecha reales de retorno.")
		return
	var detalle_informe := GUILD_PANEL_SCRIPT.formatear_detalle_expedicion("bosque", {
		"estado_ciclo": "pausada",
		"objetivo_id": "mision:contrato",
		"hitos": [{"id": "ruta:borde"}],
		"hallazgos": [{"tipo": "bioma", "id": "bosque"}],
		"informe": informe_guardado
	})
	if not detalle_informe.contains("Misión: Reconocimiento del bosque · Activa") or not detalle_informe.contains("Objetivos de misión: 1/2"):
		_fail("El Gremio no presenta el estado y progreso de la misión en el informe.")
		return
	var informes_flags := {
		"expediciones_sesiones_v1": {
			"bosque:primera_expedicion": {
				"id": "primera_expedicion",
				"destino_id": "bosque",
				"resumen_final": {"informe": informe_guardado}
			},
			"abismo:segunda_expedicion": {
				"id": "segunda_expedicion",
				"destino_id": "abismo",
				"resumen_final": {"informe": {
					"version": 1,
					"expedicion_id": "segunda_expedicion",
					"destino_id": "abismo",
					"estado_ciclo": "completada",
					"fecha_inicio_unix": 1000,
					"fecha_cierre_unix": 1200,
					"cantidad_reanudaciones": 0,
					"hallazgos": [{"tipo": "sala", "id": "guardian"}],
					"hitos": [],
					"mision": {}
				}}
			}
		},
		"expedicion_estado": {
			"id": "primera_expedicion",
			"destino_id": "bosque",
			"resumen_final": {"informe": informe_guardado}
		}
	}
	var informes_biblioteca := REPORT_SERVICE.obtener_informes(informes_flags)
	if informes_biblioteca.size() != 2:
		_fail("La Biblioteca duplicó informes al combinar el índice común y el espejo legado.")
		return
	if str(informes_biblioteca[0].get("expedicion_id", "")) != "segunda_expedicion":
		_fail("La Biblioteca no ordenó los informes por fecha de cierre.")
		return
	var resumen_biblioteca := REPORT_SERVICE.formatear_resumen_biblioteca(informes_biblioteca[1])
	if not resumen_biblioteca.contains("Reconocimiento del bosque") or not resumen_biblioteca.contains("Objetivos: 1/2") or not resumen_biblioteca.contains("Hallazgos: 1"):
		_fail("La Biblioteca no resumió misión, objetivos y hallazgos del informe.")
		return

	var flags_originales_biblioteca: Dictionary = GameState.world_state.flags.duplicate(true)
	GameState.world_state.flags = informes_flags.duplicate(true)
	var biblioteca := BUILDING_SERVICE_UI_SCRIPT.new() as CanvasLayer
	biblioteca.set("_seccion_biblioteca", "expediciones")
	add_child(biblioteca)
	biblioteca.call("configurar", "biblioteca", null, null)
	for _frame in range(4):
		await get_tree().process_frame
	var textos_biblioteca: Array[String] = []
	for nodo in biblioteca.find_children("*", "Label", true, false):
		textos_biblioteca.append((nodo as Label).text)
	var texto_biblioteca := "\n".join(textos_biblioteca)
	if not texto_biblioteca.contains("Expediciones") or not texto_biblioteca.contains("Reconocimiento del bosque") or not texto_biblioteca.contains("Objetivos: 1/2"):
		_fail("La Biblioteca no presenta los informes históricos con el progreso de misión.")
		return
	biblioteca.queue_free()
	await get_tree().process_frame
	GameState.world_state.flags = flags_originales_biblioteca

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
	var abismo_reanudado := ZONE_MANAGER_SCRIPT.preparar_metadatos_reanudacion_abismo(
		{"fecha_inicio_unix": 123, "cantidad_reanudaciones": 2},
		{"estado_ciclo": "pausada", "fecha_inicio_unix": 123, "cantidad_reanudaciones": 2},
		true,
		999
	)
	if int(abismo_reanudado.get("fecha_inicio_unix", 0)) != 123 or int(abismo_reanudado.get("cantidad_reanudaciones", 0)) != 3:
		_fail("Abismo no conservó la fecha y sumó una reanudación al continuar una sesión pausada.")
		return
	var abismo_legacy := ZONE_MANAGER_SCRIPT.preparar_metadatos_reanudacion_abismo(
		{"fecha_inicio_unix": 0, "cantidad_reanudaciones": 4},
		{"estado_ciclo": "pausada", "fecha_inicio_unix": 0, "cantidad_reanudaciones": 4},
		true,
		999
	)
	if int(abismo_legacy.get("fecha_inicio_unix", 0)) != 999 or int(abismo_legacy.get("cantidad_reanudaciones", 0)) != 5:
		_fail("Abismo no reparó la fecha antigua vacía o perdió el contador de reanudaciones.")
		return
	var abismo_nuevo := ZONE_MANAGER_SCRIPT.preparar_metadatos_reanudacion_abismo(
		{"fecha_inicio_unix": 123, "cantidad_reanudaciones": 8},
		{"estado_ciclo": "completada"},
		false,
		999
	)
	if int(abismo_nuevo.get("fecha_inicio_unix", 0)) != 999 or int(abismo_nuevo.get("cantidad_reanudaciones", -1)) != 0:
		_fail("Una nueva expedición Abismo heredó la fecha o el contador de la partida anterior.")
		return

	var detalle_abismo := GUILD_PANEL_SCRIPT.formatear_detalle_expedicion("abismo", {
		"estado_ciclo": "pausada",
		"fecha_inicio_unix": 123,
		"cantidad_reanudaciones": 3,
		"objetivo_id": "mision:contrato",
		"hitos": [{"id": "abismo:sala:entrada"}],
		"datos_ruta": {
			"sala_actual": "jefe",
			"salas_visitadas": ["entrada", "jefe"],
			"salas_totales": 5,
			"salas_resueltas": 2,
			"fragmentos": 17,
			"mejoras": ["manto", "eco"]
		}
	})
	if not detalle_abismo.contains("Salas resueltas: 2/5") or not detalle_abismo.contains("Reanudaciones: 3") or not detalle_abismo.contains("Manto, Eco"):
		_fail("La ficha del Gremio no muestra correctamente el progreso detallado de Abismo.")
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
