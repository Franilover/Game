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

	var datos := estado.to_dictionary()
	var restaurado := DiscoveryStateScript.new() as DiscoveryState
	restaurado.from_dictionary(datos)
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
