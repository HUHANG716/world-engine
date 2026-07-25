extends Control

const MAP_HALF := 3000.0
const ZONE_COLORS := {
	"a": Color("2C3E50"),
	"b": Color("4A3728"),
	"c": Color("3D2E4A"),
	"d": Color("3D4A2E"),
}
const ZONE_CENTERS := {
	"a": Vector2(-1200, -1200),
	"b": Vector2(1200, -1200),
	"c": Vector2(-1200, 1200),
	"d": Vector2(1200, 1200),
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(180, 180)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.05, 0.07, 0.1, 0.85))
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	draw_rect(Rect2(0, 0, hw, hh), ZONE_COLORS["a"])
	draw_rect(Rect2(hw, 0, hw, hh), ZONE_COLORS["b"])
	draw_rect(Rect2(0, hh, hw, hh), ZONE_COLORS["c"])
	draw_rect(Rect2(hw, hh, hw, hh), ZONE_COLORS["d"])
	draw_line(Vector2(hw, 0), Vector2(hw, size.y), Color(1, 1, 1, 0.12), 1.0)
	draw_line(Vector2(0, hh), Vector2(size.x, hh), Color(1, 1, 1, 0.12), 1.0)
	draw_rect(rect, Color(0.7, 0.75, 0.8, 0.5), false, 2.0)

	var fog := _explore_fog()
	var bs := _beacon_system()
	var logic: BeaconLogic = bs.get_logic() if bs else null

	# Beacons (always shown as orientation anchors)
	for id in ZONE_CENTERS.keys():
		var pos: Vector2 = _world_to_map(ZONE_CENTERS[id])
		var col := Color(0.5, 0.55, 0.5, 0.7)
		var r := 4.0
		if logic:
			var st: BeaconLogic.State = logic.get_state(id)
			match st:
				BeaconLogic.State.LOCKED:
					col = Color(0.35, 0.35, 0.38, 0.8)
					r = 3.5
				BeaconLogic.State.ACTIVE:
					col = Color(0.3, 1.0, 0.45, 1.0)
					r = 6.0
				BeaconLogic.State.COMBAT:
					col = Color(1.0, 0.35, 0.25, 1.0)
					r = 6.0
				BeaconLogic.State.DONE:
					col = Color(0.95, 0.85, 0.3, 1.0)
					r = 5.0
		draw_circle(pos, r + 2.0, Color(0, 0, 0, 0.35))
		draw_circle(pos, r, col)

	var tree := get_tree()
	# Enemies / wrecks / POIs only in revealed fog cells
	if tree:
		for e in tree.get_nodes_in_group("enemies"):
			if e is Node2D and is_instance_valid(e):
				var wp: Vector2 = (e as Node2D).global_position
				if fog and not fog.is_revealed(wp):
					continue
				var ep := _world_to_map(wp)
				if rect.has_point(ep):
					draw_circle(ep, 2.0, Color(1.0, 0.25, 0.2, 0.9))

	var wreck_ping := MetaProgress.is_unlocked(&"unlock_qol_wreck_ping")
	var wreck_r := 3.5 if wreck_ping else 2.0
	var wreck_col := Color(0.95, 0.65, 0.25, 0.95) if wreck_ping else Color(0.55, 0.4, 0.25, 0.55)
	if tree:
		for w in tree.get_nodes_in_group("metal_wrecks"):
			if w is Node2D and is_instance_valid(w):
				var wp2: Vector2 = (w as Node2D).global_position
				if fog and not fog.is_revealed(wp2) and not wreck_ping:
					continue
				var wmap := _world_to_map(wp2)
				if rect.has_point(wmap):
					if wreck_ping:
						draw_circle(wmap, wreck_r + 1.5, Color(1.0, 0.85, 0.3, 0.35))
					draw_circle(wmap, wreck_r, wreck_col)

	if tree:
		for p in tree.get_nodes_in_group("map_pois"):
			if not is_instance_valid(p):
				continue
			if not p.get("discovered"):
				continue
			var pp := _world_to_map((p as Node2D).global_position)
			if rect.has_point(pp):
				var claimed: bool = bool(p.get("claimed"))
				var col := Color(0.4, 0.9, 0.5, 0.95) if claimed else Color(1.0, 0.9, 0.35, 0.95)
				draw_circle(pp, 3.5, col)

	# Fog overlay (unexplored)
	if fog:
		var cell := fog.cell_size()
		var ix0 := floori(-MAP_HALF / cell)
		var iy0 := floori(-MAP_HALF / cell)
		var ix1 := floori(MAP_HALF / cell)
		var iy1 := floori(MAP_HALF / cell)
		for ix in range(ix0, ix1 + 1):
			for iy in range(iy0, iy1 + 1):
				if fog.is_cell_revealed(ix, iy):
					continue
				var world_tl := Vector2(float(ix) * cell, float(iy) * cell)
				var world_br := world_tl + Vector2(cell, cell)
				var a := _world_to_map(world_tl)
				var b := _world_to_map(world_br)
				var fr := Rect2(a, b - a).abs()
				draw_rect(fr, Color(0.02, 0.03, 0.05, 0.72))

	# Player
	var machine := _machine()
	if machine:
		var mp := _world_to_map(machine.global_position)
		mp = mp.clamp(Vector2(3, 3), size - Vector2(3, 3))
		draw_circle(mp, 5.5, Color(0, 0, 0, 0.5))
		draw_circle(mp, 4.0, Color(1.0, 0.95, 0.35, 1.0))
		if machine.velocity.length_squared() > 10.0:
			var dir := machine.velocity.normalized()
			draw_line(mp, mp + dir * 8.0, Color(1, 1, 1, 0.9), 2.0)


func _world_to_map(world: Vector2) -> Vector2:
	var u := (world.x + MAP_HALF) / (MAP_HALF * 2.0)
	var v := (world.y + MAP_HALF) / (MAP_HALF * 2.0)
	return Vector2(u * size.x, v * size.y)


func _machine() -> Machine:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("machine") as Machine


func _beacon_system() -> BeaconSystem:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("beacon_system") as BeaconSystem


func _explore_fog() -> ExploreFog:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("explore_fog") as ExploreFog
