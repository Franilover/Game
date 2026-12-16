@tool
extends EditorScript

# Generador experimental de agrupaciones de roca.
# Solo utiliza las tres piedras de props; nunca mezcla minerales ni items.
const OUTPUT_DIR := "res://assets/art/items/Test/Generated"
const CANVAS_SIZE := Vector2i(96, 64)
const FLOOR_Y := 55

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

	# Elimina resultados conocidos de ejecuciones anteriores. Conserva cualquier
	# archivo ajeno al generador que el usuario haya guardado en esta carpeta.
	_clean_previous_outputs()

	# Las rocas grandes quedan atrás; las pequeñas se apoyan delante y a los lados.
	# Los centros y alturas se calculan usando las dimensiones opacas reales.
	_save_cluster("roca_grupo_01", [
		_piece(large, 48, FLOOR_Y - 3),
		_piece(medium, 29, FLOOR_Y),
		_piece(small, 69, FLOOR_Y + 1)
	])

	_save_cluster("roca_grupo_02", [
		_piece(large, 48, FLOOR_Y - 2, true),
		_piece(small, 27, FLOOR_Y + 1, true),
		_piece(medium, 68, FLOOR_Y, true)
	])

	_save_cluster("roca_grupo_03", [
		_piece(medium, 39, FLOOR_Y),
		_piece(large, 57, FLOOR_Y - 2),
		_piece(small, 76, FLOOR_Y + 1)
	])

	_save_cluster("roca_grupo_04", [
		_piece(large, 40, FLOOR_Y - 2, true),
		_piece(medium, 61, FLOOR_Y),
		_piece(small, 25, FLOOR_Y + 1)
	])

	_save_cluster("roca_doble_01", [
		_piece(large, 42, FLOOR_Y - 1),
		_piece(medium, 61, FLOOR_Y + 1)
	])

	_save_cluster("piedra_grande_base", [_piece(large, 48, FLOOR_Y)])
	_save_cluster("piedra_mediana_base", [_piece(medium, 48, FLOOR_Y)])
	_save_cluster("piedra_pequena_base", [_piece(small, 48, FLOOR_Y)])

	print("Generación terminada: 4 grupos, 1 pareja y 3 sprites base.")
	print("Solo se combinaron piedras. Resultados en: ", OUTPUT_DIR)


func _piece(image: Image, center_x: int, bottom_y: int, flip: bool = false) -> Dictionary:
	return {
		"image": image,
		"center_x": center_x,
		"bottom": bottom_y,
		"flip": flip
	}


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

	# El orden del array define las capas: primero fondo, luego primer plano.
	for piece in pieces:
		var source: Image = piece["image"].duplicate()
		if piece["flip"]:
			source.flip_x()

		var x := int(piece["center_x"]) - int(source.get_width() / 2.0)
		var y := int(piece["bottom"]) - source.get_height()
		var destination := Rect2i(Vector2i(x, y), source.get_size())
		var bounds := Rect2i(Vector2i.ZERO, CANVAS_SIZE)
		var clipped := destination.intersection(bounds)

		if clipped.size.x <= 0 or clipped.size.y <= 0:
			push_warning("Pieza fuera del lienzo en %s; se omitió." % file_name)
			continue

		if clipped.size != destination.size:
			push_warning("Una pieza quedó parcialmente fuera del lienzo en %s." % file_name)

		var source_position := clipped.position - destination.position
		canvas.blend_rect(source, Rect2i(source_position, clipped.size), clipped.position)

	var output_path := OUTPUT_DIR.path_join(file_name + ".png")
	var save_error := canvas.save_png(output_path)
	if save_error != OK:
		push_error("No se pudo guardar %s (error %s)" % [output_path, save_error])
	else:
		print("Creado: ", output_path)
