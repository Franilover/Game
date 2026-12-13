extends Node

const ADMIN_SCRIPT: Script = preload("res://scripts/ui/admin/admin_inventory.gd")
const RELATIONSHIPS_SCRIPT: Script = preload("res://scripts/ui/inventory/relationships.gd")
const OMNISIA_ID := "c32fb9f8-a9bf-4fbf-ad91-3aa851c96c5a"
const AHIBA_ID := "b4805188-2ddf-4c62-9709-c6e23280e3c3"
const ROSTER: Array[Dictionary] = [
	{"id": "ui-omnisia-cris", "nombre": "Cris", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-dorian", "nombre": "Dorian", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-james", "nombre": "James", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-logan", "nombre": "Logan", "reino_game_id": OMNISIA_ID},
	{"id": "ui-omnisia-tori", "nombre": "Tori", "reino_game_id": OMNISIA_ID},
	{"id": "8e1cb48c-71c6-4c2e-a5cf-e8dbe575de04", "nombre": "Elisa", "reino_game_id": AHIBA_ID, "reino_clave": "ahiba"},
	{"id": "0f16ca7a-ba54-41a8-bc00-008a3a5e32f8", "nombre": "Milo", "reino_game_id": AHIBA_ID, "reino_clave": "ahiba"},
	{"id": "27762456-68cd-4be2-a26d-564395b9598a", "nombre": "Tomas", "reino_game_id": AHIBA_ID, "reino_clave": "ahiba"},
	{"id": "11c762a6-f09c-4970-a1b2-1a2d796707e2", "nombre": "Young", "reino_game_id": AHIBA_ID, "reino_clave": "ahiba"}
]

var _failed := false
var _personajes_originales: Array[Dictionary] = []
var _reinos_originales: Array[Dictionary] = []
var _mundo_original: Dictionary = {}
var _conocidos_original: Dictionary = {}


func _ready() -> void:
	_personajes_originales = WorldData._personajes_game.duplicate(true)
	_reinos_originales = WorldData._reinos_game.duplicate(true)
	_mundo_original = WorldData.mundo.duplicate(true)
	var conocidos_variant: Variant = GameState.world_state.flags.get("personajes_conocidos", {})
	_conocidos_original = (conocidos_variant as Dictionary).duplicate(true) if conocidos_variant is Dictionary else {}
	GameState.world_state.flags["personajes_conocidos"] = {}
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
	_expect(relaciones.call("_cargar_sprite_mapa", "Elisa", "Elisa", true) is Texture2D, "Relaciones debe resolver el sprite corporal de Elisa desde Ahiba/Personajes.")
	_expect(relaciones.call("_cargar_retrato_cara", "Milo", "Milo", "ahiba") is Texture2D, "Relaciones debe resolver el retrato de Milo desde Ahiba/Personajes/heads.")

	var seccion_admin := admin.find_child("Kingdom_omnisia", true, false) as Control
	_expect(seccion_admin != null, "Admin > Aldeanos debe crear la sección Omnisia al llegar el catálogo remoto.")
	if seccion_admin != null:
		var grid_admin := seccion_admin.find_child("KingdomCharacterGrid", true, false) as GridContainer
		_expect(grid_admin != null, "Admin > Aldeanos debe crear la cuadrícula de Omnisia.")
		if grid_admin != null:
			_expect(grid_admin.get_child_count() == 5, "Admin > Aldeanos debe mostrar los cinco habitantes de Omnisia.")

	var seccion_ahiba := relaciones.find_child("Kingdom_ahiba", true, false) as Control
	_expect(seccion_ahiba != null, "Relaciones debe crear la sección Ahiba aunque el reino no esté activo.")
	if seccion_ahiba != null:
		var grid_ahiba := seccion_ahiba.find_child("KingdomCharacterGrid", true, false) as GridContainer
		_expect(grid_ahiba != null, "Relaciones debe crear la cuadrícula de Ahiba.")
		if grid_ahiba != null:
			_expect(grid_ahiba.get_child_count() == 4, "Relaciones debe mostrar los cuatro habitantes de Ahiba.")
			for nombre in ["Elisa", "Milo", "Tomas", "Young"]:
				var tarjeta_ahiba: Button = null
				for tarjeta_variant in grid_ahiba.get_children():
					if tarjeta_variant is Button and str((tarjeta_variant as Button).get_meta("personaje_nombre", "")) == nombre:
						tarjeta_ahiba = tarjeta_variant as Button
						break
				_expect(tarjeta_ahiba != null, "Relaciones debe crear tarjeta para " + nombre + ".")
				if tarjeta_ahiba != null:
					var retrato_ahiba := tarjeta_ahiba.get_node_or_null("CharacterPortraitTexture") as TextureRect
					_expect(retrato_ahiba != null, "La tarjeta de " + nombre + " debe mostrar su Head, no iniciales.")
					if retrato_ahiba != null:
						_expect(retrato_ahiba.modulate == Color.BLACK, "El Head de " + nombre + " debe verse como silueta antes de conocerlo.")
					var etiqueta_nombre := tarjeta_ahiba.get_node_or_null("NameButtonSurface/NameMargin/CharacterNameLabel") as Label
					_expect(etiqueta_nombre == null or etiqueta_nombre.text == "?", "El nombre de " + nombre + " debe permanecer oculto antes de hablar.")

			var elisa_id := "8e1cb48c-71c6-4c2e-a5cf-e8dbe575de04"
			_expect(GameState.registrar_personaje_conocido(elisa_id), "Hablar con Elisa debe registrar su descubrimiento.")
			await get_tree().process_frame
			seccion_ahiba = relaciones.find_child("Kingdom_ahiba", true, false) as Control
			grid_ahiba = seccion_ahiba.find_child("KingdomCharacterGrid", true, false) as GridContainer
			var tarjeta_elisa := grid_ahiba.get_child(0) as Button
			for tarjeta_variant in grid_ahiba.get_children():
				if tarjeta_variant is Button and str((tarjeta_variant as Button).get_meta("personaje_nombre", "")) == "Elisa":
					tarjeta_elisa = tarjeta_variant as Button
					break
			var retrato_elisa := tarjeta_elisa.get_node_or_null("CharacterPortraitTexture") as TextureRect
			_expect(retrato_elisa != null and retrato_elisa.modulate == Color.WHITE, "Al conocer a Elisa se debe revelar su Head original.")
			var nombre_elisa := tarjeta_elisa.get_node_or_null("NameButtonSurface/NameMargin/CharacterNameLabel") as Label
			_expect(nombre_elisa != null and nombre_elisa.text == "Elisa", "Al conocer a Elisa se debe revelar su nombre.")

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
					if tarjeta_variant is Button and str((tarjeta_variant as Button).get_meta("personaje_nombre", "")) == nombre:
						tarjeta = tarjeta_variant as Button
						break
				_expect(tarjeta != null, "Relaciones debe crear tarjeta para " + nombre + ".")
				if tarjeta != null:
					_expect(tarjeta.get_node_or_null("CharacterPortraitTexture") != null, "La tarjeta de " + nombre + " debe mostrar su sprite, no iniciales.")

	admin.queue_free()
	relaciones.queue_free()
	WorldData._personajes_game = _personajes_originales
	WorldData._reinos_game = _reinos_originales
	WorldData.mundo = _mundo_original
	GameState.world_state.flags["personajes_conocidos"] = _conocidos_original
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
