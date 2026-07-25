extends GutTest


func _make() -> Node:
	var rb: Node = load("res://scripts/systems/run_buffs.gd").new()
	return rb


func test_stack_harvest_mult() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({ "harvest_mult": 1.25 })
	rb.apply_effect({ "harvest_mult": 1.25 })
	# additive bonus: 1 + 0.25 + 0.25
	assert_almost_eq(rb.harvest_mult(), 1.5, 0.001)


func test_metal_flat_and_max_takes() -> void:
	var rb = _make()
	rb.reset()
	var metal := [0]
	rb.metal_add_callback = func(n: int): metal[0] += n
	assert_true(rb.apply_effect({ "metal_flat": 80, "max_takes": 1, "id": &"metal_airdrop" }))
	assert_eq(metal[0], 80)
	assert_false(rb.can_offer(&"metal_airdrop"))


func test_core_shield_absorbs() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({ "core_shield_flat": 40.0 })
	assert_almost_eq(rb.absorb_core_damage(25.0), 0.0, 0.01)
	assert_almost_eq(rb.absorb_core_damage(30.0), 15.0, 0.01)
