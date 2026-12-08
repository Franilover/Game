extends Node

const WorldPropScript = preload("res://scripts/world/entities/world_prop.gd")
const WorldSpawnRulesScript = preload("res://scripts/world/entities/world_spawn_rules.gd")

class InventoryStub:
	extends Node
	var active_tool: Dictionary = {}
	var durability_uses: int = 0

	func obtener_objeto_mano_activa(_mano: String) -> Dictionary:
		return active_tool

	func consumir_durabilidad_mano_activa(_mano: String) -> bool:
		durability_uses += 1
		return true


class WorldItemsStub:
	extends Node
	signal catalogo_cargado(items: Array)
	var permitir_drop: bool = true
	var ultimo_drop: Dictionary = {}

	func buscar_item_por_id(item_id: String) -> Dictionary:
		return {"item_id": item_id, "nombre": "Mineral de Hierro"}

	func generar_drop_recoleccion(item: Dictionary, _posicion: Vector2) -> bool:
		ultimo_drop = item.duplicate(true)
		return permitir_drop


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var spawn_rules = WorldSpawnRulesScript.new()
	var asset_minera := "res://assets/art/items/Minerales/Mineral Hierro.png"
	assert(FileAccess.file_exists(asset_minera), "El sprite mineral debe estar incluido en el proyecto.")
	var sprites_forja := [
		"res://assets/art/items/Minerales/Mineral Hierro.png",
		"res://assets/art/items/Minerales/Mineral Cobre.png",
		"res://assets/art/items/Minerales/Mineral Carbon.png",
		"res://assets/art/items/Minerales/Lingote Hierro.png",
		"res://assets/art/items/Minerales/LingoteCobre.png",
		"res://assets/art/items/Herramientas/Crisol.png",
		"res://assets/art/items/Herramientas/Fuelle.png",
		"res://assets/art/items/Herramientas/Martillo Forja.png",
		"res://assets/art/items/Herramientas/Tenazas.png",
		"res://assets/art/items/Herramientas/Punta Azada de Hierro.png",
		"res://assets/art/items/Herramientas/Punta Espada de Hierro.png",
		"res://assets/art/items/Herramientas/Punta Hacha de Hierro.png",
		"res://assets/art/items/Herramientas/Punta Pala de Hierro.png",
		"res://assets/art/items/Herramientas/Punta Pico de Hierro.png"
	]
	for sprite_path in sprites_forja:
		assert(FileAccess.file_exists(sprite_path), "Falta el sprite de forja: " + sprite_path)
		assert(FileAccess.file_exists(sprite_path + ".import"), "Falta la importación de Godot para: " + sprite_path)
	assert(
		spawn_rules.construir_asset_path_prop({
			"nombre": "Veta de hierro",
			"propiedades": {"asset_path": asset_minera}
		}) == asset_minera,
		"El spawner debe respetar el asset_path canónico de la veta."
	)
	var props_fallback := spawn_rules.obtener_props_genericos_sin_anclaje_ecologico([
		{"id": "arbusto_generico", "nombre": "Arbusto"},
		{"id": "veta_hierro", "nombre": "Veta de hierro", "ecosistema_id": "montana", "habitat_id": "suelo"},
		{"id": "prop_habitat", "nombre": "Piedra", "habitat_id": "roca"}
	])
	assert(props_fallback.size() == 1, "El fallback ecológico sólo debe conservar props sin ecosistema ni hábitat asignados.")
	assert(str(props_fallback[0].get("id", "")) == "arbusto_generico", "Una veta especializada no debe aparecer fuera de su ecosistema/hábitat.")
	var veta_hierro := {
		"id": "c3000000-0000-4000-8000-000000000001",
		"nombre": "Veta de hierro",
		"bioma_id": "c2ff5a5d-6727-4a94-a19d-3921f52bdfc7",
		"ecosistema_id": "6dd0a416-b88c-4377-82aa-bdfb17570166",
		"habitat_id": "e85bd5c5-0cf1-42a1-9d1c-7d1b673caac2"
	}
	var veta_cobre := {
		"id": "c3000000-0000-4000-8000-000000000002",
		"nombre": "Veta de cobre",
		"bioma_id": "bba5ce6d-a6b5-4536-b9ec-63777a580c07",
		"ecosistema_id": "a16a136a-e9a9-46e7-98da-ab0bb9738ef0",
		"habitat_id": "72849104-3aa8-45af-998a-b6d6fe78988b"
	}
	var veta_carbon := {
		"id": "c3000000-0000-4000-8000-000000000003",
		"nombre": "Veta de carbón",
		"bioma_id": "81b63b96-02d9-484c-94b2-ed01951dd4ac",
		"ecosistema_id": "dfa7498a-f866-4834-a636-4a5364c119b1",
		"habitat_id": "34bcf7a9-7f0c-4d9f-839b-73f6fed281c8"
	}
	var vetas := [veta_hierro, veta_cobre, veta_carbon]
	var hierro_contexto := spawn_rules.filtrar_props_por_contexto(
		vetas, veta_hierro.bioma_id, veta_hierro.ecosistema_id, [veta_hierro.habitat_id]
	)
	assert(hierro_contexto.size() == 1 and hierro_contexto[0].id == veta_hierro.id, "La veta de hierro sólo debe ser candidata en su bioma, ecosistema y hábitat.")
	var cobre_contexto := spawn_rules.filtrar_props_por_contexto(
		vetas, veta_cobre.bioma_id, veta_cobre.ecosistema_id, [veta_cobre.habitat_id]
	)
	assert(cobre_contexto.size() == 1 and cobre_contexto[0].id == veta_cobre.id, "La veta de cobre sólo debe ser candidata en su bioma, ecosistema y hábitat.")
	var carbon_contexto := spawn_rules.filtrar_props_por_contexto(
		vetas, veta_carbon.bioma_id, veta_carbon.ecosistema_id, [veta_carbon.habitat_id]
	)
	assert(carbon_contexto.size() == 1 and carbon_contexto[0].id == veta_carbon.id, "La veta de carbón sólo debe ser candidata en su bioma, ecosistema y hábitat.")
	assert(
		spawn_rules.filtrar_props_por_contexto(vetas, veta_hierro.bioma_id, veta_hierro.ecosistema_id, []).is_empty(),
		"Una veta con hábitat requerido no debe aparecer cuando el contexto no proporciona hábitats."
	)
	assert(
		spawn_rules.filtrar_props_por_contexto(vetas, veta_hierro.bioma_id, veta_cobre.ecosistema_id, [veta_hierro.habitat_id]).is_empty(),
		"Una veta no debe aparecer en un ecosistema distinto aunque coincida el bioma."
	)
	spawn_rules.free()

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

	var world_items := WorldItemsStub.new()
	add_child(world_items)
	var prop_con_drop: WorldProp = WorldPropScript.new() as WorldProp
	prop_con_drop.tipo = "recurso"
	prop_con_drop.datos = {
		"tipo": "recurso",
		"item_id": "c1000000-0000-4000-8000-000000000001",
		"propiedades": {"recolectable": true, "recoleccion": {"cantidad": 1}}
	}
	prop_con_drop._inventory = inventory
	prop_con_drop._world_items = world_items
	add_child(prop_con_drop)
	inventory.durability_uses = 0
	assert(prop_con_drop._recolectar(persona, "derecha"), "Una extracción válida debe crear el drop.")
	assert(inventory.durability_uses == 1, "Una extracción exitosa debe consumir una unidad de durabilidad.")
	assert(str(world_items.ultimo_drop.get("item_id", "")) == "c1000000-0000-4000-8000-000000000001", "El drop debe conservar el item_id mineral.")
	await get_tree().process_frame

	world_items.permitir_drop = false
	var prop_sin_drop: WorldProp = WorldPropScript.new() as WorldProp
	prop_sin_drop.tipo = "recurso"
	prop_sin_drop.datos = {
		"tipo": "recurso",
		"item_id": "c1000000-0000-4000-8000-000000000001",
		"propiedades": {"recolectable": true, "recoleccion": {"cantidad": 1}}
	}
	prop_sin_drop._inventory = inventory
	prop_sin_drop._world_items = world_items
	add_child(prop_sin_drop)
	assert(not prop_sin_drop._recolectar(persona, "derecha"), "Si falla el drop, la extracción debe fallar.")
	assert(inventory.durability_uses == 1, "Un drop fallido no debe consumir durabilidad.")
	prop_sin_drop.free()
	world_items.free()

	persona.free()
	inventory.free()
	print("MineralMiningContract: PASS")
	get_tree().quit(0)
