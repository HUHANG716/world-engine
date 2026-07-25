extends GutTest


func test_mark_elite_adds_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	assert_true(e.is_elite)
	assert_true(e.is_in_group("elites"))
	assert_false(e.is_boss)


func test_mark_boss_adds_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_boss()
	assert_true(e.is_boss)
	assert_false(e.is_elite)
	assert_true(e.is_in_group("bosses"))


func test_death_calls_elite_hook() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	e.hp = 1.0
	# Subclass hook is no-op on base; ensure death path does not error.
	e.take_damage(10.0)
	# queue_free deferred — still valid this frame but leaving tree soon
	assert_true(e.is_elite)
