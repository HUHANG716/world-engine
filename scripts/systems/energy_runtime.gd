class_name EnergyRuntime
extends Node

var sim: EnergySimulator = EnergySimulator.new()


func _ready() -> void:
	add_to_group("energy_runtime")


func get_throttle() -> float:
	return sim.throttle


func try_spend(amount: float) -> bool:
	sim.energy = RunState.energy
	sim.cap = RunState.energy_cap
	if not sim.try_spend(amount):
		return false
	RunState.energy = sim.energy
	RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	return true


func force_drain(amount: float) -> float:
	sim.energy = RunState.energy
	sim.cap = RunState.energy_cap
	var spent := sim.force_drain(amount)
	if spent > 0.0:
		RunState.energy = sim.energy
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	return spent


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	sim.produce = machine.sum_energy_produce() * RunBuffs.energy_prod_mult()
	sim.consume = machine.sum_energy_consume()
	sim.energy = RunState.energy
	sim.cap = RunState.energy_cap
	sim.tick(delta)
	RunState.energy = sim.energy
	RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
