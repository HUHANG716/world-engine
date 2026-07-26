extends GutTest

var machine: Machine


func before_each() -> void:
	RunState.reset()
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	machine = preload("res://scenes/run/machine.tscn").instantiate()
	add_child_autofree(machine)
	await get_tree().process_frame


func test_starts_with_core_and_two_legs() -> void:
	assert_eq(machine.modules.size(), 3)
	assert_eq(machine.grid.get_id(Vector2i.ZERO), &"core")
	assert_eq(machine.leg_count(), 2)
	assert_true(machine.grid.has_cell(Vector2i(1, 0)))
	assert_true(machine.grid.has_cell(Vector2i(-1, 0)))


func test_free_start_does_not_spend_metal_or_count_built() -> void:
	assert_eq(RunState.metal, Balance.START_METAL)
	assert_eq(RunState.modules_built, 0)


func test_place_module_paid_spends_metal() -> void:
	var cost: int = machine.defs[&"solar"].metal_cost
	var before := RunState.metal
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_eq(RunState.metal, before - cost)
	assert_eq(RunState.modules_built, 1)
	assert_eq(machine.grid.get_id(Vector2i(0, 1)), &"solar")


func test_place_module_fails_without_metal() -> void:
	RunState.metal = 0
	assert_false(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_false(machine.grid.has_cell(Vector2i(0, 1)))


func test_dismantle_refunds_half_and_blocks_core() -> void:
	var cost: int = machine.defs[&"solar"].metal_cost
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", false))
	var after_place := RunState.metal
	assert_true(machine.dismantle(Vector2i(0, 1)))
	assert_eq(RunState.metal, after_place + int(cost * Balance.DISMANTLE_REFUND))
	assert_false(machine.dismantle(Vector2i.ZERO))
	assert_eq(machine.grid.get_id(Vector2i.ZERO), &"core")


func test_battery_applies_and_undoes_energy_cap_bonus() -> void:
	var bonus: float = machine.defs[&"battery"].energy_cap_bonus
	assert_true(machine.place_module(Vector2i(0, 1), &"battery", true))
	assert_almost_eq(RunState.energy_cap, Balance.START_ENERGY_CAP + bonus, 0.01)
	assert_true(machine.dismantle(Vector2i(0, 1)))
	assert_almost_eq(RunState.energy_cap, Balance.START_ENERGY_CAP, 0.01)


func test_sum_energy_produce_includes_core() -> void:
	assert_almost_eq(machine.sum_energy_produce(), 5.0, 0.01)


func test_get_world_position_of_cell() -> void:
	var pos: Vector2 = machine.get_world_position_of_cell(Vector2i(1, 0))
	var expected: Vector2 = machine.global_position + Vector2(1, 0) * Balance.CELL_SIZE + Vector2(Balance.CELL_SIZE, Balance.CELL_SIZE) * 0.5
	assert_eq(pos, expected)


func test_paid_mutations_blocked_during_combat() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_false(machine.dismantle(Vector2i(1, 0)))


func test_safe_prepare_repairs_damaged_module_with_metal() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", true))
	var view: ModuleView = machine.modules[Vector2i(0, 1)]
	view.hp = view.def.max_hp * 0.5
	var before := RunState.metal
	assert_true(machine.repair_module(Vector2i(0, 1)))
	assert_eq(view.hp, view.def.max_hp)
	assert_lt(RunState.metal, before)


func test_repair_rejects_full_health_and_combat() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", true))
	assert_false(machine.repair_module(Vector2i(0, 1)))
	machine.modules[Vector2i(0, 1)].hp *= 0.5
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(machine.repair_module(Vector2i(0, 1)))


func test_destroyed_base_leg_not_spawned() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.base_chassis[1]["destroyed"] = true  # (1,0) leg
	var m := preload("res://scenes/run/machine.tscn").instantiate() as Machine
	add_child_autofree(m)
	await get_tree().process_frame
	assert_false(m.modules.has(Vector2i(1, 0)))
	assert_true(m.modules.has(Vector2i(0, 0)))
	assert_true(m.modules.has(Vector2i(-1, 0)))
	assert_true(RunState.base_module_ids.has(Vector2i(1, 0)))
	assert_true(RunState.base_destroyed.get(Vector2i(1, 0), false))


func test_paid_place_registers_temporary() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_true(RunState.temporary_cells.get(Vector2i(0, 1), false))


func test_free_base_place_not_temporary() -> void:
	assert_false(RunState.temporary_cells.get(Vector2i(0, 0), false))
	assert_false(RunState.temporary_cells.get(Vector2i(1, 0), false))
	assert_false(RunState.temporary_cells.get(Vector2i(-1, 0), false))
	assert_true(RunState.base_module_ids.has(Vector2i(0, 0)))
	assert_true(RunState.base_module_ids.has(Vector2i(1, 0)))


func test_destroy_base_marks_runstate() -> void:
	machine.apply_damage_to_cell(Vector2i(1, 0), 999.0)
	assert_true(RunState.base_destroyed.get(Vector2i(1, 0), false))
	assert_false(machine.modules.has(Vector2i(1, 0)))


func test_dismantle_blocks_base_chassis_modules() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(RunState.base_module_ids.has(Vector2i(1, 0)))
	assert_true(machine.modules.has(Vector2i(1, 0)))
	var metal_before := RunState.metal
	assert_false(machine.dismantle(Vector2i(1, 0)))
	assert_true(machine.modules.has(Vector2i(1, 0)))
	assert_eq(machine.grid.get_id(Vector2i(1, 0)), &"leg")
	assert_false(RunState.base_destroyed.get(Vector2i(1, 0), false))
	assert_eq(RunState.metal, metal_before)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_true(RunState.temporary_cells.get(Vector2i(0, 1), false))
	assert_true(machine.dismantle(Vector2i(0, 1)))
	assert_false(machine.modules.has(Vector2i(0, 1)))
	assert_false(RunState.temporary_cells.get(Vector2i(0, 1), false))
