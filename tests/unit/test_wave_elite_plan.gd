extends GutTest

func test_no_elite_on_zone_a() -> void:
	var plan := WaveLogic.pulse_plan("a")
	for i in plan.size():
		assert_eq(WaveLogic.elite_kind_for_pulse("a", i, plan.size()), 0)


func test_silencer_on_b_last_pulse() -> void:
	var plan := WaveLogic.pulse_plan("b")
	var last := plan.size() - 1
	assert_eq(WaveLogic.elite_kind_for_pulse("b", last, plan.size()), 5)
	# first pulse no elite
	assert_eq(WaveLogic.elite_kind_for_pulse("b", 0, plan.size()), 0)


func test_caller_on_c_mid_pulse() -> void:
	var plan := WaveLogic.pulse_plan("c")
	# mid index 1 of 3 → caller
	assert_eq(WaveLogic.elite_kind_for_pulse("c", 1, plan.size()), 6)
	assert_eq(WaveLogic.elite_kind_for_pulse("c", 0, plan.size()), 0)


func test_boss_only_c_d() -> void:
	assert_false(WaveLogic.boss_on_final_pulse("a"))
	assert_false(WaveLogic.boss_on_final_pulse("b"))
	assert_true(WaveLogic.boss_on_final_pulse("c"))
	assert_true(WaveLogic.boss_on_final_pulse("d"))


func test_trash_scale() -> void:
	assert_almost_eq(WaveLogic.trash_scale_for_special(false, false), 1.0, 0.001)
	assert_almost_eq(WaveLogic.trash_scale_for_special(true, false), 0.85, 0.001)
	assert_almost_eq(WaveLogic.trash_scale_for_special(false, true), 0.85, 0.001)


func test_expedition_profile_c_does_not_queue_executor() -> void:
	var wave = _make_wave()
	wave.expedition_active = true
	RunState.current_encounter = {"profile_id": &"c"}
	wave._enqueue_pulse(1.0, Balance.zone_diff("c"), 1.0, 2, 3)
	var kinds: Array = wave._spawn_queue.map(func(job: Dictionary) -> int: return int(job["kind"]))
	assert_does_not_have(kinds, 7)


func test_expedition_profile_d_queues_executor() -> void:
	var wave = _make_wave()
	wave.expedition_active = true
	RunState.current_encounter = {"profile_id": &"d"}
	wave._enqueue_pulse(1.0, Balance.zone_diff("d"), 1.0, 2, 3)
	var kinds: Array = wave._spawn_queue.map(func(job: Dictionary) -> int: return int(job["kind"]))
	assert_has(kinds, 7)


func _make_wave():
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	return run.get_node("Systems/WaveSystem")
