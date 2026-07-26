class_name WorldMap
extends Node2D

const MAP_HALF := 3000.0
const WALL_THICKNESS := 40.0
const WALL_COLOR := Color("1A252F")
const PATH_COLOR := Color(0.35, 0.38, 0.32, 0.55)
const TOXIN_COLOR := Color(0.35, 0.75, 0.25, 0.28)

const ZONES: Array[Dictionary] = [
	{"id": "a", "name": "荒原", "display": "荒原信标", "center": Vector2(-1700, -1500), "color": Color("2C3E50"), "wrecks": 7, "wreck_metal": 26.0},
	{"id": "b", "name": "工业", "display": "工业信标", "center": Vector2(1100, -1800), "color": Color("4A3728"), "wrecks": 9, "wreck_metal": 34.0},
	{"id": "c", "name": "污染", "display": "污染信标", "center": Vector2(-1800, 900), "color": Color("3D2E4A"), "wrecks": 7, "wreck_metal": 28.0},
	{"id": "d", "name": "修复核", "display": "核心信标", "center": Vector2(1600, 1400), "color": Color("3D4A2E"), "wrecks": 6, "wreck_metal": 32.0},
]


static func zone_center(id: String) -> Vector2:
	for z in ZONES:
		if str(z["id"]) == id:
			return z["center"] as Vector2
	return Vector2.ZERO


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

## Interest points. Gates on main path strips. Elite = high risk/reward.
const POI_DEFS: Array[Dictionary] = [
	{"type": "rich_mine", "zone": "a", "pos": Vector2(-2200, -2200), "label": "荒原高危矿"},
	{"type": "outpost", "zone": "a", "pos": Vector2(-1000, -2100), "label": "前哨废站"},
	{"type": "elite_cache", "zone": "a", "pos": Vector2(-2100, -900), "label": "荒原机密箱", "reward": 55},
	{"type": "shortcut_gate", "zone": "b", "pos": Vector2(0, -1200), "label": "荒原-工业干道闸", "cost": 28, "axis": "h"},
	{"type": "rich_mine", "zone": "b", "pos": Vector2(2200, -1900), "label": "工业高产堆"},
	{"type": "outpost", "zone": "b", "pos": Vector2(2000, -900), "label": "锈蚀车间"},
	{"type": "elite_cache", "zone": "b", "pos": Vector2(2100, -400), "label": "工业黑库", "reward": 65},
	{"type": "shortcut_gate", "zone": "c", "pos": Vector2(-1200, 0), "label": "荒原-污染干道闸", "cost": 32, "axis": "v"},
	{"type": "rich_mine", "zone": "c", "pos": Vector2(-2200, 2100), "label": "污染矿脉"},
	{"type": "outpost", "zone": "c", "pos": Vector2(-800, 2100), "label": "毒雾哨所"},
	{"type": "elite_cache", "zone": "c", "pos": Vector2(-2100, 900), "label": "污染禁品库", "reward": 70},
	{"type": "shortcut_gate", "zone": "d", "pos": Vector2(1200, 0), "label": "工业-核心干道闸", "cost": 36, "axis": "v"},
	{"type": "rich_mine", "zone": "d", "pos": Vector2(2200, 2100), "label": "核心外矿"},
	{"type": "outpost", "zone": "d", "pos": Vector2(1000, 2150), "label": "终局前站"},
	{"type": "elite_cache", "zone": "d", "pos": Vector2(2100, 900), "label": "终局协议箱", "reward": 80},
]

## Visible toxin rectangles in zone C (world space).
const TOXIN_RECTS: Array[Rect2] = [
	Rect2(-2300, 900, 480, 400),
	Rect2(-1100, 1600, 400, 450),
	Rect2(-1800, 500, 320, 280),
	Rect2(-900, 900, 260, 300),
	Rect2(-2000, 1800, 360, 280),
]


func _ready() -> void:
	add_to_group("world_map")
	if get_node_or_null("Zones") == null:
		_build_map()


func _build_map() -> void:
	_add_zones()
	_add_paths()
	_add_walls()
	_add_zone_dividers()  # long border walls; gates are the only short crossings
	_add_zone_structure()
	_add_toxin_pads()
	_spawn_wrecks()
	_spawn_beacons()
	_spawn_pois()


func get_toxin_rects() -> Array[Rect2]:
	return TOXIN_RECTS


func _add_zones() -> void:
	var zones := Node2D.new()
	zones.name = "Zones"
	zones.z_index = -10
	add_child(zones)
	var half := MAP_HALF
	var quads: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-half, -half), Vector2(0, -half), Vector2(0, 0), Vector2(-half, 0)]),
		PackedVector2Array([Vector2(0, -half), Vector2(half, -half), Vector2(half, 0), Vector2(0, 0)]),
		PackedVector2Array([Vector2(-half, 0), Vector2(0, 0), Vector2(0, half), Vector2(-half, half)]),
		PackedVector2Array([Vector2(0, 0), Vector2(half, 0), Vector2(half, half), Vector2(0, half)]),
	]
	for i in ZONES.size():
		var z: Dictionary = ZONES[i]
		var floor_poly := Polygon2D.new()
		floor_poly.name = "Zone_%s" % str(z["id"])
		floor_poly.color = z["color"] as Color
		floor_poly.polygon = quads[i]
		zones.add_child(floor_poly)


func _add_paths() -> void:
	var paths := Node2D.new()
	paths.name = "Paths"
	paths.z_index = -9
	add_child(paths)
	var pairs: Array = [
		[Vector2(-1200, -1200), Vector2(1200, -1200)],
		[Vector2(-1200, -1200), Vector2(-1200, 1200)],
		[Vector2(1200, -1200), Vector2(1200, 1200)],
		[Vector2(-1200, 1200), Vector2(1200, 1200)],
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


## Seal zone borders so shortcut gates matter. Detour = other zones / pay metal.
## Opening must match MapPoi gate plug (~90px) so open gates are passable.
const DIVIDER_THICK := 48.0
const GATE_PASS_GAP := 96.0


func _add_zone_dividers() -> void:
	var half := MAP_HALF
	# A|B border (x=0, north half) — gate at (0, -1200)
	_divider_vertical("AB", 0.0, -half, 0.0, -1200.0, GATE_PASS_GAP)
	# A|C border (y=0, west half) — gate at (-1200, 0)
	_divider_horizontal("AC", 0.0, -half, 0.0, -1200.0, GATE_PASS_GAP)
	# B|D border (y=0, east half) — gate at (1200, 0)
	_divider_horizontal("BD", 0.0, 0.0, half, 1200.0, GATE_PASS_GAP)
	# C|D stays open (south path) so map is not a hard four-box prison.


func _divider_vertical(tag: String, x: float, y0: float, y1: float, gap_y: float, gap: float) -> void:
	var lo := minf(y0, y1)
	var hi := maxf(y0, y1)
	var g0 := gap_y - gap * 0.5
	var g1 := gap_y + gap * 0.5
	if g0 > lo + 4.0:
		var h := g0 - lo
		_make_wall("DivV_%s_a" % tag, Vector2(x, lo + h * 0.5), Vector2(DIVIDER_THICK, h))
	if hi > g1 + 4.0:
		var h2 := hi - g1
		_make_wall("DivV_%s_b" % tag, Vector2(x, g1 + h2 * 0.5), Vector2(DIVIDER_THICK, h2))


func _divider_horizontal(tag: String, y: float, x0: float, x1: float, gap_x: float, gap: float) -> void:
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	var g0 := gap_x - gap * 0.5
	var g1 := gap_x + gap * 0.5
	if g0 > lo + 4.0:
		var w := g0 - lo
		_make_wall("DivH_%s_a" % tag, Vector2(lo + w * 0.5, y), Vector2(w, DIVIDER_THICK))
	if hi > g1 + 4.0:
		var w2 := hi - g1
		_make_wall("DivH_%s_b" % tag, Vector2(g1 + w2 * 0.5, y), Vector2(w2, DIVIDER_THICK))


func _add_zone_structure() -> void:
	var props := Node2D.new()
	props.name = "ZoneProps"
	props.z_index = -8
	add_child(props)
	# Industrial corridors (zone B) — denser maze
	var b := Vector2(1200, -1200)
	_add_prop_block(props, b + Vector2(-300, -80), Vector2(40, 600), Color(0.25, 0.18, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(300, 40), Vector2(40, 560), Color(0.25, 0.18, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(0, -360), Vector2(480, 36), Color(0.28, 0.2, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(60, 340), Vector2(460, 36), Color(0.28, 0.2, 0.12, 0.95))
	_add_prop_block(props, b + Vector2(-100, -20), Vector2(240, 32), Color(0.3, 0.22, 0.14, 0.95))
	_add_prop_block(props, b + Vector2(160, 160), Vector2(36, 200), Color(0.28, 0.2, 0.12, 0.95))
	# Wasteland A: open markers only
	var a := Vector2(-1200, -1200)
	_add_prop_block(props, a + Vector2(0, -560), Vector2(100, 14), Color(0.4, 0.45, 0.5, 0.35), false)
	_add_prop_block(props, a + Vector2(-500, 0), Vector2(14, 100), Color(0.4, 0.45, 0.5, 0.3), false)
	# Finale D: ring + chokepoint stubs (solid gaps to force approach choice)
	var d := Vector2(1200, 1200)
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var p := d + Vector2(cos(ang), sin(ang)) * 420.0
		_add_prop_block(props, p, Vector2(100, 22), Color(0.35, 0.45, 0.25, 0.8), false)
		var side := Vector2(-sin(ang), cos(ang)) * 90.0
		_add_prop_block(props, p + side, Vector2(28, 120), Color(0.32, 0.4, 0.22, 0.9), true)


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
			wreck.position = center + off
			container.add_child(wreck)
			idx += 1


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
			poi.outpost_reward = 40
		if def["type"] == "elite_cache":
			poi.outpost_reward = int(def.get("reward", 60))
		poi.position = def["pos"] as Vector2
		container.add_child(poi)
