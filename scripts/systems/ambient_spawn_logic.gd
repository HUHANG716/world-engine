class_name AmbientSpawnLogic
extends RefCounted

## Pure helpers for ambient (wild) enemy population.

const ZONE_CAPS := {
	"a": 2,
	"b": 3,
	"c": 4,
	"d": 3,
}
const GLOBAL_CAP := 10


static func zone_at(pos: Vector2) -> String:
	var best_id := "a"
	var best_d := INF
	for z in WorldMap.ZONES:
		var c: Vector2 = z["center"] as Vector2
		var d := pos.distance_squared_to(c)
		if d < best_d:
			best_d = d
			best_id = str(z["id"])
	return best_id



## Soft floors so 0% repair free-roam still escalates (time / loot), repair stays primary.
const TIME_FLOOR_FULL_SEC := 420.0  # 7 min → time floor 0.5
const TIME_FLOOR_CAP := 0.5
const LOOT_FLOOR_FULL_METAL := 180.0
const LOOT_FLOOR_CAP := 0.45


## 0..1 map pressure: max(repair, time floor, loot floor).
static func escalation(repair: float, elapsed_sec: float = 0.0, metal_gained: float = 0.0) -> float:
	var from_repair := clampf(repair / 100.0, 0.0, 1.0)
	var time_floor := 0.0
	if TIME_FLOOR_FULL_SEC > 0.0:
		time_floor = clampf(elapsed_sec / TIME_FLOOR_FULL_SEC, 0.0, 1.0) * TIME_FLOOR_CAP
	var loot_floor := 0.0
	if LOOT_FLOOR_FULL_METAL > 0.0:
		loot_floor = clampf(metal_gained / LOOT_FLOOR_FULL_METAL, 0.0, 1.0) * LOOT_FLOOR_CAP
	return clampf(maxf(from_repair, maxf(time_floor, loot_floor)), 0.0, 1.0)


static func metal_gained_from_run() -> float:
	return maxf(0.0, float(RunState.metal + RunState.metal_spent - Balance.START_METAL))


static func run_escalation(repair: float = -1.0) -> float:
	var r := RunState.repair if repair < 0.0 else repair
	return escalation(r, RunState.elapsed, metal_gained_from_run())


static func zone_cap(
	zone_id: String,
	active_zone: String = "",
	repair: float = 0.0,
	elapsed_sec: float = 0.0,
	metal_gained: float = 0.0
) -> int:
	var base := int(ZONE_CAPS.get(zone_id, 2))
	if active_zone != "" and zone_id == active_zone:
		# Active zone fills up as pressure rises (+0..3).
		base += int(round(escalation(repair, elapsed_sec, metal_gained) * 3.0))
	return base


static func global_cap(
	repair: float = 0.0,
	active_zone: String = "",
	elapsed_sec: float = 0.0,
	metal_gained: float = 0.0
) -> int:
	var bonus := int(round(escalation(repair, elapsed_sec, metal_gained) * 4.0))
	# Finale active: slightly higher ceiling.
	if active_zone == "d":
		bonus += 1
	return GLOBAL_CAP + bonus


static func needed_in_zone(
	zone_id: String,
	current_in_zone: int,
	global_count: int,
	active_zone: String = "",
	repair: float = 0.0,
	elapsed_sec: float = 0.0,
	metal_gained: float = 0.0
) -> int:
	var gcap := global_cap(repair, active_zone, elapsed_sec, metal_gained)
	if global_count >= gcap:
		return 0
	var cap := zone_cap(zone_id, active_zone, repair, elapsed_sec, metal_gained)
	var room_zone := maxi(0, cap - current_in_zone)
	var room_global := maxi(0, gcap - global_count)
	return mini(room_zone, room_global)


## 0 = sweeper, 1 = cutter, 2 = leech, 3 = brute, 4 = spitfire, 8 = charger
static func pick_kind(zone_id: String, rng: RandomNumberGenerator) -> int:
	match zone_id:
		"a":
			return 4 if rng.randf() < 0.25 else 0
		"b":
			var rb := rng.randf()
			if rb < 0.22:
				return 4
			if rb < 0.36:
				return 8
			if rb < 0.52:
				return 2
			return 0
		"c":
			var r := rng.randf()
			if r < 0.18:
				return 4
			if r < 0.34:
				return 8
			if r < 0.48:
				return 3
			if r < 0.62:
				return 2
			if r < 0.74:
				return 1
			return 0
		"d":
			var r2 := rng.randf()
			if r2 < 0.2:
				return 4
			if r2 < 0.38:
				return 8
			if r2 < 0.54:
				return 3
			if r2 < 0.7:
				return 2
			if r2 < 0.82:
				return 1
			return 0
		_:
			return 0
