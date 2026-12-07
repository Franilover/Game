extends Control

class_name WorldMapUI

const MAP_TILE_PIXELS_BASE: float = 8.0
const MAP_TILE_PIXELS_MIN: float = 4.0
const MAP_TILE_PIXELS_MAX: float = 24.0
const VIEW_TILES_X: int = 45
const VIEW_TILES_Y: int = 24
const EXPLORATION_RADIUS: int = 6

var _world_context: WorldContext = null
var _player: Node2D = null
var _explorado: Dictionary = {}
var _tile_size: int = 32
var _ultima_actualizacion: Vector2i = Vector2i(2147483647, 2147483647)
var _texturas: Dictionary = {}
var _zoom: float = 1.0
var _tipo_zona: String = "mundo_abierto"
var _zona_fija: Node2D = null
var _poligonos_fijos: Array[Polygon2D] = []
var _limites_mapa_fijo := Rect2()
var _tiempo_marcadores := 0.0
var _centro_mapa_fijo := Vector2.ZERO
var _zoom_mapa_fijo := 1.0
var _arrastrando_mapa := false
var _ultima_posicion_mouse := Vector2.ZERO
var _touch_pan_index: int = -1
var _ultima_posicion_touch := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)
	_actualizar_bloqueo_modal()

	GameState.mapa_exploracion_actualizada.connect(
		_al_exploracion_actualizada
	)

	_refrescar()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_actualizar_bloqueo_modal()


func _actualizar_bloqueo_modal() -> void:
	if is_visible_in_tree():
		if not is_in_group("modal_ui"):
			add_to_group("modal_ui")
	elif is_in_group("modal_ui"):
		remove_from_group("modal_ui")


func configurar(jugador: Node2D, contexto: WorldContext) -> void:
	configurar_zona(jugador, contexto, "mundo_abierto", null)


func configurar_zona(jugador: Node2D, contexto: WorldContext, tipo_zona: String, zona: Node = null) -> void:
	_player = jugador
	_world_context = contexto
	_tipo_zona = tipo_zona
	_zona_fija = zona as Node2D
	_poligonos_fijos.clear()
	_limites_mapa_fijo = Rect2()
	if _world_context != null:
		_tile_size = maxi(_world_context.get_tile_size(), 1)
	if _tipo_zona == "reino_torres" and is_instance_valid(_zona_fija):
		for nodo in _zona_fija.find_children("*", "Polygon2D", true, false):
			if nodo is Polygon2D:
				_poligonos_fijos.append(nodo as Polygon2D)
		_limites_mapa_fijo = Rect2(-1200.0, -700.0, 2400.0, 1400.0)
		_actualizar_limites_mapa_contenido()
	elif _tipo_zona == "reino:froslia":
		# Froslia ocupa 52 × 36 tiles de 32 px, centrados en el origen.
		_limites_mapa_fijo = Rect2(-832.0, -576.0, 1664.0, 1152.0)
	elif _tipo_zona == "expedicion:bosque":
		_limites_mapa_fijo = Rect2(0.0, -1024.0, 5120.0, 2048.0)
	_centro_mapa_fijo = _limites_mapa_fijo.get_center()
	_zoom_mapa_fijo = 1.0
	_ultima_actualizacion = Vector2i(2147483647, 2147483647)
	_refrescar()


func _es_mapa_zona_fija() -> bool:
	return _tipo_zona in ["reino_torres", "reino:froslia", "expedicion:bosque"]


func _process(delta: float) -> void:
	if not visible:
		return
	if _es_mapa_zona_fija():
		var velocidad_pan := 520.0 / _zoom_mapa_fijo
		var direccion := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			direccion.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			direccion.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			direccion.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			direccion.y += 1.0
		if direccion != Vector2.ZERO:
			_centro_mapa_fijo += direccion.normalized() * velocidad_pan * delta
			_limitar_centro_mapa()
			queue_redraw()
	if _player == null:
		return
	if _es_mapa_zona_fija():
		var posicion_jugador := _player.global_position
		var tile_fijo := Vector2i(floori(posicion_jugador.x / 32.0), floori(posicion_jugador.y / 32.0))
		if tile_fijo != _ultima_actualizacion:
			_ultima_actualizacion = tile_fijo
			queue_redraw()
		if _tipo_zona == "reino_torres":
			_tiempo_marcadores += delta
			if _tiempo_marcadores >= 0.5:
				_tiempo_marcadores = 0.0
				if _actualizar_limites_mapa_contenido():
					_limitar_centro_mapa()
				queue_redraw()
		return
	if _world_context == null:
		return

	if not is_instance_valid(_world_context) or not is_instance_valid(_player):
		return

	var tile: Vector2i = _obtener_tile_jugador()
	if tile != _ultima_actualizacion:
		_ultima_actualizacion = tile
		_refrescar()


func _refrescar() -> void:
	_explorado = GameState.obtener_terreno_explorado()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Los controles táctiles de zoom complementan los gestos de pellizco.
	# En mapas de zonas fijas el gesto de un dedo desplaza el mapa.
	# Se convierte el movimiento de pantalla a coordenadas del mundo visible,
	# manteniendo el mismo comportamiento que el arrastre con botón central.
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		var punto_local := get_global_transform_with_canvas().affine_inverse() * toque.position
		if toque.pressed and _mostrar_controles_zoom() and _procesar_toque_zoom(punto_local):
			accept_event()
			return
		if not _es_mapa_zona_fija():
			return
		if toque.pressed and _touch_pan_index == -1 and Rect2(Vector2.ZERO, size).has_point(punto_local):
			_touch_pan_index = toque.index
			_ultima_posicion_touch = punto_local
			accept_event()
			return
		if not toque.pressed and toque.index == _touch_pan_index:
			_touch_pan_index = -1
			accept_event()
			return
	elif event is InputEventScreenDrag and _es_mapa_zona_fija():
		var arrastre := event as InputEventScreenDrag
		if arrastre.index == _touch_pan_index:
			var punto_local := get_global_transform_with_canvas().affine_inverse() * arrastre.position
			var mapa_rect := Rect2(Vector2.ZERO, size)
			if mapa_rect.size.x > 0.0 and mapa_rect.size.y > 0.0:
				var limites_vista := _obtener_limites_vista(mapa_rect)
				_centro_mapa_fijo -= Vector2(
					(punto_local.x - _ultima_posicion_touch.x) * limites_vista.size.x / mapa_rect.size.x,
					(punto_local.y - _ultima_posicion_touch.y) * limites_vista.size.y / mapa_rect.size.y
				)
				_limitar_centro_mapa()
				queue_redraw()
			_ultima_posicion_touch = punto_local
			accept_event()
			return
	if event is InputEventMouseButton:
		var boton := event as InputEventMouseButton
		if boton.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastrando_mapa = boton.pressed
			_ultima_posicion_mouse = boton.position
			accept_event()
			return
		if boton.pressed and (boton.button_index == MOUSE_BUTTON_WHEEL_UP or boton.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var factor := 1.15 if boton.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
			_aplicar_zoom(factor)
			accept_event()
			queue_redraw()
			return
	elif event is InputEventMouseMotion and _arrastrando_mapa:
		var movimiento := event as InputEventMouseMotion
		var mapa_rect := Rect2(Vector2.ZERO, size)
		var limites_vista := _obtener_limites_vista(mapa_rect)
		_centro_mapa_fijo -= Vector2(
			movimiento.relative.x * limites_vista.size.x / mapa_rect.size.x,
			movimiento.relative.y * limites_vista.size.y / mapa_rect.size.y
		)
		_limitar_centro_mapa()
		accept_event()
		queue_redraw()
		return
	elif event is InputEventMagnifyGesture:
		var gesto := event as InputEventMagnifyGesture
		_aplicar_zoom(gesto.factor)
		accept_event()
		queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			accept_event()


func _aplicar_zoom(factor: float) -> void:
	if _es_mapa_zona_fija():
		_zoom_mapa_fijo = clampf(_zoom_mapa_fijo * factor, 1.0, 5.0)
		_limitar_centro_mapa()
	else:
		_zoom = clampf(_zoom * factor, MAP_TILE_PIXELS_MIN / MAP_TILE_PIXELS_BASE, MAP_TILE_PIXELS_MAX / MAP_TILE_PIXELS_BASE)
	queue_redraw()


func _al_exploracion_actualizada() -> void:
	_refrescar()


func _obtener_tile_jugador() -> Vector2i:
	if _player == null or not is_instance_valid(_player):
		return Vector2i.ZERO

	if _world_context != null:
		var tile_variant: Vector2i = _world_context.get_tile_at(_player.global_position)

		if tile_variant is Vector2i:
			return tile_variant as Vector2i

	return Vector2i.ZERO


func _clave_tile(tile: Vector2i) -> String:
	return str(tile.x) + "," + str(tile.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#191009"), true)
	var mapa_rect := Rect2(Vector2.ZERO, size) if _es_mapa_zona_fija() else Rect2(4.0, 20.0, size.x - 8.0, size.y - 24.0)
	if mapa_rect.size.x <= 0.0 or mapa_rect.size.y <= 0.0:
		return
	draw_rect(mapa_rect, Color("#302719"), true)

	if _es_mapa_zona_fija():
		_dibujar_mapa_zona_fija(mapa_rect)
		_dibujar_controles_zoom()
		_dibujar_marco_mapa(mapa_rect)
		return

	var centro := _obtener_tile_jugador()
	var tile_pixels := MAP_TILE_PIXELS_BASE * _zoom
	var ancho: int = maxi(int(mapa_rect.size.x / tile_pixels), 1)
	var alto: int = maxi(int(mapa_rect.size.y / tile_pixels), 1)
	var inicio_x: int = centro.x - ancho / 2
	var inicio_y: int = centro.y - alto / 2
	for y in range(alto):
		for x in range(ancho):
			var tile := Vector2i(inicio_x + x, inicio_y + y)
			var rect := Rect2(mapa_rect.position + Vector2(float(x) * tile_pixels, float(y) * tile_pixels), Vector2(tile_pixels + 0.2, tile_pixels + 0.2))
			if not _explorado.has(_clave_tile(tile)):
				draw_rect(rect, Color("#120b07"), true)
				continue
			_dibujar_tile_real(tile, rect)
	var posicion_jugador := mapa_rect.position + Vector2(
		(float(centro.x - inicio_x) + 0.5) * tile_pixels,
		(float(centro.y - inicio_y) + 0.5) * tile_pixels
	)
	_dibujar_marcador_jugador(posicion_jugador)
	_dibujar_controles_zoom()
	_dibujar_marco_mapa(mapa_rect)


func _dibujar_marco_mapa(mapa_rect: Rect2) -> void:
	# Marco fino de tono madera: separa el mapa del panel sin competir con el terreno.
	draw_rect(mapa_rect, Color("#a58a5d", 0.9), false, 1.0)
	var interior := mapa_rect.grow(-2.0)
	if interior.size.x > 0.0 and interior.size.y > 0.0:
		draw_rect(interior, Color("#17120c", 0.5), false, 1.0)


func _mostrar_controles_zoom() -> bool:
	return DisplayServer.is_touchscreen_available() or get_viewport().get_visible_rect().size.x < 760.0


func _obtener_rect_controles_zoom() -> Array[Rect2]:
	var margen := 8.0
	var ancho := 32.0
	var alto := 28.0
	var x := size.x - margen - ancho
	var y := size.y - margen - alto
	return [
		Rect2(x, y - alto - 4.0, ancho, alto),
		Rect2(x, y, ancho, alto)
	]


func _procesar_toque_zoom(posicion: Vector2) -> bool:
	var controles := _obtener_rect_controles_zoom()
	if controles[0].has_point(posicion):
		_aplicar_zoom(1.25)
		return true
	if controles[1].has_point(posicion):
		_aplicar_zoom(0.8)
		return true
	return false


func _dibujar_controles_zoom() -> void:
	if not _mostrar_controles_zoom():
		return
	var controles := _obtener_rect_controles_zoom()
	for i in range(controles.size()):
		var rect := controles[i]
		draw_rect(rect, Color("#191009", 0.92), true)
		draw_rect(rect, Color("#9b7950"), false, 1.0)
		var simbolo := "+" if i == 0 else "−"
		var tamano_texto := ThemeDB.fallback_font.get_string_size(simbolo, HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2((rect.size.x - tamano_texto.x) * 0.5, (rect.size.y + tamano_texto.y * 0.55) * 0.5), simbolo, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f0d9a6"))


func _dibujar_mapa_zona_fija(mapa_rect: Rect2) -> void:
	var limites := _obtener_limites_vista(mapa_rect)
	if limites.size.x <= 0.0 or limites.size.y <= 0.0:
		return

	if _tipo_zona == "expedicion:bosque":
		_dibujar_mapa_bosque(mapa_rect, limites)
	else:
		_dibujar_terreno_tilemaps(mapa_rect, limites)
		for poligono in _poligonos_fijos:
			if not is_instance_valid(poligono) or poligono.polygon.size() < 3:
				continue
			var puntos: PackedVector2Array = PackedVector2Array()
			for punto in poligono.polygon:
				var punto_global := poligono.to_global(punto)
				var punto_local := _zona_fija.to_local(punto_global)
				puntos.append(_punto_a_mapa(punto_local, mapa_rect, limites))
			var color := poligono.color
			if color.a > 0.05:
				draw_colored_polygon(puntos, color)
			if puntos.size() >= 3:
				var contorno := PackedVector2Array(puntos)
				contorno.append(puntos[0])
				draw_polyline(contorno, Color("#302316", 0.45), 1.0, true)

		_dibujar_sprites_mapa(mapa_rect, limites)

	var posicion := limites.get_center()
	if is_instance_valid(_player) and is_instance_valid(_zona_fija):
		posicion = _zona_fija.to_local(_player.global_position)
	_dibujar_marcador_jugador(_punto_a_mapa(posicion, mapa_rect, limites))
	if _tipo_zona in ["reino_torres", "reino:froslia"]:
		_dibujar_marcadores_aldeanos(mapa_rect, limites)


func _dibujar_terreno_tilemaps(mapa_rect: Rect2, limites: Rect2) -> void:
	if not is_instance_valid(_zona_fija):
		return

	# El terreno real de Torres vive en TileMapDual. Sus DisplayLayer son
	# TileMapLayer normales, por lo que podemos leer sus celdas sin duplicar
	# ni modificar el sistema de terreno del mundo.
	var capas: Array[Node] = _zona_fija.find_children("*", "TileMapLayer", true, false)
	_ordenar_capas_terreno_mapa(capas)
	for nodo_capa: Node in capas:
		var capa := nodo_capa as TileMapLayer
		if capa == null or capa.tile_set == null:
			continue
		var color_terreno := _obtener_color_capa_terreno(capa)
		var tamano_tile := Vector2(capa.tile_set.tile_size)
		if tamano_tile.x <= 0.0 or tamano_tile.y <= 0.0:
			tamano_tile = Vector2(32.0, 32.0)
		var tamano_mapa := Vector2(
			tamano_tile.x * mapa_rect.size.x / limites.size.x,
			tamano_tile.y * mapa_rect.size.y / limites.size.y
		)
		for celda: Vector2i in capa.get_used_cells():
			var centro_global: Vector2 = capa.to_global(capa.map_to_local(celda))
			var centro_local: Vector2 = _zona_fija.to_local(centro_global)
			var centro_mapa: Vector2 = _punto_a_mapa(centro_local, mapa_rect, limites)
			var rect_celda := Rect2(centro_mapa - tamano_mapa * 0.5, tamano_mapa + Vector2(0.35, 0.35))
			_dibujar_celda_terreno_mapa(rect_celda, color_terreno)


func _dibujar_celda_terreno_mapa(rect_celda: Rect2, color_terreno: Color) -> void:
	draw_rect(rect_celda, color_terreno, true)
	# En niveles de zoom amplios se añade un bisel de un píxel; a escala
	# pequeña se omite para no convertir el mapa en una cuadrícula ruidosa.
	if rect_celda.size.x < 6.0 or rect_celda.size.y < 6.0:
		return
	var borde_superior := Rect2(rect_celda.position, Vector2(rect_celda.size.x, 0.7))
	var borde_izquierdo := Rect2(rect_celda.position, Vector2(0.7, rect_celda.size.y))
	var borde_inferior := Rect2(Vector2(rect_celda.position.x, rect_celda.end.y - 0.7), Vector2(rect_celda.size.x, 0.7))
	var borde_derecho := Rect2(Vector2(rect_celda.end.x - 0.7, rect_celda.position.y), Vector2(0.7, rect_celda.size.y))
	draw_rect(borde_superior, color_terreno.lightened(0.10), true)
	draw_rect(borde_izquierdo, color_terreno.lightened(0.06), true)
	draw_rect(borde_inferior, color_terreno.darkened(0.12), true)
	draw_rect(borde_derecho, color_terreno.darkened(0.08), true)


func _ordenar_capas_terreno_mapa(capas: Array[Node]) -> void:
	# Las capas superpuestas se pintan en el mismo orden visual que sus
	# z_index; así una capa de detalle no queda tapada por una capa base.
	capas.sort_custom(func(a: Node, b: Node) -> bool:
		var capa_a := a as TileMapLayer
		var capa_b := b as TileMapLayer
		if capa_a.z_index != capa_b.z_index:
			return capa_a.z_index < capa_b.z_index
		return capa_a.global_position.y < capa_b.global_position.y
	)


func _obtener_color_capa_terreno(capa: TileMapLayer) -> Color:
	var nodo_actual: Node = capa
	while nodo_actual != null and nodo_actual != _zona_fija:
		var nombre := nodo_actual.name
		if nombre == "TerrenoNieve":
			return Color("#dce5e8")
		if nombre == "TerrenoTierraNevada":
			return Color("#9b8267")
		if nombre.begins_with("TerrainDual_Zone_"):
			var indice_texto := nombre.trim_prefix("TerrainDual_Zone_")
			var indice_zona := indice_texto.to_int()
			match indice_zona:
				0:
					return Color("#526b3d")
				1:
					return Color("#806044")
				2, 7:
					return Color("#77766b")
				3, 9:
					return Color("#b49a62")
				4, 5, 6:
					return Color("#456b78")
				8:
					return Color("#304f32")
		nodo_actual = nodo_actual.get_parent()
	return Color("#526b3d")


func _ordenar_sprites_mapa(sprites: Array[Node]) -> void:
	# El orden de la escena no siempre coincide con la profundidad visual del
	# mundo. Dibujar primero lo que queda más atrás evita cruces arbitrarios.
	sprites.sort_custom(func(a: Node, b: Node) -> bool:
		var sprite_a := a as Sprite2D
		var sprite_b := b as Sprite2D
		if sprite_a.z_index != sprite_b.z_index:
			return sprite_a.z_index < sprite_b.z_index
		return sprite_a.global_position.y < sprite_b.global_position.y
	)


func _dibujar_sprites_mapa(mapa_rect: Rect2, limites: Rect2) -> void:
	if not is_instance_valid(_zona_fija):
		return

	# Reutiliza los sprites que ya forman el reino: casas, castillo, árboles,
	# pozo y postes. Se dibujan a escala de mapa y se excluyen los NPC porque
	# tienen sus propios marcadores dinámicos.
	var sprites: Array[Node] = _zona_fija.find_children("*", "Sprite2D", true, false)
	_ordenar_sprites_mapa(sprites)
	for nodo_sprite: Node in sprites:
		var sprite := nodo_sprite as Sprite2D
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		var ancestro: Node = sprite
		var es_aldeano := false
		while ancestro != null and ancestro != _zona_fija:
			if ancestro.is_in_group("torres_game_npc") or ancestro.is_in_group("froslia_game_npc"):
				es_aldeano = true
				break
			ancestro = ancestro.get_parent()
		if es_aldeano:
			continue

		var posicion_local: Vector2 = _zona_fija.to_local(sprite.global_position)
		if not Rect2(limites.position, limites.size).has_point(posicion_local):
			continue
		var centro_mapa: Vector2 = _punto_a_mapa(posicion_local, mapa_rect, limites)
		var escala_global: Vector2 = sprite.global_scale.abs()
		var tamano_sprite := sprite.texture.get_size() * escala_global
		var tamano_mapa := Vector2(
			tamano_sprite.x * mapa_rect.size.x / limites.size.x,
			tamano_sprite.y * mapa_rect.size.y / limites.size.y
		)
		if tamano_mapa.x < 1.0 or tamano_mapa.y < 1.0:
			continue
		# La transformación del mapa puede tener otra relación de aspecto que el
		# mundo. Ajustar dentro del rectángulo conserva la proporción del sprite.
		var proporcion_sprite := tamano_sprite.x / maxf(tamano_sprite.y, 0.001)
		var rect_sprite := _rect_ajustado_a_proporcion(centro_mapa, tamano_mapa, proporcion_sprite)
		# Un borde cartográfico oscuro común separa las ilustraciones del terreno
		# y reduce la sensación de mezclar sprites sin relación entre sí.
		var usar_marco := rect_sprite.size.x >= 4.0 and rect_sprite.size.y >= 4.0
		if usar_marco:
			var sombra := Rect2(rect_sprite.position + Vector2(0.6, 1.0), rect_sprite.size).grow(0.7)
			draw_rect(sombra, Color("#1b150e", 0.42), true)
			draw_rect(rect_sprite.grow(0.55), Color("#302719", 0.82), true)
		draw_texture_rect(sprite.texture, rect_sprite, false)
		if usar_marco:
			draw_rect(rect_sprite.grow(0.35), Color("#a58a5d", 0.42), false, 0.65)


func _rect_ajustado_a_proporcion(centro: Vector2, tamano_maximo: Vector2, proporcion: float) -> Rect2:
	if tamano_maximo.x <= 0.0 or tamano_maximo.y <= 0.0 or proporcion <= 0.0:
		return Rect2(centro, Vector2.ZERO)
	var tamano := tamano_maximo
	if tamano.x / tamano.y > proporcion:
		tamano.x = tamano.y * proporcion
	else:
		tamano.y = tamano.x / proporcion
	return Rect2(centro - tamano * 0.5, tamano)


func _dibujar_marcadores_aldeanos(mapa_rect: Rect2, limites: Rect2) -> void:
	if not is_instance_valid(_zona_fija):
		return

	var aldeanos: Array[Node] = []
	for grupo_npc in ["torres_game_npc", "froslia_game_npc"]:
		for nodo in get_tree().get_nodes_in_group(grupo_npc):
			if is_instance_valid(nodo) and nodo is Node2D:
				aldeanos.append(nodo)
	aldeanos.sort_custom(func(a: Node, b: Node) -> bool:
		var datos_a: Variant = a.get("datos")
		var datos_b: Variant = b.get("datos")
		var nombre_a: String = str(datos_a.get("nombre", a.name)) if datos_a is Dictionary else a.name
		var nombre_b: String = str(datos_b.get("nombre", b.name)) if datos_b is Dictionary else b.name
		return nombre_a.to_lower() < nombre_b.to_lower()
	)

	for aldeano in aldeanos:
		var posicion_local: Vector2
		var tiene_edificio := (
			bool(aldeano.get_meta("rutina_en_edificio", false))
			or not str(aldeano.get_meta("rutina_edificio_id", "")).strip_edges().is_empty()
		)
		if tiene_edificio and _zona_fija.has_method("obtener_posicion_mapa_npc"):
			var posicion_edificio: Variant = _zona_fija.call("obtener_posicion_mapa_npc", aldeano)
			if posicion_edificio is Vector2:
				posicion_local = posicion_edificio
			else:
				posicion_local = _zona_fija.to_local((aldeano as Node2D).global_position)
		else:
			posicion_local = _zona_fija.to_local((aldeano as Node2D).global_position)
		if not Rect2(limites.position, limites.size).has_point(posicion_local):
			continue

		var punto := _punto_a_mapa(posicion_local, mapa_rect, limites)
		var textura := _obtener_textura_mapa_npc(aldeano)
		if textura == null:
			# Respaldo para NPC que todavía no tengan un sprite asignado.
			draw_circle(punto, 3.0, Color("#21170e"))
			draw_circle(punto, 2.0, Color("#e5bd69"))
			continue

		# El tamaño es deliberadamente pequeño y uniforme para que los sprites
		# se lean como habitantes sin tapar edificios ni caminos del mapa.
		var proporcion := textura.get_size()
		if proporcion.x <= 0.0 or proporcion.y <= 0.0:
			continue
		var escala := minf(8.0 / proporcion.x, 10.0 / proporcion.y)
		var tamano := proporcion * escala
		var rect_sprite := Rect2(punto - tamano * 0.5, tamano)
		# Marco oscuro y sombra fina para que cada retrato se distinga sobre
		# caminos, vegetación y tejados sin reemplazar su apariencia original.
		var rect_marco := rect_sprite.grow(1.0)
		draw_rect(Rect2(rect_marco.position + Vector2(0.5, 1.0), rect_marco.size), Color("#1b150e", 0.7), true)
		draw_rect(rect_marco, Color("#302719"), true)
		draw_rect(rect_marco, Color("#b79a66", 0.9), false, 0.7)
		draw_texture_rect(textura, rect_sprite, false)


func _obtener_textura_mapa_npc(npc: Node) -> Texture2D:
	# Los NPC pueden usar Sprite2D o AnimatedSprite2D. En ambos casos se toma
	# el fotograma visible actual, sin modificar su animación en el mundo.
	var sprites: Array[Node] = npc.find_children("*", "Sprite2D", true, false)
	for nodo_sprite in sprites:
		var sprite := nodo_sprite as Sprite2D
		# El mapa representa también NPC en LOD reducido o temporalmente ocultos.
		# Su Sprite2D conserva la textura aunque el nodo no se dibuje en el mundo.
		if sprite != null and sprite.texture != null:
			return sprite.texture

	var animados: Array[Node] = npc.find_children("*", "AnimatedSprite2D", true, false)
	for nodo_animado in animados:
		var sprite_animado := nodo_animado as AnimatedSprite2D
		if sprite_animado == null:
			continue
		if sprite_animado.sprite_frames == null:
			continue
		var animacion := sprite_animado.animation
		if not sprite_animado.sprite_frames.has_animation(animacion):
			continue
		var fotograma := sprite_animado.frame
		if fotograma >= 0 and fotograma < sprite_animado.sprite_frames.get_frame_count(animacion):
			return sprite_animado.sprite_frames.get_frame_texture(animacion, fotograma)
	return null


func _actualizar_limites_mapa_contenido() -> bool:
	if not is_instance_valid(_zona_fija) or _tipo_zona != "reino_torres":
		return false

	var limites := _limites_mapa_fijo
	for nodo in _zona_fija.find_children("*", "Sprite2D", true, false):
		var sprite := nodo as Sprite2D
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		var ancestro: Node = sprite
		var es_npc := false
		while ancestro != null and ancestro != _zona_fija:
			if ancestro.is_in_group("torres_game_npc"):
				es_npc = true
				break
			ancestro = ancestro.get_parent()
		if es_npc:
			continue

		var rect_sprite := sprite.get_rect()
		var esquinas := [
			rect_sprite.position,
			Vector2(rect_sprite.end.x, rect_sprite.position.y),
			rect_sprite.end,
			Vector2(rect_sprite.position.x, rect_sprite.end.y)
		]
		var limites_sprite := Rect2()
		var primer_punto := true
		for esquina: Vector2 in esquinas:
			var punto := _zona_fija.to_local(sprite.to_global(esquina))
			if primer_punto:
				limites_sprite = Rect2(punto, Vector2.ZERO)
				primer_punto = false
			else:
				limites_sprite = limites_sprite.expand(punto)
		limites = limites.merge(limites_sprite)

	if limites == _limites_mapa_fijo:
		return false
	_limites_mapa_fijo = limites
	return true


func _dibujar_mapa_bosque(mapa_rect: Rect2, limites: Rect2) -> void:
	# La expedición tiene un mapa fijo de 160 x 64 celdas de 32 px.
	# Se representa su anillo boscoso y los senderos definidos por ForestMap.
	draw_rect(mapa_rect, Color("#64734a"), true)
	var ancho_bosque := limites.size.x * 5.0 / 160.0
	var alto_bosque := limites.size.y * 5.0 / 64.0
	draw_rect(Rect2(mapa_rect.position, Vector2(mapa_rect.size.x, mapa_rect.size.y * alto_bosque / limites.size.y)), Color("#29472d"), true)
	draw_rect(Rect2(mapa_rect.position + Vector2(0.0, mapa_rect.size.y - mapa_rect.size.y * alto_bosque / limites.size.y), Vector2(mapa_rect.size.x, mapa_rect.size.y * alto_bosque / limites.size.y)), Color("#29472d"), true)
	draw_rect(Rect2(mapa_rect.position, Vector2(mapa_rect.size.x * ancho_bosque / limites.size.x, mapa_rect.size.y)), Color("#29472d"), true)
	draw_rect(Rect2(mapa_rect.position + Vector2(mapa_rect.size.x - mapa_rect.size.x * ancho_bosque / limites.size.x, 0.0), Vector2(mapa_rect.size.x * ancho_bosque / limites.size.x, mapa_rect.size.y)), Color("#29472d"), true)

	var sendero := PackedVector2Array()
	var puntos_mundo := [
		Vector2(560, 120), Vector2(820, 120), Vector2(1080, 120),
		Vector2(1360, 40), Vector2(1600, -80), Vector2(1800, -160),
		Vector2(2080, -80), Vector2(2380, 20), Vector2(2680, 120),
		Vector2(3100, 120), Vector2(3600, 120), Vector2(4040, 120),
		Vector2(4480, 120)
	]
	for punto in puntos_mundo:
		sendero.append(_punto_a_mapa(punto, mapa_rect, limites))
	draw_polyline(sendero, Color("#9b7950"), 4.0, true)
	draw_polyline(sendero, Color("#c2a477"), 1.2, true)
	var desvio := PackedVector2Array([
		_punto_a_mapa(Vector2(1800, -160), mapa_rect, limites),
		_punto_a_mapa(Vector2(1880, -300), mapa_rect, limites),
		_punto_a_mapa(Vector2(1980, -560), mapa_rect, limites)
	])
	draw_polyline(desvio, Color("#9b7950"), 2.0, true)


func _obtener_limites_vista(mapa_rect: Rect2) -> Rect2:
	if _limites_mapa_fijo.size.x <= 0.0 or _limites_mapa_fijo.size.y <= 0.0:
		return _limites_mapa_fijo
	var tamano := _limites_mapa_fijo.size / _zoom_mapa_fijo
	return Rect2(_centro_mapa_fijo - tamano * 0.5, tamano)


func _limitar_centro_mapa() -> void:
	if _limites_mapa_fijo.size.x <= 0.0:
		return
	var tamano_vista := _limites_mapa_fijo.size / _zoom_mapa_fijo
	var mitad := tamano_vista * 0.5
	_centro_mapa_fijo.x = clampf(_centro_mapa_fijo.x, _limites_mapa_fijo.position.x + mitad.x, _limites_mapa_fijo.end.x - mitad.x)
	_centro_mapa_fijo.y = clampf(_centro_mapa_fijo.y, _limites_mapa_fijo.position.y + mitad.y, _limites_mapa_fijo.end.y - mitad.y)


func _punto_a_mapa(punto: Vector2, mapa_rect: Rect2, limites: Rect2) -> Vector2:
	return mapa_rect.position + Vector2(
		(punto.x - limites.position.x) / limites.size.x * mapa_rect.size.x,
		(punto.y - limites.position.y) / limites.size.y * mapa_rect.size.y
	)


func _dibujar_marcador_jugador(posicion: Vector2) -> void:
	draw_circle(posicion, 4.0, Color("#21170e"))
	draw_circle(posicion, 2.8, Color("#d8b56a"))
	draw_circle(posicion, 1.2, Color("#fff2c2"))



func _dibujar_tile_real(tile: Vector2i, rect: Rect2) -> void:
	# Cada celda explorada se representa con el bioma real del WorldContext.
	# Esta función es la que conecta el mapa procedural con sus datos de terreno.
	var color_zona := _color_zona(tile)
	draw_rect(rect, color_zona, true)

	# Borde discreto para conservar la lectura de cuadrícula cuando hay espacio.
	if rect.size.x >= 6.0 and rect.size.y >= 6.0:
		draw_rect(rect, Color(0.08, 0.055, 0.035, 0.28), false, 0.6)


func _color_zona(tile: Vector2i) -> Color:
	if _world_context == null:
		return Color("#6b5138")

	var zona_variant: int = _world_context.get_zona_at(tile)

	if not zona_variant is int:
		return Color("#6b5138")

	match int(zona_variant):
		0:
			return Color("#65714b")
		1:
			return Color("#806044")
		2:
			return Color("#77716a")
		3:
			return Color("#b5965e")
		4:
			return Color("#537078")
		5:
			return Color("#405c67")
		6:
			return Color("#8f7957")
		7:
			return Color("#b9b7a2")
		8:
			return Color("#254b2c")
		_:
			return Color("#6b5138")
