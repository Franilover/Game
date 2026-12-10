extends RefCounted
class_name PlayerState

## Estado persistible del jugador.
## No contiene nodos ni reglas de presentación.

var health: int = 100
var mana: int = 100
var stamina: float = 100.0
var position: Vector2 = Vector2.ZERO
var position_valida: bool = false
var tile: Vector2i = Vector2i.ZERO
var tile_valido: bool = false
var facing: Vector2 = Vector2.DOWN

## Afiliaciones del jugador. Cada registro conserva institución, función,
## rango, estado de postulación y progreso sin depender de nodos/UI.
var afiliaciones: Array[Dictionary] = []

func to_dictionary() -> Dictionary:
	return {
		"health": health,
		"mana": mana,
		"stamina": stamina,
		"position_valid": position_valida,
		"position": {"x": position.x, "y": position.y},
		"tile_valid": tile_valido,
		"tile": {"x": tile.x, "y": tile.y},
		"facing": {"x": facing.x, "y": facing.y},
		"afiliaciones": afiliaciones.duplicate(true)
	}

func from_dictionary(data: Dictionary) -> void:
	health = int(data.get("health", 100))
	mana = int(data.get("mana", 100))
	var stamina_guardada := float(data.get("stamina", 3.0))
	# Compatibilidad con partidas antiguas que guardaban stamina en escala 0..100.
	if stamina_guardada > 3.0:
		stamina = clampf(stamina_guardada / 100.0 * 3.0, 0.0, 3.0)
	else:
		stamina = clampf(stamina_guardada, 0.0, 3.0)
	var afiliaciones_variant: Variant = data.get("afiliaciones", [])
	afiliaciones.clear()
	if afiliaciones_variant is Array:
		for afiliacion_variant in afiliaciones_variant as Array:
			if not afiliacion_variant is Dictionary:
				continue
			var afiliacion := (afiliacion_variant as Dictionary).duplicate(true)
			var institucion_id := str(afiliacion.get("institucion_id", "")).strip_edges()
			if institucion_id.is_empty():
				continue
			if _buscar_indice_afiliacion(institucion_id) >= 0:
				continue
			var estado := str(afiliacion.get("estado", "postulacion")).strip_edges().to_lower()
			if estado not in ["postulacion", "miembro", "suspendida"]:
				continue
			afiliacion["estado"] = estado
			afiliacion["progreso"] = maxi(int(afiliacion.get("progreso", 0)), 0)
			afiliaciones.append(afiliacion)
	if not afiliaciones.is_empty():
		var principal_encontrada := false
		for i in range(afiliaciones.size()):
			var registro := afiliaciones[i].duplicate(true)
			var es_principal := bool(registro.get("es_principal", false)) and not principal_encontrada
			registro["es_principal"] = es_principal
			if es_principal:
				principal_encontrada = true
			afiliaciones[i] = registro
		if not principal_encontrada:
			var primera := afiliaciones[0].duplicate(true)
			primera["es_principal"] = true
			afiliaciones[0] = primera

	position_valida = bool(data.get("position_valid", false))
	tile_valido = bool(data.get("tile_valid", false))

	var position_data: Variant = data.get("position", {})
	if position_data is Dictionary:
		position = Vector2(
			float((position_data as Dictionary).get("x", 0.0)),
			float((position_data as Dictionary).get("y", 0.0))
		)

	var tile_data: Variant = data.get("tile", {})
	if tile_data is Dictionary:
		tile = Vector2i(
			int((tile_data as Dictionary).get("x", 0)),
			int((tile_data as Dictionary).get("y", 0))
		)

	var facing_data: Variant = data.get("facing", {})
	if facing_data is Dictionary:
		facing = Vector2(
			float((facing_data as Dictionary).get("x", 0.0)),
			float((facing_data as Dictionary).get("y", 1.0))
		)

## Limita las reservas a las capacidades runtime.
## En fisiología compartida conserva la menor reserva para no conceder
## salud o Eterium extra cuando un save antiguo/corrupto contiene valores distintos.
func normalizar_reservas_vitales(
	max_health: int,
	max_mana: int,
	vida_eterium_compartidos: bool
) -> Dictionary:
	var vida_segura := clampi(health, 0, maxi(max_health, 0))
	var mana_seguro := clampi(mana, 0, maxi(max_mana, 0))
	if vida_eterium_compartidos:
		var reserva_compartida := mini(vida_segura, mana_seguro)
		vida_segura = reserva_compartida
		mana_seguro = reserva_compartida
	return {"health": vida_segura, "mana": mana_seguro}

func _buscar_indice_afiliacion(institucion_id: String) -> int:
	var id := institucion_id.strip_edges()
	if id.is_empty():
		return -1
	for i in range(afiliaciones.size()):
		if str(afiliaciones[i].get("institucion_id", "")) == id:
			return i
	return -1


func obtener_afiliaciones() -> Array[Dictionary]:
	return afiliaciones.duplicate(true)


func obtener_afiliacion(institucion_id: String) -> Dictionary:
	var indice := _buscar_indice_afiliacion(institucion_id)
	if indice < 0:
		return {}
	return afiliaciones[indice].duplicate(true)


func registrar_postulacion(
	institucion_id: String,
	rol_id: String,
	fecha: String = "",
	institucion_nombre: String = "",
	rol_nombre: String = ""
) -> bool:
	var id := institucion_id.strip_edges()
	var funcion_id := rol_id.strip_edges()
	if id.is_empty() or funcion_id.is_empty() or _buscar_indice_afiliacion(id) >= 0:
		return false
	afiliaciones.append({
		"institucion_id": id,
		"institucion_nombre": institucion_nombre.strip_edges(),
		"rol_id": funcion_id,
		"rol_nombre": rol_nombre.strip_edges(),
		"rango_id": "",
		"estado": "postulacion",
		"progreso": 0,
		"fecha_postulacion": fecha,
		"es_principal": afiliaciones.is_empty()
	})
	return true


func resolver_postulacion(
	institucion_id: String,
	aceptada: bool,
	rango_inicial_id: String = ""
) -> bool:
	var indice := _buscar_indice_afiliacion(institucion_id)
	if indice < 0 or str(afiliaciones[indice].get("estado", "")) != "postulacion":
		return false
	if not aceptada:
		var era_principal := bool(afiliaciones[indice].get("es_principal", false))
		afiliaciones.remove_at(indice)
		if era_principal:
			_normalizar_afiliacion_principal()
		return true
	var afiliacion := afiliaciones[indice].duplicate(true)
	afiliacion["estado"] = "miembro"
	afiliacion["rango_id"] = rango_inicial_id.strip_edges()
	afiliacion["fecha_ingreso"] = Time.get_datetime_string_from_system(true)
	afiliaciones[indice] = afiliacion
	return true


func actualizar_progreso_afiliacion(
	institucion_id: String,
	cantidad: int
) -> bool:
	var indice := _buscar_indice_afiliacion(institucion_id)
	if indice < 0 or str(afiliaciones[indice].get("estado", "")) != "miembro":
		return false
	var afiliacion := afiliaciones[indice].duplicate(true)
	afiliacion["progreso"] = maxi(int(afiliacion.get("progreso", 0)) + cantidad, 0)
	afiliaciones[indice] = afiliacion
	return true


func establecer_afiliacion_principal(institucion_id: String) -> bool:
	var indice_principal := _buscar_indice_afiliacion(institucion_id)
	if indice_principal < 0 or str(afiliaciones[indice_principal].get("estado", "")) != "miembro":
		return false
	for i in range(afiliaciones.size()):
		var registro := afiliaciones[i].duplicate(true)
		registro["es_principal"] = i == indice_principal
		afiliaciones[i] = registro
	return true


func actualizar_rango_afiliacion(institucion_id: String, rango_id: String, rango_nombre: String = "") -> bool:
	var indice := _buscar_indice_afiliacion(institucion_id)
	if indice < 0 or str(afiliaciones[indice].get("estado", "")) != "miembro":
		return false
	var registro := afiliaciones[indice].duplicate(true)
	registro["rango_id"] = rango_id.strip_edges()
	registro["rango_nombre"] = rango_nombre.strip_edges()
	afiliaciones[indice] = registro
	return true


func abandonar_afiliacion(institucion_id: String) -> bool:
	var indice := _buscar_indice_afiliacion(institucion_id)
	if indice < 0:
		return false
	var era_principal := bool(afiliaciones[indice].get("es_principal", false))
	afiliaciones.remove_at(indice)
	if era_principal:
		_normalizar_afiliacion_principal()
	return true


func _normalizar_afiliacion_principal() -> void:
	if afiliaciones.is_empty():
		return
	var indice_elegido := -1
	for i in range(afiliaciones.size()):
		if bool(afiliaciones[i].get("es_principal", false)):
			indice_elegido = i
			break
	if indice_elegido < 0:
		for i in range(afiliaciones.size()):
			if str(afiliaciones[i].get("estado", "")) == "miembro":
				indice_elegido = i
				break
	if indice_elegido < 0:
		indice_elegido = 0
	for i in range(afiliaciones.size()):
		var registro := afiliaciones[i].duplicate(true)
		registro["es_principal"] = i == indice_elegido
		afiliaciones[i] = registro

