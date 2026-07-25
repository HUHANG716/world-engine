class_name BuffDef
extends Resource

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName
@export var rarity: Rarity = Rarity.COMMON
@export var display_name: String = ""
@export var emoji: String = "✨"
@export var description: String = ""
## Keys used by RunBuffs.apply: harvest_mult, energy_prod_mult, move_mult,
## dismantle_refund_add, turret_damage_mult, repair_mult, core_hp_flat,
## damage_taken_mult, metal_flat, turret_cooldown_mult, core_shield_flat,
## turret_energy_mult, harvest_range_mult, turret_range_mult, last_stand, max_takes
@export var effect: Dictionary = {}
