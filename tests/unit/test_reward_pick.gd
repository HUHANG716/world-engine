extends GutTest


func test_pick_three_unique_from_pool() -> void:
	var pool: Array[StringName] = [&"a", &"b", &"c", &"d", &"e"]
	var picks := RewardSystem.pick_three(pool, 42)
	assert_eq(picks.size(), 3)
	assert_eq(picks.size(), picks_unique_count(picks))
	for id in picks:
		assert_true(pool.has(id))


func test_pick_three_with_small_pool_returns_all() -> void:
	var pool: Array[StringName] = [&"x", &"y"]
	var picks := RewardSystem.pick_three(pool, 1)
	assert_eq(picks.size(), 2)
	assert_true(picks.has(&"x"))
	assert_true(picks.has(&"y"))


func test_pick_three_empty_pool() -> void:
	var picks := RewardSystem.pick_three([] as Array[StringName], 0)
	assert_eq(picks.size(), 0)


func picks_unique_count(picks: Array[StringName]) -> int:
	var seen: Dictionary = {}
	for id in picks:
		seen[id] = true
	return seen.size()
