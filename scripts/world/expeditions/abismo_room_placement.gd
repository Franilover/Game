@tool
class_name AbismoRoomPlacement
extends Resource

const VALID_ROOM_TYPES: Array[String] = [
	"entrada",
	"combate",
	"emboscada",
	"nido",
	"trampa",
	"mecanismo",
	"sello",
	"altar",
	"tesoro",
	"reliquia",
	"descanso",
	"comerciante",
	"anomalia",
	"jefe",
	"extraccion",
]

@export_group("Identidad")
@export var room_id: StringName = &""
@export_enum(
	"entrada",
	"combate",
	"emboscada",
	"nido",
	"trampa",
	"mecanismo",
	"sello",
	"altar",
	"tesoro",
	"reliquia",
	"descanso",
	"comerciante",
	"anomalia",
	"jefe",
	"extraccion"
)
var room_type: String = "combate"

@export_group("Geometría")
@export var position: Vector2 = Vector2.ZERO
@export var half_size: Vector2 = Vector2(224.0, 160.0)

@export_group("Composición")
@export var module: String = ""
@export_range(0, 3, 1) var module_rotation: int = 0
@export var connections: PackedStringArray = PackedStringArray()


func is_valid() -> bool:
	return (
		not room_id.is_empty()
		and VALID_ROOM_TYPES.has(room_type)
		and half_size.x > 0.0
		and half_size.y > 0.0
		and module_rotation >= 0
		and module_rotation <= 3
	)
