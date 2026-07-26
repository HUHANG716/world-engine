class_name WaveSystem
extends Node

const SPAWN_OFFSETS: Array[Vector2] = [
	Vector2(900, 0),
	Vector2(-900, 0),
	Vector2(0, 900),
	Vector2(0, -900),
	Vector2(700, 700),
	Vector2(-700, 700),
	Vector2(700, -700),
	Vector2(-700, -700),
	Vector2(500, 0),
	Vector2(-500, 0),
	Vector2(0, 500),
	Vector2(0, -500),
]

const STAGGER_INTERVAL := 0.28  # seconds between individual unit spawns

signal expedition_wave_cleared

var logic: WaveLogic = WaveLogic.new()
var expedition_active: bool = false
var _expedition_objective: StringName = &""
var _prev_state: WaveLogic.State = WaveLogic.State.IDLE
var _pulse_power: float = 1.0
var _pulse_diff: Dictionary = {}
## Remaining pulses: { "t": float, "frac": float }
var _pulses: Array = []
var _combat_elapsed: float = 0.0
## Pending individual spawns: { "kind": int, "hp": float, "spd": float, "dmg": float, "interval": float, "prefer_legs": bool, "offset": Vector2 }
var _spawn_queue: Array = []
var _stagger_cd: float = 0.0
var _spawn_i: int = 0
var _last_pulse_banner: float = -1.0
var _pulse_index: int = 0
var _pulse_plan_total: int = 0

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER_SCENE := preload("res://scenes/run/enemies/cutter.tscn")
const LEECH_SCENE := preload("res://scenes/run/enemies/leech.tscn")
const BRUTE_SCENE := preload("res://scenes/run/enemies/brute.tscn")
const SPITFIRE_SCENE := preload("res://scenes/run/enemies/spitfire.tscn")
const SILENCER_SCENE := preload("res://scenes/run/enemies/silencer.tscn")
const CALLER_SCENE := preload("res://scenes/run/enemies/caller.tscn")
const EXECUTOR_SCENE := preload("res://scenes/run/enemies/executor.tscn")
const CHARGER_SCENE := preload("res://scenes/run/enemies/charger.tscn")


func _ready() -> void:
	add_to_group("wave_system")


func start_expedition_encounter(encounter: Dictionary) -> bool:
	if expedition_active:
		return false
	expedition_active = true
	_expedition_objective = StringName(encounter.get("objective_id", &"purge"))
	logic.state = WaveLogic.State.COMBAT
	_prev_state = WaveLogic.State.COMBAT
	_begin_combat_spawns()
	logic.notify_combat_spawned()
	return true


func stop_expedition_encounter(clear_enemies: bool = true) -> void:
	expedition_active = false
	_expedition_objective = &""
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE
	_clear_spawn_state()
	if clear_enemies:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy):
				enemy.queue_free()


func _process_expedition(delta: float) -> void:
	_tick_pulses_and_queue(delta)
	_update_banner()
	if _wave_fully_cleared():
		expedition_active = false
		logic.state = WaveLogic.State.DONE
		_clear_spawn_state()
		expedition_wave_cleared.emit()


func debug_force_prepare() -> void:
	if logic.state == WaveLogic.State.IDLE:
		logic.force_prepare(_active_prepare_time())


func reset_for_next_beacon() -> void:
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE
	_clear_spawn_state()


func debug_mark_wave_cleared() -> void:
	logic.wave_cleared = true
	logic.state = WaveLogic.State.DONE
	_prev_state = WaveLogic.State.DONE
	_clear_spawn_state()


func _clear_spawn_state() -> void:
	_pulses.clear()
	_spawn_queue.clear()
	_combat_elapsed = 0.0
	_stagger_cd = 0.0
	_last_pulse_banner = -1.0
	_pulse_index = 0
	_pulse_plan_total = 0


func _process(delta: float) -> void:
	if RunState.run_over:
		return
	if expedition_active:
		_process_expedition(delta)
		return
	var beacon_sys := _beacon_system()
	if beacon_sys == null or not beacon_sys.pending_reward:
		logic.on_repair(RunState.repair, _active_prepare_time())
	logic.tick(delta)
	_tick_pulses_and_queue(delta)
	_update_banner()
	if _prev_state != WaveLogic.State.PREPARE and logic.state == WaveLogic.State.PREPARE:
		_clear_ambient_enemies()
		_flash_prepare_alert()
	if _prev_state != WaveLogic.State.COMBAT and logic.state == WaveLogic.State.COMBAT:
		if beacon_sys:
			beacon_sys.begin_combat_on_active()
		_begin_combat_spawns()
		logic.notify_combat_spawned()
	_prev_state = logic.state
	if logic.state == WaveLogic.State.COMBAT:
		if _wave_fully_cleared():
			logic.notify_enemies_cleared()
			_on_wave_cleared(beacon_sys)
	elif logic.state == WaveLogic.State.DONE and beacon_sys != null and not beacon_sys.pending_reward:
		if not beacon_sys.get_logic().all_done():
			logic.reset_for_next_beacon()
			_prev_state = WaveLogic.State.IDLE
			_clear_spawn_state()


func _active_zone_id() -> String:
	if expedition_active and not RunState.current_encounter.is_empty():
		return str(RunState.current_encounter.get("profile_id", "b"))
	var bs := _beacon_system()
	if bs == null:
		return "b"
	var id := bs.get_logic().active_id
	return id if id != "" else "b"


func _active_diff() -> Dictionary:
	return Balance.zone_diff(_active_zone_id())


func _active_prepare_time() -> float:
	return float(_active_diff().get("prepare", Balance.PREPARE_TIME))


func _beacon_system() -> BeaconSystem:
	return get_tree().get_first_node_in_group("beacon_system") as BeaconSystem


func _clear_ambient_enemies() -> void:
	var amb := get_tree().get_first_node_in_group("ambient_spawn_system")
	if amb != null and amb.has_method("clear_ambient"):
		amb.clear_ambient()
	else:
		for n in get_tree().get_nodes_in_group("ambient_enemies"):
			if not is_instance_valid(n):
				continue
			if n.is_in_group("outpost_guards"):
				continue
			n.queue_free()


func _wave_enemies_cleared() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.get("is_ambient") == true:
			continue
		return false
	return true


func _wave_fully_cleared() -> bool:
	if not _pulses.is_empty():
		return false
	if not _spawn_queue.is_empty():
		return false
	return _wave_enemies_cleared()


func _on_wave_cleared(beacon_sys: BeaconSystem) -> void:
	_clear_spawn_state()
	if beacon_sys == null:
		if logic.should_win(RunState.repair):
			RunState.end_run(true)
		return
	beacon_sys.on_wave_cleared_for_reward()
	var reward_sys := get_tree().get_first_node_in_group("reward_system")
	if reward_sys != null:
		return
	var all_done: bool = beacon_sys.finish_reward_and_advance()
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE
	if all_done:
		RunState.end_run(true)


func _begin_combat_spawns() -> void:
	_clear_spawn_state()
	_pulse_diff = _active_diff()
	_pulse_power = float(_pulse_diff.get("power", 1.0))
	_pulses = WaveLogic.pulse_plan_for(_active_zone_id(), _expedition_objective).duplicate(true)
	_pulse_plan_total = _pulses.size()
	_pulse_index = 0
	_combat_elapsed = 0.0
	_spawn_i = randi() % SPAWN_OFFSETS.size()
	_tick_pulses_and_queue(0.0)


func _tick_pulses_and_queue(delta: float) -> void:
	if logic.state != WaveLogic.State.COMBAT:
		return
	_combat_elapsed += delta
	# Fire any due pulses into the stagger queue
	while not _pulses.is_empty():
		var p: Dictionary = _pulses[0]
		if float(p.get("t", 0.0)) > _combat_elapsed + 0.0001:
			break
		_pulses.remove_at(0)
		var frac := float(p.get("frac", 1.0))
		_enqueue_pulse(_pulse_power, _pulse_diff, frac, _pulse_index, _pulse_plan_total)
		_pulse_index += 1
		if float(p.get("t", 0.0)) > 0.05:
			_last_pulse_banner = _combat_elapsed
			var hud := get_tree().get_first_node_in_group("hud")
			if hud and hud.has_method("set_wave_banner"):
				hud.set_wave_banner("⚔️ 增援来袭！")
			if hud and hud.has_method("show_toast"):
				hud.show_toast("⚔️ 下一波增援到了", Color(1.0, 0.65, 0.4), 1.2)
	# Stagger individual unit spawns
	_stagger_cd -= delta
	while not _spawn_queue.is_empty() and _stagger_cd <= 0.0:
		_spawn_one(_spawn_queue.pop_front())
		_stagger_cd = STAGGER_INTERVAL


func _enqueue_pulse(power: float, diff: Dictionary, fraction: float, pulse_index: int, pulse_count: int) -> void:
	var zone := _active_zone_id()
	var elite_kind := WaveLogic.elite_kind_for_pulse(zone, pulse_index, pulse_count)
	var has_boss := pulse_index == pulse_count - 1 and WaveLogic.boss_on_final_pulse(zone)
	var scale := WaveLogic.trash_scale_for_special(elite_kind != 0, has_boss)

	var sweeper_n := maxi(0, int(round(float(WaveLogic.scaled_sweeper_count(power)) * fraction)))
	if fraction >= 0.99:
		sweeper_n = maxi(1, sweeper_n)
	var cutter_n := int(round(float(WaveLogic.scaled_cutter_count(power)) * fraction))
	if _pulses.is_empty() and fraction < 0.9 and power >= 1.5:
		cutter_n = maxi(cutter_n, 1)  # ensure late pulse still has punch if plan ends with small frac
	# For multi-pulse zones, mid/late pulses still get cutters when power high
	if fraction >= 0.35 and power >= 1.5 and cutter_n == 0 and zone in ["c", "d"]:
		cutter_n = 1
	var leech_n := WaveLogic.leech_count(zone, power, fraction)
	var brute_n := WaveLogic.brute_count(zone, power, fraction)
	var spit_n := WaveLogic.spitfire_count(zone, power, fraction)
	var charger_n := WaveLogic.charger_count(zone, power, fraction)

	if scale < 1.0:
		sweeper_n = maxi(0, int(round(float(sweeper_n) * scale)))
		# Keep at least 1 sweeper on a full pulse when no boss is sharing the pulse budget
		if fraction >= 0.99 and not has_boss:
			sweeper_n = maxi(1, sweeper_n)
		cutter_n = maxi(0, int(round(float(cutter_n) * scale)))
		leech_n = maxi(0, int(round(float(leech_n) * scale)))
		brute_n = maxi(0, int(round(float(brute_n) * scale)))
		spit_n = maxi(0, int(round(float(spit_n) * scale)))
		charger_n = maxi(0, int(round(float(charger_n) * scale)))

	var hp_m := float(diff.get("hp", 1.0))
	var dmg_m := float(diff.get("dmg", 1.0))
	var spd_m := float(diff.get("spd", 1.0))
	for i in sweeper_n:
		_spawn_queue.append(_job(0, Balance.SWEEPER_HP * hp_m, Balance.SWEEPER_SPEED * spd_m, Balance.SWEEPER_DAMAGE * dmg_m, Balance.SWEEPER_ATTACK_INTERVAL, false))
	for i in cutter_n:
		_spawn_queue.append(_job(1, Balance.CUTTER_HP * hp_m, Balance.CUTTER_SPEED * spd_m, Balance.CUTTER_DAMAGE * dmg_m, Balance.CUTTER_ATTACK_INTERVAL, true))
	for i in leech_n:
		_spawn_queue.append(_job(2, Balance.LEECH_HP * hp_m, Balance.LEECH_SPEED * spd_m, Balance.LEECH_DAMAGE * dmg_m, Balance.LEECH_ATTACK_INTERVAL, false))
	for i in brute_n:
		_spawn_queue.append(_job(3, Balance.BRUTE_HP * hp_m, Balance.BRUTE_SPEED * spd_m, Balance.BRUTE_DAMAGE * dmg_m, Balance.BRUTE_ATTACK_INTERVAL, false))
	for i in spit_n:
		_spawn_queue.append(_job(4, Balance.SPITFIRE_HP * hp_m, Balance.SPITFIRE_SPEED * spd_m, Balance.SPITFIRE_DAMAGE * dmg_m, Balance.SPITFIRE_ATTACK_INTERVAL, false))
	for i in charger_n:
		_spawn_queue.append(_job(8, Balance.CHARGER_HP * hp_m, Balance.CHARGER_SPEED * spd_m, Balance.CHARGER_DAMAGE * dmg_m, Balance.CHARGER_ATTACK_INTERVAL, false))
	# Kind 5 silencer, kind 6 caller, kind 7 executor (boss on C/D final pulse); kind 8 charger
	if elite_kind == 5:
		_spawn_queue.append(_job(5, Balance.SILENCER_HP * hp_m, Balance.SILENCER_SPEED * spd_m, Balance.SILENCER_DAMAGE * dmg_m, Balance.SILENCER_ATTACK_INTERVAL, false))
	elif elite_kind == 6:
		_spawn_queue.append(_job(6, Balance.CALLER_HP * hp_m, Balance.CALLER_SPEED * spd_m, Balance.CALLER_DAMAGE * dmg_m, Balance.CALLER_ATTACK_INTERVAL, false))
	if has_boss:
		_spawn_queue.append(_job(7,
			Balance.EXECUTOR_HP * hp_m,
			Balance.EXECUTOR_SPEED * spd_m,
			Balance.EXECUTOR_DAMAGE * dmg_m,
			Balance.EXECUTOR_ATTACK_INTERVAL,
			false))


func _job(kind: int, hp: float, spd: float, dmg: float, interval: float, prefer_legs: bool) -> Dictionary:
	var off: Vector2 = SPAWN_OFFSETS[_spawn_i % SPAWN_OFFSETS.size()]
	_spawn_i += 1
	return {
		"kind": kind,
		"hp": hp,
		"spd": spd,
		"dmg": dmg,
		"interval": interval,
		"prefer_legs": prefer_legs,
		"offset": off,
	}


func _spawn_one(job: Dictionary) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent().get_parent()
	if parent == null:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var origin := Vector2.ZERO
	if machine:
		origin = machine.global_position
	var scene: PackedScene = SWEEPER_SCENE
	var kind := int(job.get("kind", 0))
	if kind == 1:
		scene = CUTTER_SCENE
	elif kind == 2:
		scene = LEECH_SCENE
	elif kind == 3:
		scene = BRUTE_SCENE
	elif kind == 4:
		scene = SPITFIRE_SCENE
	elif kind == 5:
		scene = SILENCER_SCENE
	elif kind == 6:
		scene = CALLER_SCENE
	elif kind == 7:
		scene = EXECUTOR_SCENE
	elif kind == 8:
		scene = CHARGER_SCENE
	else:
		if kind != 0:
			return  # unknown kinds
	var e: EnemyBase = scene.instantiate() as EnemyBase
	if e == null:
		return
	e.setup(
		float(job["hp"]),
		float(job["spd"]),
		float(job["dmg"]),
		float(job["interval"]),
		bool(job["prefer_legs"])
	)
	parent.add_child(e)
	e.global_position = origin + (job["offset"] as Vector2)
	if kind == 5:
		e.mark_elite()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("🔇 静默者 · 炮塔光环压制", Color(0.6, 0.85, 1.0), 1.8)
	elif kind == 6:
		e.mark_elite()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("📢 召集者 · 优先斩首", Color(1.0, 0.75, 0.4), 1.8)
	elif kind == 7 and e.has_method("mark_boss"):
		e.mark_boss()


func _any_boss_alive() -> bool:
	for n in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(n):
			return true
	return false


func _update_banner() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("set_wave_banner"):
		return
	var diff := _active_diff()
	var label := str(diff.get("label", ""))
	if logic.state == WaveLogic.State.PREPARE:
		hud.set_wave_banner("🚨 %s — %.0f 秒" % [label, ceilf(logic.prepare_left)])
	elif logic.state == WaveLogic.State.COMBAT:
		# Executor (boss) owns the banner while alive — do not clobber phase text.
		if _any_boss_alive():
			return
		if not _pulses.is_empty():
			var next_t := float((_pulses[0] as Dictionary).get("t", 0.0))
			var left := maxf(0.0, next_t - _combat_elapsed)
			hud.set_wave_banner("⚔️ 战斗中 · 下波 %.0fs · %s" % [ceilf(left), label])
		elif not _spawn_queue.is_empty():
			hud.set_wave_banner("⚔️ 敌人入场中… · %s" % label)
		else:
			hud.set_wave_banner("⚔️ 战斗中 · %s" % label)
	else:
		hud.set_wave_banner("")


func _flash_prepare_alert() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_wave_alert"):
		hud.flash_wave_alert()
