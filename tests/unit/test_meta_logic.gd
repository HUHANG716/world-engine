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
