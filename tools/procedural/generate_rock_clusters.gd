@tool
extends EditorScript

# Generador experimental de agrupaciones de roca.
# Usa exclusivamente los tres sprites de props. No mezcla minerales ni items.
# Las posiciones se calculan desde las dimensiones opacas de cada sprite.
const OUTPUT_DIR := "res://assets/art/items/Test/Generated"
const CANVAS_SIZE := Vector2i(96, 64)
const FLOOR_Y := 55
const OVERLAP_RATIO := 0.24

const ROCK_LARGE := "res://assets/art/props/Piedra Grande.png"
const ROCK_MEDIUM := "res://assets/art/props/Piedra Mediana.png"
const ROCK_SMALL := "res://assets/art/props/Piedra Pequeña.png"

func _run() -> void:
	var large := _load_cropped(ROCK_LARGE)
	var medium := _load_cropped(ROCK_MEDIUM)
	var small := _load_cropped(ROCK_SMALL)

	if large.is_empty() or medium.is_empty() or small.is_empty():
		push_error("No se pudieron cargar las tres piedras. No se generaron resultados.")
		return

	var absolute_output := ProjectSettings.globalize_path(OUTPUT_DIR)
	var error := DirAccess.make_dir_recursive_absolute(absolute_output)
	if error != OK:
		push_error("No se pudo crear la carpeta de salida: %s" % OUTPUT_DIR)
		return

	_clean_previous_outputs()

	# El mismo esquema de apoyo se calcula con los anchos reales, no con offsets
	# arbitrarios. Las piezas pequeñas quedan delante y tapan solo una parte.
	_save_cluster("roca_grupo_01", _three_piece_layout(large, medium, small, false, false))
	_save_cluster("roca_grupo_02", _three_piece_layout(large, small, medium, true, false))
	_save_cluster("roca_grupo_03", _three_piece_layout(large, medium, small, true, true))
	_save_cluster("roca_grupo_04", _three_piece_layout(large, small, medium, false, true))
	_save_cluster("roca_doble_01", _two_piece_layout(large, medium, false))
	_save_cluster("roca_doble_02", _two_piece_layout(large, small, true))

	_save_cluster("piedra_grande_base", [_piece(large, 48, FLOOR_Y)])
	_save_cluster("piedra_mediana_base", [_piece(medium, 48, FLOOR_Y)])
	_save_cluster("piedra_pequena_base", [_piece(small, 48, FLOOR_Y)])

	print("Generación terminada: 4 grupos, 2 parejas y 3 sprites base.")
	print("Solo se combinaron piedras. Resultados en: ", OUTPUT_DIR)


func _three_piece_layout(base: Image, left_piece: Image, right_piece: Image, mirror: bool, swap_sides: bool) -> Array:
	var base_center := CANVAS_SIZE.x / 2
	var left_center := base_center - _center_distance(base, left_piece)
	var right_center := base_center + _center_distance(base, right_piece)

	var left_flip := mirror
	var right_flip := not mirror
	if swap_sides:
		var temp := left_center
		left_center = right_center
		right_center = temp
		left_flip = not left_flip
		right_flip = not right_flip

	return [
		_piece(base, base_center, FLOOR_Y - 3, mirror),
		_piece(left_piece, left_center, FLOOR_Y, left_flip),
		_piece(right_piece, right_center, FLOOR_Y + 1, right_flip)
	]


func _two_piece_layout(base: Image, front_piece: Image, mirror: bool) -> Array:
	var base_center := CANVAS_SIZE.x / 2
	var front_center := base_center + _center_distance(base, front_piece)
	return [
		_piece(base, base_center - 3, FLOOR_Y - 2, mirror),
		_piece(front_piece, front_center, FLOOR_Y + 1, not mirror)
	]


func _center_distance(back: Image, front: Image) -> int:
	var overlap := int(round(mini(back.get_width(), front.get_width()) * OVERLAP_RATIO))
	return int(round((back.get_width() + front.get_width()) * 0.5)) - overlap


func _piece(image: Image, center_x: int, bottom_y: int, flip: bool = false) -> Dictionary:
	return {"image": image, "center_x": center_x, "bottom": bottom_y, "flip": flip}


func _load_cropped(path: String) -> Image:
	if not FileAccess.file_exists(path):
		push_warning("No existe el sprite: %s" % path)
		return Image.new()

	var source := Image.load_from_file(path)
	if source == null or source.is_empty():
		push_warning("No se pudo leer el sprite: %s" % path)
		return Image.new()

	var min_x := source.get_width()
	var min_y := source.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			if source.get_pixel(x, y).a > 0.05:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)

	if max_x < min_x or max_y < min_y:
		push_warning("El sprite no contiene píxeles opacos: %s" % path)
		return Image.new()

	return source.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))


func _clean_previous_outputs() -> void:
	var directory := DirAccess.open(OUTPUT_DIR)
	if directory == null:
		return

	directory.list_dir_begin()
	var file_name := directory.get_next()
	while file_name != "":
		if not directory.current_is_dir() and file_name.ends_with(".png"):
			if file_name.begins_with("mineral_") or file_name.begins_with("roca_") or file_name.begins_with("piedra_"):
				var remove_error := directory.remove(file_name)
				if remove_error != OK:
					push_warning("No se pudo retirar el resultado antiguo: %s" % file_name)
		file_name = directory.get_next()
	directory.list_dir_end()


func _save_cluster(file_name: String, pieces: Array) -> void:
	var canvas := Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	# El array se dibuja de atrás hacia delante.
	for piece in pieces:
		var source: Image = piece["image"].duplicate()
		if piece["flip"]:
			source.flip_x()

		var x := int(piece["center_x"]) - int(source.get_width() / 2.0)
		var y := int(piece["bottom"]) - source.get_height()
		var destination := Rect2i(Vector2i(x, y), source.get_size())
		var clipped := destination.intersection(Rect2i(Vector2i.ZERO, CANVAS_SIZE))

		if clipped.size.x <= 0 or clipped.size.y <= 0:
			push_warning("Pieza fuera del lienzo en %s; se omitió." % file_name)
			continue
		if clipped.size != destination.size:
			push_warning("La pieza quedó recortada en %s; revisa sus dimensiones." % file_name)

		var source_position := clipped.position - destination.position
		canvas.blend_rect(source, Rect2i(source_position, clipped.size), clipped.position)

	var output_path := OUTPUT_DIR.path_join(file_name + ".png")
	var save_error := canvas.save_png(output_path)
	if save_error != OK:
		push_error("No se pudo guardar %s (error %s)" % [output_path, save_error])
	else:
		print("Creado: ", output_path)
