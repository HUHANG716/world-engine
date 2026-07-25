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
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var weight := purifier_weight(machine)
	if weight <= 0.0:
		return
	var beacon_system := get_tree().get_first_node_in_group("beacon_system") as BeaconSystem
	if beacon_system == null:
		return
	var logic := beacon_system.get_logic()
	if logic.active_id == "" or logic.get_state(logic.active_id) != BeaconLogic.State.ACTIVE:
		return
	var target := beacon_system.get_active_world_position()
	if machine.global_position.distance_to(target) > Balance.REPAIR_RANGE:
		return
	var energy_rt := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	var throttle := 1.0
	if energy_rt != null:
		throttle = energy_rt.get_throttle()
	if throttle <= 0.0:
		return
	var amount := Balance.REPAIR_RATE * weight * delta * throttle * RunBuffs.repair_mult()
	logic.add_repair(amount)
	RunState.repair = logic.get_active_repair()
	RunState.repair_changed.emit(RunState.repair)
