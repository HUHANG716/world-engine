extends GutTest


func _make() -> Node:
	var rb: Node = load("res://scripts/systems/run_buffs.gd").new()
	add_child_autofree(rb)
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


func test_turret_energy_mult() -> void:
	var rb = _make()
	rb.reset()
	assert_almost_eq(rb.turret_energy_mult(), 1.0, 0.001)
	rb.apply_effect({ "turret_energy_mult": 0.85 })
	assert_almost_eq(rb.turret_energy_mult(), 0.85, 0.001)
	rb.apply_effect({ "turret_energy_mult": 0.85 })
	assert_almost_eq(rb.turret_energy_mult(), 0.85 * 0.85, 0.001)


func test_harvest_range_mult() -> void:
	var rb = _make()
	rb.reset()
	assert_almost_eq(rb.harvest_range_mult(), 1.0, 0.001)
	rb.apply_effect({ "harvest_range_mult": 1.2 })
	assert_almost_eq(rb.harvest_range_mult(), 1.2, 0.001)
	rb.apply_effect({ "harvest_range_mult": 1.2 })
	assert_almost_eq(rb.harvest_range_mult(), 1.44, 0.001)


func test_turret_range_mult() -> void:
	var rb = _make()
	rb.reset()
	assert_almost_eq(rb.turret_range_mult(), 1.0, 0.001)
	rb.apply_effect({ "turret_range_mult": 1.25 })
	assert_almost_eq(rb.turret_range_mult(), 1.25, 0.001)
	rb.apply_effect({ "turret_range_mult": 1.25 })
	assert_almost_eq(rb.turret_range_mult(), 1.5625, 0.001)


func test_last_stand_triggers_once() -> void:
	var rb = _make()
	rb.reset()
	assert_false(rb.try_last_stand())
	rb.apply_effect({ "last_stand": true, "id": &"last_stand", "max_takes": 1 })
	assert_true(rb.last_stand_ready)
	assert_true(rb.try_last_stand())
	assert_false(rb.last_stand_ready)
	assert_false(rb.try_last_stand())
	# max_takes 1: cannot re-apply same id
	assert_false(rb.apply_effect({ "last_stand": true, "id": &"last_stand", "max_takes": 1 }))
	assert_false(rb.try_last_stand())


func test_reset_clears_new_hooks() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({ "turret_energy_mult": 0.85, "harvest_range_mult": 1.2, "turret_range_mult": 1.25, "last_stand": true })
	rb.reset()
	assert_almost_eq(rb.turret_energy_mult(), 1.0, 0.001)
	assert_almost_eq(rb.harvest_range_mult(), 1.0, 0.001)
	assert_almost_eq(rb.turret_range_mult(), 1.0, 0.001)
	assert_false(rb.last_stand_ready)
	assert_false(rb.try_last_stand())

