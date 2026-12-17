extends Node

const Rules = preload("res://scripts/world/npc/npc_schedule_invasion_rules.gd")


func _ready() -> void:
	var errores: Array[String] = []
	_comprobar_prioridad_de_refugios(errores)
	_comprobar_distancia_del_castillo(errores)
	_comprobar_unicidad_y_posiciones_invalidas(errores)

	if errores.is_empty():
		print("NPCScheduleInvasionRules: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("NPCScheduleInvasionRules: FAIL: " + error)
	get_tree().quit(1)


func _claves(candidatos: Array[Dictionary]) -> Array[String]:
	var resultado: Array[String] = []
	for candidato in candidatos:
		resultado.append(str(candidato.get("clave", "")))
	return resultado


func _comprobar_prioridad_de_refugios(errores: Array[String]) -> void:
	var candidatos: Array[Dictionary] = [
		{"clave": "plaza", "tipo": "publico", "posicion": Vector2(10, 0), "seguro": true},
		{"clave": "tienda_lejana", "tipo": "comercio", "posicion": Vector2(100, 0), "seguro": true},
		{"clave": "castillo_norte", "tipo": "castillo", "posicion": Vector2(300, 0), "seguro": true},
		{"clave": "hogar_mara", "tipo": "hogar", "posicion": Vector2(400, 0), "seguro": true},
		{"clave": "tienda_sur", "tipo": "tienda", "posicion": Vector2(50, 0), "seguro": true},
		{"clave": "refugio_oeste", "tipo": "publico", "posicion": Vector2(20, 0), "seguro": true}
	]
	var resultado := Rules.ordenar_refugios(Vector2.ZERO, candidatos, "hogar_mara")
	var esperado: Array[String] = [
		"castillo_norte", "hogar_mara", "tienda_sur",
		"plaza", "refugio_oeste", "tienda_lejana"
	]
	if _claves(resultado) != esperado:
		errores.append("El orden debe conservar castillo, hogar, comercio cercano y el resto por distancia.")


func _comprobar_distancia_del_castillo(errores: Array[String]) -> void:
	var candidatos: Array[Dictionary] = [
		{"clave": "castillo_cerca", "tipo": "castillo", "posicion": Vector2(200, 0)},
		{"clave": "castillo_lejos", "tipo": "castillo", "posicion": Vector2(500, 0)},
		{"clave": "hogar", "tipo": "hogar", "posicion": Vector2(700, 0)}
	]
	var resultado := Rules.ordenar_refugios(Vector2.ZERO, candidatos, "hogar", 250.0)
	if resultado.is_empty() or str(resultado[0].get("clave", "")) != "castillo_cerca":
		errores.append("El castillo sólo debe priorizarse dentro de su radio.")
	if resultado.size() < 2 or str(resultado[1].get("clave", "")) != "hogar":
		errores.append("Un castillo fuera del radio no debe adelantar al hogar.")


func _comprobar_unicidad_y_posiciones_invalidas(errores: Array[String]) -> void:
	var candidatos: Array[Dictionary] = [
		{"clave": "hogar", "tipo": "hogar", "posicion": Vector2(10, 0)},
		{"clave": "hogar", "tipo": "castillo", "posicion": Vector2(20, 0)},
		{"clave": "castillo_invalido", "tipo": "castillo", "posicion": "sin_coordenadas"},
		{"clave": "refugio", "tipo": "publico", "posicion": Vector2(30, 0)}
	]
	var resultado := Rules.ordenar_refugios(Vector2.ZERO, candidatos, "hogar")
	var claves := _claves(resultado)
	if claves.count("hogar") != 1:
		errores.append("Un destino repetido debe aparecer una sola vez.")
	if claves.has("castillo_invalido"):
		errores.append("Un castillo sin coordenadas válidas no debe entrar en el orden prioritario.")
