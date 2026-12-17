extends VBoxContainer
class_name CreatureRiskRegistryPanel

## Registro de riesgo del Consejo. Controla su consulta remota, filtros,
## tarjetas, métricas y ficha de cada criatura de forma independiente.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const RIESGO_SPRITES: Dictionary = {
	"Aoris": "res://assets/art/creatures/Aoris.png",
	"Cambiaformas": "res://assets/art/creatures/Cambiaformas.png",
	"Demonio": "res://assets/art/creatures/Demonio.png",
	"Dramarias": "res://assets/art/creatures/Dramarias.png",
	"Errante": "res://assets/art/creatures/Errante.png",
	"Espiritu Estelar": "res://assets/art/creatures/Espiritu Estelar.png",
	"Feerin": "res://assets/art/creatures/Feerin.png",
	"Feerin florales": "res://assets/art/creatures/Feerin florales.png",
	"Flaxis": "res://assets/art/creatures/Flaxis/Flaxis.png",
	"Grifos": "res://assets/art/creatures/Grifos.png",
	"Hibridos": "res://assets/art/creatures/Hibridos.png",
	"Humano": "res://assets/art/creatures/Humano.png",
	"Lesfleeng": "res://assets/art/creatures/Lesfleeng.png",
	"Lignianos": "res://assets/art/creatures/Lignianos.png",
	"Necromanser": "res://assets/art/creatures/Necromancer.png",
	"Quimera": "res://assets/art/creatures/Quimera.png",
	"Rancrodeen": "res://assets/art/creatures/Rancrodeen.png",
	"Seiloris": "res://assets/art/creatures/Seiloris.png",
	"Sirena": "res://assets/art/creatures/Sirena.png",
	"Vampiro": "res://assets/art/creatures/Vampiro.png",
	"Waarin": "res://assets/art/creatures/Waarin.png",
	"Zlish": "res://assets/art/creatures/Zlish.png"
}

var _request_id: int = -1
var _registros: Array[Dictionary] = []
var _lista: GridContainer
var _detalle: VBoxContainer
var _resumen: HBoxContainer
var _filtro := ""
var _seleccionada := ""
var _aplicar_fondo: Callable


func configurar(aplicar_fondo: Callable) -> void:
	_aplicar_fondo = aplicar_fondo


func construir() -> void:
	_construir_registro_riesgo()


func _construir_registro_riesgo() -> void:
	var barra := HBoxContainer.new()
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_theme_constant_override("separation", 6)
	add_child(barra)

	var filtro := LineEdit.new()
	filtro.placeholder_text = "Buscar especie..."
	filtro.clear_button_enabled = true
	filtro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filtro.custom_minimum_size = Vector2(0, 34)
	filtro.text_changed.connect(_filtrar_catalogo_riesgo)
	barra.add_child(filtro)

	var actualizar := Button.new()
	actualizar.text = "↻"
	actualizar.tooltip_text = "Actualizar registro"
	actualizar.custom_minimum_size = Vector2(40, 34)
	actualizar.pressed.connect(_solicitar_catalogo_riesgo)
	barra.add_child(actualizar)
	PIXEL_UI_THEME.apply(actualizar, false)

	var resumen := HBoxContainer.new()
	resumen.name = "ResumenCatalogoRiesgo"
	resumen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resumen.add_theme_constant_override("separation", 6)
	add_child(resumen)

	var columnas := HBoxContainer.new()
	columnas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columnas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columnas.add_theme_constant_override("separation", 10)
	add_child(columnas)

	var panel_catalogo := PanelContainer.new()
	panel_catalogo.custom_minimum_size = Vector2(560, 0)
	panel_catalogo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_catalogo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_aplicar_fondo.call(panel_catalogo)
	columnas.add_child(panel_catalogo)

	var margen_catalogo := MarginContainer.new()
	margen_catalogo.add_theme_constant_override("margin_left", 8)
	margen_catalogo.add_theme_constant_override("margin_top", 8)
	margen_catalogo.add_theme_constant_override("margin_right", 8)
	margen_catalogo.add_theme_constant_override("margin_bottom", 8)
	panel_catalogo.add_child(margen_catalogo)

	var scroll_lista := ScrollContainer.new()
	scroll_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen_catalogo.add_child(scroll_lista)

	_lista = GridContainer.new()
	_lista.columns = 3
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("h_separation", 7)
	_lista.add_theme_constant_override("v_separation", 7)
	scroll_lista.add_child(_lista)

	var panel_detalle := PanelContainer.new()
	panel_detalle.custom_minimum_size = Vector2(245, 0)
	panel_detalle.size_flags_horizontal = Control.SIZE_FILL
	panel_detalle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_aplicar_fondo.call(panel_detalle)
	columnas.add_child(panel_detalle)

	var margen_detalle := MarginContainer.new()
	margen_detalle.add_theme_constant_override("margin_left", 10)
	margen_detalle.add_theme_constant_override("margin_top", 10)
	margen_detalle.add_theme_constant_override("margin_right", 10)
	margen_detalle.add_theme_constant_override("margin_bottom", 10)
	panel_detalle.add_child(margen_detalle)

	_detalle = VBoxContainer.new()
	_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_theme_constant_override("separation", 6)
	margen_detalle.add_child(_detalle)

	_solicitar_catalogo_riesgo()

func _solicitar_catalogo_riesgo() -> void:
	if _request_id >= 0:
		return
	if not SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_riesgo):
		SupabaseClient.request_completed.connect(_al_respuesta_catalogo_riesgo)
	if _registros.is_empty():
		_mostrar_mensaje_detalle("Consultando el registro del Consejo...")
	_request_id = SupabaseClient.get_rest(
		"v_ipc_catalogo_publico",
		"select=criatura_id,nombre,descripcion,habitat,nivel,estado_clasificacion,confianza,etiquetas,resumen_publico,ultima_revision_at,nivel_denominacion,nivel_criterio,nivel_respuesta&order=nombre.asc"
	)
	if _request_id < 0 and _registros.is_empty():
		_mostrar_mensaje_detalle("No se pudo iniciar la consulta del registro de criaturas.")


func _al_respuesta_catalogo_riesgo(
	request_id: int,
	resultado: int,
	codigo_http: int,
	_cabeceras: PackedStringArray,
	cuerpo: PackedByteArray
) -> void:
	if request_id != _request_id:
		return
	_request_id = -1
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo_http < 200 or codigo_http >= 300:
		_mostrar_mensaje_detalle("No se pudo cargar el registro de criaturas. Comprueba la conexión e inténtalo de nuevo.")
		return
	var datos: Variant = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not datos is Array:
		_mostrar_mensaje_detalle("Supabase devolvió un registro de criaturas con formato inválido.")
		return
	_registros.clear()
	for valor in datos:
		if valor is Dictionary:
			_registros.append(valor)
	if _registros.is_empty():
		_mostrar_mensaje_detalle("No hay especies disponibles en el registro.")
		return
	_actualizar_lista_catalogo_riesgo()


func _filtrar_catalogo_riesgo(texto: String) -> void:
	_filtro = texto.strip_edges().to_lower()
	_actualizar_lista_catalogo_riesgo()


func _actualizar_lista_catalogo_riesgo() -> void:
	if not is_instance_valid(_lista):
		return
	for hijo in _lista.get_children():
		hijo.queue_free()

	var grupo := ButtonGroup.new()
	var primera_id := ""
	var coincidencias := 0
	var clasificadas := 0
	var no_determinadas := 0
	var en_revision := 0

	for registro in _registros:
		var estado_registro := str(registro.get("estado_clasificacion", "no_determinado"))
		match estado_registro:
			"clasificado": clasificadas += 1
			"en_revision": en_revision += 1
			_: no_determinadas += 1

		var nombre := str(registro.get("nombre", "Criatura"))
		if not _filtro.is_empty() and not nombre.to_lower().contains(_filtro):
			continue
		var id := str(registro.get("criatura_id", ""))
		if primera_id.is_empty():
			primera_id = id
		coincidencias += 1

		var nivel := str(registro.get("nivel", ""))
		var grado := nivel if estado_registro == "clasificado" and not nivel.is_empty() else "—"
		if estado_registro == "en_revision":
			grado = "REV."

		var boton := Button.new()
		boton.custom_minimum_size = Vector2(0, 132)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		boton.toggle_mode = true
		boton.button_group = grupo
		boton.button_pressed = id == _seleccionada
		boton.pressed.connect(_seleccionar_criatura_riesgo.bind(id))
		_lista.add_child(boton)
		PIXEL_UI_THEME.apply(boton, false)

		var tarjeta := VBoxContainer.new()
		tarjeta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tarjeta.offset_left = 5.0
		tarjeta.offset_top = 4.0
		tarjeta.offset_right = -5.0
		tarjeta.offset_bottom = -4.0
		tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tarjeta.alignment = BoxContainer.ALIGNMENT_CENTER
		tarjeta.add_theme_constant_override("separation", 2)
		boton.add_child(tarjeta)

		var imagen := TextureRect.new()
		imagen.custom_minimum_size = Vector2(0, 78)
		imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ruta_sprite := str(RIESGO_SPRITES.get(nombre, ""))
		if not ruta_sprite.is_empty() and ResourceLoader.exists(ruta_sprite):
			imagen.texture = load(ruta_sprite) as Texture2D
			tarjeta.add_child(imagen)
		else:
			var iniciales := Label.new()
			iniciales.text = nombre.left(1).to_upper()
			iniciales.custom_minimum_size = Vector2(0, 78)
			iniciales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			iniciales.add_theme_font_size_override("font_size", 34)
			iniciales.add_theme_color_override("font_color", Color("#BDA987"))
			tarjeta.add_child(iniciales)

		var etiqueta_nombre := Label.new()
		etiqueta_nombre.text = nombre
		etiqueta_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_nombre.clip_text = true
		etiqueta_nombre.add_theme_font_size_override("font_size", 13)
		tarjeta.add_child(etiqueta_nombre)

		var etiqueta_grado := Label.new()
		etiqueta_grado.text = grado
		etiqueta_grado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_grado.add_theme_font_size_override("font_size", 11)
		etiqueta_grado.add_theme_color_override("font_color", Color("#D9C39A"))
		tarjeta.add_child(etiqueta_grado)

	_actualizar_metricas_riesgo(clasificadas, no_determinadas, en_revision)

	if coincidencias == 0:
		var vacio := Label.new()
		vacio.text = "Sin resultados"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lista.add_child(vacio)
		_mostrar_mensaje_detalle("Sin resultados")
		return

	if _seleccionada.is_empty() or not _existe_criatura_riesgo(_seleccionada):
		_seleccionada = primera_id
	_mostrar_detalle_criatura_riesgo(_seleccionada)


func _actualizar_metricas_riesgo(clasificadas: int, no_determinadas: int, en_revision: int) -> void:
	var resumen := _resumen
	if not is_instance_valid(resumen):
		return
	for hijo in resumen.get_children():
		hijo.queue_free()
	_resumen_metrica_riesgo(resumen, str(_registros.size()), "ESPECIES")
	_resumen_metrica_riesgo(resumen, str(clasificadas), "IPC")
	_resumen_metrica_riesgo(resumen, str(no_determinadas), "SIN GRADO")
	_resumen_metrica_riesgo(resumen, str(en_revision), "REVISIÓN")


func _resumen_metrica_riesgo(padre: HBoxContainer, valor: String, titulo: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aplicar_fondo.call(panel)
	padre.add_child(panel)
	var columna := VBoxContainer.new()
	columna.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_theme_constant_override("separation", 0)
	panel.add_child(columna)
	var numero := Label.new()
	numero.text = valor
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.add_theme_font_size_override("font_size", 17)
	columna.add_child(numero)
	var etiqueta := Label.new()
	etiqueta.text = titulo
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 9)
	columna.add_child(etiqueta)

func _existe_criatura_riesgo(criatura_id: String) -> bool:
	for registro in _registros:
		if str(registro.get("criatura_id", "")) == criatura_id:
			return true
	return false


func _seleccionar_criatura_riesgo(criatura_id: String) -> void:
	_seleccionada = criatura_id
	_mostrar_detalle_criatura_riesgo(criatura_id)


func _mostrar_detalle_criatura_riesgo(criatura_id: String) -> void:
	if not is_instance_valid(_detalle):
		return
	for hijo in _detalle.get_children():
		hijo.queue_free()

	for registro in _registros:
		if str(registro.get("criatura_id", "")) != criatura_id:
			continue

		var nombre_texto := str(registro.get("nombre", "Criatura"))
		var imagen := TextureRect.new()
		imagen.custom_minimum_size = Vector2(0, 160)
		imagen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ruta_sprite := str(RIESGO_SPRITES.get(nombre_texto, ""))
		if not ruta_sprite.is_empty() and ResourceLoader.exists(ruta_sprite):
			imagen.texture = load(ruta_sprite) as Texture2D
			_detalle.add_child(imagen)
		else:
			var iniciales := Label.new()
			iniciales.text = nombre_texto.left(1).to_upper()
			iniciales.custom_minimum_size = Vector2(0, 160)
			iniciales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iniciales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			iniciales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			iniciales.add_theme_font_size_override("font_size", 58)
			iniciales.add_theme_color_override("font_color", Color("#BDA987"))
			_detalle.add_child(iniciales)

		var nombre := Label.new()
		nombre.text = nombre_texto
		nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nombre.add_theme_font_size_override("font_size", 18)
		_detalle.add_child(nombre)

		var estado := str(registro.get("estado_clasificacion", "no_determinado"))
		var nivel := str(registro.get("nivel", ""))
		var denominacion := str(registro.get("nivel_denominacion", ""))
		var clasificacion := "RIESGO NO DETERMINADO"
		if estado == "clasificado" and not nivel.is_empty():
			clasificacion = nivel + (" · " + denominacion if not denominacion.is_empty() else "")
		elif estado == "en_revision":
			clasificacion = "EN REVISIÓN"

		var panel_grado := PanelContainer.new()
		_aplicar_fondo.call(panel_grado)
		_detalle.add_child(panel_grado)
		var grado := Label.new()
		grado.text = clasificacion
		grado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grado.add_theme_font_size_override("font_size", 14)
		panel_grado.add_child(grado)

		var habitat := str(registro.get("habitat", "")).strip_edges()
		if not habitat.is_empty():
			_agregar_linea_detalle(habitat)

		var descripcion := str(registro.get("descripcion", "")).strip_edges()
		if not descripcion.is_empty():
			var texto_descripcion := Label.new()
			texto_descripcion.text = descripcion
			texto_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			texto_descripcion.max_lines_visible = 4
			_detalle.add_child(texto_descripcion)

		var etiquetas: Variant = registro.get("etiquetas", [])
		if etiquetas is Array and not (etiquetas as Array).is_empty():
			var etiquetas_texto := PackedStringArray()
			for etiqueta in etiquetas:
				etiquetas_texto.append(str(etiqueta))
			var naturalezas := Label.new()
			naturalezas.text = " · ".join(etiquetas_texto)
			naturalezas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			naturalezas.add_theme_font_size_override("font_size", 11)
			_detalle.add_child(naturalezas)

		if estado == "clasificado":
			var criterio := str(registro.get("nivel_criterio", "")).strip_edges()
			var respuesta := str(registro.get("nivel_respuesta", "")).strip_edges()
			if not criterio.is_empty():
				_agregar_linea_detalle(criterio)
			if not respuesta.is_empty():
				_agregar_linea_detalle(respuesta)
		return

func _agregar_linea_detalle(texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_child(etiqueta)


func _mostrar_mensaje_detalle(texto: String) -> void:
	if not is_instance_valid(_detalle):
		return
	for hijo in _detalle.get_children():
		hijo.queue_free()
	var mensaje := Label.new()
	mensaje.text = texto
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mensaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.add_child(mensaje)


func _exit_tree() -> void:
	if SupabaseClient.request_completed.is_connected(_al_respuesta_catalogo_riesgo):
		SupabaseClient.request_completed.disconnect(_al_respuesta_catalogo_riesgo)
