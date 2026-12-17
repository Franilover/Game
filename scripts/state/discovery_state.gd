extends RefCounted
class_name DiscoveryState

var creatures: Dictionary = {}
var biomes: Dictionary = {}
var ecosystems: Dictionary = {}
var habitats: Dictionary = {}
var explored_tiles: Dictionary = {}
var _explored_tiles_compact_cache := PackedInt32Array()
var _explored_tiles_compact_cache_dirty := true
var _explored_tiles_compact_cache_valido := false
var creature_observations: Dictionary = {}
var field_journal: Dictionary = {}

## Solo un avistamiento real puede añadir una especie a la enciclopedia.
## La distribución potencial de un hábitat nunca debe llamar a este método.
func registrar_avistamiento_criatura(id: String, tile: Vector2i, zona_tipo: String = "") -> bool:
	var identidad := id.strip_edges()
	if identidad.is_empty() or creatures.has(identidad):
		return false
	creatures[identidad] = true
	creature_observations[identidad] = {
		"primer_tile": _tile_a_datos(tile),
		"ultimo_tile": _tile_a_datos(tile),
		"cantidad_avistamientos": 1
	}
	registrar_hallazgo("criatura", identidad, tile, "avistamiento", zona_tipo)
	return true


func registrar_hallazgo(tipo: String, id: String, tile: Vector2i, origen: String, zona_tipo: String = "") -> bool:
	var categoria := tipo.strip_edges().to_lower()
	var identidad := id.strip_edges()
	if categoria.is_empty() or identidad.is_empty():
		return false
	var clave := categoria + ":" + identidad
	if field_journal.has(clave):
		return false
	field_journal[clave] = {
		"tipo": categoria,
		"id": identidad,
		"tile": _tile_a_datos(tile),
		"origen": origen.strip_edges(),
		"zona_tipo": zona_tipo.strip_edges(),
		"registrado_en": Time.get_datetime_string_from_system(true)
	}
	return true


func registrar_estudio_criatura(id: String, evidencia: String = "", zona_tipo: String = "") -> bool:
	var identidad := id.strip_edges()
	if identidad.is_empty() or not creatures.has(identidad):
		return false
	var observacion_variant: Variant = creature_observations.get(identidad, {})
	if not observacion_variant is Dictionary:
		return false
	var observacion: Dictionary = (observacion_variant as Dictionary).duplicate(true)
	if bool(observacion.get("estudiada", false)):
		return false
	observacion["estudiada"] = true
	observacion["evidencia"] = evidencia.strip_edges()
	creature_observations[identidad] = observacion
	var tile_variant: Variant = observacion.get("primer_tile", {})
	var tile_datos: Dictionary = tile_variant as Dictionary if tile_variant is Dictionary else {}
	var tile := Vector2i(int(tile_datos.get("x", 0)), int(tile_datos.get("y", 0)))
	registrar_hallazgo("estudio_criatura", identidad, tile, evidencia.strip_edges(), zona_tipo)
	return true


func _tile_a_datos(tile: Vector2i) -> Dictionary:
	return {"x": tile.x, "y": tile.y}

func registrar_bioma(id: String) -> bool:
	if id.is_empty() or biomes.has(id):
		return false
	biomes[id] = true
	return true

func registrar_ecosistema(id: String) -> bool:
	if id.is_empty() or ecosystems.has(id):
		return false
	ecosystems[id] = true
	return true

func registrar_habitat(id: String) -> bool:
	if id.is_empty() or habitats.has(id):
		return false
	habitats[id] = true
	return true

func explorar(tile: Vector2i) -> bool:
	var key := str(tile.x) + "," + str(tile.y)
	if explored_tiles.has(key):
		return false
	explored_tiles[key] = true
	# Cuando ya existe una codificación compacta válida, añadir sólo la nueva
	# coordenada evita reconstruir y parsear todo el mapa en el siguiente save.
	if _explored_tiles_compact_cache_valido and not _explored_tiles_compact_cache_dirty:
		_explored_tiles_compact_cache.append(tile.x)
		_explored_tiles_compact_cache.append(tile.y)
	else:
		_explored_tiles_compact_cache_dirty = true
	return true

func to_dictionary() -> Dictionary:
	return {
		"criaturas": creatures.duplicate(true),
		"biomas": biomes.duplicate(true),
		"ecosistemas": ecosystems.duplicate(true),
		"habitats": habitats.duplicate(true),
		"mapa_terreno_explorado": serializar_terreno_explorado_compacto(),
		"observaciones_criaturas": creature_observations.duplicate(true),
		"diario_campo": field_journal.duplicate(true)
	}


func serializar_terreno_explorado_compacto() -> Variant:
	# El mapa sólo crece al descubrir celdas. Reutilizar la codificación entre
	# autosaves evita volver a dividir y convertir miles de claves cada vez.
	if not _explored_tiles_compact_cache_dirty:
		return (
			_explored_tiles_compact_cache.duplicate()
			if _explored_tiles_compact_cache_valido
			else explored_tiles.duplicate(true)
		)

	var coordenadas := PackedInt32Array()
	for clave_variant in explored_tiles:
		var clave := str(clave_variant)
		var partes := clave.split(",", false, 2)
		if partes.size() != 2 or not partes[0].is_valid_int() or not partes[1].is_valid_int():
			_explored_tiles_compact_cache_dirty = false
			_explored_tiles_compact_cache_valido = false
			return explored_tiles.duplicate(true)
		if explored_tiles[clave_variant] != true:
			_explored_tiles_compact_cache_dirty = false
			_explored_tiles_compact_cache_valido = false
			return explored_tiles.duplicate(true)
		coordenadas.append(partes[0].to_int())
		coordenadas.append(partes[1].to_int())

	_explored_tiles_compact_cache = coordenadas
	_explored_tiles_compact_cache_valido = true
	_explored_tiles_compact_cache_dirty = false
	return _explored_tiles_compact_cache.duplicate()


func from_dictionary(data: Dictionary) -> void:
	creatures = _copy_dictionary(data.get("criaturas", {}))
	biomes = _copy_dictionary(data.get("biomas", {}))
	ecosystems = _copy_dictionary(data.get("ecosistemas", {}))
	habitats = _copy_dictionary(data.get("habitats", {}))
	explored_tiles = _copy_explored_tiles(data.get("mapa_terreno_explorado", {}))
	creature_observations = _copy_dictionary(data.get("observaciones_criaturas", {}))
	field_journal = _copy_dictionary(data.get("diario_campo", {}))


func _copy_explored_tiles(value: Variant) -> Dictionary:
	_explored_tiles_compact_cache.clear()
	_explored_tiles_compact_cache_dirty = true
	_explored_tiles_compact_cache_valido = false
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)

	var coordenadas: Array = []
	if value is PackedInt32Array:
		for coordenada in value as PackedInt32Array:
			coordenadas.append(coordenada)
	elif value is Array:
		coordenadas = value as Array
	else:
		return {}

	if coordenadas.size() % 2 != 0:
		return {}

	var resultado: Dictionary = {}
	var compacto := PackedInt32Array()
	for indice in range(0, coordenadas.size(), 2):
		var x_variant: Variant = coordenadas[indice]
		var y_variant: Variant = coordenadas[indice + 1]
		if not (x_variant is int or x_variant is float) or not (y_variant is int or y_variant is float):
			return {}
		var x := int(x_variant)
		var y := int(y_variant)
		resultado[str(x) + "," + str(y)] = true
		compacto.append(x)
		compacto.append(y)

	# Los saves nuevos ya traen pares compactos; reutilizarlos evita convertir
	# otra vez miles de claves "x,y" durante el primer guardado de la sesión.
	_explored_tiles_compact_cache = compacto
	_explored_tiles_compact_cache_valido = true
	_explored_tiles_compact_cache_dirty = false
	return resultado


func _copy_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}
