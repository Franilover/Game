extends Control
class_name GarliaInventory

const PIXEL_UI_THEME = preload("res://scripts/ui/pixel_ui_theme.gd")
const MENU_LAYOUT = preload("res://scripts/ui/menu_layout.gd")
const MENU_MOTION = preload("res://scripts/ui/menu_motion.gd")
const CRAFTING_SCENE: PackedScene = preload("res://scenes/ui/crafting/crafting_panel.tscn")
const CRAFTING_BUTTON_IMAGE_PATH := "res://assets/art/UI/Menus/Default/Craft Button.png"
const PROFESSION_BUTTON_IMAGE_PATH := "res://assets/art/UI/Menus/Default/Boton de profesiones.png"
const MAP_BUTTON_IMAGE_PATH := "res://assets/art/UI/Menus/Default/Boton de Mapa.png"
const RELATIONSHIPS_BUTTON_IMAGE_PATH := "res://assets/art/UI/Menus/Default/Boton de Relacions.png"
const FLOATING_ACCESS_SIZE := Vector2(60.0, 60.0)
const FLOATING_ACCESS_GAP := 8.0
const FLOATING_ACCESS_BOTTOM_MARGIN := 8.0

const SLOT_SCENE: PackedScene = preload(
	"res://scenes/ui/inventory/inventory_slot.tscn"
)
const EQUIPMENT_SLOT_SCENE: PackedScene = preload(
	"res://scenes/ui/inventory/inventory_equipment_slot.tscn"
)
const INVENTORY_GROUP_SCENE: PackedScene = preload("res://scenes/ui/inventory/inventory_group.tscn")

const HOTBAR_SLOT_COUNT: int = 6
const DONES_TEMPORALMENTE_DESACTIVADOS := true

var inventory_controller := InventoryController.new()

@export var slot_count: int = 18

signal inventory_changed
signal inventory_selection_changed(indice: int, datos: Dictionary)
signal active_item_changed(datos: Dictionary)
signal hand_item_changed(hand: String, slot_index: int, datos: Dictionary)

var mano_izquierda_activa: int:
	get:
		return inventory_controller.mano_izquierda_activa
	set(value):
		inventory_controller.mano_izquierda_activa = clampi(value, 0, 5)

var mano_derecha_activa: int:
	get:
		return inventory_controller.mano_derecha_activa
	set(value):
		inventory_controller.mano_derecha_activa = clampi(value, 0, 5)

var slot_nodes: Array[Button] = []

var objeto_seleccionado: Dictionary = {}
var indice_seleccionado: int = -1

# El runtime es el único estado de inventario.
# Estos accesores mantienen compatibilidad con la UI existente sin duplicar
# items, hotbar o equipamiento en este nodo.
var items: Array[Dictionary]:
	get:
		return inventory_controller.runtime.state.items

var hotbar_indices: Array[int]:
	get:
		return inventory_controller.runtime.hotbar.indices

var equipo: Dictionary:
	get:
		return inventory_controller.runtime.equipment.state.slots

var indice_hotbar_activo: int:
	get:
		return inventory_controller.runtime.hotbar.indice_activo
	set(value):
		inventory_controller.runtime.hotbar.indice_activo = value
var _arrastre_indice: int = -1
var _arrastre_datos: Dictionary = {}
var _abierto: bool = false
var _cerrando: bool = false
var _modo_historia: bool = false
var _player: Player = null
var _world_items: GarliaWorldItems = null
var _dones_system: DonesSystemService = null
var _selector_afinidad_dones: OptionButton = null
var _botones_dones_inventario: Array[Button] = []
var _iconos_dones_inventario: Array[TextureRect] = []
var _ids_tipos_dones: Array[String] = []
var _menu_dones_slot: PopupMenu
var _siguiente_popup_don_id: int = 1
var _crafting_panel: Control
var _crafting_button: Button
var _profession_button: Button
var _map_button: Button
var _relationships_button: Button
var _zona_cierre_inventario: Control
var _boton_cerrar_inventario: TextureButton
var _crafteo_disponible: bool = true
var _profesiones_disponibles: bool = true


@onready var grid: GridContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/InventoryScroll/Grid
var _slot_grids: Array[GridContainer] = []
@onready var item_name: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/MetadataRow/ItemName
@onready var item_category: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/MetadataRow/CategoryStatsRow/ItemCategory
@onready var stats_row: HBoxContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/MetadataRow/CategoryStatsRow/StatsRow
@onready var item_description: Label = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/InfoPanel/DescriptionPanel/DescriptionScroll/ItemDescription
@onready var description_panel: PanelContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/InfoPanel/DescriptionPanel
@onready var detail_block: PanelContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock
@onready var item_icon: TextureRect = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/InfoPanel/ItemIconFrame/ItemIcon
@onready var item_icon_frame: PanelContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/InfoPanel/ItemIconFrame
@onready var skin_panel: PanelContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea/SkinPanel
@onready var skin_preview_root: Node2D = $Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea/SkinPanel/SkinPreview/Viewport/PreviewRoot
@onready var skin_preview_container: SubViewportContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea/SkinPanel/SkinPreview
var _preview_refresh_generation: int = 0
@onready var delete_button: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/ActionRow/DeleteButton
@onready var use_button: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/ActionRow/UseButton
@onready var equip_button: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/ActionRow/EquipButton
@onready var place_button: Button = $Window/Margin/Column/Tabs/Inventario/InventoryContent/LeftPanel/DetailBlock/DetailContent/ActionRow/PlaceButton
@onready var equipment_slots: VBoxContainer = $Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel/EquipmentArea/EquipmentSlots
@onready var _notas_texto: TextEdit = $Window/Margin/Column/Tabs/Notas/NotesText



var _debug_performance_node: Node = null

func _programar_actualizacion_vista_personaje() -> void:
	if not is_inside_tree():
		return
	# Cada apertura/redimensionado invalida cualquier actualización anterior
	# que pudiera haber esperado mientras el inventario estaba oculto.
	_preview_refresh_generation += 1
	call_deferred("_actualizar_vista_personaje_despues_de_layout", _preview_refresh_generation)


func _actualizar_vista_personaje_despues_de_layout(generacion: int) -> void:
	# El primer frame calcula anchors/containers del inventario. El segundo
	# deja que SubViewportContainer propague su tamaño antes de centrar el sprite.
	await get_tree().process_frame
	await get_tree().process_frame
	if generacion != _preview_refresh_generation:
		return
	if is_inside_tree() and visible:
		_actualizar_vista_personaje()


func _actualizar_vista_personaje() -> void:
	if not is_instance_valid(skin_preview_root):
		return
	for hijo in skin_preview_root.get_children():
		hijo.queue_free()
	if not is_instance_valid(_player):
		return
	var visual_origen := _player.get_node_or_null("Visual") as Node2D
	if not is_instance_valid(visual_origen):
		return
	# Se duplica únicamente la presentación visual: incluye el sprite direccional
	# y las capas de personalización, sin duplicar lógica ni estado del jugador.
	var vista := visual_origen.duplicate() as Node2D
	if not is_instance_valid(vista):
		return
	vista.process_mode = Node.PROCESS_MODE_DISABLED
	var sprite := vista.get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(sprite) or sprite.texture == null:
		vista.queue_free()
		return
	var viewport := skin_preview_root.get_parent() as SubViewport
	if not is_instance_valid(viewport):
		vista.queue_free()
		return
	var tamano_viewport := Vector2(viewport.size)
	var tamano_frame := Vector2(
		float(sprite.texture.get_width()) / float(maxi(sprite.hframes, 1)),
		float(sprite.texture.get_height()) / float(maxi(sprite.vframes, 1))
	) * sprite.scale.abs()
	var escala_x := (tamano_viewport.x - 12.0) / maxf(tamano_frame.x, 1.0)
	var escala_y := (tamano_viewport.y - 12.0) / maxf(tamano_frame.y, 1.0)
	var escala_preview := clampf(minf(escala_x, escala_y), 0.55, 1.4)
	vista.scale = Vector2.ONE * escala_preview
	# Centrado y escala calculados desde el tamaño real del SubViewport:
	# evita recortar cabeza, mochila o equipo en el borde del recuadro.
	vista.position = tamano_viewport * 0.5 - sprite.position * escala_preview
	skin_preview_root.add_child(vista)

func _crear_controles_cierre_inventario() -> void:
	_zona_cierre_inventario = Control.new()
	_zona_cierre_inventario.name = "InventoryCloseHotspot"
	var ventana := get_node_or_null("Window") as Control
	if not is_instance_valid(ventana):
		return
	# Inventory es un Control normal; Window es un PanelContainer que
	# administra la posición de sus hijos. El hotspot debe ser hermano de
	# Window para conservar su posición calculada sin que un Container lo mueva.
	_zona_cierre_inventario.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_zona_cierre_inventario.position = Vector2.ZERO
	_zona_cierre_inventario.size = Vector2(48.0, 48.0)
	_zona_cierre_inventario.custom_minimum_size = Vector2(48.0, 48.0)
	_zona_cierre_inventario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zona_cierre_inventario.z_index = 100
	add_child(_zona_cierre_inventario)


	_boton_cerrar_inventario = TextureButton.new()
	_boton_cerrar_inventario.name = "InventoryCloseButton"
	_boton_cerrar_inventario.custom_minimum_size = Vector2(40, 40)
	_boton_cerrar_inventario.size = Vector2(40, 40)
	_boton_cerrar_inventario.position = Vector2(4, 4)
	_boton_cerrar_inventario.ignore_texture_size = true
	_boton_cerrar_inventario.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_boton_cerrar_inventario.texture_normal = preload("res://assets/art/UI/Menus/Default/X Button.png")
	_boton_cerrar_inventario.texture_hover = _boton_cerrar_inventario.texture_normal
	_boton_cerrar_inventario.texture_pressed = _boton_cerrar_inventario.texture_normal
	_boton_cerrar_inventario.focus_mode = Control.FOCUS_NONE
	_boton_cerrar_inventario.set_meta("ui_disable_hover_animation", true)
	_boton_cerrar_inventario.visible = false
	_boton_cerrar_inventario.pressed.connect(_al_presionar_cerrar_inventario)
	_zona_cierre_inventario.add_child(_boton_cerrar_inventario)
	_actualizar_posicion_controles_cierre()


func _actualizar_posicion_controles_cierre() -> void:
	if not is_instance_valid(_zona_cierre_inventario):
		return
	var ventana := get_node_or_null("Window") as Control
	if not is_instance_valid(ventana):
		return
	# La ventana usa escala 1.5 y pivot central en escritorio. Su position y
	# size describen el rectángulo SIN transformar, así que no sirven para
	# colocar un hermano en la esquina que realmente ve el usuario.
	# Convertimos la esquina superior derecha transformada de Window al
	# espacio local de Inventory. Esto también sigue el tween de apertura,
	# los ajustes de escala por resolución y los cambios de viewport.
	var transform_raiz := get_global_transform_with_canvas()
	var transform_ventana := ventana.get_global_transform_with_canvas()
	if is_zero_approx(transform_raiz.determinant()):
		return
	var esquina_superior_derecha := transform_ventana * Vector2(ventana.size.x, 0.0)
	var esquina_local := transform_raiz.affine_inverse() * esquina_superior_derecha
	_zona_cierre_inventario.position = esquina_local - Vector2(48.0, 0.0)
	_zona_cierre_inventario.size = Vector2(48.0, 48.0)

func _es_submenu_inventario_activo() -> bool:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		return false
	var inventario_tab := get_node_or_null("Window/Margin/Column/Tabs/Inventario")
	return not is_instance_valid(inventario_tab) or tabs.current_tab != tabs.get_tab_idx_from_control(inventario_tab)


func _al_presionar_cerrar_inventario() -> void:
	# Un único botón: en submenús vuelve al inventario; en la vista principal cierra la ventana.
	if _es_submenu_inventario_activo():
		_volver_a_inventario_principal()
	else:
		cerrar()


func _volver_a_inventario_principal() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	var inventario_tab := get_node_or_null("Window/Margin/Column/Tabs/Inventario")
	if not is_instance_valid(tabs) or not is_instance_valid(inventario_tab):
		return
	tabs.current_tab = tabs.get_tab_idx_from_control(inventario_tab)
	_actualizar_visibilidad_accesos_flotantes()
	get_viewport().gui_release_focus()


func _inicializar_navegacion_tabs() -> void:
	var tabs: TabContainer = $Window/Margin/Column/Tabs
	# La fila superior de pestañas fue eliminada de la escena.
	# La barra nativa también permanece desactivada.
	tabs.tabs_visible = false
	var barra_tabs := tabs.get_tab_bar()
	if is_instance_valid(barra_tabs):
		barra_tabs.hide()
		barra_tabs.custom_minimum_size = Vector2.ZERO
		barra_tabs.size = Vector2.ZERO
	if not tabs.tab_changed.is_connected(_al_cambiar_tab_inventario):
		tabs.tab_changed.connect(_al_cambiar_tab_inventario)
	_actualizar_visibilidad_accesos_flotantes()
	_actualizar_admin_tab()

func configurar(
	player: Player = null,
	world_entity_spawner: WorldEntitySpawner = null,
	world_context: WorldContext = null,
	relationship_system: RelationshipSystemService = null,
	world_items: GarliaWorldItems = null
) -> void:
	_player = player
	_world_items = world_items
	_programar_actualizacion_vista_personaje()
	call_deferred("_sincronizar_armadura_visual")
	if _world_items != null:
		if not _world_items.catalogo_cargado.is_connected(_al_catalogo_items_cargado):
			_world_items.catalogo_cargado.connect(_al_catalogo_items_cargado)
		if not _world_items.catalogo.is_empty():
			call_deferred("_al_catalogo_items_cargado", _world_items.catalogo)
	_configurar_admin_inventory(world_entity_spawner)
	_configurar_world_map(world_context)
	_configurar_relationships(relationship_system)
	_configurar_crafting()
	_actualizar_admin_tab()


func _sincronizar_armadura_visual() -> void:
	if not is_instance_valid(_player) or not _player.has_method("configurar_armadura_visual"):
		return
	_player.call("configurar_armadura_visual", obtener_equipamiento())


func _configurar_admin_inventory(world_entity_spawner: WorldEntitySpawner) -> void:
	var admin_tab: AdminInventory = $Window/Margin/Column/Tabs/Admin as AdminInventory
	if admin_tab != null:
		admin_tab.configurar(_player, world_entity_spawner, self, _world_items)


func _configurar_world_map(world_context: WorldContext) -> void:
	var mapa := $Window/Margin/Column/Tabs/Mapa as WorldMapUI
	if _player != null and is_instance_valid(mapa):
		mapa.configurar_zona(_player, world_context, "mundo_abierto", null)


func configurar_mapa_zona(tipo_zona: String, zona: Node = null, contexto: WorldContext = null) -> void:
	var mapa := $Window/Margin/Column/Tabs/Mapa as WorldMapUI
	if not is_instance_valid(mapa) or not is_instance_valid(_player):
		return
	var contexto_actual := contexto
	if contexto_actual == null:
		contexto_actual = get_node_or_null("/root/Main/Systems/WorldContext") as WorldContext
	mapa.configurar_zona(_player, contexto_actual, tipo_zona, zona)


func _configurar_relationships(relationship_system: RelationshipSystemService) -> void:
	var relaciones := get_node_or_null("Window/Margin/Column/Tabs/Relaciones") as Control
	if not is_instance_valid(relaciones) or relationship_system == null:
		return
	# La escena carga relationships.gd como script adjunto a un Control.
	# Evitar tiparlo con el class_name global aquí impide que una caché de
	# clases de Godot convierta la referencia del nodo en un Script resource.
	if relaciones.has_method("configurar"):
		relaciones.call("configurar", relationship_system)
	else:
		push_warning("Inventario: la pestaña Relaciones no tiene el método configurar().")


func _crear_acceso_crafteo() -> void:
	if is_instance_valid(_crafting_panel):
		return
	# Crafteo es una página real del mismo TabContainer que Profesiones.
	# Crafteo comparte el cierre contextual del inventario: la X persistente
	# devuelve a la página principal sin duplicar una segunda ventana modal.
	_crafting_button = Button.new()
	_crafting_button.name = "CraftingFloatingButton"
	_crafting_button.text = ""
	_crafting_button.flat = true
	_crafting_button.focus_mode = Control.FOCUS_NONE
	_crafting_button.custom_minimum_size = FLOATING_ACCESS_SIZE
	_crafting_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_crafting_button.offset_left = -(FLOATING_ACCESS_SIZE.x + FLOATING_ACCESS_GAP)
	_crafting_button.offset_top = -(FLOATING_ACCESS_SIZE.y + FLOATING_ACCESS_GAP)
	_crafting_button.offset_right = -FLOATING_ACCESS_GAP
	_crafting_button.offset_bottom = -FLOATING_ACCESS_GAP
	_crafting_button.size = FLOATING_ACCESS_SIZE
	_crafting_button.z_index = 10
	_crafting_button.tooltip_text = ""
	var icono_crafteo := TextureRect.new()
	icono_crafteo.name = "CraftingButtonIcon"
	icono_crafteo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono_crafteo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_crafteo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono_crafteo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var textura_boton := _cargar_textura_boton(CRAFTING_BUTTON_IMAGE_PATH)
	if textura_boton != null:
		icono_crafteo.texture = textura_boton
	else:
		push_error("Inventario: no se pudo leer Craft Button.png; el acceso a Crafteo quedará sin textura.")
	_crafting_button.add_child(icono_crafteo)
	_crafting_button.pressed.connect(abrir_crafteo)
	add_child(_crafting_button)

	_profession_button = _crear_boton_acceso_flotante("ProfessionFloatingButton", PROFESSION_BUTTON_IMAGE_PATH, _abrir_profesiones)
	add_child(_profession_button)
	_map_button = _crear_boton_acceso_flotante("MapFloatingButton", MAP_BUTTON_IMAGE_PATH, _abrir_mapa_desde_inventario)
	add_child(_map_button)
	_relationships_button = _crear_boton_acceso_flotante("RelationshipsFloatingButton", RELATIONSHIPS_BUTTON_IMAGE_PATH, _abrir_relaciones_desde_inventario)
	add_child(_relationships_button)

	_crafting_panel = CRAFTING_SCENE.instantiate() as Control
	_crafting_panel.name = "Crafteo"
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		push_error("Inventario: no se encontró TabContainer para integrar Crafteo.")
		_crafting_panel.queue_free()
		_crafting_panel = null
		return
	tabs.add_child(_crafting_panel)
	_crafting_panel.set_meta("ui_background_role", "floating")
	_actualizar_visibilidad_accesos_flotantes()


func _crear_boton_acceso_flotante(nombre: String, ruta_imagen: String, accion: Callable) -> Button:
	var boton := Button.new()
	boton.name = nombre
	boton.text = ""
	boton.flat = true
	boton.focus_mode = Control.FOCUS_NONE
	boton.custom_minimum_size = FLOATING_ACCESS_SIZE
	boton.size = FLOATING_ACCESS_SIZE
	boton.z_index = 10
	boton.tooltip_text = ""
	var icono := TextureRect.new()
	icono.name = "Icon"
	icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.texture = _cargar_textura_boton(ruta_imagen)
	if icono.texture == null:
		push_error("Inventario: no se pudo cargar el icono del acceso flotante: " + ruta_imagen)
	boton.add_child(icono)
	boton.pressed.connect(accion)
	return boton


func _actualizar_posicion_boton_crafteo() -> void:
	var ventana := get_node_or_null("Window") as Control
	if not is_instance_valid(ventana):
		return
	# Ambos botones son hermanos de Window para evitar el layout forzado por
	# PanelContainer, pero se posicionan dentro de sus límites visuales.
	var transformacion_raiz := get_global_transform_with_canvas()
	var transformacion_ventana := ventana.get_global_transform_with_canvas()
	var origen_canvas := transformacion_ventana * Vector2.ZERO
	var esquina_canvas := transformacion_ventana * ventana.size
	var origen_local := transformacion_raiz.affine_inverse() * origen_canvas
	var esquina_local := transformacion_raiz.affine_inverse() * esquina_canvas
	if is_instance_valid(_crafting_button):
		_crafting_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_crafting_button.position = esquina_local - Vector2(FLOATING_ACCESS_SIZE.x + FLOATING_ACCESS_GAP, FLOATING_ACCESS_SIZE.y + FLOATING_ACCESS_BOTTOM_MARGIN)
		_crafting_button.size = FLOATING_ACCESS_SIZE
	if is_instance_valid(_profession_button):
		_profession_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_profession_button.position = esquina_local - Vector2(FLOATING_ACCESS_SIZE.x * 2.0 + FLOATING_ACCESS_GAP * 2.0, FLOATING_ACCESS_SIZE.y + FLOATING_ACCESS_BOTTOM_MARGIN)
		_profession_button.size = FLOATING_ACCESS_SIZE
	if is_instance_valid(_map_button):
		_map_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_map_button.position = esquina_local - Vector2(FLOATING_ACCESS_SIZE.x * 3.0 + FLOATING_ACCESS_GAP * 3.0, FLOATING_ACCESS_SIZE.y + FLOATING_ACCESS_BOTTOM_MARGIN)
		_map_button.size = FLOATING_ACCESS_SIZE
	if is_instance_valid(_relationships_button):
		_relationships_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_relationships_button.position = esquina_local - Vector2(FLOATING_ACCESS_SIZE.x * 4.0 + FLOATING_ACCESS_GAP * 4.0, FLOATING_ACCESS_SIZE.y + FLOATING_ACCESS_BOTTOM_MARGIN)
		_relationships_button.size = FLOATING_ACCESS_SIZE


func _cargar_textura_boton(ruta_imagen: String) -> Texture2D:
	if not FileAccess.file_exists(ruta_imagen):
		return null
	var bytes := FileAccess.get_file_as_bytes(ruta_imagen)
	if bytes.is_empty():
		return null
	var imagen := Image.new()
	if imagen.load_png_from_buffer(bytes) != OK:
		return null
	return ImageTexture.create_from_image(imagen)


func _abrir_profesiones() -> void:
	if not _profesiones_disponibles:
		return
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	var panel := get_node_or_null("Window/Margin/Column/Tabs/Profesiones")
	if not is_instance_valid(tabs) or not is_instance_valid(panel):
		push_warning("Inventario: no se encontró la pestaña Profesiones.")
		return
	cerrar_crafteo()
	tabs.current_tab = tabs.get_tab_idx_from_control(panel)
	if panel.has_method("actualizar"):
		panel.call("actualizar")
	_actualizar_visibilidad_accesos_flotantes()


func _abrir_mapa_desde_inventario() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	var panel := get_node_or_null("Window/Margin/Column/Tabs/Mapa")
	if not is_instance_valid(tabs) or not is_instance_valid(panel):
		return
	cerrar_crafteo()
	tabs.current_tab = tabs.get_tab_idx_from_control(panel)
	if panel.has_method("actualizar"):
		panel.call("actualizar")
	_actualizar_visibilidad_accesos_flotantes()


func _abrir_relaciones_desde_inventario() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	var panel := get_node_or_null("Window/Margin/Column/Tabs/Relaciones")
	if not is_instance_valid(tabs) or not is_instance_valid(panel):
		return
	cerrar_crafteo()
	tabs.current_tab = tabs.get_tab_idx_from_control(panel)
	if panel.has_method("actualizar"):
		panel.call("actualizar")
	_actualizar_visibilidad_accesos_flotantes()


func _al_cambiar_tab_inventario(_indice: int) -> void:
	_actualizar_visibilidad_accesos_flotantes()
	_actualizar_estado_controles_cierre()


func _actualizar_visibilidad_accesos_flotantes() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		return
	var tab_inventario := get_node_or_null("Window/Margin/Column/Tabs/Inventario")
	var mostrar := is_instance_valid(tab_inventario) and tabs.current_tab == tabs.get_tab_idx_from_control(tab_inventario)
	if is_instance_valid(_crafting_button):
		_crafting_button.visible = mostrar and _crafteo_disponible
	if is_instance_valid(_profession_button):
		_profession_button.visible = mostrar and _profesiones_disponibles
	if is_instance_valid(_map_button):
		_map_button.visible = mostrar and not _modo_historia
	if is_instance_valid(_relationships_button):
		_relationships_button.visible = mostrar and not _modo_historia


# API pública para que el flujo de historia o gameplay limite los accesos
# sin modificar la escena ni depender de los botones visuales.
func configurar_accesos_contexto(crafteo_habilitado: bool = true, profesiones_habilitadas: bool = true) -> void:
	_crafteo_disponible = crafteo_habilitado
	_profesiones_disponibles = profesiones_habilitadas
	_aplicar_disponibilidad_pestanas()


func establecer_crafteo_disponible(disponible: bool) -> void:
	_crafteo_disponible = disponible
	_aplicar_disponibilidad_pestanas()


func establecer_profesiones_disponibles(disponible: bool) -> void:
	_profesiones_disponibles = disponible
	_aplicar_disponibilidad_pestanas()


func _aplicar_disponibilidad_pestanas() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		_actualizar_visibilidad_accesos_flotantes()
		return
	var tab_inventario := get_node_or_null("Window/Margin/Column/Tabs/Inventario")
	var tab_crafteo := _crafting_panel
	var tab_profesiones := get_node_or_null("Window/Margin/Column/Tabs/Profesiones")
	var indice_crafteo := tabs.get_tab_idx_from_control(tab_crafteo) if is_instance_valid(tab_crafteo) else -1
	var indice_profesiones := tabs.get_tab_idx_from_control(tab_profesiones) if is_instance_valid(tab_profesiones) else -1
	var ocultar_tab_actual := (
		(not _crafteo_disponible and indice_crafteo >= 0 and tabs.current_tab == indice_crafteo)
		or (not _profesiones_disponibles and indice_profesiones >= 0 and tabs.current_tab == indice_profesiones)
	)
	# Cambiar primero a Inventario evita dejar el TabContainer mostrando una
	# página que acaba de ocultarse durante una escena o transición de historia.
	if ocultar_tab_actual and is_instance_valid(tab_inventario):
		tabs.current_tab = tabs.get_tab_idx_from_control(tab_inventario)
	if indice_crafteo >= 0:
		tabs.set_tab_hidden(indice_crafteo, not _crafteo_disponible)
	if indice_profesiones >= 0:
		tabs.set_tab_hidden(indice_profesiones, not _profesiones_disponibles)
	_actualizar_visibilidad_accesos_flotantes()


func abrir_crafteo() -> void:
	if not _crafteo_disponible:
		return
	if not is_instance_valid(_crafting_panel):
		_crear_acceso_crafteo()
	if not is_instance_valid(_crafting_panel):
		return
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		return
	tabs.current_tab = tabs.get_tab_idx_from_control(_crafting_panel)
	_actualizar_visibilidad_accesos_flotantes()
	if _crafting_panel.has_method("actualizar"):
		_crafting_panel.call("actualizar")


func cerrar_crafteo() -> void:
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	var tab_inventario := get_node_or_null("Window/Margin/Column/Tabs/Inventario")
	if is_instance_valid(tabs) and is_instance_valid(tab_inventario) and is_instance_valid(_crafting_panel):
		if tabs.current_tab == tabs.get_tab_idx_from_control(_crafting_panel):
			tabs.current_tab = tabs.get_tab_idx_from_control(tab_inventario)
	_actualizar_visibilidad_accesos_flotantes()
	get_viewport().gui_release_focus()


func _configurar_crafting() -> void:
	if not is_instance_valid(_crafting_panel):
		_crear_acceso_crafteo()
	if not is_instance_valid(_crafting_panel):
		push_warning("Inventario: no se pudo crear el panel de Crafteo.")
		return
	if _crafting_panel.has_method("configurar"):
		_crafting_panel.call("configurar", self, _world_items)
	else:
		push_warning("Inventario: el panel de Crafteo no tiene el método configurar().")


func serializar_estado_partida() -> Dictionary:
	var datos := inventory_controller.serializar()
	datos["mano_izquierda_activa"] = mano_izquierda_activa
	datos["mano_derecha_activa"] = mano_derecha_activa
	return datos


func cargar_estado_partida(datos: Dictionary) -> void:
	var items_variant: Variant = datos.get("items", [])
	var hotbar_variant: Variant = datos.get("hotbar_indices", [])
	var items: Array = items_variant as Array if items_variant is Array else []
	var hotbar: Array = hotbar_variant as Array if hotbar_variant is Array else []
	inventory_controller.configurar_items(items, hotbar)
	_normalizar_capacidades_runtime()
	# Los saves antiguos pueden conservar más ranuras que la capacidad base
	# visible. Reconstruir la cuadrícula permite acceder a todos los objetos.
	_crear_slots()

	var indice_activo := int(datos.get("indice_hotbar_activo", 0))
	if indice_activo >= 0 and indice_activo < hotbar_indices.size():
		inventory_controller.seleccionar_hotbar(indice_activo)

	mano_izquierda_activa = clampi(int(datos.get("mano_izquierda_activa", 0)), 0, 5)
	mano_derecha_activa = clampi(int(datos.get("mano_derecha_activa", 0)), 0, 5)

	var equipo_variant: Variant = datos.get("equipo", {})
	var equipo_guardado: Dictionary = equipo_variant as Dictionary if equipo_variant is Dictionary else {}
	inventory_controller.establecer_equipamiento(equipo_guardado)
	_sincronizar_armadura_visual()

	# El estado de runtime ya cambió; notificar a la hotbar/HUD después de
	# reconstruir los slots para que la carga no dependa de una interacción.
	actualizar()
	_actualizar_slots_equipamiento()
	inventory_changed.emit()
	_emitir_objeto_activo()
	call_deferred("_refrescar_interfaz_cargada")


func _refrescar_interfaz_cargada() -> void:
	if not is_inside_tree():
		return
	actualizar()
	_actualizar_slots_equipamiento()
	_emitir_objeto_activo()


func _normalizar_capacidades_runtime() -> void:
	# La capacidad pertenece a la configuración del inventario, no al archivo
	# de guardado. Una partida antigua o recién creada puede tener "items: []";
	# eso significa "sin objetos", no "0 slots".
	var capacidad := maxi(slot_count, 0)
	if items.size() < capacidad:
		items.resize(capacidad)

	# La hotbar nueva apunta exclusivamente a los seis espacios de mochila
	# (índices 6–11). Las partidas anteriores se normalizan sin descartar objetos.
	var indices_guardados := hotbar_indices.duplicate()
	hotbar_indices.resize(HOTBAR_SLOT_COUNT)
	for i in range(HOTBAR_SLOT_COUNT):
		var destino := 6 + i
		if i < indices_guardados.size() and int(indices_guardados[i]) >= 6 and int(indices_guardados[i]) <= 11:
			hotbar_indices[i] = int(indices_guardados[i])
		else:
			hotbar_indices[i] = destino if destino < items.size() else -1


func configurar_input_router(router: GameplayInputRouter) -> void:
	if router == null or not is_instance_valid(router):
		return
	var gate := GameplayInputGate.new()
	gate.configurar_router(router)
	inventory_controller.configurar_gate(gate)


func _actualizar_estado_controles_cierre() -> void:
	if not is_instance_valid(_zona_cierre_inventario):
		return
	if not _abierto or not visible:
		_zona_cierre_inventario.hide()
		return
	_actualizar_posicion_controles_cierre()
	var tabs := get_node_or_null("Window/Margin/Column/Tabs") as TabContainer
	if not is_instance_valid(tabs):
		_zona_cierre_inventario.hide()
		return
	var admin_tab := get_node_or_null("Window/Margin/Column/Tabs/Admin")
	var en_admin := is_instance_valid(admin_tab) and tabs.current_tab == tabs.get_tab_idx_from_control(admin_tab)
	# Admin conserva sus propios controles; la X compartida permanece visible
	# en Crafteo y en el resto de pestañas para volver al Inventario principal.
	_zona_cierre_inventario.visible = not en_admin
	if en_admin:
		return
	_boton_cerrar_inventario.visible = true


func _process(_delta: float) -> void:
	var inicio_usec := Time.get_ticks_usec()
	frame(_delta)
	_registrar_medicion_rendimiento("Inventory/Process", inicio_usec)


func frame(delta: float) -> void:
	_actualizar_estado_controles_cierre()



func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("inventory")
	add_child(inventory_controller)
	if not inventory_controller.mano_objeto_cambiado.is_connected(_al_cambio_mano_desde_controlador):
		inventory_controller.mano_objeto_cambiado.connect(_al_cambio_mano_desde_controlador)
	if not inventory_controller.inventario_cambio.is_connected(_al_cambio_inventario_desde_controlador):
		inventory_controller.inventario_cambio.connect(_al_cambio_inventario_desde_controlador)

	_inicializar_items()
	_inicializar_hotbar()
	_crear_slots()
	_crear_slots_equipamiento()
	_crear_selector_dones_inventario()
	delete_button.pressed.connect(_al_soltar_seleccionado)
	use_button.pressed.connect(_al_usar_seleccionado)
	equip_button.pressed.connect(_al_equipar_seleccionado)
	place_button.pressed.connect(_al_colocar_seleccionado)
	_inicializar_navegacion_tabs()
	_crear_controles_cierre_inventario()
	_crear_acceso_crafteo()
	_conectar_estado_auth_admin()
	_actualizar_admin_tab()
	_cargar_notas_historia()
	_limpiar_informacion()
	PIXEL_UI_THEME.apply(self, false)
	_aplicar_fondos_inventario()
	# En pantallas táctiles priorizamos objetivos de toque legibles antes que
	# conservar la escala ornamental de escritorio.
	if not get_viewport().size_changed.is_connected(_configurar_layout_inventario):
		get_viewport().size_changed.connect(_configurar_layout_inventario)
	if is_instance_valid(skin_preview_container) and not skin_preview_container.resized.is_connected(_programar_actualizacion_vista_personaje):
		skin_preview_container.resized.connect(_programar_actualizacion_vista_personaje)
	_configurar_layout_inventario()



func refresh_ui_theme() -> void:
	PIXEL_UI_THEME.apply(self, false, true)
	_aplicar_fondos_inventario()
	for child in stats_row.get_children():
		if child is Button:
			var etiqueta := child as Button
			etiqueta.add_theme_stylebox_override("normal", PIXEL_UI_THEME.button_surface_style())
			etiqueta.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
			etiqueta.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())


func _crear_selector_dones_inventario() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	var right_panel := get_node_or_null("Window/Margin/Column/Tabs/Inventario/InventoryContent/RightPanel") as VBoxContainer
	if not is_instance_valid(right_panel):
		return
	var system_node := get_node_or_null("/root/DonesSystem")
	_dones_system = system_node as DonesSystemService
	if not is_instance_valid(_dones_system):
		return

	var affinity_label := Label.new()
	affinity_label.text = "Tipo de Don"
	affinity_label.add_theme_font_size_override("font_size", 10)
	affinity_label.add_theme_color_override("font_color", Color(0.9, 0.79, 0.58, 1.0))
	right_panel.add_child(affinity_label)

	_selector_afinidad_dones = OptionButton.new()
	_selector_afinidad_dones.custom_minimum_size = Vector2(0, 26)
	_selector_afinidad_dones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selector_afinidad_dones.add_theme_font_size_override("font_size", 10)
	_selector_afinidad_dones.item_selected.connect(_al_seleccionar_afinidad_dones)
	right_panel.add_child(_selector_afinidad_dones)

	var slots := HBoxContainer.new()
	slots.name = "DonesSlots"
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", MENU_LAYOUT.SEPARACION_COMPACTA)
	right_panel.add_child(slots)

	for indice in range(1):
		var boton := Button.new()
		boton.name = "DonEquipado"
		boton.custom_minimum_size = Vector2(50, 50)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.focus_mode = Control.FOCUS_NONE
		boton.text = ""
		boton.pressed.connect(_al_pulsar_slot_don_inventario)
		PIXEL_UI_THEME.apply(boton, false)

		var icono := TextureRect.new()
		icono.name = "DonIcon"
		icono.custom_minimum_size = Vector2(26, 26)
		icono.set_anchors_preset(Control.PRESET_CENTER)
		icono.position = Vector2(-13, -13)
		icono.size = Vector2(26, 26)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icono.visible = false
		boton.add_child(icono)

		slots.add_child(boton)
		_botones_dones_inventario.append(boton)
		_iconos_dones_inventario.append(icono)

	if not _dones_system.estado_actualizado.is_connected(_actualizar_selector_dones_inventario):
		_dones_system.estado_actualizado.connect(_actualizar_selector_dones_inventario)
	if not _dones_system.catalogo_actualizado.is_connected(_actualizar_selector_dones_inventario):
		_dones_system.catalogo_actualizado.connect(_actualizar_selector_dones_inventario)
	_actualizar_selector_dones_inventario()


func _al_seleccionar_afinidad_dones(indice: int) -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	if not is_instance_valid(_dones_system) or indice < 0 or indice >= _ids_tipos_dones.size():
		return
	var tipo_id := _ids_tipos_dones[indice]
	if tipo_id != _dones_system.obtener_tipo_activo():
		_dones_system.cambiar_tipo(tipo_id)
	_actualizar_selector_dones_inventario()


func _al_pulsar_slot_don_inventario() -> void:
	if DONES_TEMPORALMENTE_DESACTIVADOS:
		return
	if not is_instance_valid(_dones_system):
		return
	_mostrar_menu_don_equipado()


func _mostrar_menu_don_equipado() -> void:
	if is_instance_valid(_menu_dones_slot):
		_menu_dones_slot.queue_free()
	_menu_dones_slot = PopupMenu.new()
	_menu_dones_slot.name = "MenuDonEquipado"
	_menu_dones_slot.add_theme_font_size_override("font_size", 10)
	_menu_dones_slot.id_pressed.connect(_al_seleccionar_accion_menu_dones)
	add_child(_menu_dones_slot)
	_siguiente_popup_don_id = 1

	_menu_dones_slot.add_item("Quitar Don equipado", 0)
	_menu_dones_slot.add_separator()
	var tipo_id := _dones_system.obtener_tipo_activo()
	for categoria in _dones_system.obtener_categorias(tipo_id):
		var dones_grupo: Array[Dictionary] = []
		for don in _dones_system.obtener_dones(str(categoria.get("id", ""))):
			var don_id := str(don.get("id", ""))
			if don_id.is_empty() or not _dones_system.esta_aprendido(don_id) or str(don.get("estado", "")) != "publicado":
				continue
			dones_grupo.append(don)
		if dones_grupo.is_empty():
			continue
		var submenu := PopupMenu.new()
		submenu.name = "GrupoDon%d" % _menu_dones_slot.get_child_count()
		submenu.add_theme_font_size_override("font_size", 10)
		submenu.id_pressed.connect(_al_seleccionar_don_menu)
		_menu_dones_slot.add_child(submenu)
		for don in dones_grupo:
			var don_id := str(don.get("id", ""))
			var item_id := _siguiente_popup_don_id
			_siguiente_popup_don_id += 1
			submenu.add_item(str(don.get("nombre", don_id)), item_id)
			submenu.set_item_metadata(submenu.get_item_index(item_id), don_id)
		_menu_dones_slot.add_submenu_item(str(categoria.get("nombre", "Grupo")), submenu.name)

	var boton := _botones_dones_inventario[0]
	var rect := boton.get_global_rect()
	_menu_dones_slot.position = Vector2i(roundi(rect.position.x), roundi(rect.position.y + rect.size.y))
	_menu_dones_slot.popup()


func _al_seleccionar_accion_menu_dones(id: int) -> void:
	if id == 0 and is_instance_valid(_dones_system):
		_dones_system.des_equipar_don()
		_actualizar_selector_dones_inventario()


func _al_seleccionar_don_menu(id: int) -> void:
	if not is_instance_valid(_menu_dones_slot) or not is_instance_valid(_dones_system):
		return
	for submenu_variant in _menu_dones_slot.get_children():
		if not submenu_variant is PopupMenu:
			continue
		var submenu := submenu_variant as PopupMenu
		var indice := submenu.get_item_index(id)
		if indice < 0:
			continue
		var don_id := str(submenu.get_item_metadata(indice))
		if not don_id.is_empty():
			_dones_system.asignar_don(don_id)
			_actualizar_selector_dones_inventario()
		return


func _actualizar_selector_dones_inventario() -> void:
	if not is_instance_valid(_dones_system) or not is_instance_valid(_selector_afinidad_dones):
		return
	var tipos := _dones_system.obtener_tipos()
	var opciones: Array[Dictionary] = []
	var orden := ["elementales", "oris", "pactos"]
	for clave in orden:
		for tipo in tipos:
			var id := str(tipo.get("id", "")).strip_edges()
			var nombre := str(tipo.get("nombre", "")).strip_edges().to_lower()
			if id.to_lower() == clave or nombre == clave:
				opciones.append(tipo)
				break

	_selector_afinidad_dones.clear()
	_ids_tipos_dones.clear()
	for tipo in opciones:
		var id := str(tipo.get("id", ""))
		var clave := str(tipo.get("nombre", id)).strip_edges().to_lower()
		var etiqueta := "Elemental" if clave == "elementales" or id.to_lower() == "elementales" else ("Orística" if clave == "oris" or id.to_lower() == "oris" else "Vínculos")
		_selector_afinidad_dones.add_item(etiqueta)
		_ids_tipos_dones.append(id)
		var indice := _ids_tipos_dones.size() - 1
		if id == _dones_system.obtener_tipo_activo():
			_selector_afinidad_dones.select(indice)

	for indice in range(1):
		var boton := _botones_dones_inventario[indice]
		var icono := _iconos_dones_inventario[indice]
		var don := _dones_system.obtener_don_equipado()
		icono.texture = null
		icono.visible = false
		boton.text = "" if don.is_empty() else str(don.get("nombre", ""))
		boton.add_theme_font_size_override("font_size", 9)
		if don.is_empty():
			boton.disabled = false
			continue
		var ruta := str(don.get("icono", "")).strip_edges()
		if not ruta.is_empty() and ResourceLoader.exists(ruta):
			var textura := load(ruta) as Texture2D
			if is_instance_valid(textura):
				icono.texture = textura
				icono.visible = true
				boton.text = ""
		boton.disabled = false


func _notificar_estado_barra_dones(inventario_abierto: bool) -> void:
	for barra in get_tree().get_nodes_in_group("dones_quickbar"):
		if is_instance_valid(barra) and barra.has_method("establecer_inventario_abierto"):
			barra.call("establecer_inventario_abierto", inventario_abierto)


func _al_cambio_mano_desde_controlador(
	mano: String,
	slot_index: int,
	datos: Dictionary
) -> void:
	var indice := inventory_controller.obtener_indice_mano_activa(mano)
	actualizar()
	if indice_seleccionado == indice:
		var actualizado := obtener_objeto(indice)
		if actualizado.is_empty():
			indice_seleccionado = -1
			objeto_seleccionado.clear()
			_limpiar_informacion()
		else:
			objeto_seleccionado = actualizado
			_mostrar_informacion()
	inventory_changed.emit()
	hand_item_changed.emit(mano, slot_index, datos.duplicate(true))
	_emitir_objeto_activo()


func _input(event: InputEvent) -> void:
	# En Android, tocar fuera de la ventana cierra el inventario.
	# Se consume el toque para evitar activar accidentalmente una acción del juego.
	if not OS.has_feature("android") or not _abierto or not visible:
		return
	var posicion_toque := Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		posicion_toque = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		posicion_toque = (event as InputEventMouseButton).position
	if posicion_toque == Vector2.INF:
		return
	var ventana := $Window as Control
	if not ventana.get_global_rect().has_point(posicion_toque):
		cerrar()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey

		if not key_event.pressed:
			return

		if key_event.echo:
			return

		if event.is_action_pressed("inventory"):
			toggle()
			get_viewport().set_input_as_handled()

		elif key_event.keycode == KEY_P:
			if GarliaAuth.es_admin():
				_abrir_panel_admin()
				get_viewport().set_input_as_handled()

		elif key_event.keycode == KEY_ESCAPE:
			if visible:
				cerrar()
				get_viewport().set_input_as_handled()


func _abrir_panel_admin() -> void:
	if not GarliaAuth.es_admin():
		return
	if not _abierto:
		abrir()
	var tabs := $Window/Margin/Column/Tabs as TabContainer
	var admin_tab := $Window/Margin/Column/Tabs/Admin as AdminInventory
	if not is_instance_valid(tabs) or not is_instance_valid(admin_tab):
		return
	cerrar_crafteo()
	_actualizar_admin_tab()
	admin_tab.abrir(_player)
	tabs.current_tab = tabs.get_tab_idx_from_control(admin_tab)
	_actualizar_visibilidad_accesos_flotantes()


func establecer_modo_historia(activo: bool) -> void:
	_modo_historia = activo
	if activo:
		var tabs := $Window/Margin/Column/Tabs as TabContainer
		tabs.current_tab = 0
	_actualizar_admin_tab()

func _cargar_notas_historia() -> void:
	if not is_instance_valid(_notas_texto):
		return
	_notas_texto.text = str(GameState.world_state.flags.get("historia_notas", ""))
	if not _notas_texto.text_changed.is_connected(_guardar_notas_historia):
		_notas_texto.text_changed.connect(_guardar_notas_historia)


func _guardar_notas_historia() -> void:
	if not is_instance_valid(_notas_texto):
		return
	GameState.world_state.flags["historia_notas"] = _notas_texto.text


func _conectar_estado_auth_admin() -> void:
	var callback := Callable(self, "_al_estado_auth_admin_cambiado")
	for nombre_senal in ["login_succeeded", "session_restored", "session_restore_finished", "logged_out"]:
		if GarliaAuth.has_signal(nombre_senal) and not GarliaAuth.is_connected(nombre_senal, callback):
			GarliaAuth.connect(nombre_senal, callback)


func _al_estado_auth_admin_cambiado(_perfil: Dictionary = {}) -> void:
	_actualizar_admin_tab()


func _actualizar_admin_tab() -> void:
	var admin_tab := get_node_or_null("Window/Margin/Column/Tabs/Admin") as AdminInventory
	var jugador := _player
	var mostrar: bool = GarliaAuth.es_admin()
	if not is_instance_valid(admin_tab):
		push_warning("Inventario: no se encontró la pestaña Admin; se omite su actualización.")
		return
	var tabs := $Window/Margin/Column/Tabs as TabContainer
	var indice_admin := tabs.get_tab_idx_from_control(admin_tab)
	if not mostrar and indice_admin >= 0 and tabs.current_tab == indice_admin:
		tabs.current_tab = 0
	admin_tab.visible = mostrar
	if mostrar:
		# El espacio administrativo se habilita únicamente con el rol Supabase.
		admin_tab.abrir(jugador)

func _notificar_estado_inventario_a_hogar(abierto: bool) -> void:
	for hogar in get_tree().get_nodes_in_group("hogar_zone"):
		if is_instance_valid(hogar) and hogar.has_method("establecer_inventario_abierto"):
			hogar.call("establecer_inventario_abierto", abierto)


func toggle() -> void:
	if _abierto:
		cerrar()
	else:
		abrir()


func _cerrar_dialogos_activos() -> void:
	for dialogo in get_tree().get_nodes_in_group("dialogue_system"):
		if is_instance_valid(dialogo) and dialogo.has_method("esta_abierto") and bool(dialogo.call("esta_abierto")):
			dialogo.call("cerrar")


func toggle_mapa() -> void:
	var tabs: TabContainer = $Window/Margin/Column/Tabs
	if _abierto and tabs.current_tab == 2:
		cerrar()
		return
	if not _abierto:
		_cerrando = false
		_cerrar_dialogos_activos()
		_abierto = true
		visible = true
		MENU_MOTION.mostrar($Window, $Dim)
		_notificar_estado_inventario_a_hogar(true)
		_notificar_estado_barra_dones(true)
		_actualizar_admin_tab()
	tabs.current_tab = 2
	actualizar()



func abrir() -> void:
	# El inventario tiene prioridad modal: cerrar el selector R antes de
	# mostrarlo para evitar que ambos paneles se superpongan o capturen entrada.
	for selector in get_tree().get_nodes_in_group("dones_selector"):
		if is_instance_valid(selector) and selector.has_method("cerrar"):
			selector.call("cerrar")
	_cerrar_dialogos_activos()
	_cerrando = false
	_abierto = true
	visible = true
	cerrar_crafteo()
	MENU_MOTION.mostrar($Window, $Dim)
	_actualizar_posicion_controles_cierre()
	_programar_actualizacion_vista_personaje()
	_notificar_estado_inventario_a_hogar(true)
	_notificar_estado_barra_dones(true)
	_actualizar_admin_tab()

	# Tab abre el inventario principal.
	# La pestaña Admin solo se abre al pulsar su botón.
	var tabs: TabContainer = $Window/Margin/Column/Tabs
	tabs.current_tab = 0
	_actualizar_estado_controles_cierre()

	actualizar()


func cerrar() -> void:
	if not _abierto or _cerrando:
		return
	_abierto = false
	_cerrando = true
	if is_instance_valid(_zona_cierre_inventario):
		_zona_cierre_inventario.hide()
	_notificar_estado_inventario_a_hogar(false)
	_notificar_estado_barra_dones(false)

	# Al cerrar, ningún control del inventario debe conservar el foco GUI.
	# Esto evita que un Button de equipamiento retenga la siguiente entrada
	# del ratón y bloquee el flujo normal de _unhandled_input del juego.
	get_viewport().gui_release_focus()
	_arrastre_indice = -1
	_arrastre_datos.clear()

	MENU_MOTION.ocultar($Window, $Dim, self, Callable(self, "_finalizar_cierre"))

	objeto_seleccionado.clear()
	indice_seleccionado = -1
	_actualizar_resaltado_seleccion()

	_limpiar_informacion()


func _finalizar_cierre() -> void:
	_cerrando = false


func esta_abierto() -> bool:
	# El inventario solo puede bloquear gameplay mientras su ventana
	# está realmente abierta. Esto evita que un estado interno antiguo
	# sobreviva si la escena/UI fue ocultada por otro sistema.
	if not visible:
		_abierto = false
		_cerrando = false
		return false

	return _abierto or _cerrando


func _inicializar_items() -> void:
	items.clear()
	items.resize(maxi(slot_count, 0))

	for i in range(items.size()):
		items[i] = {}


func _inicializar_hotbar() -> void:
	hotbar_indices.clear()

	for i in range(HOTBAR_SLOT_COUNT):
		var indice_mochila := 6 + i
		hotbar_indices.append(indice_mochila if indice_mochila < slot_count else -1)


func _aplicar_fondos_inventario() -> void:
	var estilo_boton := PIXEL_UI_THEME.button_surface_style()
	if estilo_boton == null:
		return

	# Cada grupo conserva su VBox y su Grid originales, pero queda contenido
	# en una superficie con el mismo acabado que los botones de la interfaz.
	for contenedor_variant in grid.get_children():
		var contenedor := contenedor_variant as Button
		if contenedor == null:
			continue
		for margen in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
			contenedor.add_theme_constant_override(margen, MENU_LAYOUT.MARGEN_INTERIOR_GRUPO)

	if is_instance_valid(detail_block):
		detail_block.add_theme_stylebox_override("panel", estilo_boton)
		detail_block.add_theme_constant_override("margin_left", MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_HORIZONTAL)
		detail_block.add_theme_constant_override("margin_top", MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_VERTICAL)
		detail_block.add_theme_constant_override("margin_right", MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_HORIZONTAL)
		detail_block.add_theme_constant_override("margin_bottom", MENU_LAYOUT.MARGEN_INTERIOR_DETALLE_VERTICAL)

	# El nombre y las etiquetas de categoría/modalidad usan la misma
	# superficie que los botones de la interfaz.
	for etiqueta_variant in [item_name, item_category]:
		var etiqueta := etiqueta_variant as Button
		if not is_instance_valid(etiqueta):
			continue
		etiqueta.flat = false
		etiqueta.add_theme_stylebox_override("normal", estilo_boton)
		etiqueta.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
		etiqueta.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())
		etiqueta.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		etiqueta.add_theme_constant_override("h_separation", 0)
		etiqueta.add_theme_constant_override("outline_size", 0)
	if is_instance_valid(item_icon_frame):
		item_icon_frame.add_theme_stylebox_override("panel", estilo_boton)
		for margen in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
			item_icon_frame.add_theme_constant_override(margen, MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO)
	if is_instance_valid(description_panel):
		description_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if is_instance_valid(skin_panel):
		skin_panel.add_theme_stylebox_override("panel", estilo_boton)
		for margen in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
			skin_panel.add_theme_constant_override(margen, MENU_LAYOUT.MARGEN_INTERIOR_COMPACTO)


func _crear_slots() -> void:
	for slot in slot_nodes:
		if is_instance_valid(slot):
			slot.queue_free()
	for child in grid.get_children():
		child.queue_free()

	slot_nodes.clear()
	_slot_grids.clear()

	var nombres_grupo := ["MANO IZQUIERDA", "MOCHILA", "MANO DERECHA"]
	var capacidad_visible := maxi(maxi(slot_count, 0), items.size())
	var cantidad_grupos := ceili(float(capacidad_visible) / 6.0)
	for grupo in range(cantidad_grupos):
		var panel_grupo := INVENTORY_GROUP_SCENE.instantiate() as VBoxContainer
		if panel_grupo == null:
			continue
		panel_grupo.name = "Grupo_" + str(grupo)
		panel_grupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel_grupo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		# La superficie de cada sección (mano izquierda, mochila y mano
		# derecha) usa el mismo control/estilo que un botón de la interfaz.
		# El fondo no captura el ratón: los slots interiores siguen siendo
		# los únicos elementos interactivos.
		var marco_grupo := Button.new()
		marco_grupo.name = "Marco_" + str(grupo)
		marco_grupo.text = ""
		marco_grupo.flat = false
		marco_grupo.focus_mode = Control.FOCUS_NONE
		marco_grupo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco_grupo.custom_minimum_size = Vector2(136.0, 120.0)
		marco_grupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		marco_grupo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		marco_grupo.add_theme_stylebox_override("normal", PIXEL_UI_THEME.button_surface_style())
		marco_grupo.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
		marco_grupo.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())
		marco_grupo.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		grid.add_child(marco_grupo)
		panel_grupo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel_grupo.offset_left = 5.0
		panel_grupo.offset_top = 5.0
		panel_grupo.offset_right = -5.0
		panel_grupo.offset_bottom = -5.0
		marco_grupo.add_child(panel_grupo)

		var titulo := panel_grupo.get_node("Title") as Label
		var rejilla := panel_grupo.get_node("Slots") as GridContainer
		if titulo == null or rejilla == null:
			push_error("Inventory: inventory_group.tscn no contiene Title y Slots.")
			continue
		if grupo < nombres_grupo.size():
			titulo.text = nombres_grupo[grupo]
		else:
			titulo.text = "RESERVA " + str(grupo - 2)
		_slot_grids.append(rejilla)

	for visual_index in range(capacidad_visible):
		var slot_node := SLOT_SCENE.instantiate()
		if not slot_node is Button:
			continue
		var slot := slot_node as Button
		var indice_datos := visual_index
		slot.set_meta("inventory_index", indice_datos)
		var grupo := int(visual_index / 6)
		if grupo < 0 or grupo >= _slot_grids.size():
			slot.queue_free()
			continue
		_slot_grids[grupo].add_child(slot)

		if slot.has_signal("seleccionado"):
			slot.connect("seleccionado", _al_seleccionar_slot)
		if slot.has_signal("arrastre_iniciado"):
			slot.connect("arrastre_iniciado", _al_iniciar_arrastre)
		if slot.has_signal("arrastre_recibido"):
			slot.connect("arrastre_recibido", _al_recibir_arrastre)
		slot_nodes.append(slot)

	actualizar()


func actualizar() -> void:
	for slot in slot_nodes:
		var indice_datos := _indice_datos_de_slot(slot)
		if indice_datos < 0 or indice_datos >= items.size():
			slot.limpiar()
			continue
		if items[indice_datos].is_empty():
			slot.limpiar()
		else:
			# Resolver nombre, descripción y categoría desde el catálogo cuando
			# la partida solo conserva item_id.
			slot.configurar(_enriquecer_datos_objeto(items[indice_datos]))


func _indice_datos_desde_visual(visual_index: int) -> int:
	# El orden de almacenamiento coincide con los grupos visibles: 6 por grupo.
	return visual_index


func _indice_datos_de_slot(slot: Button) -> int:
	if slot != null and slot.has_meta("inventory_index"):
		return int(slot.get_meta("inventory_index"))
	return -1


func _actualizar_resaltado_seleccion() -> void:
	for slot_variant in slot_nodes:
		var slot := slot_variant as InventorySlot
		if slot == null:
			continue
		slot.establecer_seleccionado(
			_indice_datos_de_slot(slot) == indice_seleccionado
		)


func _al_recibir_arrastre(slot: Button, datos_arrastre: Dictionary) -> void:
	# Este controlador solo acepta movimientos originados en el inventario
	# del jugador; los contenedores externos gestionan sus propias transferencias.
	if str(datos_arrastre.get("contenedor", "jugador")) != "jugador":
		return
	var indice_destino: int = _indice_datos_de_slot(slot)
	var indice_origen: int = int(datos_arrastre.get("indice", -1))
	if indice_origen < 0 or indice_destino < 0 or indice_origen == indice_destino:
		return
	if not inventory_controller.intercambiar_o_apilar(indice_origen, indice_destino):
		return

	# La selección nunca debe conservar datos antiguos tras un intercambio,
	# apilado o movimiento de objetos.
	if indice_seleccionado == indice_origen and items[indice_origen].is_empty():
		indice_seleccionado = indice_destino
	actualizar()
	_actualizar_resaltado_seleccion()
	if indice_seleccionado >= 0:
		seleccionar_slot(indice_seleccionado)
	inventory_changed.emit()
	_emitir_objeto_activo()

func _al_iniciar_arrastre(slot: Button, datos: Dictionary) -> void:
	_arrastre_indice = _indice_datos_de_slot(slot)
	_arrastre_datos = datos.duplicate(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and _abierto:
		_abierto = false
		_arrastre_indice = -1
		_arrastre_datos.clear()
		_notificar_estado_barra_dones(false)
		get_viewport().gui_release_focus()
		return

	if what != NOTIFICATION_DRAG_END:
		return

	if _arrastre_indice < 0 or _arrastre_datos.is_empty():
		return

	var indice := _arrastre_indice
	_arrastre_indice = -1
	_arrastre_datos.clear()

	if get_viewport().gui_is_drag_successful():
		return

	if not visible:
		return

	_soltar_objeto_al_mundo(indice)


func _soltar_objeto_al_mundo(indice: int) -> void:
	_soltar_objeto_en_posicion(indice, get_global_mouse_position())


func _soltar_objeto_en_posicion(
	indice: int,
	posicion: Vector2
) -> bool:
	var world_items: GarliaWorldItems = _world_items
	if world_items == null:
		print("Inventory: no se encontró GarliaWorldItems para soltar el objeto.")
		return false

	# La transacción pertenece al controller; esta capa solo refresca la UI.
	if not inventory_controller.soltar_objeto_al_mundo(
		indice,
		posicion,
		world_items
	):
		print("Inventory: no se pudo crear el objeto en el mundo; se conserva en inventario.")
		return false

	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true


func _al_seleccionar_slot(slot: Button) -> void:
	var indice := _indice_datos_de_slot(slot)

	if indice < 0:
		return

	seleccionar_slot(indice)


func seleccionar_slot(indice: int) -> void:
	if indice < 0:
		indice_seleccionado = -1
		objeto_seleccionado.clear()
		_actualizar_resaltado_seleccion()
		_limpiar_informacion()
		inventory_selection_changed.emit(
			-1,
			{}
		)
		return

	if indice >= items.size():
		return

	indice_seleccionado = indice
	_actualizar_resaltado_seleccion()

	# Las ranuras de los grupos laterales representan directamente las manos.
	# Al seleccionar una, también pasa a ser la ranura activa de Q o E para que
	# el HUD refleje el cambio inmediatamente. La mochila (6–11) no altera manos.
	if indice < 6:
		seleccionar_slot_mano("izquierda", indice)
	elif indice >= 12 and indice < 18:
		seleccionar_slot_mano("derecha", indice - 12)

	if items[indice].is_empty():
		objeto_seleccionado.clear()

		_limpiar_informacion()

		inventory_selection_changed.emit(
			indice,
			{}
		)

		return

	objeto_seleccionado = items[indice].duplicate(true)

	_mostrar_informacion()

	inventory_selection_changed.emit(
		indice,
		objeto_seleccionado.duplicate(true)
	)


func _crear_slots_equipamiento() -> void:
	for child in equipment_slots.get_children():
		child.queue_free()

	var configuracion := [
		["cabeza", "CABEZA"],
		["torso", "TORSO"],
		["pies", "PIES"]
	]

	for entrada in configuracion:
		var slot := EQUIPMENT_SLOT_SCENE.instantiate() as InventoryEquipmentSlot
		if slot == null:
			continue
		equipment_slots.add_child(slot)
		PIXEL_UI_THEME.apply(slot, false)
		slot.configurar(str(entrada[0]), str(entrada[1]))
		slot.objeto_equipado.connect(_al_equipar_objeto)
		slot.objeto_desequipado.connect(_al_desequipar_objeto)


func _al_equipar_objeto(slot: Button, objeto: Dictionary) -> void:
	if objeto.is_empty():
		return
	var source_index := _buscar_indice_objeto(objeto)
	if source_index < 0:
		return
	var equipment_slot := slot as InventoryEquipmentSlot
	if equipment_slot == null:
		return
	var clave: String = equipment_slot.obtener_clave()
	if clave.is_empty():
		return
	if inventory_controller.equipar_desde_inventario(clave, source_index, objeto):
		# El runtime conserva el objeto canónico del slot, no la copia que la
		# interfaz pudo capturar antes de una actualización del inventario.
		_actualizar_slots_equipamiento()
		_sincronizar_armadura_visual()
		actualizar()
		inventory_changed.emit()
		_emitir_objeto_activo()


func _al_desequipar_objeto(slot: Button, objeto: Dictionary) -> void:
	if objeto.is_empty():
		return
	var equipment_slot := slot as InventoryEquipmentSlot
	if equipment_slot == null:
		return
	var clave: String = equipment_slot.obtener_clave()
	if clave.is_empty():
		return
	if not inventory_controller.desequipar_a_inventario(clave):
		print("Inventory: no hay espacio para desequipar → ", str(objeto.get("nombre", "Objeto")))
		return
	equipment_slot.limpiar_objeto()
	_sincronizar_armadura_visual()
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()


func _actualizar_slots_equipamiento() -> void:
	for child in equipment_slots.get_children():
		var slot := child as InventoryEquipmentSlot
		if slot == null:
			continue

		var clave_slot: String = slot.obtener_clave()
		var objeto: Dictionary = obtener_objeto_equipado(clave_slot)

		if objeto.is_empty():
			slot.limpiar_objeto()
			continue

		slot.configurar_objeto(objeto)


func obtener_equipamiento() -> Dictionary:
	return inventory_controller.obtener_equipamiento()

func obtener_objeto_equipado(clave: String = "torso") -> Dictionary:
	return inventory_controller.obtener_objeto_equipado(clave)

func consumir_durabilidad_equipo(clave: String = "torso") -> bool:
	var resultado: bool = inventory_controller.consumir_durabilidad_equipo(clave)
	if resultado:
		actualizar()
		_actualizar_slots_equipamiento()
		inventory_changed.emit()
	return resultado


func _buscar_indice_objeto(objeto: Dictionary) -> int:
	var id := str(objeto.get("id", "")).strip_edges()
	if id.is_empty():
		id = str(objeto.get("item_id", "")).strip_edges()
	for i in range(items.size()):
		if items[i].is_empty():
			continue
		var item_id := str(items[i].get("id", "")).strip_edges()
		if item_id.is_empty():
			item_id = str(items[i].get("item_id", "")).strip_edges()
		if not id.is_empty():
			if id == item_id:
				return i
			continue
		# Solo recurrir al nombre cuando ambos objetos carecen de identidad.
		if item_id.is_empty() and str(items[i].get("nombre", "")) == str(objeto.get("nombre", "")):
			return i
	return -1


func _al_eliminar_seleccionado() -> void:
	if indice_seleccionado < 0:
		return

	if quitar_objeto(indice_seleccionado):
		print("Inventory: objeto eliminado.")


func _mostrar_informacion() -> void:
	detail_block.visible = true
	objeto_seleccionado = _enriquecer_datos_objeto(objeto_seleccionado)
	var nombre := str(objeto_seleccionado.get("nombre", "Objeto"))
	var lineas: PackedStringArray = []
	var descripcion := str(objeto_seleccionado.get("descripcion", "")).strip_edges()
	if not descripcion.is_empty():
		lineas.append(descripcion)

	var cantidad := int(objeto_seleccionado.get("cantidad", 1))
	if cantidad > 1:
		lineas.append("×%d" % cantidad)

	item_name.text = nombre
	var categoria := _obtener_categoria_objeto(objeto_seleccionado)
	if not categoria.is_empty():
		item_category.text = str(categoria.get("nombre", "Sin categoría")).to_upper()
		item_category.tooltip_text = ""
		item_category.visible = true
	else:
		item_category.text = ""
		item_category.tooltip_text = ""
		item_category.visible = false

	_actualizar_datos_visuales_objeto(objeto_seleccionado)
	item_description.text = "\n".join(lineas)
	item_description.visible = not lineas.is_empty()
	description_panel.visible = not lineas.is_empty()

	var propiedades_variant: Variant = objeto_seleccionado.get("propiedades_game", {})
	var propiedades: Dictionary = propiedades_variant if propiedades_variant is Dictionary else {}
	var tipo := str(objeto_seleccionado.get("tipo", "")).strip_edges().to_lower()
	var tipo_objeto_variant: Variant = objeto_seleccionado.get("tipo_objeto", {})
	if tipo.is_empty() and tipo_objeto_variant is Dictionary:
		tipo = str((tipo_objeto_variant as Dictionary).get("categoria_canonica", "")).to_lower()

	var tiene_uso := _objeto_tiene_uso_valido(objeto_seleccionado)
	var categoria_clave := _obtener_clave_categoria_objeto(objeto_seleccionado)
	var es_alimento := categoria_clave == "alimentos_bebidas"
	use_button.text = "COMER" if es_alimento else "USAR"
	var es_armadura := tipo == "armadura" and not str(propiedades.get("ranura_equipamiento", "")).strip_edges().is_empty()
	var es_colocable := _world_items != null and is_instance_valid(_world_items) and _world_items.es_objeto_colocable(objeto_seleccionado)
	use_button.visible = tiene_uso or es_alimento
	use_button.disabled = not tiene_uso or _player == null or not is_instance_valid(_player)
	equip_button.visible = es_armadura
	equip_button.disabled = not es_armadura
	place_button.visible = es_colocable
	place_button.disabled = not es_colocable or _player == null or not is_instance_valid(_player)
	delete_button.text = "SOLTAR"
	delete_button.disabled = indice_seleccionado < 0 or _world_items == null or not is_instance_valid(_world_items) or _player == null or not is_instance_valid(_player)
	delete_button.visible = true

	var textura: Texture2D = ItemIconResolver.obtener_icono(objeto_seleccionado)
	item_icon.texture = textura
	item_icon.visible = textura != null


func _actualizar_datos_visuales_objeto(objeto: Dictionary) -> void:
	for hijo in stats_row.get_children():
		hijo.queue_free()

	var categoria_clave := _obtener_clave_categoria_objeto(objeto)
	var tipo := str(objeto.get("tipo", "")).strip_edges().to_lower()
	var tipo_objeto_variant: Variant = objeto.get("tipo_objeto", {})
	if tipo.is_empty() and tipo_objeto_variant is Dictionary:
		tipo = str((tipo_objeto_variant as Dictionary).get("categoria_canonica", "")).strip_edges().to_lower()

	# La categoría determina qué familia de estadísticas corresponde mostrar.
	# Los valores siguen procediendo de las propiedades reales del objeto.
	var es_alimento_o_preparado := categoria_clave in [
		"alimentos_bebidas",
		"medicina_preparados"
	]
	if es_alimento_o_preparado or tipo in ["consumible", "pocion", "poción"]:
		var efectos := _obtener_efectos_consumible(objeto)
		if int(efectos.get("vida", 0)) > 0:
			_agregar_dato_visual("slot_life", int(efectos["vida"]))
		if int(efectos.get("eterium", 0)) > 0:
			_agregar_dato_visual("slot_eterium", int(efectos["eterium"]))
		return

	# La categoría general de armas y combate también activa sus datos
	# ofensivos; CombatItemResolver aporta los valores y modalidad efectivos.
	if categoria_clave == "armas_combate" or CombatItemResolver.es_arma(objeto):
		var combat_system := get_node_or_null("/root/Main/Systems/CombatSystem")
		var danio_defecto := 8
		var alcance_defecto := 64.0
		if is_instance_valid(combat_system):
			danio_defecto = int(combat_system.get("danio_arma_defecto"))
			alcance_defecto = float(combat_system.get("alcance_arma"))
		var danio := CombatItemResolver.obtener_danio_arma(objeto, danio_defecto)
		var alcance := CombatItemResolver.obtener_alcance_arma(objeto, alcance_defecto)
		if danio > 0:
			_agregar_dato_visual("slot_damage", danio)
		if alcance > 0.0:
			_agregar_dato_visual("slot_area", int(round(alcance)))
		var modalidad := "A DISTANCIA" if CombatItemResolver.obtener_modo_ataque(objeto) == "distancia" else "CUERPO A CUERPO"
		_agregar_etiqueta_modalidad(modalidad)


func _obtener_clave_categoria_objeto(objeto: Dictionary) -> String:
	var categoria := _obtener_categoria_objeto(objeto)
	var clave := str(
		categoria.get(
			"clave",
			categoria.get("categoria_clave", objeto.get("categoria_clave", ""))
		)
	).strip_edges().to_lower()
	if not clave.is_empty():
		return clave

	var categoria_directa: Variant = objeto.get("categoria", "")
	if categoria_directa is String:
		return str(categoria_directa).strip_edges().to_lower()
	if categoria_directa is Dictionary:
		var categoria_dict := categoria_directa as Dictionary
		return str(
			categoria_dict.get(
				"clave",
				categoria_dict.get("categoria_clave", categoria_dict.get("slug", ""))
			)
		).strip_edges().to_lower()
	return str(objeto.get("categoria_clave", "")).strip_edges().to_lower()


func _obtener_efectos_consumible(objeto: Dictionary) -> Dictionary:
	var resultado := {"vida": 0, "eterium": 0}
	var propiedades_variant: Variant = objeto.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return resultado
	var uso_variant: Variant = (propiedades_variant as Dictionary).get("uso", {})
	if not uso_variant is Dictionary:
		return resultado
	var uso := uso_variant as Dictionary
	if not bool(uso.get("permitido", true)):
		return resultado

	var efectos_variant: Variant = uso.get("efectos", null)
	var efectos: Array = efectos_variant as Array if efectos_variant is Array else [uso]
	for efecto_variant in efectos:
		if not efecto_variant is Dictionary:
			continue
		var efecto := efecto_variant as Dictionary
		var recurso := str(efecto.get("recurso", efecto.get("efecto", ""))).strip_edges().to_lower()
		var magnitud_variant: Variant = efecto.get("magnitud", efecto.get("cantidad", 0))
		if not (magnitud_variant is int or magnitud_variant is float):
			continue
		var magnitud := maxi(0, int(magnitud_variant))
		if recurso in ["vida", "salud", "health"]:
			resultado["vida"] = int(resultado["vida"]) + magnitud
		elif recurso in ["eterium", "mana"]:
			resultado["eterium"] = int(resultado["eterium"]) + magnitud
	return resultado


func _agregar_dato_visual(nombre_sprite: String, valor: int) -> void:
	var textura_variant: Variant = PIXEL_UI_THEME.theme_texture(nombre_sprite + ".png")
	if not textura_variant is Texture2D:
		push_warning("Inventario: no existe el recurso importado para el sprite de dato " + nombre_sprite)
		return
	var textura := textura_variant as Texture2D

	# El sprite dibujado por el usuario ya incluye el fondo y el símbolo.
	# Se usa como fondo completo; no se genera un segundo panel ni otro icono.
	var marco := Control.new()
	marco.custom_minimum_size = Vector2(42, 24)
	marco.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var fondo := TextureRect.new()
	fondo.texture = textura
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_child(fondo)

	var etiqueta := Label.new()
	etiqueta.text = str(valor)
	etiqueta.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	etiqueta.offset_left = -22
	etiqueta.offset_right = -3
	etiqueta.offset_top = 0
	etiqueta.offset_bottom = 0
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.add_theme_color_override("font_color", Color(0.98, 0.91, 0.78, 1.0))
	etiqueta.add_theme_font_size_override("font_size", 11)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_child(etiqueta)
	stats_row.add_child(marco)

func _agregar_etiqueta_modalidad(texto: String) -> void:
	var etiqueta := Button.new()
	etiqueta.text = texto
	etiqueta.custom_minimum_size = Vector2(0, 24)
	etiqueta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	etiqueta.focus_mode = Control.FOCUS_NONE
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.add_theme_color_override("font_color", Color(0.91, 0.82, 0.67, 1.0))
	etiqueta.add_theme_font_size_override("font_size", 9)
	etiqueta.add_theme_stylebox_override("normal", PIXEL_UI_THEME.button_surface_style())
	etiqueta.add_theme_stylebox_override("hover", PIXEL_UI_THEME.button_hover_style())
	etiqueta.add_theme_stylebox_override("pressed", PIXEL_UI_THEME.button_pressed_style())
	etiqueta.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	stats_row.add_child(etiqueta)


func _objeto_tiene_uso_valido(objeto: Dictionary) -> bool:
	var datos := _enriquecer_datos_objeto(objeto)
	return inventory_controller.tiene_uso_valido(datos)


func _al_usar_seleccionado() -> void:
	if indice_seleccionado < 0 or _player == null or not is_instance_valid(_player):
		return
	# Las semillas se plantan desde el botón Usar del inventario. El bancal
	# más cercano debe estar vacío y dentro del alcance del personaje.
	var datos_uso := _enriquecer_datos_objeto(obtener_objeto(indice_seleccionado))
	if _es_semilla_vivero(datos_uso):
		if _intentar_plantar_semilla(datos_uso):
			_refrescar_objeto_seleccionado()
		return
	# La acción desde el inventario es explícita y no debe quedar bloqueada
	# por el GameplayInputGate que el propio menú mantiene activo.
	if inventory_controller.usar_objeto_desde_ui(indice_seleccionado, _player, datos_uso):
		_refrescar_objeto_seleccionado()


func _es_semilla_vivero(datos: Dictionary) -> bool:
	var item_id := str(datos.get("item_id", datos.get("id", ""))).strip_edges()
	return item_id in [
		"b1000000-0000-4000-8000-000000000001",
		"b1000000-0000-4000-8000-000000000002",
		"b1000000-0000-4000-8000-000000000003"
	]


func _intentar_plantar_semilla(datos: Dictionary) -> bool:
	var bancales := get_tree().get_nodes_in_group("interactable")
	var candidatos: Array[Node] = []
	for nodo in bancales:
		if not is_instance_valid(nodo) or not nodo.has_method("plantar_semilla"):
			continue
		if not nodo is Node2D:
			continue
		if _player.global_position.distance_to((nodo as Node2D).global_position) <= 82.0:
			candidatos.append(nodo)
	candidatos.sort_custom(func(a: Node, b: Node) -> bool:
		return _player.global_position.distance_squared_to((a as Node2D).global_position) < _player.global_position.distance_squared_to((b as Node2D).global_position)
	)
	for bancal in candidatos:
		if bool(bancal.call("plantar_semilla", datos, self, indice_seleccionado, _player)):
			return true
	if candidatos.is_empty():
		Events.notification_pushed.emit("Acércate a un bancal vacío del vivero para plantar.")
	else:
		Events.notification_pushed.emit("No hay bancales vacíos cerca.")
	return false


func _al_soltar_seleccionado() -> void:
	if indice_seleccionado < 0 or _player == null or not is_instance_valid(_player):
		return
	var posicion := _player.global_position + Vector2(28.0, 0.0)
	if _soltar_objeto_en_posicion(indice_seleccionado, posicion):
		_refrescar_objeto_seleccionado()


func _al_equipar_seleccionado() -> void:
	if indice_seleccionado < 0:
		return
	var propiedades_variant: Variant = objeto_seleccionado.get("propiedades_game", {})
	if not propiedades_variant is Dictionary:
		return
	var ranura := str((propiedades_variant as Dictionary).get("ranura_equipamiento", "")).strip_edges().to_lower()
	for slot_variant in equipment_slots.get_children():
		if not slot_variant is InventoryEquipmentSlot:
			continue
		var slot := slot_variant as InventoryEquipmentSlot
		if slot.obtener_clave() == ranura:
			_al_equipar_objeto(slot, objeto_seleccionado)
			_refrescar_objeto_seleccionado()
			return


func _al_colocar_seleccionado() -> void:
	if indice_seleccionado < 0 or _player == null or not is_instance_valid(_player):
		return
	if _world_items == null or not is_instance_valid(_world_items):
		return
	if not inventory_controller.colocar_objeto_desde_ui(
		indice_seleccionado,
		_player.global_position + Vector2(28.0, 0.0),
		_world_items
	):
		return
	# Una sola actualización y emisión: el refresco sincroniza la cuadrícula,
	# el detalle, la hotbar y el objeto activo.
	_refrescar_objeto_seleccionado()


func _refrescar_objeto_seleccionado() -> void:
	if indice_seleccionado < 0 or indice_seleccionado >= items.size() or items[indice_seleccionado].is_empty():
		seleccionar_slot(-1)
		actualizar()
		return
	objeto_seleccionado = items[indice_seleccionado].duplicate(true)
	actualizar()
	_mostrar_informacion()
	inventory_changed.emit()
	_emitir_objeto_activo()


func _al_catalogo_items_cargado(_catalogo: Array) -> void:
	# Las partidas pueden abrir el inventario antes de que Supabase termine
	# de entregar el catálogo; refrescar los slots y el detalle al recibirlo.
	if not is_inside_tree():
		return
	actualizar()
	if indice_seleccionado >= 0 and indice_seleccionado < items.size() and not items[indice_seleccionado].is_empty():
		objeto_seleccionado = _enriquecer_datos_objeto(items[indice_seleccionado])
		_mostrar_informacion()


func _enriquecer_datos_objeto(datos: Dictionary) -> Dictionary:
	var resultado := datos.duplicate(true)
	if _world_items == null or not is_instance_valid(_world_items):
		return resultado
	var item_id := str(resultado.get("item_id", resultado.get("id", ""))).strip_edges()
	var canonico: Dictionary = {}
	if not item_id.is_empty():
		canonico = _world_items.buscar_item_por_id(item_id)
	if canonico.is_empty():
		canonico = _world_items.buscar_item_por_nombre(str(resultado.get("nombre", "")))
	if canonico.is_empty():
		return resultado
	# Las partidas antiguas pueden guardar solo la identidad del objeto.
	# Completar los campos de gameplay desde items_game permite que la UI y
	# el consumo lean siempre las propiedades canónicas actuales.
	for clave in ["nombre", "descripcion", "descripcion_detallada", "origen", "propiedades_game", "categoria", "categoria_clave", "tipo", "tipo_objeto", "max_stack"]:
		if not canonico.has(clave):
			continue
		var valor_actual: Variant = resultado.get(clave, null)
		var valor_canonico: Variant = canonico[clave]
		if clave == "propiedades_game" and valor_canonico is Dictionary:
			var propiedades_combinadas := (valor_canonico as Dictionary).duplicate(true)
			if valor_actual is Dictionary:
				for propiedad in (valor_actual as Dictionary).keys():
					if not propiedades_combinadas.has(propiedad):
						propiedades_combinadas[propiedad] = (valor_actual as Dictionary)[propiedad]
			resultado[clave] = propiedades_combinadas
			continue
		var esta_vacio: bool = valor_actual == null
		if valor_actual is String:
			var texto_actual := str(valor_actual).strip_edges()
			esta_vacio = texto_actual.is_empty()
			if clave == "nombre" and texto_actual.to_lower() == "objeto":
				esta_vacio = true
		elif valor_actual is Dictionary:
			esta_vacio = (valor_actual as Dictionary).is_empty()
		elif valor_actual is Array:
			esta_vacio = (valor_actual as Array).is_empty()
		if esta_vacio:
			resultado[clave] = valor_canonico.duplicate(true) if valor_canonico is Dictionary or valor_canonico is Array else valor_canonico
	return resultado


func _obtener_categoria_objeto(datos: Dictionary) -> Dictionary:
	var enriquecido := _enriquecer_datos_objeto(datos)
	var categoria_variant: Variant = enriquecido.get("categoria", {})
	if categoria_variant is Dictionary and not (categoria_variant as Dictionary).is_empty():
		return (categoria_variant as Dictionary).duplicate(true)

	if _world_items != null and is_instance_valid(_world_items):
		var item_id := str(datos.get("item_id", datos.get("id", ""))).strip_edges()
		if not item_id.is_empty():
			var catalogo_item := _world_items.buscar_item_por_id(item_id)
			var categoria_catalogo: Variant = catalogo_item.get("categoria", {})
			if categoria_catalogo is Dictionary:
				return (categoria_catalogo as Dictionary).duplicate(true)
	return {}


func _limpiar_informacion() -> void:
	# La base de detalles permanece visible aunque todavía no haya un objeto seleccionado.
	detail_block.visible = true
	item_name.text = ""
	item_category.text = ""
	item_category.tooltip_text = ""
	item_category.visible = false
	for hijo in stats_row.get_children():
		hijo.queue_free()
	item_description.text = ""
	item_description.visible = false
	item_icon.texture = null
	item_icon.visible = false
	delete_button.disabled = true
	delete_button.visible = false
	use_button.visible = false
	equip_button.visible = false
	place_button.visible = false


func agregar_objeto(datos_objeto: Dictionary) -> bool:
	if not ItemIconResolver.tiene_icono(datos_objeto):
		push_warning("Inventario: no se agregó el objeto porque todavía no tiene sprite → " + str(datos_objeto.get("nombre", "Objeto")))
		return false
	var resultado: bool = inventory_controller.agregar_objeto(datos_objeto)
	if resultado:
		actualizar()
		inventory_changed.emit()
		_emitir_objeto_activo()
	return resultado

func agregar_objeto_desde_ui(datos_objeto: Dictionary) -> bool:
	if not ItemIconResolver.tiene_icono(datos_objeto):
		push_warning("Inventario: no se agregó el objeto porque todavía no tiene sprite → " + str(datos_objeto.get("nombre", "Objeto")))
		return false
	var resultado: bool = inventory_controller.agregar_objeto_desde_ui(datos_objeto)
	if resultado:
		actualizar()
		inventory_changed.emit()
		_emitir_objeto_activo()
	return resultado

func fabricar(ingredientes: Array, resultado: Dictionary) -> bool:
	if not ItemIconResolver.tiene_icono(resultado):
		return false
	if not inventory_controller.fabricar_desde_ui(ingredientes, resultado):
		return false
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true


## Penalización de una estación: consume ingredientes sin crear un resultado.
## La señal del controlador mantiene sincronizados los slots y la hotbar.
func consumir_ingredientes_desde_ui(ingredientes: Array) -> bool:
	return inventory_controller.consumir_ingredientes_desde_ui(ingredientes)


func usar_objeto_activo(usuario: Player = null) -> bool:
	return usar_objeto_en_indice(obtener_indice_inventario_hotbar(indice_hotbar_activo), usuario)


func usar_objeto_mano(mano: String, usuario: Player = null) -> bool:
	var actor := usuario if usuario != null else _player
	var datos_uso := _enriquecer_datos_objeto(inventory_controller.obtener_objeto_mano_activa(mano))
	if not inventory_controller.usar_objeto_mano(mano, actor, datos_uso):
		return false
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true


func puede_consumir_alimento_en_mano(mano: String) -> bool:
	if mano not in ["izquierda", "derecha"]:
		return false
	var objeto := _enriquecer_datos_objeto(inventory_controller.obtener_objeto_mano_activa(mano))
	if objeto.is_empty() or _obtener_clave_categoria_objeto(objeto) != "alimentos_bebidas":
		return false
	return _objeto_tiene_uso_valido(objeto)


func usar_objeto_en_indice(indice: int, usuario: Player = null) -> bool:
	var actor := usuario if usuario != null else _player
	if not inventory_controller.usar_objeto_en_indice(indice, actor):
		return false
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true


func consumir_objeto_activo(cantidad: int = 1) -> bool:
	return quitar_cantidad(obtener_indice_inventario_hotbar(indice_hotbar_activo), maxi(1, cantidad))


func consumir_objeto_mano(mano: String, cantidad: int = 1) -> bool:
	return inventory_controller.consumir_objeto_mano(mano, cantidad)


func quitar_objeto(indice: int) -> bool:
	if indice < 0 or indice >= items.size():
		return false

	if items[indice].is_empty():
		return false

	var cantidad: int = maxi(
		1,
		int(items[indice].get("cantidad", 1))
	)

	return quitar_cantidad(indice, cantidad)


func quitar_cantidad(indice: int, cantidad: int) -> bool:
	var resultado: bool = inventory_controller.quitar_cantidad(indice, cantidad)
	if not resultado:
		return false
	if indice_seleccionado == indice:
		var actualizado := obtener_objeto(indice)
		if actualizado.is_empty():
			indice_seleccionado = -1
			objeto_seleccionado.clear()
			_limpiar_informacion()
		else:
			objeto_seleccionado = actualizado
			_mostrar_informacion()
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true

func establecer_objeto(indice: int, datos_objeto: Dictionary) -> bool:
	if not datos_objeto.is_empty() and not ItemIconResolver.tiene_icono(datos_objeto):
		push_warning("Inventario: no se estableció el objeto porque todavía no tiene sprite → " + str(datos_objeto.get("nombre", "Objeto")))
		return false
	var resultado: bool = inventory_controller.establecer_objeto(indice, datos_objeto)
	if resultado:
		actualizar()
		inventory_changed.emit()
		_emitir_objeto_activo()
	return resultado

func limpiar_inventario() -> void:
	inventory_controller.limpiar()
	indice_seleccionado = -1
	objeto_seleccionado.clear()
	_arrastre_indice = -1
	_arrastre_datos.clear()
	_inicializar_hotbar()
	indice_hotbar_activo = 0
	actualizar()
	_limpiar_informacion()
	inventory_changed.emit()
	_emitir_objeto_activo()

func _buscar_slot_libre() -> int:
	for i in range(items.size()):
		if items[i].is_empty():
			return i

	return -1


func robar_objeto_equipado(clave: String) -> Dictionary:
	var objeto: Dictionary = obtener_objeto_equipado(clave)

	if objeto.is_empty():
		return {}

	var objeto_retirado := inventory_controller.robar_objeto_equipado(clave)
	if objeto_retirado.is_empty():
		return {}
	objeto = objeto_retirado

	for child in equipment_slots.get_children():
		if not child is InventoryEquipmentSlot:
			continue

		var equipment_slot := child as InventoryEquipmentSlot
		var clave_slot: String = equipment_slot.obtener_clave()

		if clave_slot != clave:
			continue

		if child is InventoryEquipmentSlot:
			(child as InventoryEquipmentSlot).limpiar_objeto()

		break

	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()

	print(
		"Inventory: objeto robado → ",
		str(objeto.get("nombre", "Objeto"))
	)

	return objeto


func establecer_equipo(nuevo_equipo: Dictionary) -> void:
	equipo.clear()

	for clave_variant in nuevo_equipo.keys():
		var clave := str(clave_variant)
		var objeto_variant: Variant = nuevo_equipo.get(clave_variant, {})

		if objeto_variant is Dictionary:
			var objeto := objeto_variant as Dictionary

			if not objeto.is_empty():
				equipo[clave] = objeto.duplicate(true)

	for child in equipment_slots.get_children():
		if not child is InventoryEquipmentSlot:
			continue

		var equipment_slot := child as InventoryEquipmentSlot
		equipment_slot.limpiar_objeto()
		var clave_slot := equipment_slot.obtener_clave()

		if equipo.has(clave_slot):
			equipment_slot.configurar_objeto(equipo[clave_slot])

	actualizar()

	inventory_changed.emit()

	_emitir_objeto_activo()


func obtener_objeto(indice: int) -> Dictionary:
	if indice < 0 or indice >= items.size():
		return {}

	if items[indice].is_empty():
		return {}

	return items[indice].duplicate(true)


func esta_ocupado(indice: int) -> bool:
	if indice < 0 or indice >= items.size():
		return false

	return not items[indice].is_empty()


func obtener_objetos() -> Array[Dictionary]:
	return items.duplicate(true)


func obtener_objeto_seleccionado() -> Dictionary:
	return objeto_seleccionado.duplicate(true)


func obtener_indice_seleccionado() -> int:
	return indice_seleccionado


func obtener_objeto_hotbar(indice_hotbar: int) -> Dictionary:
	if indice_hotbar < 0:
		return {}

	if indice_hotbar >= hotbar_indices.size():
		return {}

	var indice_inventario := hotbar_indices[indice_hotbar]

	if indice_inventario < 0:
		return {}

	return obtener_objeto(indice_inventario)


func obtener_indice_inventario_hotbar(
	indice_hotbar: int
) -> int:
	if indice_hotbar < 0:
		return -1

	if indice_hotbar >= hotbar_indices.size():
		return -1

	return hotbar_indices[indice_hotbar]


func establecer_hotbar_slot(indice_hotbar: int, indice_inventario: int) -> bool:
	var resultado: bool = inventory_controller.establecer_hotbar_slot(
		indice_hotbar,
		indice_inventario
	)
	if resultado:
		inventory_changed.emit()
		_emitir_objeto_activo()
	return resultado

func seleccionar_hotbar(indice_hotbar: int) -> void:
	if indice_hotbar < 0 or indice_hotbar >= HOTBAR_SLOT_COUNT:
		return

	indice_hotbar_activo = indice_hotbar
	inventory_controller.seleccionar_hotbar(indice_hotbar)

	# La hotbar tiene su propia selección.
	# NO seleccionamos el slot correspondiente del inventario.
	_emitir_objeto_activo()


func seleccionar_slot_mano(mano: String, slot_index: int) -> bool:
	if not inventory_controller.seleccionar_slot_mano(mano, slot_index):
		return false
	hand_item_changed.emit(mano, slot_index, obtener_objeto(obtener_indice_mano_activa(mano)))
	return true


func obtener_indice_mano_activa(mano: String) -> int:
	return inventory_controller.obtener_indice_mano_activa(mano)


func obtener_objeto_mano_activa(mano: String) -> Dictionary:
	return inventory_controller.obtener_objeto_mano_activa(mano)


func consumir_durabilidad_mano_activa(mano: String) -> bool:
	var resultado: bool = inventory_controller.consumir_durabilidad_mano_activa(mano)
	if not resultado:
		return false
	actualizar()
	_actualizar_slots_equipamiento()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true


func obtener_objeto_activo() -> Dictionary:
	var indice_inventario := obtener_indice_inventario_hotbar(
		indice_hotbar_activo
	)

	if indice_inventario < 0:
		return {}

	return obtener_objeto(indice_inventario)


func obtener_indice_hotbar_activo() -> int:
	return indice_hotbar_activo



func consumir_durabilidad_objeto_activo() -> bool:
	var indice_inventario: int = obtener_indice_inventario_hotbar(indice_hotbar_activo)
	if indice_inventario < 0:
		return false
	var resultado: bool = inventory_controller.consumir_durabilidad(indice_inventario)
	if not resultado:
		return false
	actualizar()
	inventory_changed.emit()
	_emitir_objeto_activo()
	return true

func _al_cambio_inventario_desde_controlador() -> void:
	if not is_inside_tree():
		return

	# El controlador es el punto común de mutación, incluso cuando la acción
	# llega desde estaciones, equipo, HUD u otra interfaz.
	actualizar()
	_actualizar_slots_equipamiento()

	if indice_seleccionado >= 0:
		if indice_seleccionado >= items.size() or items[indice_seleccionado].is_empty():
			seleccionar_slot(-1)
		else:
			var datos_actuales := _enriquecer_datos_objeto(items[indice_seleccionado])
			if datos_actuales != objeto_seleccionado:
				objeto_seleccionado = datos_actuales
				_mostrar_informacion()
				inventory_selection_changed.emit(
					indice_seleccionado,
					objeto_seleccionado.duplicate(true)
				)

	# La hotbar puede apuntar a una ranura distinta de la que está seleccionada.
	# Emitir ambos cambios mantiene sincronizados el HUD y las vistas abiertas.
	inventory_changed.emit()
	_emitir_objeto_activo()


func _emitir_objeto_activo() -> void:
	active_item_changed.emit(
		obtener_objeto_activo()
	)

func _configurar_layout_inventario() -> void:
	if not is_instance_valid($Window):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var tactil := DisplayServer.is_touchscreen_available() or viewport_size.x < 760.0
	var ventana := $Window as Control
	if tactil:
		# La escena se diseñó con escala 1.5 para escritorio. En móvil se
		# parte de escala natural para evitar reducir todavía más los botones.
		ventana.set_meta("menu_base_scale", Vector2.ONE)
		ventana.scale = Vector2.ONE
		$Window/Margin.add_theme_constant_override("margin_left", MENU_LAYOUT.MARGEN_PANEL_INTERNO)
		$Window/Margin.add_theme_constant_override("margin_right", MENU_LAYOUT.MARGEN_PANEL_INTERNO)
		$Window/Margin.add_theme_constant_override("margin_top", MENU_LAYOUT.MARGEN_VENTANA_COMPACTA)
		$Window/Margin.add_theme_constant_override("margin_bottom", MENU_LAYOUT.MARGEN_VENTANA_COMPACTA)
	else:
		ventana.set_meta("menu_base_scale", Vector2(1.5, 1.5))
		ventana.scale = Vector2(1.5, 1.5)
	MENU_LAYOUT.vigilar_panel_centrado(ventana, 10.0)
	_actualizar_posicion_boton_crafteo()
	_actualizar_posicion_controles_cierre()



func _registrar_medicion_rendimiento(nombre: String, inicio_usec: int) -> void:
	if not is_instance_valid(_debug_performance_node):
		_debug_performance_node = get_node_or_null("/root/GarliaDebug")
	if not is_instance_valid(_debug_performance_node):
		return
	if not _debug_performance_node.has_method("rendimiento_acumular"):
		return
	_debug_performance_node.call(
		"rendimiento_acumular",
		nombre,
		float(Time.get_ticks_usec() - inicio_usec) / 1000.0
	)
