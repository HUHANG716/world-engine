extends GutTest


func test_housing_and_food_tables() -> void:
	assert_eq(FacilityLogic.housing_cap(1), 6)
	assert_eq(FacilityLogic.housing_cap(3), 14)
	assert_eq(FacilityLogic.greenhouse_base_food(1), 3)
	assert_eq(FacilityLogic.greenhouse_base_food(2), 5)


func test_day_inputs_adds_food_jobs() -> void:
	var none := {"agronomist": false, "foreman": false, "medic": false}
	var d := FacilityLogic.day_inputs(1, 1, 1, 1, 2, 0, 0, 4, none)
	assert_eq(int(d["food_prod"]), 5)
	assert_eq(int(d["housing_cap"]), 6)
	assert_eq(int(d["clinic_power"]), 1)


func test_clamp_jobs_respects_healthy_and_caps() -> void:
	var j := FacilityLogic.clamp_jobs(5, 5, 5, 2, 1, 1, 1)
	assert_eq(int(j["jobs_food"]) + int(j["jobs_eng"]) + int(j["jobs_med"]), 2)
	assert_lte(int(j["jobs_food"]), FacilityLogic.food_job_cap(1))


func test_craft_cost_applies_discount() -> void:
	var none := {"agronomist": false, "foreman": false, "medic": false}
	var base := FacilityLogic.craft_cost(20, 1, none)
	var disc := FacilityLogic.craft_cost(20, 3, none)
	assert_eq(base, 10)
	assert_lt(disc, base)


func test_append_module_adjacent_to_default_chassis() -> void:
	var ch := ChassisLogic.default_chassis()
	var r := FacilityLogic.append_module(ch, &"solar")
	assert_true(bool(r["ok"]))
	assert_eq(r["chassis"].size(), 4)
	var cell: Vector2i = r["cell"]
	assert_ne(cell, Vector2i(-999, -999))


func test_append_rejects_core() -> void:
	var r := FacilityLogic.append_module(ChassisLogic.default_chassis(), &"core")
	assert_false(bool(r["ok"]))


func test_upgrade_cost_ladder() -> void:
	assert_eq(FacilityLogic.upgrade_cost(1), 8)
	assert_eq(FacilityLogic.upgrade_cost(2), 14)
	assert_eq(FacilityLogic.upgrade_cost(3), -1)


func test_meta_upgrade_and_craft() -> void:
	MetaProgress.scrap_core = 50
	MetaProgress.dorm_level = 1
	MetaProgress.greenhouse_level = 1
	MetaProgress.workshop_level = 1
	MetaProgress.clinic_level = 1
	MetaProgress.jobs_food = 0
	MetaProgress.jobs_eng = 1
	MetaProgress.jobs_med = 0
	MetaProgress.healthy_count = 4
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	assert_true(MetaProgress.try_upgrade_facility(&"dorm"))
	assert_eq(MetaProgress.dorm_level, 2)
	assert_eq(MetaProgress.housing_cap, 10)
	var before := MetaProgress.base_chassis.size()
	assert_true(MetaProgress.try_craft_base_module(&"solar"))
	assert_eq(MetaProgress.base_chassis.size(), before + 1)


func test_craft_requires_eng_job() -> void:
	MetaProgress.scrap_core = 50
	MetaProgress.jobs_eng = 0
	MetaProgress.workshop_level = 1
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	assert_false(MetaProgress.try_craft_base_module(&"leg"))
