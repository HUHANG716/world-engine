extends GutTest
## Toxin pads: slow + energy drain, no HP damage.


func test_level_for_energy_tiers() -> void:
	assert_eq(ZoneHazardSystem.level_for_energy(0.0), "无")
	assert_eq(ZoneHazardSystem.level_for_energy(5.0), "轻")
	assert_eq(ZoneHazardSystem.level_for_energy(11.9), "轻")
	assert_eq(ZoneHazardSystem.level_for_energy(12.0), "中")
	assert_eq(ZoneHazardSystem.level_for_energy(17.9), "中")
	assert_eq(ZoneHazardSystem.level_for_energy(18.0), "重")
	assert_eq(ZoneHazardSystem.level_for_energy(30.0), "重")


func test_effects_for_escalation_no_hp_dps() -> void:
	var e0: Dictionary = ZoneHazardSystem.effects_for_escalation(0.0)
	assert_eq(float(e0.get("dps", -1.0)), 0.0)
	assert_lt(float(e0["move_mult"]), 1.0)
	assert_gt(float(e0["move_mult"]), 0.0)
	assert_gt(float(e0["energy_per_sec"]), 0.0)

	var e1: Dictionary = ZoneHazardSystem.effects_for_escalation(1.0)
	assert_eq(float(e1.get("dps", -1.0)), 0.0)
	assert_lte(float(e1["move_mult"]), float(e0["move_mult"]))
	assert_gte(float(e1["energy_per_sec"]), float(e0["energy_per_sec"]))


func test_force_drain_clamps_to_zero() -> void:
	var e := EnergySimulator.new()
	e.energy = 3.0
	var spent: float = e.force_drain(10.0)
	assert_almost_eq(spent, 3.0, 0.01)
	assert_almost_eq(e.energy, 0.0, 0.01)


func test_zone_difficulty_has_no_hazard_key() -> void:
	for id in ["a", "b", "c", "d"]:
		var d: Dictionary = Balance.zone_diff(id)
		assert_false(d.has("hazard"), "zone %s should not expose dead hazard key" % id)
