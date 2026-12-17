extends Node

const IUMLabScene = preload("res://scenes/ui/ium_lab/ium_lab.tscn")

var _errores: Array[String] = []


func _ready() -> void:
	call_deferred("_ejecutar")


func _ejecutar() -> void:
	var lab := IUMLabScene.instantiate() as Control
	add_child(lab)
	await get_tree().process_frame

	var nodos: Array = [
		{"ium": {"nombre": "IUM A"}, "slot": Control.new(), "idx": 0},
		{"ium": {"nombre": "IUM B"}, "slot": Control.new(), "idx": 1}
	]
	var conexiones: Array = []
	for _i in range(128):
		conexiones.append({"origen": 1, "destino": 0})

	lab.set("_nodos_canvas", nodos)
	lab.set("_conexiones", conexiones)
	lab.call("_agregar_conexion", 0, 1)

	var conexiones_finales: Array = lab.get("_conexiones")
	var estado := lab.get_node("Panel/VBox/BottomRow/LabelEstado") as Label
	_comprobar(conexiones_finales.size() == 128, "El editor no debe superar el límite de 128 enlaces.")
	_comprobar(estado.text.contains("128 enlaces"), "El editor debe explicar el límite cuando se alcanza.")

	lab.queue_free()
	await get_tree().process_frame

	if _errores.is_empty():
		print("IUMLabRpcLimits: PASS")
		get_tree().quit(0)
		return
	for error in _errores:
		push_error("IUMLabRpcLimits: FAIL: " + error)
	get_tree().quit(1)


func _comprobar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		_errores.append(mensaje)
