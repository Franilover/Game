@tool
class_name AbismoDungeonLayout
extends Resource

@export var layout_id: StringName = &""
@export var rooms: Array[AbismoRoomPlacement] = []


func get_validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if layout_id.is_empty():
		errors.append("El diseño necesita un layout_id.")
	if rooms.is_empty():
		errors.append("El diseño no contiene salas.")
		return errors

	var rooms_by_id: Dictionary = {}
	var entry_ids: Array[String] = []
	var extraction_ids: Array[String] = []

	for index in range(rooms.size()):
		var room := rooms[index]
		if room == null:
			errors.append("La sala en la posición %d es nula." % index)
			continue
		if not room.is_valid():
			errors.append("La sala en la posición %d tiene ID, tipo, tamaño o rotación inválidos." % index)
			continue

		var room_id := String(room.room_id)
		if rooms_by_id.has(room_id):
			errors.append("ID de sala duplicado: %s." % room_id)
			continue
		rooms_by_id[room_id] = room

		if room.room_type == "entrada":
			entry_ids.append(room_id)
		elif room.room_type == "extraccion":
			extraction_ids.append(room_id)

	if entry_ids.size() != 1:
		errors.append("El diseño debe contener exactamente una sala de entrada.")
	if extraction_ids.size() != 1:
		errors.append("El diseño debe contener exactamente una sala de extracción.")

	for room_variant in rooms:
		var room := room_variant as AbismoRoomPlacement
		if room == null or not rooms_by_id.has(String(room.room_id)):
			continue

		var destinations_seen: Dictionary = {}
		for destination_variant in room.connections:
			var destination_id := String(destination_variant)
			if destination_id.is_empty():
				errors.append("La sala %s contiene una conexión vacía." % room.room_id)
				continue
			if destination_id == String(room.room_id):
				errors.append("La sala %s no puede conectarse consigo misma." % room.room_id)
				continue
			if destinations_seen.has(destination_id):
				errors.append("La sala %s repite la conexión hacia %s." % [room.room_id, destination_id])
				continue
			destinations_seen[destination_id] = true
			if not rooms_by_id.has(destination_id):
				errors.append(
					"La conexión de %s apunta a una sala inexistente: %s."
					% [room.room_id, destination_id]
				)

	if entry_ids.size() == 1:
		var visited: Dictionary = {}
		var pending: Array[String] = [entry_ids[0]]
		while not pending.is_empty():
			var current_id: String = pending.pop_front()
			if visited.has(current_id):
				continue
			visited[current_id] = true
			var current_room := rooms_by_id.get(current_id) as AbismoRoomPlacement
			if current_room == null:
				continue
			for destination_variant in current_room.connections:
				var destination_id := String(destination_variant)
				if rooms_by_id.has(destination_id) and not visited.has(destination_id):
					pending.append(destination_id)

		if extraction_ids.size() == 1 and not visited.has(extraction_ids[0]):
			errors.append("La extracción no es alcanzable desde la entrada.")
		for room_id_variant in rooms_by_id.keys():
			var room_id := String(room_id_variant)
			if not visited.has(room_id):
				errors.append("La sala %s no es alcanzable desde la entrada." % room_id)

	return errors
