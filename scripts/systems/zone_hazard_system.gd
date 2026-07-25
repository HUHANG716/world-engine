class_name ZoneHazardSystem
extends Node
## Spatial toxin pads (zone C) + zone haze; both scale with active beacon repair.


func _ready() -> void:
	add_to_group("zone_hazard_system")


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var info := query_at(machine.global_position)
	var dps := float(info.get("dps", 0.0))
	if dps <= 0.0:
		return
	var cells: Array = machine.modules.keys()
	if cells.is_empty():
		return
	var cell: Vector2i = cells[randi() % cells.size()]
	machine.apply_damage_to_cell(cell, dps * delta)


## Public snapshot for HUD / tools.
## keys: dps, in_toxin, kind ("none"|"toxin"|"haze"), zone_id, level ("无"|"轻"|"中"|"重"), label
func query_at(pos: Vector2) -> Dictionary:
	var zone_id := _zone_at(pos)
	var esc := AmbientSpawnLogic.escalation(RunState.repair)
	var active := _active_zone_id()

	var toxin := _toxin_dps_at(pos, zone_id, active, esc)
	if toxin > 0.0:
		return {
			"dps": toxin,
			"in_toxin": true,
			"kind": "toxin",
			"zone_id": zone_id,
			"level": level_for_dps(toxin),
			"label": "污染垫",
		}

	var haze := _haze_dps_at(zone_id, active, esc)
	if haze > 0.0:
		return {
			"dps": haze,
			"in_toxin": false,
			"kind": "haze",
			"zone_id": zone_id,
			"level": level_for_dps(haze),
			"label": "区霾",
		}

	return {
		"dps": 0.0,
		"in_toxin": false,
		"kind": "none",
		"zone_id": zone_id,
		"level": "无",
		"label": "安全",
	}


static func level_for_dps(dps: float) -> String:
	if dps <= 0.0:
		return "无"
	if dps < 2.0:
		return "轻"
	if dps < 5.0:
		return "中"
	return "重"


func _toxin_dps_at(pos: Vector2, zone_id: String, active: String, esc: float) -> float:
	var map := get_tree().get_first_node_in_group("world_map") as WorldMap
	if map == null:
		return 0.0
	var pad := 0.0
	if zone_id == "c":
		pad = 40.0 + esc * 140.0
		if active == "c":
			pad += esc * 80.0
	for r in map.get_toxin_rects():
		var grown := Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))
		if grown.has_point(pos):
			return 7.5 * (1.0 + esc * 0.65)
	return 0.0


func _haze_dps_at(zone_id: String, active: String, esc: float) -> float:
	var diff := Balance.zone_diff(zone_id)
	var base := float(diff.get("hazard", 0.0))
	if base <= 0.0:
		# Mild pressure in active zone as repair climbs (A/B get light heat).
		if zone_id == active and esc >= 0.45:
			return 1.2 * esc
		return 0.0
	var mult := 1.0 + esc * 0.8
	if zone_id == active:
		mult += esc * 0.35
	return base * mult


func _active_zone_id() -> String:
	var bs := get_tree().get_first_node_in_group("beacon_system") as BeaconSystem
	if bs == null:
		return ""
	return bs.get_logic().active_id


func _zone_at(pos: Vector2) -> String:
	return AmbientSpawnLogic.zone_at(pos)
