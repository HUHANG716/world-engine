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
