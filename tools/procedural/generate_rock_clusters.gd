@tool
extends EditorScript

# Laboratorio procedural de piedras.
# Genera candidatos reproducibles, puntua su composicion y exporta los mejores.
# Solo usa los tres sprites de piedra de props; nunca incorpora minerales/items.
const OUTPUT_DIR := "res://assets/art/items/Test/Generated"
const CANVAS_SIZE := Vector2i(96, 64)
const FLOOR_Y := 55
const CANDIDATE_COUNT := 80
const KEEP_COUNT := 12
const RANDOM_SEED := 20261216
const MIN_OVERLAP_RATIO := 0.08
const MAX_OVERLAP_RATIO := 0.48

const ROCK_LARGE := "res://assets/art/props/Piedra Grande.png"
const ROCK_MEDIUM := "res://assets/art/props/Piedra Mediana.png"
const ROCK_SMALL := "res://assets/art/props/Piedra Pequeña.png"

var rng := RandomNumberGenerator.new()


func _run() -> void:
	rng.seed = RANDOM_SEED

	var large := _load_cropped(ROCK_LARGE)
	var medium := _load_cropped(ROCK_MEDIUM)
	var small := _load_cropped(ROCK_SMALL)
	if large.is_empty() or medium.is_empty() or small.is_empty():
		push_error("No se pudieron cargar las tres piedras. No se generaron resultados.")
		return

	var directory_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	if directory_error != OK:
		push_error("No se pudo crear la carpeta de salida: %s" % OUTPUT_DIR)
		return

	_clean_previous_outputs()
	_save_cluster("piedra_grande_base", [_piece(large, 48, FLOOR_Y)])
	_save_cluster("piedra_mediana_base", [_piece(medium, 48, FLOOR_Y)])
	_save_cluster("piedra_pequena_base", [_piece(small, 48, FLOOR_Y)])

	var candidates: Array[Dictionary] = []
	for index in range(CANDIDATE_COUNT):
		var candidate := _build_candidate(large, medium, small, index)
		if not candidate.is_empty():
			candidates.append(candidate)

	if candidates.is_empty():
		push_error("No se encontraron composiciones validas. Revisa las dimensiones de los sprites.")
		return

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var saved := mini(KEEP_COUNT, candidates.size())
	var manifest := PackedStringArray()
	manifest.append("Generacion de piedras")
	manifest.append("Semilla: %d" % RANDOM_SEED)
	manifest.append("Candidatos probados: %d" % CANDIDATE_COUNT)
	manifest.append("Candidatos validos: %d" % candidates.size())
	manifest.append("Variantes exportadas: %d" % saved)
	manifest.append("")
	for index in range(saved):
		var candidate: Dictionary = candidates[index]
		var file_name := "roca_variante_%03d" % (index + 1)
		_save_cluster(file_name, candidate["pieces"])
		manifest.append("%s | puntuacion %.3f | candidato %03d" % [
			file_name, float(candidate["score"]), int(candidate["index"])
		])

	var report := FileAccess.open(OUTPUT_DIR.path_join("informe_generacion.txt"), FileAccess.WRITE)
	if report != null:
		report.store_string("\n".join(manifest))
		report.close()

	print("Generacion terminada. Semilla: ", RANDOM_SEED)
	print("Candidatos validos: %d / %d. Exportados: %d." % [candidates.size(), CANDIDATE_COUNT, saved])
	print("Resultados en: ", OUTPUT_DIR)


func _build_candidate(large: Image, medium: Image, small: Image, index: int) -> Dictionary:
	var left_image: Image
	var right_image: Image
	if rng.randf() < 0.5:
		left_image = medium
		right_image = small
	else:
		left_image = small
		right_image = medium
	var base_center := CANVAS_SIZE.x / 2 + rng.randi_range(-5, 5)
	var base_bottom := FLOOR_Y - rng.randi_range(1, 4)

	var left_overlap := rng.randf_range(0.12, 0.34)
	var right_overlap := rng.randf_range(0.12, 0.34)
	var left_center := base_center - int(round((large.get_width() + left_image.get_width()) * 0.5)) + int(round(mini(large.get_width(), left_image.get_width()) * left_overlap))
	var right_center := base_center + int(round((large.get_width() + right_image.get_width()) * 0.5)) - int(round(mini(large.get_width(), right_image.get_width()) * right_overlap))

	left_center += rng.randi_range(-2, 2)
	right_center += rng.randi_range(-2, 2)

	var pieces: Array = [
		_piece(large, base_center, base_bottom, rng.randf() < 0.5),
		_piece(left_image, left_center, FLOOR_Y + rng.randi_range(0, 1), rng.randf() < 0.5),
		_piece(right_image, right_center, FLOOR_Y + rng.randi_range(0, 1), rng.randf() < 0.5)
	]

	var canvas := _compose(pieces)
	var bounds := _opaque_bounds(canvas)
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return {}
	if bounds.position.x < 2 or bounds.end.x > CANVAS_SIZE.x - 2:
		return {}
	if bounds.position.y < 1 or bounds.end.y > CANVAS_SIZE.y - 1:
		return {}

	var score := _score_candidate(canvas, pieces, bounds, left_overlap, right_overlap)
	if score < 0.0:
		return {}

	return {"index": index + 1, "score": score, "pieces": pieces}


func _score_candidate(canvas: Image, pieces: Array, bounds: Rect2i, left_overlap: float, right_overlap: float) -> float:
	var width_ratio: float = float(bounds.size.x) / float(CANVAS_SIZE.x)
	var height_ratio: float = float(bounds.size.y) / float(CANVAS_SIZE.y)
	var balance: float = 1.0 - absf(left_overlap - right_overlap)
	var overlap_quality: float = 1.0 - (absf(left_overlap - 0.23) + absf(right_overlap - 0.23))
	var center_offset: float = absf((float(bounds.position.x) + float(bounds.size.x) * 0.5) - float(CANVAS_SIZE.x) * 0.5) / (float(CANVAS_SIZE.x) * 0.5)
	var occupied: int = _opaque_pixel_count(canvas)
	var fill_ratio: float = float(occupied) / float(maxi(1, bounds.size.x * bounds.size.y))

	# Penaliza grupos demasiado estrechos, demasiado anchos, descentrados o densos.
	if width_ratio < 0.28 or width_ratio > 0.88:
		return -1.0
	if height_ratio < 0.20 or height_ratio > 0.82:
		return -1.0
	if fill_ratio < 0.18:
		return -1.0

	return width_ratio * 0.22 + height_ratio * 0.12 + balance * 0.18 + overlap_quality * 0.28 + (1.0 - center_offset) * 0.12 + fill_ratio * 0.08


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
		push_warning("El sprite no contiene pixeles opacos: %s" % path)
		return Image.new()
	return source.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))


func _compose(pieces: Array) -> Image:
	var canvas := Image.create(CANVAS_SIZE.x, CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	for piece in pieces:
		var source: Image = piece["image"].duplicate()
		if piece["flip"]:
			source.flip_x()
		var destination := Rect2i(
			Vector2i(int(piece["center_x"]) - int(source.get_width() / 2.0), int(piece["bottom"]) - source.get_height()),
			source.get_size()
		)
		var clipped := destination.intersection(Rect2i(Vector2i.ZERO, CANVAS_SIZE))
		if clipped.size.x <= 0 or clipped.size.y <= 0:
			continue
		var source_position := clipped.position - destination.position
		canvas.blend_rect(source, Rect2i(source_position, clipped.size), clipped.position)
	return canvas


func _opaque_bounds(image: Image) -> Rect2i:
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a > 0.05:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _opaque_pixel_count(image: Image) -> int:
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a > 0.05:
				count += 1
	return count


func _clean_previous_outputs() -> void:
	var directory := DirAccess.open(OUTPUT_DIR)
	if directory == null:
		return
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while file_name != "":
		if not directory.current_is_dir():
			var es_resultado_propio := (
				file_name.begins_with("roca_variante_")
				or file_name in [
					"piedra_grande_base.png",
					"piedra_mediana_base.png",
					"piedra_pequena_base.png",
					"informe_generacion.txt"
				]
			)
			if es_resultado_propio:
				var remove_error := directory.remove(file_name)
				if remove_error != OK:
					push_warning("No se pudo retirar el resultado anterior: %s" % file_name)
		file_name = directory.get_next()
	directory.list_dir_end()


func _save_cluster(file_name: String, pieces: Array) -> void:
	var canvas := _compose(pieces)
	var output_path := OUTPUT_DIR.path_join(file_name + ".png")
	var save_error := canvas.save_png(output_path)
	if save_error != OK:
		push_error("No se pudo guardar %s (error %s)" % [output_path, save_error])
	else:
		print("Creado: ", output_path)
