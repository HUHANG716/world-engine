extends GutTest


func test_zone_at_nearest_center() -> void:
	var a: Vector2 = WorldMap.zone_center("a")
	var b: Vector2 = WorldMap.zone_center("b")
	assert_eq(AmbientSpawnLogic.zone_at(a), "a")
	assert_eq(AmbientSpawnLogic.zone_at(b), "b")
	assert_eq(AmbientSpawnLogic.zone_at(a + Vector2(40, 40)), "a")
	# Midpoint bias: slightly closer to a
	var mid := (a + b) * 0.5
	var toward_a := mid.lerp(a, 0.1)
	assert_eq(AmbientSpawnLogic.zone_at(toward_a), "a")


func test_needed_respects_zone_and_global_cap() -> void:
	assert_eq(AmbientSpawnLogic.needed_in_zone("a", 0, 0), 2)
	assert_eq(AmbientSpawnLogic.needed_in_zone("a", 2, 0), 0)
	assert_eq(AmbientSpawnLogic.needed_in_zone("c", 0, AmbientSpawnLogic.GLOBAL_CAP), 0)
	assert_eq(AmbientSpawnLogic.needed_in_zone("c", 0, AmbientSpawnLogic.GLOBAL_CAP - 1), 1)


func test_escalation_raises_active_zone_and_global_cap() -> void:
	assert_almost_eq(AmbientSpawnLogic.escalation(0.0), 0.0, 0.001)
	assert_almost_eq(AmbientSpawnLogic.escalation(50.0), 0.5, 0.001)
	assert_eq(AmbientSpawnLogic.zone_cap("a", "a", 0.0), 2)
	assert_eq(AmbientSpawnLogic.zone_cap("a", "a", 100.0), 5)
	assert_eq(AmbientSpawnLogic.zone_cap("a", "b", 100.0), 2)
	assert_eq(AmbientSpawnLogic.global_cap(0.0, "a"), AmbientSpawnLogic.GLOBAL_CAP)
	assert_gt(AmbientSpawnLogic.global_cap(100.0, "a"), AmbientSpawnLogic.GLOBAL_CAP)
	assert_gt(AmbientSpawnLogic.global_cap(100.0, "d"), AmbientSpawnLogic.global_cap(100.0, "a"))


func test_escalation_time_floor_blocks_zero_pressure_sweep() -> void:
	# Roaming with 0% repair still builds a pressure floor over time.
	assert_gt(AmbientSpawnLogic.escalation(0.0, 180.0, 0.0), 0.15)
	assert_gt(AmbientSpawnLogic.escalation(0.0, 420.0, 0.0), 0.4)
	# Repair remains the stronger late lever.
	assert_almost_eq(AmbientSpawnLogic.escalation(100.0, 0.0, 0.0), 1.0, 0.001)


func test_escalation_loot_floor_from_metal_gained() -> void:
	assert_gt(AmbientSpawnLogic.escalation(0.0, 0.0, 90.0), 0.2)
	assert_gte(AmbientSpawnLogic.escalation(0.0, 0.0, 200.0), AmbientSpawnLogic.escalation(0.0, 0.0, 90.0))


func test_pick_kind_a_only_melee_or_ranged() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 40:
		var k := AmbientSpawnLogic.pick_kind("a", rng)
		assert_true(k == 0 or k == 4, "A zone only sweeper/spitfire, got %d" % k)


func test_ambient_spawn_system_zone_center_matches_world_map() -> void:
	var sys := AmbientSpawnSystem.new()
	add_child_autofree(sys)
	for id in ["a", "b", "c", "d"]:
		assert_eq(sys._zone_center(id), WorldMap.zone_center(id))
