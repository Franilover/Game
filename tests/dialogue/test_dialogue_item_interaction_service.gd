extends Node

const ServiceScript = preload("res://scripts/gameplay/dialogue/dialogue_item_interaction_service.gd")


class FakeInventory:
	extends RefCounted
	var puede_quitar := true
	var puede_restituir := true
	var retirados := 0
	var restituidos := 0
	var ultimo_objeto: Dictionary = {}

	func quitar_cantidad_desde_ui(_indice: int, cantidad: int) -> bool:
		if not puede_quitar or cantidad != 1:
			return false
		retirados += 1
		return true

	func agregar_objeto_desde_ui(objeto: Dictionary) -> bool:
		restituidos += 1
		ultimo_objeto = objeto.duplicate(true)
		return puede_restituir


class FakeRelationships:
	extends RefCounted
	var relacion_disponible := true
	var registro_exitoso := true
	var registro_llamado := 0

	func obtener_relacion(_personaje_id: String) -> Dictionary:
		return {"amistad": 10.0} if relacion_disponible else {}

	func registrar_regalo(_personaje_id: String, _item_id: String, _nombre: String) -> Dictionary:
		registro_llamado += 1
		return {"registrado": true} if registro_exitoso else {}

	func evaluar_regalo(_personaje_id: String, _item_id: String) -> Dictionary:
		return {"reaccion": "gusta"}


func _ready() -> void:
	var servicio := ServiceScript.new()
	var errores: Array[String] = []
	var objeto := {"item_id": "martillo_hierro", "nombre": "Martillo de hierro", "cantidad": 1}

	var inventario_ok := FakeInventory.new()
	var relaciones_ok := FakeRelationships.new()
	var exito := servicio.entregar_regalo(
		inventario_ok, relaciones_ok, 2, objeto, "npc_bruna", "martillo_hierro", "Martillo de hierro"
	)
	if not bool(exito.get("exito", false)) or str(exito.get("datos_regalo", {}).get("reaccion", "")) != "gusta":
		errores.append("Un regalo válido debe retirar el objeto y devolver la reacción registrada.")
	if inventario_ok.retirados != 1 or inventario_ok.restituidos != 0:
		errores.append("Un registro correcto no debe ejecutar una restitución innecesaria.")

	var inventario_falla := FakeInventory.new()
	var relaciones_falla := FakeRelationships.new()
	relaciones_falla.registro_exitoso = false
	var fallo_registro := servicio.entregar_regalo(
		inventario_falla, relaciones_falla, 0, objeto, "npc_bruna", "martillo_hierro", "Martillo de hierro"
	)
	if bool(fallo_registro.get("exito", true)) or not bool(fallo_registro.get("objeto_restituido", false)):
		errores.append("Si falla el registro social, el objeto debe volver al inventario.")
	if inventario_falla.retirados != 1 or inventario_falla.restituidos != 1:
		errores.append("La restitución debe ocurrir exactamente una vez tras el fallo.")

	var inventario_sin_restitucion := FakeInventory.new()
	inventario_sin_restitucion.puede_restituir = false
	var fallo_restitucion := servicio.entregar_regalo(
		inventario_sin_restitucion, relaciones_falla, 0, objeto, "npc_bruna", "martillo_hierro", "Martillo de hierro"
	)
	if bool(fallo_restitucion.get("objeto_restituido", true)) or not str(fallo_restitucion.get("mensaje", "")).contains("no se pudo restituir"):
		errores.append("Un fallo de restitución debe comunicarse explícitamente.")

	var inventario_no_retirar := FakeInventory.new()
	inventario_no_retirar.puede_quitar = false
	var relaciones_no_retirar := FakeRelationships.new()
	var fallo_retiro := servicio.entregar_regalo(
		inventario_no_retirar, relaciones_no_retirar, 0, objeto, "npc_bruna", "martillo_hierro", "Martillo de hierro"
	)
	if bool(fallo_retiro.get("exito", true)) or relaciones_no_retirar.registro_llamado != 0:
		errores.append("No debe registrarse un regalo si el objeto no pudo retirarse.")

	var inventario_id_vacio := FakeInventory.new()
	var relaciones_id_vacio := FakeRelationships.new()
	var fallo_id := servicio.entregar_regalo(
		inventario_id_vacio, relaciones_id_vacio, 0, objeto, "npc_bruna", "", "Martillo de hierro"
	)
	if bool(fallo_id.get("exito", true)) or inventario_id_vacio.retirados != 0:
		errores.append("Un identificador de objeto vacío no debe modificar el inventario.")

	var inventario_sin_relacion := FakeInventory.new()
	var relaciones_vacias := FakeRelationships.new()
	relaciones_vacias.relacion_disponible = false
	var fallo_relacion := servicio.entregar_regalo(
		inventario_sin_relacion, relaciones_vacias, 0, objeto, "npc_bruna", "martillo_hierro", "Martillo de hierro"
	)
	if bool(fallo_relacion.get("exito", true)) or inventario_sin_relacion.retirados != 0:
		errores.append("Sin relación social válida, el inventario debe permanecer intacto.")

	if not errores.is_empty():
		for error in errores:
			push_error("DialogueItemInteractionService: FAIL: " + error)
		get_tree().quit(1)
		return
	print("DialogueItemInteractionService: PASS")
	get_tree().quit(0)
