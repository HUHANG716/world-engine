class_name CommandSystem
extends Node
## Mouse tactics: LMB enemy = priority target; RMB = clear.
## LMB POI in range = confirm explore interaction.

var priority_target: Node2D = null
var _prompt: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("command_system")


func _process(_delta: float) -> void:
	if priority_target != null and not is_instance_valid(priority_target):
		clear_priority()
	_update_prompt()


func clear_priority() -> void:
	if priority_target != null and is_instance_valid(priority_target):
		if priority_target.has_method("set_priority_marked"):
			priority_target.set_priority_marked(false)
	priority_target = null


func set_priority(enemy: Node2D) -> void:
	if enemy == priority_target:
		return
	clear_priority()
	if enemy == null or not is_instance_valid(enemy):
		return
	priority_target = enemy
	if enemy.has_method("set_priority_marked"):
		enemy.set_priority_marked(true)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("🎯 优先目标已锁定", Color(1.0, 0.85, 0.4), 1.0)


func get_priority() -> Node2D:
	if priority_target != null and is_instance_valid(priority_target):
		return priority_target
	return null


func get_prompt() -> String:
	return _prompt


func _unhandled_input(event: InputEvent) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if priority_target != null:
			clear_priority()
			var hud := get_tree().get_first_node_in_group("hud")
			if hud and hud.has_method("show_toast"):
				hud.show_toast("取消优先目标", Color(0.8, 0.8, 0.85), 0.8)
		get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var world := _mouse_world()
	# 1) POI interact
	var poi := _poi_at(world)
	if poi != null and poi.has_method("try_interact"):
		if poi.try_interact():
			get_viewport().set_input_as_handled()
			return
	# 2) Enemy priority
	var enemy := _enemy_at(world)
	if enemy != null:
		set_priority(enemy)
		get_viewport().set_input_as_handled()


func _mouse_world() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	var screen := get_viewport().get_mouse_position()
	if cam:
		return cam.get_global_mouse_position()
	return screen


func _enemy_at(world: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := 48.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var n := e as Node2D
		if n == null:
			continue
		var d := n.global_position.distance_to(world)
		# Elite/boss larger hit footprint — bias pick toward them (radius ~14/18).
		var eb := n as EnemyBase
		if eb != null and (eb.is_elite or eb.is_boss):
			d = maxf(0.0, d - 12.0)
		if d < best_d:
			best_d = d
			best = n
	return best


func _poi_at(world: Vector2) -> MapPoi:
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var best: MapPoi = null
	var best_d := 56.0
	for n in get_tree().get_nodes_in_group("map_pois"):
		var poi := n as MapPoi
		if poi == null or not is_instance_valid(poi):
			continue
		var d := poi.global_position.distance_to(world)
		if d >= best_d:
			continue
		# Must also be near machine to interact
		if machine and poi.global_position.distance_to(machine.global_position) > poi.interact_radius():
			continue
		if not poi.can_interact():
			continue
		best_d = d
		best = poi
	return best


func _update_prompt() -> void:
	_prompt = ""
	if RunState.run_over or RunState.build_mode:
		return
	var world := _mouse_world()
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var poi := _poi_at(world)
	if poi != null:
		_prompt = "左键：%s" % poi.interact_hint()
		return
	var enemy := _enemy_at(world)
	if enemy != null:
		_prompt = "左键：优先集火"
		return
	if priority_target != null:
		_prompt = "右键：取消优先目标"
		return
	if machine:
		# Near a POI but not aiming at it — show nearby hint
		for n in get_tree().get_nodes_in_group("map_pois"):
			var p := n as MapPoi
			if p == null or not p.can_interact():
				continue
			if p.global_position.distance_to(machine.global_position) <= p.interact_radius():
				_prompt = "瞄准兴趣点并左键：%s" % p.interact_hint()
				return
