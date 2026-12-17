extends Node
class_name UIBaseScope

## Añade este componente como hijo de una zona para ocultar información del HUD
## mientras esa zona esté activa. Los scopes se combinan: ocultar en cualquiera
## de las zonas activas prevalece sobre mostrar en el perfil base.

@export var ocultar_eterium: bool = false
@export var ocultar_hora: bool = false
@export var ocultar_dinero: bool = false
@export var ocultar_vida: bool = false
@export var ocultar_dash: bool = false
@export var ocultar_marcadores: bool = false

var _perfil_local: Dictionary = {}
var _aplicado: bool = false
var _ancestros_visibilidad: Array[CanvasItem] = []
var _callback_visibilidad: Callable


func _ready() -> void:
	_perfil_local = _construir_perfil_local()
	if _perfil_local.is_empty():
		return
	_callback_visibilidad = Callable(self, "_al_cambiar_visibilidad_ancestro")
	var arbol := get_tree()
	if not arbol.node_added.is_connected(_al_agregar_nodo):
		arbol.node_added.connect(_al_agregar_nodo)
	_reconectar_ancestros_visibilidad()
	call_deferred("_actualizar_estado")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED or what == NOTIFICATION_UNPARENTED:
		if is_inside_tree() and not _callback_visibilidad.is_null():
			call_deferred("_reconectar_ancestros_visibilidad")
			call_deferred("_actualizar_estado")


func _construir_perfil_local() -> Dictionary:
	var perfil: Dictionary = {}
	if ocultar_eterium:
		perfil["mostrar_eterium"] = false
	if ocultar_hora:
		perfil["mostrar_hora"] = false
	if ocultar_dinero:
		perfil["mostrar_dinero"] = false
	if ocultar_vida:
		perfil["mostrar_vida"] = false
	if ocultar_dash:
		perfil["mostrar_dash"] = false
	if ocultar_marcadores:
		perfil["mostrar_marcadores"] = false
	return perfil


func _reconectar_ancestros_visibilidad() -> void:
	for ancestro in _ancestros_visibilidad:
		if is_instance_valid(ancestro) and ancestro.visibility_changed.is_connected(_callback_visibilidad):
			ancestro.visibility_changed.disconnect(_callback_visibilidad)
	_ancestros_visibilidad.clear()
	var actual := get_parent()
	while is_instance_valid(actual):
		if actual is CanvasItem:
			var item := actual as CanvasItem
			if not item.visibility_changed.is_connected(_callback_visibilidad):
				item.visibility_changed.connect(_callback_visibilidad)
			_ancestros_visibilidad.append(item)
		actual = actual.get_parent()


func _al_cambiar_visibilidad_ancestro() -> void:
	_actualizar_estado()


func _actualizar_estado() -> void:
	if _perfil_local.is_empty() or not is_inside_tree():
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
	var id_scope := get_instance_id()
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		_registrar_en_interfaz(interfaz, id_scope)
	_aplicado = true


func _registrar_en_interfaz(interfaz: Node, id_scope: int) -> void:
	if is_instance_valid(interfaz) and interfaz.has_method("registrar_perfil_local"):
		interfaz.call("registrar_perfil_local", id_scope, _perfil_local)


func _al_agregar_nodo(nodo: Node) -> void:
	if _aplicado and is_instance_valid(nodo):
		call_deferred("_registrar_en_nodo_si_corresponde", nodo)


func _registrar_en_nodo_si_corresponde(nodo: Node) -> void:
	if not _aplicado or not is_instance_valid(nodo):
		return
	if nodo.is_in_group("ui_base_runtime"):
		_registrar_en_interfaz(nodo, get_instance_id())


func _restaurar() -> void:
	var id_scope := get_instance_id()
	for interfaz in get_tree().get_nodes_in_group("ui_base_runtime"):
		if is_instance_valid(interfaz) and interfaz.has_method("quitar_perfil_local"):
			interfaz.call("quitar_perfil_local", id_scope)
	_aplicado = false


func _exit_tree() -> void:
	if _aplicado:
		_restaurar()
	if is_instance_valid(get_tree()) and get_tree().node_added.is_connected(_al_agregar_nodo):
		get_tree().node_added.disconnect(_al_agregar_nodo)
	for ancestro in _ancestros_visibilidad:
		if is_instance_valid(ancestro) and ancestro.visibility_changed.is_connected(_callback_visibilidad):
			ancestro.visibility_changed.disconnect(_callback_visibilidad)
	_ancestros_visibilidad.clear()
