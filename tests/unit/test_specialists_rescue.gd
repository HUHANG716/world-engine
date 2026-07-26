extends GutTest


func before_each() -> void:
	RunState.reset()
	MetaProgress.ensure_specialists()


func test_reward_kinds_include_home_supplies() -> void:
	var found_food := false
	for seed_i in 30:
		var opts := ExpeditionLogic.route_options(0, 0, seed_i)
		for o in opts:
			var r := ExpeditionLogic.reward_for(o)
			if r["kind"] == &"food" or r["kind"] == &"medicine" or r["kind"] == &"survivors":
				found_food = true
				assert_gt(int(r["amount"]), 0)
	assert_true(found_food)


func test_public_card_hides_supply_subtype() -> void:
	var enc := ExpeditionLogic._make_encounter(0, 0, 0, &"purge", &"a", &"food", 1)
	var card := ExpeditionLogic.public_card(enc)
	assert_string_contains(str(card["text"]), "家园补给")
	assert_false(str(card["text"]).contains("食物 +"))


func test_insure_supplies_and_defeat_discards() -> void:
	RunState.add_uninsured_food(4)
	RunState.add_uninsured_medicine(2)
	RunState.add_uninsured_survivors(1)
	var got := RunState.insure_home_supplies()
	assert_eq(int(got["food"]), 4)
	assert_eq(RunState.uninsured_food, 0)
	RunState.add_uninsured_food(3)
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	assert_eq(RunState.uninsured_food, 0)
	assert_eq(RunState.lost_food, 3)


func test_specialist_bonuses() -> void:
	var specs := SpecialistLogic.default_specialists()
	assert_eq(SpecialistLogic.food_bonus(specs), 1)
	assert_eq(SpecialistLogic.clinic_bonus(specs), 1)
	assert_almost_eq(SpecialistLogic.craft_mult(specs), 0.9, 0.001)
	specs["agronomist"] = false
	assert_eq(SpecialistLogic.food_bonus(specs), 0)


func test_day_inputs_include_specialist_food() -> void:
	var d := FacilityLogic.day_inputs(1, 1, 1, 1, 0, 0, 0, 4, SpecialistLogic.default_specialists())
	assert_eq(int(d["food_prod"]), 3 + 1)
	assert_eq(int(d["clinic_power"]), 1 + 1)


func test_rescue_encounter() -> void:
	var enc := ExpeditionLogic.rescue_encounter(9001)
	assert_true(bool(enc.get("rescue", false)))
	var r := ExpeditionLogic.reward_for(enc)
	assert_eq(r["kind"], &"survivors")
	assert_eq(int(r["amount"]), 3)
	assert_eq(int(r.get("bonus_food", 0)), 3)


func test_specialists_default_on_empty() -> void:
	MetaProgress.specialists = {}
	MetaProgress.ensure_specialists()
	assert_true(bool(MetaProgress.specialists["agronomist"]))
