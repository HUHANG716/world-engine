extends GutTest

## Locks the 2026-07-26 balance pass: combat readability + metal pressure.


func test_silencer_cooldown_mult_moderate() -> void:
	# Was 3.2 (over-punish); target ~2.2 so multi-turret still answers focus fire.
	assert_almost_eq(Balance.SILENCER_COOLDOWN_MULT, 2.2, 0.001)


func test_caller_kite_band_intersects_gun_range() -> void:
	# Gun default range 160 — prefer band must overlap so chase + guns can finish Caller.
	var gun_range := 160.0
	assert_lt(Balance.CALLER_PREFER_MIN, gun_range)
	assert_gt(Balance.CALLER_PREFER_MAX, Balance.CALLER_PREFER_MIN)
	assert_lte(Balance.CALLER_PREFER_MAX, 260.0)


func test_ambient_kill_grants_no_metal() -> void:
	# Stall-farm lever: wild kills should not print free metal.
	assert_eq(Balance.AMBIENT_KILL_METAL, 0)


func test_zone_wreck_metal_total_near_design_scarce() -> void:
	# Design target ~650 map wreck metal (not the inflated ~876 corridor spike).
	var total := 0.0
	for z in WorldMap.ZONES:
		total += float(z["wrecks"]) * float(z["wreck_metal"])
	assert_gte(total, 600.0)
	assert_lte(total, 700.0)


func test_poi_cache_rewards_trimmed() -> void:
	var rewards: Array[int] = []
	for d in WorldMap.POI_DEFS:
		if str(d.get("type", "")) == "elite_cache":
			rewards.append(int(d.get("reward", 0)))
	rewards.sort()
	assert_eq(rewards, [40, 48, 52, 60])


func test_outpost_and_mine_metal_from_balance() -> void:
	assert_eq(Balance.OUTPOST_METAL, 28)
	assert_almost_eq(Balance.RICH_MINE_METAL, 40.0, 0.001)


func test_executor_kill_metal_moderate() -> void:
	assert_eq(Balance.EXECUTOR_KILL_METAL, 22)


func test_scatter_dual_shot_balanced_vs_gun() -> void:
	var scatter: ModuleDef = load("res://data/modules/scatter_turret.tres")
	var gun: ModuleDef = load("res://data/modules/gun_turret.tres")
	var rail: ModuleDef = load("res://data/modules/rail_turret.tres")
	assert_not_null(scatter)
	assert_not_null(gun)
	assert_not_null(rail)
	# Dual pellet total output — not single-pellet math.
	assert_eq(scatter.turret_pellets_per_shot(), 2)
	assert_eq(gun.turret_pellets_per_shot(), 1)
	var sdps := scatter.theoretical_dps()
	var gdps := gun.theoretical_dps()
	var rdps := rail.theoretical_dps()
	# Unlock premium over gun, but not a hard counter to the roster.
	assert_gt(sdps, gdps)
	assert_lte(sdps, gdps * 1.45)
	assert_lte(sdps, 40.0)
	# Energy identity: hungrier than gun/rail while firing.
	assert_gt(scatter.theoretical_fire_energy_per_sec(), gun.theoretical_fire_energy_per_sec())
	assert_gt(scatter.theoretical_fire_energy_per_sec(), rail.theoretical_fire_energy_per_sec())


func test_silencer_only_slows_recover_not_assigned_cd() -> void:
	# Effective mult is SILENCER_COOLDOWN_MULT once (recover path), not squared.
	var silence := Balance.SILENCER_COOLDOWN_MULT
	var base_cd := 1.0
	var assigned := TurretFireLogic.assigned_cooldown(base_cd, 1.0, silence)
	assert_almost_eq(assigned, base_cd, 0.001)
	var recover := TurretFireLogic.recover_delta(1.0, silence)
	assert_almost_eq(recover, 1.0 / silence, 0.001)
