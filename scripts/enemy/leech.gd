class_name Leech
extends EnemyBase

## Drains RunState.energy continuously while in attack range; light contact damage via base.

var _drain_toast_cd: float = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if RunState.run_over or RunState.build_mode:
		return
	# Only drain while actively engaged (wave always; ambient only when aggro).
	if is_ambient and not _aggro:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	if _target_cell == Vector2i(999, 999):
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var dist := (target_pos - global_position).length()
	if dist <= attack_range:
		var before := RunState.energy
		RunState.energy = maxf(0.0, RunState.energy - Balance.LEECH_ENERGY_DRAIN_PER_SEC * delta)
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
		_drain_toast_cd = maxf(0.0, _drain_toast_cd - delta)
		if before > RunState.energy and _drain_toast_cd <= 0.0:
			_drain_toast_cd = 1.6
			var hud := get_tree().get_first_node_in_group("hud")
			if hud and hud.has_method("show_toast"):
				hud.show_toast("🟣 汲取中 · 能源被抽走", Color(0.85, 0.55, 1.0), 1.1)
