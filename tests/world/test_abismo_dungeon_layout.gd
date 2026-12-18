extends SceneTree

const LayoutScript = preload("res://scripts/world/expeditions/abismo_dungeon_layout.gd")
const RoomScript = preload("res://scripts/world/expeditions/abismo_room_placement.gd")
const TEMPLATE_PATH := "res://resources/expeditions/abismo_layout_template.tres"
const WORKBENCH_SCENE_PATH := "res://scenes/dev/abismo_dungeon_workbench.tscn"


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

	var workbench_scene := load(WORKBENCH_SCENE_PATH) as PackedScene
	if workbench_scene == null:
		errors.append("No se pudo cargar el banco de trabajo del editor.")
	else:
		var workbench := workbench_scene.instantiate()
		var workbench_layout := workbench.get("layout_autorado") as AbismoDungeonLayout
		if workbench_layout == null:
			errors.append("El banco de trabajo no tiene un diseño asignado.")
		elif workbench_layout.get_validation_errors().size() > 0:
			errors.append("El diseño inicial del banco de trabajo debe ser válido.")
		var preview := workbench.get_node_or_null("DungeonLayoutPreview")
		if preview == null or preview.get_script() == null:
			errors.append("El banco de trabajo debe incluir la previsualización del mapa.")
		workbench.free()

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
