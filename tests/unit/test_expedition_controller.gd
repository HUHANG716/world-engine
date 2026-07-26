extends GutTest

var settlements: Array[int] = []


func before_each() -> void:
	RunState.reset()
	RunState.begin_expedition(42)
	get_tree().paused = false
	settlements.clear()


func after_each() -> void:
	get_tree().paused = false
	RunState.reset()


func test_successful_encounter_claims_reward_and_reaches_checkpoint() -> void:
	var expedition = _make_controller()
	RunState.segment_index = 0
	RunState.room_index = 1
	RunState.current_encounter = ExpeditionLogic.route_options(0, 1, 42)[0]
	RunState.current_encounter["objective_id"] = &"purge"
	RunState.current_encounter["reward_kind"] = &"scrap_core"
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	var amount := int(ExpeditionLogic.reward_for(RunState.current_encounter)["amount"])
	expedition._on_wave_cleared()
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.REWARD)
	expedition._on_panel_choice(&"claim_reward")
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.CHECKPOINT)
	assert_eq(settlements, [amount])
	assert_eq(RunState.insured_scrap_core, amount)
	assert_eq(RunState.uninsured_scrap_core, 0)


func test_checkpoint_continue_starts_next_segment_routes() -> void:
	var expedition = _make_controller()
	RunState.segment_index = 0
	RunState.room_index = 1
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	expedition._on_panel_choice(&"continue")
	assert_eq(RunState.segment_index, 1)
	assert_eq(RunState.room_index, 0)
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.ROUTE)
	assert_false(RunState.run_over)


func test_checkpoint_retreat_ends_with_retreat_outcome() -> void:
	var expedition = _make_controller()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	expedition._on_panel_choice(&"retreat")
	assert_true(RunState.run_over)
	assert_eq(RunState.outcome, RunState.Outcome.RETREATED)


func test_final_checkpoint_finish_ends_with_victory() -> void:
	var expedition = _make_controller()
	RunState.segment_index = 2
	RunState.room_index = 0
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	expedition._on_panel_choice(&"finish")
	assert_true(RunState.run_over)
	assert_eq(RunState.outcome, RunState.Outcome.VICTORY)


func test_defeat_after_checkpoint_keeps_insured_and_loses_current_segment() -> void:
	var expedition = _make_controller()
	RunState.segment_index = 0
	RunState.room_index = 1
	RunState.add_uninsured_scrap(5)
	RunState.set_expedition_phase(RunState.ExpeditionPhase.REWARD)
	expedition._reach_checkpoint()
	RunState.add_uninsured_scrap(3)
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	assert_eq(settlements, [5])
	assert_eq(RunState.insured_scrap_core, 5)
	assert_eq(RunState.uninsured_scrap_core, 0)
	assert_eq(RunState.lost_scrap_core, 3)


func test_checkpoint_settlement_cannot_pay_or_advance_twice() -> void:
	var expedition = _make_controller()
	RunState.segment_index = 0
	RunState.room_index = 1
	RunState.add_uninsured_scrap(5)
	RunState.set_expedition_phase(RunState.ExpeditionPhase.REWARD)
	expedition._reach_checkpoint()
	expedition._reach_checkpoint()
	assert_eq(settlements, [5])
	assert_eq(RunState.home_days_advanced, 1)


func _make_controller():
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	var expedition := run.get_node("Systems/ExpeditionSystem") as ExpeditionSystem
	expedition._checkpoint_settler = func(secured: int) -> void: settlements.append(secured)
	return expedition
