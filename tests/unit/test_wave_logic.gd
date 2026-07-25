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
