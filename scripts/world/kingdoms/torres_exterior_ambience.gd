extends Node

const VEGETACION_VIENTO_MATERIAL: Material = preload("res://assets/materials/vegetacion_viento.tres")

var _torres: Node2D = null
var _sprites_hogares: Dictionary = {}
var _luces_faroles: Array[PointLight2D] = []
var _brillos_faroles: Array[Sprite2D] = []
var _capa_brillos_faroles: CanvasLayer = null
var _textura_luz_farol: GradientTexture2D = null
var _ventanas_hogares: Array[Sprite2D] = []
var _luces_hogares_exterior: Dictionary = {}
var _brillos_hogares_exterior: Dictionary = {}
var _charcos_torres: Array[Polygon2D] = []
var _brillos_charcos_torres: Array[Polygon2D] = []
var _sistema_clima_torres: Node = null
var _nivel_charcos_torres: float = 0.0
var _tiempo_ambiente_torres: float = 0.0
var _atmosfera_mundo: Node = null


func configurar(torres: Node2D, sprites_hogares: Dictionary) -> void:
	_torres = torres
	_sprites_hogares = sprites_hogares


func obtener_textura_luz() -> GradientTexture2D:
	return _textura_luz_farol


func inicializar() -> void:
	if not is_instance_valid(_torres):
		push_error("TorresExteriorAmbience: falta el nodo de Torres.")
		return
	_crear_luces_faroles()
	_crear_ventanas_hogares()
	_crear_charcos_torres()


func actualizar_proceso(
	delta: float,
	jugador: Node2D,
	interior_activo: bool,
	entrada_interior_id: String,
	capa_interior: Node2D
) -> void:
	_actualizar_viento_vegetacion(jugador)
	_tiempo_ambiente_torres += delta
	if _tiempo_ambiente_torres < 0.20:
		return
	var paso := _tiempo_ambiente_torres
	_tiempo_ambiente_torres = 0.0
	_actualizar_luces_faroles(interior_activo)
	_actualizar_ambiente_torres(paso, interior_activo, entrada_interior_id, capa_interior)


func _registrar_sprite_en_occlusion(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	for sistema in _torres.get_tree().get_nodes_in_group("world_sprite_occlusion_manager"):
		if is_instance_valid(sistema) and sistema.has_method("registrar_sprite"):
			sistema.call("registrar_sprite", sprite)


func _actualizar_viento_vegetacion(jugador: Node2D) -> void:
	var material_viento := VEGETACION_VIENTO_MATERIAL as ShaderMaterial
	if not is_instance_valid(material_viento):
		return
	if not is_instance_valid(jugador):
		material_viento.set_shader_parameter("player_world_position", Vector2(-100000.0, -100000.0))
		material_viento.set_shader_parameter("player_velocity", Vector2.ZERO)
		return
	var velocidad := Vector2.ZERO
	if jugador is CharacterBody2D:
		velocidad = (jugador as CharacterBody2D).velocity
	material_viento.set_shader_parameter("player_world_position", jugador.global_position)
	material_viento.set_shader_parameter("player_velocity", velocidad)


func _crear_ventanas_hogares() -> void:
	if _textura_luz_farol == null or not is_instance_valid(_capa_brillos_faroles):
		return
	var imagen := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	imagen.fill(Color(0.0, 0.0, 0.0, 0.0))
	var marco := Color("#563b2a")
	var luz_ventana := Color("#ffd58a")
	for y in range(5):
		for x in range(5):
			if x == 0 or x == 4 or y == 0 or y == 4:
				imagen.set_pixel(x, y, marco)
			else:
				imagen.set_pixel(x, y, luz_ventana)
	var textura_ventana := ImageTexture.create_from_image(imagen)

	for hogar_id_variant in _sprites_hogares:
		var hogar_id := str(hogar_id_variant)
		var nombre_casa := str(_sprites_hogares[hogar_id_variant])
		var casa := _torres.find_child(nombre_casa, true, false) as Sprite2D
		if not is_instance_valid(casa):
			push_warning("ReinoTorres: no se encontró la vivienda para iluminar: " + nombre_casa)
			continue

		for posicion_ventana: Vector2 in [Vector2(-10.0, -5.0), Vector2(10.0, -5.0)]:
			var ventana := Sprite2D.new()
			ventana.name = "VentanaIluminada"
			ventana.texture = textura_ventana
			ventana.position = posicion_ventana
			ventana.z_index = 1
			ventana.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ventana.visible = false
			ventana.set_meta("hogar_id", hogar_id)
			casa.add_child(ventana)
			_ventanas_hogares.append(ventana)

		var luz_exterior := PointLight2D.new()
		luz_exterior.name = "LuzHogarExterior"
		luz_exterior.add_to_group("world_shadow_lights")
		luz_exterior.position = Vector2(0.0, -7.0)
		luz_exterior.texture = _textura_luz_farol
		luz_exterior.texture_scale = 1.8
		luz_exterior.color = Color("#ffd9a6")
		luz_exterior.energy = 0.58
		luz_exterior.range_item_cull_mask = 1
		luz_exterior.blend_mode = Light2D.BLEND_MODE_ADD
		luz_exterior.shadow_enabled = false
		luz_exterior.enabled = false
		casa.add_child(luz_exterior)
		_luces_hogares_exterior[hogar_id] = luz_exterior

		# El brillo visual permanece fuera de CanvasModulate, igual que el de
		# los postes, mientras PointLight2D ilumina el terreno alrededor.
		var brillo := Sprite2D.new()
		brillo.name = "BrilloHogar_" + hogar_id
		brillo.texture = _textura_luz_farol
		brillo.position = casa.to_global(Vector2(0.0, -7.0))
		brillo.scale = Vector2(0.48, 0.48)
		brillo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		brillo.visible = false
		var material_brillo := CanvasItemMaterial.new()
		material_brillo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		brillo.material = material_brillo
		_capa_brillos_faroles.add_child(brillo)
		_brillos_hogares_exterior[hogar_id] = brillo


func _obtener_hogares_ocupados() -> Dictionary:
	var ocupados: Dictionary = {}
	for npc in _torres.get_tree().get_nodes_in_group("torres_game_npc"):
		if not is_instance_valid(npc) or not npc is Creature:
			continue
		if not npc.is_alive or npc.get_meta("rutina_en_edificio", false) != true:
			continue
		var edificio_id := str(npc.get_meta("rutina_edificio_id", ""))
		if _sprites_hogares.has(edificio_id):
			ocupados[edificio_id] = true
	return ocupados


func _obtener_intensidad_luz_hogares() -> float:
	if not is_instance_valid(_atmosfera_mundo):
		_atmosfera_mundo = _torres.get_tree().root.find_child("WorldAtmosphere", true, false)
	if not is_instance_valid(_atmosfera_mundo) or not _atmosfera_mundo.has_method("obtener_tiempo"):
		return _obtener_intensidad_desde_modulacion()
	var tiempo: Dictionary = _atmosfera_mundo.call("obtener_tiempo")
	if not bool(tiempo.get("calendario_cargado", false)):
		return _obtener_intensidad_desde_modulacion()
	var horas_por_dia := maxf(float(tiempo.get("horas_por_dia", 24.0)), 1.0)
	var hora_normalizada := fposmod(float(tiempo.get("hora_del_dia", 0.0)) / horas_por_dia, 1.0)
	if hora_normalizada >= 0.82 or hora_normalizada < 0.20:
		return 1.0
	if hora_normalizada >= 0.72:
		return _suavizar_luz((hora_normalizada - 0.72) / 0.10)
	if hora_normalizada < 0.30:
		return 1.0 - _suavizar_luz((hora_normalizada - 0.20) / 0.10)
	return 0.0


func _actualizar_ventanas_hogares(interior_activo: bool, entrada_interior_id: String, capa_interior: Node2D) -> void:
	if _ventanas_hogares.is_empty() and _luces_hogares_exterior.is_empty():
		return
	var intensidad := _obtener_intensidad_luz_hogares()
	var hogares_ocupados := _obtener_hogares_ocupados()
	var mostrar_exterior := intensidad > 0.02 and not interior_activo

	for ventana in _ventanas_hogares:
		if not is_instance_valid(ventana):
			continue
		var hogar_id := str(ventana.get_meta("hogar_id", ""))
		var ocupado := bool(hogares_ocupados.get(hogar_id, false))
		ventana.visible = mostrar_exterior and ocupado
		ventana.modulate = Color(1.0, 0.91, 0.72, intensidad)

	for hogar_id_variant in _luces_hogares_exterior:
		var hogar_id := str(hogar_id_variant)
		var ocupado := bool(hogares_ocupados.get(hogar_id, false))
		var luz_exterior := _luces_hogares_exterior[hogar_id_variant] as PointLight2D
		if is_instance_valid(luz_exterior):
			luz_exterior.enabled = mostrar_exterior and ocupado
			luz_exterior.energy = 0.58 * intensidad
		var brillo := _brillos_hogares_exterior.get(hogar_id_variant) as Sprite2D
		if is_instance_valid(brillo):
			brillo.visible = mostrar_exterior and ocupado
			brillo.modulate = Color(1.0, 0.86, 0.68, intensidad * 0.55)

	# El interior usa una luz real sólo si hay un habitante en esa vivienda.
	if interior_activo and _sprites_hogares.has(entrada_interior_id):
		var cuarto := capa_interior.get_node_or_null("Habitacion_" + entrada_interior_id)
		if is_instance_valid(cuarto):
			var luz_interior := cuarto.get_node_or_null("LuzInteriorHogar") as PointLight2D
			if is_instance_valid(luz_interior):
				var ocupado := bool(hogares_ocupados.get(entrada_interior_id, false))
				luz_interior.enabled = intensidad > 0.02 and ocupado
				luz_interior.energy = 0.62 * intensidad


## Los charcos se forman lentamente con la lluvia y desaparecen después,
## dejando reflejos discretos sobre los caminos y sus bordes.


func _crear_charcos_torres() -> void:
	var ubicaciones: Array[Dictionary] = [
		{"pos": Vector2(-300.0, 86.0), "rx": 17.0, "ry": 5.0},
		{"pos": Vector2(-238.0, 188.0), "rx": 13.0, "ry": 4.0},
		{"pos": Vector2(242.0, 182.0), "rx": 18.0, "ry": 5.0},
		{"pos": Vector2(326.0, 82.0), "rx": 14.0, "ry": 4.0},
		{"pos": Vector2(-520.0, -86.0), "rx": 16.0, "ry": 5.0},
		{"pos": Vector2(520.0, -86.0), "rx": 15.0, "ry": 4.0},
		{"pos": Vector2(-520.0, 390.0), "rx": 18.0, "ry": 5.0},
		{"pos": Vector2(520.0, 390.0), "rx": 16.0, "ry": 5.0}
	]
	for indice in range(ubicaciones.size()):
		var ubicacion: Dictionary = ubicaciones[indice]
		var radio_x := float(ubicacion.get("rx", 14.0))
		var radio_y := float(ubicacion.get("ry", 4.0))
		var charco := Polygon2D.new()
		charco.name = "CharcoLluvia_%02d" % indice
		var posicion_charco: Vector2 = ubicacion.get("pos", Vector2.ZERO)
		charco.position = posicion_charco
		charco.polygon = _crear_poligono_elipse(radio_x, radio_y)
		charco.color = Color("#58798a")
		charco.z_index = -5
		charco.z_as_relative = false
		charco.modulate.a = 0.0
		_torres.add_child(charco)
		_charcos_torres.append(charco)

		var brillo := Polygon2D.new()
		brillo.name = "ReflejoCharco_%02d" % indice
		brillo.position = charco.position + Vector2(-radio_x * 0.22, -0.8)
		brillo.polygon = _crear_poligono_elipse(radio_x * 0.42, maxf(radio_y * 0.20, 1.0))
		brillo.color = Color("#c5d9df")
		brillo.z_index = -4
		brillo.z_as_relative = false
		brillo.modulate.a = 0.0
		_torres.add_child(brillo)
		_brillos_charcos_torres.append(brillo)


func _crear_poligono_elipse(radio_x: float, radio_y: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for indice in range(12):
		var angulo := TAU * float(indice) / 12.0
		puntos.append(Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y))
	return puntos


func _actualizar_ambiente_torres(paso: float, interior_activo: bool, entrada_interior_id: String, capa_interior: Node2D) -> void:
	_actualizar_ventanas_hogares(interior_activo, entrada_interior_id, capa_interior)
	if _charcos_torres.is_empty():
		return
	if not is_instance_valid(_sistema_clima_torres):
		_sistema_clima_torres = _torres.get_tree().root.find_child("ClimateSystem", true, false)
	var precipitacion := 0.0
	if is_instance_valid(_sistema_clima_torres) and _sistema_clima_torres.has_method("obtener_estado"):
		var estado: Dictionary = _sistema_clima_torres.call("obtener_estado")
		var clima_variant: Variant = estado.get("clima", {})
		if clima_variant is Dictionary:
			precipitacion = clampf(float((clima_variant as Dictionary).get("precipitacion", 0.0)), 0.0, 1.0)
	if precipitacion > 0.02:
		_nivel_charcos_torres = move_toward(_nivel_charcos_torres, precipitacion, paso * 0.22)
	else:
		_nivel_charcos_torres = move_toward(_nivel_charcos_torres, 0.0, paso * 0.018)
	for indice in range(_charcos_torres.size()):
		var charco := _charcos_torres[indice]
		if is_instance_valid(charco):
			charco.modulate.a = _nivel_charcos_torres * 0.78
		if indice < _brillos_charcos_torres.size():
			var brillo := _brillos_charcos_torres[indice]
			if is_instance_valid(brillo):
				brillo.modulate.a = _nivel_charcos_torres * 0.48


func _crear_luces_faroles() -> void:
	# Los dos postes originales se conservan y se añaden otros a intervalos
	# regulares sobre el camino principal de Torres.
	# La luz 2D ilumina el suelo; el brillo tenue queda sobre una CanvasLayer
	# para que CanvasModulate no lo apague.
	var gradiente: Gradient = Gradient.new()
	gradiente.set_color(0, Color(1.0, 0.76, 0.43, 0.34))
	gradiente.set_color(1, Color(1.0, 0.48, 0.12, 0.0))
	gradiente.add_point(0.28, Color(1.0, 0.68, 0.34, 0.22))
	gradiente.add_point(0.62, Color(1.0, 0.55, 0.22, 0.07))
	gradiente.add_point(0.84, Color(1.0, 0.48, 0.12, 0.015))

	_textura_luz_farol = GradientTexture2D.new()
	_textura_luz_farol.gradient = gradiente
	_textura_luz_farol.width = 256
	_textura_luz_farol.height = 256
	_textura_luz_farol.fill = GradientTexture2D.FILL_RADIAL
	_textura_luz_farol.fill_from = Vector2(0.5, 0.5)
	_textura_luz_farol.fill_to = Vector2(0.5, 0.0)

	_capa_brillos_faroles = CanvasLayer.new()
	_capa_brillos_faroles.name = "CapaBrillosFaroles"
	_capa_brillos_faroles.layer = 1
	_capa_brillos_faroles.follow_viewport_enabled = true
	add_child(_capa_brillos_faroles)

	# Los postes siguen las calles longitudinales de los barrios y los accesos
	# norte/sur del centro; quedan sobre caminos y no en los extremos del mapa.
	var faroles: Array[Dictionary] = [
		{"nombre": "OesteNorte", "nodo": "Sprite_poste_oeste"},
		{"nombre": "OesteCentroNorte", "nodo": "Sprite_poste_OesteCentroNorte"},
		{"nombre": "OesteCentro", "nodo": "Sprite_poste_OesteCentro"},
		{"nombre": "OesteCentroSur", "nodo": "Sprite_poste_OesteCentroSur"},
		{"nombre": "OesteSur", "nodo": "Sprite_poste_OesteSur"},
		{"nombre": "EsteNorte", "nodo": "Sprite_poste_este"},
		{"nombre": "EsteCentroNorte", "nodo": "Sprite_poste_EsteCentroNorte"},
		{"nombre": "EsteCentro", "nodo": "Sprite_poste_EsteCentro"},
		{"nombre": "EsteCentroSur", "nodo": "Sprite_poste_EsteCentroSur"},
		{"nombre": "EsteSur", "nodo": "Sprite_poste_EsteSur"},
		{"nombre": "AccesoNorte", "nodo": "Sprite_poste_AccesoNorte"},
		{"nombre": "AccesoSur", "nodo": "Sprite_poste_AccesoSur"}
	]

	for farol_datos: Dictionary in faroles:
		var farol := _torres.find_child(str(farol_datos["nodo"]), true, false) as Sprite2D
		if not is_instance_valid(farol):
			push_warning("ReinoTorres: falta el poste editable en la escena: " + str(farol_datos["nodo"]))
			continue
		farol.add_to_group("world_sprite_occluders")
		_registrar_sprite_en_occlusion(farol)
		var posicion_global := farol.to_global(Vector2(0.0, -8.0))

		var nombre_farol := str(farol_datos["nombre"])
		var posicion_local: Vector2 = _torres.to_local(posicion_global)
		var luz: PointLight2D = PointLight2D.new()
		luz.name = "LuzFarol" + nombre_farol
		luz.add_to_group("world_shadow_lights")
		luz.position = posicion_local
		luz.texture = _textura_luz_farol
		luz.texture_scale = 2.8
		luz.color = Color("#ffd9a6")
		luz.energy = 0.72
		luz.range_item_cull_mask = 1
		luz.blend_mode = Light2D.BLEND_MODE_ADD
		luz.shadow_enabled = false
		luz.enabled = false
		_torres.add_child(luz)
		_luces_faroles.append(luz)

		var brillo: Sprite2D = Sprite2D.new()
		brillo.name = "Brillo" + nombre_farol
		brillo.texture = _textura_luz_farol
		brillo.position = posicion_global
		brillo.scale = Vector2(0.9, 0.9)
		brillo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		brillo.visible = false
		var material_brillo: CanvasItemMaterial = CanvasItemMaterial.new()
		material_brillo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		brillo.material = material_brillo
		_capa_brillos_faroles.add_child(brillo)
		_brillos_faroles.append(brillo)

	_actualizar_luces_faroles(false)


func _actualizar_luces_faroles(interior_activo: bool) -> void:
	if _luces_faroles.is_empty() and _brillos_faroles.is_empty():
		return

	# WorldAtmosphere pertenece a la escena principal, no a la zona.
	# Buscar desde SceneTree.root evita depender de cuál sea current_scene.
	if not is_instance_valid(_atmosfera_mundo):
		_atmosfera_mundo = _torres.get_tree().root.find_child("WorldAtmosphere", true, false)

	var intensidad := 0.0
	if is_instance_valid(_atmosfera_mundo) and _atmosfera_mundo.has_method("obtener_tiempo"):
		var tiempo: Dictionary = _atmosfera_mundo.call("obtener_tiempo")
		if bool(tiempo.get("calendario_cargado", false)):
			var horas_por_dia := maxf(float(tiempo.get("horas_por_dia", 24.0)), 1.0)
			var hora_normalizada := fposmod(
				float(tiempo.get("hora_del_dia", 0.0)) / horas_por_dia,
				1.0
			)
			# Encendido progresivo al atardecer y apagado gradual al amanecer.
			if hora_normalizada >= 0.82 or hora_normalizada < 0.20:
				intensidad = 1.0
			elif hora_normalizada >= 0.72:
				intensidad = _suavizar_luz(clampf((hora_normalizada - 0.72) / 0.10, 0.0, 1.0))
			elif hora_normalizada < 0.30:
				intensidad = 1.0 - _suavizar_luz(clampf((hora_normalizada - 0.20) / 0.10, 0.0, 1.0))
		else:
			intensidad = _obtener_intensidad_desde_modulacion()
	else:
		intensidad = _obtener_intensidad_desde_modulacion()

	# Los faroles pertenecen al exterior. Su CanvasLayer no se oculta junto
	# con los CanvasItem hijos de la zona al entrar a una habitación.
	var mostrar_faroles := intensidad > 0.01 and not interior_activo
	if is_instance_valid(_capa_brillos_faroles):
		_capa_brillos_faroles.visible = not interior_activo

	for luz: PointLight2D in _luces_faroles:
		if is_instance_valid(luz):
			luz.enabled = mostrar_faroles
			luz.energy = 0.72 * intensidad

	for brillo: Sprite2D in _brillos_faroles:
		if is_instance_valid(brillo):
			brillo.visible = mostrar_faroles
			brillo.modulate = Color(1.0, 0.86, 0.68, intensidad * 0.55)


func _obtener_intensidad_desde_modulacion() -> float:
	# Respaldo para escenas donde el calendario todavía no esté disponible:
	# el color de CanvasModulate ya refleja si el mundo está de día o de noche.
	var modulacion := get_tree().root.find_child("DayNightModulation", true, false) as CanvasModulate
	if not is_instance_valid(modulacion):
		return 0.0
	var color := modulacion.color
	var luminancia := color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
	return _suavizar_luz(1.0 - clampf((luminancia - 0.08) / 0.62, 0.0, 1.0))


func _suavizar_luz(valor: float) -> float:
	var t := clampf(valor, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
