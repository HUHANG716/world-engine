class_name ZoneHazardSystem
extends Node
## Applies light damage in contaminated / finale zones while machine is present.


func _ready() -> void:
	add_to_group("zone_hazard_system")


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var zone_id := _zone_at(machine.global_position)
	var diff := Balance.zone_diff(zone_id)
	var hazard := float(diff.get("hazard", 0.0))
	if hazard <= 0.0:
		return
	# Damage a random non-empty module slowly
	var cells: Array = machine.modules.keys()
	if cells.is_empty():
		return
	var cell: Vector2i = cells[randi() % cells.size()]
	machine.apply_damage_to_cell(cell, hazard * delta)


func _zone_at(pos: Vector2) -> String:
	if pos.x < 0.0 and pos.y < 0.0:
		return "a"
	if pos.x >= 0.0 and pos.y < 0.0:
		return "b"
	if pos.x < 0.0 and pos.y >= 0.0:
		return "c"
	return "d"
