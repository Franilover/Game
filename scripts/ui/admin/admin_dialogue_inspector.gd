extends RefCounted
class_name AdminDialogueInspector

## Presenta el catálogo narrativo de un personaje sin acoplar el renderizado
## recursivo al controlador del inventario administrativo.
static func renderizar(detalle: VBoxContainer, nombre: String, registros: Array[Dictionary]) -> void:
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 14)
	detalle.add_child(titulo)
	if registros.is_empty():
		var vacio := Label.new()
		vacio.text = "No hay diálogos cargados para este personaje."
		vacio.add_theme_font_size_override("font_size", 10)
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(vacio)
		return
	for registro in registros:
		var clave_registro := str(registro.get("clave", "principal"))
		var contenido_variant: Variant = registro.get("dialogo", {})
		if contenido_variant is Array:
			contenido_variant = {"lineas": contenido_variant}
		if not contenido_variant is Dictionary:
			continue
		var contenido := contenido_variant as Dictionary
		var titulo_registro_texto := str(registro.get("titulo", "")).strip_edges()
		if titulo_registro_texto.is_empty() and clave_registro.to_lower() != "principal":
			titulo_registro_texto = clave_registro.replace("_", " ").capitalize()
		if not titulo_registro_texto.is_empty() and titulo_registro_texto.to_lower() != "principal":
			var titulo_registro := Label.new()
			titulo_registro.text = titulo_registro_texto
			titulo_registro.add_theme_font_size_override("font_size", 11)
			detalle.add_child(titulo_registro)
		var variantes_variant: Variant = contenido.get("variantes", [])
		var variantes: Array = variantes_variant if variantes_variant is Array else []
		if variantes.is_empty() and contenido.has("lineas"):
			variantes = [{"clave": clave_registro, "lineas": contenido.get("lineas", [])}]
		if not variantes.is_empty():
			var seccion_base := _crear_seccion_dialogo(detalle, "DIÁLOGOS SITUACIONALES", "%d variantes" % variantes.size())
			for variante_variant in variantes:
				if variante_variant is Dictionary:
					_renderizar_variante_dialogo(seccion_base, variante_variant as Dictionary)
		var temas_variant: Variant = contenido.get("temas_conversacion", [])
		if temas_variant is Array and not (temas_variant as Array).is_empty():
			var temas := temas_variant as Array
			var seccion_social := _crear_seccion_dialogo(detalle, "CONVERSACIÓN SOCIAL", "%d temas" % temas.size())
			for tema_variant in temas:
				if tema_variant is Dictionary:
					_renderizar_tema_dialogo(seccion_social, tema_variant as Dictionary, nombre)
		var respuestas_variant: Variant = contenido.get("respuestas_rutina", {})
		var rutina_variant: Variant = contenido.get("rutina_contextual", {})
		var hay_respuestas := respuestas_variant is Dictionary and not (respuestas_variant as Dictionary).is_empty()
		var hay_rutina := rutina_variant is Dictionary and not (rutina_variant as Dictionary).is_empty()
		if hay_respuestas or hay_rutina:
			var total_rutina := 0
			if hay_respuestas:
				total_rutina += (respuestas_variant as Dictionary).size()
			if hay_rutina:
				total_rutina += (rutina_variant as Dictionary).size()
			var seccion_rutina := _crear_seccion_dialogo(detalle, "RUTINA Y ACTIVIDADES", "%d grupos" % total_rutina)
			if hay_respuestas:
				_renderizar_mapa_dialogo(seccion_rutina, respuestas_variant as Dictionary, 0)
			if hay_rutina:
				_renderizar_mapa_dialogo(seccion_rutina, rutina_variant as Dictionary, 0)
		var saludos_variant: Variant = contenido.get("saludos_contextuales", {})
		if saludos_variant is Dictionary and not (saludos_variant as Dictionary).is_empty():
			var saludos := saludos_variant as Dictionary
			var seccion_saludos := _crear_seccion_dialogo(detalle, "SALUDOS CONTEXTUALES", "%d grupos" % saludos.size())
			_renderizar_mapa_dialogo(seccion_saludos, saludos, 0)
		var claves_conocidas := ["variantes", "lineas", "temas_conversacion", "respuestas_rutina", "rutina_contextual", "saludos_contextuales"]
		for clave in contenido.keys():
			if str(clave) in claves_conocidas:
				continue
			var seccion_extra := _crear_seccion_dialogo(detalle, "OTROS DATOS · " + str(clave).replace("_", " ").to_upper())
			_renderizar_valor_dialogo(seccion_extra, contenido[clave], 0)



static func _crear_seccion_dialogo(padre: Control, texto: String, detalle: String = "") -> VBoxContainer:
	var grupo := VBoxContainer.new()
	grupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grupo.add_theme_constant_override("separation", 3)
	padre.add_child(grupo)
	var encabezado := Button.new()
	encabezado.toggle_mode = true
	encabezado.button_pressed = true
	encabezado.alignment = HORIZONTAL_ALIGNMENT_LEFT
	encabezado.custom_minimum_size = Vector2(0, 23)
	encabezado.add_theme_font_size_override("font_size", 10)
	encabezado.text = "▾  " + texto + ("  ·  " + detalle if not detalle.is_empty() else "")
	grupo.add_child(encabezado)
	var contenido := VBoxContainer.new()
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenido.add_theme_constant_override("separation", 4)
	grupo.add_child(contenido)
	encabezado.toggled.connect(func(expandido: bool) -> void:
		contenido.visible = expandido
		encabezado.text = ("▾  " if expandido else "▸  ") + texto + ("  ·  " + detalle if not detalle.is_empty() else "")
	)
	return contenido


static func _crear_tarjeta_dialogo(padre: Control, titulo_texto: String, subtitulo: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padre.add_child(panel)
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 6)
	margen.add_theme_constant_override("margin_right", 6)
	margen.add_theme_constant_override("margin_top", 4)
	margen.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margen)
	var tarjeta := VBoxContainer.new()
	tarjeta.add_theme_constant_override("separation", 3)
	margen.add_child(tarjeta)
	var titulo := Label.new()
	titulo.text = titulo_texto.replace("_", " ").capitalize()
	titulo.add_theme_font_size_override("font_size", 10)
	tarjeta.add_child(titulo)
	if not subtitulo.is_empty():
		var etiqueta := Label.new()
		etiqueta.text = subtitulo
		etiqueta.add_theme_font_size_override("font_size", 8)
		etiqueta.modulate = Color(0.7, 0.74, 0.82)
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tarjeta.add_child(etiqueta)
	return tarjeta


static func _agregar_texto_dialogo(padre: Control, etiqueta: String, texto: String) -> void:
	if texto.strip_edges().is_empty():
		return
	var bloque := VBoxContainer.new()
	bloque.add_theme_constant_override("separation", 1)
	padre.add_child(bloque)
	if not etiqueta.is_empty():
		var titulo := Label.new()
		titulo.text = etiqueta.replace("_", " ").capitalize()
		titulo.add_theme_font_size_override("font_size", 8)
		titulo.modulate = Color(0.68, 0.74, 0.86)
		bloque.add_child(titulo)
	var cuerpo := Label.new()
	cuerpo.text = texto
	cuerpo.add_theme_font_size_override("font_size", 9)
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloque.add_child(cuerpo)


static func _renderizar_variante_dialogo(padre: Control, variante: Dictionary) -> void:
	var clave := str(variante.get("clave", "Conversación"))
	var prioridad := int(variante.get("prioridad", 0))
	var requisitos: Array[String] = []
	for campo in ["requisito_social", "requisito_contextual"]:
		var requisito_variant: Variant = variante.get(campo, {})
		if requisito_variant is Dictionary:
			for requisito_clave in (requisito_variant as Dictionary).keys():
				requisitos.append("%s: %s" % [str(requisito_clave).replace("_", " "), str((requisito_variant as Dictionary)[requisito_clave])])
	var tarjeta := _crear_tarjeta_dialogo(padre, clave, "Prioridad %d" % prioridad + ("  ·  " + "  /  ".join(PackedStringArray(requisitos)) if not requisitos.is_empty() else ""))
	var lineas_variant: Variant = variante.get("lineas", [])
	if lineas_variant is Array:
		for linea_variant in lineas_variant as Array:
			if not linea_variant is Dictionary:
				continue
			var linea := linea_variant as Dictionary
			_agregar_texto_dialogo(tarjeta, str(linea.get("hablante", "Personaje")), str(linea.get("texto", "")))
	if tarjeta.get_child_count() == 1:
		_agregar_texto_dialogo(tarjeta, "", "Esta variante no contiene líneas de texto.")


static func _renderizar_tema_dialogo(padre: Control, tema: Dictionary, nombre_personaje: String) -> void:
	var clave := str(tema.get("clave", "tema"))
	var subtitulo := str(tema.get("tipo", "conversación")).capitalize()
	var requisitos: Array[String] = []
	for campo in ["requiere_tema", "requisito_social"]:
		var valor: Variant = tema.get(campo, null)
		if valor is Dictionary:
			for requisito_clave in (valor as Dictionary).keys():
				requisitos.append("%s: %s" % [str(requisito_clave).replace("_", " "), str((valor as Dictionary)[requisito_clave])])
		elif valor != null:
			requisitos.append(str(campo).replace("_", " ") + ": " + str(valor))
	if not requisitos.is_empty():
		subtitulo += "  ·  " + " / ".join(PackedStringArray(requisitos))
	var tarjeta := _crear_tarjeta_dialogo(padre, str(tema.get("texto", clave)), subtitulo)
	_agregar_texto_dialogo(tarjeta, "Jugador", str(tema.get("jugador", "")))
	_agregar_texto_dialogo(tarjeta, nombre_personaje, str(tema.get("respuesta", "")))
	_agregar_texto_dialogo(tarjeta, "Respuesta repetida", str(tema.get("respuesta_repetida", "")))


static func _renderizar_mapa_dialogo(padre: Control, datos: Dictionary, profundidad: int) -> void:
	if profundidad > 4:
		return
	var claves: Array = datos.keys()
	claves.sort()
	for clave_variant in claves:
		var clave := str(clave_variant)
		var valor: Variant = datos[clave_variant]
		if valor is Dictionary:
			var grupo := _crear_tarjeta_dialogo(padre, clave)
			_renderizar_mapa_dialogo(grupo, valor as Dictionary, profundidad + 1)
		elif valor is Array:
			var elementos := valor as Array
			var grupo := _crear_tarjeta_dialogo(padre, clave, "%d entradas" % elementos.size())
			for indice in range(elementos.size()):
				_renderizar_valor_dialogo(grupo, elementos[indice], profundidad + 1, "Opción %d" % (indice + 1))
		else:
			_renderizar_valor_dialogo(padre, valor, profundidad, clave)


static func _renderizar_valor_dialogo(padre: Control, valor: Variant, profundidad: int, etiqueta: String = "") -> void:
	if profundidad > 4:
		return
	if valor is Dictionary:
		var grupo := _crear_tarjeta_dialogo(padre, etiqueta if not etiqueta.is_empty() else "Detalles")
		_renderizar_mapa_dialogo(grupo, valor as Dictionary, profundidad + 1)
	elif valor is Array:
		var elementos := valor as Array
		var grupo := _crear_tarjeta_dialogo(padre, etiqueta if not etiqueta.is_empty() else "Opciones", "%d entradas" % elementos.size())
		for indice in range(elementos.size()):
			_renderizar_valor_dialogo(grupo, elementos[indice], profundidad + 1, "Opción %d" % (indice + 1))
	else:
		_agregar_texto_dialogo(padre, etiqueta, str(valor))
