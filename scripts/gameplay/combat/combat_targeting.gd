extends RefCounted
class_name CombatTargeting

## Consultas de combate. Nunca aplica daño.
## Recibe Variant para poder rechazar referencias Object ya liberadas antes
## de que el tipado de parámetros intente convertirlas a Node/Entity.

static func es_atacante_valido(atacante: Variant) -> bool:
	if not is_instance_valid(atacante) or not atacante is Entity:
		return false
	var entidad := atacante as Entity
	return (
		entidad.is_inside_tree()
		and not entidad.is_queued_for_deletion()
		and entidad.is_alive
		and entidad.is_in_group("damageable")
	)

static func es_objetivo_valido(
	atacante: Variant,
	objetivo: Variant
) -> bool:
	if not es_atacante_valido(atacante):
		return false
	if not is_instance_valid(objetivo) or not objetivo is Entity:
		return false
	var actor := atacante as Entity
	var entidad_objetivo := objetivo as Entity
	if entidad_objetivo == actor:
		return false
	if not entidad_objetivo.is_inside_tree() or entidad_objetivo.is_queued_for_deletion():
		return false
	if not entidad_objetivo.is_in_group("damageable"):
		return false
	if not entidad_objetivo.is_alive:
		return false
	return true
