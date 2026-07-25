class_name ModuleCatalog
extends RefCounted

const BASE_PATHS := [
	"res://data/modules/core.tres",
	"res://data/modules/solar.tres",
	"res://data/modules/generator.tres",
	"res://data/modules/battery.tres",
	"res://data/modules/scrap_arm.tres",
	"res://data/modules/purifier.tres",
	"res://data/modules/gun_turret.tres",
	"res://data/modules/leg.tres",
	"res://data/modules/armor_plate.tres",
]

const UNLOCK_PATHS := {
	"unlock_module_scatter": "res://data/modules/scatter_turret.tres",
	"unlock_module_nano": "res://data/modules/nano_purifier.tres",
	"unlock_module_rail": "res://data/modules/rail_turret.tres",
	"unlock_module_mega_battery": "res://data/modules/mega_battery.tres",
}


static func unlock_key_for(module_id: StringName) -> StringName:
	for k in UNLOCK_PATHS:
		var def: ModuleDef = load(UNLOCK_PATHS[k])
		if def != null and def.id == module_id:
			return StringName(k)
	return &""


static func requires_unlock(module_id: StringName) -> bool:
	return unlock_key_for(module_id) != &""


static func is_buildable(module_id: StringName) -> bool:
	var key := unlock_key_for(module_id)
	if key == &"":
		return true
	return MetaProgress.is_unlocked(key)


static func paths_for_load() -> Array:
	var out: Array = BASE_PATHS.duplicate()
	for k in UNLOCK_PATHS:
		if MetaProgress.is_unlocked(StringName(k)):
			out.append(UNLOCK_PATHS[k])
	return out
