extends GutTest


func test_weight_for_def_null() -> void:
	assert_almost_eq(RepairSystem.weight_for_def(null), 0.0, 0.001)


func test_weight_for_def_nano_purifier() -> void:
	var def := load("res://data/modules/nano_purifier.tres") as ModuleDef
	assert_not_null(def)
	assert_eq(def.id, &"nano_purifier")
	assert_true(def.is_purifier)
	assert_almost_eq(RepairSystem.weight_for_def(def), 1.5, 0.001)


func test_weight_for_def_regular_purifier() -> void:
	var def := load("res://data/modules/purifier.tres") as ModuleDef
	assert_not_null(def)
	assert_eq(def.id, &"purifier")
	assert_true(def.is_purifier)
	assert_almost_eq(RepairSystem.weight_for_def(def), 1.0, 0.001)


func test_weight_for_def_non_purifier() -> void:
	var def := load("res://data/modules/solar.tres") as ModuleDef
	assert_not_null(def)
	assert_false(def.is_purifier)
	assert_almost_eq(RepairSystem.weight_for_def(def), 0.0, 0.001)


func test_compute_repair_uses_float_weight() -> void:
	var next := RepairSystem.compute_repair(10.0, 1.5, 1.0, 1.0)
	assert_almost_eq(next, 10.0 + Balance.REPAIR_RATE * 1.5 * 1.0 * 1.0, 0.01)
