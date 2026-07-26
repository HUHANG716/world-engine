extends Node
## Autoload MetaProgress

const SAVE_PATH := "user://meta_save.json"

var scrap_core: int = 0
var home_day: int = 0
var unlocked: Dictionary = {}  # id -> true
var upgrade_levels: Dictionary = {}  # id -> int
var base_chassis: Array = []
var _sc_granted_for_run: bool = false

const UNLOCK_COSTS := {
	"unlock_buff_kinetic": 8,
	"unlock_buff_sentinel": 10,
	"unlock_buff_overclock": 9,
	"unlock_buff_last_stand": 12,
	"unlock_buff_scavenger": 8,
	"unlock_qol_wreck_ping": 5,
	"unlock_module_scatter": 12,
	"unlock_module_nano": 14,
	"unlock_module_rail": 13,
	"unlock_module_mega_battery": 11,
}

func _ready() -> void:
	load_save()
	ensure_base_chassis()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	scrap_core = int(data.get("scrap_core", 0))
	home_day = maxi(0, int(data.get("home_day", 0)))
	unlocked = {}
	for id in data.get("unlocked", []):
		unlocked[str(id)] = true
	upgrade_levels = {}
	var ul = data.get("upgrade_levels", {})
	if typeof(ul) == TYPE_DICTIONARY:
		for k in ul:
			upgrade_levels[str(k)] = int(ul[k])
	# Missing key → normalize default (first migration)
	base_chassis = ChassisLogic.normalize(data.get("base_chassis", []))
	ensure_base_chassis()

func save() -> void:
	var data := {
		"scrap_core": scrap_core,
		"home_day": home_day,
		"unlocked": unlocked.keys(),
		"upgrade_levels": upgrade_levels,
		"base_chassis": base_chassis,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func ensure_base_chassis() -> void:
	base_chassis = ChassisLogic.normalize(base_chassis)


func try_repair_base_module(cell_x: int, cell_y: int) -> bool:
	ensure_base_chassis()
	var result := ChassisLogic.apply_repair(base_chassis, cell_x, cell_y)
	if not bool(result["ok"]):
		return false
	var cost := int(result["cost"])
	if scrap_core < cost:
		return false
	scrap_core -= cost
	base_chassis = result["chassis"]
	save()
	return true

func is_unlocked(id: StringName) -> bool:
	return unlocked.has(str(id))

func try_buy_unlock(id: StringName) -> bool:
	var key := str(id)
	if unlocked.has(key):
		return false
	if not UNLOCK_COSTS.has(key):
		return false
	var cost: int = int(UNLOCK_COSTS[key])
	if scrap_core < cost:
		return false
	scrap_core -= cost
	unlocked[key] = true
	save()
	return true

func try_buy_upgrade(id: StringName) -> bool:
	var key := str(id)
	var lvl := int(upgrade_levels.get(key, 0))
	if lvl >= MetaLogic.upgrade_max(id):
		return false
	var cost := MetaLogic.upgrade_cost(id, lvl)
	if cost < 0 or scrap_core < cost:
		return false
	scrap_core -= cost
	upgrade_levels[key] = lvl + 1
	save()
	return true

func settle_checkpoint(insured_amount: int) -> void:
	var result := MetaLogic.checkpoint_result(scrap_core, home_day, insured_amount)
	scrap_core = int(result["scrap_core"])
	home_day = int(result["home_day"])
	save()


func grant_run_scrap(completed_ids: Array, won: bool) -> int:
	if _sc_granted_for_run:
		return 0
	_sc_granted_for_run = true
	var base := MetaLogic.scrap_payout(completed_ids, won)
	var gain_lv := int(upgrade_levels.get("meta_sc_gain", 0))
	var total := int(round(float(base) * (1.0 + 0.10 * float(gain_lv))))
	scrap_core += total
	save()
	return total

func clear_run_grant_flag() -> void:
	_sc_granted_for_run = false

func apply_to_run() -> void:
	var sm := int(upgrade_levels.get("meta_start_metal", 0))
	RunState.metal = Balance.START_METAL + 5 * sm
	RunState.metal_changed.emit(RunState.metal)
	var ch := int(upgrade_levels.get("meta_core_hp", 0))
	var bonus := 8.0 * float(ch)
	RunState.core_hp_max = Balance.CORE_HP + bonus
	RunState.core_hp = RunState.core_hp_max
	RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)

func move_mult() -> float:
	return 1.0 + 0.03 * float(upgrade_levels.get("meta_move", 0))
