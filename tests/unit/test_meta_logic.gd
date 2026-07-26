extends GutTest

func test_payout_partial() -> void:
	assert_eq(MetaLogic.scrap_payout(["a", "b"], false), 2)

func test_payout_win() -> void:
	assert_eq(MetaLogic.scrap_payout(["a", "b", "c", "d"], true), 1+1+2+3+5)

func test_upgrade_cost_and_cap() -> void:
	assert_eq(MetaLogic.upgrade_cost(&"meta_start_metal", 0), 4)
	assert_eq(MetaLogic.upgrade_cost(&"meta_start_metal", 2), 12)
	assert_eq(MetaLogic.upgrade_max(&"meta_start_metal"), 3)
	assert_eq(MetaLogic.upgrade_cost(&"meta_move", 1), 9)


func test_checkpoint_result_adds_insured_scrap_and_one_day() -> void:
	var result := MetaLogic.checkpoint_result(12, 4, 3)
	assert_eq(result, {"scrap_core": 15, "home_day": 5})


func test_checkpoint_result_rejects_negative_insurance() -> void:
	var result := MetaLogic.checkpoint_result(12, 4, -9)
	assert_eq(result, {"scrap_core": 12, "home_day": 5})
