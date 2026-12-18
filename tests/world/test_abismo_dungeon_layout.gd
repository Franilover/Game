extends SceneTree

const LayoutScript = preload("res://scripts/world/expeditions/abismo_dungeon_layout.gd")
const RoomScript = preload("res://scripts/world/expeditions/abismo_room_placement.gd")
const TEMPLATE_PATH := "res://resources/expeditions/abismo_layout_template.tres"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = []
	var entry = RoomScript.new()
	entry.room_id = &"entrada"
	entry.room_type = "entrada"
	entry.position = Vector2(0.0, 0.0)
	entry.connections = PackedStringArray(["combate"])

	var combat = RoomScript.new()
	combat.room_id = &"combate"
	combat.room_type = "combate"
	combat.position = Vector2(640.0, 0.0)
	combat.connections = PackedStringArray(["extraccion"])

	var extraction = RoomScript.new()
	extraction.room_id = &"extraccion"
	extraction.room_type = "extraccion"
	extraction.position = Vector2(1280.0, 0.0)

	var layout = LayoutScript.new()
	layout.layout_id = &"test_layout"
	layout.rooms.append(entry)
	layout.rooms.append(combat)
	layout.rooms.append(extraction)

	if not layout.get_validation_errors().is_empty():
		errors.append("Un diseño lineal válido debe superar la validación.")

	combat.connections = PackedStringArray(["sala_inexistente"])
	if layout.get_validation_errors().is_empty():
		errors.append("Una conexión hacia una sala inexistente debe detectarse.")

	combat.connections = PackedStringArray()
	if not _contiene_error(layout.get_validation_errors(), "alcanzable"):
		errors.append("La validación debe detectar una extracción sin ruta.")

	combat.connections = PackedStringArray(["extraccion"])
	extraction.room_id = &"combate"
	if not _contiene_error(layout.get_validation_errors(), "duplicado"):
		errors.append("La validación debe detectar IDs duplicados.")

	var template := load(TEMPLATE_PATH) as AbismoDungeonLayout
	if template == null:
		errors.append("No se pudo cargar el recurso de diseño de ejemplo.")
	elif not template.get_validation_errors().is_empty():
		errors.append("El recurso de ejemplo debe ser un diseño válido.")

	if not errors.is_empty():
		for error in errors:
			push_error("AbismoDungeonLayout: " + error)
		quit(1)
		return

	print("AbismoDungeonLayout: PASS")
	quit(0)


func _contiene_error(messages: PackedStringArray, fragment: String) -> bool:
	for message in messages:
		if message.to_lower().contains(fragment.to_lower()):
			return true
	return false
