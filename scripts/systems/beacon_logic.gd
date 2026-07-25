class_name BeaconLogic
extends RefCounted

enum State { LOCKED, ACTIVE, COMBAT, DONE }

var order: PackedStringArray = []
var active_id: String = ""
var pending_reward: bool = false
var _repair: Dictionary = {}
var _state: Dictionary = {}
var _power: Dictionary = {}


func setup(ids: Array, powers: Array = []) -> void:
	order = PackedStringArray()
	_repair.clear()
	_state.clear()
	_power.clear()
	pending_reward = false
	active_id = ""
	for i in ids.size():
		var id := str(ids[i])
		order.append(id)
		_repair[id] = 0.0
		_state[id] = State.LOCKED
		_power[id] = float(powers[i]) if i < powers.size() else 1.0 + 0.3 * float(i)
	if order.size() > 0:
		active_id = order[0]
		_state[active_id] = State.ACTIVE


func get_state(id: String) -> State:
	return _state.get(id, State.LOCKED) as State


func get_repair(id: String) -> float:
	return float(_repair.get(id, 0.0))


func get_active_repair() -> float:
	return get_repair(active_id) if active_id != "" else 0.0


func get_wave_power() -> float:
	return float(_power.get(active_id, 1.0))


func add_repair(amount: float) -> void:
	if active_id == "" or get_state(active_id) != State.ACTIVE:
		return
	_repair[active_id] = clampf(get_repair(active_id) + amount, 0.0, 100.0)


func mark_combat() -> void:
	if active_id != "" and get_state(active_id) == State.ACTIVE:
		_state[active_id] = State.COMBAT


func force_complete_active_wave() -> void:
	if active_id == "":
		return
	_repair[active_id] = 100.0
	_state[active_id] = State.DONE
	var idx := order.find(active_id)
	if idx >= 0 and idx + 1 < order.size():
		active_id = order[idx + 1]
		_state[active_id] = State.ACTIVE
	else:
		active_id = ""


func completed_count() -> int:
	var n := 0
	for id in order:
		if get_state(id) == State.DONE:
			n += 1
	return n


func all_done() -> bool:
	return order.size() > 0 and completed_count() == order.size()


func on_wave_cleared_for_reward() -> void:
	if active_id == "":
		return
	_repair[active_id] = 100.0
	_state[active_id] = State.DONE
	pending_reward = true


func finish_reward_and_advance() -> bool:
	pending_reward = false
	if active_id == "":
		return all_done()
	var idx := order.find(active_id)
	if idx >= 0 and idx + 1 < order.size():
		active_id = order[idx + 1]
		_state[active_id] = State.ACTIVE
	else:
		active_id = ""
	return all_done()
