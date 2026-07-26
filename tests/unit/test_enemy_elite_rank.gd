extends GutTest


func test_mark_elite_adds_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	assert_true(e.is_elite)
	assert_true(e.is_in_group("elites"))
	assert_false(e.is_boss)
	assert_false(e.is_in_group("bosses"))


func test_mark_boss_adds_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_boss()
	assert_true(e.is_boss)
	assert_false(e.is_elite)
	assert_true(e.is_in_group("bosses"))
	assert_false(e.is_in_group("elites"))


func test_mark_boss_leaves_elites_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	assert_true(e.is_in_group("elites"))
	e.mark_boss()
	assert_true(e.is_boss)
	assert_false(e.is_elite)
	assert_true(e.is_in_group("bosses"))
	assert_false(e.is_in_group("elites"))


func test_mark_elite_leaves_bosses_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_boss()
	assert_true(e.is_in_group("bosses"))
	e.mark_elite()
	assert_true(e.is_elite)
	assert_false(e.is_boss)
	assert_true(e.is_in_group("elites"))
	assert_false(e.is_in_group("bosses"))


func test_death_calls_elite_hook() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	e.hp = 1.0
	# Subclass hook is no-op on base; ensure death path does not error.
	e.take_damage(10.0)
	# queue_free deferred — still valid this frame but leaving tree soon
	assert_true(e.is_elite)


func test_enemy_collides_with_world_walls() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	await get_tree().process_frame
	# layer 1 = world walls (same as machine.collision_mask)
	assert_eq(e.collision_layer, 4)
	assert_eq(e.collision_mask, 1)
