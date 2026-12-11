extends Node

const MainScript = preload("res://scripts/world/main.gd")
const CreatureScene = preload("res://scenes/creatures/creature.tscn")


func _ready() -> void:
	var errores: Array[String] = []
	var habitantes: Array[Dictionary] = MainScript.HABITANTES_LOCALES
	var claves_esperadas: Array[String] = ["mara", "ivo", "nima"]
	var claves_obtenidas: Array[String] = []

	for habitante in habitantes:
		var clave := str(habitante.get("clave", ""))
		claves_obtenidas.append(clave)
		if str(habitante.get("nombre", "")).is_empty():
			errores.append("Un habitante local no tiene nombre.")
		if str(habitante.get("hogar", "")).is_empty():
			errores.append("%s no tiene hogar." % clave)
		if (habitante.get("rutinas", []) as Array).is_empty():
			errores.append("%s no tiene rutinas." % clave)
		if str(habitante.get("personalidad", "")).is_empty():
			errores.append("%s no tiene perfil de personalidad." % clave)
		if str(habitante.get("historia", "")).is_empty():
			errores.append("%s no tiene historia local." % clave)

	claves_obtenidas.sort()
	claves_esperadas.sort()
	if claves_obtenidas != claves_esperadas:
		errores.append("El catálogo local debe conservar Mara, Ivo y Nima una sola vez.")

	_comprobar_reconciliacion_ignora_npc_en_retiro(errores)

	if errores.is_empty():
		print("LocalNPCatalog: PASS")
		get_tree().quit(0)
		return

	for error in errores:
		push_error("LocalNPCatalog: FAIL: " + error)
	get_tree().quit(1)



func _comprobar_reconciliacion_ignora_npc_en_retiro(errores: Array[String]) -> void:
	var main := MainScript.new() as Node2D
	var npc_en_retiro := CreatureScene.instantiate() as Creature
	var npc_vigente := CreatureScene.instantiate() as Creature
	var npc_duplicado := CreatureScene.instantiate() as Creature
	if (
		not is_instance_valid(main)
		or not is_instance_valid(npc_en_retiro)
		or not is_instance_valid(npc_vigente)
		or not is_instance_valid(npc_duplicado)
	):
		errores.append("No se pudieron crear NPC para probar la reconciliación.")
		return
	add_child(npc_en_retiro)
	add_child(npc_vigente)
	add_child(npc_duplicado)
	for npc in [npc_en_retiro, npc_vigente, npc_duplicado]:
		npc.datos = {"personaje_game_id": "personaje_reconciliado"}
		npc.add_to_group("torres_game_npc")
	if not MainScript.npc_reutilizable_en_reconciliacion(npc_en_retiro):
		errores.append("Un NPC recién materializado debe poder reutilizarse.")
	npc_en_retiro.queue_free()
	if MainScript.npc_reutilizable_en_reconciliacion(npc_en_retiro):
		errores.append("Una instancia marcada para eliminación no debe participar en la reconciliación.")

	# El nodo en retirada aparece primero, pero no debe ocupar la identidad ni
	# provocar que se elimine la instancia viva que viene a continuación.
	main._deduplicar_npcs_reino_torres([npc_en_retiro, npc_vigente, npc_duplicado])
	if npc_en_retiro.is_in_group("torres_game_npc"):
		errores.append("La reconciliación dejó en el grupo al NPC que estaba en retirada.")
	if not npc_vigente.is_in_group("torres_game_npc") or npc_vigente.is_queued_for_deletion():
		errores.append("La instancia vigente fue descartada por una copia anterior en retirada.")
	if npc_duplicado.is_in_group("torres_game_npc") or not npc_duplicado.is_queued_for_deletion():
		errores.append("La reconciliación no retiró la segunda instancia viva duplicada.")
	main.free()
