class_name ExpeditionLogic
extends RefCounted

const ROOMS_PER_SEGMENT: Array[int] = [2, 3, 1]
const OBJECTIVES: Array[StringName] = [&"purge", &"repair", &"survive"]
const REWARDS: Array[StringName] = [&"metal", &"protocol", &"scrap_core"]
const PROFILE_BY_SEGMENT: Array = [
	[&"a", &"b"],
	[&"b", &"c"],
	[&"d"],
]

const OBJECTIVE_LABELS := {
	&"purge": "肃清任务",
	&"repair": "修复任务",
	&"survive": "存活任务",
}
const THREAT_LABELS := {
	&"a": "正面清扫群",
	&"b": "双波冲锋与静默者",
	&"c": "多波吸能者与召集者",
	&"d": "执行者 Boss",
}
const REWARD_LABELS := {
	&"metal": "局内金属",
	&"protocol": "局内协议",
	&"scrap_core": "家园物资",
}


static func rooms_in_segment(segment_index: int) -> int:
	if segment_index < 0 or segment_index >= ROOMS_PER_SEGMENT.size():
		return 0
	return ROOMS_PER_SEGMENT[segment_index]


static func is_segment_end(segment_index: int, room_index: int) -> bool:
	return rooms_in_segment(segment_index) > 0 and room_index == rooms_in_segment(segment_index) - 1


static func is_final_room(segment_index: int, room_index: int) -> bool:
	return segment_index == ROOMS_PER_SEGMENT.size() - 1 and is_segment_end(segment_index, room_index)


static func route_options(segment_index: int, room_index: int, run_seed: int) -> Array[Dictionary]:
	if is_final_room(segment_index, room_index):
		return [_make_encounter(segment_index, room_index, 0, &"purge", &"d", &"scrap_core", run_seed)]
	var profiles: Array = PROFILE_BY_SEGMENT[clampi(segment_index, 0, PROFILE_BY_SEGMENT.size() - 1)]
	var out: Array[Dictionary] = []
	for slot in 2:
		var objective: StringName = OBJECTIVES[posmod(run_seed + segment_index * 2 + room_index + slot, OBJECTIVES.size())]
		var reward_seed := floori(float(run_seed) / 3.0)
		var reward: StringName = REWARDS[posmod(reward_seed + segment_index + room_index * 2 + slot, REWARDS.size())]
		var profile: StringName = profiles[slot % profiles.size()]
		out.append(_make_encounter(segment_index, room_index, slot, objective, profile, reward, run_seed))
	return out


static func public_card(encounter: Dictionary) -> Dictionary:
	return {
		"id": StringName("route_%d" % int(encounter["route_slot"])),
		"text": "%s｜%s｜%s" % [
			str(encounter["objective_label"]),
			str(encounter["threat_label"]),
			str(encounter["reward_category_label"]),
		],
	}


static func reward_for(encounter: Dictionary) -> Dictionary:
	var kind: StringName = encounter["reward_kind"]
	var segment := int(encounter["segment_index"])
	var room := int(encounter["room_index"])
	var salt := posmod(int(encounter["run_seed"]) + segment * 11 + room * 5, 3)
	match kind:
		&"metal":
			var metal := 20 + segment * 8 + room * 4 + salt * 3
			return {"kind": kind, "amount": metal, "label": "局内金属 +%d" % metal}
		&"scrap_core":
			var scrap := 2 + segment + salt
			return {"kind": kind, "amount": scrap, "label": "废料核心 ×%d" % scrap}
		_:
			return {"kind": &"protocol", "amount": 0, "label": "三选一局内协议"}


static func _make_encounter(
	segment_index: int,
	room_index: int,
	route_slot: int,
	objective_id: StringName,
	profile_id: StringName,
	reward_kind: StringName,
	run_seed: int
) -> Dictionary:
	return {
		"segment_index": segment_index,
		"room_index": room_index,
		"route_slot": route_slot,
		"objective_id": objective_id,
		"objective_label": OBJECTIVE_LABELS[objective_id],
		"profile_id": profile_id,
		"threat_label": THREAT_LABELS[profile_id],
		"reward_kind": reward_kind,
		"reward_category_label": REWARD_LABELS[reward_kind],
		"survive_seconds": 30.0,
		"run_seed": run_seed,
	}
