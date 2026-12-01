extends RefCounted
class_name PlayerInputController

## Adapta las acciones configuradas en InputMap a una intención de gameplay.
## No mueve al jugador ni decide si una acción puede ejecutarse.


func capturar() -> Dictionary:
	return {
		"jump_just_pressed": Input.is_action_just_pressed("jump"),
		"dash_just_pressed": Input.is_action_just_pressed("dash"),
		"run_pressed": Input.is_action_pressed("run"),
		"direction": Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		),
		"eterium_sprint_pressed": Input.is_action_pressed("eterium_sprint")
	}


func es_combinacion_viaje(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var tecla := event as InputEventKey
	var es_m := tecla.keycode == KEY_M or tecla.physical_keycode == KEY_M
	return tecla.pressed and not tecla.echo and es_m and tecla.ctrl_pressed
