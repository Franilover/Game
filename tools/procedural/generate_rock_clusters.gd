@tool
extends EditorScript

# Experimento aislado: solo combina las tres piedras de props.
# Los minerales se excluyen deliberadamente: son sprites de objetos distintos,
# no fragmentos compatibles para superponer sobre una roca.
const OUTPUT_DIR := "res://assets/art/items/Test/Generated"
const CANVAS_SIZE := Vector2i(64, 48)

const ROCK_LARGE := "res://assets/art/props/Piedra Grande.png"
const ROCK_MEDIUM := "res://assets/art/props/Piedra Mediana.png"
const ROCK_SMALL := "res://assets/art/props/Piedra Pequeña.png"

func _run() -> void:
	var large := _load_cropped(ROCK_LARGE)
	var medium := _load_cropped(ROCK_MEDIUM)
	var small := _load_cropped(ROCK_SMALL)

	if large.is_empty() or medium.is_empty() or small.is_empty():
		push_error("No se pudieron cargar las tres piedras de props.")
		return

	var absolute_output := ProjectSettings.globalize_path(OUTPUT_DIR)
	var error := DirAccess.make_dir_recursive_absolute(absolute_output)
	if error != OK:
		push_error("No se pudo crear la carpeta de salida: %s" % OUTPUT_DIR)
		return

	# Las posiciones se calculan con los límites opacos, no con el lienzo
	# transparente original. Todas las piezas apoyan sobre la misma base.
	_save_cluster("roca_grupo_01", [
		{"image": medium, "x": 2, "bottom": 41},
		{"image": large, "x": 18, "bottom": 41},
		{"image": small, "x": 45, "bottom": 41}
	])

	_save_cluster("roca_grupo_02", [
		{"image": small, "x": 3, "bottom": 41, "flip": true},
		{"image": large, "x": 15, "bottom": 41, "flip": true},
		{"image": medium, "x": 41, "bottom": 41}
	])

	_save_cluster("roca_grupo_03", [
		{"image": medium, "x": 4, "bottom": 41},
		{"image": small, "x": 23, "bottom": 41},
		{"image": large, "x": 32, "bottom": 41}
	])

	_save_cluster("roca_grupo_04", [
		{"image": large, "x": 7, "bottom": 41},
		{"image": small, "x": 35, "bottom": 41, "flip": true},
		{"image": medium, "x": 43, "bottom": 41, "flip": true}
	])

	# También exportamos cada sprite sin mezclarlo, para comparar la base.
	_save_cluster("piedra_grande_base", [{"image": large, "x": 16, "bottom": 41}])
	_save_cluster("piedra_mediana_base", [{"image": medium, "x": 20, "bottom": 41}])
	_save_cluster("piedra_pequena_base", [{"image": small, "x": 24, "bottom": 41}])

	print("Generación terminada. Solo se combinaron piedras.")
	print("Resultados en: ", OUTPUT_DIR)


func _load_cropped(path: String) -> Image:
	if not FileAccess.file_exists(path):
		push_warning("No existe el sprite: %s" % path)
		return Image.new()

	var source := Image.load_from_file(path)
	if source == null or source.is_empty():
		push_warning("No se pudo leer el sprite: %s" % path)
		return Image.new()

	var used := Rect2i()
	var found := false
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			if source.get_pixel(x, y).a > 0.05:
				if not found:
					used = Rect2i(x, y, 1, 1)
					found = true
				else:
					var left := mini(used.position.x, x)
					var top := mini(used.position.y, y)
					var right := maxi(used.end.x, x + 1)
					var bottom := maxi(used.end.y, y + 1)
					used = Rect2i(left, top, right - left, bottom - top)

	if not found:
		push_warning("El sprite no contiene píxeles opacos: %s" % path)
		return Image.new()

	return source.get_region(used)


func _save_cluster(file_name: String, pieces: Array) -> void:
	var canvas := Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	# Primero se dibujan las piezas de atrás y al final las delanteras.
	for piece in pieces:
		var source: Image = piece["image"].duplicate()
		if piece.get("flip", false):
			source.flip_x()

		var x: int = piece["x"]
		var y: int = int(piece["bottom"]) - source.get_height()
		var destination := Rect2i(Vector2i(x, y), source.get_size())
		var bounds := Rect2i(Vector2i.ZERO, CANVAS_SIZE)
		var clipped := destination.intersection(bounds)
		if clipped.size.x <= 0 or clipped.size.y <= 0:
			push_warning("Pieza fuera del lienzo en %s; se omitió." % file_name)
			continue

		var source_position := clipped.position - destination.position
		canvas.blend_rect(source, Rect2i(source_position, clipped.size), clipped.position)

	var output_path := OUTPUT_DIR.path_join(file_name + ".png")
	var save_error := canvas.save_png(output_path)
	if save_error != OK:
		push_error("No se pudo guardar %s (error %s)" % [output_path, save_error])
	else:
		print("Creado: ", output_path)
