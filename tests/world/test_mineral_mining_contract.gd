extends SceneTree

const WorldPropScript = preload("res://scripts/world/entities/world_prop.gd")

class InventoryStub:
	extends Node
	var active_tool: Dictionary = {}

	func obtener_objeto_mano_activa(_mano: String) -> Dictionary:
		return active_tool


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var inventory := InventoryStub.new()
	var persona := Node.new()
	var casos := [
		{
			"nombre": "Veta de hierro",
			"item_id": "c1000000-0000-4000-8000-000000000001",
			"nivel": 2
		},
		{
			"nombre": "Veta de cobre",
			"item_id": "c1000000-0000-4000-8000-000000000002",
			"nivel": 2
		},
		{
			"nombre": "Veta de carbón",
			"item_id": "c1000000-0000-4000-8000-000000000003",
			"nivel": 1
		}
	]

	for caso in casos:
		var prop: WorldProp = WorldPropScript.new() as WorldProp
		prop.tipo = "recurso"
		prop.datos = {
			"tipo": "recurso",
			"nombre": caso["nombre"],
			"item_id": caso["item_id"],
			"propiedades": {
				"recolectable": true,
				"recoleccion": {"cantidad": 1},
				"herramienta_recoleccion": {"tipo": "pico", "nivel": caso["nivel"]}
			}
		}
		prop._inventory = inventory
		assert(prop.es_recolectable(), str(caso["nombre"]) + " debe ser recolectable.")
		assert(prop.get_interaction_text() == "Minar", str(caso["nombre"]) + " debe mostrar la acción Minar.")
		assert(prop._obtener_item_id_recoleccion() == str(caso["item_id"]), "Debe entregar el item_id canónico.")
		assert(prop._obtener_cantidad_recoleccion() == 1, "Debe respetar la cantidad declarada.")
		assert(int(prop._obtener_requisito_herramienta().get("nivel", 0)) == int(caso["nivel"]), "Debe respetar el nivel de pico configurado.")

		inventory.active_tool = {
			"nombre": "Pico de Madera",
			"propiedades_game": {"herramienta_recoleccion": {"tipo": "pico", "nivel": 1}}
		}
		assert(prop._puede_recolectar(persona, "derecha") == (int(caso["nivel"]) <= 1), "El pico de madera no debe superar requisitos superiores.")

		inventory.active_tool = {
			"nombre": "Pico de Piedra",
			"propiedades_game": {"herramienta_recoleccion": {"tipo": "pico", "nivel": 2}}
		}
		assert(prop._puede_recolectar(persona, "derecha"), "El pico de piedra debe cubrir minerales de nivel 1 y 2.")
		prop.free()

	persona.free()
	inventory.free()
	print("MineralMiningContract: PASS")
	quit(0)
