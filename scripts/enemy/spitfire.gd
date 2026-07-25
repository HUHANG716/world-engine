class_name Spitfire
extends EnemyBase
## Ranged enemy: keeps distance and fires projectiles at the machine.

const SHOT_SCENE := preload("res://scenes/run/enemy_shot.tscn")
const PREFER_MIN := 150.0
const PREFER_MAX := 240.0
const MAX_RANGE := 320.0


func _ready() -> void:
	emoji = "🏹"
	attack_range = MAX_RANGE
	super._ready()


func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	if combat_grace > 0.0:
		combat_grace = maxf(0.0, combat_grace - delta)
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	if is_ambient and not _update_ambient_aggro(machine, delta):
		return
	_target_cell = machine.get_nearest_module_cell(global_position, prefer_legs)
	if _target_cell == Vector2i(999, 999):
		velocity = Vector2.ZERO
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var to_target := target_pos - global_position
	var dist := to_target.length()
	if dist > MAX_RANGE:
		velocity = to_target.normalized() * move_speed
		move_and_slide()
	elif dist < PREFER_MIN:
		velocity = -to_target.normalized() * move_speed * 0.85
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		if combat_grace > 0.0:
			return
		_attack_cd -= delta
		if _attack_cd <= 0.0:
			_fire(target_pos)
			_attack_cd = attack_interval


func _fire(target_pos: Vector2) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	if parent == null:
		return
	var shot: Node2D = SHOT_SCENE.instantiate() as Node2D
	parent.add_child(shot)
	if shot.has_method("setup"):
		shot.call("setup", global_position, target_pos, damage, Balance.SPITFIRE_SHOT_SPEED)
