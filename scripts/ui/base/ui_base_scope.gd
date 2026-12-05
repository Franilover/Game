extends Node
class_name UIBaseScope

## Añade este componente como hijo de una zona para ocultar información del HUD
## mientras esa zona esté activa. Al ocultarse o salir, restaura la base elegida.

@export var ocultar_eterium: bool = false
@export var ocultar_hora: bool = false
@export var ocultar_dinero: bool = false
@export var ocultar_vida: bool = false
@export var ocultar_dash: bool = false
@export var ocultar_marcadores: bool = false

var _perfil_local: Dictionary = {}
var _aplicado: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ocultar_eterium:
		_perfil_local["mostrar_eterium"] = false
	if ocultar_hora:
		_perfil_local["mostrar_hora"] = false
	if ocultar_dinero:
		_perfil_local["mostrar_dinero"] = false
	if ocultar_vida:
		_perfil_local["mostrar_vida"] = false
	if ocultar_dash:
		_perfil_local["mostrar_dash"] = false
	if ocultar_marcadores:
		_perfil_local["mostrar_marcadores"] = false
	call_deferred("_actualizar_estado")


func _process(_delta: float) -> void:
	_actualizar_estado()


func _actualizar_estado() -> void:
	if _perfil_local.is_empty():
		return
	var activa := _zona_visible_en_jerarquia()
	if activa and not _aplicado:
		_aplicar()
	elif not activa and _aplicado:
		_restaurar()


func _zona_visible_en_jerarquia() -> bool:
	var actual := get_parent()
	while is_instance_valid(actual):
		if actual is CanvasItem and not (actual as CanvasItem).is_visible_in_tree():
			return false
		actual = actual.get_parent()
	return true


func _aplicar() -> void:
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("establecer_perfil_local"):
			interfaz.call("establecer_perfil_local", _perfil_local)
	_aplicado = true


func _restaurar() -> void:
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("restablecer_perfil_local"):
			interfaz.call("restablecer_perfil_local")
	_aplicado = false


func _exit_tree() -> void:
	if _aplicado:
		_restaurar()
