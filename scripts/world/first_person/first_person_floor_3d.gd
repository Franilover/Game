extends StaticBody3D
class_name FirstPerson3DFloor

## Renderiza el terreno 2D de TileMapDual sobre una superficie 3D.
## La colisión continúa siendo física 3D; sólo cambia la representación visual.

const TILE_SIZE: int = 32
const CELDAS_POR_EJE: int = 20
const VIEWPORT_SIZE: int = TILE_SIZE * CELDAS_POR_EJE
const WorldTerrainVisualScript = preload("res://scripts/world/render/world_terrain_visual.gd")

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D

var _viewport: SubViewport
var _terrain_visual: WorldTerrainVisual


func _ready() -> void:
	if not is_instance_valid(mesh_instance):
		push_error("FirstPerson3DFloor: falta MeshInstance3D.")
		return
	_crear_renderizador_2d()


func _crear_renderizador_2d() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "TileMapDualViewport"
	_viewport.size = Vector2i(VIEWPORT_SIZE, VIEWPORT_SIZE)
	_viewport.disable_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.handle_input_locally = false
	add_child(_viewport)

	var lienzo := Node2D.new()
	lienzo.name = "Terreno2D"
	lienzo.position = Vector2(VIEWPORT_SIZE * 0.5, VIEWPORT_SIZE * 0.5)
	_viewport.add_child(lienzo)

	_terrain_visual = WorldTerrainVisualScript.new() as WorldTerrainVisual
	_terrain_visual.name = "WorldTerrainVisual"
	lienzo.add_child(_terrain_visual)
	_terrain_visual.configurar(TILE_SIZE, [0])

	# TileMapDual crea su DisplayLayer durante _ready(). Esperar un frame
	# evita pintar antes de que el addon haya inicializado su renderer.
	await get_tree().process_frame
	if not is_instance_valid(_terrain_visual):
		return
	_terrain_visual.finalizar_preparacion_renderer()

	var mitad := CELDAS_POR_EJE / 2
	_terrain_visual.comenzar_lote()
	for y in range(-mitad, mitad):
		for x in range(-mitad, mitad):
			_terrain_visual.set_zone(Vector2i(x, y), 0, 0, "Pradera")
	_terrain_visual.terminar_lote()
	_terrain_visual.flush()

	var material := StandardMaterial3D.new()
	material.albedo_texture = _viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material
	# El terreno no cambia en esta escena; una sola actualización evita
	# renderizar el TileMapDual completo en cada frame.
	await get_tree().process_frame
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
