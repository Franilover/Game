extends Node

const ADMIN_SCRIPT: Script = preload("res://scripts/ui/admin/admin_inventory.gd")
const RELATIONSHIPS_SCRIPT: Script = preload("res://scripts/ui/inventory/relationships.gd")
const OMNISIA_ID := "c32fb9f8-a9bf-4fbf-ad91-3aa851c96c5a"
const ROSTER: Array[Dictionary] = [
	{"id": "ui-omnisia-cris", "nombre": "Cris", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-dorian", "nombre": "Dorian", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-james", "nombre": "James", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-logan", "nombre": "Logan", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-tori", "nombre": "Tori", "reino_game_id": OMNISIA_ID}
]

var _failed := false
var _personajes_originales: Array[Dictionary] = []
var _reinos_originales: Array[Dictionary] = []
var _mundo_original: Dictionary = {}


func _ready() -> void:
	_personajes_originales = WorldData._personajes_game.duplicate(true)
	_reinos_originales = WorldData._reinos_game.duplicate(true)
	_mundo_original = WorldData.mundo.duplicate(true)
	WorldData._personajes_game = []
	WorldData._reinos_game = []
	WorldData.mundo["personajes_game"] = []

	var relaciones := RELATIONSHIPS_SCRIPT.new() as Control
	add_child(relaciones)

	var admin := ADMIN_SCRIPT.new() as Control
	add_child(admin)
	admin.visible = true
	admin.call("_cambiar_modo", "aldeanos")
	await get_tree().process_frame

	# Simular la llegada del snapshot después de abrir ambas interfaces.
	WorldData._personajes_game = ROSTER.duplicate(true)
	# Omnisia no tiene habitantes declarados en propiedades; Relaciones debe
	# resolver los sprites existentes por reino + nombre sin depender de ese bloque.
	WorldData._reinos_game = [{
		"id": OMNISIA_ID,
		"clave": "omnisia",
		"propiedades": {}
	}]
	WorldData.mundo["personajes_game"] = ROSTER.duplicate(true)
	WorldData.mundo_actualizado.emit()
	await get_tree().process_frame

	_expect(relaciones.call("_cargar_sprite_mapa", "", "Cris", true) is Texture2D, "Relaciones debe resolver el sprite corporal existente de Cris aunque Omnisia no publique propiedades.habitantes.")
	_expect(relaciones.call("_cargar_sprite_mapa", "", "Logan", true) is Texture2D, "Relaciones debe resolver el sprite corporal existente de Logan aunque Omnisia no publique propiedades.habitantes.")

	var seccion_admin := admin.find_child("Kingdom_omnisia", true, false) as Control
	_expect(seccion_admin != null, "Admin > Aldeanos debe crear la sección Omnisia al llegar el catálogo remoto.")
	if seccion_admin != null:
		var grid_admin := seccion_admin.find_child("KingdomCharacterGrid", true, false) as GridContainer
		_expect(grid_admin != null, "Admin > Aldeanos debe crear la cuadrícula de Omnisia.")
		if grid_admin != null:
			_expect(grid_admin.get_child_count() == 5, "Admin > Aldeanos debe mostrar los cinco habitantes de Omnisia.")

	var seccion_relaciones := relaciones.find_child("Kingdom_omnisia", true, false) as Control
	_expect(seccion_relaciones != null, "Relaciones debe crear la sección Omnisia al llegar el catálogo remoto.")
	if seccion_relaciones != null:
		var grid_relaciones := seccion_relaciones.find_child("KingdomCharacterGrid", true, false) as GridContainer
		_expect(grid_relaciones != null, "Relaciones debe crear la cuadrícula de Omnisia.")
		if grid_relaciones != null:
			_expect(grid_relaciones.get_child_count() == 5, "Relaciones debe mostrar los cinco habitantes de Omnisia.")
			for nombre in ["Cris", "Logan"]:
				var tarjeta: Button = null
				for tarjeta_variant in grid_relaciones.get_children():
					if tarjeta_variant is Button:
						var etiqueta_nombre := (tarjeta_variant as Button).find_child("Label", true, false) as Label
						if etiqueta_nombre != null and etiqueta_nombre.text == nombre:
							tarjeta = tarjeta_variant as Button
							break
				_expect(tarjeta != null, "Relaciones debe crear tarjeta para " + nombre + ".")
				if tarjeta != null:
					_expect(tarjeta.get_node_or_null("TextureRect") != null, "La tarjeta de " + nombre + " debe mostrar su sprite, no iniciales.")

	admin.queue_free()
	relaciones.queue_free()
	WorldData._personajes_game = _personajes_originales
	WorldData._reinos_game = _reinos_originales
	WorldData.mundo = _mundo_original
	if _failed:
		get_tree().quit(1)
		return
	print("OmnisiaRosterUIContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("OmnisiaRosterUIContract: " + message)
