extends Node

const BuildingServiceUIScript = preload("res://scripts/ui/services/building_service_ui.gd")

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var identidad := "especie_diario_ui_contract"
	GameState.discovery_state.registrar_hallazgo("criatura", identidad, Vector2i(12, -4), "avistamiento", "expedicion:bosque")
	GameState._sincronizar_descubrimientos()

	var interfaz := BuildingServiceUIScript.new() as BuildingServiceUI
	interfaz.set("_seccion_biblioteca", "diario")
	add_child(interfaz)
	interfaz.call("configurar", "biblioteca", null, null)
	for _frame in range(4):
		await get_tree().process_frame

	var textos: Array[String] = []
	for nodo in interfaz.find_children("*", "Label", true, false):
		var etiqueta := nodo as Label
		textos.append(etiqueta.text)
	var combinado := "\n".join(textos)
	if not combinado.contains("Diario de campo"):
		push_error("LibraryFieldJournalContract: FAIL: no se mostró la sección del diario.")
		get_tree().quit(1)
		return
	if not combinado.contains(identidad):
		push_error("LibraryFieldJournalContract: FAIL: no se mostró el hallazgo persistido.")
		get_tree().quit(1)
		return
	if not combinado.contains("expedicion:bosque") or not combinado.contains("12, -4"):
		push_error("LibraryFieldJournalContract: FAIL: se perdió zona o coordenadas del hallazgo.")
		get_tree().quit(1)
		return
	if not combinado.contains("Evidencia: avistamiento"):
		push_error("LibraryFieldJournalContract: FAIL: no se mostró el origen de la evidencia.")
		get_tree().quit(1)
		return

	interfaz.queue_free()
	await get_tree().process_frame
	print("LibraryFieldJournalContract: PASS — Biblioteca muestra procedencia y ubicación")
	get_tree().quit(0)