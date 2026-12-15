extends Node2D
class_name AbismoExpedition

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")

var _detalle: Label


func _enter_tree() -> void:
	# ZoneManager prepara la semilla de esta incursión antes de añadir la escena.
	var estado: Variant = GameState.world_state.flags.get("expedicion_abismo_estado", {})
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	if estado is Dictionary and is_instance_valid(generador):
		var semilla := int((estado as Dictionary).get("semilla", 0))
		if semilla != 0:
			generador.map_seed = semilla
			generador.usar_semilla_fija = true


func _ready() -> void:
	var capa := CanvasLayer.new()
	capa.name = "AbismoExpeditionUI"
	capa.layer = 30
	add_child(capa)

	var panel := PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.custom_minimum_size = Vector2(260.0, 0.0)
	panel.set_meta("ui_background_role", "floating")
	PIXEL_UI_THEME.apply(panel, false)
	capa.add_child(panel)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	panel.add_child(columna)

	var titulo := Label.new()
	titulo.text = "EXPEDICIÓN AL ABISMO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 16)
	columna.add_child(titulo)

	_detalle = Label.new()
	_detalle.text = "Preparando la incursión..."
	_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(_detalle)

	var salir := Button.new()
	salir.text = "Retirarse"
	salir.custom_minimum_size = Vector2(0.0, 34.0)
	salir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PIXEL_UI_THEME.apply(salir, false)
	salir.pressed.connect(_solicitar_retirada)
	columna.add_child(salir)
	call_deferred("_actualizar_diagnostico")


func _actualizar_diagnostico() -> void:
	var generador := get_node_or_null("WorldGenerator") as WorldGenerator
	var semilla := generador.map_seed if is_instance_valid(generador) else 0
	_detalle.text = "Primera incursión\nSemilla: %d\nTerreno procedural del dominio Abismo." % semilla


func _solicitar_retirada() -> void:
	var gestor := get_tree().get_first_node_in_group("zone_manager")
	if is_instance_valid(gestor) and gestor.has_method("salir_expedicion_abismo"):
		gestor.call("salir_expedicion_abismo")
	else:
		Events.notification_pushed.emit("No se pudo regresar desde el Abismo.")
