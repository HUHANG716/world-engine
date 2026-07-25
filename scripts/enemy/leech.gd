class_name Leech
extends EnemyBase

## Drains RunState.energy continuously while in attack range; light contact damage via base.


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	if _target_cell == Vector2i(999, 999):
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var dist := (target_pos - global_position).length()
	if dist <= attack_range:
		RunState.energy = maxf(0.0, RunState.energy - Balance.LEECH_ENERGY_DRAIN_PER_SEC * delta)
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
