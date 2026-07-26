class_name ExpeditionSystem
extends Node

var _route_options: Array[Dictionary] = []
var _pending_reward: Dictionary = {}
var _enemies_cleared: bool = false
var _waiting_protocol: bool = false
var _completing: bool = false
var _survive_left: float = 0.0
var _checkpoint_settler: Callable = MetaProgress.settle_checkpoint


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("expedition_system")
	call_deferred("_wire_and_start")


func _wire_and_start() -> void:
	var panel := _panel()
	var wave := _wave()
	var reward := _reward_system()
	if panel and not panel.choice_made.is_connected(_on_panel_choice):
		panel.choice_made.connect(_on_panel_choice)
	if wave and not wave.expedition_wave_cleared.is_connected(_on_wave_cleared):
		wave.expedition_wave_cleared.connect(_on_wave_cleared)
	if reward and not reward.offer_finished.is_connected(_on_protocol_finished):
		reward.offer_finished.connect(_on_protocol_finished)
	if RunState.run_seed < 0:
		RunState.begin_expedition(randi())
	_show_routes()


func _unhandled_input(event: InputEvent) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	if RunState.expedition_phase == RunState.ExpeditionPhase.PREPARE and event.is_action_pressed("ui_accept"):
		_start_current_encounter()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if RunState.run_over or RunState.expedition_phase != RunState.ExpeditionPhase.COMBAT:
		return
	var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
	if objective == &"survive":
		_survive_left = maxf(0.0, _survive_left - delta)
		if _survive_left <= 0.0:
			_wave().stop_expedition_encounter(true)
			_complete_encounter()
	elif objective == &"repair":
		if RunState.repair < 100.0 and not _has_viable_purifier():
			RunState.finish_expedition(RunState.Outcome.DEFEAT)
		elif _enemies_cleared and RunState.repair >= 100.0:
			_complete_encounter()


func _show_routes() -> void:
	_completing = false
	RunState.current_encounter.clear()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.ROUTE)
	if RunState.rescue_run:
		_route_options = [ExpeditionLogic.rescue_encounter(RunState.run_seed)]
	else:
		_route_options = ExpeditionLogic.route_options(
			RunState.segment_index,
			RunState.room_index,
			RunState.run_seed,
			false
		)
	var actions: Array[Dictionary] = []
	for encounter in _route_options:
		var card := ExpeditionLogic.public_card(encounter)
		actions.append({"id": card["id"], "label": card["text"]})
	_show_actions(
		"选择远征路线",
		"区段 %d · 房间 %d/%d；具体掉落通关后揭晓" % [
			RunState.segment_index + 1,
			RunState.room_index + 1,
			ExpeditionLogic.rooms_in_segment(RunState.segment_index),
		],
		actions
	)


func _on_panel_choice(id: StringName) -> void:
	if _waiting_protocol:
		return
	match RunState.expedition_phase:
		RunState.ExpeditionPhase.ROUTE:
			var text := str(id)
			if text.begins_with("route_"):
				_prepare_route(text.substr(6).to_int())
		RunState.ExpeditionPhase.REWARD:
			if id == &"claim_reward":
				_claim_reward()
		RunState.ExpeditionPhase.CHECKPOINT:
			if id == &"continue":
				RunState.segment_index += 1
				RunState.room_index = 0
				_hide_actions()
				_show_routes()
			elif id == &"retreat":
				_hide_actions()
				RunState.finish_expedition(RunState.Outcome.RETREATED)
			elif id == &"finish":
				_hide_actions()
				RunState.finish_expedition(RunState.Outcome.VICTORY)


func _prepare_route(route_index: int) -> void:
	if route_index < 0 or route_index >= _route_options.size():
		return
	RunState.current_encounter = _route_options[route_index].duplicate(true)
	RunState.repair = 0.0
	RunState.repair_changed.emit(RunState.repair)
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	var room := _room()
	if room:
		room.prepare_room(StringName(RunState.current_encounter["objective_id"]))
	_hide_actions()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("整备完成后按 Enter 开始任务", Color(0.65, 0.9, 1.0), 2.0)


func _start_current_encounter() -> void:
	if RunState.current_encounter.is_empty():
		return
	if StringName(RunState.current_encounter.get("objective_id", &"")) == &"repair" and not _has_viable_purifier():
		return
	var build := get_tree().get_first_node_in_group("build_system") as BuildSystem
	if build and build.has_method("force_close"):
		build.force_close()
	_enemies_cleared = false
	_completing = false
	_survive_left = float(RunState.current_encounter.get("survive_seconds", 30.0))
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	_wave().start_expedition_encounter(RunState.current_encounter)


func _on_wave_cleared() -> void:
	_enemies_cleared = true
	var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
	if objective == &"purge":
		_complete_encounter()
	elif objective == &"repair" and RunState.repair >= 100.0:
		_complete_encounter()


func _complete_encounter() -> void:
	if _completing or RunState.run_over:
		return
	_completing = true
	RunState.set_expedition_phase(RunState.ExpeditionPhase.REWARD)
	_pending_reward = ExpeditionLogic.reward_for(RunState.current_encounter)
	if StringName(_pending_reward["kind"]) == &"protocol":
		_waiting_protocol = true
		_reward_system().offer_protocol()
	else:
		var claim_actions: Array[Dictionary] = [
			{"id": &"claim_reward", "label": "收下并继续"},
		]
		_show_actions("战利品揭晓", str(_pending_reward["label"]), claim_actions)


func _claim_reward() -> void:
	match StringName(_pending_reward.get("kind", &"")):
		&"metal":
			RunState.add_metal(int(_pending_reward["amount"]))
		&"scrap_core":
			RunState.add_uninsured_scrap(int(_pending_reward["amount"]))
		&"food":
			RunState.add_uninsured_food(int(_pending_reward["amount"]))
		&"medicine":
			RunState.add_uninsured_medicine(int(_pending_reward["amount"]))
		&"survivors":
			RunState.add_uninsured_survivors(int(_pending_reward["amount"]))
	if int(_pending_reward.get("bonus_food", 0)) > 0:
		RunState.add_uninsured_food(int(_pending_reward["bonus_food"]))
	_pending_reward.clear()
	_hide_actions()
	_advance_after_reward()


func _on_protocol_finished() -> void:
	if not _waiting_protocol:
		return
	_waiting_protocol = false
	_pending_reward.clear()
	_advance_after_reward()


func _advance_after_reward() -> void:
	if ExpeditionLogic.is_segment_end(RunState.segment_index, RunState.room_index):
		_reach_checkpoint()
	else:
		RunState.room_index += 1
		_show_routes()


func _reach_checkpoint() -> void:
	if RunState.expedition_phase != RunState.ExpeditionPhase.REWARD:
		return
	var secured := RunState.insure_current_segment()
	var incoming := RunState.insure_home_supplies()
	var day_result: Dictionary = {}
	# Production settle takes (secured, incoming); tests may inject a 1-arg spy.
	var argc := _checkpoint_settler.get_argument_count()
	if argc >= 2:
		var settled = _checkpoint_settler.call(secured, incoming)
		if typeof(settled) == TYPE_DICTIONARY:
			day_result = settled
	elif argc == 1:
		_checkpoint_settler.call(secured)
	else:
		day_result = MetaProgress.settle_checkpoint(secured, incoming)
	RunState.home_days_advanced += 1
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	var fc: Dictionary = day_result.get("forecast", {})
	var hint := "保险💠%d · 🍞+%d 💊+%d 人+%d · 第%d天 · 人口%d · 🍞%d · 预测🍞%d" % [
		secured,
		int(incoming.get("food", 0)),
		int(incoming.get("medicine", 0)),
		int(incoming.get("survivors", 0)),
		MetaProgress.home_day,
		MetaProgress.population(),
		MetaProgress.food,
		int(fc.get("food", MetaProgress.food)),
	]
	if RunState.rescue_run or ExpeditionLogic.is_final_room(RunState.segment_index, RunState.room_index):
		var finish_actions: Array[Dictionary] = [{"id": &"finish", "label": "返回家园"}]
		_show_actions("远征完成" if not RunState.rescue_run else "救援成功", hint, finish_actions)
	else:
		var checkpoint_actions: Array[Dictionary] = [
			{"id": &"retreat", "label": "带保险战利品回家"},
			{"id": &"continue", "label": "保留损伤，继续深入"},
		]
		_show_actions("撤离点", hint, checkpoint_actions)


func objective_text() -> String:
	match RunState.expedition_phase:
		RunState.ExpeditionPhase.ROUTE:
			return "🎯 选择任务、威胁与奖励类别"
		RunState.ExpeditionPhase.PREPARE:
			if StringName(RunState.current_encounter.get("objective_id", &"")) == &"repair" and not _has_viable_purifier():
				return "🎯 修复任务需要净化器：按 B 建造后再开始"
			return "🎯 安全整备：B 建造/修理，Enter 开始"
		RunState.ExpeditionPhase.COMBAT:
			var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
			if objective == &"repair":
				return "🎯 修复目标至 100%% 并清除标记敌人：%.0f%%" % RunState.repair
			if objective == &"survive":
				return "🎯 核心存活：还剩 %.0f 秒" % ceilf(_survive_left)
			return "🎯 消灭全部标记敌人"
		RunState.ExpeditionPhase.REWARD:
			return "🎯 领取战利品"
		RunState.ExpeditionPhase.CHECKPOINT:
			return "🎯 选择返回或继续深入"
		_:
			return ""


func status_line() -> String:
	return "🧭 区段 %d/3 · 房间 %d/%d · 已保险 💠%d" % [
		RunState.segment_index + 1,
		RunState.room_index + 1,
		ExpeditionLogic.rooms_in_segment(RunState.segment_index),
		RunState.insured_scrap_core,
	]


func _show_actions(title: String, hint: String, actions: Array[Dictionary]) -> void:
	get_tree().paused = true
	_panel().show_actions(title, hint, actions)


func _hide_actions() -> void:
	var panel := _panel()
	if panel:
		panel.hide_panel()
	get_tree().paused = false


func _panel() -> Node:
	return get_tree().get_first_node_in_group("reward_panel")


func _wave() -> WaveSystem:
	return get_tree().get_first_node_in_group("wave_system") as WaveSystem


func _reward_system() -> RewardSystem:
	return get_tree().get_first_node_in_group("reward_system") as RewardSystem


func _room() -> Wasteland:
	return get_tree().get_first_node_in_group("expedition_room") as Wasteland


func _has_viable_purifier() -> bool:
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	return machine != null and RepairSystem.purifier_weight(machine) > 0.0
