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


func test_wave_cleared_for_reward_marks_done_without_unlock() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c"])
	b.mark_combat()
	b.on_wave_cleared_for_reward()
	assert_true(b.pending_reward)
	assert_eq(b.get_state("a"), BeaconLogic.State.DONE)
	assert_eq(b.active_id, "a")
	assert_eq(b.get_state("b"), BeaconLogic.State.LOCKED)


func test_finish_reward_and_advance_unlocks_next() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c"])
	b.mark_combat()
	b.on_wave_cleared_for_reward()
	var all_done: bool = b.finish_reward_and_advance()
	assert_false(all_done)
	assert_false(b.pending_reward)
	assert_eq(b.active_id, "b")
	assert_eq(b.get_state("b"), BeaconLogic.State.ACTIVE)


func test_finish_reward_on_last_returns_all_done() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b"])
	b.force_complete_active_wave()
	b.mark_combat()
	b.on_wave_cleared_for_reward()
	assert_true(b.finish_reward_and_advance())
	assert_true(b.all_done())
	assert_eq(b.active_id, "")
