extends Node
class_name UIBaseScope

## Añade este componente como hijo de una zona para ocultar elementos del HUD
## mientras esa zona esté activa. Al salir, se restaura la base seleccionada.

@export var ocultar_eterium: bool = false
@export var ocultar_hora: bool = false
@export var ocultar_dinero: bool = false
@export var ocultar_vida: bool = false
@export var ocultar_dash: bool = false
@export var ocultar_marcadores: bool = false

var _perfil_local: Dictionary = {}


func _ready() -> void:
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
	call_deferred("_aplicar")


func _aplicar() -> void:
	if _perfil_local.is_empty():
		return
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("establecer_perfil_local"):
			interfaz.call("establecer_perfil_local", _perfil_local)


func _exit_tree() -> void:
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("restablecer_perfil_local"):
			interfaz.call("restablecer_perfil_local")
