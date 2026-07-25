extends GutTest

func test_net_positive_fills_until_cap() -> void:
	var e := EnergySimulator.new()
	e.energy = 10.0
	e.cap = 50.0
	e.produce = 10.0
	e.consume = 2.0
	e.tick(1.0)
	assert_almost_eq(e.energy, 18.0, 0.01)

func test_does_not_exceed_cap() -> void:
	var e := EnergySimulator.new()
	e.energy = 48.0
	e.cap = 50.0
	e.produce = 10.0
	e.consume = 0.0
	e.tick(1.0)
	assert_almost_eq(e.energy, 50.0, 0.01)

func test_throttle_factor_when_empty() -> void:
	var e := EnergySimulator.new()
	e.energy = 0.0
	e.cap = 50.0
	e.produce = 0.0
	e.consume = 5.0
	e.tick(1.0)
	assert_almost_eq(e.throttle, 0.0, 0.01)
	assert_almost_eq(e.energy, 0.0, 0.01)

func test_spend_fails_if_insufficient() -> void:
	var e := EnergySimulator.new()
	e.energy = 1.0
	assert_false(e.try_spend(3.0))
	assert_true(e.try_spend(1.0))
