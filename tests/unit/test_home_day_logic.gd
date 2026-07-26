extends GutTest


func _base_state() -> Dictionary:
	return {
		"food": 8,
		"medicine": 2,
		"housing_cap": 6,
		"healthy_count": 4,
		"hungry_count": 0,
		"sick_count": 0,
		"days_unhoused": 0,
		"home_day": 0,
		"food_prod": 3,
		"clinic_power": 2,
	}


func test_population_sum() -> void:
	var s := _base_state()
	assert_eq(HomeDayLogic.population(s), 4)


func test_feed_all_when_food_enough() -> void:
	var s := _base_state()
	s["food"] = 10
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["healthy_count"]), 4)
	assert_eq(int(n["hungry_count"]), 0)
	assert_eq(int(n["food"]), 9)
	assert_eq(int(n["home_day"]), 1)


func test_no_food_healthy_become_hungry() -> void:
	var s := _base_state()
	s["food"] = 0
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(HomeDayLogic.population(n), 4)
	assert_eq(int(n["hungry_count"]), 1)
	assert_eq(int(n["healthy_count"]), 3)


func test_hungry_then_sick_then_death() -> void:
	var s := {
		"food": 0,
		"medicine": 0,
		"housing_cap": 10,
		"healthy_count": 0,
		"hungry_count": 0,
		"sick_count": 5,
		"days_unhoused": 0,
		"home_day": 0,
	}
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["sick_count"]), 3)
	assert_eq(HomeDayLogic.population(n), 3)


func test_clinic_heals_sick() -> void:
	var s := _base_state()
	s["healthy_count"] = 0
	s["sick_count"] = 2
	s["medicine"] = 2
	s["food"] = 10
	s["clinic_power"] = 2
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["sick_count"]), 0)
	assert_eq(int(n["healthy_count"]), 2)
	assert_eq(int(n["medicine"]), 0)


func test_clinic_power_limits_heals() -> void:
	var s := _base_state()
	s["healthy_count"] = 0
	s["sick_count"] = 2
	s["medicine"] = 2
	s["food"] = 10
	s["clinic_power"] = 1
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["sick_count"]), 1)
	assert_eq(int(n["healthy_count"]), 1)
	assert_eq(int(n["medicine"]), 1)


func test_survivors_join_and_eat() -> void:
	var s := _base_state()
	s["food"] = 10
	var r := HomeDayLogic.resolve(s, {"survivors": 2, "food": 0, "medicine": 0})
	var n: Dictionary = r["state"]
	assert_eq(HomeDayLogic.population(n), 6)
	assert_eq(int(n["food"]), 7)


func test_unhoused_two_days_leave() -> void:
	var s := _base_state()
	s["housing_cap"] = 2
	s["healthy_count"] = 4
	s["food"] = 20
	s["days_unhoused"] = 1
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(HomeDayLogic.population(n), 2)


func test_forecast_present() -> void:
	var r := HomeDayLogic.resolve(_base_state(), {})
	assert_true(r.has("forecast"))
	assert_true(r["forecast"].has("food"))


func test_meta_snapshot_and_apply_day() -> void:
	MetaProgress.healthy_count = 4
	MetaProgress.hungry_count = 0
	MetaProgress.sick_count = 0
	MetaProgress.food = 8
	MetaProgress.medicine = 2
	MetaProgress.housing_cap = 6
	MetaProgress.days_unhoused = 0
	MetaProgress.home_day = 2
	var snap := MetaProgress.home_state_dict()
	var r := HomeDayLogic.resolve(snap, {})
	MetaProgress.apply_day_result(r)
	assert_eq(MetaProgress.home_day, 3)


func test_checkpoint_advances_home_day_via_settle() -> void:
	MetaProgress.home_day = 1
	MetaProgress.food = 20
	MetaProgress.healthy_count = 2
	MetaProgress.hungry_count = 0
	MetaProgress.sick_count = 0
	MetaProgress.medicine = 0
	MetaProgress.housing_cap = 6
	MetaProgress.days_unhoused = 0
	MetaProgress.scrap_core = 10
	var before := MetaProgress.home_day
	var r := MetaProgress.settle_checkpoint(0, {})
	assert_eq(MetaProgress.home_day, before + 1)
	assert_true(r.has("forecast"))
	assert_eq(MetaProgress.scrap_core, 10)
