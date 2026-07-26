class_name RepairSystem
extends Node


static func weight_for_def(def: ModuleDef) -> float:
	if def == null:
		return 0.0
	if def.id == &"nano_purifier":
		return 1.5
	if def.is_purifier:
		return 1.0
	return 0.0


static func purifier_weight(machine: Machine) -> float:
	var w := 0.0
	for cell in machine.modules.keys():
		var view = machine.modules[cell] as ModuleView
		if view == null or view.def == null:
			continue
		w += weight_for_def(view.def)
	return w


static func compute_repair(current: float, weight: float, delta: float, throttle: float) -> float:
	return minf(100.0, current + Balance.REPAIR_RATE * weight * delta * throttle * RunBuffs.repair_mult())


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	if RunState.expedition_phase != RunState.ExpeditionPhase.COMBAT:
		return
	if StringName(RunState.current_encounter.get("objective_id", &"")) != &"repair":
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	var target := get_tree().get_first_node_in_group("repair_point") as RepairPoint
	if machine == null or target == null or not target.visible:
		return
	if machine.global_position.distance_to(target.global_position) > Balance.REPAIR_RANGE:
		return
	var weight := purifier_weight(machine)
	if weight <= 0.0:
		return
	var energy_rt := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	var throttle := energy_rt.get_throttle() if energy_rt else 1.0
	RunState.repair = compute_repair(RunState.repair, weight, delta, throttle)
	RunState.repair_changed.emit(RunState.repair)
