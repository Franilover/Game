extends Node

const ExteriorAmbienceScript = preload("res://scripts/world/kingdoms/torres_exterior_ambience.gd")


class FakeWorldAtmosphere extends Node:
	func obtener_tiempo() -> Dictionary:
		return {
			"calendario_cargado": true,
			"horas_por_dia": 24.0,
			"hora_del_dia": 23.0
		}


class FakeClimateSystem extends Node:
	func obtener_estado() -> Dictionary:
		return {"clima": {"precipitacion": 1.0}}


func _ready() -> void:
	var errores: Array[String] = []
	var atmosfera := FakeWorldAtmosphere.new()
	atmosfera.name = "WorldAtmosphere"
	add_child(atmosfera)
	var clima := FakeClimateSystem.new()
	clima.name = "ClimateSystem"
	add_child(clima)

	var torres := Node2D.new()
	torres.name = "TorresStub"
	add_child(torres)

	var nombres_faroles: Array[String] = [
		"Sprite_poste_oeste",
		"Sprite_poste_OesteCentroNorte",
		"Sprite_poste_OesteCentro",
		"Sprite_poste_OesteCentroSur",
		"Sprite_poste_OesteSur",
		"Sprite_poste_este",
		"Sprite_poste_EsteCentroNorte",
		"Sprite_poste_EsteCentro",
		"Sprite_poste_EsteCentroSur",
		"Sprite_poste_EsteSur",
		"Sprite_poste_AccesoNorte",
		"Sprite_poste_AccesoSur"
	]
	for nombre in nombres_faroles:
		var poste := Sprite2D.new()
		poste.name = nombre
		torres.add_child(poste)

	var casa := Sprite2D.new()
	casa.name = "CasaTest"
	torres.add_child(casa)

	var ambiente := ExteriorAmbienceScript.new() as Node
	ambiente.name = "TorresExteriorAmbience"
	torres.add_child(ambiente)
	ambiente.call("configurar", torres, {"casa_test": "CasaTest"})
	ambiente.call("inicializar")

	var luz_farol := torres.get_node_or_null("LuzFarolOesteNorte") as PointLight2D
	if not is_instance_valid(luz_farol):
		errores.append("La inicialización debe crear una luz para cada farol registrado.")
	elif not luz_farol.enabled:
		errores.append("Los faroles deben encenderse durante la noche según WorldAtmosphere.")

	var ventanas: Array = ambiente.get("_ventanas_hogares")
	if ventanas.size() != 2:
		errores.append("Cada hogar debe recibir sus dos ventanas iluminables.")
	var charcos: Array = ambiente.get("_charcos_torres")
	if charcos.size() != 8:
		errores.append("Torres debe conservar los ocho puntos ambientales de charcos.")

	ambiente.call("actualizar_proceso", 0.20, null, false, "", null)
	var nivel_charcos := float(ambiente.get("_nivel_charcos_torres"))
	if nivel_charcos <= 0.0:
		errores.append("La precipitación debe aumentar progresivamente el nivel de los charcos.")
	if is_instance_valid(luz_farol):
		ambiente.call("actualizar_proceso", 0.20, null, true, "", null)
		if luz_farol.enabled:
			errores.append("Las luces exteriores deben apagarse al entrar a un interior.")

	if errores.is_empty():
		print("TorresExteriorAmbience: PASS")
		get_tree().quit(0)
		return
	for error in errores:
		push_error("TorresExteriorAmbience: FAIL: " + error)
	get_tree().quit(1)
