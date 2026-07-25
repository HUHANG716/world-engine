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
]

var logic: WaveLogic = WaveLogic.new()
var _prev_state: WaveLogic.State = WaveLogic.State.IDLE

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER_SCENE := preload("res://scenes/run/enemies/cutter.tscn")


func _ready() -> void:
	add_to_group("wave_system")


func debug_force_prepare() -> void:
	if logic.state == WaveLogic.State.IDLE:
		logic.force_prepare()


func reset_for_next_beacon() -> void:
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE


func debug_mark_wave_cleared() -> void:
	logic.wave_cleared = true
	logic.state = WaveLogic.State.DONE
	_prev_state = WaveLogic.State.DONE


func _process(delta: float) -> void:
	if RunState.run_over:
		return
	var beacon_sys := _beacon_system()
	if beacon_sys == null or not beacon_sys.pending_reward:
		logic.on_repair(RunState.repair)
	logic.tick(delta)
	_update_banner()
	if _prev_state != WaveLogic.State.PREPARE and logic.state == WaveLogic.State.PREPARE:
		_flash_prepare_alert()
	if _prev_state != WaveLogic.State.COMBAT and logic.state == WaveLogic.State.COMBAT:
		if beacon_sys:
			beacon_sys.begin_combat_on_active()
		_spawn_wave()
		logic.notify_combat_spawned()
	_prev_state = logic.state
	if logic.state == WaveLogic.State.COMBAT:
		var enemies := get_tree().get_nodes_in_group("enemies")
		if enemies.is_empty():
			logic.notify_enemies_cleared()
			_on_wave_cleared(beacon_sys)
	elif logic.state == WaveLogic.State.DONE and beacon_sys != null and not beacon_sys.pending_reward:
		if not beacon_sys.get_logic().all_done():
			logic.reset_for_next_beacon()
			_prev_state = WaveLogic.State.IDLE


func _beacon_system() -> BeaconSystem:
	return get_tree().get_first_node_in_group("beacon_system") as BeaconSystem


func _on_wave_cleared(beacon_sys: BeaconSystem) -> void:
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
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent().get_parent()
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var origin := Vector2.ZERO
	if machine:
		origin = machine.global_position
	var power := 1.0
	var beacon_sys := _beacon_system()
	if beacon_sys:
		power = beacon_sys.get_logic().get_wave_power()
	var sweeper_n := WaveLogic.scaled_sweeper_count(power)
	var cutter_n := WaveLogic.scaled_cutter_count(power)
	var spawn_i := 0
	for i in sweeper_n:
		var e: EnemyBase = SWEEPER_SCENE.instantiate()
		e.setup(Balance.SWEEPER_HP * power, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE, Balance.SWEEPER_ATTACK_INTERVAL, false)
		parent.add_child(e)
		e.global_position = origin + SPAWN_OFFSETS[spawn_i % SPAWN_OFFSETS.size()]
		spawn_i += 1
	for i in cutter_n:
		var e: EnemyBase = CUTTER_SCENE.instantiate()
		e.setup(Balance.CUTTER_HP * power, Balance.CUTTER_SPEED, Balance.CUTTER_DAMAGE, Balance.CUTTER_ATTACK_INTERVAL, true)
		parent.add_child(e)
		e.global_position = origin + SPAWN_OFFSETS[spawn_i % SPAWN_OFFSETS.size()]
		spawn_i += 1


func _update_banner() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("set_wave_banner"):
		return
	if logic.state == WaveLogic.State.PREPARE:
		hud.set_wave_banner("🚨 清除协议接近 — %.0f 秒" % ceilf(logic.prepare_left))
	elif logic.state == WaveLogic.State.COMBAT:
		hud.set_wave_banner("⚔️ 战斗中")
	else:
		hud.set_wave_banner("")


func _flash_prepare_alert() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_wave_alert"):
		hud.flash_wave_alert()
