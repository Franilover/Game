extends Node

class FakeUIRuntime:
	extends Node
	var perfiles: Dictionary = {}

	func registrar_perfil_local(id_scope: int, perfil: Dictionary) -> void:
		perfiles[id_scope] = perfil.duplicate(true)

	func quitar_perfil_local(id_scope: int) -> void:
		perfiles.erase(id_scope)

	func obtener_perfil_compuesto() -> Dictionary:
		var combinado: Dictionary = {}
		for perfil in perfiles.values():
			for clave in perfil:
				if not bool(perfil[clave]):
					combinado[clave] = false
		return combinado


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var runtime := FakeUIRuntime.new()
	runtime.add_to_group("ui_base_runtime")
	add_child(runtime)

	var zona_a := Node2D.new()
	add_child(zona_a)
	var scope_a := UIBaseScope.new()
	scope_a.ocultar_eterium = true
	zona_a.add_child(scope_a)

	var zona_b := Node2D.new()
	add_child(zona_b)
	var scope_b := UIBaseScope.new()
	scope_b.ocultar_eterium = true
	scope_b.ocultar_hora = true
	zona_b.add_child(scope_b)
	await get_tree().process_frame

	if runtime.perfiles.size() != 2:
		_fallar("Dos scopes activos deben registrarse por separado en el HUD.")
		return
	var combinado := runtime.obtener_perfil_compuesto()
	if bool(combinado.get("mostrar_eterium", true)) or bool(combinado.get("mostrar_hora", true)):
		_fallar("Los perfiles activos deben combinar sus restricciones.")
		return

	zona_a.visible = false
	await get_tree().process_frame
	if runtime.perfiles.size() != 1 or not bool(runtime.obtener_perfil_compuesto().get("mostrar_hora", true)):
		_fallar("Ocultar una zona debe retirar solo su propio perfil.")
		return
	if bool(runtime.obtener_perfil_compuesto().get("mostrar_eterium", true)):
		_fallar("La segunda zona debe conservar su restricción de Eterium.")
		return

	zona_b.visible = false
	await get_tree().process_frame
	if not runtime.perfiles.is_empty():
		_fallar("Al ocultar la última zona deben retirarse todos los perfiles.")
		return

	zona_a.visible = true
	await get_tree().process_frame
	var runtime_dinamico := FakeUIRuntime.new()
	runtime_dinamico.add_to_group("ui_base_runtime")
	add_child(runtime_dinamico)
	await get_tree().process_frame
	if runtime_dinamico.perfiles.size() != 1:
		_fallar("Un HUD añadido después debe recibir los scopes que ya están activos.")
		return

	zona_a.queue_free()
	await get_tree().process_frame
	if not runtime.perfiles.is_empty() or not runtime_dinamico.perfiles.is_empty():
		_fallar("Al salir una zona del árbol deben retirarse sus perfiles de todos los HUD.")
		return

	print("UIBaseScopeCompositionContract: PASS")
	get_tree().quit(0)


func _fallar(mensaje: String) -> void:
	push_error("UIBaseScopeCompositionContract: FAIL: " + mensaje)
	get_tree().quit(1)
