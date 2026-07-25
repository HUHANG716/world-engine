class_name ExploreFog
extends Node
## Grid fog-of-war for minimap: reveals cells around the machine.


const CELL := 320.0
const REVEAL_CHEBYSHEV := 1  # 3x3 cells

var _seen: Dictionary = {}  # "ix,iy" -> true
var _toast_50: bool = false
var _toast_80: bool = false


func _ready() -> void:
	add_to_group("explore_fog")


func reset() -> void:
	_seen.clear()
	_toast_50 = false
	_toast_80 = false


func _process(_delta: float) -> void:
	if RunState.run_over:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	if machine:
		reveal_at(machine.global_position)
	_pressure_toasts()


func reveal_at(world: Vector2) -> void:
	var c := _cell(world)
	for dx in range(-REVEAL_CHEBYSHEV, REVEAL_CHEBYSHEV + 1):
		for dy in range(-REVEAL_CHEBYSHEV, REVEAL_CHEBYSHEV + 1):
			_seen["%d,%d" % [c.x + dx, c.y + dy]] = true


func is_revealed(world: Vector2) -> bool:
	var c := _cell(world)
	return _seen.has("%d,%d" % [c.x, c.y])


func is_cell_revealed(ix: int, iy: int) -> bool:
	return _seen.has("%d,%d" % [ix, iy])


func cell_size() -> float:
	return CELL


func _cell(world: Vector2) -> Vector2i:
	return Vector2i(floori(world.x / CELL), floori(world.y / CELL))


func _pressure_toasts() -> void:
	var r := RunState.repair
	if r >= 50.0 and not _toast_50:
		_toast_50 = true
		_toast("⚠️ 区域危险上升 · 野怪与毒雾加强", Color(1.0, 0.7, 0.35))
	if r >= 80.0 and not _toast_80:
		_toast_80 = true
		_toast("⚠️ 区域高压 · 接近清除协议阈值", Color(1.0, 0.45, 0.3))


func _toast(msg: String, col: Color) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(msg, col, 1.8)
