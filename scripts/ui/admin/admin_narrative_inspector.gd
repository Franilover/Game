extends RefCounted
class_name AdminNarrativeInspector

## Inspector narrativo del panel administrativo: diálogos, escenas, eventos y
## simulación temporal de requisitos. No modifica el progreso real de la partida.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

var _detalle: VBoxContainer
var _contenido_narrativo: VBoxContainer
var _dialogos_admin: Array[Dictionary] = []
var _escenas_admin: Array[Dictionary] = []
var _eventos_admin: Array[Dictionary] = []
var _pestana_narrativa := "dialogos"
var _botones_pestana_narrativa: Dictionary = {}
var _escenario_debug: Dictionary = {}
var _controles_debug: Dictionary = {}
var _resultado_debug: VBoxContainer = null

var _seleccion: Dictionary = {}
var _dialogue_system: DialogueSystem
var _cutscene_director: CutsceneDirector
var _npc_conversation_system: Node
var _relationship_system: Node
var _atmosfera: WorldAtmosphere
var _inventario: GarliaInventory
var _estado: Label
var _crear_separador: Callable
var _buscar_npc: Callable
var _es_admin: Callable


func configurar(
	detalle: VBoxContainer,
	seleccion: Dictionary,
	dialogue_system: DialogueSystem,
	cutscene_director: CutsceneDirector,
	npc_conversation_system: Node,
	relationship_system: Node,
	atmosfera: WorldAtmosphere,
	inventario: GarliaInventory,
	estado: Label,
	crear_separador: Callable,
	buscar_npc: Callable,
	es_admin: Callable
) -> void:
	_detalle = detalle
	_seleccion = seleccion.duplicate(true)
	_dialogue_system = dialogue_system
	_cutscene_director = cutscene_director
	_npc_conversation_system = npc_conversation_system
	_relationship_system = relationship_system
	_atmosfera = atmosfera
	_inventario = inventario
	_estado = estado
	_crear_separador = crear_separador
	_buscar_npc = buscar_npc
	_es_admin = es_admin
	_dialogos_admin.clear()
	_escenas_admin.clear()
	_eventos_admin.clear()
	_botones_pestana_narrativa.clear()
	_controles_debug.clear()
	_escenario_debug.clear()
	_resultado_debug = null


func construir(personaje_id: String) -> Array[Dictionary]:
	var separador: Control = _crear_separador.call("Contenido narrativo")
	_detalle.add_child(separador)
	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override("separation", 3)
	_detalle.add_child(pestanas)
	_botones_pestana_narrativa.clear()
	for entrada in [["dialogos", "Diálogos"], ["escenas", "Escenas"], ["eventos", "Eventos"], ["pruebas", "Pruebas"]]:
		var boton := Button.new()
		boton.text = str(entrada[1])
		boton.toggle_mode = true
		boton.button_pressed = _pestana_narrativa == str(entrada[0])
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.pressed.connect(_cambiar_pestana_narrativa.bind(str(entrada[0])))
		PIXEL_UI_THEME.apply(boton, false)
		pestanas.add_child(boton)
		_botones_pestana_narrativa[str(entrada[0])] = boton
	_contenido_narrativo = VBoxContainer.new()
	_contenido_narrativo.add_theme_constant_override("separation", 5)
	_detalle.add_child(_contenido_narrativo)
	var catalogo: Dictionary = {}
	if is_instance_valid(_npc_conversation_system):
		var datos: Variant = _npc_conversation_system.call("obtener_narrativa_personaje", personaje_id)
		if datos is Dictionary:
			catalogo = datos
	_dialogos_admin = _copiar_registros(catalogo.get("dialogos", []))
	_escenas_admin = _copiar_registros(catalogo.get("escenas", []))
	_eventos_admin = _copiar_registros(catalogo.get("eventos", []))
	_inicializar_escenario_debug(personaje_id)
	_mostrar_pestana_narrativa()
	return _dialogos_admin


func _copiar_registros(valor: Variant) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if valor is Array:
		for item in valor:
			if item is Dictionary:
				resultado.append((item as Dictionary).duplicate(true))
	return resultado


func _cambiar_pestana_narrativa(pestana: String) -> void:
	_pestana_narrativa = pestana
	for clave in _botones_pestana_narrativa:
		var boton := _botones_pestana_narrativa[clave] as Button
		if is_instance_valid(boton):
			boton.button_pressed = str(clave) == _pestana_narrativa
	_mostrar_pestana_narrativa()


func _limpiar_narrativa() -> void:
	if not is_instance_valid(_contenido_narrativo):
		return
	for hijo in _contenido_narrativo.get_children():
		hijo.queue_free()


func _texto_narrativo(texto: String, titulo: bool = false) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if titulo:
		etiqueta.add_theme_font_size_override("font_size", 12)
	_contenido_narrativo.add_child(etiqueta)


func _requisitos_narrativos(registro: Dictionary, dialogo: Dictionary = {}) -> String:
	var partes: Array[String] = []
	for fuente in [registro, dialogo]:
		for clave in ["requisitos", "requisitos_game", "condiciones", "condiciones_game", "requisito", "desbloqueo", "desbloqueo_game", "restricciones", "requirements"]:
			if not fuente.has(clave):
				continue
			var valor: Variant = fuente.get(clave)
			if valor is String and not str(valor).is_empty():
				partes.append(str(valor))
			elif valor is Array or valor is Dictionary:
				partes.append(JSON.stringify(valor))
	return "\n".join(partes) if not partes.is_empty() else "Sin requisitos declarados en los datos."


func _mostrar_pestana_narrativa() -> void:
	_limpiar_narrativa()
	match _pestana_narrativa:
		"dialogos":
			_mostrar_dialogos_admin()
		"escenas":
			_mostrar_escenas_admin()
		"eventos":
			_mostrar_eventos_admin()
		"pruebas":
			_mostrar_pruebas_narrativas()


func _mostrar_dialogos_admin() -> void:
	_texto_narrativo("Diálogos registrados: %d" % _dialogos_admin.size(), true)
	if _dialogos_admin.is_empty():
		_texto_narrativo("No hay diálogos de este personaje en WorldData.")
		return
	for registro in _dialogos_admin:
		var contenido_variant: Variant = registro.get("dialogo", {})
		var dialogo: Dictionary = contenido_variant.duplicate(true) if contenido_variant is Dictionary else {}
		if contenido_variant is Array:
			dialogo["lineas"] = (contenido_variant as Array).duplicate(true)
		var clave := str(registro.get("clave", "principal"))
		dialogo["clave"] = clave
		_texto_narrativo(str(dialogo.get("titulo", registro.get("titulo", clave))), true)
		_texto_narrativo("Requisitos: " + _requisitos_narrativos(registro, dialogo))
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(registro, dialogo).get("estado", "No evaluado")))
		var lineas: Array = dialogo.get("lineas", []) if dialogo.get("lineas", []) is Array else []
		for linea_variant in lineas:
			if linea_variant is Dictionary:
				var linea := linea_variant as Dictionary
				_texto_narrativo(str(linea.get("hablante", linea.get("npc", ""))) + ": " + str(linea.get("texto", "")))
		var boton := Button.new()
		boton.text = "Simular diálogo"
		boton.disabled = not is_instance_valid(_dialogue_system) or lineas.is_empty()
		boton.pressed.connect(_simular_dialogo_admin.bind(dialogo))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _simular_dialogo_admin(dialogo: Dictionary) -> void:
	if not bool(_es_admin.call()) or not is_instance_valid(_dialogue_system):
		return
	# La fuente nula evita registrar recuerdos, relaciones o avance de misión.
	if _dialogue_system.abrir(dialogo.duplicate(true), null, true):
		_estado.text = "Vista previa de diálogo: sin guardar progreso."


func _mostrar_escenas_admin() -> void:
	_texto_narrativo("Escenas registradas: %d" % _escenas_admin.size(), true)
	if _escenas_admin.is_empty():
		_texto_narrativo("No hay escenas narrativas registradas.")
		return
	for escena in _escenas_admin:
		_texto_narrativo(_nombre_con_inicial_mayuscula(str(escena.get("titulo", escena.get("clave", "Escena")))), true)
		_texto_narrativo("Participantes: %s y %s\nEtapas: %s\nRequisitos: %s" % [
			_nombre_con_inicial_mayuscula(str(escena.get("npc_a", "?"))), _nombre_con_inicial_mayuscula(str(escena.get("npc_b", "?"))),
			str(escena.get("etapas", "1–3")), str(escena.get("requisitos_texto", "Etapa narrativa disponible."))
		])
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(escena).get("estado", "No evaluado")))
		_mostrar_lineas_escena_admin("Etapa 1", escena.get("lineas", []))
		_mostrar_lineas_escena_admin("Etapa 2", escena.get("lineas_siguientes", []))
		_mostrar_lineas_escena_admin("Etapa 3", escena.get("lineas_tercera_etapa", []))
		_mostrar_lineas_escena_admin("Variante con tensión", escena.get("lineas_tercera_tension", []))
		_mostrar_lineas_escena_admin("Variante alternativa", escena.get("lineas_alternativas", []))
		var boton := Button.new()
		boton.text = "Ver escena"
		boton.disabled = not is_instance_valid(_cutscene_director)
		boton.pressed.connect(_ver_escena_admin.bind(escena))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _mostrar_lineas_escena_admin(titulo: String, valor: Variant) -> void:
	if not valor is Array or (valor as Array).is_empty():
		return
	_texto_narrativo(titulo, true)
	for linea_variant in valor as Array:
		if not linea_variant is Dictionary:
			continue
		var linea := linea_variant as Dictionary
		var hablante := _nombre_con_inicial_mayuscula(str(linea.get("npc", "")))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var npc_variant: Variant = _buscar_npc.call("", str(linea.get("npc", "")))
		var npc: Creature = npc_variant as Creature if npc_variant is Creature else null
		if is_instance_valid(npc):
			var sprite := npc.get_node_or_null("Sprite2D") as Sprite2D
			if is_instance_valid(sprite) and is_instance_valid(sprite.texture):
				var retrato := TextureRect.new()
				retrato.custom_minimum_size = Vector2(32, 32)
				retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				retrato.texture = sprite.texture
				fila.add_child(retrato)
		var etiqueta := Label.new()
		etiqueta.text = hablante + ": " + str(linea.get("texto", ""))
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(etiqueta)
		_contenido_narrativo.add_child(fila)


func _nombre_con_inicial_mayuscula(nombre: String) -> String:
	var texto := nombre.strip_edges()
	if texto.is_empty():
		return texto
	return texto.left(1).to_upper() + texto.substr(1)


func _ver_escena_admin(escena: Dictionary) -> void:
	if not bool(_es_admin.call()) or not is_instance_valid(_cutscene_director):
		return
	var nombre_a := str(escena.get("npc_a", ""))
	var nombre_b := str(escena.get("npc_b", ""))
	var npc_a_variant: Variant = _buscar_npc.call("", nombre_a)
	var npc_b_variant: Variant = _buscar_npc.call("", nombre_b)
	var npc_a: Creature = npc_a_variant as Creature if npc_a_variant is Creature else null
	var npc_b: Creature = npc_b_variant as Creature if npc_b_variant is Creature else null
	if npc_a == null or npc_b == null:
		_estado.text = "Ambos NPC deben estar presentes en la zona actual."
		return
	if _cutscene_director.esta_activo():
		_estado.text = "Ya hay una cinemática en reproducción."
		return
	# Cerrar el inventario/admin antes de mover la cámara: así la vista previa
	# queda completamente visible y el jugador no conserva el foco de la UI.
	if is_instance_valid(_inventario) and _inventario.has_method("cerrar"):
		_inventario.cerrar()
	var centro: Vector2 = (npc_a.global_position + npc_b.global_position) * 0.5
	var camara := get_viewport().get_camera_2d()
	var distancia: float = npc_a.global_position.distance_to(npc_b.global_position)
	# Ajustar el encuadre para que ambos personajes y el espacio entre ellos
	# queden visibles, incluso cuando la escena ocurre dentro de un edificio.
	var zoom := clampf(2.35 - distancia / 420.0, 1.25, 2.35)
	var pasos: Array[Dictionary] = [
		{"tipo":"camara","x":centro.x,"y":centro.y,"zoom":zoom,"duracion":0.75},
		{"tipo":"mirar_npc","npc":nombre_a,"hacia_npc":nombre_b},
		{"tipo":"mirar_npc","npc":nombre_b,"hacia_npc":nombre_a}
	]
	var clave_etapa := "lineas"
	match int(_escenario_debug.get("etapa", 0)):
		1:
			clave_etapa = "lineas_siguientes"
		2, 3:
			clave_etapa = "lineas_tercera_etapa"
	var lineas_escena: Variant = escena.get(clave_etapa, escena.get("lineas", []))
	var lineas_preview: Array[Dictionary] = []
	for item in lineas_escena:
		if item is Dictionary:
			var linea := item as Dictionary
			lineas_preview.append({"hablante":str(linea.get("npc","")),"texto":str(linea.get("texto",""))})
	if not lineas_preview.is_empty():
		pasos.append({"tipo":"dialogo","datos":{"clave":"admin_preview_" + str(escena.get("clave","escena")),"lineas":lineas_preview}})
	pasos.append({"tipo":"gesto_npc","npc":nombre_a,"gesto":str(escena.get("gesto_a","asentir")),"duracion":0.65})
	pasos.append({"tipo":"gesto_npc","npc":nombre_b,"gesto":str(escena.get("gesto_b","asentir")),"duracion":0.65})
	pasos.append({"tipo":"esperar","segundos":0.5})
	_estado.text = "Vista previa · etapa %d · %s" % [int(_escenario_debug.get("etapa", 0)), str(escena.get("titulo", "Escena"))]
	await _cutscene_director.ejecutar("admin_preview_" + str(escena.get("clave", "escena")), pasos)


func _inicializar_escenario_debug(personaje_id: String) -> void:
	_escenario_debug = {
		"amistad": 0.0, "confianza": 0.0, "respeto": 0.0, "afecto": 0.0,
		"mision_clave": "ayuda_horno_elian", "mision_estado": "sin_aceptar",
		"etapa": 0, "dia": 1, "anio": 1, "hora": 12
	}
	if is_instance_valid(_relationship_system) and _relationship_system.has_method("obtener_relacion"):
		var relacion: Variant = _relationship_system.call("obtener_relacion", personaje_id)
		if relacion is Dictionary:
			for clave in ["amistad", "confianza", "respeto", "afecto"]:
				_escenario_debug[clave] = float(relacion.get(clave, 0.0))
	if is_instance_valid(_atmosfera):
		var tiempo := _atmosfera.obtener_tiempo()
		_escenario_debug["dia"] = int(tiempo.get("dia", 1))
		_escenario_debug["anio"] = int(tiempo.get("anio", 1))
		_escenario_debug["hora"] = int(floor(float(tiempo.get("hora_del_dia", 12.0))))
	_controles_debug.clear()


func _crear_spin_debug(valor: float, minimo: float, maximo: float, paso: float = 1.0) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimo
	spin.max_value = maximo
	spin.step = paso
	spin.value = valor
	spin.custom_minimum_size = Vector2(72, 25)
	return spin


func _fila_control_debug(etiqueta_texto: String, control: Control) -> void:
	var fila := HBoxContainer.new()
	var etiqueta := Label.new()
	etiqueta.text = etiqueta_texto
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(etiqueta)
	fila.add_child(control)
	_contenido_narrativo.add_child(fila)


func _mostrar_pruebas_narrativas() -> void:
	_texto_narrativo("Laboratorio de condiciones narrativas", true)
	_texto_narrativo("Valores temporales: no modifican la partida, las relaciones, el calendario ni las misiones reales.")
	for clave in ["amistad", "confianza", "respeto", "afecto"]:
		var spin := _crear_spin_debug(float(_escenario_debug.get(clave, 0.0)), -100.0, 100.0, 0.5)
		_controles_debug[clave] = spin
		_fila_control_debug(clave.capitalize(), spin)
	var mision := LineEdit.new()
	mision.placeholder_text = "Clave de misión (opcional)"
	mision.text = str(_escenario_debug.get("mision_clave", ""))
	_controles_debug["mision_clave"] = mision
	_fila_control_debug("Misión", mision)
	var estado_mision := OptionButton.new()
	for opcion in [["Sin aceptar", "sin_aceptar"], ["Activa", "activa"], ["Completada", "completada"]]:
		estado_mision.add_item(str(opcion[0]))
		estado_mision.set_item_metadata(estado_mision.item_count - 1, str(opcion[1]))
	for i in range(estado_mision.item_count):
		if str(estado_mision.get_item_metadata(i)) == str(_escenario_debug.get("mision_estado", "sin_aceptar")):
			estado_mision.select(i)
	_controles_debug["mision_estado"] = estado_mision
	_fila_control_debug("Estado de misión", estado_mision)
	for par in [["etapa", "Etapa narrativa", 0.0, 2.0], ["dia", "Día", 1.0, 365.0], ["anio", "Año", -100000.0, 100000.0], ["hora", "Hora", 0.0, 23.0]]:
		var spin := _crear_spin_debug(float(_escenario_debug.get(str(par[0]), 0.0)), float(par[2]), float(par[3]))
		_controles_debug[str(par[0])] = spin
		_fila_control_debug(str(par[1]), spin)
	var acciones := HBoxContainer.new()
	var aplicar := Button.new()
	aplicar.text = "Evaluar escenario"
	aplicar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aplicar.pressed.connect(_aplicar_escenario_debug)
	PIXEL_UI_THEME.apply(aplicar, false)
	acciones.add_child(aplicar)
	var reiniciar := Button.new()
	reiniciar.text = "Restablecer"
	reiniciar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reiniciar.pressed.connect(_restablecer_escenario_debug)
	PIXEL_UI_THEME.apply(reiniciar, false)
	acciones.add_child(reiniciar)
	_contenido_narrativo.add_child(acciones)
	_resultado_debug = VBoxContainer.new()
	_resultado_debug.add_theme_constant_override("separation", 4)
	_contenido_narrativo.add_child(_resultado_debug)
	_mostrar_resultados_debug()


func _aplicar_escenario_debug() -> void:
	if not bool(_es_admin.call()):
		return
	for clave in ["amistad", "confianza", "respeto", "afecto", "etapa", "dia", "anio", "hora"]:
		var control := _controles_debug.get(clave) as SpinBox
		if is_instance_valid(control):
			_escenario_debug[clave] = control.value
	var mision := _controles_debug.get("mision_clave") as LineEdit
	if is_instance_valid(mision):
		_escenario_debug["mision_clave"] = mision.text.strip_edges()
	var estado := _controles_debug.get("mision_estado") as OptionButton
	if is_instance_valid(estado) and estado.selected >= 0:
		_escenario_debug["mision_estado"] = str(estado.get_item_metadata(estado.selected))
	_mostrar_resultados_debug()
	_estado.text = "Escenario narrativo temporal aplicado. La partida no fue modificada."


func _restablecer_escenario_debug() -> void:
	_inicializar_escenario_debug(str(_seleccion.get("id", "")))
	_mostrar_pestana_narrativa()


func _mostrar_resultados_debug() -> void:
	if not is_instance_valid(_resultado_debug):
		return
	for hijo in _resultado_debug.get_children():
		hijo.queue_free()
	var todos: Array[Dictionary] = []
	for registro in _dialogos_admin:
		var dialogo_variant: Variant = registro.get("dialogo", {})
		var dialogo: Dictionary = dialogo_variant if dialogo_variant is Dictionary else {}
		todos.append({"tipo":"Diálogo","nombre":str(registro.get("titulo", registro.get("clave", "Diálogo"))),"datos":registro,"contenido":dialogo})
	for escena in _escenas_admin:
		todos.append({"tipo":"Escena","nombre":str(escena.get("titulo", escena.get("clave", "Escena"))),"datos":escena,"contenido":{}})
	for evento in _eventos_admin:
		todos.append({"tipo":"Evento","nombre":str(evento.get("titulo", evento.get("clave", "Evento"))),"datos":evento,"contenido":{}})
	var compatibles := 0
	for entrada in todos:
		var evaluacion := _evaluar_requisitos_narrativos(entrada["datos"], entrada["contenido"])
		var estado := str(evaluacion.get("estado", "No evaluable"))
		if estado == "Cumple":
			compatibles += 1
		var etiqueta := Label.new()
		etiqueta.text = "%s · %s — %s" % [str(entrada["tipo"]), str(entrada["nombre"]), estado]
		etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_resultado_debug.add_child(etiqueta)
		for detalle in evaluacion.get("detalles", []):
			var nota := Label.new()
			nota.text = "  · " + str(detalle)
			nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_resultado_debug.add_child(nota)
	var resumen := Label.new()
	resumen.text = "Compatibles: %d / %d. Requisitos no estructurados quedan como no verificables." % [compatibles, todos.size()]
	resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resultado_debug.add_child(resumen)


func _evaluar_requisitos_narrativos(registro: Dictionary, contenido: Dictionary = {}) -> Dictionary:
	var fallos: Array[String] = []
	var detalles: Array[String] = []
	var reconocidos := 0
	var fuentes: Array[Dictionary] = [registro, contenido]
	for fuente_base in [registro, contenido]:
		for clave_anidada in ["requisitos", "requisitos_game", "condiciones", "condiciones_game", "desbloqueo"]:
			var anidado: Variant = fuente_base.get(clave_anidada, {})
			if anidado is Dictionary:
				fuentes.append(anidado)
	var escenario := _escenario_debug
	var alias_relacion := {
		"amistad":["amistad_minima","amistad_min","min_amistad","amistad_requerida"],
		"confianza":["confianza_minima","confianza_min","min_confianza","confianza_requerida"],
		"respeto":["respeto_minimo","respeto_min","min_respeto","respeto_requerido"],
		"afecto":["afecto_minimo","afecto_min","min_afecto","afecto_requerido"]
	}
	for fuente in fuentes:
		for relacion in alias_relacion:
			for clave in alias_relacion[relacion]:
				if fuente.has(clave) and (fuente[clave] is int or fuente[clave] is float):
					reconocidos += 1
					var requerido := float(fuente[clave])
					var actual := float(escenario.get(relacion, 0.0))
					var cumple := actual >= requerido
					detalles.append("%s: %.1f / %.1f %s" % [relacion.capitalize(), actual, requerido, "OK" if cumple else "NO"])
					if not cumple:
						fallos.append(relacion)
		for clave_etapa in ["etapa_minima","etapa_min","min_etapa","etapa_requerida"]:
			if fuente.has(clave_etapa) and (fuente[clave_etapa] is int or fuente[clave_etapa] is float):
				reconocidos += 1
				var requerido_etapa := int(fuente[clave_etapa])
				var cumple_etapa := int(escenario.get("etapa", 0)) >= requerido_etapa
				detalles.append("Etapa: %d / %d %s" % [int(escenario.get("etapa", 0)), requerido_etapa, "OK" if cumple_etapa else "NO"])
				if not cumple_etapa:
					fallos.append("etapa")
		for clave_dia in ["dia_minimo","dia_min","min_dia","dia_requerido"]:
			if fuente.has(clave_dia) and (fuente[clave_dia] is int or fuente[clave_dia] is float):
				reconocidos += 1
				var requerido_dia := int(fuente[clave_dia])
				var cumple_dia := int(escenario.get("dia", 1)) >= requerido_dia
				detalles.append("Día: %d / %d %s" % [int(escenario.get("dia", 1)), requerido_dia, "OK" if cumple_dia else "NO"])
				if not cumple_dia:
					fallos.append("día")
		for clave_anio in ["anio_minimo","anio_min","min_anio","anio_requerido"]:
			if fuente.has(clave_anio) and (fuente[clave_anio] is int or fuente[clave_anio] is float):
				reconocidos += 1
				var requerido_anio := int(fuente[clave_anio])
				var cumple_anio := int(escenario.get("anio", 1)) >= requerido_anio
				detalles.append("Año: %d / %d %s" % [int(escenario.get("anio", 1)), requerido_anio, "OK" if cumple_anio else "NO"])
				if not cumple_anio:
					fallos.append("año")
		for clave_hora in ["hora_minima","hora_min","min_hora","hora_requerida"]:
			if fuente.has(clave_hora) and (fuente[clave_hora] is int or fuente[clave_hora] is float):
				reconocidos += 1
				var requerida_hora := int(fuente[clave_hora])
				var cumple_hora := int(escenario.get("hora", 0)) >= requerida_hora
				detalles.append("Hora: %02d:00 / %02d:00 %s" % [int(escenario.get("hora", 0)), requerida_hora, "OK" if cumple_hora else "NO"])
				if not cumple_hora:
					fallos.append("hora")
		var mision_clave := str(fuente.get("mision_clave", fuente.get("mission_key", ""))).strip_edges()
		var mision_estado_requerido := str(fuente.get("mision_estado", fuente.get("mission_status", ""))).strip_edges().to_lower()
		if not mision_clave.is_empty() or not mision_estado_requerido.is_empty():
			reconocidos += 1
			var clave_coincide := mision_clave.is_empty() or mision_clave == str(escenario.get("mision_clave", ""))
			var estado_coincide := mision_estado_requerido.is_empty() or mision_estado_requerido == str(escenario.get("mision_estado", ""))
			var cumple_mision := clave_coincide and estado_coincide
			detalles.append("Misión: %s · %s %s" % [str(escenario.get("mision_clave", "sin clave")), str(escenario.get("mision_estado", "sin_aceptar")), "OK" if cumple_mision else "NO"])
			if not cumple_mision:
				fallos.append("misión")
	if reconocidos == 0:
		return {"estado":"No evaluable","detalles":["No hay requisitos estructurados compatibles con este simulador; revisa el texto original."]}
	if not fallos.is_empty():
		return {"estado":"No cumple","detalles":detalles}
	return {"estado":"Cumple","detalles":detalles}


func _mostrar_eventos_admin() -> void:
	_texto_narrativo("Eventos asociados: %d" % _eventos_admin.size(), true)
	if _eventos_admin.is_empty():
		_texto_narrativo("No hay acontecimientos registrados.")
		return
	for evento in _eventos_admin:
		_texto_narrativo(str(evento.get("titulo", evento.get("clave", "Evento"))), true)
		_texto_narrativo("Tipo: %s\nParticipantes: %s y %s\nRequisitos: %s" % [
			str(evento.get("tipo", "cotidiano")), str(evento.get("npc_a", "?")),
			str(evento.get("npc_b", "?")), str(evento.get("requisitos_texto", "Fecha y NPC disponibles."))
		])
		_texto_narrativo("Escenario actual: " + str(_evaluar_requisitos_narrativos(evento).get("estado", "No evaluado")))
		var lineas: Array = evento.get("lineas", []) if evento.get("lineas", []) is Array else []
		for linea_variant in lineas:
			if linea_variant is Dictionary:
				var linea := linea_variant as Dictionary
				_texto_narrativo(str(linea.get("npc", "")) + ": " + str(linea.get("texto", "")))
		var boton := Button.new()
		boton.text = "Simular evento"
		boton.disabled = not is_instance_valid(_dialogue_system) or lineas.is_empty()
		boton.pressed.connect(_simular_evento_admin.bind(evento))
		PIXEL_UI_THEME.apply(boton, false)
		_contenido_narrativo.add_child(boton)


func _simular_evento_admin(evento: Dictionary) -> void:
	if not bool(_es_admin.call()) or not is_instance_valid(_dialogue_system):
		return
	var lineas_preview: Array[Dictionary] = []
	for item in evento.get("lineas", []):
		if item is Dictionary:
			var linea := item as Dictionary
			lineas_preview.append({"hablante":str(linea.get("npc","")),"texto":str(linea.get("texto",""))})
	if lineas_preview.is_empty():
		return
	var datos := {"clave":"admin_preview_" + str(evento.get("clave","evento")),"lineas":lineas_preview}
	if _dialogue_system.abrir(datos, null, true):
		_estado.text = "Vista previa de evento: sin guardar progreso."