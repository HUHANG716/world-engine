extends GutTest


func before_each() -> void:
	RunState.reset()
	RunState.begin_expedition(42)
	get_tree().paused = false


func after_each() -> void:
	get_tree().paused = false
	RunState.reset()


func test_main_run_uses_room_and_expedition_system() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(run.has_node("Wasteland"))
	assert_true(run.has_node("Systems/ExpeditionSystem"))
	assert_false(run.has_node("WorldMap"))
	assert_false(run.has_node("Systems/BeaconSystem"))


func test_route_choice_enters_prepare() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	var expedition := run.get_node("Systems/ExpeditionSystem")
	expedition._on_panel_choice(&"route_0")
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.PREPARE)
	assert_false(RunState.current_encounter.is_empty())
	assert_false(get_tree().paused)


func test_repair_encounter_stays_in_prepare_without_a_purifier() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	var expedition := run.get_node("Systems/ExpeditionSystem") as ExpeditionSystem
	RunState.current_encounter = ExpeditionLogic.route_options(0, 0, 42)[1]
	RunState.current_encounter["objective_id"] = &"repair"
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	expedition._start_current_encounter()
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.PREPARE)
	assert_string_contains(expedition.objective_text(), "净化器")


func test_losing_all_purifiers_during_repair_combat_defeats_once() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	var expedition := run.get_node("Systems/ExpeditionSystem") as ExpeditionSystem
	var machine := run.get_node("Machine") as Machine
	assert_true(machine.place_module(Vector2i(0, 1), &"purifier", true))
	RunState.current_encounter = ExpeditionLogic.route_options(0, 0, 42)[1]
	RunState.current_encounter["objective_id"] = &"repair"
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	watch_signals(RunState)
	expedition._start_current_encounter()
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.COMBAT)
	var purifier := machine.modules[Vector2i(0, 1)] as ModuleView
	machine.apply_damage_to_cell(Vector2i(0, 1), purifier.hp)
	expedition._process(0.0)
	expedition._process(0.0)
	assert_true(RunState.run_over)
	assert_eq(RunState.outcome, RunState.Outcome.DEFEAT)
	assert_signal_emit_count(RunState, "expedition_ended", 1)
