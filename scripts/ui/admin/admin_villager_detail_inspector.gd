extends RefCounted
class_name AdminVillagerDetailInspector

## Presenta perfil, saldo, horario y controles sociales del aldeano.
## La persistencia de relaciones permanece en AdminInventory.

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")


static func renderizar(
	detalle: VBoxContainer,
	seleccion: Dictionary,
	npc: Creature,
	retrato_personaje: Texture2D,
	saldo_actual: int,
	perfil_economico: Dictionary,
	relationship_system: Node,
	boton_accion: Button,
	cantidad: SpinBox,
	crear_separador: Callable,
	nombres_dias: Callable,
	crear_inspector_narrativo: Callable,
	guardar_relacion: Callable
) -> Dictionary:
	var nombre := str(seleccion.get("nombre", "Personaje"))
	var personaje_id := str(seleccion.get("id", ""))
	var retrato := TextureRect.new()
	retrato.custom_minimum_size = Vector2(120, 120)
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	retrato.texture = retrato_personaje
	detalle.add_child(retrato)
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_size_override("font_size", 18)
	detalle.add_child(titulo)

	if bool(perfil_economico.get("patrimonio_familiar", false)):
		var fortuna := Label.new()
		fortuna.text = "Fortuna familiar: acceso prácticamente ilimitado"
		fortuna.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detalle.add_child(fortuna)
	var dinero := Label.new()
	dinero.text = "Dinero actual en esta partida: %s monedas" % str(maxi(0, saldo_actual))
	dinero.add_theme_font_size_override("font_size", 13)
	detalle.add_child(dinero)

	var estado_actual := Label.new()
	if is_instance_valid(npc):
		var actividad := str(npc.datos.get("actividad_actual", npc.get_meta("rutina_actual", "Sin actividad")))
		var ubicacion := str(npc.get_meta("rutina_ubicacion", seleccion.get("ubicacion_clave", "Sin ubicación")))
		estado_actual.text = "Ahora: %s\nLugar: %s" % [actividad.replace("_", " ").capitalize(), ubicacion.replace("_", " ").capitalize()]
	else:
		estado_actual.text = "Este personaje no está presente en la zona actual."
	estado_actual.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle.add_child(estado_actual)

	if is_instance_valid(boton_accion):
		boton_accion.text = "Teletransportarme hasta " + nombre
		boton_accion.disabled = not is_instance_valid(npc)
	if is_instance_valid(cantidad):
		cantidad.visible = false

	detalle.add_child(crear_separador.call("Horario semanal"))
	var rutinas_variant: Variant = seleccion.get("rutinas", [])
	var rutinas: Array = rutinas_variant if rutinas_variant is Array else []
	if rutinas.is_empty():
		var sin_horario := Label.new()
		sin_horario.text = "No tiene horarios configurados."
		detalle.add_child(sin_horario)
	else:
		for rutina_variant in rutinas:
			if not rutina_variant is Dictionary:
				continue
			var rutina := rutina_variant as Dictionary
			var dias: String = str(nombres_dias.call(rutina.get("dias_semana", [])))
			var actividad := str(rutina.get("actividad_clave", "Actividad")).replace("_", " ").capitalize()
			var ubicacion := str(rutina.get("ubicacion_clave", "Sin lugar")).replace("_", " ").capitalize()
			var horario := Label.new()
			horario.text = "%s · %s–%s\n%s · %s" % [
				dias,
				str(rutina.get("hora_inicio", "--:--")),
				str(rutina.get("hora_fin", "--:--")),
				actividad,
				ubicacion
			]
			horario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detalle.add_child(horario)
	var descanso := Label.new()
	descanso.text = "Día 5 · Descanso semanal"
	detalle.add_child(descanso)
	crear_inspector_narrativo.call(personaje_id)

	detalle.add_child(crear_separador.call("Relación con el jugador"))
	var campos_relacion: Dictionary = {}
	var boton_guardar: Button = null
	if not is_instance_valid(relationship_system) or not relationship_system.has_method("obtener_relacion"):
		var sin_sistema := Label.new()
		sin_sistema.text = "No se encontró el sistema de relaciones."
		detalle.add_child(sin_sistema)
		return {"campos": campos_relacion, "boton": boton_guardar}
	var relacion_variant: Variant = relationship_system.call("obtener_relacion", personaje_id)
	if not relacion_variant is Dictionary or (relacion_variant as Dictionary).is_empty():
		var sin_datos := Label.new()
		sin_datos.text = "Todavía no hay datos sociales disponibles para este personaje."
		detalle.add_child(sin_datos)
		return {"campos": campos_relacion, "boton": boton_guardar}
	var relacion := relacion_variant as Dictionary
	for clave in ["amistad", "confianza", "respeto", "afecto"]:
		var campo := SpinBox.new()
		campo.min_value = -100.0
		campo.max_value = 100.0
		campo.step = 0.5
		campo.value = float(relacion.get(clave, 0.0))
		campo.custom_minimum_size = Vector2(82, 26)
		campos_relacion[clave] = campo
		var fila := HBoxContainer.new()
		var etiqueta := Label.new()
		etiqueta.text = clave.capitalize()
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(etiqueta)
		fila.add_child(campo)
		detalle.add_child(fila)
	boton_guardar = Button.new()
	boton_guardar.text = "Guardar valores"
	boton_guardar.custom_minimum_size = Vector2(0, 26)
	boton_guardar.pressed.connect(guardar_relacion)
	PIXEL_UI_THEME.apply(boton_guardar, false)
	detalle.add_child(boton_guardar)
	return {"campos": campos_relacion, "boton": boton_guardar}
