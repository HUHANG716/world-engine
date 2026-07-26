extends GutTest


func before_each() -> void:
	RunState.reset()
	RunState.begin_expedition(77)


func test_build_only_allowed_during_prepare() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	assert_false(RunState.can_build())


func test_checkpoint_moves_only_current_segment_cargo() -> void:
	RunState.add_uninsured_scrap(5)
	var secured := RunState.insure_current_segment()
	assert_eq(secured, 5)
	assert_eq(RunState.uninsured_scrap_core, 0)
	assert_eq(RunState.insured_scrap_core, 5)
	RunState.add_uninsured_scrap(3)
	assert_eq(RunState.uninsured_scrap_core, 3)
	assert_eq(RunState.insured_scrap_core, 5)


func test_defeat_discards_only_uninsured_cargo() -> void:
	RunState.add_uninsured_scrap(5)
	RunState.insure_current_segment()
	RunState.add_uninsured_scrap(3)
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	assert_eq(RunState.insured_scrap_core, 5)
	assert_eq(RunState.uninsured_scrap_core, 0)
	assert_eq(RunState.lost_scrap_core, 3)
	assert_eq(RunState.outcome, RunState.Outcome.DEFEAT)


func test_finish_expedition_syncs_base_damage_to_meta() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.scrap_core = 0
	RunState.reset()
	RunState.begin_expedition(1)
	RunState.register_base_cell(Vector2i(0, 0), &"core")
	RunState.register_base_cell(Vector2i(1, 0), &"leg")
	RunState.register_base_cell(Vector2i(-1, 0), &"leg")
	RunState.mark_base_destroyed(Vector2i(1, 0))
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	var found := false
	for e in MetaProgress.base_chassis:
		if e["cell"] == [1, 0]:
			assert_true(bool(e["destroyed"]))
			found = true
	assert_true(found)
