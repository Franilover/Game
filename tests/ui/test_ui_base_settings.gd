extends Node

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")
const SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/menus/settings_panel.tscn")


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var modos := UI_BASE_SETTINGS.obtener_modos()
	if modos.size() != 3:
		_fallar("El catálogo debe exponer los tres modos de juego.")
		return
	for modo_info in modos:
		var modo := str(modo_info.get("id", ""))
		var opciones := UI_BASE_SETTINGS.obtener_bases(modo)
		if opciones.size() < 2:
			_fallar("El modo %s no ofrece Original e Información mínima." % modo)
			return
		var perfil_original := UI_BASE_SETTINGS.obtener_perfil(modo, UI_BASE_SETTINGS.BASE_ORIGINAL)
		var perfil_minimo := UI_BASE_SETTINGS.obtener_perfil(modo, UI_BASE_SETTINGS.BASE_MINIMA)
		if not bool(perfil_original.get("mostrar_eterium", false)) or bool(perfil_minimo.get("mostrar_eterium", true)):
			_fallar("Los perfiles Original/Mínima no conservan la visibilidad esperada de Eterium.")
			return
		if not UI_BASE_SETTINGS.establecer_base(modo, UI_BASE_SETTINGS.BASE_MINIMA):
			_fallar("No se pudo persistir la base para %s." % modo)
			return
		if UI_BASE_SETTINGS.obtener_base(modo) != UI_BASE_SETTINGS.BASE_MINIMA:
			_fallar("La base seleccionada no se recuperó desde ConfigFile para %s." % modo)
			return
		UI_BASE_SETTINGS.establecer_base(modo, UI_BASE_SETTINGS.BASE_ORIGINAL)
	var panel := SETTINGS_SCENE.instantiate() as Control
	if not is_instance_valid(panel):
		_fallar("No se pudo instanciar SettingsPanel.")
		return
	add_child(panel)
	await get_tree().process_frame
	if panel.find_child("UIBaseModeSelector", true, false) == null:
		_fallar("Falta el selector de modo en Configuración.")
		return
	if panel.find_child("UIBasePresetSelector", true, false) == null:
		_fallar("Falta el selector de diseño en Configuración.")
		return
	if panel.find_child("UIBasePreview", true, false) == null:
		_fallar("Falta la vista previa del HUD en Configuración.")
		return
	print("UIBaseSettingsContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String) -> void:
	push_error("UIBaseSettingsContract: FAIL: " + mensaje)
	get_tree().quit(1)
