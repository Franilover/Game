extends Node

const OMNISIA_REINO_GAME_ID := "c32fb9f8-a9bf-4fbf-ad91-3aa851c96c5a"
const PERSONAJES_OMNISIA: Array[Dictionary] = [
	{"id": "test-omnisia-cris", "nombre": "Cris", "reino_game_id": OMNISIA_REINO_GAME_ID, "rutinas": []},
	{"id": "test-omnisia-dorian", "nombre": "Dorian", "reino_game_id": OMNISIA_REINO_GAME_ID, "rutinas": []},
	{"id": "test-omnisia-james", "nombre": "James", "reino_game_id": OMNISIA_REINO_GAME_ID, "rutinas": []},
	{"id": "test-omnisia-tori", "nombre": "Tori", "reino_game_id": OMNISIA_REINO_GAME_ID, "rutinas": []}
]

var _fallo := false
var _senal_recibida := false


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	if not WorldData.cargado or WorldData.mundo.is_empty():
		_fallar("WorldData debe tener un snapshot local antes de probar la sincronización.")
		_finalizar()
		return

	var snapshot := WorldData.mundo.duplicate(true)
	snapshot["personajes_game"] = PERSONAJES_OMNISIA.duplicate(true)
	snapshot["reinos_game"] = [
		{"id": OMNISIA_REINO_GAME_ID, "clave": "omnisia", "activo": true}
	]
	snapshot["marca_test_roster"] = true

	WorldData.mundo_actualizado.connect(_al_mundo_actualizado)
	WorldData._mundo_bloqueado = true
	WorldData._al_mundo_remoto(snapshot)

	var personajes := WorldData.obtener_personajes_game()
	_comprobar(personajes.size() == 4, "El catálogo remoto debe sincronizar los cuatro habitantes aunque el mundo esté bloqueado.")
	_comprobar(_senal_recibida, "La interfaz debe recibir mundo_actualizado cuando cambia el roster.")
	_comprobar(WorldData._mundo_pendiente.has("marca_test_roster"), "El snapshot completo debe quedar pendiente para la próxima sesión.")

	var nombres: Dictionary = {}
	for personaje in personajes:
		nombres[str(personaje.get("nombre", ""))] = true
	for nombre in ["Cris", "Dorian", "James", "Tori"]:
		_comprobar(nombres.has(nombre), "Falta el personaje " + nombre + " en el catálogo sincronizado.")

	# Reproduce un índice parcial cuyo snapshot remoto ya tiene la misma firma:
	# la reconciliación debe reparar el roster antes del retorno por firma.
	WorldData._firma_actual = WorldData._calcular_firma(snapshot)
	WorldData._personajes_game.clear()
	_senal_recibida = false
	WorldData._al_mundo_remoto(snapshot)
	_comprobar(
		WorldData.obtener_personajes_game().size() == 4,
		"Un snapshot con firma idéntica debe reconstruir un catálogo parcial."
	)
	_comprobar(
		_senal_recibida,
		"La reparación del catálogo parcial debe notificar a Admin y Relaciones."
	)

	if WorldData.mundo_actualizado.is_connected(_al_mundo_actualizado):
		WorldData.mundo_actualizado.disconnect(_al_mundo_actualizado)
	WorldData._mundo_bloqueado = false
	WorldData._mundo_pendiente.clear()
	_finalizar()


func _al_mundo_actualizado() -> void:
	_senal_recibida = true


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		return
	_fallar(mensaje)


func _fallar(mensaje: String) -> void:
	_fallo = true
	push_error("OmnisiaCharacterRosterContract: " + mensaje)


func _finalizar() -> void:
	if _fallo:
		get_tree().quit(1)
		return
	print("OmnisiaCharacterRosterContract: PASS")
	get_tree().quit(0)
