extends RefCounted
class_name PlayerMovementController

## Reglas de locomoción del jugador.
## No conoce input, física, acciones especiales, UI ni nodos.

enum State {
	IDLE,
	WALK,
	RUN
}

var state: State = State.IDLE
var facing: Vector2 = Vector2.DOWN


func calcular_direccion(input_direction: Vector2) -> Vector2:
	if input_direction.length_squared() <= 0.01:
		return Vector2.ZERO
	# Input.get_vector y la intención de red ya entregan vectores acotados.
	# limit_length conserva la intensidad analógica sin permitir magnitudes > 1.
	return input_direction.limit_length(1.0)


## Política común de velocidad para caminar, correr y sprint de Eterium.
## No consume recursos ni decide si el sprint puede activarse.
func calcular_multiplicador_velocidad(
	multiplicador_carrera: float,
	corriendo: bool,
	sprint_eterium: bool,
	multiplicador_eterium: float
) -> float:
	if sprint_eterium:
		return multiplicador_carrera * multiplicador_eterium
	if corriendo:
		return multiplicador_carrera
	return 1.0


func calcular_velocidad(
	direction: Vector2,
	move_speed: float,
	speed_multiplier: float
) -> Vector2:
	return direction * maxf(move_speed, 0.0) * maxf(speed_multiplier, 0.0)


## Suaviza la respuesta del movimiento 2D sin alterar el objetivo ni la entrada analógica.
## La misma regla sirve para acelerar y frenar; el llamador elige la intensidad.
static func calcular_velocidad_progresiva(
	velocidad_actual: Vector2,
	velocidad_objetivo: Vector2,
	aceleracion: float,
	delta: float
) -> Vector2:
	return velocidad_actual.move_toward(
		velocidad_objetivo,
		maxf(aceleracion, 0.0) * maxf(delta, 0.0)
	)


func actualizar_facing(direction: Vector2) -> bool:
	if direction.length_squared() <= 0.01:
		return false

	var nuevo := direction.normalized()
	if nuevo.is_equal_approx(facing):
		return false

	facing = nuevo
	return true


func determinar_estado(
	direction: Vector2,
	corriendo: bool
) -> State:
	if direction.length_squared() <= 0.01:
		return State.IDLE
	if corriendo:
		return State.RUN
	return State.WALK


func actualizar(
	input_direction: Vector2,
	move_speed: float,
	speed_multiplier: float,
	corriendo: bool
) -> Vector2:
	var direction := calcular_direccion(input_direction)
	actualizar_facing(direction)
	state = determinar_estado(direction, corriendo)
	return calcular_velocidad(direction, move_speed, speed_multiplier)


func reiniciar() -> void:
	state = State.IDLE
	facing = Vector2.DOWN
