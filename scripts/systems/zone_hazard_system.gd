class_name ZoneHazardSystem
extends Node
## Spatial toxin pads (zone C) + light zone-wide hazard for C/D.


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
	# Visible toxin pads hit harder than ambient zone haze.
	var map := get_tree().get_first_node_in_group("world_map") as WorldMap
	if map:
		for r in map.get_toxin_rects():
			if r.has_point(pos):
				return 7.5
	var zone_id := _zone_at(pos)
	var diff := Balance.zone_diff(zone_id)
	return float(diff.get("hazard", 0.0))


func _zone_at(pos: Vector2) -> String:
	if pos.x < 0.0 and pos.y < 0.0:
		return "a"
	if pos.x >= 0.0 and pos.y < 0.0:
		return "b"
	if pos.x < 0.0 and pos.y >= 0.0:
		return "c"
	return "d"
