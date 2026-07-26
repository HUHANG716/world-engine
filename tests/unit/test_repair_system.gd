extends GutTest

func test_compute_repair_scales_with_purifiers_and_throttle() -> void:
	var next := RepairSystem.compute_repair(10.0, 2.0, 1.0, 1.0)
	assert_almost_eq(next, 10.0 + Balance.REPAIR_RATE * 2.0 * 1.0 * 1.0, 0.01)


func test_compute_repair_clamps_at_100() -> void:
	var next := RepairSystem.compute_repair(98.0, 2.0, 1.0, 1.0)
	assert_almost_eq(next, 100.0, 0.01)


func test_compute_repair_zero_throttle_no_progress() -> void:
	var next := RepairSystem.compute_repair(20.0, 3.0, 1.0, 0.0)
	assert_almost_eq(next, 20.0, 0.01)


func after_each() -> void:
	RunState.reset()


func test_compact_repair_target_progresses_in_repair_combat() -> void:
	RunState.reset()
	RunState.begin_expedition(1)
	RunState.current_encounter = {"objective_id": &"repair"}
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	var machine := preload("res://scenes/run/machine.tscn").instantiate() as Machine
	var repair := RepairSystem.new()
	add_child_autofree(room)
	add_child_autofree(machine)
	add_child_autofree(repair)
	await get_tree().process_frame
	room.prepare_room(&"repair")
	machine.global_position = room.get_repair_target().global_position
	assert_true(machine.place_module(Vector2i(0, 1), &"purifier", true))
	var before := RunState.repair
	repair._process(1.0)
	assert_gt(RunState.repair, before)
