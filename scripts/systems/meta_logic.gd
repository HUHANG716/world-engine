class_name MetaLogic
extends RefCounted

const BEACON_SC := {"a": 1, "b": 1, "c": 2, "d": 3}
const WIN_BONUS := 5

const UPGRADE_MAX := {
	"meta_start_metal": 3,
	"meta_core_hp": 3,
	"meta_move": 2,
	"meta_sc_gain": 2,
}
const UPGRADE_COSTS := {
	"meta_start_metal": [4, 7, 12],
	"meta_core_hp": [4, 7, 12],
	"meta_move": [5, 9],
	"meta_sc_gain": [6, 10],
}

static func scrap_payout(completed_beacon_ids: Array, won: bool) -> int:
	var total := 0
	for id in completed_beacon_ids:
		total += int(BEACON_SC.get(str(id), 0))
	if won:
		total += WIN_BONUS
	return total

static func upgrade_max(id: StringName) -> int:
	return int(UPGRADE_MAX.get(str(id), 0))

static func upgrade_cost(id: StringName, current_level: int) -> int:
	var arr: Array = UPGRADE_COSTS.get(str(id), [])
	if current_level < 0 or current_level >= arr.size():
		return -1
	return int(arr[current_level])


static func checkpoint_result(current_scrap: int, current_day: int, insured_amount: int) -> Dictionary:
	return {
		"scrap_core": current_scrap + maxi(0, insured_amount),
		"home_day": current_day + 1,
	}
