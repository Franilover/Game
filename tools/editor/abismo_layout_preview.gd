@tool
extends Node2D

const TYPE_COLORS: Dictionary = {
	"entrada": Color(0.25, 0.72, 0.48, 0.18),
	"combate": Color(0.78, 0.30, 0.25, 0.16),
	"emboscada": Color(0.82, 0.38, 0.24, 0.16),
	"nido": Color(0.66, 0.42, 0.28, 0.16),
	"trampa": Color(0.84, 0.64, 0.24, 0.16),
	"mecanismo": Color(0.35, 0.64, 0.78, 0.16),
	"sello": Color(0.45, 0.52, 0.86, 0.16),
	"altar": Color(0.68, 0.52, 0.82, 0.16),
	"tesoro": Color(0.82, 0.68, 0.30, 0.16),
	"reliquia": Color(0.74, 0.58, 0.88, 0.16),
	"descanso": Color(0.34, 0.70, 0.68, 0.16),
	"comerciante": Color(0.44, 0.70, 0.42, 0.16),
	"anomalia": Color(0.34, 0.54, 0.82, 0.16),
	"jefe": Color(0.86, 0.28, 0.28, 0.2),
	"extraccion": Color(0.30, 0.76, 0.82, 0.18),
}


func _enter_tree() -> void:
	visible = Engine.is_editor_hint()
	set_process(Engine.is_editor_hint())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var scene_root := get_parent()
	if not is_instance_valid(scene_root):
		return
	var layout_variant: Variant = scene_root.get("layout_autorado")
	if not layout_variant is AbismoDungeonLayout:
		return
	var layout := layout_variant as AbismoDungeonLayout
	if layout.rooms.is_empty():
		return

	var rooms_by_id: Dictionary = {}
	var top_left := Vector2(INF, INF)
	for room_variant in layout.rooms:
		var room := room_variant as AbismoRoomPlacement
		if room == null or not room.is_valid():
			continue
		rooms_by_id[String(room.room_id)] = room
		top_left.x = minf(top_left.x, room.position.x - room.half_size.x)
		top_left.y = minf(top_left.y, room.position.y - room.half_size.y)

	# Las conexiones quedan por debajo de las salas.
	for room_variant in layout.rooms:
		var room := room_variant as AbismoRoomPlacement
		if room == null or not rooms_by_id.has(String(room.room_id)):
			continue
		for destination_variant in room.connections:
			var destination := rooms_by_id.get(String(destination_variant)) as AbismoRoomPlacement
			if destination == null:
				continue
			draw_line(
				room.position,
				destination.position,
				Color(0.72, 0.78, 0.82, 0.8),
				6.0,
				true
			)

	var font := ThemeDB.fallback_font
	for room_variant in layout.rooms:
		var room := room_variant as AbismoRoomPlacement
		if room == null or not room.is_valid():
			continue
		var bounds := Rect2(room.position - room.half_size, room.half_size * 2.0)
		var fill: Color = TYPE_COLORS.get(room.room_type, Color(0.5, 0.5, 0.5, 0.16))
		var border := Color(fill.r, fill.g, fill.b, 0.95)
		draw_rect(bounds, fill, true)
		draw_rect(bounds, border, false, 4.0, true)
		if font != null:
			var label := "%s · %s" % [String(room.room_id), room.room_type.capitalize()]
			draw_string(
				font,
				bounds.position + Vector2(12.0, 26.0),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				bounds.size.x - 24.0,
				16,
				Color(0.94, 0.94, 0.9, 1.0)
			)

	# El estado del diseño queda visible mientras se edita el recurso.
	if font != null and is_finite(top_left.x) and is_finite(top_left.y):
		var errors := layout.get_validation_errors()
		var status_position := top_left + Vector2(0.0, -18.0)
		if errors.is_empty():
			draw_string(
				font,
				status_position,
				"DISEÑO VÁLIDO · %d SALAS" % layout.rooms.size(),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				18,
				Color(0.54, 0.92, 0.68, 1.0)
			)
		else:
			draw_string(
				font,
				status_position,
				"DISEÑO INVÁLIDO · %d PROBLEMAS" % errors.size(),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				18,
				Color(1.0, 0.42, 0.36, 1.0)
			)
			for index in range(mini(errors.size(), 5)):
				draw_string(
					font,
					status_position + Vector2(0.0, 22.0 * (index + 1)),
					"• " + errors[index],
					HORIZONTAL_ALIGNMENT_LEFT,
					1200.0,
					14,
					Color(1.0, 0.7, 0.64, 1.0)
				)
