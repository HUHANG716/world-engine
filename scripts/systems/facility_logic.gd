class_name FacilityLogic
extends RefCounted

const CRAFT_IDS: Array[StringName] = [
	&"leg", &"solar", &"battery", &"purifier", &"gun_turret", &"scrap_arm", &"armor_plate", &"generator",
]

const METAL_FALLBACK := {
	&"leg": 18,
	&"solar": 18,
	&"battery": 22,
	&"purifier": 42,
	&"gun_turret": 38,
	&"scrap_arm": 26,
	&"armor_plate": 32,
	&"generator": 28,
}


static func clamp_level(level: int) -> int:
	return clampi(level, 1, 3)


static func housing_cap(dorm_level: int) -> int:
	match clamp_level(dorm_level):
		1:
			return 6
		2:
			return 10
		_:
			return 14


static func greenhouse_base_food(level: int) -> int:
	match clamp_level(level):
		1:
			return 3
		2:
			return 5
		_:
			return 8


static func workshop_eng_cap(level: int) -> int:
	match clamp_level(level):
		1:
			return 2
		2:
			return 3
		_:
			return 4


static func workshop_discount(level: int) -> float:
	match clamp_level(level):
		1:
			return 0.0
		2:
			return 0.1
		_:
			return 0.2


static func clinic_power(level: int) -> int:
	return clamp_level(level)


static func food_job_cap(greenhouse_level: int) -> int:
	return clamp_level(greenhouse_level) + 1


static func med_job_cap(clinic_level: int) -> int:
	return clamp_level(clinic_level)


static func upgrade_cost(current_level: int) -> int:
	if current_level >= 3:
		return -1
	if current_level <= 1:
		return 8
	return 14


static func day_inputs(
	dorm_level: int,
	greenhouse_level: int,
	_workshop_level: int,
	clinic_level: int,
	jobs_food: int,
	_jobs_eng: int,
	_jobs_med: int,
	_healthy: int,
	specialists: Dictionary = {}
) -> Dictionary:
	var jf := maxi(0, jobs_food)
	var specs := SpecialistLogic.normalize(specialists)
	return {
		"food_prod": greenhouse_base_food(greenhouse_level) + jf + SpecialistLogic.food_bonus(specs),
		"housing_cap": housing_cap(dorm_level),
		"clinic_power": clinic_power(clinic_level) + SpecialistLogic.clinic_bonus(specs),
	}


static func clamp_jobs(
	jobs_food: int,
	jobs_eng: int,
	jobs_med: int,
	healthy: int,
	greenhouse_level: int,
	workshop_level: int,
	clinic_level: int
) -> Dictionary:
	var jf := clampi(jobs_food, 0, food_job_cap(greenhouse_level))
	var je := clampi(jobs_eng, 0, workshop_eng_cap(workshop_level))
	var jm := clampi(jobs_med, 0, med_job_cap(clinic_level))
	var pool := maxi(0, healthy)
	# Trim from eng then med then food if over pool
	var total := jf + je + jm
	while total > pool:
		if je > 0:
			je -= 1
		elif jm > 0:
			jm -= 1
		elif jf > 0:
			jf -= 1
		else:
			break
		total = jf + je + jm
	return {"jobs_food": jf, "jobs_eng": je, "jobs_med": jm}


static func metal_cost_of(id: StringName) -> int:
	return int(METAL_FALLBACK.get(id, 20))


static func craft_cost(module_metal_cost: int, workshop_level: int, specialists: Dictionary = {}) -> int:
	var disc := workshop_discount(workshop_level)
	var mult := SpecialistLogic.craft_mult(SpecialistLogic.normalize(specialists))
	return maxi(1, ceili(float(maxi(1, module_metal_cost)) * 0.5 * (1.0 - disc) * mult))


static func craft_cost_for_id(id: StringName, workshop_level: int, specialists: Dictionary = {}) -> int:
	return craft_cost(metal_cost_of(id), workshop_level, specialists)


static func _occupied_cells(chassis: Array) -> Dictionary:
	var occ: Dictionary = {}
	for item in ChassisLogic.normalize(chassis):
		if bool(item.get("destroyed", false)):
			continue
		var c: Array = item["cell"]
		occ[Vector2i(int(c[0]), int(c[1]))] = true
	return occ


static func find_build_cell(chassis: Array) -> Vector2i:
	var occ := _occupied_cells(chassis)
	if occ.is_empty():
		return Vector2i(0, 0)
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	var keys: Array = occ.keys()
	keys.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	for cell in keys:
		for d in dirs:
			var n: Vector2i = cell + d
			if not occ.has(n):
				return n
	return Vector2i(-999, -999)


static func append_module(chassis: Array, id: StringName) -> Dictionary:
	if id == &"core" or id == &"":
		return {"ok": false, "chassis": ChassisLogic.normalize(chassis), "cell": Vector2i(-999, -999)}
	if not CRAFT_IDS.has(id):
		return {"ok": false, "chassis": ChassisLogic.normalize(chassis), "cell": Vector2i(-999, -999)}
	var cell := find_build_cell(chassis)
	if cell.x == -999:
		return {"ok": false, "chassis": ChassisLogic.normalize(chassis), "cell": cell}
	var next: Array = ChassisLogic.normalize(chassis)
	next.append(ChassisLogic.entry(cell, id, false))
	return {"ok": true, "chassis": next, "cell": cell}
