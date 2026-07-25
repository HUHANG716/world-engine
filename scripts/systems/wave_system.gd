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

var logic: WaveLogic = WaveLogic.new()
var _prev_state: WaveLogic.State = WaveLogic.State.IDLE
var _second_pulse_left: float = -1.0
var _pulse_power: float = 1.0
var _pulse_diff: Dictionary = {}

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER_SCENE := preload("res://scenes/run/enemies/cutter.tscn")
const LEECH_SCENE := preload("res://scenes/run/enemies/leech.tscn")


func _ready() -> void:
	add_to_group("wave_system")


func debug_force_prepare() -> void:
	if logic.state == WaveLogic.State.IDLE:
		logic.force_prepare(_active_prepare_time())


func reset_for_next_beacon() -> void:
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE
	_second_pulse_left = -1.0


func debug_mark_wave_cleared() -> void:
	logic.wave_cleared = true
	logic.state = WaveLogic.State.DONE
	_prev_state = WaveLogic.State.DONE
	_second_pulse_left = -1.0


func _process(delta: float) -> void:
	if RunState.run_over:
		return
	var beacon_sys := _beacon_system()
	if beacon_sys == null or not beacon_sys.pending_reward:
		logic.on_repair(RunState.repair, _active_prepare_time())
	logic.tick(delta)
	_tick_second_pulse(delta)
	_update_banner()
	if _prev_state != WaveLogic.State.PREPARE and logic.state == WaveLogic.State.PREPARE:
		_clear_ambient_enemies()
		_flash_prepare_alert()
	if _prev_state != WaveLogic.State.COMBAT and logic.state == WaveLogic.State.COMBAT:
		if beacon_sys:
			beacon_sys.begin_combat_on_active()
		_spawn_wave()
		logic.notify_combat_spawned()
	_prev_state = logic.state
	if logic.state == WaveLogic.State.COMBAT:
		# Don't clear while second pulse still pending
		if _second_pulse_left > 0.0:
			pass
		else:
			if _wave_enemies_cleared():
				logic.notify_enemies_cleared()
				_on_wave_cleared(beacon_sys)
	elif logic.state == WaveLogic.State.DONE and beacon_sys != null and not beacon_sys.pending_reward:
		if not beacon_sys.get_logic().all_done():
			logic.reset_for_next_beacon()
			_prev_state = WaveLogic.State.IDLE


func _active_zone_id() -> String:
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
			if is_instance_valid(n):
				n.queue_free()


func _wave_enemies_cleared() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.get("is_ambient") == true:
			continue
		return false
	return true


func _on_wave_cleared(beacon_sys: BeaconSystem) -> void:
	_second_pulse_left = -1.0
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


func _spawn_wave() -> void:
	var diff := _active_diff()
	_pulse_diff = diff
	var power := float(diff.get("power", 1.0))
	_pulse_power = power
	var fraction := 1.0
	if bool(diff.get("second_pulse", false)):
		fraction = 0.55
		_second_pulse_left = 7.0
	_spawn_enemy_batch(power, diff, fraction)


func _tick_second_pulse(delta: float) -> void:
	if _second_pulse_left < 0.0:
		return
	if logic.state != WaveLogic.State.COMBAT:
		_second_pulse_left = -1.0
		return
	_second_pulse_left -= delta
	if _second_pulse_left <= 0.0:
		_second_pulse_left = -1.0
		_spawn_enemy_batch(_pulse_power, _pulse_diff, 0.55)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("set_wave_banner"):
			hud.set_wave_banner("⚔️ 第二波增援！")


func _spawn_enemy_batch(power: float, diff: Dictionary, fraction: float) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent().get_parent()
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var origin := Vector2.ZERO
	if machine:
		origin = machine.global_position
	var sweeper_n := maxi(1, int(round(float(WaveLogic.scaled_sweeper_count(power)) * fraction)))
	var cutter_n := int(round(float(WaveLogic.scaled_cutter_count(power)) * fraction))
	if bool(diff.get("second_pulse", false)) and fraction < 0.9:
		cutter_n = maxi(cutter_n, 1)
	var leech_n := WaveLogic.leech_count(_active_zone_id(), power, fraction)
	var hp_m := float(diff.get("hp", 1.0))
	var dmg_m := float(diff.get("dmg", 1.0))
	var spd_m := float(diff.get("spd", 1.0))
	var spawn_i := randi() % SPAWN_OFFSETS.size()
	for i in sweeper_n:
		var e: EnemyBase = SWEEPER_SCENE.instantiate()
		e.setup(
			Balance.SWEEPER_HP * hp_m,
			Balance.SWEEPER_SPEED * spd_m,
			Balance.SWEEPER_DAMAGE * dmg_m,
			Balance.SWEEPER_ATTACK_INTERVAL,
			false
		)
		parent.add_child(e)
		e.global_position = origin + SPAWN_OFFSETS[spawn_i % SPAWN_OFFSETS.size()]
		spawn_i += 1
	for i in cutter_n:
		var e: EnemyBase = CUTTER_SCENE.instantiate()
		e.setup(
			Balance.CUTTER_HP * hp_m,
			Balance.CUTTER_SPEED * spd_m,
			Balance.CUTTER_DAMAGE * dmg_m,
			Balance.CUTTER_ATTACK_INTERVAL,
			true
		)
		parent.add_child(e)
		e.global_position = origin + SPAWN_OFFSETS[spawn_i % SPAWN_OFFSETS.size()]
		spawn_i += 1
	for i in leech_n:
		var e: EnemyBase = LEECH_SCENE.instantiate()
		e.setup(
			Balance.LEECH_HP * hp_m,
			Balance.LEECH_SPEED * spd_m,
			Balance.LEECH_DAMAGE * dmg_m,
			Balance.LEECH_ATTACK_INTERVAL,
			false
		)
		parent.add_child(e)
		e.global_position = origin + SPAWN_OFFSETS[spawn_i % SPAWN_OFFSETS.size()]
		spawn_i += 1


func _update_banner() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("set_wave_banner"):
		return
	var diff := _active_diff()
	var label := str(diff.get("label", ""))
	if logic.state == WaveLogic.State.PREPARE:
		hud.set_wave_banner("🚨 %s — %.0f 秒" % [label, ceilf(logic.prepare_left)])
	elif logic.state == WaveLogic.State.COMBAT:
		if _second_pulse_left > 0.0:
			hud.set_wave_banner("⚔️ 战斗中 · 增援 %.0fs" % ceilf(_second_pulse_left))
		else:
			hud.set_wave_banner("⚔️ 战斗中 · %s" % label)
	else:
		hud.set_wave_banner("")


func _flash_prepare_alert() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_wave_alert"):
		hud.flash_wave_alert()
