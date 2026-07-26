extends GutTest
## Charger: approach → windup → dash → cooldown.


func test_phase_constants() -> void:
	assert_eq(ChargerLogic.APPROACH, 0)
	assert_eq(ChargerLogic.WINDUP, 1)
	assert_eq(ChargerLogic.DASH, 2)
	assert_eq(ChargerLogic.COOLDOWN, 3)


func test_should_start_windup() -> void:
	assert_true(ChargerLogic.should_start_windup(200.0, 220.0))
	assert_true(ChargerLogic.should_start_windup(220.0, 220.0))
	assert_false(ChargerLogic.should_start_windup(221.0, 220.0))


func test_tick_advances_windup_to_dash() -> void:
	var r: Dictionary = ChargerLogic.tick_phase(ChargerLogic.WINDUP, 0.1, 0.15)
	assert_eq(int(r["phase"]), ChargerLogic.DASH)
	assert_almost_eq(float(r["timer"]), Balance.CHARGER_DASH_TIME, 0.01)


func test_tick_advances_dash_to_cooldown() -> void:
	var r: Dictionary = ChargerLogic.tick_phase(ChargerLogic.DASH, 0.05, 0.1)
	assert_eq(int(r["phase"]), ChargerLogic.COOLDOWN)
	assert_almost_eq(float(r["timer"]), Balance.CHARGER_COOLDOWN, 0.01)


func test_tick_advances_cooldown_to_approach() -> void:
	var r: Dictionary = ChargerLogic.tick_phase(ChargerLogic.COOLDOWN, 0.1, 0.2)
	assert_eq(int(r["phase"]), ChargerLogic.APPROACH)
	assert_almost_eq(float(r["timer"]), 0.0, 0.01)


func test_tick_holds_while_timer_remains() -> void:
	var r: Dictionary = ChargerLogic.tick_phase(ChargerLogic.WINDUP, 0.5, 0.1)
	assert_eq(int(r["phase"]), ChargerLogic.WINDUP)
	assert_almost_eq(float(r["timer"]), 0.4, 0.01)


func test_dash_damage_mult() -> void:
	assert_almost_eq(ChargerLogic.dash_damage(10.0), 10.0 * Balance.CHARGER_DASH_DAMAGE_MULT, 0.01)


func test_charger_count_by_zone() -> void:
	assert_eq(WaveLogic.charger_count("a", 2.0, 1.0), 0)
	assert_gte(WaveLogic.charger_count("b", 1.1, 1.0), 0)
	assert_gte(WaveLogic.charger_count("c", 1.75, 1.0), 1)
	assert_gte(WaveLogic.charger_count("d", 2.7, 1.0), 1)
