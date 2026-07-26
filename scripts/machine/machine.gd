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
	for p in ModuleCatalog.paths_for_load():
		var d: ModuleDef = load(p)
		if d:
			defs[d.id] = d


func _spawn_starting() -> void:
	MetaProgress.ensure_base_chassis()
	apply_base_chassis(MetaProgress.base_chassis)


func apply_base_chassis(chassis: Array) -> void:
	RunState.clear_chassis_tracking()
	for item in ChassisLogic.normalize(chassis):
		var cell := Vector2i(int(item["cell"][0]), int(item["cell"][1]))
		var id := StringName(str(item["id"]))
		RunState.register_base_cell(cell, id)
		if bool(item["destroyed"]):
			RunState.mark_base_destroyed(cell)
			continue
		place_module(cell, id, true)


func place_module(cell: Vector2i, id: StringName, free: bool = false) -> bool:
	if not defs.has(id):
		return false
	if not free and not RunState.can_build():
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
		RunState.register_temporary_cell(cell)
		RunState.modules_built += 1
	module_added.emit(cell, def)
	return true


func dismantle(cell: Vector2i) -> bool:
	if not RunState.can_build():
		return false
	if RunState.base_module_ids.has(cell):
		return false
	var id := grid.remove(cell)
	if id == &"":
		return false
	var def: ModuleDef = defs[id]
	var view: ModuleView = modules[cell]
	modules.erase(cell)
	view.queue_free()
	RunState.temporary_cells.erase(cell)
	RunState.add_metal(int(def.metal_cost * RunBuffs.dismantle_refund()))
	if def.energy_cap_bonus != 0.0:
		RunState.energy_cap = maxf(Balance.START_ENERGY_CAP, RunState.energy_cap - def.energy_cap_bonus)
		RunState.energy = minf(RunState.energy, RunState.energy_cap)
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	module_removed.emit(cell)
	return true


func repair_module(cell: Vector2i) -> bool:
	if not RunState.can_build() or not modules.has(cell):
		return false
	var view: ModuleView = modules[cell]
	var max_hp := RunState.core_hp_max if view.def.is_core else view.def.max_hp
	var current_hp := RunState.core_hp if view.def.is_core else view.hp
	var missing := maxf(0.0, max_hp - current_hp)
	if missing <= 0.01 or max_hp <= 0.0:
		return false
	var metal_value := 40 if view.def.is_core else maxi(1, view.def.metal_cost)
	var cost := maxi(1, ceili((missing / max_hp) * float(metal_value) * 0.5))
	if not RunState.spend_metal(cost):
		return false
	if view.def.is_core:
		RunState.core_hp = RunState.core_hp_max
		RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
		view.hp = RunState.core_hp
	else:
		view.hp = view.def.max_hp
	view.refresh_damage_visual()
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


func get_nearest_module_cell(from_global: Vector2, prefer_legs: bool = false) -> Vector2i:
	var best := Vector2i(999, 999)
	var best_d := INF
	if prefer_legs:
		for cell in modules.keys():
			var view: ModuleView = modules[cell]
			if view.def == null or not view.def.is_leg:
				continue
			var d := from_global.distance_squared_to(get_world_position_of_cell(cell))
			if d < best_d:
				best_d = d
				best = cell
		if best != Vector2i(999, 999):
			return best
	for cell in modules.keys():
		var d2 := from_global.distance_squared_to(get_world_position_of_cell(cell))
		if d2 < best_d:
			best_d = d2
			best = cell
	return best


func apply_damage_to_cell(cell: Vector2i, amount: float) -> void:
	if not modules.has(cell):
		return
	amount *= RunBuffs.damage_taken_mult()
	var view: ModuleView = modules[cell]
	var world := global_position
	if has_method("get_world_position_of_cell"):
		world = get_world_position_of_cell(cell)
	var hud: Node = null
	if is_inside_tree() and get_tree():
		hud = get_tree().get_first_node_in_group("hud")
	if view.def.is_core:
		var before_shield := RunBuffs.core_shield
		amount = RunBuffs.absorb_core_damage(amount)
		if before_shield > 0.0 and RunBuffs.core_shield < before_shield and amount <= 0.0:
			if hud and hud.has_method("show_toast"):
				hud.show_toast("🛡️ 护盾吸收  剩余 %.0f" % RunBuffs.core_shield, Color(0.6, 0.85, 1.0), 0.9)
			if hud and hud.has_method("spawn_float"):
				hud.spawn_float(world, "盾", Color(0.5, 0.85, 1.0), 14)
			return
		if RunState.core_hp - amount <= 0.0 and RunBuffs.try_last_stand():
			RunState.core_hp = 25.0
			RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
			view.hp = RunState.core_hp
			view.refresh_damage_visual()
			if hud and hud.has_method("flash_last_stand"):
				hud.flash_last_stand()
			return
		if amount > 0.0:
			RunState.core_hp = maxf(0.0, RunState.core_hp - amount)
			RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
			view.hp = RunState.core_hp
			view.refresh_damage_visual()
			if hud and hud.has_method("spawn_float") and amount >= 2.0:
				hud.spawn_float(world, "-%.0f" % amount, Color(1.0, 0.35, 0.3), 16)
			if hud and hud.has_method("shake") and amount >= 5.0:
				hud.shake(3.0 + amount * 0.12, 0.14)
			if hud and hud.has_method("hit_pulse") and amount >= 8.0:
				hud.hit_pulse(0.12)
		if RunState.core_hp <= 0.0:
			RunState.finish_expedition(RunState.Outcome.DEFEAT)
		return
	view.hp -= amount
	view.refresh_damage_visual()
	if hud and hud.has_method("spawn_float") and amount >= 3.0:
		hud.spawn_float(world, "-%.0f" % amount, Color(1.0, 0.55, 0.35), 13)
	if view.hp <= 0.0:
		_destroy_cell(cell)


func _destroy_cell(cell: Vector2i) -> void:
	var id := grid.get_id(cell)
	if id == &"" or id == &"core":
		return
	if RunState.base_module_ids.has(cell):
		RunState.mark_base_destroyed(cell)
	RunState.temporary_cells.erase(cell)
	grid.remove(cell)
	var view: ModuleView = modules[cell]
	modules.erase(cell)
	if view.def.energy_cap_bonus != 0.0:
		RunState.energy_cap = maxf(Balance.START_ENERGY_CAP, RunState.energy_cap - view.def.energy_cap_bonus)
		RunState.energy = minf(RunState.energy, RunState.energy_cap)
		RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	var hud: Node = null
	if is_inside_tree() and get_tree():
		hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		var nm: String = view.def.display_name if view.def and view.def.display_name != "" else str(id)
		hud.show_toast("💥 模块损毁：%s" % nm, Color(1.0, 0.5, 0.35), 1.2)
	if hud and hud.has_method("shake"):
		hud.shake(7.0, 0.22)
	view.queue_free()
	module_removed.emit(cell)


var is_sprinting: bool = false


func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		is_sprinting = false
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var want_sprint := Input.is_action_pressed("sprint") and dir.length_squared() > 0.01
	if not want_sprint:
		is_sprinting = false
	elif is_sprinting:
		# Already sprinting: keep until a full energy tick cannot be paid (no flicker restart)
		if not _pay_sprint_cost(delta):
			is_sprinting = false
	else:
		# Start only above hysteresis threshold
		if RunState.energy >= Balance.SPRINT_START_ENERGY and _pay_sprint_cost(delta):
			is_sprinting = true
	var toxin_move := 1.0
	var zs := get_tree().get_first_node_in_group("zone_hazard_system") as ZoneHazardSystem
	if zs:
		toxin_move = float(zs.query_at(global_position).get("move_mult", 1.0))
	velocity = dir * Balance.move_speed(leg_count(), is_sprinting) * RunBuffs.move_mult() * MetaProgress.move_mult() * toxin_move
	move_and_slide()


func _pay_sprint_cost(delta: float) -> bool:
	var cost := Balance.SPRINT_ENERGY_PER_SEC * delta
	if cost <= 0.0:
		return true
	var ert := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	if ert:
		return ert.try_spend(cost)
	if RunState.energy + 0.0001 < cost:
		return false
	RunState.energy = maxf(0.0, RunState.energy - cost)
	RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)
	return true
