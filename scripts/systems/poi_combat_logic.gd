class_name PoiCombatLogic
extends RefCounted


static func zone_mult(zone_id: String, escalation: float) -> float:
	var zmult := 1.0
	match zone_id:
		"b":
			zmult = 1.15
		"c":
			zmult = 1.35
		"d":
			zmult = 1.55
	zmult *= 1.0 + clampf(escalation, 0.0, 1.0) * 0.45
	return zmult


## elite = true for elite_cache POIs.
static func outpost_guard_jobs(zone_id: String, elite: bool, escalation: float) -> Array:
	var zmult := zone_mult(zone_id, escalation)
	var jobs: Array = []
	if zone_id == "a" and not elite:
		jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
		jobs.append(_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false))
		return jobs
	if zone_id in ["c", "d"] or elite:
		jobs.append(_job("caller", Balance.CALLER_HP * 1.1 * zmult, Balance.CALLER_SPEED, Balance.CALLER_DAMAGE * zmult, Balance.CALLER_ATTACK_INTERVAL, false))
	else:
		jobs.append(_job("silencer", Balance.SILENCER_HP * zmult, Balance.SILENCER_SPEED, Balance.SILENCER_DAMAGE * zmult, Balance.SILENCER_ATTACK_INTERVAL, false))
	jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
	jobs.append(_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false))
	if elite or zone_id in ["c", "d"]:
		jobs.append(_job("cutter", Balance.CUTTER_HP * zmult, Balance.CUTTER_SPEED, Balance.CUTTER_DAMAGE * zmult, Balance.CUTTER_ATTACK_INTERVAL, true))
	if elite and escalation >= 0.5:
		jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.2 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
	return jobs


static func mine_guard_jobs(zone_id: String, escalation: float) -> Array:
	var zmult := zone_mult(zone_id, escalation)
	var jobs: Array = [
		_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE * zmult, 1.0, false),
		_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE * zmult, 1.0, false),
		_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false),
		_job("leech", Balance.LEECH_HP * zmult, Balance.LEECH_SPEED, Balance.LEECH_DAMAGE, 1.0, false),
	]
	if zone_id in ["c", "d"] or escalation >= 0.55:
		jobs.append(_job("brute", Balance.BRUTE_HP * 0.9 * zmult, Balance.BRUTE_SPEED, Balance.BRUTE_DAMAGE * zmult, 1.3, false))
	return jobs


## use_spitfire: true → spit; false → sweeper (caller rolls randf).
static func mine_pressure_job(use_spitfire: bool) -> Dictionary:
	if use_spitfire:
		return _job("spitfire", Balance.SPITFIRE_HP * 0.9, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE, Balance.SPITFIRE_ATTACK_INTERVAL, false)
	return _job("sweeper", Balance.SWEEPER_HP, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE, 1.0, false)


static func _job(kind: String, hp: float, spd: float, dmg: float, iv: float, legs: bool) -> Dictionary:
	return {"kind": kind, "hp": hp, "spd": spd, "dmg": dmg, "iv": iv, "legs": legs}
