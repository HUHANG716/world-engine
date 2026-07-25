extends GutTest
## Pure helpers for pollution HUD levels.


func test_level_for_dps_tiers() -> void:
	assert_eq(ZoneHazardSystem.level_for_dps(0.0), "无")
	assert_eq(ZoneHazardSystem.level_for_dps(0.5), "轻")
	assert_eq(ZoneHazardSystem.level_for_dps(1.9), "轻")
	assert_eq(ZoneHazardSystem.level_for_dps(2.0), "中")
	assert_eq(ZoneHazardSystem.level_for_dps(4.9), "中")
	assert_eq(ZoneHazardSystem.level_for_dps(5.0), "重")
	assert_eq(ZoneHazardSystem.level_for_dps(12.0), "重")
