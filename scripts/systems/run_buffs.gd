extends Node
## Autoload RunBuffs — run-scoped stacking multipliers and exclusive flags.

const BASE_BUFF_PATHS := [
	"res://data/buffs/scrap_yield.tres",
	"res://data/buffs/power_trim.tres",
	"res://data/buffs/servo_tune.tres",
	"res://data/buffs/recycle_protocol.tres",
	"res://data/buffs/overbore.tres",
	"res://data/buffs/cleanse_boost.tres",
	"res://data/buffs/core_plate.tres",
	"res://data/buffs/ablative.tres",
	"res://data/buffs/metal_airdrop.tres",
	"res://data/buffs/barrage_protocol.tres",
	"res://data/buffs/emergency_shield.tres",
	"res://data/buffs/coolant_loop.tres",
	"res://data/buffs/junk_magnet.tres",
	"res://data/buffs/sharp_rounds.tres",
	"res://data/buffs/grid_boost.tres",
	"res://data/buffs/iron_will.tres",
	"res://data/buffs/long_barrel.tres",
]

const UNLOCK_BUFFS := {
	"unlock_buff_kinetic": "res://data/buffs/kinetic_recycle.tres",
	"unlock_buff_sentinel": "res://data/buffs/sentinel_matrix.tres",
	"unlock_buff_overclock": "res://data/buffs/overclock_core.tres",
	"unlock_buff_last_stand": "res://data/buffs/last_stand.tres",
	"unlock_buff_scavenger": "res://data/buffs/scavenger_pact.tres",
}

var owned_ids: Array[StringName] = []
var _taken_exclusive: Dictionary = {}  # id -> true
var _harvest_bonus: float = 0.0
var _energy_prod_bonus: float = 0.0
var _move_bonus: float = 0.0
var _turret_damage_bonus: float = 0.0
var _repair_bonus: float = 0.0
var _damage_taken_mult: float = 1.0  # multiplicative stack: *= m
var _turret_cooldown_mult: float = 1.0
var _turret_energy_mult: float = 1.0
var _harvest_range_mult: float = 1.0
var _turret_range_mult: float = 1.0
var _dismantle_refund_add: float = 0.0
var core_shield: float = 0.0
var last_stand_ready: bool = false
## Optional for tests; in game uses RunState.add_metal
var metal_add_callback: Callable = Callable()


func load_pool_entries() -> Array:
	var out: Array = []
	# base paths always
	for path in BASE_BUFF_PATHS:
		_append_pool_entry(out, path)
	for key in UNLOCK_BUFFS:
		if MetaProgress.is_unlocked(StringName(key)):
			_append_pool_entry(out, UNLOCK_BUFFS[key])
	return out


func load_base_pool_entries() -> Array:
	return load_pool_entries()


func _append_pool_entry(out: Array, path: String) -> void:
	var def: BuffDef = load(path)
	if def == null:
		return
	if not can_offer(def.id):
		return
	var w := 60.0
	if def.rarity == BuffDef.Rarity.RARE:
		w = 30.0
	elif def.rarity == BuffDef.Rarity.EPIC:
		w = 10.0
	out.append({"id": def.id, "rarity": int(def.rarity), "weight": w, "def": def})


func get_def(id: StringName) -> BuffDef:
	for path in BASE_BUFF_PATHS:
		var def: BuffDef = load(path)
		if def and def.id == id:
			return def
	for key in UNLOCK_BUFFS:
		var path: String = UNLOCK_BUFFS[key]
		var def: BuffDef = load(path)
		if def and def.id == id:
			return def
	return null


func reset() -> void:
	owned_ids.clear()
	_taken_exclusive.clear()
	_harvest_bonus = 0.0
	_energy_prod_bonus = 0.0
	_move_bonus = 0.0
	_turret_damage_bonus = 0.0
	_repair_bonus = 0.0
	_damage_taken_mult = 1.0
	_turret_cooldown_mult = 1.0
	_turret_energy_mult = 1.0
	_harvest_range_mult = 1.0
	_turret_range_mult = 1.0
	_dismantle_refund_add = 0.0
	core_shield = 0.0
	last_stand_ready = false
	metal_add_callback = Callable()


func harvest_mult() -> float:
	return 1.0 + _harvest_bonus


func energy_prod_mult() -> float:
	return 1.0 + _energy_prod_bonus


func move_mult() -> float:
	return 1.0 + _move_bonus


func turret_damage_mult() -> float:
	return 1.0 + _turret_damage_bonus


func repair_mult() -> float:
	return 1.0 + _repair_bonus


func damage_taken_mult() -> float:
	return _damage_taken_mult


func turret_cooldown_mult() -> float:
	return _turret_cooldown_mult


func turret_energy_mult() -> float:
	return _turret_energy_mult


func harvest_range_mult() -> float:
	return _harvest_range_mult


func turret_range_mult() -> float:
	return _turret_range_mult


func dismantle_refund() -> float:
	return minf(0.9, Balance.DISMANTLE_REFUND + _dismantle_refund_add)


func can_offer(id: StringName) -> bool:
	return not _taken_exclusive.has(id)


func absorb_core_damage(amount: float) -> float:
	if core_shield <= 0.0:
		return amount
	var used := minf(core_shield, amount)
	core_shield -= used
	return amount - used


func try_last_stand() -> bool:
	if not last_stand_ready:
		return false
	last_stand_ready = false
	return true


## effect may include "id" for exclusive tracking
func apply_effect(effect: Dictionary) -> bool:
	var id: StringName = effect.get("id", &"") as StringName
	if id != &"" and int(effect.get("max_takes", 0)) == 1:
		if _taken_exclusive.has(id):
			return false
		_taken_exclusive[id] = true
	if id != &"":
		owned_ids.append(id)
	if effect.has("harvest_mult"):
		_harvest_bonus += float(effect["harvest_mult"]) - 1.0
	if effect.has("energy_prod_mult"):
		_energy_prod_bonus += float(effect["energy_prod_mult"]) - 1.0
	if effect.has("move_mult"):
		_move_bonus += float(effect["move_mult"]) - 1.0
	if effect.has("turret_damage_mult"):
		_turret_damage_bonus += float(effect["turret_damage_mult"]) - 1.0
	if effect.has("repair_mult"):
		_repair_bonus += float(effect["repair_mult"]) - 1.0
	if effect.has("damage_taken_mult"):
		_damage_taken_mult *= float(effect["damage_taken_mult"])
	if effect.has("turret_cooldown_mult"):
		_turret_cooldown_mult *= float(effect["turret_cooldown_mult"])
	if effect.has("turret_energy_mult"):
		_turret_energy_mult *= float(effect["turret_energy_mult"])
	if effect.has("harvest_range_mult"):
		_harvest_range_mult *= float(effect["harvest_range_mult"])
	if effect.has("turret_range_mult"):
		_turret_range_mult *= float(effect["turret_range_mult"])
	if effect.has("dismantle_refund_add"):
		_dismantle_refund_add += float(effect["dismantle_refund_add"])
	if effect.has("core_hp_flat"):
		var add := float(effect["core_hp_flat"])
		RunState.core_hp_max += add
		RunState.core_hp += add
		RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
	if effect.has("core_shield_flat"):
		core_shield += float(effect["core_shield_flat"])
	if effect.has("metal_flat"):
		var n := int(effect["metal_flat"])
		if metal_add_callback.is_valid():
			metal_add_callback.call(n)
		else:
			RunState.add_metal(n)
	if effect.has("last_stand") and bool(effect["last_stand"]):
		last_stand_ready = true
	return true


func apply_buff_def(def: Resource) -> bool:
	if def == null:
		return false
	var effect: Dictionary = def.effect.duplicate()
	effect["id"] = def.id
	if def.effect.has("max_takes"):
		effect["max_takes"] = def.effect["max_takes"]
	return apply_effect(effect)
