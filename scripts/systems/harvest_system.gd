class_name HarvestSystem
extends Node

var metal_buffer: float = 0.0


static func flush_buffer(buffer: float, add_metal: Callable) -> float:
	while buffer >= 1.0:
		add_metal.call(1)
		buffer -= 1.0
	return buffer


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var wreck := _nearest_wreck_in_range(machine.global_position)
	if wreck == null:
		return
	var rate := Balance.HARVEST_RATE * RunBuffs.harvest_mult()
	if machine.grid.count_id(&"scrap_arm") > 0:
		rate *= Balance.SCRAP_ARM_MULTIPLIER
	var got := wreck.harvest(rate * delta)
	metal_buffer += got
	metal_buffer = flush_buffer(metal_buffer, RunState.add_metal)


func _nearest_wreck_in_range(from: Vector2) -> MetalWreck:
	var best: MetalWreck = null
	var harvest_range := Balance.HARVEST_RANGE * RunBuffs.harvest_range_mult()
	var best_d := INF
	for n in get_tree().get_nodes_in_group("metal_wrecks"):
		var wreck := n as MetalWreck
		if wreck == null or not is_instance_valid(wreck):
			continue
		var d := from.distance_to(wreck.global_position)
		if d < harvest_range and d < best_d:
			best_d = d
			best = wreck
	return best
