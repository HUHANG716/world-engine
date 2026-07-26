class_name RewardSystem
extends Node

signal offer_finished

var _showing: bool = false
var _manual_offer: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("reward_system")
	call_deferred("_connect_panel")


## Generic unique sample of up to 3 ids (utility / tests). Buff offers use BuffOfferLogic.
static func pick_three(pool: Array[StringName], rng_seed: int = -1) -> Array[StringName]:
	var copy: Array[StringName] = pool.duplicate()
	if copy.is_empty():
		return [] as Array[StringName]
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed as int
	else:
		rng.randomize()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: StringName = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	var n := mini(3, copy.size())
	var out: Array[StringName] = []
	for i in n:
		out.append(copy[i])
	return out


func _connect_panel() -> void:
	var panel := _reward_panel()
	if panel and not panel.choice_made.is_connected(_on_panel_choice):
		panel.choice_made.connect(_on_panel_choice)


func offer_protocol() -> bool:
	if _showing:
		return false
	_open_pick(true)
	return true


func _on_panel_choice(id: StringName) -> void:
	if _showing:
		choose(id)


func _process(_delta: float) -> void:
	if RunState.run_over:
		return
	if _showing:
		return
	var beacon_sys := _beacon_system()
	if beacon_sys == null or not beacon_sys.pending_reward:
		return
	_open_pick(false)


func _open_pick(manual: bool = false) -> void:
	_showing = true
	_manual_offer = manual
	get_tree().paused = true
	var entries := RunBuffs.load_pool_entries()
	var ids := BuffOfferLogic.pick_three(entries)
	var defs: Array[BuffDef] = []
	for id in ids:
		var def := RunBuffs.get_def(id)
		if def:
			defs.append(def)
	var panel := _reward_panel()
	if panel:
		panel.show_buff_choices(defs)


func choose(id: StringName) -> void:
	if not _showing:
		return
	_showing = false
	var was_manual := _manual_offer
	_manual_offer = false
	var def := RunBuffs.get_def(id)
	if def:
		RunBuffs.apply_buff_def(def)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			var icon := def.emoji if def.emoji != "" else "✨"
			hud.show_toast("%s 获得：%s" % [icon, def.display_name], Color(0.85, 1.0, 0.55), 1.8)
	var panel := _reward_panel()
	if panel and panel.has_method("hide_panel"):
		panel.hide_panel()
	get_tree().paused = false
	if was_manual:
		offer_finished.emit()
	else:
		_finish_reward()


func _finish_reward() -> void:
	var beacon_sys := _beacon_system()
	if beacon_sys == null:
		return
	var all_done: bool = beacon_sys.finish_reward_and_advance()
	var wave := get_tree().get_first_node_in_group("wave_system")
	if wave != null and wave.has_method("reset_for_next_beacon"):
		wave.reset_for_next_beacon()
	if all_done:
		RunState.end_run(true)


func _beacon_system() -> BeaconSystem:
	return get_tree().get_first_node_in_group("beacon_system") as BeaconSystem


func _reward_panel() -> Node:
	return get_tree().get_first_node_in_group("reward_panel")
