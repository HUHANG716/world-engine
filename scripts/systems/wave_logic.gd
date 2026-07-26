class_name WaveLogic
extends RefCounted

enum State { IDLE, PREPARE, COMBAT, DONE }

var state: State = State.IDLE
var prepare_left: float = 0.0
var wave_started: bool = false
var wave_cleared: bool = false


static func scaled_sweeper_count(power: float) -> int:
	return maxi(1, int(round(Balance.SWEEPER_COUNT * power)))


static func scaled_cutter_count(power: float) -> int:
	var n := maxi(0, int(round(Balance.CUTTER_COUNT * power)))
	if power >= 1.5:
		n = maxi(1, n)
	return n


## Leech spawns by zone: A never; B sparse; C/D mid-late pressure. `fraction` scales each pulse.
static func leech_count(zone_id: String, power: float, fraction: float = 1.0) -> int:
	match zone_id:
		"a":
			return 0
		"b":
			return maxi(0, int(round(0.5 * power * fraction)))
		"c":
			var c := int(round(1.2 * power * fraction))
			if fraction > 0.9:
				return maxi(1, c)
			return maxi(0, c)
		"d":
			var d := int(round(1.5 * power * fraction))
			if fraction > 0.9:
				return maxi(2, d)
			return maxi(1, d)
		_:
			return 0


## Spitfire: ranged kiting shooters. Sparse A, more later.
static func spitfire_count(zone_id: String, power: float, fraction: float = 1.0) -> int:
	match zone_id:
		"a":
			return maxi(0, int(round(0.35 * power * fraction)))
		"b":
			return maxi(1, int(round(0.7 * power * fraction))) if fraction > 0.4 else maxi(0, int(round(0.7 * power * fraction)))
		"c":
			return maxi(1, int(round(1.0 * power * fraction))) if fraction > 0.3 else maxi(0, int(round(1.0 * power * fraction)))
		"d":
			return maxi(2, int(round(1.2 * power * fraction))) if fraction > 0.3 else maxi(1, int(round(1.2 * power * fraction)))
		_:
			return 0


## Charger: face-rush dash units. Sparse B+, denser C/D.
static func charger_count(zone_id: String, power: float, fraction: float = 1.0) -> int:
	match zone_id:
		"a":
			return 0
		"b":
			return maxi(0, int(round(0.55 * power * fraction)))
		"c":
			var c := int(round(0.85 * power * fraction))
			if fraction > 0.5:
				return maxi(1, c)
			return maxi(0, c)
		"d":
			var d := int(round(1.1 * power * fraction))
			if fraction > 0.3:
				return maxi(1, d)
			return maxi(0, d)
		_:
			return 0


## Brute: tanky slow units, C/D focus.
static func brute_count(zone_id: String, power: float, fraction: float = 1.0) -> int:
	match zone_id:
		"a", "b":
			return 0
		"c":
			return maxi(0, int(round(0.6 * power * fraction)))
		"d":
			var n := int(round(0.9 * power * fraction))
			if fraction > 0.3:
				return maxi(1, n)
			return maxi(0, n)
		_:
			return 0


## Combat pulse plan: when (seconds after combat start) and what fraction of base counts.
## A = single pack; B = 2 waves; C/D = multi-wave pressure.
static func pulse_plan(zone_id: String) -> Array:
	match zone_id:
		"a":
			return [{"t": 0.0, "frac": 1.0}]
		"b":
			return [{"t": 0.0, "frac": 0.55}, {"t": 6.5, "frac": 0.5}]
		"c":
			return [
				{"t": 0.0, "frac": 0.4},
				{"t": 5.0, "frac": 0.4},
				{"t": 9.5, "frac": 0.35},
			]
		"d":
			return [
				{"t": 0.0, "frac": 0.35},
				{"t": 5.0, "frac": 0.35},
				{"t": 10.0, "frac": 0.4},
			]
		_:
			return [{"t": 0.0, "frac": 1.0}]


## kind: 0 none, 5 silencer, 6 caller
static func elite_kind_for_pulse(zone_id: String, pulse_index: int, pulse_count: int) -> int:
	if zone_id == "a" or pulse_count <= 0:
		return 0
	var last := pulse_count - 1
	match zone_id:
		"b":
			return 5 if pulse_index == last else 0
		"c", "d":
			# Mid pulse (index 1 when ≥3 pulses); else last-1 if only 2
			if pulse_count >= 3 and pulse_index == 1:
				return 6
			if pulse_count == 2 and pulse_index == 0:
				return 6
			return 0
		_:
			return 0


static func boss_on_final_pulse(zone_id: String) -> bool:
	return zone_id == "c" or zone_id == "d"


static func pulse_plan_for(profile_id: String, objective_id: StringName) -> Array:
	if objective_id != &"survive":
		return pulse_plan(profile_id)
	return [
		{"t": 0.0, "frac": 0.45},
		{"t": 7.0, "frac": 0.45},
		{"t": 14.0, "frac": 0.5},
		{"t": 21.0, "frac": 0.55},
		{"t": 28.0, "frac": 0.6},
	]


static func trash_scale_for_special(has_elite: bool, has_boss: bool) -> float:
	if has_elite or has_boss:
		return Balance.SPECIAL_TRASH_SCALE
	return 1.0


func on_repair(repair: float, prepare_time: float = -1.0) -> void:
	if state == State.IDLE and repair >= Balance.WAVE_REPAIR_THRESHOLD:
		force_prepare(prepare_time)


func force_prepare(prepare_time: float = -1.0) -> void:
	if state != State.IDLE:
		return
	state = State.PREPARE
	if prepare_time < 0.0:
		prepare_left = Balance.PREPARE_TIME
	else:
		prepare_left = prepare_time
	wave_started = true


func tick(delta: float) -> void:
	if state == State.PREPARE:
		prepare_left -= delta
		if prepare_left <= 0.0:
			prepare_left = 0.0
			state = State.COMBAT


func notify_combat_spawned() -> void:
	pass


func notify_enemies_cleared() -> void:
	if state == State.COMBAT:
		wave_cleared = true
		state = State.DONE


func reset_for_next_beacon() -> void:
	state = State.IDLE
	prepare_left = 0.0
	wave_started = false
	wave_cleared = false


func should_win(repair: float) -> bool:
	return repair >= 100.0 and wave_cleared
