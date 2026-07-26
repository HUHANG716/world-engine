class_name ChassisLogic
extends RefCounted


static func entry(cell: Vector2i, id: StringName, destroyed: bool = false) -> Dictionary:
	return {
		"cell": [cell.x, cell.y],
		"id": str(id),
		"destroyed": destroyed,
	}


static func default_chassis() -> Array:
	return [
		entry(Vector2i(0, 0), &"core", false),
		entry(Vector2i(1, 0), &"leg", false),
		entry(Vector2i(-1, 0), &"leg", false),
	]


static func normalize(data) -> Array:
	if data == null or typeof(data) != TYPE_ARRAY or (data as Array).is_empty():
		return default_chassis()
	var out: Array = []
	for item in data:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cell_arr = item.get("cell", [0, 0])
		if typeof(cell_arr) != TYPE_ARRAY or cell_arr.size() < 2:
			continue
		var id := str(item.get("id", ""))
		if id == "":
			continue
		out.append({
			"cell": [int(cell_arr[0]), int(cell_arr[1])],
			"id": id,
			"destroyed": bool(item.get("destroyed", false)) and id != "core",
		})
	if out.is_empty():
		return default_chassis()
	return out


static func sync_from_run(base_chassis: Array, base_module_ids: Dictionary, base_destroyed: Dictionary) -> Array:
	var out: Array = []
	for item in normalize(base_chassis):
		var cx := int(item["cell"][0])
		var cy := int(item["cell"][1])
		var cell := Vector2i(cx, cy)
		var id := str(item["id"])
		var destroyed := bool(item["destroyed"])
		if id == "core":
			destroyed = false
		elif base_module_ids.has(cell) and base_destroyed.get(cell, false):
			destroyed = true
		elif base_module_ids.has(cell) and not base_destroyed.get(cell, false):
			# Survived this run — clear prior destroyed if it was somehow placed
			destroyed = false
		out.append(entry(cell, StringName(id), destroyed))
	return out


static func repair_cost(id: StringName) -> int:
	if id == &"core":
		return 5
	# Prefer ModuleDef metal_cost when available via catalog path; fallback table for pure tests
	var costs := {
		&"leg": 18,
		&"solar": 18,
		&"battery": 22,
		&"purifier": 42,
		&"gun_turret": 38,
		&"scrap_arm": 26,
		&"armor_plate": 32,
		&"generator": 28,
	}
	var metal := int(costs.get(id, 20))
	return maxi(1, ceili(float(metal) * 0.5))


static func apply_repair(chassis: Array, cell_x: int, cell_y: int) -> Dictionary:
	var next: Array = normalize(chassis)
	for i in next.size():
		var e: Dictionary = next[i]
		if int(e["cell"][0]) == cell_x and int(e["cell"][1]) == cell_y:
			if not bool(e["destroyed"]):
				return {"ok": false, "chassis": next, "cost": 0}
			var cost := repair_cost(StringName(str(e["id"])))
			e = e.duplicate()
			e["destroyed"] = false
			next[i] = e
			return {"ok": true, "chassis": next, "cost": cost}
	return {"ok": false, "chassis": next, "cost": 0}
