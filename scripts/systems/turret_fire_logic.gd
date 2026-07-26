class_name TurretFireLogic
extends RefCounted

## Pure helpers for turret fire timing. Silence slows recover only (not assigned CD).


static func recover_delta(delta: float, silence_mult: float) -> float:
	return delta / maxf(silence_mult, 1.0)


static func assigned_cooldown(base_cd: float, buff_mult: float, _silence_mult: float = 1.0) -> float:
	# Silence is applied via recover_delta only — do not multiply here (avoids 2.2²).
	return base_cd * buff_mult
