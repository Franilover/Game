extends Control

class_name WorldMapUI

const MAP_TILE_PIXELS_BASE: float = 8.0
const MAP_TILE_PIXELS_MIN: float = 4.0
const MAP_TILE_PIXELS_MAX: float = 24.0
const VIEW_TILES_X: int = 45
const VIEW_TILES_Y: int = 24
const EXPLORATION_RADIUS: int = 6
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")

var _world_context: WorldContext = null
var _player: Node2D = null
var _explorado: Dictionary = {}
var _tile_size: int = 32
var _ultima_actualizacion: Vector2i = Vector2i(2147483647, 2147483647)
var _texturas: Dictionary = {}
var _zoom: float = 1.0
var _tipo_zona: String = "mundo_abierto"
var _zona_fija: Node2D = null
var _limites_mapa_fijo := Rect2()
var _tiempo_marcadores := 0.0
var _centro_mapa_fijo := Vector2.ZERO
var _zoom_mapa_fijo := 1.0
var _arrastrando_mapa := false
var _ultima_posicion_mouse := Vector2.ZERO
var _touch_pan_index: int = -1
var _ultima_posicion_touch := Vector2.ZERO
var _edificio_hover_id := ""
var _posicion_mouse_hover := Vector2.ZERO
var _ficha_hover: Button = null
var _ficha_hover_contenido: VBoxContainer = null
var _tiempo_refresco_ficha := 0.0
var _tiempo_actualizacion_abismo := 0.0
var _cantidad_celdas_abismo := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_al_salir_mapa)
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
	_limites_mapa_fijo = Rect2()
	if _world_context != null:
		_tile_size = maxi(_world_context.get_tile_size(), 1)
	if _tipo_zona == "reino_torres" and is_instance_valid(_zona_fija):
		_limites_mapa_fijo = Rect2(-1200.0, -700.0, 2400.0, 1400.0)
		_actualizar_limites_mapa_contenido()
	elif _tipo_zona == "reino:froslia":
		# Froslia ocupa 52 × 36 tiles de 32 px, centrados en el origen.
		_limites_mapa_fijo = Rect2(-832.0, -576.0, 1664.0, 1152.0)
	elif _tipo_zona == "expedicion:bosque":
		_limites_mapa_fijo = Rect2(0.0, -1024.0, 5120.0, 2048.0)
	elif _tipo_zona == "expedicion:abismo":
		_actualizar_limites_mapa_abismo()
	_centro_mapa_fijo = _limites_mapa_fijo.get_center()
	_zoom_mapa_fijo = 1.0
	_tiempo_actualizacion_abismo = 0.0
	_cantidad_celdas_abismo = -1
	_ultima_actualizacion = Vector2i(2147483647, 2147483647)
	_refrescar()


func _es_mapa_zona_fija() -> bool:
	return _tipo_zona in ["reino_torres", "reino:froslia", "expedicion:bosque", "expedicion:abismo"]


func _actualizar_limites_mapa_abismo() -> bool:
	if not is_instance_valid(_zona_fija) or not _zona_fija.has_method("obtener_datos_mapa"):
		return false
	var datos_variant: Variant = _zona_fija.call("obtener_datos_mapa")
	if not datos_variant is Dictionary:
		return false
	var datos := datos_variant as Dictionary
	var limites_variant: Variant = datos.get("limites", Rect2())
	if not limites_variant is Rect2:
		return false
	var limites := limites_variant as Rect2
	if limites.size.x <= 0.0 or limites.size.y <= 0.0:
		return false
	var cambio := _limites_mapa_fijo != limites
	if cambio:
		_limites_mapa_fijo = limites
		_centro_mapa_fijo = limites.get_center()
		_limitar_centro_mapa()
	return cambio


func _process(delta: float) -> void:
	if not visible:
		return
	if _tipo_zona == "reino_torres":
		# La búsqueda del sprite bajo el cursor recorre los edificios del mapa.
		# Solo se repite si el cursor se mueve; el refresco de ocupación sigue
		# teniendo su propio intervalo mientras la ficha permanece abierta.
		var mouse_actual := get_local_mouse_position()
		if mouse_actual.distance_squared_to(_posicion_mouse_hover) > 0.25:
			_actualizar_edificio_hover(mouse_actual)
		if not _edificio_hover_id.is_empty():
			_tiempo_refresco_ficha += delta
			if _tiempo_refresco_ficha >= 0.5:
				_tiempo_refresco_ficha = 0.0
				_actualizar_contenido_ficha_hover()
			_posicionar_ficha_hover()
		else:
			_tiempo_refresco_ficha = 0.0
	if _es_mapa_zona_fija():
		if _tipo_zona == "expedicion:abismo":
			_tiempo_actualizacion_abismo += delta
			if _tiempo_actualizacion_abismo >= 0.25:
				_tiempo_actualizacion_abismo = 0.0
				var cambio_limites := _actualizar_limites_mapa_abismo()
				var cantidad_celdas := 0
				if is_instance_valid(_zona_fija) and _zona_fija.has_method("obtener_datos_mapa"):
					var datos_mapa: Dictionary = _zona_fija.call("obtener_datos_mapa")
					var celdas_mapa: Variant = datos_mapa.get("celdas", [])
					if celdas_mapa is Array:
						cantidad_celdas = celdas_mapa.size()
				if cambio_limites or cantidad_celdas != _cantidad_celdas_abismo:
					_cantidad_celdas_abismo = cantidad_celdas
					queue_redraw()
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
			if _tipo_zona == "reino_torres":
				_actualizar_edificio_hover(get_local_mouse_position())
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
				if _tipo_zona == "reino_torres":
					_actualizar_edificio_hover(get_local_mouse_position())
			_ultima_posicion_touch = punto_local
			accept_event()
			return
	if event is InputEventMouseButton:
		var boton := event as InputEventMouseButton
		if boton.button_index == MOUSE_BUTTON_MIDDLE or (boton.button_index == MOUSE_BUTTON_LEFT and _es_mapa_zona_fija()):
			_arrastrando_mapa = boton.pressed
			_ultima_posicion_mouse = boton.position
			if boton.button_index == MOUSE_BUTTON_MIDDLE or boton.pressed:
				accept_event()
			return
		if boton.pressed and (boton.button_index == MOUSE_BUTTON_WHEEL_UP or boton.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var factor := 1.15 if boton.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
			_aplicar_zoom(factor, boton.position)
			accept_event()
			queue_redraw()
			if _tipo_zona == "reino_torres":
				_actualizar_edificio_hover(boton.position)
			return
	elif event is InputEventMouseMotion:
		var movimiento := event as InputEventMouseMotion
		if _arrastrando_mapa:
			var mapa_rect := Rect2(Vector2.ZERO, size)
			if mapa_rect.size.x <= 0.0 or mapa_rect.size.y <= 0.0:
				return
			var limites_vista := _obtener_limites_vista(mapa_rect)
			_centro_mapa_fijo -= Vector2(
				movimiento.relative.x * limites_vista.size.x / mapa_rect.size.x,
				movimiento.relative.y * limites_vista.size.y / mapa_rect.size.y
			)
			_limitar_centro_mapa()
			accept_event()
			queue_redraw()
			if _tipo_zona == "reino_torres":
				_actualizar_edificio_hover(movimiento.position)
			return
		if _es_mapa_zona_fija():
			_actualizar_edificio_hover(movimiento.position)
	elif event is InputEventMagnifyGesture:
		var gesto := event as InputEventMagnifyGesture
		_aplicar_zoom(gesto.factor)
		accept_event()
		queue_redraw()
		if _tipo_zona == "reino_torres":
			_actualizar_edificio_hover(get_local_mouse_position())
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			accept_event()


func _actualizar_edificio_hover(posicion: Vector2) -> void:
	var posicion_anterior := _posicion_mouse_hover
	_posicion_mouse_hover = posicion
	var nuevo_id := ""
	var mapa_rect := Rect2(Vector2.ZERO, size)
	if mapa_rect.has_point(posicion) and is_instance_valid(_zona_fija):
		var limites := _obtener_limites_vista(mapa_rect)
		if limites.size.x > 0.0 and limites.size.y > 0.0:
			# La detección se hace contra los mismos rectángulos de pantalla que
			# dibuja el mapa. Así no diverge por el ajuste de proporción del canvas.
			nuevo_id = _obtener_edificio_mapa_bajo_cursor(posicion, mapa_rect, limites)
	if nuevo_id != _edificio_hover_id:
		_edificio_hover_id = nuevo_id
		_tiempo_refresco_ficha = 0.0
		if _edificio_hover_id.is_empty():
			if is_instance_valid(_ficha_hover):
				_ficha_hover.hide()
		else:
			_actualizar_contenido_ficha_hover()
			if is_instance_valid(_ficha_hover):
				_ficha_hover.show()
		queue_redraw()
	if posicion.distance_squared_to(posicion_anterior) > 0.25:
		_posicionar_ficha_hover()


func _al_salir_mapa() -> void:
	if not _edificio_hover_id.is_empty():
		_edificio_hover_id = ""
		_tiempo_refresco_ficha = 0.0
		if is_instance_valid(_ficha_hover):
			_ficha_hover.hide()
		queue_redraw()


func _aplicar_zoom(factor: float, punto_ancla: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if _es_mapa_zona_fija():
		var mapa_rect := Rect2(Vector2.ZERO, size)
		if mapa_rect.size.x > 0.0 and mapa_rect.size.y > 0.0:
			var limites_antes := _obtener_limites_vista(mapa_rect)
			var ancla := mapa_rect.get_center()
			if mapa_rect.has_point(punto_ancla):
				ancla = punto_ancla
			var proporcion := Vector2(
				(ancla.x - mapa_rect.position.x) / mapa_rect.size.x,
				(ancla.y - mapa_rect.position.y) / mapa_rect.size.y
			)
			var punto_mundo := limites_antes.position + proporcion * limites_antes.size
			_zoom_mapa_fijo = clampf(_zoom_mapa_fijo * factor, 1.0, 5.0)
			var limites_despues := _obtener_limites_vista(mapa_rect)
			_centro_mapa_fijo = punto_mundo - (proporcion - Vector2(0.5, 0.5)) * limites_despues.size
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
	if _tipo_zona == "expedicion:abismo":
		_dibujar_mapa_abismo(mapa_rect, limites)
		_dibujar_marcador_jugador(_punto_a_mapa(_zona_fija.to_local(_player.global_position), mapa_rect, limites) if is_instance_valid(_player) and is_instance_valid(_zona_fija) else _punto_a_mapa(limites.get_center(), mapa_rect, limites))
		return

	# Torres, Froslia y el bosque de expedición comparten el mismo camino
	# de render: reutilizar las celdas y atlas de sus TileMap/TileMapDual.
	_dibujar_terreno_tilemaps(mapa_rect, limites)
	_dibujar_sprites_mapa(mapa_rect, limites)

	var posicion := limites.get_center()
	if is_instance_valid(_player) and is_instance_valid(_zona_fija):
		posicion = _zona_fija.to_local(_player.global_position)
	_dibujar_marcador_jugador(_punto_a_mapa(posicion, mapa_rect, limites))
	if _tipo_zona in ["reino_torres", "reino:froslia"]:
		_dibujar_marcadores_aldeanos(mapa_rect, limites)


func _dibujar_mapa_abismo(mapa_rect: Rect2, limites: Rect2) -> void:
	if not is_instance_valid(_zona_fija) or not _zona_fija.has_method("obtener_datos_mapa"):
		return
	var datos_variant: Variant = _zona_fija.call("obtener_datos_mapa")
	if not datos_variant is Dictionary:
		return
	var datos := datos_variant as Dictionary
	var celdas_variant: Variant = datos.get("celdas", [])
	if not celdas_variant is Array:
		return
	var escala := Vector2(mapa_rect.size.x / limites.size.x, mapa_rect.size.y / limites.size.y)
	var tamano_celda := Vector2(32.0, 32.0) * escala
	for celda_variant in celdas_variant:
		if not celda_variant is Vector2i:
			continue
		var celda := celda_variant as Vector2i
		var centro_mundo := Vector2(celda) * 32.0
		var centro_mapa := _punto_a_mapa(centro_mundo, mapa_rect, limites)
		var rect := Rect2(centro_mapa - tamano_celda * 0.5, tamano_celda).grow(0.15)
		draw_rect(rect, Color("#77716a"), true)
		if tamano_celda.x >= 2.0 and tamano_celda.y >= 2.0:
			draw_rect(rect, Color("#4b4944", 0.38), false, 0.45)

	# Los contornos de las salas ayudan a distinguir cámaras y corredores
	# sin añadir iconos ni etiquetas sobre el terreno.
	var salas_variant: Variant = datos.get("salas", [])
	if salas_variant is Array:
		for sala_rect_variant in salas_variant:
			if sala_rect_variant is not Rect2:
				continue
			var sala_rect := sala_rect_variant as Rect2
			var superior_izquierda := _punto_a_mapa(sala_rect.position, mapa_rect, limites)
			var inferior_derecha := _punto_a_mapa(sala_rect.end, mapa_rect, limites)
			draw_rect(Rect2(superior_izquierda, inferior_derecha - superior_izquierda), Color("#a58a5d", 0.55), false, 1.0)
	var sala_actual_variant: Variant = datos.get("sala_actual", Rect2())
	if sala_actual_variant is Rect2:
		var sala_actual := sala_actual_variant as Rect2
		var inicio := _punto_a_mapa(sala_actual.position, mapa_rect, limites)
		var fin := _punto_a_mapa(sala_actual.end, mapa_rect, limites)
		draw_rect(Rect2(inicio, fin - inicio), Color("#e4c27c"), false, 2.0)


func _dibujar_terreno_tilemaps(mapa_rect: Rect2, limites: Rect2) -> void:
	if not is_instance_valid(_zona_fija):
		return

	# Dibujar las texturas compuestas que ya genera TileMapDual. No se
	# reconstruye el terreno ni se sustituye por bloques de color: se leen
	# sus DisplayLayer y se copian las regiones exactas de sus atlas.
	var capas: Array[Node] = _zona_fija.find_children("*", "TileMapLayer", true, false)
	_ordenar_capas_terreno_mapa(capas)
	var escala_mapa := Vector2(
		mapa_rect.size.x / maxf(limites.size.x, 0.001),
		mapa_rect.size.y / maxf(limites.size.y, 0.001)
	)
	for nodo_capa: Node in capas:
		var capa := nodo_capa as TileMapLayer
		if capa == null or capa.tile_set == null or capa is TileMapDual:
			continue
		for celda: Vector2i in capa.get_used_cells():
			var centro_global: Vector2 = capa.to_global(capa.map_to_local(celda))
			var centro_local: Vector2 = _zona_fija.to_local(centro_global)
			if not limites.has_point(centro_local):
				continue
			var datos_celda := _obtener_datos_textura_celda(capa, celda)
			if datos_celda.is_empty():
				continue
			var textura := datos_celda.get("texture") as Texture2D
			var region: Rect2 = datos_celda.get("region", Rect2())
			if textura == null or region.size.x <= 0.0 or region.size.y <= 0.0:
				continue
			var tamano_destino := region.size * escala_mapa
			var origen_textura: Vector2 = datos_celda.get("texture_origin", Vector2.ZERO)
			var centro_mapa := _punto_a_mapa(centro_local, mapa_rect, limites)
			var rect_destino := Rect2(
				centro_mapa - tamano_destino * 0.5 + origen_textura * escala_mapa,
				tamano_destino
			)
			# El redondeo individual de cada celda dejaba huecos de 1 px en
			# escalas fraccionarias. Un solapamiento subpíxel cubre esas juntas.
			draw_texture_rect_region(textura, _expandir_rect_terreno(rect_destino), region)


func _expandir_rect_terreno(rect: Rect2) -> Rect2:
	return rect.grow(0.5)


func _obtener_datos_textura_celda(capa: TileMapLayer, celda: Vector2i) -> Dictionary:
	if capa == null or capa.tile_set == null:
		return {}
	var source_id := capa.get_cell_source_id(celda)
	if source_id < 0:
		return {}
	var fuente := capa.tile_set.get_source(source_id) as TileSetAtlasSource
	if fuente == null:
		return {}
	var atlas_coords := capa.get_cell_atlas_coords(celda)
	if not fuente.has_tile(atlas_coords):
		return {}
	var textura := fuente.texture
	var region_i: Rect2i = fuente.get_tile_texture_region(atlas_coords)
	var region := Rect2(Vector2(region_i.position), Vector2(region_i.size))
	if textura == null or region.size.x <= 0.0 or region.size.y <= 0.0:
		return {}
	var tile_data := fuente.get_tile_data(atlas_coords, capa.get_cell_alternative_tile(celda))
	var origen_textura := Vector2(tile_data.texture_origin) if tile_data != null else Vector2.ZERO
	return {
		"texture": textura,
		"region": region,
		"texture_origin": origen_textura,
	}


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
		# Mantener el sprite original sin placas, fondos ni marcos añadidos.
		draw_texture_rect(sprite.texture, _ajustar_rect_pixel_art(rect_sprite), false)


func _ajustar_rect_pixel_art(rect: Rect2) -> Rect2:
	var posicion := Vector2(roundf(rect.position.x), roundf(rect.position.y))
	var tamano := Vector2(maxf(roundf(rect.size.x), 1.0), maxf(roundf(rect.size.y), 1.0))
	return Rect2(posicion, tamano)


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
			continue

		var tamano := _obtener_tamano_marcador_npc(textura, mapa_rect, limites, aldeano)
		if tamano.x <= 0.0 or tamano.y <= 0.0:
			continue
		var rect_sprite := Rect2(punto - tamano * 0.5, tamano)
		# La imagen frontal permanece estática aunque el NPC camine o cambie
		# de dirección en el mundo. Su tamaño acompaña al zoom del terreno.
		draw_texture_rect(textura, _ajustar_rect_pixel_art(rect_sprite), false)


func _obtener_textura_mapa_npc(npc: Node) -> Texture2D:
	if npc == null or not is_instance_valid(npc):
		return null
	# Creature conserva la textura frontal original incluso mientras su
	# Sprite2D usa temporalmente una hoja de caminata de varios fotogramas.
	if npc.has_method("obtener_textura_mapa_frente"):
		var textura_frontal: Variant = npc.call("obtener_textura_mapa_frente")
		if textura_frontal is Texture2D:
			return textura_frontal as Texture2D
	# Respaldo para NPC que todavía no exponen la API de pose frontal.
	for nodo_sprite in npc.find_children("*", "Sprite2D", true, false):
		var sprite := nodo_sprite as Sprite2D
		if sprite == null or sprite.texture == null:
			continue
		if sprite.hframes > 1 or sprite.vframes > 1:
			continue
		return sprite.texture
	return null


func _obtener_tamano_marcador_npc(
	textura: Texture2D,
	mapa_rect: Rect2,
	limites: Rect2,
	npc: Node2D
) -> Vector2:
	if textura == null or textura.get_width() <= 0 or textura.get_height() <= 0:
		return Vector2.ZERO
	if mapa_rect.size.y <= 0.0 or limites.size.y <= 0.0:
		return Vector2.ZERO
	var escala_entidad := absf(npc.global_scale.y) if is_instance_valid(npc) else 1.0
	var alto_mapa := 48.0 * escala_entidad * mapa_rect.size.y / limites.size.y
	# Evita que desaparezca a escala de vista general o tape el mapa al máximo zoom.
	alto_mapa = clampf(alto_mapa, 8.0, 48.0)
	var proporcion := float(textura.get_width()) / float(textura.get_height())
	return Vector2(alto_mapa * proporcion, alto_mapa)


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


func _obtener_edificio_mapa_bajo_cursor(posicion_cursor: Vector2, mapa_rect: Rect2, limites: Rect2) -> String:
	if not is_instance_valid(_zona_fija) or not _zona_fija.has_method("obtener_id_edificio_mapa_por_sprite"):
		return ""
	var sprites: Array[Node] = _zona_fija.find_children("*", "Sprite2D", true, false)
	_ordenar_sprites_mapa(sprites)
	var edificio_id := ""
	for nodo_sprite: Node in sprites:
		var sprite := nodo_sprite as Sprite2D
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			continue
		var ancestro: Node = sprite
		var es_npc := false
		while ancestro != null and ancestro != _zona_fija:
			if ancestro.is_in_group("torres_game_npc") or ancestro.is_in_group("froslia_game_npc"):
				es_npc = true
				break
			ancestro = ancestro.get_parent()
		if es_npc:
			continue
		var posicion_local := _zona_fija.to_local(sprite.global_position)
		if not limites.has_point(posicion_local):
			continue
		var centro_mapa := _punto_a_mapa(posicion_local, mapa_rect, limites)
		var tamano_sprite := sprite.texture.get_size() * sprite.global_scale.abs()
		var tamano_mapa := Vector2(
			tamano_sprite.x * mapa_rect.size.x / limites.size.x,
			tamano_sprite.y * mapa_rect.size.y / limites.size.y
		)
		if tamano_mapa.x < 1.0 or tamano_mapa.y < 1.0:
			continue
		var proporcion_sprite := tamano_sprite.x / maxf(tamano_sprite.y, 0.001)
		var rect_sprite := _rect_ajustado_a_proporcion(centro_mapa, tamano_mapa, proporcion_sprite)
		if _ajustar_rect_pixel_art(rect_sprite).has_point(posicion_cursor):
			var id_variant: Variant = _zona_fija.call("obtener_id_edificio_mapa_por_sprite", sprite)
			if not str(id_variant).is_empty():
				edificio_id = str(id_variant)
	return edificio_id


func _crear_ficha_hover() -> void:
	if is_instance_valid(_ficha_hover):
		return
	_ficha_hover = Button.new()
	_ficha_hover.name = "FichaEdificioHover"
	_ficha_hover.text = ""
	_ficha_hover.focus_mode = Control.FOCUS_NONE
	_ficha_hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ficha_hover.z_index = 1000
	_ficha_hover.hide()
	PIXEL_UI_THEME.apply(_ficha_hover, false)
	# Aplicar el tema primero: así cualquier estilo no puede pisar el tamaño
	# mínimo que mantiene el título dentro del fondo.
	_ficha_hover.custom_minimum_size = Vector2(284.0, 34.0)
	_ficha_hover.size = _ficha_hover.custom_minimum_size
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 9)
	margen.add_theme_constant_override("margin_top", 8)
	margen.add_theme_constant_override("margin_right", 9)
	margen.add_theme_constant_override("margin_bottom", 8)
	margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ficha_hover.add_child(margen)
	_ficha_hover_contenido = VBoxContainer.new()
	_ficha_hover_contenido.add_theme_constant_override("separation", 4)
	_ficha_hover_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ficha_hover_contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_child(_ficha_hover_contenido)
	add_child(_ficha_hover)


func _actualizar_contenido_ficha_hover() -> void:
	if _edificio_hover_id.is_empty():
		return
	_crear_ficha_hover()
	if not is_instance_valid(_ficha_hover_contenido):
		return
	for hijo in _ficha_hover_contenido.get_children():
		_ficha_hover_contenido.remove_child(hijo)
		hijo.queue_free()

	var info: Dictionary = {}
	if is_instance_valid(_zona_fija) and _zona_fija.has_method("obtener_info_edificio_mapa"):
		var info_variant: Variant = _zona_fija.call("obtener_info_edificio_mapa", _edificio_hover_id)
		if info_variant is Dictionary:
			info = info_variant
	var titulo := Label.new()
	titulo.text = str(info.get("nombre", _edificio_hover_id.replace("_", " ").capitalize()))
	titulo.add_theme_font_size_override("font_size", 12)
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ficha_hover_contenido.add_child(titulo)

	# La primera fila identifica a residentes o trabajadores. Esos mismos
	# NPC no deben repetirse en «Dentro»: su opacidad ya indica su presencia.
	var es_vivienda := bool(info.get("es_vivienda", false))
	var clave_primaria := "residentes" if es_vivienda else "trabajadores"
	var etiqueta_primaria := "Residentes" if es_vivienda else "Trabaja aquí"
	var clave_opacidad := "dentro" if es_vivienda else "trabajando"
	var principales := _filtrar_personajes_retrato(info.get(clave_primaria, []))
	var ids_principales: Dictionary = {}
	for personaje: Dictionary in principales:
		var npc := personaje.get("npc") as Node
		if is_instance_valid(npc):
			ids_principales[npc.get_instance_id()] = true

	var tiene_primarios := _agregar_seccion_retratos(_ficha_hover_contenido, etiqueta_primaria, principales, clave_opacidad)
	var dentro_sin_repetir := _filtrar_personajes_retrato(info.get("dentro", []), ids_principales)
	var tiene_dentro := _agregar_seccion_retratos(_ficha_hover_contenido, "Dentro:", dentro_sin_repetir, "dentro")

	# Medimos por filas reales, no por el mínimo transitorio del árbol UI.
	# El título siempre conserva su fondo; cada bloque añade su propia altura.
	var alto := 34.0
	if tiene_primarios:
		alto += 70.0
	if tiene_dentro:
		alto += 70.0
	_ficha_hover.custom_minimum_size = Vector2(284.0, alto)
	_ficha_hover.size = Vector2(284.0, alto)
	_ficha_hover_contenido.custom_minimum_size = Vector2(266.0, alto - 16.0)
	_ficha_hover_contenido.queue_sort()
	_posicionar_ficha_hover()


func _filtrar_personajes_retrato(personajes_variant: Variant, excluidos: Dictionary = {}) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	var vistos: Dictionary = excluidos.duplicate()
	if not personajes_variant is Array:
		return resultado
	for personaje_variant in personajes_variant:
		if not personaje_variant is Dictionary:
			continue
		var personaje: Dictionary = personaje_variant
		var npc := personaje.get("npc") as Node
		if not is_instance_valid(npc):
			continue
		var id_npc := npc.get_instance_id()
		if vistos.has(id_npc) or _obtener_textura_retrato_head(npc) == null:
			continue
		vistos[id_npc] = true
		resultado.append(personaje)
	return resultado


func _agregar_seccion_retratos(
	contenedor: VBoxContainer,
	etiqueta: String,
	personajes: Array[Dictionary],
	clave_presencia: String
) -> bool:
	if personajes.is_empty():
		return false
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for personaje: Dictionary in personajes:
		var npc := personaje.get("npc") as Node
		var textura := _obtener_textura_retrato_head(npc)
		if textura == null:
			continue
		fila.add_child(_crear_boton_retrato(textura, bool(personaje.get(clave_presencia, false)), str(personaje.get("nombre", ""))))
	if fila.get_child_count() == 0:
		fila.free()
		return false

	var titulo := Label.new()
	titulo.text = etiqueta
	titulo.add_theme_font_size_override("font_size", 10)
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenedor.add_child(titulo)

	var desplazamiento := ScrollContainer.new()
	desplazamiento.custom_minimum_size = Vector2(252.0, 50.0)
	desplazamiento.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desplazamiento.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	desplazamiento.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desplazamiento.mouse_filter = Control.MOUSE_FILTER_STOP
	desplazamiento.add_child(fila)
	contenedor.add_child(desplazamiento)
	return true

func _obtener_textura_retrato_head(npc: Node) -> Texture2D:
	if not is_instance_valid(npc) or not npc.has_method("obtener_textura_retrato_head"):
		return null
	var textura_variant: Variant = npc.call("obtener_textura_retrato_head")
	return textura_variant as Texture2D if textura_variant is Texture2D else null


func _crear_boton_retrato(textura: Texture2D, dentro: bool, nombre: String) -> Button:
	var boton := Button.new()
	boton.custom_minimum_size = Vector2(46.0, 46.0)
	boton.size = Vector2(46.0, 46.0)
	boton.text = ""
	boton.focus_mode = Control.FOCUS_NONE
	boton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.set_meta("personaje_nombre", nombre)
	var estilo: StyleBoxTexture = PIXEL_UI_THEME.button_surface_style()
	if estilo != null:
		boton.add_theme_stylebox_override("normal", estilo)
		boton.add_theme_stylebox_override("hover", estilo)
		boton.add_theme_stylebox_override("pressed", estilo)
		boton.add_theme_stylebox_override("disabled", estilo)
	var retrato := TextureRect.new()
	retrato.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	retrato.offset_left = 4.0
	retrato.offset_top = 4.0
	retrato.offset_right = -4.0
	retrato.offset_bottom = -4.0
	retrato.texture = textura
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	retrato.modulate = Color(1.0, 1.0, 1.0, _opacidad_retrato_mapa(dentro))
	retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(retrato)
	return boton


func _opacidad_retrato_mapa(dentro: bool) -> float:
	return 1.0 if dentro else 0.35


func _posicionar_ficha_hover() -> void:
	if not is_instance_valid(_ficha_hover) or not _ficha_hover.visible:
		return
	var margen := 8.0
	var ancho := maxf(_ficha_hover.size.x, 284.0)
	var alto := _ficha_hover.size.y
	var posicion := _posicion_mouse_hover + Vector2(14.0, 14.0)
	if posicion.x + ancho > size.x - margen:
		posicion.x = _posicion_mouse_hover.x - ancho - 14.0
	if posicion.y + alto > size.y - margen:
		posicion.y = size.y - alto - margen
	posicion.x = clampf(posicion.x, margen, maxf(margen, size.x - ancho - margen))
	posicion.y = clampf(posicion.y, margen, maxf(margen, size.y - alto - margen))
	_ficha_hover.position = posicion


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
