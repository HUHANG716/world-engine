class_name RewardSystem
extends Node

const MODULE_PATHS := [
	"res://data/modules/solar.tres",
	"res://data/modules/generator.tres",
	"res://data/modules/battery.tres",
	"res://data/modules/scrap_arm.tres",
	"res://data/modules/purifier.tres",
	"res://data/modules/gun_turret.tres",
	"res://data/modules/leg.tres",
	"res://data/modules/core.tres",
]

var _showing: bool = false
var _awaiting_place: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("reward_system")


static func pick_three(pool: Array[StringName], rng_seed: int = -1) -> Array[StringName]:
	var copy: Array[StringName] = pool.duplicate()
	if copy.is_empty():
		return [] as Array[StringName]
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed as int
	else:
		rng.randomize()
	for i in range(copy.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: StringName = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	var n := mini(3, copy.size())
	var out: Array[StringName] = []
	for i in n:
		out.append(copy[i])
	return out


static func non_core_ids_from_paths(paths: Array = MODULE_PATHS) -> Array[StringName]:
	var ids: Array[StringName] = []
	for path in paths:
		var def: ModuleDef = load(path)
		if def == null or def.is_core:
			continue
		ids.append(def.id)
	return ids


func _process(_delta: float) -> void:
	if RunState.run_over:
		return
	if _showing or _awaiting_place:
		return
	var beacon_sys := _beacon_system()
	if beacon_sys == null or not beacon_sys.pending_reward:
		return
	_open_pick()


func _open_pick() -> void:
	_showing = true
	get_tree().paused = true
	var panel := _reward_panel()
	if panel == null:
		return
	var ids := pick_three(non_core_ids_from_paths())
	var defs: Array[ModuleDef] = []
	for id in ids:
		var def := _load_def(id)
		if def:
			defs.append(def)
	if panel.has_method("show_choices"):
		panel.show_choices(defs)


func choose(id: StringName) -> void:
	if not _showing:
		return
	_showing = false
	_awaiting_place = true
	var panel := _reward_panel()
	if panel and panel.has_method("hide_panel"):
		panel.hide_panel()
	else:
		if panel:
			panel.visible = false
	get_tree().paused = false
	var build := _build_system()
	if build and build.has_method("begin_free_place"):
		build.begin_free_place(id)


func place_done() -> void:
	if not _awaiting_place:
		return
	_awaiting_place = false
	var beacon_sys := _beacon_system()
	if beacon_sys == null:
		return
	var all_done: bool = beacon_sys.finish_reward_and_advance()
	var wave := get_tree().get_first_node_in_group("wave_system")
	if wave != null and wave.has_method("reset_for_next_beacon"):
		wave.reset_for_next_beacon()
	if all_done:
		RunState.end_run(true)


func _load_def(id: StringName) -> ModuleDef:
	for path in MODULE_PATHS:
		var def: ModuleDef = load(path)
		if def != null and def.id == id:
			return def
	return null


func _beacon_system() -> BeaconSystem:
	return get_tree().get_first_node_in_group("beacon_system") as BeaconSystem


func _build_system() -> BuildSystem:
	return get_tree().get_first_node_in_group("build_system") as BuildSystem


func _reward_panel() -> Node:
	return get_tree().get_first_node_in_group("reward_panel")
