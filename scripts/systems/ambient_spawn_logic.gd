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
	if pos.x < 0.0 and pos.y < 0.0:
		return "a"
	if pos.x >= 0.0 and pos.y < 0.0:
		return "b"
	if pos.x < 0.0 and pos.y >= 0.0:
		return "c"
	return "d"


static func zone_cap(zone_id: String) -> int:
	return int(ZONE_CAPS.get(zone_id, 2))


static func needed_in_zone(zone_id: String, current_in_zone: int, global_count: int) -> int:
	if global_count >= GLOBAL_CAP:
		return 0
	var cap := zone_cap(zone_id)
	var room_zone := maxi(0, cap - current_in_zone)
	var room_global := maxi(0, GLOBAL_CAP - global_count)
	return mini(room_zone, room_global)


## 0 = sweeper, 1 = cutter, 2 = leech, 3 = brute, 4 = spitfire (ranged)
static func pick_kind(zone_id: String, rng: RandomNumberGenerator) -> int:
	match zone_id:
		"a":
			return 4 if rng.randf() < 0.25 else 0
		"b":
			var rb := rng.randf()
			if rb < 0.28:
				return 4
			if rb < 0.45:
				return 2
			return 0
		"c":
			var r := rng.randf()
			if r < 0.22:
				return 4
			if r < 0.4:
				return 3
			if r < 0.58:
				return 2
			if r < 0.72:
				return 1
			return 0
		"d":
			var r2 := rng.randf()
			if r2 < 0.25:
				return 4
			if r2 < 0.45:
				return 3
			if r2 < 0.65:
				return 2
			if r2 < 0.8:
				return 1
			return 0
		_:
			return 0
