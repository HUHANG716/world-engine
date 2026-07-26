class_name ChargerLogic
extends RefCounted
## Pure phase machine for face-rush charger.


const APPROACH := 0
const WINDUP := 1
const DASH := 2
const COOLDOWN := 3


static func should_start_windup(dist: float, trigger: float) -> bool:
	return dist <= trigger


static func dash_damage(base: float) -> float:
	return base * Balance.CHARGER_DASH_DAMAGE_MULT


## Advance timed phases. APPROACH is not timer-driven.
static func tick_phase(phase: int, timer: float, delta: float) -> Dictionary:
	if phase == APPROACH:
		return {"phase": phase, "timer": 0.0}
	var t := timer - delta
	if t > 0.0:
		return {"phase": phase, "timer": t}
	match phase:
		WINDUP:
			return {"phase": DASH, "timer": Balance.CHARGER_DASH_TIME}
		DASH:
			return {"phase": COOLDOWN, "timer": Balance.CHARGER_COOLDOWN}
		COOLDOWN:
			return {"phase": APPROACH, "timer": 0.0}
		_:
			return {"phase": APPROACH, "timer": 0.0}


static func begin_windup() -> Dictionary:
	return {"phase": WINDUP, "timer": Balance.CHARGER_WINDUP}
