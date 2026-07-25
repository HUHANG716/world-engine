class_name RepairSystem
extends Node


static func compute_repair(current: float, purifiers: int, delta: float, throttle: float) -> float:
	return minf(100.0, current + Balance.REPAIR_RATE * float(purifiers) * delta * throttle)


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var purifiers := machine.grid.count_id(&"purifier")
	if purifiers <= 0:
		return
	var rp := get_tree().get_first_node_in_group("repair_point") as Node2D
	if rp == null:
		return
	if machine.global_position.distance_to(rp.global_position) > Balance.REPAIR_RANGE:
		return
	var energy_rt := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	var throttle := 1.0
	if energy_rt != null:
		throttle = energy_rt.get_throttle()
	if throttle <= 0.0:
		return
	RunState.repair = compute_repair(RunState.repair, purifiers, delta, throttle)
	RunState.repair_changed.emit(RunState.repair)
