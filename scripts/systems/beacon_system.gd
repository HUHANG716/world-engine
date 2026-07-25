class_name BeaconSystem
extends Node

signal beacon_changed

var logic: BeaconLogic = BeaconLogic.new()
var pending_reward: bool = false


func _ready() -> void:
	add_to_group("beacon_system")
	logic.setup(["a", "b", "c", "d"], [
		float(Balance.zone_diff("a")["power"]),
		float(Balance.zone_diff("b")["power"]),
		float(Balance.zone_diff("c")["power"]),
		float(Balance.zone_diff("d")["power"]),
	])
	_sync_visuals()
	_mirror_repair()


func _process(_delta: float) -> void:
	_mirror_repair()


func get_logic() -> BeaconLogic:
	return logic


func get_active_beacon_node() -> Beacon:
	if logic.active_id == "":
		return null
	for n in get_tree().get_nodes_in_group("beacons"):
		var b := n as Beacon
		if b != null and b.id == logic.active_id:
			return b
	return null


func get_active_world_position() -> Vector2:
	var b := get_active_beacon_node()
	if b == null:
		return Vector2.ZERO
	return b.global_position


func begin_combat_on_active() -> void:
	logic.mark_combat()
	_sync_visuals()
	beacon_changed.emit()


func on_wave_cleared_for_reward() -> void:
	logic.on_wave_cleared_for_reward()
	pending_reward = logic.pending_reward
	_sync_visuals()
	_mirror_repair()
	beacon_changed.emit()


func finish_reward_and_advance() -> bool:
	# active_id is still the DONE beacon when called after on_wave_cleared_for_reward
	var completed_id := logic.active_id
	var done: bool = logic.finish_reward_and_advance()
	if completed_id != "" and not RunState.completed_beacons.has(completed_id):
		RunState.completed_beacons.append(completed_id)
	# Sync any DONE ids (defensive if state was advanced another way)
	for id in logic.order:
		if logic.get_state(id) == BeaconLogic.State.DONE:
			if not RunState.completed_beacons.has(id):
				RunState.completed_beacons.append(id)
	pending_reward = logic.pending_reward
	_sync_visuals()
	_mirror_repair()
	beacon_changed.emit()
	return done


func _sync_visuals() -> void:
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("beacons"):
		var b := n as Beacon
		if b == null:
			continue
		b.set_visual_state(logic.get_state(b.id))


func _mirror_repair() -> void:
	var r := logic.get_active_repair()
	if is_equal_approx(RunState.repair, r):
		return
	RunState.repair = r
	RunState.repair_changed.emit(r)
