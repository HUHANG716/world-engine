class_name BuildSystem
extends Node

var _ghost: Polygon2D
var free_place_id: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("build_system")


static func cell_from_local(local: Vector2) -> Vector2i:
	return Vector2i(floori(local.x / Balance.CELL_SIZE), floori(local.y / Balance.CELL_SIZE))


func begin_free_place(id: StringName) -> void:
	free_place_id = id
	_set_free_place_hint()


func is_free_placing() -> bool:
	return free_place_id != &""


func _unhandled_input(event: InputEvent) -> void:
	if RunState.run_over:
		return
	if is_free_placing():
		_handle_free_place_input(event)
		return
	if event.is_action_pressed("toggle_build"):
		if RunState.can_build():
			_set_build_mode(not RunState.build_mode)
		get_viewport().set_input_as_handled()
		return
	if _is_cancel(event) and RunState.build_mode:
		_set_build_mode(false)
		get_viewport().set_input_as_handled()
		return
	if not RunState.build_mode:
		return
	if event is InputEventMouseButton and event.pressed:
		var machine := _get_machine()
		var panel := _get_panel()
		if machine == null or panel == null:
			return
		var cell := _mouse_to_cell(machine)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if machine.modules.has(cell):
				machine.repair_module(cell)
			else:
				machine.place_module(cell, panel.selected_id)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			machine.dismantle(cell)
			get_viewport().set_input_as_handled()


func _handle_free_place_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var machine := _get_machine()
		if machine == null:
			return
		var cell := _mouse_to_cell(machine)
		if machine.place_module(cell, free_place_id, true):
			free_place_id = &""
			_hide_ghost()
			_clear_free_place_hint()
			# Free place is debug-only; post-wave rewards no longer gate on placement.
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if is_free_placing():
		var machine := _get_machine()
		if machine == null:
			return
		_update_ghost(machine, free_place_id, true)
		return
	if not RunState.build_mode:
		_hide_ghost()
		return
	var machine2 := _get_machine()
	var panel := _get_panel()
	if machine2 == null or panel == null:
		return
	_update_ghost(machine2, panel.selected_id, false)


func force_close() -> void:
	if RunState.build_mode:
		_set_build_mode(false)


func _set_build_mode(active: bool) -> void:
	if active and (is_free_placing() or not RunState.can_build()):
		return
	RunState.set_build_mode(active)
	get_tree().paused = active
	var panel := _get_panel()
	if panel:
		panel.visible = active
	if not active:
		_hide_ghost()


func _is_cancel(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE
	return false


func _mouse_to_cell(machine: Machine) -> Vector2i:
	return cell_from_local(machine.to_local(machine.get_global_mouse_position()))


func _get_machine() -> Machine:
	return get_tree().get_first_node_in_group("machine") as Machine


func _get_panel() -> Node:
	return get_tree().get_first_node_in_group("build_panel")


func _ensure_ghost(machine: Machine) -> void:
	if _ghost != null and is_instance_valid(_ghost):
		if _ghost.get_parent() != machine:
			_ghost.reparent(machine)
		return
	_ghost = Polygon2D.new()
	_ghost.z_index = 100
	var s := Balance.CELL_SIZE
	_ghost.polygon = PackedVector2Array([
		Vector2(0, 0),
		Vector2(s, 0),
		Vector2(s, s),
		Vector2(0, s),
	])
	machine.add_child(_ghost)


func _update_ghost(machine: Machine, selected_id: StringName, free: bool) -> void:
	_ensure_ghost(machine)
	var cell := _mouse_to_cell(machine)
	_ghost.position = Vector2(cell) * Balance.CELL_SIZE
	_ghost.visible = true
	var can := false
	if machine.defs.has(selected_id):
		var def: ModuleDef = machine.defs[selected_id]
		var is_first := machine.grid.all_cells().is_empty()
		can = machine.grid.can_place(cell, is_first)
		if not free:
			can = can and RunState.metal >= def.metal_cost
	if can:
		_ghost.color = Color(0.2, 0.9, 0.3, 0.4)
	else:
		_ghost.color = Color(0.9, 0.2, 0.2, 0.4)


func _hide_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.visible = false


func _set_free_place_hint() -> void:
	var name_str := str(free_place_id)
	var machine := _get_machine()
	if machine and machine.defs.has(free_place_id):
		var def: ModuleDef = machine.defs[free_place_id]
		var icon := def.emoji if def.emoji != "" else "📦"
		name_str = "%s %s" % [icon, def.display_name]
	var msg := "免费放置：%s" % name_str
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("set_wave_banner"):
		hud.set_wave_banner(msg)
	var panel := _get_panel()
	if panel:
		var hint := panel.get_node_or_null("Panel/Margin/VBox/Hint") as Label
		if hint:
			hint.text = msg


func _clear_free_place_hint() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("set_wave_banner"):
		hud.set_wave_banner("")
	var panel := _get_panel()
	if panel:
		var hint := panel.get_node_or_null("Panel/Margin/VBox/Hint") as Label
		if hint:
			hint.text = "左键放置/修理 · 右键拆除 · 仅安全整备可用"
