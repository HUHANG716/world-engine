class_name Machine
extends CharacterBody2D

signal module_added(cell: Vector2i, def: ModuleDef)
signal module_removed(cell: Vector2i)

var grid := ModuleGrid.new()
var modules: Dictionary = {}  # Vector2i -> ModuleView
var defs: Dictionary = {}  # StringName -> ModuleDef


func _ready() -> void:
	add_to_group("machine")
	_load_defs()
	_spawn_starting()
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.enabled = true
		cam.make_current()


func _load_defs() -> void:
	var paths := [
		"res://data/modules/core.tres",
		"res://data/modules/solar.tres",
		"res://data/modules/generator.tres",
		"res://data/modules/battery.tres",
		"res://data/modules/scrap_arm.tres",
		"res://data/modules/purifier.tres",
		"res://data/modules/gun_turret.tres",
		"res://data/modules/leg.tres",
	]
	for p in paths:
		var d: ModuleDef = load(p)
		defs[d.id] = d


func _spawn_starting() -> void:
	place_module(Vector2i(0, 0), &"core", true)
	place_module(Vector2i(1, 0), &"leg", true)
	place_module(Vector2i(-1, 0), &"leg", true)


func place_module(cell: Vector2i, id: StringName, free: bool = false) -> bool:
	if not defs.has(id):
		return false
	var def: ModuleDef = defs[id]
	var is_first := grid.all_cells().is_empty()
	if not grid.can_place(cell, is_first):
		return false
	if not free:
		if not RunState.spend_metal(def.metal_cost):
			return false
	if not grid.place(cell, id):
		if not free:
			RunState.add_metal(def.metal_cost)
		return false
	var view: ModuleView = preload("res://scenes/run/module_view.tscn").instantiate()
	add_child(view)
	view.setup(cell, def)
	modules[cell] = view
	if def.energy_cap_bonus != 0.0:
		RunState.energy_cap += def.energy_cap_bonus
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	if not free:
		RunState.modules_built += 1
	module_added.emit(cell, def)
	return true


func dismantle(cell: Vector2i) -> bool:
	var id := grid.remove(cell)
	if id == &"":
		return false
	var def: ModuleDef = defs[id]
	var view: ModuleView = modules[cell]
	modules.erase(cell)
	view.queue_free()
	RunState.add_metal(int(def.metal_cost * Balance.DISMANTLE_REFUND))
	if def.energy_cap_bonus != 0.0:
		RunState.energy_cap = maxf(Balance.START_ENERGY_CAP, RunState.energy_cap - def.energy_cap_bonus)
		RunState.energy = minf(RunState.energy, RunState.energy_cap)
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	module_removed.emit(cell)
	return true


func leg_count() -> int:
	return grid.count_id(&"leg")


func sum_energy_produce() -> float:
	var s := 0.0
	for c in modules.keys():
		s += (modules[c] as ModuleView).def.energy_produce
	return s


func sum_energy_consume() -> float:
	var s := 0.0
	for c in modules.keys():
		s += (modules[c] as ModuleView).def.energy_consume
	return s


func get_world_position_of_cell(cell: Vector2i) -> Vector2:
	return global_position + Vector2(cell) * Balance.CELL_SIZE + Vector2(Balance.CELL_SIZE, Balance.CELL_SIZE) * 0.5


func _physics_process(_delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := Balance.BASE_MOVE_SPEED + Balance.SPEED_PER_LEG * float(leg_count())
	velocity = dir * speed
	move_and_slide()
