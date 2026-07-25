extends GutTest


func test_starts_with_a_active() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c", "d"])
	assert_eq(b.active_id, "a")
	assert_eq(b.get_state("a"), BeaconLogic.State.ACTIVE)
	assert_eq(b.get_state("b"), BeaconLogic.State.LOCKED)


func test_repair_clamps_and_mirrors() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b"])
	b.add_repair(150.0)
	assert_almost_eq(b.get_repair("a"), 100.0, 0.01)


func test_complete_unlocks_next() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c"])
	b.force_complete_active_wave()
	assert_eq(b.get_state("a"), BeaconLogic.State.DONE)
	assert_eq(b.active_id, "b")
	assert_eq(b.get_state("b"), BeaconLogic.State.ACTIVE)


func test_all_done_when_last_completed() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b"])
	b.force_complete_active_wave()
	b.force_complete_active_wave()
	assert_true(b.all_done())
