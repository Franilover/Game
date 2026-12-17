extends Node

const DiscoveryStateScript = preload("res://scripts/state/discovery_state.gd")
const ExplorationControllerScript = preload("res://scripts/gameplay/player/player_exploration_controller.gd")


class FakeWorldContext extends Node:

	func get_bioma_at(_tile: Vector2i) -> Dictionary:
		return {"id": "bioma_prueba"}

	func get_ecosistema_at(_tile: Vector2i) -> Dictionary:
		return {"id": "ecosistema_prueba"}

	func get_habitats_at(_tile: Vector2i) -> Array:
		return [{"id": "habitat_prueba", "criaturas": [{"id": "especie_potencial"}]}]

	func get_criaturas_at(_tile: Vector2i) -> Array:
		return [{"id": "especie_potencial"}]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var errores: Array[String] = []
	var estado := DiscoveryStateScript.new() as DiscoveryState

	if estado.registrar_avistamiento_criatura("especie_observada", Vector2i(4, 7), "expedicion:bosque") != true:
		errores.append("El primer avistamiento válido no se registró.")
	if estado.registrar_avistamiento_criatura("especie_observada", Vector2i(4, 7)) != false:
		errores.append("Un avistamiento repetido volvió a desbloquear la especie.")
	if not estado.creatures.has("especie_observada"):
		errores.append("El avistamiento no habilitó la entrada de enciclopedia.")
	if estado.creatures.has("especie_potencial"):
		errores.append("La distribución potencial se convirtió en descubrimiento.")

	if estado.registrar_estudio_criatura("especie_sin_avistar", "muestra") != false:
		errores.append("Se permitió estudiar una especie que nunca fue observada.")
	if estado.registrar_estudio_criatura("especie_observada", "huella") != true:
		errores.append("No se pudo estudiar una especie previamente avistada.")
	if estado.registrar_estudio_criatura("especie_observada", "huella") != false:
		errores.append("El mismo estudio se registró más de una vez.")

	# La representación compacta se conserva entre serializaciones y sólo
	# se invalida al descubrir una celda nueva.
	if not estado.explorar(Vector2i(4, 7)):
		errores.append("No se pudo registrar una celda explorada.")
	var mapa_compacto: Variant = estado.serializar_terreno_explorado_compacto()
	if not mapa_compacto is PackedInt32Array or (mapa_compacto as PackedInt32Array).size() != 2:
		errores.append("El mapa explorado no se codificó como pares compactos.")
	if estado._explored_tiles_compact_cache_dirty:
		errores.append("La caché compacta no quedó preparada tras serializar.")
	estado.serializar_terreno_explorado_compacto()
	if estado._explored_tiles_compact_cache_dirty:
		errores.append("Una serialización repetida invalidó innecesariamente la caché.")
	if not estado.explorar(Vector2i(-3, 8)):
		errores.append("No se pudo añadir otra celda al mapa explorado.")
	if estado._explored_tiles_compact_cache_dirty:
		errores.append("Una celda nueva invalidó una caché que podía actualizarse incrementalmente.")
	var mapa_actualizado: Variant = estado.serializar_terreno_explorado_compacto()
	if not mapa_actualizado is PackedInt32Array or (mapa_actualizado as PackedInt32Array).size() != 4:
		errores.append("La caché no incluyó las celdas recién descubiertas.")
	elif (mapa_actualizado as PackedInt32Array)[2] != -3 or (mapa_actualizado as PackedInt32Array)[3] != 8:
		errores.append("La actualización incremental alteró las coordenadas nuevas.")

	var datos := estado.to_dictionary()
	var restaurado := DiscoveryStateScript.new() as DiscoveryState
	restaurado.from_dictionary(datos)
	if restaurado._explored_tiles_compact_cache_dirty or not restaurado._explored_tiles_compact_cache_valido:
		errores.append("La carga no reutilizó la representación compacta del mapa.")
	if not restaurado.explorar(Vector2i(12, -5)):
		errores.append("La caché restaurada no aceptó una nueva celda.")
	if restaurado._explored_tiles_compact_cache_dirty:
		errores.append("La caché restaurada se invalidó al añadir una celda.")
	var mapa_restaurado: Variant = restaurado.serializar_terreno_explorado_compacto()
	if not mapa_restaurado is PackedInt32Array or (mapa_restaurado as PackedInt32Array).size() != 6:
		errores.append("El mapa no conservó su caché compacta tras cargar y explorar.")
	if not restaurado.creatures.has("especie_observada"):
		errores.append("El avistamiento no sobrevivió al roundtrip del save.")
	if not restaurado.creature_observations.get("especie_observada", {}).get("estudiada", false):
		errores.append("El estado de estudio no sobrevivió al roundtrip.")
	if not restaurado.field_journal.has("criatura:especie_observada"):
		errores.append("El diario de campo no conservó la procedencia del hallazgo.")
	var hallazgo_variant: Variant = restaurado.field_journal.get("criatura:especie_observada", {})
	if not hallazgo_variant is Dictionary or str((hallazgo_variant as Dictionary).get("zona_tipo", "")) != "expedicion:bosque":
		errores.append("El diario no conservó la zona donde se obtuvo el primer avistamiento.")
	if not restaurado.field_journal.has("estudio_criatura:especie_observada"):
		errores.append("El diario de campo no conservó la evidencia del estudio.")

	var contexto := FakeWorldContext.new()
	var controlador := ExplorationControllerScript.new() as PlayerExplorationController
	var descubrimiento := controlador.obtener_descubrimiento(contexto, Vector2i(1, 2))
	if descubrimiento.has("criaturas"):
		errores.append("ExplorationController todavía devuelve especies potenciales como descubrimientos.")
	if (descubrimiento.get("habitats", []) as Array).is_empty():
		errores.append("La exploración dejó de identificar hábitats.")
	contexto.free()

	if not errores.is_empty():
		for error in errores:
			push_error("DiscoveryStateContract: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DiscoveryStateContract: PASS")
	get_tree().quit(0)
