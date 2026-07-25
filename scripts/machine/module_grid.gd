class_name ModuleGrid
extends RefCounted

var _cells: Dictionary = {}  # Vector2i -> StringName

func has_cell(cell: Vector2i) -> bool:
	return _cells.has(cell)

func get_id(cell: Vector2i) -> StringName:
	return _cells.get(cell, &"")

func all_cells() -> Array:
	return _cells.keys()

func can_place(cell: Vector2i, is_first: bool) -> bool:
	if _cells.has(cell):
		return false
	if is_first or _cells.is_empty():
		return true
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for d in dirs:
		if _cells.has(cell + d):
			return true
	return false

func place(cell: Vector2i, id: StringName) -> bool:
	var is_first := _cells.is_empty()
	if not can_place(cell, is_first):
		return false
	_cells[cell] = id
	return true

func remove(cell: Vector2i) -> StringName:
	if not _cells.has(cell):
		return &""
	var id: StringName = _cells[cell]
	if id == &"core":
		return &""
	_cells.erase(cell)
	return id

func count_id(id: StringName) -> int:
	var n := 0
	for v in _cells.values():
		if v == id:
			n += 1
	return n

func find_cells_with(id: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in _cells.keys():
		if _cells[k] == id:
			out.append(k)
	return out
