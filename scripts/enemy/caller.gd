class_name Caller
extends EnemyBase
## Elite backliner: kites far outside gun range and spawns meatshields toward the player.

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")

var _summon_cd: float = 0.35  # first cast almost immediately
var _windup: float = 0.0
var _summon_ids: Array[int] = []


func _ready() -> void:
	emoji = "📢"
	attack_range = 18.0
	super._ready()
	mark_elite()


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

	# Kite: keep far; never super-chase into the guns.
	var to_m := machine.global_position - global_position
	var dist := to_m.length()
	var prefer_min := Balance.CALLER_PREFER_MIN
	var prefer_max := Balance.CALLER_PREFER_MAX
	if dist < prefer_min and dist > 0.01:
		velocity = -to_m.normalized() * move_speed
		move_and_slide()
	elif dist > prefer_max:
		# Drift closer only enough to stay relevant / spawn path
		velocity = to_m.normalized() * move_speed * 0.55
		move_and_slide()
	else:
		# Strafe perpendicular — hard to pin with single-target fire
		var side := to_m.normalized().rotated(PI * 0.5) if dist > 0.01 else Vector2.RIGHT
		velocity = side * move_speed * 0.75
		move_and_slide()

	if combat_grace > 0.0:
		return
	_prune_summons()
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_do_summon(machine)
		return
	_summon_cd -= delta
	if _summon_cd <= 0.0 and _summon_ids.size() < Balance.CALLER_MAX_LIVE_SUMMONS:
		_windup = Balance.CALLER_SUMMON_WINDUP
		_summon_cd = Balance.CALLER_SUMMON_INTERVAL
		_flash_cast()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("📢 召集者在招兵", Color(1.0, 0.75, 0.4), 1.1)


func _flash_cast() -> void:
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.8, 0.2)
		var tw := create_tween()
		tw.tween_property(_emoji_label, "modulate", Color.WHITE, Balance.CALLER_SUMMON_WINDUP)


func _prune_summons() -> void:
	var keep: Array[int] = []
	for id in _summon_ids:
		if is_instance_id_valid(id):
			keep.append(id)
	_summon_ids = keep


## Ambient / outpost callers must not produce wave-clear-blocking summons.
## Wave-spawned (non-ambient) callers leave summons as normal enemies.
static func inherit_summon_from_caller(summon: EnemyBase, caller: Node) -> void:
	var from_ambient: bool = caller.get("is_ambient") == true
	var from_guard: bool = caller.is_in_group("outpost_guards")
	if not from_ambient and not from_guard:
		return
	summon.is_ambient = true
	summon.mark_ambient()
	if from_guard:
		if not summon.is_in_group("outpost_guards"):
			summon.add_to_group("outpost_guards")
		if caller.has_meta("outpost_id"):
			summon.set_meta("outpost_id", caller.get_meta("outpost_id"))


func _do_summon(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var n := mini(Balance.CALLER_SUMMON_COUNT, Balance.CALLER_MAX_LIVE_SUMMONS - _summon_ids.size())
	var toward := (machine.global_position - global_position)
	if toward.length_squared() < 1.0:
		toward = Vector2.RIGHT
	else:
		toward = toward.normalized()
	for i in n:
		var e: EnemyBase = SWEEPER_SCENE.instantiate() as EnemyBase
		e.setup(
			Balance.SWEEPER_HP * 1.05,
			Balance.SWEEPER_SPEED * 1.05,
			Balance.SWEEPER_DAMAGE,
			Balance.SWEEPER_ATTACK_INTERVAL,
			false
		)
		parent.add_child(e)
		# Meatshield between caller and player, not on top of caller
		var lateral := toward.rotated(PI * 0.5) * randf_range(-50.0, 50.0)
		var forward := toward * randf_range(90.0, 150.0)
		e.global_position = global_position + forward + lateral
		inherit_summon_from_caller(e, self)
		_summon_ids.append(e.get_instance_id())


func on_elite_or_boss_death() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("📢 增援中断", Color(0.9, 0.85, 0.5), 1.3)
