extends Node
## Gestiona la habitación del jugador, el alquiler, la tienda y el editor de muebles de la Posada.
## ReinoTorres conserva el ciclo de interiores y delega aquí la lógica propia de la Posada.

const CONTEXTUAL_ACTION_TARGET_SCRIPT = preload("res://scripts/gameplay/interaction/contextual_action_target.gd")
const WORLD_INTERACTABLE_SCRIPT: Script = preload("res://scripts/gameplay/interaction/world_interactable.gd")
const POSADA_FURNITURE_CATALOG = preload("res://scripts/world/kingdoms/posada_furniture_catalog.gd")
const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT: Script = preload("res://scripts/ui/menu_layout.gd")
const FURNITURE_MENU_LAYOUT = preload("res://scripts/ui/furniture_menu_layout.gd")

const MUEBLE_CAMA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cama.png")
const MUEBLE_MESA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa.png")
const MUEBLE_COFRE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/cofre.png")
const MUEBLE_SILLA_FRENTE: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Silla Frente.png")
const MUEBLE_ARMARIO: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/armario.png")
const MUEBLE_PUERTA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta.png")
const MUEBLE_PUERTA_ABIERTA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Puerta Abierta.png")
const MUEBLE_MESA_DOCUMENTOS: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/mesa documentos.png")
const MUEBLE_COCINA: Texture2D = preload("res://assets/art/kingdom/Torres/Edificios/Muebles/Cocina.png")

const POSADA_COSTE_HABITACION := 100
const POSADA_MAX_NIVEL_AMPLIACION := 2
const POSADA_COSTES_AMPLIACION: Array[int] = [250, 500]
const POSADA_ALTO_EXTRA_POR_NIVEL := 80.0
const POSADA_FLAG := "posada_estado"
const POSADA_SEPARACION_MUEBLES := 4.0
const POSADA_MARGEN_PARED := 12.0
const POSADA_PASO_COLOCACION := 24.0

var _torres: Node2D = null

var _jugador: Node2D:
	get:
		return _torres.get("_jugador") as Node2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_jugador", value)

var _interior_activo: bool:
	get:
		return bool(_torres.get("_interior_activo")) if is_instance_valid(_torres) else false
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_activo", value)

var _entrada_interior_id: String:
	get:
		return str(_torres.get("_entrada_interior_id")) if is_instance_valid(_torres) else ""
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_entrada_interior_id", value)

var _capa_interior: Node2D:
	get:
		return _torres.get("_capa_interior") as Node2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_capa_interior", value)

var _camara_interior: Camera2D:
	get:
		return _torres.get("_camara_interior") as Camera2D if is_instance_valid(_torres) else null
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_camara_interior", value)

var _interior_ancho_actual: float:
	get:
		return float(_torres.get("_interior_ancho_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_ancho_actual", value)

var _interior_alto_actual: float:
	get:
		return float(_torres.get("_interior_alto_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_alto_actual", value)

var _interior_centro_y_actual: float:
	get:
		return float(_torres.get("_interior_centro_y_actual")) if is_instance_valid(_torres) else 0.0
	set(value):
		if is_instance_valid(_torres):
			_torres.set("_interior_centro_y_actual", value)

var _menu_posada_layer: CanvasLayer = null
var _menu_posada_panel: PanelContainer = null
var _menu_posada_contenido: VBoxContainer = null
var _menu_posada_estado: Label = null
var _menu_posada_vista := "principal"
var _posada_mueble_seleccionado := "mesa"
var _posada_editor_layer: CanvasLayer = null
var _posada_editor_boton: Button = null
var _posada_editor_panel: PanelContainer = null
var _posada_editor_lista: GridContainer = null
var _posada_editor_activo := false
var _posada_editor_mueble: Sprite2D = null
var _posada_editor_arrastrando := false
var _posada_editor_posicion_original := Vector2.ZERO
var _posada_editor_offset_cursor := Vector2.ZERO
var _posada_editor_z_original := 0
var _posada_editor_camera: Camera2D = null
var _posada_editor_camera_pos_original := Vector2.ZERO
var _posada_editor_zoom_original := Vector2.ONE
var _posada_editor_fisica_original := true
var _posada_editor_input_original := true
var _posada_editor_unhandled_original := true
var _atmosfera_posada: WorldAtmosphere = null


func configurar(torres: Node2D) -> void:
	_torres = torres


func limpiar() -> void:
	al_salir_del_interior()
	_cerrar_menu_posada()
	if is_instance_valid(_menu_posada_layer):
		_menu_posada_layer.queue_free()
	_menu_posada_layer = null
	_menu_posada_panel = null
	_menu_posada_contenido = null
	_menu_posada_estado = null


func al_salir_del_interior() -> void:
	_salir_modo_edicion_posada()
	if is_instance_valid(_posada_editor_layer):
		_posada_editor_layer.queue_free()
	_posada_editor_layer = null
	_posada_editor_boton = null
	_cerrar_menu_posada()


func actualizar_proceso() -> bool:
	if _posada_editor_activo:
		_actualizar_vista_editor_posada()
		return true
	if _entrada_interior_id == "posada" and is_instance_valid(_posada_editor_boton):
		var cuarto_posada := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
		if is_instance_valid(cuarto_posada) and is_instance_valid(_jugador):
			var jugador_en_cuarto := cuarto_posada.to_local(_jugador.global_position)
			_posada_editor_boton.visible = _obtener_limites_habitacion_posada().has_point(jugador_en_cuarto)
	return false


# Adaptadores mínimos al coordinador de interiores de Reino Torres.
func _aplicar_limites_camara_interior() -> void:
	if is_instance_valid(_torres):
		_torres.call("_aplicar_limites_camara_interior")


func _obtener_dimensiones_interior(tipo: String) -> Vector2:
	if not is_instance_valid(_torres):
		return Vector2.ZERO
	var dimensiones: Vector2 = _torres.call("_obtener_dimensiones_interior", tipo)
	return dimensiones


func _entrar_al_interior(entrada: Dictionary) -> void:
	if is_instance_valid(_torres):
		_torres.call("_entrar_al_interior", entrada)


func _salir_del_interior() -> void:
	if is_instance_valid(_torres):
		_torres.call("_salir_del_interior")


func _agregar_sprite_mueble(
	padre: Node,
	nombre: String,
	textura: Texture2D,
	posicion: Vector2,
	escala: Vector2 = Vector2.ONE,
	z: int = 1,
	flip_h: bool = false
) -> void:
	if is_instance_valid(_torres):
		_torres.call("_agregar_sprite_mueble", padre, nombre, textura, posicion, escala, z, flip_h)


func get_global_mouse_position() -> Vector2:
	return _torres.get_global_mouse_position() if is_instance_valid(_torres) else Vector2.ZERO


func _registrar_huella_mueble_posada(sprite: Sprite2D, textura: Texture2D) -> void:
	if not is_instance_valid(sprite) or textura == null:
		return
	var huella := Rect2(Vector2.ZERO, textura.get_size())
	var imagen := textura.get_image()
	if imagen != null:
		var opacos := imagen.get_used_rect()
		if opacos.size.x > 0 and opacos.size.y > 0:
			huella = Rect2(Vector2(float(opacos.position.x), float(opacos.position.y)), Vector2(float(opacos.size.x), float(opacos.size.y)))
	if sprite.centered:
		huella.position -= textura.get_size() * 0.5
	sprite.set_meta("posada_hitbox_rect", huella)


## Registra las reglas de colocación de los muebles que se crean al construir un interior de Posada.
## Devuelve true cuando el mueble conserva un objetivo de interacción específico de la habitación propia.
func registrar_mueble_base_posada(
	sprite: Sprite2D,
	nombre: String,
	textura: Texture2D,
	posicion: Vector2
) -> bool:
	if not is_instance_valid(sprite) or textura == null:
		return false

	_registrar_huella_mueble_posada(sprite, textura)
	sprite.set_meta("posada_mueble_ocupa_espacio", true)

	var ids_editables := {
		"CamaHabitacionPropia": "cama",
		"ArmarioHabitacionPropia": "armario",
		"CofreHabitacionPropia": "cofre",
		"EscritorioHabitacionPropia": "escritorio",
		"SillaHabitacionPropia": "silla"
	}
	if ids_editables.has(nombre):
		sprite.set_meta("posada_mueble_editable", true)
		sprite.set_meta("posada_mueble_id", str(ids_editables[nombre]))
		sprite.set_meta("posada_posicion_base", posicion)

	return nombre in ["CamaHabitacionPropia", "CofreHabitacionPropia"]


static func obtener_rectangulo_huella_mueble(sprite: Sprite2D, cuarto: Node2D) -> Rect2:
	if not is_instance_valid(sprite) or not is_instance_valid(cuarto):
		return Rect2()
	var huella := sprite.get_rect()
	var huella_guardada: Variant = sprite.get_meta("posada_hitbox_rect", huella)
	if typeof(huella_guardada) == TYPE_RECT2:
		huella = huella_guardada
	if sprite.flip_h:
		huella.position.x = -huella.end.x
	var transformacion: Transform2D = cuarto.global_transform.affine_inverse() * sprite.global_transform
	var p0 := transformacion * huella.position
	var p1 := transformacion * Vector2(huella.end.x, huella.position.y)
	var p2 := transformacion * huella.end
	var p3 := transformacion * Vector2(huella.position.x, huella.end.y)
	var minimo := Vector2(minf(minf(p0.x, p1.x), minf(p2.x, p3.x)), minf(minf(p0.y, p1.y), minf(p2.y, p3.y)))
	var maximo := Vector2(maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x)), maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y)))
	return Rect2(minimo, maximo - minimo)


static func validar_rectangulo_mueble_posada(candidato: Rect2, limites: Rect2, obstaculos: Array[Rect2], zona_paso: Rect2, margen: float = 12.0, separacion: float = 4.0) -> bool:
	if candidato.size.x <= 0.0 or candidato.size.y <= 0.0:
		return false
	var area_util := Rect2(limites.position + Vector2(margen, margen), limites.size - Vector2(margen * 2.0, margen * 2.0))
	if area_util.size.x <= 0.0 or area_util.size.y <= 0.0:
		return false
	if candidato.position.x < area_util.position.x or candidato.position.y < area_util.position.y:
		return false
	if candidato.end.x > area_util.end.x or candidato.end.y > area_util.end.y:
		return false
	if zona_paso.size.x > 0.0 and zona_paso.size.y > 0.0 and candidato.intersects(zona_paso):
		return false
	var candidato_ampliado := candidato.grow(separacion * 0.5)
	for obstaculo in obstaculos:
		if obstaculo.size.x <= 0.0 or obstaculo.size.y <= 0.0:
			continue
		if candidato_ampliado.intersects(obstaculo.grow(separacion * 0.5)):
			return false
	return true

func _obtener_estado_posada() -> Dictionary:
	var estado_variant: Variant = GameState.world_state.flags.get(POSADA_FLAG, {})
	if estado_variant is Dictionary:
		return (estado_variant as Dictionary).duplicate(true)
	return {}


func _obtener_nivel_ampliacion_posada() -> int:
	var estado := _obtener_estado_posada()
	return clampi(int(estado.get("nivel_ampliacion", 0)), 0, POSADA_MAX_NIVEL_AMPLIACION)


static func calcular_geometria_expansion_posada(dimensiones_base: Vector2, nivel: int) -> Dictionary:
	var nivel_validado := clampi(nivel, 0, POSADA_MAX_NIVEL_AMPLIACION)
	var extra := float(nivel_validado) * POSADA_ALTO_EXTRA_POR_NIVEL
	var dimensiones := Vector2(maxf(16.0, dimensiones_base.x), maxf(16.0, dimensiones_base.y) + extra)
	var desplazamiento := Vector2(0.0, -extra * 0.5)
	return {
		"dimensiones": dimensiones,
		"desplazamiento": desplazamiento,
		"limites": Rect2(desplazamiento - dimensiones * 0.5, dimensiones)
	}


static func resolver_posicion_arrastre_mueble_posada(
	posicion_original: Vector2,
	posicion_propuesta: Vector2,
	posicion_valida: bool
) -> Vector2:
	return posicion_propuesta if posicion_valida else posicion_original


func _obtener_limites_habitacion_posada() -> Rect2:
	var nivel := _obtener_nivel_ampliacion_posada()
	var extra := float(nivel) * POSADA_ALTO_EXTRA_POR_NIVEL
	return Rect2(Vector2(75.0, -245.0 - extra), Vector2(260.0, 200.0 + extra))


func _actualizar_geometria_exterior_posada(cuarto: Node2D) -> void:
	var geometria := calcular_geometria_expansion_posada(
		_obtener_dimensiones_interior("posada"),
		_obtener_nivel_ampliacion_posada()
	)
	var dimensiones: Vector2 = geometria["dimensiones"]
	var desplazamiento: Vector2 = geometria["desplazamiento"]
	_interior_ancho_actual = dimensiones.x
	_interior_alto_actual = dimensiones.y
	_interior_centro_y_actual = desplazamiento.y

	var acabado := cuarto.get_node_or_null("AcabadoInterior")
	if is_instance_valid(acabado):
		acabado.call("configurar", "posada", dimensiones, "posada")
		acabado.position = desplazamiento

	var mitad := dimensiones * 0.5
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionNorte",
		Vector2(0.0, desplazamiento.y - mitad.y - 4.0),
		Vector2(dimensiones.x + 16.0, 16.0)
	)
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionOeste",
		Vector2(-mitad.x - 4.0, desplazamiento.y),
		Vector2(16.0, dimensiones.y + 16.0)
	)
	_actualizar_colision_perimetro_posada(
		cuarto, "ColisionEste",
		Vector2(mitad.x + 4.0, desplazamiento.y),
		Vector2(16.0, dimensiones.y + 16.0)
	)
	if is_instance_valid(_camara_interior) and _camara_interior.is_current():
		_aplicar_limites_camara_interior()


func _actualizar_colision_perimetro_posada(
	cuarto: Node2D,
	nombre: String,
	posicion: Vector2,
	dimensiones: Vector2
) -> void:
	var cuerpo := cuarto.get_node_or_null(NodePath(nombre)) as StaticBody2D
	if not is_instance_valid(cuerpo):
		return
	var forma := cuerpo.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not is_instance_valid(forma):
		return
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = dimensiones
	cuerpo.position = posicion
	forma.shape = rectangulo


func _comprar_ampliacion_posada() -> void:
	var nivel := _obtener_nivel_ampliacion_posada()
	if nivel >= POSADA_MAX_NIVEL_AMPLIACION:
		return
	var coste := POSADA_COSTES_AMPLIACION[nivel]
	if not GameState.modificar_dinero(-coste):
		Events.notification_pushed.emit("No tienes suficientes monedas para ampliar la habitación.")
		return
	var estado := _obtener_estado_posada()
	estado["nivel_ampliacion"] = nivel + 1
	_guardar_estado_posada(estado)
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if is_instance_valid(cuarto):
		_reconstruir_muros_habitacion_posada(cuarto)
		_actualizar_geometria_exterior_posada(cuarto)
	Events.notification_pushed.emit("Tu habitación ahora tiene más espacio.")
	_mostrar_menu_posada("ampliar")


func _reconstruir_muros_habitacion_posada(cuarto: Node2D) -> void:
	for nombre in [
		"HabitacionMuroFondo_205", "HabitacionMuroFondo_205Visual",
		"HabitacionMuroLateralO_205", "HabitacionMuroLateralO_205Visual",
		"HabitacionMuroLateralE_205", "HabitacionMuroLateralE_205Visual"
	]:
		var muro := cuarto.get_node_or_null(NodePath(nombre))
		if is_instance_valid(muro):
			cuarto.remove_child(muro)
			muro.queue_free()
	var limites := _obtener_limites_habitacion_posada()
	var puerta_y := -45.0
	var fondo_y := limites.position.y
	var alto := limites.size.y
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroFondo_205", Vector2(205.0, fondo_y), Vector2(260.0, 20.0))
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralO_205", Vector2(75.0, (fondo_y + puerta_y) * 0.5), Vector2(20.0, alto))
	_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralE_205", Vector2(335.0, (fondo_y + puerta_y) * 0.5), Vector2(20.0, alto))


func _posada_habitacion_comprada() -> bool:
	var estado := _obtener_estado_posada()
	# La habitación del jugador forma parte de su inicio de partida.
	return bool(estado.get("habitacion_propia", false)) or bool(estado.get("habitacion_alquilada", false))


func _asegurar_habitacion_posada_gratuita() -> void:
	var estado := _obtener_estado_posada()
	if bool(estado.get("habitacion_propia", false)) or bool(estado.get("habitacion_alquilada", false)):
		return

	# Toda partida recibe automáticamente la habitación. El primer periodo
	# completo de 30 días no genera deuda ni requiere una compra en recepción.
	estado["habitacion_alquilada"] = true
	estado["primer_mes_gratis"] = true
	estado["alquiler_deuda"] = 0
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual >= 0:
		estado["inicio_alquiler_dia"] = dia_actual
		estado["proximo_cobro_dia"] = dia_actual + 30
		estado.erase("proximo_cobro_pendiente")
	else:
		# El reloj puede terminar de restaurarse después de crear la zona.
		# El primer cambio de día fijará el inicio sin cobrar días inexistentes.
		estado["proximo_cobro_pendiente"] = true
	_guardar_estado_posada(estado)


func iniciar_en_habitacion_jugador() -> bool:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return false

	_asegurar_habitacion_posada_gratuita()
	if _interior_activo and _entrada_interior_id != "posada":
		_salir_del_interior()
	if not _interior_activo:
		_entrar_al_interior({
			"id": "posada",
			"nombre": "Posada",
			"tipo": "posada",
			"pos": Vector2(360, -53)
		})
	if not _interior_activo:
		return false

	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	_jugador.global_position = cuarto.to_global(_obtener_posicion_cama_posada(cuarto))
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO
	return true


func _obtener_posicion_cama_posada(cuarto: Node2D) -> Vector2:
	var cama := cuarto.get_node_or_null("CamaHabitacionPropia") as Sprite2D
	return cama.position if is_instance_valid(cama) else Vector2(180.0, -190.0)


func reaparecer_jugador_en_habitacion(jugador: Node = null) -> bool:
	if is_instance_valid(jugador) and jugador is Node2D:
		_jugador = jugador as Node2D
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_jugador):
		return false

	if not iniciar_en_habitacion_jugador():
		return false
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	var punto_cama := cuarto.to_global(_obtener_posicion_cama_posada(cuarto))
	if _jugador.has_method("reaparecer_en_red"):
		_jugador.call("reaparecer_en_red", punto_cama)
	else:
		_jugador.global_position = punto_cama
		if _jugador is CharacterBody2D:
			(_jugador as CharacterBody2D).velocity = Vector2.ZERO
	GameState.world_state.flags["zona_actual_tipo"] = "reino_torres"
	GameState.player_state.position = punto_cama
	GameState.player_state.position_valida = true
	return true


func _conectar_calendario_posada() -> void:
	var main := get_tree().root.find_child("Main", true, false)
	if not is_instance_valid(main):
		return
	_atmosfera_posada = main.get_node_or_null("Systems/WorldAtmosphere") as WorldAtmosphere
	if not is_instance_valid(_atmosfera_posada):
		return
	if not _atmosfera_posada.dia_cambiado.is_connected(_al_cambiar_dia_posada):
		_atmosfera_posada.dia_cambiado.connect(_al_cambiar_dia_posada)
	_asegurar_habitacion_posada_gratuita()
	_procesar_cobro_posada()


func _obtener_dia_mundo_absoluto() -> int:
	if not is_instance_valid(_atmosfera_posada):
		return -1
	var tiempo: Dictionary = _atmosfera_posada.obtener_tiempo()
	var dias_por_anio := int(_atmosfera_posada.dias_por_anio)
	if not bool(tiempo.get("calendario_cargado", false)) or dias_por_anio <= 0:
		return -1
	return int(_atmosfera_posada.anio) * dias_por_anio + int(_atmosfera_posada.dia_del_anio)


func _al_cambiar_dia_posada(_dia_del_anio: int, _anio: int) -> void:
	_procesar_cobro_posada()


func _procesar_cobro_posada() -> void:
	var estado := _obtener_estado_posada()
	if not bool(estado.get("habitacion_alquilada", false)):
		return
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual < 0:
		return

	if bool(estado.get("proximo_cobro_pendiente", false)):
		estado["inicio_alquiler_dia"] = dia_actual
		estado["proximo_cobro_dia"] = dia_actual + 30
		estado["proximo_cobro_pendiente"] = false
		_guardar_estado_posada(estado)
		return

	var proximo_cobro := int(estado.get("proximo_cobro_dia", dia_actual + 30))
	var deuda := maxi(0, int(estado.get("alquiler_deuda", 0)))
	var nuevo_cobro := false
	while proximo_cobro <= dia_actual:
		deuda += POSADA_COSTE_HABITACION
		proximo_cobro += 30
		nuevo_cobro = true

	if nuevo_cobro:
		estado["proximo_cobro_dia"] = proximo_cobro
		estado["alquiler_deuda"] = deuda

	var pago_realizado := false
	if deuda > 0 and GameState.obtener_dinero() >= deuda:
		if GameState.modificar_dinero(-deuda):
			Events.notification_pushed.emit("Alquiler de la Posada pagado: %d monedas." % deuda)
			deuda = 0
			pago_realizado = true
			estado["alquiler_deuda"] = 0
	elif nuevo_cobro:
		Events.notification_pushed.emit(
			"El alquiler de %d monedas quedó pendiente. Se cobrará cuando tengas fondos."
			% deuda
		)

	if nuevo_cobro or pago_realizado:
		_guardar_estado_posada(estado)


func _guardar_estado_posada(estado: Dictionary) -> void:
	GameState.world_state.flags[POSADA_FLAG] = estado.duplicate(true)
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _crear_interfaz_posada() -> void:
	if is_instance_valid(_menu_posada_layer):
		return
	_menu_posada_layer = CanvasLayer.new()
	_menu_posada_layer.name = "InterfazPosada"
	_menu_posada_layer.layer = 45
	get_tree().root.add_child(_menu_posada_layer)

	var raiz := Control.new()
	raiz.name = "Raiz"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_posada_layer.add_child(raiz)

	var centrador := CenterContainer.new()
	centrador.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centrador)

	_menu_posada_panel = PanelContainer.new()
	_menu_posada_panel.name = "PanelPosada"
	_menu_posada_panel.custom_minimum_size = Vector2(MENU_LAYOUT.ANCHO_MODAL_TIENDA, MENU_LAYOUT.ALTO_MODAL_TIENDA)
	_menu_posada_panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(_menu_posada_panel, false)
	centrador.add_child(_menu_posada_panel)

	var margen_posada := MarginContainer.new()
	margen_posada.add_theme_constant_override("margin_left", 14)
	margen_posada.add_theme_constant_override("margin_top", 12)
	margen_posada.add_theme_constant_override("margin_right", 14)
	margen_posada.add_theme_constant_override("margin_bottom", 12)
	_menu_posada_panel.add_child(margen_posada)

	_menu_posada_contenido = VBoxContainer.new()
	_menu_posada_contenido.add_theme_constant_override("separation", 8)
	_menu_posada_contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen_posada.add_child(_menu_posada_contenido)


func _crear_boton_posada(texto: String, accion: Callable, deshabilitado: bool = false) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(270, 38)
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.disabled = deshabilitado
	boton.pressed.connect(accion)
	PIXEL_UI_THEME.apply(boton, false)
	_menu_posada_contenido.add_child(boton)
	return boton


func _mostrar_menu_posada(vista: String = "principal") -> void:
	_crear_interfaz_posada()
	if not is_instance_valid(_menu_posada_contenido):
		return
	_menu_posada_vista = vista
	for hijo in _menu_posada_contenido.get_children():
		hijo.queue_free()

	var panel_estado := PanelContainer.new()
	panel_estado.name = "EstadoPosada"
	panel_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	FURNITURE_MENU_LAYOUT.aplicar_superficie(panel_estado, "button")
	_menu_posada_contenido.add_child(panel_estado)

	var margen_estado := MarginContainer.new()
	margen_estado.add_theme_constant_override("margin_left", 8)
	margen_estado.add_theme_constant_override("margin_top", 8)
	margen_estado.add_theme_constant_override("margin_right", 8)
	margen_estado.add_theme_constant_override("margin_bottom", 8)
	panel_estado.add_child(margen_estado)

	_menu_posada_estado = Label.new()
	_menu_posada_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_posada_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_posada_estado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen_estado.add_child(_menu_posada_estado)

	var estado := _obtener_estado_posada()
	var es_propietario_permanente := bool(estado.get("habitacion_propia", false))
	var tiene_habitacion := es_propietario_permanente or bool(estado.get("habitacion_alquilada", false))

	match vista:
		"principal":
			if es_propietario_permanente:
				_menu_posada_estado.text = "Tu habitación es propia y permanente. Está al final del pasillo, a la derecha.\nCama: descanso nocturno · Cofre: almacenamiento · Escritorio: calendario."
				_crear_boton_posada("Tienda de muebles", Callable(self, "_mostrar_menu_posada").bind("muebles"))
				_crear_boton_posada("Ampliar habitación", Callable(self, "_mostrar_menu_posada").bind("ampliar"))
			elif tiene_habitacion:
				var dia_actual := _obtener_dia_mundo_absoluto()
				var dias_restantes := maxi(0, int(estado.get("proximo_cobro_dia", dia_actual + 30)) - dia_actual) if dia_actual >= 0 else 30
				var deuda := maxi(0, int(estado.get("alquiler_deuda", 0)))
				_menu_posada_estado.text = "Tu habitación está disponible. El primer mes fue gratuito; después cuesta 100 monedas cada 30 días. Próximo cobro en %d días.\nCama: descanso nocturno · Cofre: almacenamiento · Escritorio: calendario." % dias_restantes
				if deuda > 0:
					_menu_posada_estado.text += "\nAlquiler pendiente: %d monedas." % deuda
				_crear_boton_posada("Tienda de muebles", Callable(self, "_mostrar_menu_posada").bind("muebles"))
				_crear_boton_posada("Ampliar habitación", Callable(self, "_mostrar_menu_posada").bind("ampliar"))
			else:
				_menu_posada_estado.text = "La habitación central está disponible. El primer mes es gratis; después el alquiler cuesta 100 monedas cada 30 días."
		"comprar":
			_menu_posada_estado.text = "Recorre el pasillo de la derecha y alquila la habitación central. El primer mes es gratuito."
		"muebles":
			if not tiene_habitacion:
				_menu_posada_estado.text = "Primero debes alquilar tu habitación en el pasillo."
			else:
				_menu_posada_estado.text = "Muebles"
				_construir_tienda_muebles_posada()
		"ampliar":
			var nivel_ampliacion := _obtener_nivel_ampliacion_posada()
			if nivel_ampliacion >= POSADA_MAX_NIVEL_AMPLIACION:
				_menu_posada_estado.text = "Tu habitación ya alcanzó su tamaño máximo."
			else:
				var coste := POSADA_COSTES_AMPLIACION[nivel_ampliacion]
				_menu_posada_estado.text = "Nivel actual: %d/%d. La ampliación añade 80 píxeles de profundidad y conserva tus muebles. Coste: %d monedas." % [nivel_ampliacion, POSADA_MAX_NIVEL_AMPLIACION, coste]
				_crear_boton_posada("Ampliar por %d monedas" % coste, Callable(self, "_comprar_ampliacion_posada"), GameState.obtener_dinero() < coste)

	var barra_posada := HBoxContainer.new()
	barra_posada.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra_posada.alignment = BoxContainer.ALIGNMENT_END
	var cerrar_posada := Button.new()
	cerrar_posada.text = "×"
	cerrar_posada.custom_minimum_size = Vector2(32, 32)
	cerrar_posada.pressed.connect(_cerrar_menu_posada)
	barra_posada.add_child(cerrar_posada)
	PIXEL_UI_THEME.apply(cerrar_posada, false)
	_menu_posada_contenido.add_child(barra_posada)
	_menu_posada_contenido.move_child(barra_posada, 0)
	_menu_posada_layer.visible = true
	call_deferred("_ajustar_panel_posada")


func _ajustar_panel_posada() -> void:
	if not is_instance_valid(_menu_posada_panel) or not _menu_posada_panel.is_inside_tree():
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_menu_posada_panel.custom_minimum_size = Vector2(
		minf(MENU_LAYOUT.ANCHO_MODAL_TIENDA, maxf(MENU_LAYOUT.ANCHO_MODAL_TIENDA_MINIMO, viewport_size.x - 24.0)),
		minf(MENU_LAYOUT.ALTO_MODAL_TIENDA, maxf(MENU_LAYOUT.ALTO_MODAL_TIENDA_MINIMO, viewport_size.y - 24.0))
	)
	_menu_posada_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_posada_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MENU_LAYOUT.vigilar_panel_centrado(_menu_posada_panel, 18.0)


func _obtener_textura_mueble_posada(mueble_id: String) -> Texture2D:
	match mueble_id:
		"mesa": return MUEBLE_MESA
		"silla": return MUEBLE_SILLA_FRENTE
		"armario": return MUEBLE_ARMARIO
		"cofre": return MUEBLE_COFRE
		"escritorio": return MUEBLE_MESA_DOCUMENTOS
		"cocina": return MUEBLE_COCINA
	return null


func _construir_tienda_muebles_posada() -> void:
	var layout: Dictionary = FURNITURE_MENU_LAYOUT.crear_selector_dos_paneles(
		_menu_posada_contenido,
		232.0,
		270.0,
		3
	)
	var lista := layout.get("list_content") as GridContainer
	var detalle := layout.get("detail_content") as VBoxContainer
	if not is_instance_valid(lista) or not is_instance_valid(detalle):
		return

	var grupo := ButtonGroup.new()
	var seleccion_valida := false
	var catalogo_muebles := POSADA_FURNITURE_CATALOG.obtener_catalogo_muebles()
	for mueble: Dictionary in catalogo_muebles:
		var id := str(mueble.get("id", ""))
		if id == POSADA_FURNITURE_CATALOG.COCINA_ID:
			continue # La cocina se compra exclusivamente en la Forja.
		var nombre: String = str(mueble.get("nombre", id.capitalize()))
		var seleccionado := id == _posada_mueble_seleccionado
		seleccion_valida = seleccion_valida or seleccionado
		var boton: Button = FURNITURE_MENU_LAYOUT.crear_boton_mueble(
			_obtener_textura_mueble_posada(id),
			nombre,
			0,
			seleccionado,
			grupo
		)
		boton.pressed.connect(_seleccionar_mueble_posada.bind(id))
		lista.add_child(boton)

	if not seleccion_valida:
		for mueble: Dictionary in catalogo_muebles:
			var id := str(mueble.get("id", ""))
			if id != POSADA_FURNITURE_CATALOG.COCINA_ID:
				_posada_mueble_seleccionado = id
				break
	_mostrar_detalle_mueble_posada(detalle)


func _seleccionar_mueble_posada(mueble_id: String) -> void:
	_posada_mueble_seleccionado = mueble_id
	_mostrar_menu_posada("muebles")


func _mostrar_detalle_mueble_posada(detalle: VBoxContainer) -> void:
	for hijo in detalle.get_children():
		hijo.queue_free()
	var definicion := POSADA_FURNITURE_CATALOG.obtener_mueble(_posada_mueble_seleccionado)
	if definicion.is_empty():
		return

	var imagen: TextureRect = FURNITURE_MENU_LAYOUT.crear_superficie_detalle(detalle, Vector2(116.0, 116.0))
	imagen.texture = _obtener_textura_mueble_posada(_posada_mueble_seleccionado)
	var nombre := Label.new()
	nombre.text = str(definicion.get("nombre", "Mueble"))
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.add_theme_font_size_override("font_size", 13)
	detalle.add_child(nombre)

	var info := Label.new()
	info.text = "%d monedas · En habitación: %d" % [
		int(definicion.get("precio", 0)),
		_obtener_stock_mueble_posada(_posada_mueble_seleccionado)
	]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11)
	detalle.add_child(info)

	var comprar := Button.new()
	comprar.text = "Comprar"
	comprar.custom_minimum_size = Vector2(0.0, 36.0)
	comprar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comprar.disabled = GameState.obtener_dinero() < int(definicion.get("precio", 0))
	comprar.pressed.connect(_comprar_mueble_posada.bind(_posada_mueble_seleccionado))
	detalle.add_child(comprar)
	PIXEL_UI_THEME.apply(comprar, false)


func _cerrar_menu_posada() -> void:
	if is_instance_valid(_menu_posada_layer):
		_menu_posada_layer.visible = false


func _comprar_mueble_posada(mueble_id: String) -> void:
	var definicion := POSADA_FURNITURE_CATALOG.obtener_mueble(mueble_id)
	var precio := int(definicion.get("precio", -1))
	if precio < 0:
		push_warning("Posada: intento de compra con un mueble desconocido: " + mueble_id)
		return
	if not GameState.modificar_dinero(-precio):
		if is_instance_valid(_menu_posada_estado):
			_menu_posada_estado.text = "No tienes suficientes monedas."
		return
	var estado := _obtener_estado_posada()
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	_guardar_estado_posada(estado)
	if is_instance_valid(_menu_posada_estado):
		_menu_posada_estado.text = "Compraste: " + mueble_id.capitalize() + ". Ya está disponible para colocar."
	_mostrar_menu_posada("muebles")


func _agregar_muro_pasillo_posada(padre: Node, nombre: String, posicion: Vector2, dimensiones: Vector2) -> void:
	var textura := load("res://assets/tilesets/Muro Madera Oscuro.png") as Texture2D
	if textura != null:
		var sprite := Sprite2D.new()
		sprite.name = nombre + "Visual"
		sprite.texture = textura
		sprite.centered = true
		sprite.position = posicion
		sprite.region_enabled = true
		sprite.region_rect = Rect2(Vector2.ZERO, dimensiones + Vector2(2.0, 2.0))
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = -8
		padre.add_child(sprite)
	var cuerpo := StaticBody2D.new()
	cuerpo.name = nombre
	cuerpo.position = posicion
	var forma := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = dimensiones
	forma.shape = rectangulo
	cuerpo.add_child(forma)
	padre.add_child(cuerpo)


func _construir_pasillo_posada(cuarto: Node2D) -> void:
	# Distribución compacta: recepción al oeste, tres cuartos al norte y
	# corredor corto frente a las puertas.
	# Se conserva libre el tramo x=-12..132 para llegar a la salida del vestíbulo.
	_agregar_muro_pasillo_posada(cuarto, "PasilloMuroSur", Vector2(322.0, 55.0), Vector2(380.0, 20.0))
	_agregar_muro_pasillo_posada(cuarto, "PasilloMuroEste", Vector2(502.0, 5.0), Vector2(20.0, 110.0))
	var nivel_ampliacion := _obtener_nivel_ampliacion_posada()
	for centro_x: float in [0.0, 205.0, 410.0]:
		var es_habitacion_propia := centro_x == 205.0
		var ancho_habitacion := 190.0
		var alto_habitacion := 200.0
		var y_puerta := -45.0
		if es_habitacion_propia:
			ancho_habitacion = 260.0
			alto_habitacion += float(nivel_ampliacion) * POSADA_ALTO_EXTRA_POR_NIVEL
		var y_fondo := y_puerta - alto_habitacion
		var y_centro := (y_fondo + y_puerta) * 0.5
		var mitad_ancho := ancho_habitacion / 2.0
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroFondo_%d" % int(centro_x), Vector2(centro_x, y_fondo), Vector2(ancho_habitacion, 20.0))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralO_%d" % int(centro_x), Vector2(centro_x - mitad_ancho, y_centro), Vector2(20.0, alto_habitacion))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroLateralE_%d" % int(centro_x), Vector2(centro_x + mitad_ancho, y_centro), Vector2(20.0, alto_habitacion))
		var ancho_muro_inferior := 70.0
		var desplazamiento_muro_inferior := 60.0
		if es_habitacion_propia:
			desplazamiento_muro_inferior = 95.0
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroInferiorO_%d" % int(centro_x), Vector2(centro_x - desplazamiento_muro_inferior, y_puerta), Vector2(ancho_muro_inferior, 20.0))
		_agregar_muro_pasillo_posada(cuarto, "HabitacionMuroInferiorE_%d" % int(centro_x), Vector2(centro_x + desplazamiento_muro_inferior, y_puerta), Vector2(ancho_muro_inferior, 20.0))
		var puerta := StaticBody2D.new()
		puerta.name = "PuertaHabitacionPropia" if es_habitacion_propia else "PuertaHabitacion_%d" % int(centro_x)
		puerta.position = Vector2(centro_x, y_puerta)
		var forma_puerta := CollisionShape2D.new()
		forma_puerta.name = "CollisionShape2D"
		var rect_puerta := RectangleShape2D.new()
		rect_puerta.size = Vector2(110.0, 20.0)
		forma_puerta.shape = rect_puerta
		puerta.add_child(forma_puerta)
		var visual_puerta := Sprite2D.new()
		visual_puerta.name = "PuertaVisual"
		visual_puerta.texture = MUEBLE_PUERTA
		visual_puerta.centered = true
		visual_puerta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visual_puerta.z_index = -7
		puerta.add_child(visual_puerta)
		cuarto.add_child(puerta)

	# Cuartos de huéspedes: mobiliario agrupado sin invadir el corredor.
	_agregar_sprite_mueble(cuarto, "CamaHuespedOeste", MUEBLE_CAMA, Vector2(-28.0, -200.0), Vector2(1.2, 1.2), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHuespedOeste", MUEBLE_ARMARIO, Vector2(43.0, -200.0), Vector2(0.85, 0.85), 1)
	_agregar_sprite_mueble(cuarto, "CofreHuespedOeste", MUEBLE_COFRE, Vector2(-28.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "MesaHuespedOeste", MUEBLE_MESA, Vector2(43.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "SillaHuespedOeste", MUEBLE_SILLA_FRENTE, Vector2(43.0, -80.0), Vector2(0.75, 0.75), 1)
	# Habitación del jugador, centrada en x=240.
	_agregar_sprite_mueble(cuarto, "CamaHabitacionPropia", MUEBLE_CAMA, Vector2(132.0, -185.0), Vector2(1.25, 1.25), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHabitacionPropia", MUEBLE_ARMARIO, Vector2(280.0, -185.0), Vector2(1.0, 1.0), 1)
	_agregar_sprite_mueble(cuarto, "CofreHabitacionPropia", MUEBLE_COFRE, Vector2(130.0, -110.0), Vector2(0.95, 0.95), 1)
	_agregar_sprite_mueble(cuarto, "EscritorioHabitacionPropia", MUEBLE_MESA_DOCUMENTOS, Vector2(280.0, -110.0), Vector2(0.88, 0.88), 1)
	_agregar_sprite_mueble(cuarto, "SillaHabitacionPropia", MUEBLE_SILLA_FRENTE, Vector2(280.0, -76.0), Vector2(0.82, 0.82), 1)
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionCamaJugador", Vector2(132.0, -155.0), "cama")
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionCofreJugador", Vector2(130.0, -110.0), "cofre")
	_agregar_interaccion_mueble_posada(cuarto, "InteraccionEscritorioJugador", Vector2(280.0, -110.0), "calendario")
	(cuarto.get_node("CofreHabitacionPropia") as Sprite2D).set_meta("posada_interaccion_node", "InteraccionCofreJugador")
	(cuarto.get_node("EscritorioHabitacionPropia") as Sprite2D).set_meta("posada_interaccion_node", "InteraccionEscritorioJugador")
	_agregar_objetivo_habitacion_posada(
		cuarto,
		"ObjetivoAbrirPuertaHabitacion",
		Vector2(205.0, -45.0),
		"Abrir puerta",
		Callable(self, "_puede_abrir_puerta_habitacion_posada"),
		Callable(self, "_interactuar_abrir_puerta_habitacion_posada")
	)
	if bool(_obtener_estado_posada().get("puerta_habitacion_abierta", false)):
		_abrir_puerta_habitacion_jugador(cuarto, false)
	_agregar_sprite_mueble(cuarto, "CamaHuespedEste", MUEBLE_CAMA, Vector2(382.0, -200.0), Vector2(1.2, 1.2), 1)
	_agregar_sprite_mueble(cuarto, "ArmarioHuespedEste", MUEBLE_ARMARIO, Vector2(453.0, -200.0), Vector2(0.85, 0.85), 1)
	_agregar_sprite_mueble(cuarto, "CofreHuespedEste", MUEBLE_COFRE, Vector2(382.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "MesaHuespedEste", MUEBLE_MESA, Vector2(453.0, -115.0), Vector2(0.8, 0.8), 1)
	_agregar_sprite_mueble(cuarto, "SillaHuespedEste", MUEBLE_SILLA_FRENTE, Vector2(453.0, -80.0), Vector2(0.75, 0.75), 1)
	_aplicar_muebles_retirados_posada(cuarto)
	_reconstruir_muebles_adicionales_posada(cuarto)
	_aplicar_posiciones_muebles_posada(cuarto)
	# Al volver a cargar una partida ampliada, el suelo, el perímetro
	# exterior y sus colisiones deben recuperar el mismo volumen que el cuarto.
	if _obtener_nivel_ampliacion_posada() > 0:
		_actualizar_geometria_exterior_posada(cuarto)


func _crear_control_editor_posada() -> void:
	if is_instance_valid(_posada_editor_layer):
		_posada_editor_layer.queue_free()
	_posada_editor_layer = CanvasLayer.new()
	_posada_editor_layer.name = "EditorHabitacionPosada"
	_posada_editor_layer.layer = 90
	add_child(_posada_editor_layer)
	var raiz := Control.new()
	raiz.name = "Controles"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_posada_editor_layer.add_child(raiz)
	_posada_editor_boton = Button.new()
	_posada_editor_boton.name = "EditarHabitacion"
	_posada_editor_boton.text = "Editar habitación"
	_posada_editor_boton.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_posada_editor_boton.offset_left = 18.0
	_posada_editor_boton.offset_top = 18.0
	_posada_editor_boton.offset_right = 190.0
	_posada_editor_boton.offset_bottom = 58.0
	_posada_editor_boton.mouse_filter = Control.MOUSE_FILTER_STOP
	_posada_editor_boton.pressed.connect(_alternar_modo_edicion_posada)
	raiz.add_child(_posada_editor_boton)
	PIXEL_UI_THEME.apply(_posada_editor_boton, false)
	_crear_panel_inventario_muebles_posada(raiz)


func _crear_panel_inventario_muebles_posada(raiz: Control) -> void:
	_posada_editor_panel = PanelContainer.new()
	_posada_editor_panel.name = "InventarioMueblesPosada"
	_posada_editor_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_posada_editor_panel.offset_left = 18.0
	_posada_editor_panel.offset_right = 264.0
	_posada_editor_panel.offset_top = -160.0
	_posada_editor_panel.offset_bottom = 160.0
	_posada_editor_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_posada_editor_panel.visible = false
	FURNITURE_MENU_LAYOUT.aplicar_superficie(_posada_editor_panel, "floating")
	raiz.add_child(_posada_editor_panel)

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 8)
	margen.add_theme_constant_override("margin_top", 8)
	margen.add_theme_constant_override("margin_right", 8)
	margen.add_theme_constant_override("margin_bottom", 8)
	_posada_editor_panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)

	var encabezado := PanelContainer.new()
	encabezado.name = "FurnitureEditorHeader"
	FURNITURE_MENU_LAYOUT.aplicar_superficie(encabezado, "button")
	columna.add_child(encabezado)
	var margen_encabezado := MarginContainer.new()
	margen_encabezado.add_theme_constant_override("margin_left", 6)
	margen_encabezado.add_theme_constant_override("margin_top", 6)
	margen_encabezado.add_theme_constant_override("margin_right", 6)
	margen_encabezado.add_theme_constant_override("margin_bottom", 6)
	encabezado.add_child(margen_encabezado)
	var contenido_encabezado := VBoxContainer.new()
	contenido_encabezado.add_theme_constant_override("separation", 2)
	margen_encabezado.add_child(contenido_encabezado)

	var titulo := Label.new()
	titulo.text = "Muebles"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 14)
	contenido_encabezado.add_child(titulo)

	var ayuda := Label.new()
	ayuda.text = "Clic: colocar · clic derecho: guardar"
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda.add_theme_font_size_override("font_size", 10)
	contenido_encabezado.add_child(ayuda)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 220.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columna.add_child(scroll)

	_posada_editor_lista = GridContainer.new()
	_posada_editor_lista.name = "FurnitureInventoryGrid"
	_posada_editor_lista.columns = 3
	_posada_editor_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_posada_editor_lista.add_theme_constant_override("h_separation", 6)
	_posada_editor_lista.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_posada_editor_lista)
	_actualizar_panel_muebles_posada()


func _alternar_modo_edicion_posada() -> void:
	if _posada_editor_activo:
		_salir_modo_edicion_posada()
	else:
		_entrar_modo_edicion_posada()


func _entrar_modo_edicion_posada() -> void:
	if _posada_editor_activo or not _interior_activo or _entrada_interior_id != "posada":
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto) or not is_instance_valid(_jugador):
		return
	var posicion_jugador_local := cuarto.to_local(_jugador.global_position)
	if not _obtener_limites_habitacion_posada().has_point(posicion_jugador_local):
		return
	_posada_editor_activo = true
	_posada_editor_fisica_original = _jugador.is_physics_processing()
	_posada_editor_input_original = _jugador.is_processing_input()
	_posada_editor_unhandled_original = _jugador.is_processing_unhandled_input()
	_jugador.set_physics_process(false)
	_jugador.set_process_input(false)
	_jugador.set_process_unhandled_input(false)
	_jugador.visible = false
	_posada_editor_camera = get_viewport().get_camera_2d()
	if is_instance_valid(_posada_editor_camera):
		_posada_editor_camera_pos_original = _posada_editor_camera.global_position
		_posada_editor_zoom_original = _posada_editor_camera.zoom
		var limites_habitacion := _obtener_limites_habitacion_posada()
		_posada_editor_camera.global_position = cuarto.to_global(limites_habitacion.position + limites_habitacion.size * 0.5)
		_posada_editor_camera.zoom = Vector2(1.15, 1.15)
		_posada_editor_camera.reset_smoothing()
	if is_instance_valid(_posada_editor_boton):
		_posada_editor_boton.text = "Guardar habitación"
	if is_instance_valid(_posada_editor_panel):
		_posada_editor_panel.visible = true
	_actualizar_panel_muebles_posada()
	Events.notification_pushed.emit("Arrastra los muebles para moverlos. Clic derecho sobre uno para guardarlo en el panel izquierdo.")


func _salir_modo_edicion_posada() -> void:
	if not _posada_editor_activo:
		return
	_cancelar_seleccion_mueble_posada()
	_guardar_posiciones_muebles_posada()
	_posada_editor_activo = false
	if is_instance_valid(_jugador):
		_jugador.visible = true
		_jugador.set_physics_process(_posada_editor_fisica_original)
		_jugador.set_process_input(_posada_editor_input_original)
		_jugador.set_process_unhandled_input(_posada_editor_unhandled_original)
	if is_instance_valid(_posada_editor_camera):
		_posada_editor_camera.global_position = _posada_editor_camera_pos_original
		_posada_editor_camera.zoom = _posada_editor_zoom_original
		_posada_editor_camera.reset_smoothing()
	_posada_editor_camera = null
	if is_instance_valid(_posada_editor_boton):
		_posada_editor_boton.text = "Editar habitación"
	if is_instance_valid(_posada_editor_panel):
		_posada_editor_panel.visible = false
	if not GameState.active_save_id.is_empty():
		GameState.call_deferred("guardar_partida")
	Events.notification_pushed.emit("Distribución de la habitación guardada.")


func _input(event: InputEvent) -> void:
	if not _posada_editor_activo:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_salir_modo_edicion_posada()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton:
		return
	var raton := event as InputEventMouseButton
	# El botón de guardar debe seguir recibiendo su propio clic; el resto de
	# los eventos se capturan aquí antes de que otros controles de la HUD
	# puedan consumirlos y bloquear el arrastre de los sprites del mundo.
	if is_instance_valid(_posada_editor_boton) and _posada_editor_boton.visible:
		if _posada_editor_boton.get_global_rect().has_point(raton.position):
			return
	if is_instance_valid(_posada_editor_panel) and _posada_editor_panel.visible:
		if _posada_editor_panel.get_global_rect().has_point(raton.position):
			return
	if raton.button_index == MOUSE_BUTTON_RIGHT and raton.pressed:
		if is_instance_valid(_posada_editor_mueble):
			_cancelar_seleccion_mueble_posada()
		else:
			var mueble_bajo_cursor := _buscar_mueble_posada_bajo_cursor()
			if is_instance_valid(mueble_bajo_cursor):
				_retirar_mueble_posada(mueble_bajo_cursor)
		get_viewport().set_input_as_handled()
		return
	if raton.button_index != MOUSE_BUTTON_LEFT:
		return
	if raton.pressed:
		if not is_instance_valid(_posada_editor_mueble):
			var encontrado := _buscar_mueble_posada_bajo_cursor()
			if is_instance_valid(encontrado):
				_seleccionar_mueble_posada_editor(encontrado)
	else:
		if is_instance_valid(_posada_editor_mueble) and _posada_editor_arrastrando:
			_posada_editor_arrastrando = false
			if _validar_posicion_mueble_posada(_posada_editor_mueble):
				_guardar_posiciones_muebles_posada()
				_cancelar_seleccion_mueble_posada(false)
			else:
				# Rechazar la posición deja el mueble exactamente donde estaba y
				# libera la selección para poder volver a arrastrarlo enseguida.
				_posada_editor_mueble.position = resolver_posicion_arrastre_mueble_posada(
					_posada_editor_posicion_original,
					_posada_editor_mueble.position,
					false
				)
				_cancelar_seleccion_mueble_posada(false)
				Events.notification_pushed.emit("Ese lugar está ocupado o fuera de tu habitación.")
	get_viewport().set_input_as_handled()


func _actualizar_vista_editor_posada() -> void:
	if not is_instance_valid(_posada_editor_mueble):
		return
	if _posada_editor_arrastrando:
		_posada_editor_mueble.global_position = _torres.get_global_mouse_position() + _posada_editor_offset_cursor
	var valido := _validar_posicion_mueble_posada(_posada_editor_mueble)
	var material := _posada_editor_mueble.material as ShaderMaterial
	if is_instance_valid(material):
		material.set_shader_parameter("outline_color", Color(1.0, 0.82, 0.12, 1.0) if valido else Color(1.0, 0.12, 0.08, 1.0))


func _buscar_mueble_posada_bajo_cursor() -> Sprite2D:
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return null
	var raton := _torres.get_global_mouse_position()
	var muebles := _obtener_muebles_editables_posada(cuarto)
	var mejor_mueble: Sprite2D = null
	var mejor_z := -2147483648
	# Los huecos transparentes del sprite no interceptan el clic.
	# Se prioriza el elemento que realmente queda encima en el dibujo.
	for i in range(muebles.size() - 1, -1, -1):
		var sprite := muebles[i]
		if sprite.z_index < mejor_z:
			continue
		var punto_local := sprite.to_local(raton)
		if not sprite.get_rect().has_point(punto_local):
			continue
		if not sprite.is_pixel_opaque(punto_local):
			continue
		if sprite.z_index > mejor_z or mejor_mueble == null:
			mejor_mueble = sprite
			mejor_z = sprite.z_index
	return mejor_mueble


func _obtener_muebles_editables_posada(cuarto: Node2D) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	for hijo in cuarto.get_children():
		if hijo is Sprite2D and hijo.has_meta("posada_mueble_editable") and bool(hijo.get_meta("posada_mueble_editable")):
			resultado.append(hijo as Sprite2D)
	return resultado


func _seleccionar_mueble_posada_editor(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	_posada_editor_mueble = sprite
	_posada_editor_arrastrando = true
	_posada_editor_posicion_original = sprite.position
	_posada_editor_offset_cursor = sprite.global_position - _torres.get_global_mouse_position()
	_posada_editor_z_original = sprite.z_index
	sprite.z_index = 20
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 outline_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
void fragment() {
	vec4 tint = COLOR;
	vec4 base = texture(TEXTURE, UV) * tint;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float borde = 0.0;
	borde = max(borde, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	borde = max(borde, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	borde = max(borde, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	borde = max(borde, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	if (base.a < 0.1 && borde > 0.1) {
		COLOR = outline_color * tint.a;
	} else {
		COLOR = base;
	}
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("outline_color", Color(1.0, 0.82, 0.12, 1.0))
	sprite.material = material
	sprite.modulate.a = 0.72


func _cancelar_seleccion_mueble_posada(restaurar: bool = true) -> void:
	if not is_instance_valid(_posada_editor_mueble):
		_posada_editor_mueble = null
		return
	if restaurar:
		_posada_editor_mueble.position = _posada_editor_posicion_original
	_posada_editor_mueble.material = null
	_posada_editor_mueble.modulate = Color.WHITE
	_posada_editor_mueble.z_index = _posada_editor_z_original
	_posada_editor_mueble = null
	_posada_editor_arrastrando = false


func _obtener_muebles_posada_que_ocupan_espacio(cuarto: Node2D) -> Array[Sprite2D]:
	var resultado: Array[Sprite2D] = []
	for nodo in cuarto.find_children("*", "Sprite2D", true, false):
		if not nodo is Sprite2D:
			continue
		var sprite := nodo as Sprite2D
		if bool(sprite.get_meta("posada_mueble_ocupa_espacio", false)):
			resultado.append(sprite)
	return resultado


func _validar_posicion_mueble_posada(sprite: Sprite2D) -> bool:
	if not is_instance_valid(sprite):
		return false
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return false
	var limites := _obtener_limites_habitacion_posada()
	var candidato := obtener_rectangulo_huella_mueble(sprite, cuarto)
	var obstaculos: Array[Rect2] = []
	for otro in _obtener_muebles_posada_que_ocupan_espacio(cuarto):
		if otro == sprite:
			continue
		obstaculos.append(obtener_rectangulo_huella_mueble(otro, cuarto))
	var zona_paso := Rect2(Vector2(182.0, limites.position.y), Vector2(46.0, limites.size.y))
	return validar_rectangulo_mueble_posada(candidato, limites, obstaculos, zona_paso, POSADA_MARGEN_PARED, POSADA_SEPARACION_MUEBLES)


func _buscar_posicion_libre_mueble_posada(sprite: Sprite2D, preferencia: Vector2) -> bool:
	if not is_instance_valid(sprite):
		return false
	var limites := _obtener_limites_habitacion_posada()
	var candidatos: Array[Vector2] = []
	var y := limites.position.y + POSADA_MARGEN_PARED + 18.0
	while y <= limites.end.y - POSADA_MARGEN_PARED - 18.0:
		var x := limites.position.x + POSADA_MARGEN_PARED + 18.0
		while x <= limites.end.x - POSADA_MARGEN_PARED - 18.0:
			candidatos.append(Vector2(x, y))
			x += POSADA_PASO_COLOCACION
		y += POSADA_PASO_COLOCACION
	candidatos.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(preferencia) < b.distance_squared_to(preferencia)
	)
	var posicion_original := sprite.position
	for candidato in candidatos:
		sprite.position = candidato
		if _validar_posicion_mueble_posada(sprite):
			return true
	sprite.position = posicion_original
	return false


func _aplicar_posiciones_muebles_posada(cuarto: Node2D) -> void:
	var guardadas_variant: Variant = GameState.world_state.flags.get("posada_muebles_posiciones", {})
	if guardadas_variant is Dictionary:
		var guardadas := guardadas_variant as Dictionary
		for nombre in guardadas.keys():
			var sprite := cuarto.get_node_or_null(NodePath(str(nombre))) as Sprite2D
			var posicion_variant: Variant = guardadas[nombre]
			if not is_instance_valid(sprite) or not posicion_variant is Dictionary:
				continue
			var posicion := posicion_variant as Dictionary
			sprite.position = Vector2(float(posicion.get("x", sprite.position.x)), float(posicion.get("y", sprite.position.y)))
	for sprite in _obtener_muebles_editables_posada(cuarto):
		if _validar_posicion_mueble_posada(sprite):
			continue
		var preferencia := sprite.position
		var base_variant: Variant = sprite.get_meta("posada_posicion_base", preferencia)
		var base: Vector2 = preferencia
		if typeof(base_variant) == TYPE_VECTOR2:
			base = base_variant
		sprite.position = base
		if not _validar_posicion_mueble_posada(sprite) and not _buscar_posicion_libre_mueble_posada(sprite, preferencia):
			push_warning("Posada: no se encontró una posición libre para " + sprite.name + "; se conservó su ubicación base.")
	_sincronizar_interacciones_muebles_posada(cuarto)


func _obtener_stock_mueble_posada(mueble_id: String) -> int:
	var estado := _obtener_estado_posada()
	var total := 0
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		if variante is Dictionary:
			total += maxi(0, int((variante as Dictionary).get(mueble_id, 0)))
	return total


func _obtener_stock_muebles_posada() -> Dictionary:
	var resultado: Dictionary = {}
	var estado := _obtener_estado_posada()
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		if variante is Dictionary:
			for id in (variante as Dictionary).keys():
				resultado[str(id)] = maxi(0, int(resultado.get(str(id), 0))) + maxi(0, int((variante as Dictionary).get(id, 0)))
	return resultado


func _actualizar_panel_muebles_posada() -> void:
	if not is_instance_valid(_posada_editor_lista):
		return
	for hijo in _posada_editor_lista.get_children():
		_posada_editor_lista.remove_child(hijo)
		hijo.queue_free()
	var stock := _obtener_stock_muebles_posada()
	var orden := ["mesa", "silla", "cofre", "armario", "escritorio", "cocina"]
	var cantidad_total := 0
	for id in orden:
		var cantidad := maxi(0, int(stock.get(id, 0)))
		if cantidad <= 0:
			continue
		cantidad_total += cantidad
		var nombre: String = id.capitalize()
		var boton: Button = FURNITURE_MENU_LAYOUT.crear_boton_mueble(
			_obtener_textura_mueble_posada(id),
			nombre,
			cantidad,
			false,
			null,
			Vector2(68.0, 76.0)
		)
		boton.pressed.connect(_colocar_mueble_desde_panel.bind(id))
		_posada_editor_lista.add_child(boton)
	if cantidad_total == 0:
		var vacio := Label.new()
		vacio.text = "Sin muebles"
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_posada_editor_lista.add_child(vacio)


func _escala_mueble_posada(mueble_id: String) -> Vector2:
	match mueble_id:
		"silla": return Vector2(0.82, 0.82)
		"cofre": return Vector2(0.95, 0.95)
		"armario": return Vector2(0.9, 0.9)
		"escritorio": return Vector2(0.88, 0.88)
		_: return Vector2(0.9, 0.9)


func _crear_mueble_dinamico_posada(cuarto: Node2D, mueble_id: String, nombre: String, posicion: Vector2, escala: Vector2) -> Sprite2D:
	var textura := _obtener_textura_mueble_posada(mueble_id)
	if textura == null:
		return null
	var sprite := Sprite2D.new()
	sprite.name = nombre
	sprite.texture = textura
	sprite.position = posicion
	sprite.scale = escala
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 1
	sprite.set_meta("posada_mueble_editable", true)
	sprite.set_meta("posada_mueble_dinamico", true)
	sprite.set_meta("posada_mueble_id", mueble_id)
	sprite.set_meta("posada_mueble_ocupa_espacio", true)
	_registrar_huella_mueble_posada(sprite, textura)
	cuarto.add_child(sprite)
	if mueble_id in ["cofre", "escritorio", "cocina"]:
		var tipo_interaccion := "cofre" if mueble_id == "cofre" else ("calendario" if mueble_id == "escritorio" else "cocina")
		var nombre_objetivo := "Interaccion_" + nombre
		_agregar_interaccion_mueble_posada(cuarto, nombre_objetivo, posicion, tipo_interaccion)
		sprite.set_meta("posada_interaccion_node", nombre_objetivo)
	return sprite


func _reconstruir_muebles_adicionales_posada(cuarto: Node2D) -> void:
	var variante: Variant = GameState.world_state.flags.get("posada_muebles_colocados", [])
	if not variante is Array:
		return
	for registro_variant in variante:
		if not registro_variant is Dictionary:
			continue
		var registro := registro_variant as Dictionary
		var id := str(registro.get("id", ""))
		var nombre := str(registro.get("nombre", ""))
		if id.is_empty() or nombre.is_empty() or cuarto.has_node(NodePath(nombre)):
			continue
		var posicion := Vector2(float(registro.get("x", 205.0)), float(registro.get("y", -145.0)))
		var escala := Vector2(float(registro.get("sx", 0.9)), float(registro.get("sy", 0.9)))
		_crear_mueble_dinamico_posada(cuarto, id, nombre, posicion, escala)


func _aplicar_muebles_retirados_posada(cuarto: Node2D) -> void:
	var estado := _obtener_estado_posada()
	var retirados_variant: Variant = estado.get("muebles_retirados", {})
	if not retirados_variant is Dictionary:
		return
	for nombre_variant in (retirados_variant as Dictionary).keys():
		var nombre := str(nombre_variant)
		var sprite := cuarto.get_node_or_null(NodePath(nombre)) as Sprite2D
		if not is_instance_valid(sprite):
			continue
		var interaccion := str(sprite.get_meta("posada_interaccion_node", ""))
		if not interaccion.is_empty():
			var objetivo := cuarto.get_node_or_null(NodePath(interaccion))
			if is_instance_valid(objetivo):
				cuarto.remove_child(objetivo)
				objetivo.queue_free()
		cuarto.remove_child(sprite)
		sprite.queue_free()


func _colocar_mueble_desde_panel(mueble_id: String) -> void:
	if not _posada_editor_activo or _obtener_stock_mueble_posada(mueble_id) <= 0:
		_actualizar_panel_muebles_posada()
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return
	var nombre := "MueblePosada_%s_%d" % [mueble_id, Time.get_ticks_usec()]
	var sprite := _crear_mueble_dinamico_posada(cuarto, mueble_id, nombre, Vector2(205.0, -145.0), _escala_mueble_posada(mueble_id))
	if not is_instance_valid(sprite):
		return
	var encontrado := _buscar_posicion_libre_mueble_posada(sprite, Vector2(205.0, -145.0))
	if not encontrado:
		var nombre_objetivo := str(sprite.get_meta("posada_interaccion_node", ""))
		if not nombre_objetivo.is_empty():
			var objetivo := cuarto.get_node_or_null(NodePath(nombre_objetivo))
			if is_instance_valid(objetivo):
				cuarto.remove_child(objetivo)
				objetivo.queue_free()
		cuarto.remove_child(sprite)
		sprite.queue_free()
		Events.notification_pushed.emit("No hay espacio libre para colocar ese mueble.")
		return
	var estado := _obtener_estado_posada()
	var restante := 1
	for clave in ["muebles_disponibles", "muebles_comprados"]:
		var variante: Variant = estado.get(clave, {})
		var existencias: Dictionary = variante.duplicate(true) if variante is Dictionary else {}
		var disponible := maxi(0, int(existencias.get(mueble_id, 0)))
		var retirar := mini(restante, disponible)
		existencias[mueble_id] = disponible - retirar
		estado[clave] = existencias
		restante -= retirar
		if restante <= 0:
			break
	_guardar_estado_posada(estado)
	_guardar_posiciones_muebles_posada()
	_actualizar_panel_muebles_posada()
	GameState.call_deferred("_ejecutar_guardado_rapido")


func _retirar_mueble_posada(sprite: Sprite2D) -> void:
	if not is_instance_valid(sprite):
		return
	var mueble_id := str(sprite.get_meta("posada_mueble_id", ""))
	if mueble_id.is_empty() or mueble_id == "cama":
		Events.notification_pushed.emit("La cama debe permanecer en la habitación para permitir el descanso y la recuperación.")
		return
	var estado := _obtener_estado_posada()
	var disponibles_variant: Variant = estado.get("muebles_disponibles", {})
	var disponibles: Dictionary = disponibles_variant.duplicate(true) if disponibles_variant is Dictionary else {}
	disponibles[mueble_id] = maxi(0, int(disponibles.get(mueble_id, 0))) + 1
	estado["muebles_disponibles"] = disponibles
	if not bool(sprite.get_meta("posada_mueble_dinamico", false)):
		var retirados_variant: Variant = estado.get("muebles_retirados", {})
		var retirados: Dictionary = retirados_variant.duplicate(true) if retirados_variant is Dictionary else {}
		retirados[sprite.name] = true
		estado["muebles_retirados"] = retirados
	var nombre_interaccion := str(sprite.get_meta("posada_interaccion_node", ""))
	if not nombre_interaccion.is_empty():
		var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
		var objetivo := cuarto.get_node_or_null(NodePath(nombre_interaccion)) if is_instance_valid(cuarto) else null
		if is_instance_valid(objetivo):
			objetivo.get_parent().remove_child(objetivo)
			objetivo.queue_free()
	var padre_sprite := sprite.get_parent()
	if is_instance_valid(padre_sprite):
		padre_sprite.remove_child(sprite)
	sprite.queue_free()
	_guardar_estado_posada(estado)
	_guardar_posiciones_muebles_posada()
	_actualizar_panel_muebles_posada()
	GameState.call_deferred("_ejecutar_guardado_rapido")
	Events.notification_pushed.emit("Mueble guardado en el panel de la izquierda.")


func _sincronizar_interacciones_muebles_posada(cuarto: Node2D) -> void:
	var vinculos := {
		"CamaHabitacionPropia": ["InteraccionCamaJugador", "Interaccion_CamaHabitacionPropia"],
		"CofreHabitacionPropia": ["InteraccionCofreJugador", "Interaccion_CofreHabitacionPropia"],
		"EscritorioHabitacionPropia": ["InteraccionEscritorioJugador"]
	}
	for nombre_mueble in vinculos.keys():
		var sprite := cuarto.get_node_or_null(nombre_mueble) as Sprite2D
		if not is_instance_valid(sprite):
			continue
		for indice in range(vinculos[nombre_mueble].size()):
			var objetivo := cuarto.get_node_or_null(str(vinculos[nombre_mueble][indice])) as Node2D
			if not is_instance_valid(objetivo):
				continue
			var desplazamiento := Vector2.ZERO
			if nombre_mueble == "CamaHabitacionPropia" and indice == 0:
				desplazamiento = Vector2(0.0, 30.0)
			objetivo.position = sprite.position + desplazamiento
	for sprite in _obtener_muebles_editables_posada(cuarto):
		var nombre_objetivo := str(sprite.get_meta("posada_interaccion_node", ""))
		if nombre_objetivo.is_empty():
			continue
		var objetivo := cuarto.get_node_or_null(NodePath(nombre_objetivo)) as Node2D
		if is_instance_valid(objetivo):
			objetivo.position = sprite.position


func _guardar_posiciones_muebles_posada() -> void:
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto):
		return
	var posiciones: Dictionary = {}
	var colocados: Array[Dictionary] = []
	for sprite in _obtener_muebles_editables_posada(cuarto):
		if bool(sprite.get_meta("posada_mueble_dinamico", false)):
			colocados.append({"id": str(sprite.get_meta("posada_mueble_id", "")), "nombre": sprite.name, "x": sprite.position.x, "y": sprite.position.y, "sx": sprite.scale.x, "sy": sprite.scale.y})
		else:
			posiciones[sprite.name] = {"x": sprite.position.x, "y": sprite.position.y}
	GameState.world_state.flags["posada_muebles_posiciones"] = posiciones
	GameState.world_state.flags["posada_muebles_colocados"] = colocados
	_sincronizar_interacciones_muebles_posada(cuarto)



func _agregar_interaccion_mueble_posada(
	padre: Node,
	nombre: String,
	posicion: Vector2,
	tipo: String
) -> void:
	var objetivo := WORLD_INTERACTABLE_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = nombre
	objetivo.position = posicion
	match tipo:
		"cama":
			objetivo.call("configurar_cama")
		"cofre":
			objetivo.call("configurar_cofre", "posada_habitacion_principal")
		"calendario":
			objetivo.call("configurar_calendario")
		"cocina":
			objetivo.call("configurar_cocina")
		_:
			objetivo.free()
			return
	padre.add_child(objetivo)


func _abrir_puerta_habitacion_jugador(cuarto: Node, guardar_estado: bool = true) -> void:
	if not aplicar_apertura_puerta_habitacion(cuarto):
		return
	if guardar_estado:
		var estado := _obtener_estado_posada()
		estado["puerta_habitacion_abierta"] = true
		_guardar_estado_posada(estado)


static func aplicar_apertura_puerta_habitacion(cuarto: Node) -> bool:
	if not is_instance_valid(cuarto):
		return false
	var puerta := cuarto.get_node_or_null("PuertaHabitacionPropia") as StaticBody2D
	if not is_instance_valid(puerta):
		return false
	# Sólo se retira la colisión de la hoja; los dos tramos laterales del muro
	# permanecen sólidos y evitan que se atraviese toda la pared.
	puerta.collision_layer = 0
	puerta.collision_mask = 0
	var colision := puerta.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if is_instance_valid(colision):
		colision.set_deferred("disabled", true)
	var visual := puerta.get_node_or_null("PuertaVisual") as Sprite2D
	if is_instance_valid(visual):
		visual.texture = MUEBLE_PUERTA_ABIERTA
		visual.rotation = 0.0
		visual.position = Vector2.ZERO
	var objetivo := cuarto.get_node_or_null("ObjetivoAbrirPuertaHabitacion")
	if is_instance_valid(objetivo):
		objetivo.queue_free()
	return true

func _puede_salir_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada"


func _salir_habitacion_posada(jugador_objetivo: Node) -> void:
	if not _puede_salir_habitacion_posada(jugador_objetivo):
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada") as Node2D
	if not is_instance_valid(cuarto) or not is_instance_valid(_jugador):
		return
	# El destino queda en el pasillo, delante del vano y fuera de las colisiones.
	_jugador.global_position = cuarto.to_global(Vector2(205.0, -20.0))
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO


func _agregar_objetivo_habitacion_posada(
	padre: Node,
	nombre: String,
	posicion: Vector2,
	texto: String,
	condicion: Callable,
	accion: Callable
) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = nombre
	objetivo.position = posicion
	objetivo.call("configurar", texto, 58.0, condicion, accion)
	padre.add_child(objetivo)


func _puede_alquilar_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada" and not _posada_habitacion_comprada()


func _interactuar_alquilar_habitacion_posada(jugador_objetivo: Node) -> void:
	if _puede_alquilar_habitacion_posada(jugador_objetivo):
		_comprar_habitacion_posada()


func _puede_abrir_puerta_habitacion_posada(_jugador_objetivo: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada" and _posada_habitacion_comprada()


func _interactuar_abrir_puerta_habitacion_posada(jugador_objetivo: Node) -> void:
	if not _puede_abrir_puerta_habitacion_posada(jugador_objetivo):
		return
	var cuarto := _capa_interior.get_node_or_null("Habitacion_posada")
	if not is_instance_valid(cuarto):
		return
	_abrir_puerta_habitacion_jugador(cuarto)
	Events.notification_pushed.emit("La puerta de tu habitación está abierta.")


func _comprar_habitacion_posada() -> void:
	if _posada_habitacion_comprada():
		return
	var dia_actual := _obtener_dia_mundo_absoluto()
	if dia_actual < 0:
		Events.notification_pushed.emit("El calendario todavía no está listo. Inténtalo de nuevo en un momento.")
		return
	var estado := _obtener_estado_posada()
	estado["habitacion_alquilada"] = true
	estado["inicio_alquiler_dia"] = dia_actual
	estado["proximo_cobro_dia"] = dia_actual + 30
	estado["alquiler_deuda"] = 0
	_guardar_estado_posada(estado)
	Events.notification_pushed.emit("Habitación alquilada. Tienes el primer mes gratis; después pagarás 100 monedas al mes. Haz clic en la puerta para abrirla.")


func _agregar_estacion_posada(padre: Node, posicion: Vector2) -> void:
	var objetivo: Node2D = CONTEXTUAL_ACTION_TARGET_SCRIPT.new() as Node2D
	if not is_instance_valid(objetivo):
		return
	objetivo.name = "RecepcionPosada"
	objetivo.position = posicion
	objetivo.call("configurar", "Gestionar habitación", 56.0, Callable(self, "_puede_interactuar_recepcion_posada"), Callable(self, "_interactuar_recepcion_posada"))
	padre.add_child(objetivo)


func _puede_interactuar_recepcion_posada(_jugador: Node) -> bool:
	return _interior_activo and _entrada_interior_id == "posada"


func _interactuar_recepcion_posada(_jugador: Node) -> void:
	if _puede_interactuar_recepcion_posada(_jugador):
		_mostrar_menu_posada("principal")
