extends GutTest


func test_room_counts_and_final_boss() -> void:
	assert_eq(ExpeditionLogic.rooms_in_segment(0), 2)
	assert_eq(ExpeditionLogic.rooms_in_segment(1), 3)
	assert_eq(ExpeditionLogic.rooms_in_segment(2), 1)
	assert_true(ExpeditionLogic.is_final_room(2, 0))
	assert_false(ExpeditionLogic.is_final_room(1, 2))


func test_normal_room_has_two_distinct_route_cards() -> void:
	var options := ExpeditionLogic.route_options(0, 0, 42)
	assert_eq(options.size(), 2)
	assert_ne(options[0]["objective_id"], options[1]["objective_id"])
	for option in options:
		var card := ExpeditionLogic.public_card(option)
		assert_true(card.has("id"))
		assert_true(card.has("text"))
		assert_false(card.has("amount"))
		assert_false(card.has("reward_kind"))
		assert_string_contains(str(card["text"]), "｜")


func test_final_room_is_single_executor_route() -> void:
	var options := ExpeditionLogic.route_options(2, 0, 42)
	assert_eq(options.size(), 1)
	assert_eq(options[0]["profile_id"], &"d")
	assert_eq(options[0]["objective_id"], &"purge")
	assert_string_contains(str(ExpeditionLogic.public_card(options[0])["text"]), "执行者")


func test_exact_reward_is_hidden_but_deterministic() -> void:
	var encounter := ExpeditionLogic.route_options(1, 1, 99)[0]
	var first := ExpeditionLogic.reward_for(encounter)
	var second := ExpeditionLogic.reward_for(encounter)
	assert_eq(first, second)
	assert_true(first.has("kind"))
	assert_true(first.has("label"))
	if first["kind"] != &"protocol":
		assert_gt(int(first["amount"]), 0)
