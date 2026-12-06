extends Node

const Profiles = preload("res://scripts/world/events/invasion_creature_profiles.gd")


func _ready() -> void:
	var errores: Array[String] = []
	var zlish := Profiles.obtener_perfil(" Zlish ")
	if bool(zlish.get("ataca_personas", true)):
		errores.append("Zlish no debe atacar personas.")
	if not bool(zlish.get("roba_comida", false)):
		errores.append("Zlish debe robar comida.")
	if not bool(zlish.get("asusta_habitantes", false)):
		errores.append("Zlish debe asustar a los habitantes.")
	if bool(zlish.get("vuela", true)):
		errores.append("Zlish no debe heredar vuelo.")

	var flaxis := Profiles.obtener_perfil("Flaxis")
	if not bool(flaxis.get("ataca_personas", false)):
		errores.append("Flaxis debe atacar personas.")
	if not bool(flaxis.get("roba_comida", false)):
		errores.append("Flaxis debe robar comida.")
	if not bool(flaxis.get("vuela", false)):
		errores.append("Flaxis debe ser tratado como volador durante la invasión.")
	if float(flaxis.get("multiplicador_velocidad", 0.0)) <= 1.0:
		errores.append("Flaxis debe entrar más rápido que una criatura terrestre.")

	var generica := Profiles.obtener_perfil("Criatura sin perfil")
	if bool(generica.get("ataca_personas", true)):
		errores.append("No se debe forzar el ataque en especies sin perfil propio.")
	if bool(generica.get("roba_comida", true)):
		errores.append("No se debe atribuir robo de comida a todas las especies.")
	if not bool(generica.get("usar_ia_nativa", false)):
		errores.append("Las especies sin perfil específico deben conservar su IA nativa.")

	if not errores.is_empty():
		for error in errores:
			push_error("InvasionCreatureProfiles: " + error)
		get_tree().quit(1)
		return
	print("InvasionCreatureProfiles: PASS")
	get_tree().quit(0)
