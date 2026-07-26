extends GutTest


func test_zone_mult_base_without_escalation() -> void:
	assert_almost_eq(PoiCombatLogic.zone_mult("a", 0.0), 1.0, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("b", 0.0), 1.15, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("c", 0.0), 1.35, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("d", 0.0), 1.55, 0.001)


func test_zone_mult_scales_with_escalation() -> void:
	var base := PoiCombatLogic.zone_mult("b", 0.0)
	var high := PoiCombatLogic.zone_mult("b", 1.0)
	assert_gt(high, base)
	assert_almost_eq(high, base * (1.0 + 0.45), 0.001)


func test_outpost_plan_zone_a_non_elite_is_light() -> void:
	var jobs: Array = PoiCombatLogic.outpost_guard_jobs("a", false, 0.0)
	assert_eq(jobs.size(), 2)
	var kinds: Array[String] = []
	for j in jobs:
		kinds.append(str(j["kind"]))
	assert_eq(kinds, ["sweeper", "spitfire"])
	assert_true(jobs[0].has("hp") and jobs[0].has("spd") and jobs[0].has("dmg") and jobs[0].has("iv") and jobs[0].has("legs"))


func test_outpost_plan_zone_b_leads_silencer() -> void:
	var jobs: Array = PoiCombatLogic.outpost_guard_jobs("b", false, 0.0)
	assert_eq(str(jobs[0]["kind"]), "silencer")
	assert_gte(jobs.size(), 3)


func test_outpost_plan_zone_c_or_elite_leads_caller() -> void:
	var c_jobs: Array = PoiCombatLogic.outpost_guard_jobs("c", false, 0.0)
	assert_eq(str(c_jobs[0]["kind"]), "caller")
	var elite_a: Array = PoiCombatLogic.outpost_guard_jobs("a", true, 0.0)
	assert_eq(str(elite_a[0]["kind"]), "caller")


func test_elite_high_escalation_adds_extra_sweeper() -> void:
	var low: Array = PoiCombatLogic.outpost_guard_jobs("b", true, 0.0)
	var high: Array = PoiCombatLogic.outpost_guard_jobs("b", true, 0.5)
	assert_eq(high.size(), low.size() + 1)


func test_mine_guard_jobs_base_four() -> void:
	var jobs: Array = PoiCombatLogic.mine_guard_jobs("a", 0.0)
	assert_eq(jobs.size(), 4)
	assert_eq(str(jobs[0]["kind"]), "sweeper")
	assert_eq(str(jobs[1]["kind"]), "sweeper")
	assert_eq(str(jobs[2]["kind"]), "spitfire")
	assert_eq(str(jobs[3]["kind"]), "leech")


func test_mine_guard_adds_brute_on_c_or_high_esc() -> void:
	assert_eq(PoiCombatLogic.mine_guard_jobs("c", 0.0).size(), 5)
	assert_eq(str(PoiCombatLogic.mine_guard_jobs("c", 0.0)[4]["kind"]), "brute")
	assert_eq(PoiCombatLogic.mine_guard_jobs("a", 0.55).size(), 5)


func test_mine_pressure_job_kinds() -> void:
	var spit: Dictionary = PoiCombatLogic.mine_pressure_job(true)
	assert_eq(str(spit["kind"]), "spitfire")
	var sw: Dictionary = PoiCombatLogic.mine_pressure_job(false)
	assert_eq(str(sw["kind"]), "sweeper")
