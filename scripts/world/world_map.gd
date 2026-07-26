class_name WorldMap
extends Node2D

const MAP_HALF := 3000.0
const WALL_THICKNESS := 40.0
const WALL_COLOR := Color("1A252F")
const PATH_COLOR := Color(0.35, 0.38, 0.32, 0.55)
const TOXIN_COLOR := Color(0.35, 0.75, 0.25, 0.28)

const ZONES: Array[Dictionary] = [
	{"id": "a", "name": "荒原", "display": "荒原信标", "center": Vector2(-1700, -1500), "color": Color("2C3E50"), "wrecks": 7, "wreck_metal": 20.0},
	{"id": "b", "name": "工业", "display": "工业信标", "center": Vector2(1100, -1800), "color": Color("4A3728"), "wrecks": 9, "wreck_metal": 24.0},
	{"id": "c", "name": "污染", "display": "污染信标", "center": Vector2(-1800, 900), "color": Color("3D2E4A"), "wrecks": 7, "wreck_metal": 22.0},
	{"id": "d", "name": "修复核", "display": "核心信标", "center": Vector2(1600, 1400), "color": Color("3D4A2E"), "wrecks": 6, "wreck_metal": 24.0},
]


static func zone_center(id: String) -> Vector2:
	for z in ZONES:
		if str(z["id"]) == id:
			return z["center"] as Vector2
	return Vector2.ZERO


## Surface under feet: toxin | corridor | plaza | open
static func surface_kind_at(pos: Vector2, in_toxin: bool) -> String:
	if in_toxin:
		return "toxin"
	if _point_in_plaza(pos):
		return "plaza"
	if _point_in_corridor(pos):
		return "corridor"
	return "open"


static func surface_label(kind: String, zone_id: String = "") -> String:
	var zname := zone_id
	for z in ZONES:
		if str(z["id"]) == zone_id:
			zname = str(z.get("name", zone_id))
			break
	match kind:
		"toxin":
			return "☣️污染垫"
		"corridor":
			return "🛤️走廊"
		"plaza":
			return "广场·%s" % zname
		"open":
			return "空地·%s" % zname
		_:
			return kind


static func _point_in_plaza(p: Vector2) -> bool:
	for z in ZONES:
		if p.distance_to(z["center"] as Vector2) <= PLAZA_RADIUS:
			return true
	if p.distance_to(Vector2(-1700, -1350)) <= 160.0:
		return true
	return false


static func _point_in_corridor(p: Vector2) -> bool:
	var half := CORRIDOR_HALF_W
	for c in CORRIDOR_H:
		var y: float = float(c["y"])
		var x0: float = minf(float(c["x0"]), float(c["x1"]))
		var x1: float = maxf(float(c["x0"]), float(c["x1"]))
		if p.y >= y - half and p.y <= y + half and p.x >= x0 - half and p.x <= x1 + half:
			return true
	for c in CORRIDOR_V:
		var x: float = float(c["x"])
		var y0: float = minf(float(c["y0"]), float(c["y1"]))
		var y1: float = maxf(float(c["y0"]), float(c["y1"]))
		if p.x >= x - half and p.x <= x + half and p.y >= y0 - half and p.y <= y1 + half:
			return true
	return false


## Farther spread so exploration walks longer.
const WRECK_OFFSETS: Array[Vector2] = [
	Vector2(180, 120),
	Vector2(-220, 160),
	Vector2(260, -180),
	Vector2(-180, -240),
	Vector2(520, 80),
	Vector2(-480, -120),
	Vector2(100, 520),
	Vector2(-140, 480),
	Vector2(620, -280),
	Vector2(-560, 300),
	Vector2(340, 420),
	Vector2(-400, -450),
	Vector2(780, 200),
	Vector2(-720, -360),
	Vector2(200, 700),
	Vector2(-300, 720),
]

## Interest points. Gates on short-corridor gaps. Branch POIs, not sole beacon choke.
const POI_DEFS: Array[Dictionary] = [
	{"type": "rich_mine", "zone": "a", "pos": Vector2(-2300, -2300), "label": "荒原高危矿"},
	{"type": "outpost", "zone": "a", "pos": Vector2(-1200, -2300), "label": "前哨废站"},
	{"type": "elite_cache", "zone": "a", "pos": Vector2(-2400, -1000), "label": "荒原机密箱", "reward": 40},
	{"type": "shortcut_gate", "zone": "b", "pos": Vector2(-200, -1500), "label": "营地-工业捷径闸", "cost": 28, "axis": "h"},
	{"type": "rich_mine", "zone": "b", "pos": Vector2(2100, -2300), "label": "工业高产堆"},
	{"type": "outpost", "zone": "b", "pos": Vector2(1900, -1300), "label": "锈蚀车间"},
	{"type": "elite_cache", "zone": "b", "pos": Vector2(2300, -1600), "label": "工业黑库", "reward": 48},
	{"type": "shortcut_gate", "zone": "c", "pos": Vector2(-900, 200), "label": "中环捷径闸", "cost": 32, "axis": "v"},
	{"type": "rich_mine", "zone": "c", "pos": Vector2(-2400, 1900), "label": "污染矿脉"},
	{"type": "outpost", "zone": "c", "pos": Vector2(-1100, 1900), "label": "毒雾哨所"},
	{"type": "elite_cache", "zone": "c", "pos": Vector2(-2400, 500), "label": "污染禁品库", "reward": 52},
	{"type": "shortcut_gate", "zone": "d", "pos": Vector2(1400, 100), "label": "工业-核心捷径闸", "cost": 36, "axis": "v"},
	{"type": "rich_mine", "zone": "d", "pos": Vector2(2400, 2100), "label": "核心外矿"},
	{"type": "outpost", "zone": "d", "pos": Vector2(1000, 2200), "label": "终局前站"},
	{"type": "elite_cache", "zone": "d", "pos": Vector2(2400, 900), "label": "终局协议箱", "reward": 60},
]

## Visible toxin rectangles in zone C corridor + inner cut (world space).
const TOXIN_RECTS: Array[Rect2] = [
	Rect2(-2100, 600, 420, 360),
	Rect2(-1600, 1000, 380, 280),  # on/near C–D approach
	Rect2(-2000, 1400, 300, 260),
	Rect2(-1200, 700, 240, 220),   # hazard shortcut off safe ring
]

## Corridor half-width (playable) and side-wall thickness.
const CORRIDOR_HALF_W := 130.0
const CORRIDOR_WALL_THICK := 48.0
const PLAZA_RADIUS := 500.0
const _BULK_CELL := 200.0

## Horizontal corridors: {y, x0, x1}. Vertical: {x, y0, y1}.
## Keep parallel centerlines ≥ 2*(HALF_W+THICK) apart so side walls never cross.
const CORRIDOR_H: Array = [
	# A–B paid short (gate at -200,-1500) then into B approach
	{"y": -1500.0, "x0": -1550.0, "x1": 1200.0},
	# mid B–C long detour
	{"y": -200.0, "x0": -1900.0, "x1": 1200.0},
	# C–D main
	{"y": 1150.0, "x0": -1700.0, "x1": 1500.0},
	# Branch POI rows
	{"y": -2300.0, "x0": -2400.0, "x1": -1100.0}, # A N
	{"y": -1000.0, "x0": -2500.0, "x1": -1900.0}, # A W elite
	{"y": -2300.0, "x0": 1000.0, "x1": 2200.0}, # B N
	{"y": -1200.0, "x0": 1700.0, "x1": 2400.0}, # B E (clear of -1500)
	{"y": 1900.0, "x0": -2500.0, "x1": -1000.0}, # C S
	{"y": 500.0, "x0": -2500.0, "x1": -1900.0}, # C W elite
	{"y": 2100.0, "x0": 900.0, "x1": 2500.0}, # D S
	{"y": 800.0, "x0": 1900.0, "x1": 2500.0}, # D E elite (clear of 1150)
]
const CORRIDOR_V: Array = [
	{"x": -1750.0, "y0": -1600.0, "y1": 1000.0}, # A–C main
	{"x": 1400.0, "y0": -1700.0, "y1": 1300.0}, # B–D main (+ gate)
	{"x": 1100.0, "y0": -1900.0, "y1": -100.0}, # B → mid (alt A–B via mid)
	{"x": -1800.0, "y0": -300.0, "y1": 1000.0}, # mid → C
	{"x": -1700.0, "y0": -2400.0, "y1": -1400.0}, # A N spur
	{"x": -2400.0, "y0": -1600.0, "y1": -900.0}, # A W spur
	{"x": 2100.0, "y0": -2400.0, "y1": -1100.0}, # B E spur
	{"x": -2400.0, "y0": 400.0, "y1": 2000.0}, # C W/S spur
	{"x": -1100.0, "y0": 1600.0, "y1": 2000.0}, # C outpost spur
	{"x": 2400.0, "y0": 700.0, "y1": 2200.0}, # D E spur
	{"x": 1000.0, "y0": 1800.0, "y1": 2300.0}, # D S outpost
	{"x": -900.0, "y0": 0.0, "y1": 400.0}, # mid gate approach
]


## Axis-aligned corridor network: side walls + bulk seal between routes.
static func wall_segments() -> Array:
	var segs: Array = []
	var half := CORRIDOR_HALF_W
	var thick := CORRIDOR_WALL_THICK
	for c in CORRIDOR_H:
		var y: float = float(c["y"])
		var x0: float = minf(float(c["x0"]), float(c["x1"]))
		var x1: float = maxf(float(c["x0"]), float(c["x1"]))
		_append_h_side_wall(segs, y - half - thick * 0.5, x0, x1, thick)
		_append_h_side_wall(segs, y + half + thick * 0.5, x0, x1, thick)
	for c in CORRIDOR_V:
		var x: float = float(c["x"])
		var y0: float = minf(float(c["y0"]), float(c["y1"]))
		var y1: float = maxf(float(c["y0"]), float(c["y1"]))
		_append_v_side_wall(segs, x - half - thick * 0.5, y0, y1, thick)
		_append_v_side_wall(segs, x + half + thick * 0.5, y0, y1, thick)
	# Bulk cells: seal open field; skip any cell that touches walkable (avoid sealing corridors)
	var cell := _BULK_CELL
	var lo := -MAP_HALF + cell * 0.5
	var hi := MAP_HALF - cell * 0.5
	var gx := lo
	while gx <= hi + 0.1:
		var gy := lo
		while gy <= hi + 0.1:
			var p := Vector2(gx, gy)
			if _bulk_cell_clear_of_walkable(p, cell):
				segs.append([p, Vector2(cell, cell)])
			gy += cell
		gx += cell
	return segs


## Horizontal side wall split so it does not cross other corridors at junctions.
static func _append_h_side_wall(segs: Array, y: float, x0: float, x1: float, thick: float) -> void:
	var step := 80.0
	var run_a := x0
	var x := x0
	var in_run := false
	while x <= x1 + 0.1:
		var ok := not _point_in_walkable(Vector2(x, y))
		if ok and not in_run:
			run_a = x
			in_run = true
		elif (not ok or x >= x1 - 0.1) and in_run:
			var run_b := x if ok else x - step
			run_b = clampf(run_b, run_a, x1)
			var w := run_b - run_a
			if w >= 40.0:
				segs.append([Vector2((run_a + run_b) * 0.5, y), Vector2(w, thick)])
			in_run = ok
			if ok:
				run_a = x
		x += step
	if in_run:
		var w2 := x1 - run_a
		if w2 >= 40.0:
			segs.append([Vector2((run_a + x1) * 0.5, y), Vector2(w2, thick)])


static func _append_v_side_wall(segs: Array, x: float, y0: float, y1: float, thick: float) -> void:
	var step := 80.0
	var run_a := y0
	var y := y0
	var in_run := false
	while y <= y1 + 0.1:
		var ok := not _point_in_walkable(Vector2(x, y))
		if ok and not in_run:
			run_a = y
			in_run = true
		elif (not ok or y >= y1 - 0.1) and in_run:
			var run_b := y if ok else y - step
			run_b = clampf(run_b, run_a, y1)
			var h := run_b - run_a
			if h >= 40.0:
				segs.append([Vector2(x, (run_a + run_b) * 0.5), Vector2(thick, h)])
			in_run = ok
			if ok:
				run_a = y
		y += step
	if in_run:
		var h2 := y1 - run_a
		if h2 >= 40.0:
			segs.append([Vector2(x, (run_a + y1) * 0.5), Vector2(thick, h2)])


static func _bulk_cell_clear_of_walkable(center: Vector2, cell: float) -> bool:
	var h := cell * 0.5
	var samples: Array[Vector2] = [
		center,
		center + Vector2(-h, -h),
		center + Vector2(h, -h),
		center + Vector2(-h, h),
		center + Vector2(h, h),
		center + Vector2(0, -h),
		center + Vector2(0, h),
		center + Vector2(-h, 0),
		center + Vector2(h, 0),
	]
	for s in samples:
		if _point_in_walkable(s):
			return false
	return true


static func _point_in_walkable(p: Vector2) -> bool:
	if _point_in_plaza(p) or _point_in_corridor(p):
		return true
	# Gate plugs must stay clear of bulk (MapPoi builds barrier)
	for g in [Vector2(-200, -1500), Vector2(-900, 200), Vector2(1400, 100)]:
		if p.distance_to(g) <= 120.0:
			return true
	return false


func _ready() -> void:
	add_to_group("world_map")
	if get_node_or_null("Zones") == null:
		_build_map()

func _build_map() -> void:
	_add_zones()
	# Path strips removed: looked like toxin green, no gameplay.
	_add_walls()
	_add_corridor_walls()
	_add_zone_structure()
	_add_toxin_pads()
	_spawn_wrecks()
	_spawn_beacons()
	_spawn_pois()


func get_toxin_rects() -> Array[Rect2]:
	return TOXIN_RECTS


func _zone_floor_polys() -> Array[PackedVector2Array]:
	# Irregular zone floors (visual); slight overlap OK.
	return [
		# A — NW wasteland plaza + west/north corridor stubs
		PackedVector2Array([
			Vector2(-2800, -2800), Vector2(-900, -2800), Vector2(-700, -900),
			Vector2(-1200, -700), Vector2(-2800, -900),
		]),
		# B — NE industrial plaza + north/east stubs
		PackedVector2Array([
			Vector2(400, -2800), Vector2(2800, -2800), Vector2(2800, -900),
			Vector2(2000, -700), Vector2(600, -1000), Vector2(300, -1600),
		]),
		# C — SW pollution plaza + west/south stubs
		PackedVector2Array([
			Vector2(-2800, -400), Vector2(-1000, -200), Vector2(-700, 800),
			Vector2(-900, 2200), Vector2(-2800, 2400), Vector2(-2800, 400),
		]),
		# D — SE core plaza + east/south stubs
		PackedVector2Array([
			Vector2(600, 600), Vector2(1800, 400), Vector2(2800, 600),
			Vector2(2800, 2600), Vector2(800, 2600), Vector2(500, 1600),
		]),
	]


func _add_zones() -> void:
	var zones := Node2D.new()
	zones.name = "Zones"
	zones.z_index = -10
	add_child(zones)
	var half := MAP_HALF
	var base := Polygon2D.new()
	base.name = "BaseFloor"
	base.color = Color("1A1F24")
	base.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	zones.add_child(base)
	var floor_polys := _zone_floor_polys()
	for i in ZONES.size():
		var z: Dictionary = ZONES[i]
		var floor_poly := Polygon2D.new()
		floor_poly.name = "Zone_%s" % str(z["id"])
		var tint: Color = z["color"] as Color
		tint.a = 0.85
		floor_poly.color = tint
		floor_poly.polygon = floor_polys[i]
		zones.add_child(floor_poly)


func _add_paths() -> void:
	var paths := Node2D.new()
	paths.name = "Paths"
	paths.z_index = -9
	add_child(paths)
	var a := zone_center("a")
	var b := zone_center("b")
	var c := zone_center("c")
	var d := zone_center("d")
	# Visual strips along corridor graph (collision comes from wall_segments)
	var pairs: Array = [
		[Vector2(-1550, -1500), Vector2(1200, -1500)], # A–B short / gate run
		[Vector2(-1750, -1600), Vector2(-1750, 1000)], # A–C
		[Vector2(1400, -1700), Vector2(1400, 1300)], # B–D
		[Vector2(-1700, 1150), Vector2(1500, 1150)], # C–D
		[Vector2(-1900, -200), Vector2(1200, -200)], # mid B–C
		[Vector2(1100, -1900), Vector2(1100, -100)], # B → mid
		[a, Vector2(-1700, -1500)],
		[b, Vector2(1100, -1500)],
		[c, Vector2(-1750, 900)],
		[d, Vector2(1400, 1150)],
	]
	for p in pairs:
		paths.add_child(_make_path_strip(p[0] as Vector2, p[1] as Vector2))


func _make_path_strip(a: Vector2, b: Vector2) -> Polygon2D:
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x) * 40.0
	var poly := Polygon2D.new()
	poly.color = PATH_COLOR
	poly.polygon = PackedVector2Array([
		a + perp, b + perp, b - perp, a - perp
	])
	return poly


func _add_walls() -> void:
	var half := MAP_HALF
	var t := WALL_THICKNESS
	_make_wall("WallTop", Vector2(0, -half - t * 0.5), Vector2(half * 2 + t * 2, t))
	_make_wall("WallBottom", Vector2(0, half + t * 0.5), Vector2(half * 2 + t * 2, t))
	_make_wall("WallLeft", Vector2(-half - t * 0.5, 0), Vector2(t, half * 2))
	_make_wall("WallRight", Vector2(half + t * 0.5, 0), Vector2(t, half * 2))


func _add_corridor_walls() -> void:
	var segs: Array = wall_segments()
	for i in segs.size():
		var seg: Array = segs[i]
		_make_wall("CorridorWall_%d" % i, seg[0] as Vector2, seg[1] as Vector2)


func _make_wall(wall_name: String, pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = wall_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	var visual := Polygon2D.new()
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
	])
	visual.color = WALL_COLOR
	body.add_child(visual)
	add_child(body)


func _add_zone_structure() -> void:
	var props := Node2D.new()
	props.name = "ZoneProps"
	props.z_index = -8
	add_child(props)
	# Industrial corridors (zone B) — denser maze
	var b := zone_center("b")
	_add_prop_block(props, b + Vector2(-300, -80), Vector2(40, 600), Color(0.25, 0.18, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(300, 40), Vector2(40, 560), Color(0.25, 0.18, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(0, -360), Vector2(480, 36), Color(0.28, 0.2, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(60, 340), Vector2(460, 36), Color(0.28, 0.2, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(-100, -20), Vector2(240, 32), Color(0.3, 0.22, 0.14, 0.95))
	_add_prop_block(props, b + Vector2(160, 160), Vector2(36, 200), Color(0.28, 0.2, 0.12, 0.95))
	# Wasteland A: open markers only
	var a := zone_center("a")
	_add_prop_block(props, a + Vector2(0, -560), Vector2(100, 14), Color(0.4, 0.45, 0.5, 0.35), false)
	_add_prop_block(props, a + Vector2(-500, 0), Vector2(14, 100), Color(0.4, 0.45, 0.5, 0.3), false)
	# Finale D: ring + chokepoint stubs (solid gaps to force approach choice)
	var d := zone_center("d")
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var p := d + Vector2(cos(ang), sin(ang)) * 420.0
		# Steel/rust props — not toxin green
		_add_prop_block(props, p, Vector2(100, 22), Color(0.38, 0.34, 0.3, 0.85), false)
		var side := Vector2(-sin(ang), cos(ang)) * 90.0
		_add_prop_block(props, p + side, Vector2(28, 120), Color(0.32, 0.28, 0.25, 0.92), true)


func _add_prop_block(parent: Node2D, pos: Vector2, size: Vector2, color: Color, solid: bool = true) -> void:
	if solid:
		var body := StaticBody2D.new()
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		body.add_child(shape)
		var visual := Polygon2D.new()
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		visual.polygon = PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		])
		visual.color = color
		body.add_child(visual)
		parent.add_child(body)
	else:
		var visual := Polygon2D.new()
		visual.position = pos
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		visual.polygon = PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		])
		visual.color = color
		parent.add_child(visual)


func _add_toxin_pads() -> void:
	var root := Node2D.new()
	root.name = "ToxinPads"
	root.z_index = -7
	add_child(root)
	for i in TOXIN_RECTS.size():
		var r: Rect2 = TOXIN_RECTS[i]
		var poly := Polygon2D.new()
		poly.color = TOXIN_COLOR
		poly.polygon = PackedVector2Array([
			r.position,
			r.position + Vector2(r.size.x, 0),
			r.position + r.size,
			r.position + Vector2(0, r.size.y),
		])
		root.add_child(poly)


func _spawn_wrecks() -> void:
	var container := Node2D.new()
	container.name = "Wrecks"
	add_child(container)
	var idx := 0
	for z in ZONES:
		var center: Vector2 = z["center"] as Vector2
		var count: int = int(z["wrecks"])
		var metal: float = float(z.get("wreck_metal", 40.0))
		for i in count:
			var wreck := MetalWreck.new()
			wreck.name = "MetalWreck%d" % idx
			wreck.remaining = metal
			# Mix near and far offsets for path length
			var off: Vector2 = WRECK_OFFSETS[(i * 3 + idx) % WRECK_OFFSETS.size()]
			if i >= count / 2:
				off *= 1.35
			wreck.position = _walkable_near(center + off, center)
			container.add_child(wreck)
			idx += 1


## Snap preferred point into walkable corridor/plaza; fall back toward zone center.
static func _walkable_near(preferred: Vector2, anchor: Vector2) -> Vector2:
	var half := MAP_HALF - 80.0
	var p := Vector2(clampf(preferred.x, -half, half), clampf(preferred.y, -half, half))
	if _point_in_walkable(p) and p.distance_to(anchor) > 40.0:
		return p
	for step in 24:
		var t := 1.0 - float(step + 1) / 24.0
		var cand := anchor.lerp(p, t)
		cand.x = clampf(cand.x, -half, half)
		cand.y = clampf(cand.y, -half, half)
		if _point_in_walkable(cand) and cand.distance_to(anchor) > 40.0:
			return cand
	var radii: Array[float] = [120.0, 200.0, 300.0, 400.0]
	for r in radii:
		for k in 12:
			var ang := float(k) * TAU / 12.0
			var cand2: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * r
			cand2.x = clampf(cand2.x, -half, half)
			cand2.y = clampf(cand2.y, -half, half)
			if _point_in_walkable(cand2) and cand2.distance_to(anchor) > 40.0:
				return cand2
	return anchor + Vector2(80.0, 0.0)


func _spawn_beacons() -> void:
	var container := Node2D.new()
	container.name = "Beacons"
	add_child(container)
	for z in ZONES:
		var beacon := Beacon.new()
		beacon.name = "Beacon_%s" % str(z["id"])
		beacon.id = str(z["id"])
		beacon.display_name = str(z["display"])
		beacon.emoji = "🌱"
		beacon.position = z["center"] as Vector2
		container.add_child(beacon)


func _spawn_pois() -> void:
	var container := Node2D.new()
	container.name = "POIs"
	add_child(container)
	for def in POI_DEFS:
		var poi := MapPoi.new()
		poi.poi_type = str(def["type"])
		poi.zone_id = str(def["zone"])
		poi.label_text = str(def.get("label", ""))
		if def.has("cost"):
			poi.gate_cost = int(def["cost"])
		if def.has("axis"):
			poi.gate_axis = str(def["axis"])
		if def["type"] == "outpost":
			poi.outpost_reward = Balance.OUTPOST_METAL
		if def["type"] == "elite_cache":
			poi.outpost_reward = int(def.get("reward", Balance.OUTPOST_METAL))
		poi.position = def["pos"] as Vector2
		container.add_child(poi)
