extends GutTest


func test_cell_from_local_floors_to_grid() -> void:
	assert_eq(BuildSystem.cell_from_local(Vector2(0, 0)), Vector2i(0, 0))
	assert_eq(BuildSystem.cell_from_local(Vector2(31.9, 0)), Vector2i(0, 0))
	assert_eq(BuildSystem.cell_from_local(Vector2(32.0, 0)), Vector2i(1, 0))
	assert_eq(BuildSystem.cell_from_local(Vector2(-0.1, -0.1)), Vector2i(-1, -1))
	assert_eq(BuildSystem.cell_from_local(Vector2(64.5, 33.0)), Vector2i(2, 1))


func test_run_state_build_permission_matches_prepare_only() -> void:
	RunState.reset()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(RunState.can_build())
