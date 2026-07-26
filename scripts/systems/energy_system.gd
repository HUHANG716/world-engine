class_name EnergySimulator
extends RefCounted

var energy: float = 0.0
var cap: float = 50.0
var produce: float = 0.0
var consume: float = 0.0
var throttle: float = 1.0  # 0..1 for optional systems

func tick(delta: float) -> void:
	var net := produce - consume
	energy = clampf(energy + net * delta, 0.0, cap)
	if consume <= 0.0:
		throttle = 1.0
	elif energy <= 0.001 and net <= 0.0:
		throttle = 0.0
	else:
		throttle = 1.0

func try_spend(amount: float) -> bool:
	if energy < amount:
		return false
	energy -= amount
	return true


## Drain up to amount; returns actual spent. Never goes below 0.
func force_drain(amount: float) -> float:
	if amount <= 0.0 or energy <= 0.0:
		return 0.0
	var spent := minf(energy, amount)
	energy -= spent
	return spent
