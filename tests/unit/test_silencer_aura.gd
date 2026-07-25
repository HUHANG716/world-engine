extends GutTest


func test_level_default_mult_without_tree() -> void:
	# Helper with empty silencers list
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2.ZERO, [], 200.0, 2.0), 1.0, 0.001)


func test_inside_aura() -> void:
	var sils: Array[Vector2] = [Vector2(0, 0)]
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2(100, 0), sils, 200.0, 2.0), 2.0, 0.001)


func test_outside_aura() -> void:
	var sils: Array[Vector2] = [Vector2(0, 0)]
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2(300, 0), sils, 200.0, 2.0), 1.0, 0.001)
