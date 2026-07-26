extends Node

signal metal_changed(value: int)
signal energy_changed(current: float, cap: float)
signal core_hp_changed(current: float, max_hp: float)
signal repair_changed(value: float)
signal build_mode_changed(active: bool)
signal run_ended(won: bool)
signal expedition_phase_changed(value: int)
signal expedition_ended(outcome: int)

enum Outcome { NONE, RETREATED, VICTORY, DEFEAT }
enum ExpeditionPhase { ROUTE, PREPARE, COMBAT, REWARD, CHECKPOINT, COMPLETE }

var metal: int = Balance.START_METAL
var energy: float = Balance.START_ENERGY
var energy_cap: float = Balance.START_ENERGY_CAP
var core_hp: float = Balance.CORE_HP
var core_hp_max: float = Balance.CORE_HP
var repair: float = 0.0
var build_mode: bool = false
var run_over: bool = false
var modules_built: int = 0
var metal_spent: int = 0
var elapsed: float = 0.0
var completed_beacons: Array[String] = []
var outcome: int = Outcome.NONE
var expedition_phase: int = ExpeditionPhase.ROUTE
var segment_index: int = 0
var room_index: int = 0
var run_seed: int = -1
var current_encounter: Dictionary = {}
var uninsured_scrap_core: int = 0
var insured_scrap_core: int = 0
var lost_scrap_core: int = 0
var home_days_advanced: int = 0


func _ready() -> void:
	_ensure_input()


func reset() -> void:
	RunBuffs.reset()
	metal = Balance.START_METAL
	energy = Balance.START_ENERGY
	energy_cap = Balance.START_ENERGY_CAP
	core_hp = Balance.CORE_HP
	core_hp_max = Balance.CORE_HP
	repair = 0.0
	build_mode = false
	run_over = false
	modules_built = 0
	metal_spent = 0
	elapsed = 0.0
	completed_beacons.clear()
	outcome = Outcome.NONE
	expedition_phase = ExpeditionPhase.ROUTE
	segment_index = 0
	room_index = 0
	run_seed = -1
	current_encounter.clear()
	uninsured_scrap_core = 0
	insured_scrap_core = 0
	lost_scrap_core = 0
	home_days_advanced = 0
	metal_changed.emit(metal)
	energy_changed.emit(energy, energy_cap)
	core_hp_changed.emit(core_hp, core_hp_max)
	repair_changed.emit(repair)


func add_metal(amount: int) -> void:
	metal += amount
	metal_changed.emit(metal)


func spend_metal(amount: int) -> bool:
	if metal < amount:
		return false
	metal -= amount
	metal_spent += amount
	metal_changed.emit(metal)
	return true


func set_build_mode(active: bool) -> void:
	build_mode = active
	build_mode_changed.emit(active)


func begin_expedition(seed: int) -> void:
	run_seed = seed
	segment_index = 0
	room_index = 0
	current_encounter.clear()
	set_expedition_phase(ExpeditionPhase.ROUTE)


func set_expedition_phase(next_phase: int) -> void:
	expedition_phase = next_phase
	expedition_phase_changed.emit(expedition_phase)


func can_build() -> bool:
	return not run_over and expedition_phase == ExpeditionPhase.PREPARE


func add_uninsured_scrap(amount: int) -> void:
	uninsured_scrap_core += maxi(0, amount)


func insure_current_segment() -> int:
	var secured := uninsured_scrap_core
	uninsured_scrap_core = 0
	insured_scrap_core += secured
	return secured


func discard_uninsured_scrap() -> int:
	lost_scrap_core = uninsured_scrap_core
	uninsured_scrap_core = 0
	return lost_scrap_core


func finish_expedition(next_outcome: int) -> void:
	if run_over:
		return
	if next_outcome == Outcome.DEFEAT:
		discard_uninsured_scrap()
	outcome = next_outcome
	run_over = true
	set_expedition_phase(ExpeditionPhase.COMPLETE)
	expedition_ended.emit(outcome)
	run_ended.emit(outcome == Outcome.VICTORY)


func end_run(won: bool) -> void:
	finish_expedition(Outcome.VICTORY if won else Outcome.DEFEAT)


func _ensure_input() -> void:
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("move_up", KEY_W)
	_add_key("move_down", KEY_S)
	_add_key("toggle_build", KEY_B)
	_add_key("sprint", KEY_SHIFT)


func _add_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == keycode:
			return
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
