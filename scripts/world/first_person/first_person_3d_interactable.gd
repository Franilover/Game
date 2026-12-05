extends Area3D
class_name FirstPerson3DInteractable

## Punto de interacción reutilizable para objetos y pistas de expediciones 3D.
## El descubrimiento vive en la instancia de escena; no escribe datos canónicos.

signal activado(objeto: Node, jugador: Node)

@export var titulo: String = "Hallazgo"
@export_multiline var descripcion: String = "Hay algo que merece una observación más detenida."
@export var una_sola_vez: bool = true

var _descubierto: bool = false


func _ready() -> void:
	add_to_group("interactuable_3d")


func interactuar_3d(jugador: Node) -> bool:
	if una_sola_vez and _descubierto:
		return false
	_descubierto = true
	Events.notification_pushed.emit("%s · %s" % [titulo, descripcion])
	activado.emit(self, jugador)
	return true
