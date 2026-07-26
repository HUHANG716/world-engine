extends GutTest


func test_threshold_starts_prepare() -> void:
	var w := WaveLogic.new()
	w.on_repair(Balance.WAVE_REPAIR_THRESHOLD)
	assert_eq(w.state, WaveLogic.State.PREPARE)
	assert_true(w.wave_started)
	assert_almost_eq(w.prepare_left, Balance.PREPARE_TIME, 0.01)


func test_below_threshold_stays_idle() -> void:
	var w := WaveLogic.new()
	w.on_repair(Balance.WAVE_REPAIR_THRESHOLD - 0.1)
	assert_eq(w.state, WaveLogic.State.IDLE)
	assert_false(w.wave_started)


func test_prepare_elapses_to_combat() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	w.tick(Balance.PREPARE_TIME)
	assert_eq(w.state, WaveLogic.State.COMBAT)


func test_prepare_partial_tick_stays_prepare() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	w.tick(Balance.PREPARE_TIME * 0.5)
	assert_eq(w.state, WaveLogic.State.PREPARE)
	assert_gt(w.prepare_left, 0.0)


func test_force_prepare_ignored_when_not_idle() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	var left := w.prepare_left
	w.force_prepare()
	assert_almost_eq(w.prepare_left, left, 0.01)


func test_notify_enemies_cleared_from_combat() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	w.tick(Balance.PREPARE_TIME)
	w.notify_enemies_cleared()
	assert_eq(w.state, WaveLogic.State.DONE)
	assert_true(w.wave_cleared)


func test_should_win_only_when_repair_100_and_cleared() -> void:
	var w := WaveLogic.new()
	assert_false(w.should_win(100.0))
	w.force_prepare()
	w.tick(Balance.PREPARE_TIME)
	w.notify_enemies_cleared()
	assert_false(w.should_win(99.0))
	assert_true(w.should_win(100.0))


func test_reset_for_next_beacon_returns_idle() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	w.tick(Balance.PREPARE_TIME)
	w.notify_enemies_cleared()
	w.reset_for_next_beacon()
	assert_eq(w.state, WaveLogic.State.IDLE)
	assert_false(w.wave_started)
	assert_false(w.wave_cleared)
	assert_almost_eq(w.prepare_left, 0.0, 0.01)
	w.on_repair(Balance.WAVE_REPAIR_THRESHOLD)
	assert_eq(w.state, WaveLogic.State.PREPARE)


func test_scaled_sweeper_count() -> void:
	assert_eq(WaveLogic.scaled_sweeper_count(1.0), Balance.SWEEPER_COUNT)
	assert_eq(WaveLogic.scaled_sweeper_count(1.3), maxi(1, int(round(Balance.SWEEPER_COUNT * 1.3))))
	assert_eq(WaveLogic.scaled_sweeper_count(0.1), 1)


func test_scaled_cutter_count() -> void:
	assert_eq(WaveLogic.scaled_cutter_count(1.0), Balance.CUTTER_COUNT)
	assert_eq(WaveLogic.scaled_cutter_count(1.3), maxi(0, int(round(Balance.CUTTER_COUNT * 1.3))))
	assert_eq(WaveLogic.scaled_cutter_count(1.5), maxi(1, int(round(Balance.CUTTER_COUNT * 1.5))))
	assert_eq(WaveLogic.scaled_cutter_count(2.0), maxi(1, int(round(Balance.CUTTER_COUNT * 2.0))))


func test_leech_count_by_zone() -> void:
	assert_eq(WaveLogic.leech_count("a", 1.0), 0)
	assert_eq(WaveLogic.leech_count("a", 2.7), 0)
	# B: 0.5 * power, no floor of 1
	assert_eq(WaveLogic.leech_count("b", 0.5, 1.0), maxi(0, int(round(0.5 * 0.5))))
	assert_eq(WaveLogic.leech_count("b", 1.1, 1.0), maxi(0, int(round(0.5 * 1.1))))
	# C full pulse floors at 1
	assert_eq(WaveLogic.leech_count("c", 1.75, 1.0), maxi(1, int(round(1.2 * 1.75))))
	assert_eq(WaveLogic.leech_count("c", 0.1, 1.0), 1)
	# C second-pulse fraction can be 0
	assert_eq(WaveLogic.leech_count("c", 0.1, 0.55), maxi(0, int(round(1.2 * 0.1 * 0.55))))
	# D full pulse floors at 2; partial at 1
	assert_eq(WaveLogic.leech_count("d", 2.7, 1.0), maxi(2, int(round(1.5 * 2.7))))
	assert_eq(WaveLogic.leech_count("d", 0.1, 1.0), 2)
	assert_eq(WaveLogic.leech_count("d", 2.7, 0.55), maxi(1, int(round(1.5 * 2.7 * 0.55))))
	assert_eq(WaveLogic.leech_count("unknown", 1.0), 0)


func test_brute_count_by_zone() -> void:
	assert_eq(WaveLogic.brute_count("a", 2.0), 0)
	assert_eq(WaveLogic.brute_count("b", 2.0), 0)
	assert_gte(WaveLogic.brute_count("c", 1.75, 1.0), 0)
	assert_gte(WaveLogic.brute_count("d", 2.7, 1.0), 1)


func test_spitfire_count_by_zone() -> void:
	assert_gte(WaveLogic.spitfire_count("b", 1.1, 1.0), 1)
	assert_gte(WaveLogic.spitfire_count("d", 2.7, 1.0), 2)
	assert_eq(WaveLogic.spitfire_count("a", 0.2, 1.0), 0)


func test_pulse_plan_by_zone() -> void:
	assert_eq(WaveLogic.pulse_plan("a").size(), 1)
	assert_eq(WaveLogic.pulse_plan("b").size(), 2)
	assert_eq(WaveLogic.pulse_plan("c").size(), 3)
	assert_eq(WaveLogic.pulse_plan("d").size(), 3)
	assert_almost_eq(float(WaveLogic.pulse_plan("b")[1]["t"]), 6.5, 0.01)
	assert_gt(float(WaveLogic.pulse_plan("d")[2]["t"]), float(WaveLogic.pulse_plan("d")[1]["t"]))


func test_survive_plan_spans_the_objective_timer() -> void:
	var plan := WaveLogic.pulse_plan_for("b", &"survive")
	assert_eq(plan.size(), 5)
	assert_eq(float(plan[0]["t"]), 0.0)
	assert_gte(float(plan[-1]["t"]), 28.0)


func test_non_survive_plan_reuses_existing_profile() -> void:
	assert_eq(WaveLogic.pulse_plan_for("c", &"purge"), WaveLogic.pulse_plan("c"))
	assert_eq(WaveLogic.pulse_plan_for("c", &"repair"), WaveLogic.pulse_plan("c"))
