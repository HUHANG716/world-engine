class_name ModuleDef
extends Resource

@export var id: StringName
@export var display_name: String
@export var emoji: String = "📦"
@export var description: String = ""
@export var metal_cost: int = 10
@export var max_hp: float = 50.0
@export var energy_produce: float = 0.0  # per second
@export var energy_consume: float = 0.0  # per second idle
@export var energy_cap_bonus: float = 0.0
@export var is_core: bool = false
@export var is_leg: bool = false
@export var is_turret: bool = false
@export var is_purifier: bool = false
@export var is_scrap_arm: bool = false
@export var turret_damage: float = 0.0
@export var turret_range: float = 160.0
@export var turret_cooldown: float = 0.5
@export var turret_energy_per_shot: float = 2.0
@export var color: Color = Color.WHITE


func turret_pellets_per_shot() -> int:
	return 2 if id == &"scatter_turret" else 1


func theoretical_dps() -> float:
	if not is_turret or turret_cooldown <= 0.0:
		return 0.0
	return turret_damage * float(turret_pellets_per_shot()) / turret_cooldown


func theoretical_fire_energy_per_sec() -> float:
	if not is_turret or turret_cooldown <= 0.0:
		return 0.0
	return turret_energy_per_shot / turret_cooldown
