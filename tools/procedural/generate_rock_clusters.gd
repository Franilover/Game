@tool
extends EditorScript

const OUTPUT_DIR := "res://assets/art/items/Test/Generated"
const CANVAS_SIZE := Vector2i(64, 48)

const ROCK_LARGE := "res://assets/art/props/Piedra Grande.png"
const ROCK_MEDIUM := "res://assets/art/props/Piedra Mediana.png"
const ROCK_SMALL := "res://assets/art/props/Piedra Pequeña.png"
const ORE_IRON := "res://assets/art/items/Minerales/Mineral Hierro.png"
const ORE_COPPER := "res://assets/art/items/Minerales/Mineral Cobre.png"

func _run() -> void:
	var large := _load_image(ROCK_LARGE)
	var medium := _load_image(ROCK_MEDIUM)
	var small := _load_image(ROCK_SMALL)
	var iron := _load_image(ORE_IRON)
	var copper := _load_image(ORE_COPPER)

	if large == null or medium == null or small == null:
		push_error("No se pudieron cargar los sprites de piedra existentes.")
		return

	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR)
	var dir_error := DirAccess.make_dir_recursive_absolute(output_path)
	if dir_error != OK:
		push_error("No se pudo crear la carpeta de salida: %s" % OUTPUT_DIR)
		return

	# Cada variante combina sprites ya existentes. No se altera ningún original.
	_save_cluster("roca_01", [
		{"image": large, "at": Vector2i(16, 14)},
		{"image": medium, "at": Vector2i(5, 25), "flip": true},
		{"image": small, "at": Vector2i(39, 27)}
	])

	_save_cluster("roca_02", [
		{"image": large, "at": Vector2i(13, 16), "flip": true},
		{"image": medium, "at": Vector2i(37, 25)},
		{"image": small, "at": Vector2i(7, 28)}
	])

	_save_cluster("roca_03", [
		{"image": large, "at": Vector2i(17, 13)},
		{"image": medium, "at": Vector2i(2, 25)},
		{"image": medium, "at": Vector2i(38, 24), "flip": true}
	])

	_save_cluster("roca_04", [
		{"image": large, "at": Vector2i(9, 18), "flip": true},
		{"image": small, "at": Vector2i(34, 13)},
		{"image": small, "at": Vector2i(38, 29), "flip": true}
	])

	if iron != null:
		_save_cluster("mineral_hierro_01", [
			{"image": large, "at": Vector2i(16, 14)},
			{"image": medium, "at": Vector2i(5, 26)},
			{"image": iron, "at": Vector2i(23, 17)}
		])

	if copper != null:
		_save_cluster("mineral_cobre_01", [
			{"image": large, "at": Vector2i(16, 14)},
			{"image": medium, "at": Vector2i(5, 26), "flip": true},
			{"image": copper, "at": Vector2i(23, 17)}
		])

	print("Generación terminada. Resultados en: ", OUTPUT_DIR)


func _load_image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		push_warning("No existe el sprite: %s" % path)
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		push_warning("No se pudo leer el sprite: %s" % path)
		return null
	return image


func _save_cluster(file_name: String, pieces: Array) -> void:
	var canvas := Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	for piece in pieces:
		var source: Image = piece["image"].duplicate()
		if piece.get("flip", false):
			source.flip_x()
		var position: Vector2i = piece["at"]
		var destination := Rect2i(position, source.get_size())
		var clipped := destination.intersection(Rect2i(Vector2i.ZERO, CANVAS_SIZE))
		if clipped.size.x <= 0 or clipped.size.y <= 0:
			continue
		var source_position := clipped.position - destination.position
		canvas.blend_rect(
			source,
			Rect2i(source_position, clipped.size),
			clipped.position
		)

	var path := OUTPUT_DIR.path_join(file_name + ".png")
	var error := canvas.save_png(path)
	if error != OK:
		push_error("No se pudo guardar %s (error %s)" % [path, error])
	else:
		print("Creado: ", path)
