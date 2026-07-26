class_name Silencer
extends EnemyBase
## Elite: turret silence aura. Sticks near the machine so the ring covers guns.


func _ready() -> void:
	emoji = "🔇"
	attack_range = 28.0
	super._ready()
	mark_elite()
	_build_ring()


func _build_ring() -> void:
	var ring := Line2D.new()
	ring.width = 2.5
	ring.default_color = Color(0.45, 0.8, 1.0, 0.55)
	var r := Balance.SILENCER_AURA_RADIUS
	var pts := 40
	for i in pts + 1:
		var a := TAU * float(i) / float(pts)
		ring.add_point(Vector2(cos(a), sin(a)) * r)
	add_child(ring)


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
	# Hug the machine so aura covers turrets; light contact when close.
	var to := machine.global_position - global_position
	var dist := to.length()
	var prefer_min := 70.0
	var prefer_max := 130.0
	if dist > prefer_max:
		velocity = to.normalized() * move_speed
		move_and_slide()
	elif dist < prefer_min and dist > 0.01:
		velocity = -to.normalized() * move_speed * 0.7
		move_and_slide()
	else:
		# Orbit slowly to stay sticky without face-tanking only one corner.
		var tangent := to.normalized().rotated(PI * 0.5) if dist > 0.01 else Vector2.RIGHT
		velocity = tangent * move_speed * 0.45
		move_and_slide()
	if combat_grace > 0.0:
		return
	_target_cell = machine.get_nearest_module_cell(global_position, prefer_legs)
	if _target_cell == Vector2i(999, 999):
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var d_mod := global_position.distance_to(target_pos)
	if d_mod <= attack_range:
		_attack_cd -= delta
		if _attack_cd <= 0.0:
			machine.apply_damage_to_cell(_target_cell, damage)
			_attack_cd = attack_interval


static func cooldown_mult_from_positions(pos: Vector2, silencer_positions: Array, radius: float, mult: float) -> float:
	for p in silencer_positions:
		if pos.distance_to(p as Vector2) <= radius:
			return mult
	return 1.0


static func cooldown_mult_at(world_pos: Vector2, tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var positions: Array = []
	for n in tree.get_nodes_in_group("elites"):
		if n is Silencer and is_instance_valid(n):
			positions.append((n as Node2D).global_position)
	return cooldown_mult_from_positions(
		world_pos, positions, Balance.SILENCER_AURA_RADIUS, Balance.SILENCER_COOLDOWN_MULT
	)


func on_elite_or_boss_death() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("🔇 静默解除", Color(0.7, 0.9, 1.0), 1.2)
