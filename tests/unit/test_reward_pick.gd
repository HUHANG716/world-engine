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


func test_reward_panel_renders_generic_actions() -> void:
	var panel := preload("res://ui/reward_panel.tscn").instantiate()
	add_child_autofree(panel)
	await get_tree().process_frame
	var actions: Array[Dictionary] = [
		{"id": &"route_0", "label": "肃清｜正面清扫群｜局内金属"},
		{"id": &"route_1", "label": "修复｜双波冲锋｜家园物资"},
	]
	panel.show_actions("选择路线", "只展示情报", actions)
	assert_true(panel.visible)
	assert_eq(panel.get_node("Center/Panel/Margin/VBox/Title").text, "选择路线")
	assert_true(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn0").visible)
	assert_true(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn1").visible)
	assert_false(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn2").visible)
