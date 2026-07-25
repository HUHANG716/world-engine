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
	var dps := _hazard_dps_at(machine.global_position)
	if dps <= 0.0:
		return
	var cells: Array = machine.modules.keys()
	if cells.is_empty():
		return
	var cell: Vector2i = cells[randi() % cells.size()]
	machine.apply_damage_to_cell(cell, dps * delta)


func _hazard_dps_at(pos: Vector2) -> float:
	var esc := AmbientSpawnLogic.escalation(RunState.repair)
	var active := _active_zone_id()
	var zone_id := _zone_at(pos)
	# Toxin pads: grow with repair when C is active (or always grow slightly in C).
	var map := get_tree().get_first_node_in_group("world_map") as WorldMap
	if map:
		var pad := 0.0
		if zone_id == "c":
			pad = 40.0 + esc * 140.0
			if active == "c":
				pad += esc * 80.0
		for r in map.get_toxin_rects():
			var grown := Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))
			if grown.has_point(pos):
				return 7.5 * (1.0 + esc * 0.65)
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
