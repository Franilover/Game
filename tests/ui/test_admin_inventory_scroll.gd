extends Node

const ADMIN_INVENTORY_SCRIPT: Script = preload("res://scripts/ui/admin/admin_inventory.gd")

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var admin := ADMIN_INVENTORY_SCRIPT.new() as Control
	add_child(admin)
	await get_tree().process_frame

	var list_scroll := admin.find_child("CreatureObjectListScroll", true, false) as ScrollContainer
	var close_button := admin.find_child("AdminCloseButton", true, false) as TextureButton
	_expect(close_button != null, "Admin debe conservar un cierre gráfico propio.")
	if close_button != null:
		_expect(
			close_button.custom_minimum_size == Vector2(32.0, 32.0)
			and close_button.size == Vector2(32.0, 32.0)
			and close_button.texture_normal != null,
			"La X de Admin debe usar el recurso gráfico compartido y el tamaño común de 32 px."
		)
	var dones_panel := admin.find_child("DonesAdminPanel", true, false) as Control
	var dones_list_surface := admin.find_child("DonesListSurface", true, false) as PanelContainer
	var dones_detail_surface := admin.find_child("DonesDetailSurface", true, false) as PanelContainer
	var dones_list_margin := admin.find_child("DonesListMargin", true, false) as MarginContainer
	var dones_detail_margin := admin.find_child("DonesDetailMargin", true, false) as MarginContainer
	_expect(dones_panel != null, "Admin debe conservar el panel de Dones.")
	_expect(dones_list_surface != null and dones_detail_surface != null, "El catálogo y detalle de Dones deben usar superficies separadas.")
	_expect(
		is_instance_valid(dones_list_surface)
		and is_instance_valid(dones_detail_surface)
		and is_instance_valid(dones_list_margin)
		and is_instance_valid(dones_detail_margin)
		and dones_list_margin.get_parent() == dones_list_surface
		and dones_detail_margin.get_parent() == dones_detail_surface,
		"Los márgenes de Dones deben quedar anidados una sola vez dentro de sus superficies."
	)
	var detail_scroll := admin.find_child("CreatureObjectDetailScroll", true, false) as ScrollContainer
	_expect(list_scroll != null, "La lista de criaturas/objetos debe estar dentro de un ScrollContainer.")
	_expect(detail_scroll != null, "El panel de detalles debe tener desplazamiento vertical.")
	if list_scroll != null:
		_expect(list_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "La lista debe mostrar scroll vertical cuando el contenido lo necesite.")
		_expect(list_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "La lista no debe introducir scroll horizontal.")
		_expect(list_scroll.size_flags_vertical == Control.SIZE_EXPAND_FILL, "La lista debe ocupar el alto disponible para que el contenido pueda desbordar.")
		_expect(list_scroll.follow_focus == false, "Seleccionar una fila no debe desplazar automáticamente ni alterar el scroll de la lista.")
		var list_parent := list_scroll.get_parent() as Control
		_expect(list_parent != null and list_parent.size_flags_vertical == Control.SIZE_EXPAND_FILL, "El contenedor padre de la lista debe expandirse verticalmente.")
	if detail_scroll != null:
		_expect(detail_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "Los detalles deben permitir desplazamiento vertical.")
		_expect(detail_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Los detalles no deben introducir scroll horizontal.")
		_expect(detail_scroll.size_flags_vertical == Control.SIZE_EXPAND_FILL, "Los detalles deben ocupar el alto disponible.")
		_expect(detail_scroll.follow_focus == false, "El panel de detalles no debe cambiar el scroll al recibir foco.")

	if list_scroll != null:
		var list_parent_before: Node = list_scroll.get_parent()
		admin.call("_seleccionar", {"nombre": "Prueba", "descripcion": "Seleccionar no debe desmontar la lista."})
		await get_tree().process_frame
		_expect(is_instance_valid(list_scroll), "El ScrollContainer de la lista debe seguir existiendo después de seleccionar una fila.")
		_expect(list_scroll.get_parent() == list_parent_before, "Seleccionar una fila no debe reemplazar ni mover el contenedor de scroll.")

	admin.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("AdminInventoryScrollContract: PASS")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("AdminInventoryScrollContract: FAIL: " + message)
