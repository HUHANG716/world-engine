extends GutTest


func test_phase_bands() -> void:
	assert_eq(Executor.phase_for_hp_ratio(1.0), 1)
	assert_eq(Executor.phase_for_hp_ratio(0.71), 1)
	assert_eq(Executor.phase_for_hp_ratio(0.70), 2)
	assert_eq(Executor.phase_for_hp_ratio(0.36), 2)
	assert_eq(Executor.phase_for_hp_ratio(0.35), 3)
	assert_eq(Executor.phase_for_hp_ratio(0.0), 3)


func test_cone_hit_and_miss() -> void:
	var o := Vector2.ZERO
	var fwd := Vector2.RIGHT
	assert_true(Executor.cone_contains(o, fwd, Vector2(100, 0), 160.0, 0.55))
	assert_false(Executor.cone_contains(o, fwd, Vector2(-100, 0), 160.0, 0.55))
	assert_false(Executor.cone_contains(o, fwd, Vector2(50, 120), 160.0, 0.55))
