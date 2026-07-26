class_name Charger
extends EnemyBase
## Face-rusher: windup then dash into modules.


var _phase: int = ChargerLogic.APPROACH
var _phase_t: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _hit_this_dash: bool = false


func _ready() -> void:
	emoji = "🐗"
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

	if _phase != ChargerLogic.APPROACH:
		var adv: Dictionary = ChargerLogic.tick_phase(_phase, _phase_t, delta)
		var prev := _phase
		_phase = int(adv["phase"])
		_phase_t = float(adv["timer"])
		if prev == ChargerLogic.WINDUP and _phase == ChargerLogic.DASH:
			_dash_dir = to_target.normalized() if dist > 1.0 else _dash_dir
			_hit_this_dash = false
			_flash_dash()

	match _phase:
		ChargerLogic.APPROACH:
			if dist > attack_range:
				velocity = to_target.normalized() * move_speed
				move_and_slide()
			else:
				velocity = Vector2.ZERO
				_melee_tick(delta, machine)
			if ChargerLogic.should_start_windup(dist, Balance.CHARGER_TRIGGER_RANGE):
				var w: Dictionary = ChargerLogic.begin_windup()
				_phase = int(w["phase"])
				_phase_t = float(w["timer"])
				velocity = Vector2.ZERO
				_flash_windup()
		ChargerLogic.WINDUP:
			velocity = Vector2.ZERO
		ChargerLogic.DASH:
			velocity = _dash_dir * move_speed * Balance.CHARGER_DASH_SPEED_MULT
			move_and_slide()
			if not _hit_this_dash and combat_grace <= 0.0:
				var d2 := global_position.distance_to(target_pos)
				if d2 <= attack_range + 8.0:
					machine.apply_damage_to_cell(_target_cell, ChargerLogic.dash_damage(damage))
					_hit_this_dash = true
		ChargerLogic.COOLDOWN:
			velocity = Vector2.ZERO
			if dist <= attack_range and combat_grace <= 0.0:
				_melee_tick(delta, machine)


func _melee_tick(delta: float, machine: Machine) -> void:
	_attack_cd -= delta
	if _attack_cd <= 0.0:
		machine.apply_damage_to_cell(_target_cell, damage)
		_attack_cd = attack_interval


func _flash_windup() -> void:
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.75, 0.3, 1.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("spawn_float"):
		hud.spawn_float(global_position + Vector2(0, -18), "!", Color(1.0, 0.7, 0.25), 16)


func _flash_dash() -> void:
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.35, 0.25, 1.0)
		get_tree().create_timer(0.25).timeout.connect(func () -> void:
			if is_instance_valid(self) and _emoji_label and not _priority_marked:
				_emoji_label.modulate = Color.WHITE
		)
