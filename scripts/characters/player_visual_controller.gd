extends RefCounted
class_name PlayerVisualController

## Presentación compartida del jugador para el mundo libre y las expediciones.
## El perfil adapta la orientación; las capas, el equipo y los ataques se reutilizan.

const EQUIPMENT_ANIMATOR_SCRIPT: Script = preload("res://scripts/characters/player_equipment_animation_controller.gd")
const ITEM_ICON_RESOLVER_SCRIPT: Script = preload("res://scripts/ui/item_icon_resolver.gd")
const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/characters/character_appearance.gd")
const SHARED_ASSET_LIBRARY: Script = preload("res://scripts/shared/assets/shared_asset_library.gd")
const WALK_FRONT_FRAME_SIZE := Vector2i(32, 48)
const WALK_FRONT_FRAME_COUNT := 6
const WALK_FRONT_FPS := 8.0
const WALK_FRONT_SHEET_PATH := "res://assets/art/kingdom/Torres/Personajes/customization/animaciones/Caminando_Frente-sheet.png"
const WALK_BACK_SHEET_PATH := "res://assets/art/kingdom/Torres/Personajes/customization/animaciones/Caminando_Atras-sheet.png"
const WALK_SIDE_SHEET_PATH := "res://assets/art/kingdom/Torres/Personajes/customization/animaciones/Caminando_Izquierda-sheet.png"
const FALL_FRONT_PATH := "res://assets/art/kingdom/Torres/Personajes/customization/animaciones/callendo.png"
const FALL_LEFT_PATH := "res://assets/art/kingdom/Torres/Personajes/customization/animaciones/callendo_izquierda.png"
const RUN_ANIMATION_SPEED := 1.6

var visual: Node2D = null
var facing_marker: Control = null
var animation_player: AnimationPlayer = null
var sprite: Sprite2D = null
var sprite_idle: Texture2D = null
var _sprite_idle_catalogo: Texture2D = null
var sprite_walk_left: Texture2D = null
var sprite_walk_back: Texture2D = null
var sprite_walk_front_sheet: Texture2D = null
var sprite_walk_back_sheet: Texture2D = null
var sprite_walk_side_sheet: Texture2D = null
var sprite_fall_front: Texture2D = null
var sprite_fall_left: Texture2D = null
var _presentacion_caida_activa: bool = false
var _walk_front_frame: int = 0
var _walk_front_timer: float = 0.0
var _walk_front_activo: bool = false
var _mantener_orientacion_accion: bool = false
var perfil_renderizado: String = "top_down"

var _equipment_animator = null
var _equipo_sprites: Dictionary = {}
var _armadura_sprites: Dictionary = {}
var _armadura_datos: Dictionary = {}
var _equipo_datos: Dictionary = {}
var _equipo_oculto: bool = false
var _equipo_restore_tween: Tween = null
var _tween_comida: Tween = null
var _sprite_comida: Sprite2D = null
var facing: Vector2 = Vector2.DOWN
var _fase_movimiento: float = 0.0
var _mezcla_movimiento: float = 0.0
var _impacto_aterrizaje: float = 0.0
var _dash_visual_tween: Tween = null


func configurar(
	nuevo_visual: Node2D,
	nuevo_marker: Control,
	nueva_animacion: AnimationPlayer,
	nuevo_perfil: String = "top_down"
) -> void:
	visual = nuevo_visual
	facing_marker = nuevo_marker
	animation_player = nueva_animacion
	perfil_renderizado = nuevo_perfil
	sprite = visual.get_node_or_null("Sprite2D") as Sprite2D if is_instance_valid(visual) else null
	_equipment_animator = EQUIPMENT_ANIMATOR_SCRIPT.new()
	_equipment_animator.configurar(visual, sprite)
	sprite_idle = CHARACTER_APPEARANCE_SCRIPT.obtener_textura_sprite("idle_front")
	_sprite_idle_catalogo = sprite_idle
	sprite_walk_left = CHARACTER_APPEARANCE_SCRIPT.obtener_textura_sprite("walk_left")
	sprite_walk_back = CHARACTER_APPEARANCE_SCRIPT.obtener_textura_sprite("walk_back")
	sprite_walk_front_sheet = SHARED_ASSET_LIBRARY.textura(WALK_FRONT_SHEET_PATH)
	sprite_walk_back_sheet = SHARED_ASSET_LIBRARY.textura(WALK_BACK_SHEET_PATH)
	sprite_walk_side_sheet = SHARED_ASSET_LIBRARY.textura(WALK_SIDE_SHEET_PATH)
	_cargar_texturas_caida()
	if is_instance_valid(sprite):
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if sprite.texture == null:
			sprite.texture = sprite_idle
	CHARACTER_APPEARANCE_SCRIPT.sincronizar_capas(visual)


func _cargar_texturas_caida() -> void:
	# Los PNG nuevos no tienen metadatos .import. Cargarlos como Image evita
	# que GDScript dependa de un recurso importado que aún no existe.
	var imagen_frontal := Image.load_from_file(ProjectSettings.globalize_path(FALL_FRONT_PATH))
	if imagen_frontal != null and not imagen_frontal.is_empty():
		sprite_fall_front = ImageTexture.create_from_image(imagen_frontal)
	else:
		push_warning("No se pudo cargar la textura de caída frontal: " + FALL_FRONT_PATH)
	var imagen_lateral := Image.load_from_file(ProjectSettings.globalize_path(FALL_LEFT_PATH))
	if imagen_lateral != null and not imagen_lateral.is_empty():
		sprite_fall_left = ImageTexture.create_from_image(imagen_lateral)
	else:
		push_warning("No se pudo cargar la textura de caída lateral: " + FALL_LEFT_PATH)


func aplicar_apariencia(apariencia: Dictionary, skin_path: String = "") -> void:
	if not is_instance_valid(visual):
		return
	var textura_personaje: Texture2D = SHARED_ASSET_LIBRARY.textura(skin_path) if not skin_path.strip_edges().is_empty() else null
	sprite_idle = textura_personaje if textura_personaje != null else _sprite_idle_catalogo
	if is_instance_valid(sprite):
		sprite.texture = sprite_idle
	CHARACTER_APPEARANCE_SCRIPT.aplicar_capas(visual, apariencia)
	CHARACTER_APPEARANCE_SCRIPT.actualizar_cabello_direccion(visual, facing)
	CHARACTER_APPEARANCE_SCRIPT.sincronizar_capas(visual)


## Añade inercia visual sutil a todo el conjunto del personaje.
## Se aplica al nodo Visual para que cuerpo, cabello, ropa y equipo se muevan juntos.
func registrar_aterrizaje() -> void:
	_impacto_aterrizaje = 1.0


func actualizar_movimiento_secundario(
	delta: float,
	velocidad: Vector2,
	estado: int,
	posicion_base: Vector2,
	escala_base: Vector2
) -> void:
	if not is_instance_valid(visual) or estado == 3 or estado == 4:
		return

	var rapidez := velocidad.length()
	var moviendose := rapidez > 5.0
	_mezcla_movimiento = move_toward(_mezcla_movimiento, 1.0 if moviendose else 0.0, delta * (8.0 if moviendose else 5.0))

	if moviendose:
		var ritmo := lerpf(7.0, 11.0, clampf(rapidez / 150.0, 0.0, 1.0))
		_fase_movimiento = fposmod(_fase_movimiento + delta * ritmo, TAU)
	else:
		_fase_movimiento = fposmod(_fase_movimiento + delta * 1.8, TAU)

	_impacto_aterrizaje = move_toward(_impacto_aterrizaje, 0.0, delta * 8.0)
	var paso := sin(_fase_movimiento)
	var respiracion := sin(_fase_movimiento * 0.5 + 0.6)
	var rebote := absf(paso) * 1.05 * _mezcla_movimiento
	var balanceo := sin(_fase_movimiento * 0.5) * 0.45 * _mezcla_movimiento
	var inclinacion := clampf(velocidad.x / 180.0, -0.035, 0.035) * _mezcla_movimiento

	visual.position = posicion_base + Vector2(balanceo, -rebote - respiracion * 0.28 * (1.0 - _mezcla_movimiento))
	var compresion := absf(paso) * 0.012 * _mezcla_movimiento
	var respiracion_escala := respiracion * 0.006 * (1.0 - _mezcla_movimiento)
	var impacto_x := _impacto_aterrizaje * 0.045
	var impacto_y := _impacto_aterrizaje * 0.065
	visual.scale = Vector2(
		escala_base.x * (1.0 + compresion + respiracion_escala + impacto_x),
		escala_base.y * (1.0 - compresion + respiracion_escala - impacto_y)
	)
	visual.rotation = inclinacion


## Deformación breve y estela compartida para dash del mundo y Saltus.
func registrar_dash(direccion: Vector2) -> void:
	if not is_instance_valid(visual):
		return
	var rumbo := _normalizar_direccion(direccion)
	facing = rumbo
	if is_instance_valid(_dash_visual_tween):
		_dash_visual_tween.kill()
	var escala_base := visual.scale
	var inclinacion := clampf(-rumbo.y * 0.07, -0.07, 0.07)
	var escala_dash := Vector2(1.18, 0.86) if absf(rumbo.x) >= absf(rumbo.y) else Vector2(0.86, 1.18)
	_dash_visual_tween = visual.create_tween()
	_dash_visual_tween.set_parallel(true)
	_dash_visual_tween.tween_property(
		visual, "scale",
		escala_base * escala_dash, 0.045
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dash_visual_tween.tween_property(visual, "rotation", inclinacion, 0.045)
	_dash_visual_tween.chain().tween_property(visual, "scale", escala_base, 0.11)
	_dash_visual_tween.parallel().tween_property(visual, "rotation", 0.0, 0.11)


func crear_estela_dash() -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or not is_instance_valid(visual):
		return
	var fantasma := Sprite2D.new()
	fantasma.name = "DashAfterimage"
	fantasma.texture = sprite.texture
	fantasma.region_enabled = sprite.region_enabled
	fantasma.region_rect = sprite.region_rect
	fantasma.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fantasma.flip_h = sprite.flip_h
	fantasma.flip_v = sprite.flip_v
	fantasma.centered = sprite.centered
	fantasma.offset = sprite.offset
	fantasma.z_as_relative = false
	fantasma.z_index = maxi(visual.z_index - 1, -4096)
	fantasma.global_position = sprite.global_position
	fantasma.global_rotation = sprite.global_rotation
	fantasma.global_scale = sprite.global_scale
	fantasma.modulate = Color(0.72, 0.94, 1.0, 0.34)
	var destino: Node = visual.get_tree().current_scene if visual.get_tree().current_scene != null else visual.get_parent()
	if not is_instance_valid(destino):
		return
	destino.add_child(fantasma)
	var tween := fantasma.create_tween()
	tween.set_parallel(true)
	tween.tween_property(fantasma, "modulate:a", 0.0, 0.16)
	tween.tween_property(fantasma, "global_position", fantasma.global_position - facing * 5.0, 0.16)
	tween.chain().tween_callback(fantasma.queue_free)


## Reproduce el spritesheet frontal sin depender de las animaciones del creador de skins.
func actualizar_animacion_frontal(delta: float, estado: int, direccion: Vector2) -> void:
	if not is_instance_valid(sprite):
		return
	var orientacion := _obtener_direccion(direccion)
	var textura_animacion: Texture2D = null
	var invertir_horizontal := false
	# Los tres spritesheets cubren caminar y correr; el lateral también se
	# reutiliza durante el salto para mantener la misma silueta y dirección.
	if estado == 1 or estado == 2 or estado == 3 or estado == 4:
		match orientacion:
			"down":
				textura_animacion = sprite_walk_front_sheet
			"up":
				textura_animacion = sprite_walk_back_sheet
			"side":
				textura_animacion = sprite_walk_side_sheet
				invertir_horizontal = direccion.x > 0.0
	if textura_animacion == null:
		if _walk_front_activo:
			_walk_front_activo = false
			sprite.region_enabled = false
			sprite.flip_h = false
			_actualizar_sprite_direccional(estado, direccion)
		# Aunque falte un sheet de acción, nunca mostrar todas las capas animadas
		# a la vez: se conserva únicamente el sprite base como fallback.
		_establecer_capas_personaje_visibles(not (estado == 3 or estado == 4))
		return
	if not _walk_front_activo or sprite.texture != textura_animacion:
		_walk_front_activo = true
		_walk_front_frame = 0
		_walk_front_timer = 0.0
		sprite.texture = textura_animacion
		sprite.region_enabled = true
		_actualizar_region_frontal()
	sprite.flip_h = invertir_horizontal
	_establecer_capas_personaje_visibles(false)
	var velocidad_animacion := WALK_FRONT_FPS
	if estado == 2:
		velocidad_animacion *= RUN_ANIMATION_SPEED
	_walk_front_timer += delta
	var duracion_frame := 1.0 / velocidad_animacion
	while _walk_front_timer >= duracion_frame:
		_walk_front_timer -= duracion_frame
		_walk_front_frame = (_walk_front_frame + 1) % WALK_FRONT_FRAME_COUNT
		_actualizar_region_frontal()

func _actualizar_region_frontal() -> void:
	if not is_instance_valid(sprite):
		return
	sprite.region_rect = Rect2(
		float(_walk_front_frame * WALK_FRONT_FRAME_SIZE.x),
		0.0,
		float(WALK_FRONT_FRAME_SIZE.x),
		float(WALK_FRONT_FRAME_SIZE.y)
	)


func _establecer_capas_personaje_visibles(visibles: bool) -> void:
	if not is_instance_valid(visual):
		return
	for hijo in visual.get_children():
		if hijo is Sprite2D and hijo.is_in_group("character_customization_layer"):
			hijo.visible = visibles


func actualizar_direccion(nueva_direccion: Vector2) -> void:
	facing = _normalizar_direccion(nueva_direccion)
	if is_instance_valid(facing_marker):
		var centro := Vector2(0.0, -24.0)
		facing_marker.position = centro + facing * 14.0 - Vector2(2.0, 2.0)
	_actualizar_posicion_equipo_visual(_obtener_direccion_equipo_render())


func actualizar_estado(estado: int, nueva_direccion: Vector2) -> void:
	facing = _normalizar_direccion(nueva_direccion)
	if estado == 1 or estado == 2:
		_mantener_orientacion_accion = false
	elif estado == 3 or estado == 4:
		_mantener_orientacion_accion = true
	_actualizar_sprite_direccional(estado, facing)
	if is_instance_valid(animation_player):
		# Las pistas dash_*/jump_* antiguas animaban cada capa de personalización
		# simultáneamente. En acciones se renderiza una sola silueta desde el sheet.
		if estado == 3 or estado == 4:
			animation_player.stop()
			_establecer_capas_personaje_visibles(false)
		else:
			var nombre := obtener_nombre_animacion(estado, facing)
			animation_player.speed_scale = RUN_ANIMATION_SPEED if estado == 2 else 1.0
			if animation_player.has_animation(nombre):
				animation_player.play(nombre)
	_actualizar_posicion_equipo_visual(_obtener_direccion_equipo_render())


func _actualizar_sprite_direccional(estado: int, direccion: Vector2) -> void:
	if not is_instance_valid(sprite):
		return
	sprite.region_enabled = false
	sprite.texture = sprite_idle
	sprite.flip_h = false
	if estado == 1 or estado == 2 or estado == 3 or estado == 4 or (estado == 0 and _mantener_orientacion_accion):
		var orientacion := _obtener_direccion(direccion)
		match orientacion:
			"side":
				if sprite_walk_left != null:
					sprite.texture = sprite_walk_left
				sprite.flip_h = direccion.x > 0.0
			"up":
				if sprite_walk_back != null:
					sprite.texture = sprite_walk_back
	# La pose que realmente se dibuja manda sobre la última dirección pulsada.
	# Al quedar quieto el sprite base vuelve al frente aunque facing siga lateral.
	var direccion_render := direccion if estado == 1 or estado == 2 or estado == 3 or estado == 4 or (estado == 0 and _mantener_orientacion_accion) else Vector2.DOWN
	CHARACTER_APPEARANCE_SCRIPT.actualizar_cabello_direccion(visual, direccion_render)
	CHARACTER_APPEARANCE_SCRIPT.sincronizar_capas(visual)
	_actualizar_orientacion_armadura()


## Perfil lateral usado por Saltus. Solo cambia la pose y el espejo:
## la misma skin, prendas y equipo siguen siendo los del personaje principal.
func actualizar_presentacion_plataforma(
	delta: float,
	direccion_horizontal: float,
	en_movimiento: bool,
	en_caida: bool = false,
	velocidad_horizontal: float = 0.0
) -> void:
	if not is_instance_valid(sprite):
		return
	if absf(direccion_horizontal) > 0.05:
		facing = Vector2(signf(direccion_horizontal), 0.0)
	elif absf(facing.x) < 0.5:
		facing = Vector2.RIGHT

	if en_caida:
		var rumbo_horizontal := velocidad_horizontal if absf(velocidad_horizontal) > 8.0 else direccion_horizontal
		var textura_caida := sprite_fall_front
		var invertir_horizontal := false
		if absf(rumbo_horizontal) > 0.05:
			# El arte lateral está dibujado hacia la izquierda. Para la derecha
			# reutilizamos exactamente el mismo PNG con flip_h.
			textura_caida = sprite_fall_left
			invertir_horizontal = rumbo_horizontal > 0.0
		if textura_caida != null:
			_presentacion_caida_activa = true
			_walk_front_activo = false
			_walk_front_frame = 0
			_walk_front_timer = 0.0
			sprite.texture = textura_caida
			sprite.region_enabled = false
			sprite.flip_h = invertir_horizontal
			_establecer_capas_personaje_visibles(false)
			CHARACTER_APPEARANCE_SCRIPT.actualizar_cabello_direccion(visual, facing)
			_actualizar_posicion_equipo_visual(_obtener_direccion_equipo_render())
			_actualizar_orientacion_armadura()
			return

	if _presentacion_caida_activa:
		_presentacion_caida_activa = false
		sprite.region_enabled = false
		_establecer_capas_personaje_visibles(true)

	# Saltus usa el spritesheet lateral de seis cuadros, igual que el resto
	# del controlador visual. No debe quedarse en el PNG estático walk_left.
	if en_movimiento and sprite_walk_side_sheet != null:
		if not _walk_front_activo or sprite.texture != sprite_walk_side_sheet:
			_walk_front_activo = true
			_walk_front_frame = 0
			_walk_front_timer = 0.0
			sprite.texture = sprite_walk_side_sheet
			sprite.region_enabled = true
			_actualizar_region_frontal()
		_establecer_capas_personaje_visibles(false)
		sprite.flip_h = facing.x > 0.0
		_walk_front_timer += maxf(delta, 0.0)
		var duracion_frame := 1.0 / WALK_FRONT_FPS
		while _walk_front_timer >= duracion_frame:
			_walk_front_timer -= duracion_frame
			_walk_front_frame = (_walk_front_frame + 1) % WALK_FRONT_FRAME_COUNT
			_actualizar_region_frontal()
	else:
		if _walk_front_activo:
			_walk_front_activo = false
			_walk_front_frame = 0
			_walk_front_timer = 0.0
			sprite.region_enabled = false
			_establecer_capas_personaje_visibles(true)
		sprite.texture = sprite_idle
		sprite.flip_h = facing.x > 0.0

	CHARACTER_APPEARANCE_SCRIPT.actualizar_cabello_direccion(visual, facing)
	CHARACTER_APPEARANCE_SCRIPT.sincronizar_capas(visual)
	_actualizar_posicion_equipo_visual(_obtener_direccion_equipo_render())
	_actualizar_orientacion_armadura()


func configurar_equipo_visual(izquierda: Dictionary, derecha: Dictionary) -> void:
	_actualizar_sprite_equipado("izquierda", izquierda)
	_actualizar_sprite_equipado("derecha", derecha)
	_actualizar_posicion_equipo_visual(facing)


func _actualizar_sprite_equipado(mano: String, objeto: Dictionary) -> void:
	var sprite_equipo := _equipo_sprites.get(mano) as Sprite2D
	var datos_previos: Dictionary = _equipo_datos.get(mano, {})
	if datos_previos == objeto and is_instance_valid(sprite_equipo):
		sprite_equipo.visible = not _equipo_oculto and sprite_equipo.texture != null
		return
	_equipo_datos[mano] = objeto.duplicate(true)
	if objeto.is_empty():
		if is_instance_valid(sprite_equipo):
			sprite_equipo.texture = null
			sprite_equipo.visible = false
		return

	var textura: Texture2D = _obtener_textura_equipo(objeto)
	if textura == null:
		var icono_variant: Variant = objeto.get("icono", null)
		if icono_variant is Texture2D:
			textura = icono_variant as Texture2D
	if textura == null:
		var tipo: String = EQUIPMENT_ANIMATOR_SCRIPT.obtener_tipo_animacion(objeto)
		textura = EQUIPMENT_ANIMATOR_SCRIPT.obtener_textura_respaldo(tipo)
	if textura == null:
		if is_instance_valid(sprite_equipo):
			sprite_equipo.texture = null
			sprite_equipo.visible = false
		return

	if not is_instance_valid(sprite_equipo):
		sprite_equipo = Sprite2D.new()
		sprite_equipo.name = "EquipoVisual_" + mano
		sprite_equipo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite_equipo.centered = true
		sprite_equipo.z_index = 8
		visual.add_child(sprite_equipo)
		_equipo_sprites[mano] = sprite_equipo
	sprite_equipo.texture = textura
	sprite_equipo.scale = Vector2(0.62, 0.62)
	sprite_equipo.visible = not _equipo_oculto


func _actualizar_orientacion_armadura() -> void:
	for sprite_variant in _armadura_sprites.values():
		var sprite_armadura := sprite_variant as Sprite2D
		if not is_instance_valid(sprite_armadura):
			continue
		if is_instance_valid(sprite):
			sprite_armadura.flip_h = sprite.flip_h
			sprite_armadura.position = sprite.position
			sprite_armadura.scale = sprite.scale


func configurar_armadura_visual(equipamiento: Dictionary) -> void:
	for ranura in ["cabeza", "torso", "pies"]:
		var objeto_variant: Variant = equipamiento.get(ranura, {})
		var objeto: Dictionary = objeto_variant as Dictionary if objeto_variant is Dictionary else {}
		_actualizar_sprite_armadura(ranura, objeto)


func _actualizar_sprite_armadura(ranura: String, objeto: Dictionary) -> void:
	var sprite_armadura := _armadura_sprites.get(ranura) as Sprite2D
	_armadura_datos[ranura] = objeto.duplicate(true)
	var ruta := ""
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant as Dictionary if propiedades_variant is Dictionary else {}
	for clave in ["sprite_ruta", "ruta_sprite", "sprite_path", "textura_ruta", "ruta_textura"]:
		ruta = str(propiedades.get(clave, objeto.get(clave, ""))).strip_edges()
		if not ruta.is_empty():
			break
	if objeto.is_empty() or ruta.is_empty():
		if is_instance_valid(sprite_armadura):
			sprite_armadura.texture = null
			sprite_armadura.visible = false
		return
	var textura: Texture2D = SHARED_ASSET_LIBRARY.textura(ruta)
	if textura == null:
		if is_instance_valid(sprite_armadura):
			sprite_armadura.visible = false
		return
	if not is_instance_valid(sprite_armadura):
		sprite_armadura = Sprite2D.new()
		sprite_armadura.name = "ArmaduraVisual_" + ranura
		sprite_armadura.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite_armadura.centered = true
		visual.add_child(sprite_armadura)
		_armadura_sprites[ranura] = sprite_armadura
	sprite_armadura.texture = textura
	# Los PNG de armadura deben compartir lienzo y pivote con el sprite base.
	sprite_armadura.position = sprite.position if is_instance_valid(sprite) else Vector2.ZERO
	sprite_armadura.scale = sprite.scale if is_instance_valid(sprite) else Vector2.ONE
	sprite_armadura.flip_h = sprite.flip_h if is_instance_valid(sprite) else false
	sprite_armadura.z_index = 4 if ranura == "torso" else (3 if ranura == "pies" else 6)
	sprite_armadura.visible = true


func _obtener_textura_equipo(objeto: Dictionary) -> Texture2D:
	# Acepta sprites/texturas directos y rutas explícitas del catálogo,
	# además de los iconos resueltos por nombre. Así cualquier objeto puede
	# representarse en la mano, aunque no tenga una animación de herramienta.
	for clave in ["sprite", "textura", "texture", "imagen", "icono"]:
		var valor: Variant = objeto.get(clave, null)
		if valor is Texture2D:
			return valor as Texture2D

	for clave_ruta in [
		"sprite_ruta", "ruta_sprite", "sprite_path",
		"textura_ruta", "ruta_textura", "texture_path",
		"imagen_ruta", "ruta_imagen", "icono_ruta"
	]:
		var ruta := str(objeto.get(clave_ruta, "")).strip_edges()
		if ruta.is_empty():
			continue
		var textura_ruta: Texture2D = SHARED_ASSET_LIBRARY.textura(ruta)
		if textura_ruta != null:
			return textura_ruta

	var datos_sprite := objeto.duplicate(true)
	datos_sprite.erase("icono")
	return ITEM_ICON_RESOLVER_SCRIPT.obtener_icono(datos_sprite)


func _obtener_direccion_equipo_render() -> Vector2:
	# La pose idle vuelve a mostrar al personaje de frente; el equipo debe
	# acompañar esa pose aunque la última dirección de movimiento fuera lateral.
	if is_instance_valid(sprite) and sprite.texture == sprite_idle:
		return Vector2.DOWN
	return facing


func _actualizar_posicion_equipo_visual(direccion: Vector2) -> void:
	if not is_instance_valid(visual):
		return
	var origen := sprite.position if is_instance_valid(sprite) else Vector2(0.0, -22.0)
	var orientacion := _obtener_direccion(direccion)
	var vista_frontal := orientacion == "down"
	var vista_trasera := orientacion == "up"
	var mirando_derecha := direccion.x > 0.0
	# En perfil se muestra la mano opuesta a la dirección de mirada:
	# izquierda -> objeto de la mano derecha; derecha -> objeto de la mano izquierda.
	var mano_visible := "izquierda" if mirando_derecha else "derecha"
	for mano in ["izquierda", "derecha"]:
		var sprite_equipo := _equipo_sprites.get(mano) as Sprite2D
		if not is_instance_valid(sprite_equipo):
			continue
		sprite_equipo.visible = (
			not _equipo_oculto
			and not vista_trasera
			and (vista_frontal or mano == mano_visible)
			and sprite_equipo.texture != null
		)
		# La mano derecha frontal define la referencia: +8 px y +0.38 rad.
		# La izquierda frontal conserva el mismo ángulo, espejado hacia el lado opuesto.
		var lado := -1.0 if mano == "izquierda" else 1.0
		var rotacion_mano := -0.38 if mano == "izquierda" else 0.38
		var invertir_sprite: bool = mano == "izquierda" and vista_frontal
		if not vista_frontal:
			# Al caminar a la derecha, la mano izquierda ocupa exactamente
			# la posición, rotación y orientación visual de la mano derecha frontal.
			lado = 1.0
			rotacion_mano = 0.38
			invertir_sprite = false
			if not mirando_derecha:
				lado = -1.0
				rotacion_mano = -0.38
				invertir_sprite = true
		var separacion_frontal := 20.0 if vista_frontal else 8.0
		sprite_equipo.position = origen + Vector2(lado * separacion_frontal, 6.0)
		sprite_equipo.flip_h = invertir_sprite
		sprite_equipo.rotation = rotacion_mano
		sprite_equipo.z_index = 5 if direccion.y < -0.45 else 8

func reproducir_animacion_herramienta(objeto: Dictionary, direccion: Vector2) -> void:
	if not is_instance_valid(visual) or not is_instance_valid(_equipment_animator) or objeto.is_empty():
		return
	facing = _normalizar_direccion(direccion)
	_actualizar_posicion_equipo_visual(facing)
	_equipo_oculto = true
	for sprite_variant in _equipo_sprites.values():
		var sprite_equipo := sprite_variant as Sprite2D
		if is_instance_valid(sprite_equipo):
			sprite_equipo.visible = false
	if is_instance_valid(_equipo_restore_tween) and _equipo_restore_tween.is_running():
		_equipo_restore_tween.kill()
	_equipment_animator.reproducir(objeto, facing)
	var perfil: Dictionary = EQUIPMENT_ANIMATOR_SCRIPT.obtener_perfil(objeto)
	var duracion := float(perfil.get("duracion", 0.44)) + 0.12
	_equipo_restore_tween = visual.create_tween()
	_equipo_restore_tween.tween_interval(duracion)
	_equipo_restore_tween.tween_callback(_restaurar_equipo_visual)


func _restaurar_equipo_visual() -> void:
	_equipo_oculto = false
	_actualizar_posicion_equipo_visual(facing)
	_equipo_restore_tween = null


func reproducir_animacion_ataque(objeto: Dictionary, direccion: Vector2) -> void:
	reproducir_animacion_herramienta(objeto, direccion)


func reproducir_animacion_comer(objeto: Dictionary) -> void:
	if not is_instance_valid(visual):
		return
	if is_instance_valid(_tween_comida) and _tween_comida.is_running():
		_tween_comida.kill()
	if is_instance_valid(_sprite_comida):
		_sprite_comida.queue_free()
		_sprite_comida = null

	var textura: Texture2D = ITEM_ICON_RESOLVER_SCRIPT.obtener_icono(objeto)
	if textura == null:
		_reproducir_saltito_comiendo()
		return

	_sprite_comida = Sprite2D.new()
	_sprite_comida.name = "AlimentoAnimado"
	_sprite_comida.texture = textura
	_sprite_comida.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_comida.scale = Vector2(0.62, 0.62)
	_sprite_comida.z_index = 8
	var posicion_boca := sprite.position + Vector2(0.0, -5.0) if is_instance_valid(sprite) else Vector2(0.0, -26.0)
	_sprite_comida.position = posicion_boca + Vector2(13.0, 17.0)
	visual.add_child(_sprite_comida)

	_tween_comida = visual.create_tween()
	_tween_comida.set_trans(Tween.TRANS_SINE)
	_tween_comida.set_ease(Tween.EASE_OUT)
	_tween_comida.tween_property(_sprite_comida, "position", posicion_boca + Vector2(0.0, -25.0), 0.22)
	_tween_comida.tween_interval(0.08)
	_tween_comida.tween_callback(_reproducir_saltito_comiendo)
	_tween_comida.set_trans(Tween.TRANS_QUAD)
	_tween_comida.set_ease(Tween.EASE_IN)
	_tween_comida.tween_property(_sprite_comida, "position", posicion_boca, 0.18)
	_tween_comida.parallel().tween_property(_sprite_comida, "scale", Vector2(0.18, 0.18), 0.18)
	_tween_comida.parallel().tween_property(_sprite_comida, "modulate:a", 0.0, 0.18)
	_tween_comida.tween_callback(_limpiar_sprite_comida)


func _reproducir_saltito_comiendo() -> void:
	if not is_instance_valid(visual):
		return
	var posicion_inicial := visual.position
	var salto := visual.create_tween()
	salto.set_trans(Tween.TRANS_SINE)
	salto.set_ease(Tween.EASE_OUT)
	salto.tween_property(visual, "position", posicion_inicial + Vector2(0.0, -6.0), 0.12)
	salto.set_ease(Tween.EASE_IN)
	salto.tween_property(visual, "position", posicion_inicial, 0.14)


func _limpiar_sprite_comida() -> void:
	if is_instance_valid(_sprite_comida):
		_sprite_comida.queue_free()
	_sprite_comida = null
	_tween_comida = null


func _obtener_direccion(direccion: Vector2) -> String:
	if absf(direccion.y) >= absf(direccion.x):
		return "down" if direccion.y > 0.0 else "up"
	return "side"


func _normalizar_direccion(direccion: Vector2) -> Vector2:
	if direccion.length_squared() <= 0.01:
		return facing if facing.length_squared() > 0.01 else Vector2.DOWN
	return direccion.normalized()


func obtener_nombre_animacion(estado: int, direccion: Vector2) -> String:
	var prefijo := "idle"
	match estado:
		1:
			prefijo = "walk"
		2:
			# Correr reutiliza los mismos fotogramas de caminar, a mayor velocidad.
			prefijo = "walk"
		3:
			prefijo = "jump"
		4:
			prefijo = "dash"

	var orientacion := "side"
	if absf(direccion.y) >= absf(direccion.x):
		orientacion = "down" if direccion.y > 0.0 else "up"
	return prefijo + "_" + orientacion
