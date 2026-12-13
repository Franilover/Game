extends Node

const StartMenuScript = preload("res://scripts/ui/menus/start_menu.gd")


func _ready() -> void:
	var casos := [
		{ "mundo": false, "pendiente": false, "esperado": "reintentar_mundo" },
		{ "mundo": false, "pendiente": true, "esperado": "reintentar_mundo" },
		{ "mundo": true, "pendiente": true, "esperado": "reanudar_aventura" },
		{ "mundo": true, "pendiente": false, "esperado": "abrir_selector" }
	]
	for caso in casos:
		var resultado := StartMenuScript.resolver_accion_inicio(
			bool(caso["mundo"]),
			bool(caso["pendiente"])
		)
		if resultado != str(caso["esperado"]):
			push_error(
				"OfflineStartFlow: FAIL: esperaba %s y recibió %s."
				% [str(caso["esperado"]), resultado]
			)
			get_tree().quit(1)
			return
	print("OfflineStartFlow: PASS retry=true resume_pending=true selector=ready")
	get_tree().quit(0)
