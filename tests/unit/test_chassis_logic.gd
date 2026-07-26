extends GutTest


func test_default_chassis_is_core_and_two_legs() -> void:
	var ch := ChassisLogic.default_chassis()
	assert_eq(ch.size(), 3)
	assert_eq(str(ch[0]["id"]), "core")
	assert_eq(ch[0]["cell"], [0, 0])
	assert_false(bool(ch[0]["destroyed"]))


func test_normalize_empty_becomes_default() -> void:
	assert_eq(ChassisLogic.normalize(null).size(), 3)
	assert_eq(ChassisLogic.normalize([]).size(), 3)


func test_sync_marks_destroyed_base_leg() -> void:
	var base := ChassisLogic.default_chassis()
	var ids := {Vector2i(1, 0): &"leg", Vector2i(-1, 0): &"leg", Vector2i(0, 0): &"core"}
	var destroyed := {Vector2i(1, 0): true}
	var next := ChassisLogic.sync_from_run(base, ids, destroyed)
	var right_leg: Dictionary = {}
	for e in next:
		if e["cell"] == [1, 0]:
			right_leg = e
	assert_true(bool(right_leg["destroyed"]))
	var left_leg: Dictionary = {}
	for e in next:
		if e["cell"] == [-1, 0]:
			left_leg = e
	assert_false(bool(left_leg["destroyed"]))


func test_sync_ignores_temporary_only_cells() -> void:
	var base := ChassisLogic.default_chassis()
	var ids := {Vector2i(0, 0): &"core", Vector2i(1, 0): &"leg", Vector2i(-1, 0): &"leg"}
	var destroyed := {Vector2i(0, 1): true}  # temp solar cell — not in base ids as base
	var next := ChassisLogic.sync_from_run(base, ids, destroyed)
	assert_eq(next.size(), 3)
	for e in next:
		assert_false(bool(e["destroyed"]))


func test_repair_cost_and_apply() -> void:
	var ch := ChassisLogic.default_chassis()
	ch[1]["destroyed"] = true  # leg at 1,0
	var cost := ChassisLogic.repair_cost(&"leg")
	assert_eq(cost, 9)  # ceil(18 * 0.5)
	var result := ChassisLogic.apply_repair(ch, 1, 0)
	assert_true(bool(result["ok"]))
	assert_eq(int(result["cost"]), 9)
	assert_false(bool(result["chassis"][1]["destroyed"]))


func test_repair_rejects_healthy() -> void:
	var ch := ChassisLogic.default_chassis()
	var result := ChassisLogic.apply_repair(ch, 1, 0)
	assert_false(bool(result["ok"]))


func test_meta_default_chassis_on_empty_save_fields() -> void:
	MetaProgress.base_chassis = []
	MetaProgress.ensure_base_chassis()
	assert_eq(MetaProgress.base_chassis.size(), 3)


func test_try_repair_spends_scrap_core() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.base_chassis[1]["destroyed"] = true
	MetaProgress.scrap_core = 20
	assert_true(MetaProgress.try_repair_base_module(1, 0))
	assert_eq(MetaProgress.scrap_core, 20 - ChassisLogic.repair_cost(&"leg"))
	assert_false(bool(MetaProgress.base_chassis[1]["destroyed"]))
