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
