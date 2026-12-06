extends Node

const UI_BASE_SETTINGS = preload("res://scripts/ui/base/ui_base_settings.gd")
const SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/menus/settings_panel.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud/hud.tscn")
const PREVIEW_SCRIPT: Script = preload("res://scripts/ui/base/ui_base_preview.gd")


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var modos := UI_BASE_SETTINGS.obtener_modos()
	if modos.size() != 4:
		_fallar("El catálogo debe exponer los cuatro modos de juego, incluido 3D Terror.")
		return
	for modo_info in modos:
		var modo := str(modo_info.get("id", ""))
		var opciones := UI_BASE_SETTINGS.obtener_bases(modo)
		if opciones.size() < 2:
			_fallar("El modo %s no ofrece Original e Información mínima." % modo)
			return
		var perfil_original := UI_BASE_SETTINGS.obtener_perfil(modo, UI_BASE_SETTINGS.BASE_ORIGINAL)
		var perfil_minimo := UI_BASE_SETTINGS.obtener_perfil(modo, UI_BASE_SETTINGS.BASE_MINIMA)
		if modo != UI_BASE_SETTINGS.MODO_3D_TERROR and not bool(perfil_original.get("mostrar_eterium", false)):
			_fallar("Los perfiles originales deben conservar Eterium fuera del modo 3D Terror.")
			return
		if bool(perfil_minimo.get("mostrar_eterium", true)):
			_fallar("La base mínima debe ocultar Eterium.")
			return
		if not UI_BASE_SETTINGS.establecer_base(modo, UI_BASE_SETTINGS.BASE_MINIMA):
			_fallar("No se pudo persistir la base para %s." % modo)
			return
		if UI_BASE_SETTINGS.obtener_base(modo) != UI_BASE_SETTINGS.BASE_MINIMA:
			_fallar("La base seleccionada no se recuperó desde ConfigFile para %s." % modo)
			return
		UI_BASE_SETTINGS.establecer_base(modo, UI_BASE_SETTINGS.BASE_ORIGINAL)
	var perfil_terror: Dictionary = UI_BASE_SETTINGS.obtener_perfil(UI_BASE_SETTINGS.MODO_3D_TERROR, UI_BASE_SETTINGS.BASE_ORIGINAL)
	if bool(perfil_terror.get("mostrar_eterium", true)) or not bool(perfil_terror.get("mostrar_stamina", false)) or bool(perfil_terror.get("mostrar_dash", true)) or bool(perfil_terror.get("mostrar_hora", true)) or not bool(perfil_terror.get("modo_terror", false)):
		_fallar("3D Terror debe ocultar Eterium, dash y hora, y mostrar energía.")
		return
	var modo_activo_anterior := UI_BASE_SETTINGS.obtener_modo_activo()
	if not UI_BASE_SETTINGS.establecer_modo_activo(UI_BASE_SETTINGS.MODO_3D_TERROR) or UI_BASE_SETTINGS.obtener_modo_activo() != UI_BASE_SETTINGS.MODO_3D_TERROR:
		_fallar("El modo 3D Terror debe poder activarse y persistirse.")
		return
	UI_BASE_SETTINGS.establecer_modo_activo(modo_activo_anterior)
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
	var hud := HUD_SCENE.instantiate() as Control
	if not is_instance_valid(hud):
		_fallar("No se pudo instanciar el HUD.")
		return
	var hud_correcto := true
	hud_correcto = _expect_node(hud, "HealthBar", true, "La barra visual de vida debe conservarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "EteriumBar", true, "La barra visual de Eterium debe conservarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "BottomLeft", false, "El contenedor antiguo de vida debe eliminarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "BottomRight", false, "El contenedor antiguo de Eterium debe eliminarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "HealthValue", false, "El indicador numérico antiguo de vida debe eliminarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "EteriumValue", false, "El indicador numérico antiguo de Eterium debe eliminarse.") and hud_correcto
	hud_correcto = _expect_node(hud, "EteriumIcon", false, "El icono antiguo de Eterium debe eliminarse.") and hud_correcto
	hud.free()
	if not hud_correcto:
		return
	var settings_code := FileAccess.get_file_as_string("res://scripts/ui/menus/settings_panel.gd")
	if not settings_code.contains("UI_BASE_SETTINGS.establecer_modo_activo(modo)") or not settings_code.contains("_aplicar_bases_ui_en_runtime()"):
		_fallar("Cambiar el modo desde Configuración debe activar y aplicar sus reglas al runtime.")
		return
	var preview := PREVIEW_SCRIPT.new() as Control
	if not is_instance_valid(preview):
		_fallar("No se pudo instanciar la previsualización.")
		return
	preview.configurar(UI_BASE_SETTINGS.MODO_2D_DIRECCIONES, UI_BASE_SETTINGS.BASE_ORIGINAL)
	preview.free()
	var dash_code := FileAccess.get_file_as_string("res://scripts/world/first_person/first_person_3d_hud.gd")
	if not dash_code.contains("dash_cooldown_restante") or not dash_code.contains("if restante <= 0.0001"):
		_fallar("La recarga debe mostrarse solo después de usar el dash y ocultarse al completarse.")
		return
	if not dash_code.contains("offset_top = 20.0") or not dash_code.contains("offset_bottom = 32.0"):
		_fallar("La barra de dash debe ocupar la franja superior fija.")
		return
	if dash_code.contains("_dash_label") or dash_code.contains("PRESET_BOTTOM_RIGHT"):
		_fallar("La barra de dash no debe seguir al sprite del jugador.")
		return
	var preview_code := FileAccess.get_file_as_string("res://scripts/ui/base/ui_base_preview.gd")
	if preview_code.contains("Rect2(248.0, 137.0, 54.0, 18.0)"):
		_fallar("La previsualización no debe mostrar el dash en la esquina inferior.")
		return
	for modo_ui in [UI_BASE_SETTINGS.MODO_2D_DIRECCIONES, UI_BASE_SETTINGS.MODO_2D_LATERAL, UI_BASE_SETTINGS.MODO_3D_NORMAL]:
		var perfil_ui: Dictionary = UI_BASE_SETTINGS.obtener_perfil(modo_ui, UI_BASE_SETTINGS.BASE_ORIGINAL)
		if bool(perfil_ui.get("mostrar_dinero", true)):
			_fallar("Las monedas deben estar ocultas en todos los modos de interfaz.")
			return
	var preview_sin_monedas := FileAccess.get_file_as_string("res://scripts/ui/base/ui_base_preview.gd")
	if preview_sin_monedas.contains('"D"') or preview_sin_monedas.contains("Rect2(18.0, 18.0, 28.0, 28.0)"):
		_fallar("La previsualización no debe mostrar la letra D ni el cuadro de acceso a Dones.")
		return
	if preview_sin_monedas.contains("mostrar_dinero") or preview_sin_monedas.contains("125"):
		_fallar("La previsualización no debe mostrar monedas.")
		return
	var terror_controller_code := FileAccess.get_file_as_string("res://scripts/world/first_person/first_person_3d_controller.gd")
	if not terror_controller_code.contains("Input.is_key_pressed(KEY_CTRL) and entrada.length_squared()") or not terror_controller_code.contains("gasto_energia_correr * delta") or not terror_controller_code.contains("recuperacion_energia * delta") or not terror_controller_code.contains("if not _modo_terror and Input.is_action_just_pressed(\"dash\")") or not terror_controller_code.contains("if _modo_terror or dash_cooldown_restante > 0.0"):
		_fallar("3D Terror debe correr con Ctrl, consumir y recuperar energía, y bloquear el dash.")
		return
	var terror_hud_code := FileAccess.get_file_as_string("res://scripts/world/first_person/first_person_3d_hud.gd")
	if not terror_hud_code.contains("EnergiaTerror") or not terror_hud_code.contains("_ui_modo_terror") or not terror_hud_code.contains("actualizar_energia"):
		_fallar("El HUD 3D Terror debe mostrar la barra fija de energía.")
		return
	if not hud_code.contains("modo = UI_BASE_SETTINGS.MODO_3D_TERROR") or not hud_code.contains("not escena_actual.is_ancestor_of(player)"):
		_fallar("El modo Terror debe prevalecer sobre overrides y limpiar el dash del jugador anterior al cambiar de escena.")
		return
	if not terror_hud_code.contains("not escena_actual.is_ancestor_of(_jugador)") or not terror_hud_code.contains("func _exit_tree()"):
		_fallar("El HUD 3D debe ocultar indicadores al abandonar su escena.")
		return
	var hud_code := FileAccess.get_file_as_string("res://scripts/ui/hud/hud.gd")
	if not hud_code.contains("const DONES_TEMPORALMENTE_DESACTIVADOS := true") or not hud_code.contains("codigo_dones in [KEY_1, KEY_2, KEY_3, KEY_R]"):
		_fallar("Los accesos de teclado a los dones deben quedar desactivados temporalmente.")
		return
	if not hud_code.contains("func _preparar_panel_garumis_vinculados() -> void:\n\tif DONES_TEMPORALMENTE_DESACTIVADOS"):
		_fallar("El acceso de Dones en la esquina debe permanecer oculto.")
		return
	var inventory_code := FileAccess.get_file_as_string("res://scripts/ui/inventory/inventory.gd")
	if not inventory_code.contains("const DONES_TEMPORALMENTE_DESACTIVADOS := true") or not inventory_code.contains("func _crear_selector_dones_inventario() -> void:\n\tif DONES_TEMPORALMENTE_DESACTIVADOS"):
		_fallar("El selector de Dones del inventario debe quedar desactivado.")
		return
	print("UIBaseSettingsContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String) -> void:
	push_error("UIBaseSettingsContract: FAIL: " + mensaje)
	get_tree().quit(1)


func _expect_node(raiz: Node, nombre: String, esperado: bool, mensaje: String) -> bool:
	var encontrado := raiz.find_child(nombre, true, false) != null
	if encontrado != esperado:
		_fallar(mensaje)
		return false
	return true
