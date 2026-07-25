extends GutTest


func _pool() -> Array:
	return [
		{"id": &"a", "rarity": 0, "weight": 60},
		{"id": &"b", "rarity": 0, "weight": 60},
		{"id": &"c", "rarity": 1, "weight": 30},
		{"id": &"d", "rarity": 2, "weight": 10},
		{"id": &"e", "rarity": 2, "weight": 10},
	]


func test_pick_three_unique() -> void:
	var picks := BuffOfferLogic.pick_three(_pool(), [], 42)
	assert_eq(picks.size(), 3)
	var seen := {}
	for id in picks:
		assert_false(seen.has(id))
		seen[id] = true


func test_excludes_taken_ids() -> void:
	var picks := BuffOfferLogic.pick_three(_pool(), [&"d", &"e"], 7)
	assert_false(picks.has(&"d"))
	assert_false(picks.has(&"e"))


func test_at_most_one_epic() -> void:
	# rarity 2 = EPIC
	for seed in range(0, 40):
		var picks := BuffOfferLogic.pick_three(_pool(), [], seed)
		var epics := 0
		for id in picks:
			if id == &"d" or id == &"e":
				epics += 1
		assert_lte(epics, 1, "seed %d had %d epics" % [seed, epics])
