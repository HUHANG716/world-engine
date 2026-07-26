class_name TurretSystem
extends Node

const BULLET_SCENE := preload("res://scenes/run/bullet.tscn")
const SCATTER_ANGLE := 0.12  # radians (~7°)

var _cooldowns: Dictionary = {}  # Vector2i -> float


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var energy_rt := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	if energy_rt == null:
		return
	var enemies := get_tree().get_nodes_in_group("enemies")
	for cell in machine.modules.keys():
		var view: ModuleView = machine.modules[cell]
		if view.def == null or not view.def.is_turret:
			continue
		var origin := machine.get_world_position_of_cell(cell)
		var silence := Silencer.cooldown_mult_at(origin, get_tree())
		var cd: float = float(_cooldowns.get(cell, 0.0))
		# Inside silence ring: cooldown recovers slower (assigned CD is not also multiplied).
		var recover := TurretFireLogic.recover_delta(delta, silence)
		cd = maxf(0.0, cd - recover)
		_cooldowns[cell] = cd
		if cd > 0.0:
			continue
		var target := _nearest_enemy(origin, view.def.turret_range * RunBuffs.turret_range_mult(), enemies)
		if target == null:
			continue
		if not energy_rt.try_spend(view.def.turret_energy_per_shot * RunBuffs.turret_energy_mult()):
			continue
		var dmg := view.def.turret_damage * RunBuffs.turret_damage_mult()
		if view.def.turret_pellets_per_shot() >= 2:
			# One energy spend, dual-shot with small angle spread.
			_spawn_bullet(origin, target, dmg, -SCATTER_ANGLE)
			_spawn_bullet(origin, target, dmg, SCATTER_ANGLE)
		else:
			_spawn_bullet(origin, target, dmg)
		_cooldowns[cell] = TurretFireLogic.assigned_cooldown(
			view.def.turret_cooldown, RunBuffs.turret_cooldown_mult(), silence
		)



func _spawn_bullet(from: Vector2, target: Node2D, damage: float, angle_offset: float = 0.0) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent().get_parent()
	if parent == null:
		return
	# Avoid typed Bullet here: class_name may not be registered yet at parse time
	var bullet: Node2D = BULLET_SCENE.instantiate() as Node2D
	parent.add_child(bullet)
	if bullet.has_method("setup"):
		bullet.call("setup", from, target, damage, angle_offset)


func _nearest_enemy(from: Vector2, max_range: float, enemies: Array) -> Node2D:
	# Priority target wins if in range.
	var cmd := get_tree().get_first_node_in_group("command_system") as CommandSystem
	if cmd:
		var prio := cmd.get_priority()
		if prio != null and is_instance_valid(prio):
			var pd := from.distance_to(prio.global_position)
			if pd <= max_range:
				return prio
	var best: Node2D = null
	var best_d := max_range
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var n := e as Node2D
		if n == null:
			continue
		var d := from.distance_to(n.global_position)
		if d <= best_d:
			best_d = d
			best = n
	return best
