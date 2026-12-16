extends CanvasLayer
class_name KitchenCookingMinigame

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const ITEM_ICON_RESOLVER = preload("res://scripts/ui/item_icon_resolver.gd")
const VUELTAS_AMASADO := TAU * 1.25
const INTENTOS_CALOR_MAXIMOS := 5

class CocinaVisual extends Control:
	const VUELTAS_REQUERIDAS := TAU * 1.25
	var fase := "amasar"
	var progreso_amasado := 0.0
	var recorrido := PackedVector2Array()
	var aguja_calor := 0.5
	var aciertos_calor := 0
	var intentos_calor := 0
	var progreso_formado := 0.0
	var trazo_formado := PackedVector2Array()

	func establecer_estado(
		nueva_fase: String,
		progreso: float,
		trazo: PackedVector2Array,
		aguja: float,
		aciertos: int,
		intentos: int,
		formado: float,
		trazo_forma: PackedVector2Array
	) -> void:
		fase = nueva_fase
		progreso_amasado = progreso
		recorrido = trazo.duplicate()
		aguja_calor = aguja
		aciertos_calor = aciertos
		intentos_calor = intentos
		progreso_formado = formado
		trazo_formado = trazo_forma.duplicate()
		queue_redraw()

	func _elipse(centro: Vector2, radio_x: float, radio_y: float, segmentos: int = 48) -> PackedVector2Array:
		var puntos := PackedVector2Array()
		for indice in range(segmentos + 1):
			var angulo := TAU * float(indice) / float(segmentos)
			puntos.append(centro + Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y))
		return puntos

	func _draw() -> void:
		var centro := Vector2(size.x * 0.5, size.y * 0.47)
		if fase == "amasar":
			_dibujar_amasado(centro)
		elif fase == "formar":
			_dibujar_formado(centro)
		else:
			_dibujar_horneado(centro)

	func _dibujar_amasado(centro: Vector2) -> void:
		var radio_x := minf(size.x * 0.24, 172.0)
		var radio_y := minf(size.y * 0.36, 112.0)
		var puntos_exteriores := _elipse(centro + Vector2(0.0, 12.0), radio_x + 12.0, radio_y + 10.0)
		var puntos_borde := _elipse(centro, radio_x, radio_y)
		draw_colored_polygon(puntos_exteriores, Color("#4B3024"))
		draw_colored_polygon(puntos_borde, Color("#9A6848"))
		draw_polyline(puntos_borde, Color("#D3A77A"), 6.0, true)
		draw_colored_polygon(_elipse(centro, radio_x - 12.0, radio_y - 13.0), Color("#D9B982"))
		draw_polyline(_elipse(centro, radio_x - 28.0, radio_y - 26.0), Color("#EAD5A6", 0.72), 2.0, true)
		var espiral := PackedVector2Array()
		for indice in range(65):
			var t := float(indice) / 64.0
			var angulo := -PI * 0.5 + t * TAU * 1.25
			var radio := 8.0 + t * minf(radio_x, radio_y) * 0.67
			espiral.append(centro + Vector2(cos(angulo) * radio, sin(angulo) * radio * 0.72))
		draw_polyline(espiral, Color("#B98754"), 4.0, true)
		if recorrido.size() > 1:
			draw_polyline(recorrido, Color("#FFF0C8"), 3.0, true)
			draw_circle(recorrido[recorrido.size() - 1], 5.0, Color("#FFF0C8"))
		draw_arc(centro, minf(radio_x, radio_y) + 20.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progreso_amasado / VUELTAS_REQUERIDAS, 0.0, 1.0), 48, Color("#E6B96E"), 5.0, true)
		var progreso_texto := clampf(progreso_amasado / VUELTAS_REQUERIDAS, 0.0, 1.0)
		draw_rect(Rect2(Vector2(size.x * 0.2, size.y * 0.88), Vector2(size.x * 0.6, 7.0)), Color("#4B3024"))
		draw_rect(Rect2(Vector2(size.x * 0.2, size.y * 0.88), Vector2(size.x * 0.6 * progreso_texto, 7.0)), Color("#E6B96E"))

	func _dibujar_formado(centro: Vector2) -> void:
		var tabla := Rect2(Vector2(size.x * 0.14, centro.y - 62.0), Vector2(size.x * 0.72, 150.0))
		draw_rect(tabla, Color("#493027"))
		draw_rect(Rect2(tabla.position + Vector2(7.0, 7.0), tabla.size - Vector2(14.0, 14.0)), Color("#A87950"))
		var masa := Rect2(Vector2(centro.x - 105.0, centro.y - 20.0), Vector2(210.0, 42.0))
		draw_colored_polygon(_elipse(masa.get_center(), masa.size.x * 0.5, masa.size.y * 0.5), Color("#E4C58F"))
		draw_polyline(_elipse(masa.get_center(), masa.size.x * 0.5, masa.size.y * 0.5), Color("#F5E2B9"), 3.0, true)
		if trazo_formado.size() > 1:
			draw_polyline(trazo_formado, Color("#FFF0C8"), 4.0, true)
		var progreso := clampf(progreso_formado / 620.0, 0.0, 1.0)
		var barra := Rect2(Vector2(size.x * 0.2, size.y * 0.84), Vector2(size.x * 0.6, 8.0))
		draw_rect(barra, Color("#4B3024"))
		draw_rect(Rect2(barra.position, Vector2(barra.size.x * progreso, barra.size.y)), Color("#E6B96E"))

	func _dibujar_horneado(centro: Vector2) -> void:
		var ancho := minf(size.x * 0.26, 190.0)
		var alto := minf(size.y * 0.17, 58.0)
		var base := Rect2(Vector2(centro.x - ancho, centro.y + 42.0), Vector2(ancho * 2.0, alto))
		draw_rect(base, Color("#493027"))
		draw_rect(Rect2(base.position + Vector2(8.0, 7.0), base.size - Vector2(16.0, 14.0)), Color("#826044"))
		draw_colored_polygon(_elipse(centro + Vector2(0.0, 28.0), ancho * 0.88, alto * 0.48), Color("#D5AC70"))
		draw_polyline(_elipse(centro + Vector2(0.0, 25.0), ancho * 0.88, alto * 0.48), Color("#EBD2A4"), 4.0, true)
		draw_colored_polygon(_elipse(centro + Vector2(0.0, 21.0), ancho * 0.62, alto * 0.34), Color("#B77943"))
		draw_arc(centro + Vector2(0.0, 12.0), ancho * 0.28, PI, TAU, 28, Color("#F1D6A4"), 3.0, true)
		for indice in range(3):
			var desplazamiento := float(indice - 1) * 32.0
			var inicio := centro + Vector2(desplazamiento, -alto * 0.2)
			var vapor := PackedVector2Array([
				inicio,
				inicio + Vector2(-7.0, -18.0),
				inicio + Vector2(5.0, -32.0),
				inicio + Vector2(-3.0, -48.0)
			])
			draw_polyline(vapor, Color("#F0D8B0", 0.62), 3.0, true)
		var barra := Rect2(Vector2(size.x * 0.16, size.y * 0.83), Vector2(size.x * 0.68, 20.0))
		draw_rect(barra, Color("#4B3024"))
		var zona_buena := Rect2(Vector2(barra.position.x + barra.size.x * 0.62, barra.position.y + 3.0), Vector2(barra.size.x * 0.18, barra.size.y - 6.0))
		draw_rect(zona_buena, Color("#76945D"))
		var aguja_x := barra.position.x + barra.size.x * clampf(aguja_calor, 0.0, 1.0)
		draw_rect(Rect2(Vector2(aguja_x - 3.0, barra.position.y - 6.0), Vector2(6.0, barra.size.y + 12.0)), Color("#F7E7C4"))
		for indice in range(INTENTOS_CALOR_MAXIMOS):
			var punto := Vector2(size.x * 0.38 + float(indice) * 19.0, size.y * 0.95)
			draw_circle(punto, 5.0, Color("#E6B96E") if indice < aciertos_calor else Color("#594439"))
			if indice >= intentos_calor:
				draw_arc(punto, 7.0, 0.0, TAU, 16, Color("#9A8068"), 1.0, true)


var _inventario: Node = null
var _world_items: Node = null
var _jugador: Node = null
var _jugador_fisica_previa := true
var _jugador_input_previo := true
var _jugador_unhandled_previo := true
var _jugador_bloqueado := false
var _conectado_inventario := false
var _recetas: Array[Dictionary] = []
var _receta_seleccionada: Dictionary = {}
var _receta_id_seleccionada := ""
var _raiz: Control
var _contenido: VBoxContainer
var _estado: Label
var _boton_cerrar: Button
var _escenario: CocinaVisual
var _fase := "seleccion"
var _arrastrando_amasado := false
var _angulo_anterior := 0.0
var _tiene_angulo_anterior := false
var _progreso_amasado := 0.0
var _trazo_amasado := PackedVector2Array()
var _progreso_formado := 0.0
var _trazo_formado := PackedVector2Array()
var _arrastrando_formado := false
var _posicion_formado_anterior := Vector2.ZERO
var _tiempo_calor := 0.0
var _aguja_calor := 0.5
var _intentos_calor := 0
var _aciertos_calor := 0


func configurar(inventario: Node, world_items: Node, jugador: Node) -> void:
	_inventario = inventario
	_world_items = world_items
	_jugador = jugador


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	add_to_group("modal_ui")
	_bloquear_jugador()
	_construir_interfaz()
	if is_instance_valid(_world_items) and _world_items.has_signal("recetas_cargadas"):
		var conexion := Callable(self, "_al_recetas_cargadas")
		if not _world_items.is_connected("recetas_cargadas", conexion):
			_world_items.connect("recetas_cargadas", conexion)
	if is_instance_valid(_inventario):
		for senal in ["inventory_changed", "inventario_cambio"]:
			var callback := Callable(self, "_al_inventario_cambiado")
			if _inventario.has_signal(senal) and not _inventario.is_connected(senal, callback):
				_inventario.connect(senal, callback)
				_conectado_inventario = true
	_actualizar_recetas()


func _exit_tree() -> void:
	if is_instance_valid(_world_items) and _world_items.has_signal("recetas_cargadas"):
		var conexion := Callable(self, "_al_recetas_cargadas")
		if _world_items.is_connected("recetas_cargadas", conexion):
			_world_items.disconnect("recetas_cargadas", conexion)
	if is_instance_valid(_inventario):
		for senal in ["inventory_changed", "inventario_cambio"]:
			var callback := Callable(self, "_al_inventario_cambiado")
			if _inventario.has_signal(senal) and _inventario.is_connected(senal, callback):
				_inventario.disconnect(senal, callback)
	if _jugador_bloqueado and is_instance_valid(_jugador):
		_jugador.set_physics_process(_jugador_fisica_previa)
		_jugador.set_process_input(_jugador_input_previo)
		_jugador.set_process_unhandled_input(_jugador_unhandled_previo)


func _bloquear_jugador() -> void:
	if not is_instance_valid(_jugador):
		return
	_jugador_fisica_previa = _jugador.is_physics_processing()
	_jugador_input_previo = _jugador.is_processing_input()
	_jugador_unhandled_previo = _jugador.is_processing_unhandled_input()
	_jugador.set_physics_process(false)
	_jugador.set_process_input(false)
	_jugador.set_process_unhandled_input(false)
	if _jugador is CharacterBody2D:
		(_jugador as CharacterBody2D).velocity = Vector2.ZERO
	_jugador_bloqueado = true


func _construir_interfaz() -> void:
	_raiz = Control.new()
	_raiz.name = "CocinaOverlay"
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)

	var fondo := ColorRect.new()
	fondo.color = Color(0.018, 0.014, 0.01, 0.92)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)

	var panel := PanelContainer.new()
	panel.name = "PanelCocina"
	panel.custom_minimum_size = Vector2(
		minf(850.0, get_viewport().get_visible_rect().size.x - 24.0),
		minf(560.0, get_viewport().get_visible_rect().size.y - 24.0)
	)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.set_meta("ui_background_role", "floating")
	centro.add_child(panel)
	PIXEL_UI_THEME.apply(panel, false)

	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	panel.add_child(margen)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)

	var encabezado := HBoxContainer.new()
	columna.add_child(encabezado)
	var titulo := Label.new()
	titulo.text = "COCINA"
	titulo.add_theme_font_size_override("font_size", 18)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encabezado.add_child(titulo)
	_boton_cerrar = Button.new()
	_boton_cerrar.text = "Cerrar"
	_boton_cerrar.custom_minimum_size = Vector2(82.0, 34.0)
	_boton_cerrar.pressed.connect(cerrar)
	PIXEL_UI_THEME.apply(_boton_cerrar, false)
	encabezado.add_child(_boton_cerrar)

	columna.add_child(HSeparator.new())
	_contenido = VBoxContainer.new()
	_contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contenido.add_theme_constant_override("separation", 8)
	columna.add_child(_contenido)
	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size = Vector2(0.0, 22.0)
	columna.add_child(_estado)


func _actualizar_recetas() -> void:
	_recetas.clear()
	if not is_instance_valid(_world_items):
		_renderizar_seleccion()
		_estado.text = "No se encontró el catálogo de recetas."
		return
	var disponibles_variant: Variant = _world_items.call("obtener_recetas") if _world_items.has_method("obtener_recetas") else []
	if not disponibles_variant is Array:
		_renderizar_seleccion()
		return
	for receta_variant in disponibles_variant as Array:
		if not receta_variant is Dictionary:
			continue
		var receta := (receta_variant as Dictionary).duplicate(true)
		if not es_receta_de_cocina(receta):
			continue
		if not _receta_tiene_catalogo_completo(receta):
			continue
		_recetas.append(receta)
	_recetas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("nombre", "")) < str(b.get("nombre", ""))
	)
	if _receta_id_seleccionada.is_empty() or _buscar_receta(_receta_id_seleccionada).is_empty():
		_receta_id_seleccionada = str(_recetas[0].get("id", "")) if not _recetas.is_empty() else ""
	_receta_seleccionada = _buscar_receta(_receta_id_seleccionada)
	_renderizar_seleccion()


static func es_receta_de_cocina(receta: Dictionary) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	if not propiedades_variant is Dictionary:
		return false
	var propiedades := propiedades_variant as Dictionary
	var estacion := str(propiedades.get("estacion", "")).strip_edges().to_lower()
	var proceso := str(propiedades.get("tipo_proceso", "")).strip_edges().to_lower()
	return estacion == "cocina" or (estacion == "panaderia" and proceso == "horneado")


static func requiere_formado(receta: Dictionary) -> bool:
	var propiedades_variant: Variant = receta.get("propiedades", {})
	if not propiedades_variant is Dictionary:
		return false
	var propiedades := propiedades_variant as Dictionary
	var etapas_variant: Variant = propiedades.get("etapas", [])
	if etapas_variant is Array and not (etapas_variant as Array).is_empty():
		for etapa_variant in etapas_variant as Array:
			if str(etapa_variant).strip_edges().to_lower() == "formar":
				return true
		return false
	return str(propiedades.get("tipo_proceso", "")).strip_edges().to_lower() == "horneado"


func _receta_tiene_catalogo_completo(receta: Dictionary) -> bool:
	var resultado_variant: Variant = receta.get("resultado", {})
	if not resultado_variant is Dictionary:
		return false
	var resultado := resultado_variant as Dictionary
	var item_resultado := _buscar_item(str(resultado.get("item_id", "")))
	if item_resultado.is_empty() or not _es_alimento(item_resultado):
		return false
	if not ITEM_ICON_RESOLVER.tiene_icono(item_resultado):
		return false
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	if not ingredientes_variant is Array or (ingredientes_variant as Array).is_empty():
		return false
	for ingrediente_variant in ingredientes_variant as Array:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		var cantidad := int(ingrediente.get("cantidad", 0))
		if cantidad <= 0 or _buscar_item(str(ingrediente.get("item_id", ""))).is_empty():
			return false
	return true


func _es_alimento(item: Dictionary) -> bool:
	var categoria_variant: Variant = item.get("categoria", {})
	var clave := str(item.get("categoria_clave", ""))
	if categoria_variant is Dictionary:
		clave = str((categoria_variant as Dictionary).get("clave", clave))
	return clave.strip_edges().to_lower() == "alimentos_bebidas"


func _buscar_item(item_id: String) -> Dictionary:
	if item_id.strip_edges().is_empty() or not is_instance_valid(_world_items) or not _world_items.has_method("buscar_item_por_id"):
		return {}
	var resultado: Variant = _world_items.call("buscar_item_por_id", item_id)
	return resultado as Dictionary if resultado is Dictionary else {}


func _buscar_receta(id: String) -> Dictionary:
	for receta in _recetas:
		if str(receta.get("id", "")) == id:
			return receta.duplicate(true)
	return {}


func _al_recetas_cargadas(_recetas_actualizadas: Array) -> void:
	_actualizar_recetas()


func _al_inventario_cambiado() -> void:
	if _fase == "seleccion":
		call_deferred("_renderizar_seleccion")


func _renderizar_seleccion() -> void:
	if not is_instance_valid(_contenido):
		return
	_fase = "seleccion"
	_limpiar_contenido()
	var encabezado := Label.new()
	encabezado.text = "Prepara algo caliente para tu habitación."
	encabezado.add_theme_color_override("font_color", Color("#D8C4A3"))
	_contenido.add_child(encabezado)

	if _recetas.is_empty():
		var vacio := Label.new()
		vacio.text = "Todavía no hay recetas de cocina disponibles en el catálogo."
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_contenido.add_child(vacio)
		_estado.text = "Las recetas se sincronizan desde el catálogo local y Supabase."
		return

	var fila := HBoxContainer.new()
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fila.add_theme_constant_override("separation", 12)
	_contenido.add_child(fila)

	var panel_lista := PanelContainer.new()
	panel_lista.custom_minimum_size = Vector2(250.0, 0.0)
	panel_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_lista.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(panel_lista, false)
	fila.add_child(panel_lista)
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 6)
	panel_lista.add_child(lista)

	for receta in _recetas:
		var id := str(receta.get("id", ""))
		var boton := Button.new()
		boton.text = str(receta.get("nombre", "Receta"))
		boton.custom_minimum_size = Vector2(220.0, 46.0)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.disabled = id == _receta_id_seleccionada
		boton.pressed.connect(_seleccionar_receta.bind(id))
		lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)

	var panel_detalle := PanelContainer.new()
	panel_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_detalle.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(panel_detalle, false)
	fila.add_child(panel_detalle)
	var detalle := VBoxContainer.new()
	detalle.add_theme_constant_override("separation", 8)
	panel_detalle.add_child(detalle)

	var titulo := Label.new()
	titulo.text = str(_receta_seleccionada.get("nombre", "Receta"))
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detalle.add_child(titulo)

	var resultado_variant: Variant = _receta_seleccionada.get("resultado", {})
	var resultado_receta: Dictionary = resultado_variant as Dictionary if resultado_variant is Dictionary else {}
	var objeto_resultado := _buscar_item(str(resultado_receta.get("item_id", "")))
	var visual_fila := HBoxContainer.new()
	visual_fila.alignment = BoxContainer.ALIGNMENT_CENTER
	detalle.add_child(visual_fila)
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(72.0, 72.0)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icono.texture = ITEM_ICON_RESOLVER.obtener_icono(objeto_resultado)
	visual_fila.add_child(icono)
	var descripcion := Label.new()
	descripcion.text = "%s\nCantidad: %d" % [str(objeto_resultado.get("nombre", "Comida")), maxi(1, int(resultado_receta.get("cantidad", 1)))]
	descripcion.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visual_fila.add_child(descripcion)

	var ingredientes := _receta_seleccionada.get("ingredientes", []) as Array
	var lineas: Array[String] = ["INGREDIENTES"]
	var suficientes := _inventario_tiene_ingredientes(ingredientes)
	for ingrediente_variant in ingredientes:
		var ingrediente := ingrediente_variant as Dictionary
		var item := _buscar_item(str(ingrediente.get("item_id", "")))
		var requerido := int(ingrediente.get("cantidad", 0))
		var disponible := _cantidad_en_inventario(str(ingrediente.get("item_id", "")))
		lineas.append("%s  ·  %d / %d" % [str(item.get("nombre", "Ingrediente")), disponible, requerido])
	var materiales := Label.new()
	materiales.text = "\n".join(lineas)
	materiales.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	materiales.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detalle.add_child(materiales)

	var comenzar := Button.new()
	comenzar.text = "Amasar y cocinar"
	comenzar.custom_minimum_size = Vector2(0.0, 42.0)
	comenzar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comenzar.disabled = not suficientes
	comenzar.pressed.connect(_comenzar_coccion)
	detalle.add_child(comenzar)
	PIXEL_UI_THEME.apply(comenzar, false)

	_estado.text = "Te faltan ingredientes." if not suficientes else "Primero amasa la mezcla; después controla el calor."


func _seleccionar_receta(id: String) -> void:
	_receta_id_seleccionada = id
	_receta_seleccionada = _buscar_receta(id)
	_renderizar_seleccion()


func _cantidad_en_inventario(item_id: String) -> int:
	if not is_instance_valid(_inventario) or not _inventario.has_method("obtener_objetos"):
		return 0
	var objetos_variant: Variant = _inventario.call("obtener_objetos")
	if not objetos_variant is Array:
		return 0
	var total := 0
	for objeto_variant in objetos_variant as Array:
		if not objeto_variant is Dictionary:
			continue
		var objeto := objeto_variant as Dictionary
		if bool(objeto.get("es_ejemplar", false)) or not str(objeto.get("ejemplar_id", "")).is_empty():
			continue
		var id := str(objeto.get("item_id", objeto.get("id", "")))
		if id == item_id:
			total += maxi(1, int(objeto.get("cantidad", 1)))
	return total


func _inventario_tiene_ingredientes(ingredientes: Array) -> bool:
	for ingrediente_variant in ingredientes:
		if not ingrediente_variant is Dictionary:
			return false
		var ingrediente := ingrediente_variant as Dictionary
		var item_id := str(ingrediente.get("item_id", ""))
		var cantidad := int(ingrediente.get("cantidad", 0))
		if item_id.is_empty() or cantidad <= 0 or _cantidad_en_inventario(item_id) < cantidad:
			return false
	return not ingredientes.is_empty()


func _comenzar_coccion() -> void:
	if _receta_seleccionada.is_empty():
		return
	var ingredientes_variant: Variant = _receta_seleccionada.get("ingredientes", [])
	if not ingredientes_variant is Array or not _inventario_tiene_ingredientes(ingredientes_variant as Array):
		_estado.text = "Los ingredientes cambiaron. Revisa la despensa."
		_renderizar_seleccion()
		return
	_fase = "amasar"
	_arrastrando_amasado = false
	_tiene_angulo_anterior = false
	_progreso_amasado = 0.0
	_trazo_amasado.clear()
	_progreso_formado = 0.0
	_trazo_formado.clear()
	_arrastrando_formado = false
	_tiempo_calor = 0.0
	_aguja_calor = 0.5
	_intentos_calor = 0
	_aciertos_calor = 0
	_renderizar_escenario()


func _renderizar_escenario() -> void:
	_limpiar_contenido()
	var titulo := Label.new()
	titulo.text = _titulo_de_fase()
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", Color("#E6D0A6"))
	_contenido.add_child(titulo)
	_escenario = CocinaVisual.new()
	_escenario.name = "EscenarioCocina"
	_escenario.custom_minimum_size = Vector2(0.0, 330.0)
	_escenario.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_escenario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_escenario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contenido.add_child(_escenario)
	var ayuda := Label.new()
	ayuda.name = "AyudaCocina"
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.text = _ayuda_de_fase()
	_contenido.add_child(ayuda)
	var cancelar := Button.new()
	cancelar.text = "Cancelar preparación"
	cancelar.custom_minimum_size = Vector2(0.0, 36.0)
	cancelar.pressed.connect(_renderizar_seleccion)
	_contenido.add_child(cancelar)
	PIXEL_UI_THEME.apply(cancelar, false)
	_actualizar_visual()


func _process(delta: float) -> void:
	if _fase != "hornear" or not is_instance_valid(_escenario):
		return
	_tiempo_calor += delta
	_aguja_calor = 0.5 + 0.45 * sin(_tiempo_calor * 1.8)
	_actualizar_visual()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cerrar()
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(_escenario) or _fase not in ["amasar", "formar", "hornear"]:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var raton := event as InputEventMouseButton
		var local := _escenario.make_canvas_position_local(raton.position)
		if raton.pressed:
			if _fase == "amasar" and _dentro_del_bol(local):
				_arrastrando_amasado = true
				_tiene_angulo_anterior = true
				_angulo_anterior = _angulo_del_bol(local)
				_agregar_punto_trazo(local)
				get_viewport().set_input_as_handled()
			elif _fase == "formar" and _dentro_de_mesa_formado(local):
				_arrastrando_formado = true
				_posicion_formado_anterior = local
				_trazo_formado.append(local)
				get_viewport().set_input_as_handled()
			elif _fase == "hornear" and _dentro_de_barra_calor(local):
				_registrar_toque_calor(local)
				get_viewport().set_input_as_handled()
		else:
			if _arrastrando_amasado or _arrastrando_formado:
				_arrastrando_amasado = false
				_arrastrando_formado = false
				_tiene_angulo_anterior = false
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var movimiento := event as InputEventMouseMotion
		var local := _escenario.make_canvas_position_local(movimiento.position)
		if _fase == "amasar" and _arrastrando_amasado and _dentro_del_bol(local):
			var angulo := _angulo_del_bol(local)
			if _tiene_angulo_anterior:
				var diferencia := angulo - _angulo_anterior
				if diferencia > PI:
					diferencia -= TAU
				elif diferencia < -PI:
					diferencia += TAU
				_progreso_amasado = clampf(_progreso_amasado + diferencia, 0.0, VUELTAS_AMASADO)
			_angulo_anterior = angulo
			_tiene_angulo_anterior = true
			_agregar_punto_trazo(local)
			_actualizar_visual()
			if _progreso_amasado >= VUELTAS_AMASADO:
				if requiere_formado(_receta_seleccionada):
					_comenzar_formado()
				else:
					_comenzar_horneado()
			get_viewport().set_input_as_handled()
		elif _fase == "formar" and _arrastrando_formado:
			var desplazamiento := local - _posicion_formado_anterior
			if _dentro_de_mesa_formado(local) and absf(desplazamiento.x) > 0.5:
				_progreso_formado = minf(620.0, _progreso_formado + absf(desplazamiento.x))
				_trazo_formado.append(local)
				while _trazo_formado.size() > 70:
					_trazo_formado.remove_at(0)
				_posicion_formado_anterior = local
				_actualizar_visual()
				if _progreso_formado >= 620.0:
					_comenzar_horneado()
			get_viewport().set_input_as_handled()


func _dentro_del_bol(posicion: Vector2) -> bool:
	var centro := Vector2(_escenario.size.x * 0.5, _escenario.size.y * 0.47)
	var radio_x := minf(_escenario.size.x * 0.24, 172.0)
	var radio_y := minf(_escenario.size.y * 0.36, 112.0)
	var normalizada := Vector2((posicion.x - centro.x) / maxf(1.0, radio_x), (posicion.y - centro.y) / maxf(1.0, radio_y))
	var distancia := normalizada.length()
	return distancia >= 0.62 and distancia <= 1.12


func _angulo_del_bol(posicion: Vector2) -> float:
	var centro := Vector2(_escenario.size.x * 0.5, _escenario.size.y * 0.47)
	var radio_x := minf(_escenario.size.x * 0.24, 172.0)
	var radio_y := minf(_escenario.size.y * 0.36, 112.0)
	return atan2((posicion.y - centro.y) / maxf(1.0, radio_y), (posicion.x - centro.x) / maxf(1.0, radio_x))


func _agregar_punto_trazo(punto: Vector2) -> void:
	_trazo_amasado.append(punto)
	while _trazo_amasado.size() > 90:
		_trazo_amasado.remove_at(0)


func _titulo_de_fase() -> String:
	match _fase:
		"amasar": return "AMASAR · DIBUJA CÍRCULOS EN SENTIDO HORARIO"
		"formar": return "FORMAR · DESLIZA LA MASA DE UN LADO A OTRO"
		_: return "HORNEAR · CONTROLA EL CALOR"


func _ayuda_de_fase() -> String:
	match _fase:
		"amasar": return "Rodea el borde de la masa una vuelta y un cuarto sin soltar el botón."
		"formar": return "Mantén pulsado y desliza la masa horizontalmente sobre la tabla hasta darle forma."
		_: return "Haz clic en la barra cuando el indicador entre en la zona verde."


func _comenzar_formado() -> void:
	_fase = "formar"
	_arrastrando_amasado = false
	_tiene_angulo_anterior = false
	_progreso_formado = 0.0
	_trazo_formado.clear()
	_escenario.fase = "formar"
	_escenario.progreso_formado = 0.0
	_escenario.trazo_formado.clear()
	var ayuda := _contenido.get_node_or_null("AyudaCocina") as Label
	if is_instance_valid(ayuda):
		ayuda.text = _ayuda_de_fase()
	(_contenido.get_child(0) as Label).text = _titulo_de_fase()
	_estado.text = "Dale forma a la masa antes de llevarla al horno."
	_actualizar_visual()


func _dentro_de_mesa_formado(posicion: Vector2) -> bool:
	var centro_y := _escenario.size.y * 0.47
	return posicion.x >= _escenario.size.x * 0.14 and posicion.x <= _escenario.size.x * 0.86 and posicion.y >= centro_y - 62.0 and posicion.y <= centro_y + 88.0


func _comenzar_horneado() -> void:
	_fase = "hornear"
	_arrastrando_amasado = false
	_arrastrando_formado = false
	_tiene_angulo_anterior = false
	_tiempo_calor = 0.0
	_aguja_calor = 0.5
	_trazo_amasado.clear()
	for hijo in _contenido.get_children():
		if hijo.name == "AyudaCocina":
			(hijo as Label).text = "HORNEAR · HAZ CLIC EN LA BARRA CUANDO EL INDICADOR ENTRE EN LA ZONA VERDE."
	var titulo := _contenido.get_child(0) as Label
	titulo.text = "HORNEAR · CONTROLA EL CALOR"
	_actualizar_visual()
	_estado.text = "Consigue tres golpes de calor en la franja verde."


func _dentro_de_barra_calor(posicion: Vector2) -> bool:
	var barra := Rect2(Vector2(_escenario.size.x * 0.16, _escenario.size.y * 0.83), Vector2(_escenario.size.x * 0.68, 20.0))
	return barra.has_point(posicion)


func _registrar_toque_calor(_posicion: Vector2) -> void:
	_intentos_calor += 1
	var acertado := _aguja_calor >= 0.62 and _aguja_calor <= 0.80
	if acertado:
		_aciertos_calor += 1
		_estado.text = "Buen punto de calor. La mezcla está tomando color."
	else:
		_estado.text = "Te adelantaste o esperaste demasiado. Ajusta el siguiente golpe."
	_actualizar_visual()
	if _aciertos_calor >= 3 or _intentos_calor >= INTENTOS_CALOR_MAXIMOS:
		_finalizar_coccion()


func _actualizar_visual() -> void:
	if is_instance_valid(_escenario):
		_escenario.establecer_estado(
			_fase,
			_progreso_amasado,
			_trazo_amasado,
			_aguja_calor,
			_aciertos_calor,
			_intentos_calor,
			_progreso_formado,
			_trazo_formado
		)


func _finalizar_coccion() -> void:
	if _fase == "resultado":
		return
	_fase = "resultado"
	var calidad := calcular_calidad(_progreso_amasado, _aciertos_calor, _progreso_formado)
	var receta := _receta_seleccionada.duplicate(true)
	var ingredientes_variant: Variant = receta.get("ingredientes", [])
	var ingredientes: Array = ingredientes_variant as Array if ingredientes_variant is Array else []
	var output_variant: Variant = receta.get("resultado", {})
	var output: Dictionary = output_variant.duplicate(true) if output_variant is Dictionary else {}
	var objeto := _buscar_item(str(output.get("item_id", "")))
	var cantidad := maxi(1, int(output.get("cantidad", 1)))
	objeto["cantidad"] = cantidad
	objeto["max_stack"] = maxi(1, int(objeto.get("max_stack", 1)))
	objeto["calidad_cocina"] = calidad
	objeto["precision_cocina"] = _aciertos_calor
	objeto["temperatura_final_cocina"] = snappedf(100.0 - float(_intentos_calor - _aciertos_calor) * 12.0, 0.1)

	var transaccion_ok := false
	if calidad == "fallida":
		transaccion_ok = _inventario.has_method("consumir_ingredientes_desde_ui") and bool(_inventario.call("consumir_ingredientes_desde_ui", ingredientes))
	else:
		transaccion_ok = _inventario.has_method("fabricar_desde_ui") and bool(_inventario.call("fabricar_desde_ui", ingredientes, objeto))
	if not transaccion_ok:
		calidad = "fallida"
		_estado.text = "No se pudo completar la receta. Revisa los ingredientes y el espacio del inventario."
	else:
		var nombre_resultado := str(objeto.get("nombre", "Comida"))
		if calidad == "fallida":
			Events.notification_pushed.emit("La preparación se arruinó; los ingredientes se perdieron.")
		else:
			var etiqueta: String = str({"excelente": "calidad excelente", "buena": "buena calidad", "defectuosa": "calidad defectuosa"}.get(calidad, calidad))
			Events.notification_pushed.emit("Preparaste %s · %s." % [nombre_resultado, etiqueta])
			if GameState.has_method("registrar_fabricacion_progresion"):
				GameState.registrar_fabricacion_progresion(receta, objeto)
	_mostrar_resultado(calidad, transaccion_ok, objeto)


func _mostrar_resultado(calidad: String, transaccion_ok: bool, objeto: Dictionary) -> void:
	_limpiar_contenido()
	var titulo := Label.new()
	titulo.text = "PREPARACIÓN TERMINADA"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 18)
	_contenido.add_child(titulo)
	var texto := Label.new()
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not transaccion_ok:
		texto.text = "No se modificó el inventario. La receta no pudo confirmarse."
	elif calidad == "fallida":
		texto.text = "La preparación se quemó. No obtuviste el plato y los ingredientes se consumieron."
	else:
		var etiqueta: String = str({"excelente": "Excelente", "buena": "Buena", "defectuosa": "Defectuosa"}.get(calidad, calidad.capitalize()))
		texto.text = "%s\n\nHas preparado %s." % [etiqueta, str(objeto.get("nombre", "Comida"))]
	_contenido.add_child(texto)
	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 10)
	_contenido.add_child(botones)
	var repetir := Button.new()
	repetir.text = "Volver a cocinar"
	repetir.custom_minimum_size = Vector2(170.0, 38.0)
	repetir.pressed.connect(_volver_a_cocinar)
	botones.add_child(repetir)
	PIXEL_UI_THEME.apply(repetir, false)
	var salir := Button.new()
	salir.text = "Cerrar"
	salir.custom_minimum_size = Vector2(100.0, 38.0)
	salir.pressed.connect(cerrar)
	botones.add_child(salir)
	PIXEL_UI_THEME.apply(salir, false)
	_estado.text = ""


func _volver_a_cocinar() -> void:
	_fase = "seleccion"
	_actualizar_recetas()


static func calcular_calidad(progreso_amasado: float, aciertos_calor: int, progreso_formado: float = 620.0) -> String:
	if progreso_amasado < TAU * 1.15 or progreso_formado < 360.0 or aciertos_calor <= 0:
		return "fallida"
	if aciertos_calor == 1 or progreso_formado < 480.0:
		return "defectuosa"
	if aciertos_calor == 2 or progreso_formado < 580.0:
		return "buena"
	return "excelente"


func _limpiar_contenido() -> void:
	for hijo in _contenido.get_children():
		_contenido.remove_child(hijo)
		hijo.queue_free()


func cerrar() -> void:
	queue_free()
