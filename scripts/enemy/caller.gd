class_name Caller
extends EnemyBase
## Elite: summons capped trash packs (sweepers).

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")

var _summon_cd: float = 2.0  # first call not instant
var _windup: float = 0.0
var _summon_ids: Array[int] = []


func _ready() -> void:
	emoji = "📢"
	attack_range = 20.0
	super._ready()
	mark_elite()


func _physics_process(delta: float) -> void:
	# Prefer staying mid-range: if too close to machine, back up slightly; else use super chase lightly
	super._physics_process(delta)
	if RunState.run_over or RunState.build_mode or combat_grace > 0.0:
		return
	if is_ambient and not _aggro:
		return
	_prune_summons()
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_do_summon()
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


func _do_summon() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var n := mini(Balance.CALLER_SUMMON_COUNT, Balance.CALLER_MAX_LIVE_SUMMONS - _summon_ids.size())
	for i in n:
		var e: EnemyBase = SWEEPER_SCENE.instantiate() as EnemyBase
		e.setup(Balance.SWEEPER_HP * 0.9, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * 0.9, Balance.SWEEPER_ATTACK_INTERVAL, false)
		parent.add_child(e)
		e.global_position = global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 70.0)
		inherit_summon_from_caller(e, self)
		_summon_ids.append(e.get_instance_id())


func on_elite_or_boss_death() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("📢 增援中断", Color(0.9, 0.85, 0.5), 1.3)
