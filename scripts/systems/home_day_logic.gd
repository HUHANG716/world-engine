class_name HomeDayLogic
extends RefCounted

const DEFAULT_FOOD_PROD := 3
const FOOD_PER_PERSON := 1


static func population(state: Dictionary) -> int:
	return (
		maxi(0, int(state.get("healthy_count", 0)))
		+ maxi(0, int(state.get("hungry_count", 0)))
		+ maxi(0, int(state.get("sick_count", 0)))
	)


static func resolve(state: Dictionary, incoming: Dictionary = {}) -> Dictionary:
	var log: PackedStringArray = []
	var s := _clone_state(state)
	_add_incoming(s, incoming, log)
	_produce(s, log)
	_feed(s, log)
	_housing(s, log)
	_clinic(s, log)
	s["home_day"] = int(s.get("home_day", 0)) + 1
	log.append("家园进入第 %d 天" % int(s["home_day"]))
	var forecast := _build_forecast(s)
	return {"state": s, "log": log, "forecast": forecast}


static func _clone_state(state: Dictionary) -> Dictionary:
	return {
		"food": maxi(0, int(state.get("food", 0))),
		"medicine": maxi(0, int(state.get("medicine", 0))),
		"housing_cap": maxi(0, int(state.get("housing_cap", 6))),
		"healthy_count": maxi(0, int(state.get("healthy_count", 0))),
		"hungry_count": maxi(0, int(state.get("hungry_count", 0))),
		"sick_count": maxi(0, int(state.get("sick_count", 0))),
		"days_unhoused": maxi(0, int(state.get("days_unhoused", 0))),
		"home_day": maxi(0, int(state.get("home_day", 0))),
		"food_prod": maxi(0, int(state.get("food_prod", DEFAULT_FOOD_PROD))),
		"clinic_power": maxi(0, int(state.get("clinic_power", 1))),
	}


static func _add_incoming(s: Dictionary, incoming: Dictionary, log: PackedStringArray) -> void:
	var add_food := maxi(0, int(incoming.get("food", 0)))
	var add_med := maxi(0, int(incoming.get("medicine", 0)))
	var survivors := maxi(0, int(incoming.get("survivors", 0)))
	if add_food > 0:
		s["food"] = int(s["food"]) + add_food
		log.append("入账食物 +%d" % add_food)
	if add_med > 0:
		s["medicine"] = int(s["medicine"]) + add_med
		log.append("入账药品 +%d" % add_med)
	if survivors > 0:
		s["healthy_count"] = int(s["healthy_count"]) + survivors
		log.append("新幸存者 +%d" % survivors)


static func _produce(s: Dictionary, log: PackedStringArray) -> void:
	var prod := maxi(0, int(s.get("food_prod", DEFAULT_FOOD_PROD)))
	s["food"] = int(s["food"]) + prod
	log.append("设施产出食物 +%d" % prod)


static func _feed(s: Dictionary, log: PackedStringArray) -> void:
	var healthy := int(s["healthy_count"])
	var hungry := int(s["hungry_count"])
	var sick := int(s["sick_count"])
	var food := int(s["food"])
	var pop := healthy + hungry + sick
	if pop <= 0:
		return
	# Scarce food: feed sick → hungry → healthy
	var feed_sick := mini(sick, food)
	food -= feed_sick
	var feed_hungry := mini(hungry, food)
	food -= feed_hungry
	var feed_healthy := mini(healthy, food)
	food -= feed_healthy
	s["food"] = food
	var unfed_sick := sick - feed_sick
	var unfed_hungry := hungry - feed_hungry
	var unfed_healthy := healthy - feed_healthy
	# Fed hungry recover; fed sick stay sick until clinic; unfed worsen/die
	var next_healthy := feed_healthy + feed_hungry
	var next_hungry := unfed_healthy
	var next_sick := feed_sick + unfed_hungry
	var deaths := unfed_sick
	s["healthy_count"] = next_healthy
	s["hungry_count"] = next_hungry
	s["sick_count"] = next_sick
	var meals := feed_sick + feed_hungry + feed_healthy
	log.append("进食 %d 人" % meals)
	if next_hungry > 0:
		log.append("新饥饿 %d" % next_hungry)
	if unfed_hungry > 0:
		log.append("恶化为患病 %d" % unfed_hungry)
	if deaths > 0:
		log.append("死亡 %d" % deaths)


static func _housing(s: Dictionary, log: PackedStringArray) -> void:
	var pop := population(s)
	var cap := int(s["housing_cap"])
	var unhoused := maxi(0, pop - cap)
	if unhoused <= 0:
		s["days_unhoused"] = 0
		return
	s["days_unhoused"] = int(s["days_unhoused"]) + 1
	log.append("无房 %d 人（连续 %d 日）" % [unhoused, int(s["days_unhoused"])])
	if int(s["days_unhoused"]) < 2:
		return
	var left := unhoused
	left = _remove_from_pool(s, "healthy_count", left)
	left = _remove_from_pool(s, "hungry_count", left)
	left = _remove_from_pool(s, "sick_count", left)
	var gone := unhoused - left
	if gone > 0:
		log.append("离开 %d 人（长期无房）" % gone)
	s["days_unhoused"] = 0


static func _remove_from_pool(s: Dictionary, key: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var have := int(s[key])
	var take := mini(have, amount)
	s[key] = have - take
	return amount - take


static func _clinic(s: Dictionary, log: PackedStringArray) -> void:
	var power := maxi(0, int(s.get("clinic_power", 1)))
	var healed := 0
	while healed < power and int(s["medicine"]) > 0 and int(s["sick_count"]) > 0:
		s["medicine"] = int(s["medicine"]) - 1
		s["sick_count"] = int(s["sick_count"]) - 1
		s["healthy_count"] = int(s["healthy_count"]) + 1
		healed += 1
	if healed > 0:
		log.append("诊所治愈 %d" % healed)


static func _build_forecast(s: Dictionary) -> Dictionary:
	var sim := _clone_state(s)
	var dummy: PackedStringArray = []
	_produce(sim, dummy)
	var pop_before := population(sim)
	_feed(sim, dummy)
	var deaths := maxi(0, pop_before - population(sim))
	var unhoused := maxi(0, population(sim) - int(sim["housing_cap"]))
	return {
		"food": int(sim["food"]),
		"population": population(sim),
		"deaths_risk": deaths,
		"unhoused": unhoused,
		"healthy_count": int(sim["healthy_count"]),
		"hungry_count": int(sim["hungry_count"]),
		"sick_count": int(sim["sick_count"]),
	}
