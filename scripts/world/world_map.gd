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

## Interest points. Gates on short-corridor gaps. Branch POIs, not sole beacon choke.
const POI_DEFS: Array[Dictionary] = [
	{"type": "rich_mine", "zone": "a", "pos": Vector2(-2300, -2300), "label": "荒原高危矿"},
	{"type": "outpost", "zone": "a", "pos": Vector2(-1200, -2300), "label": "前哨废站"},
	{"type": "elite_cache", "zone": "a", "pos": Vector2(-2400, -1000), "label": "荒原机密箱", "reward": 55},
	{"type": "shortcut_gate", "zone": "b", "pos": Vector2(-200, -1500), "label": "营地-工业捷径闸", "cost": 28, "axis": "h"},
	{"type": "rich_mine", "zone": "b", "pos": Vector2(2100, -2300), "label": "工业高产堆"},
	{"type": "outpost", "zone": "b", "pos": Vector2(1900, -1300), "label": "锈蚀车间"},
	{"type": "elite_cache", "zone": "b", "pos": Vector2(2300, -1600), "label": "工业黑库", "reward": 65},
	{"type": "shortcut_gate", "zone": "c", "pos": Vector2(-900, 200), "label": "中环捷径闸", "cost": 32, "axis": "v"},
	{"type": "rich_mine", "zone": "c", "pos": Vector2(-2400, 1900), "label": "污染矿脉"},
	{"type": "outpost", "zone": "c", "pos": Vector2(-1100, 1900), "label": "毒雾哨所"},
	{"type": "elite_cache", "zone": "c", "pos": Vector2(-2400, 500), "label": "污染禁品库", "reward": 70},
	{"type": "shortcut_gate", "zone": "d", "pos": Vector2(1400, 100), "label": "工业-核心捷径闸", "cost": 36, "axis": "v"},
	{"type": "rich_mine", "zone": "d", "pos": Vector2(2400, 2100), "label": "核心外矿"},
	{"type": "outpost", "zone": "d", "pos": Vector2(1000, 2200), "label": "终局前站"},
	{"type": "elite_cache", "zone": "d", "pos": Vector2(2400, 900), "label": "终局协议箱", "reward": 80},
]

## Visible toxin rectangles in zone C corridor + inner cut (world space).
const TOXIN_RECTS: Array[Rect2] = [
	Rect2(-2100, 600, 420, 360),
	Rect2(-1600, 1000, 380, 280),  # on/near C–D approach
	Rect2(-2000, 1400, 300, 260),
	Rect2(-1200, 700, 240, 220),   # hazard shortcut off safe ring
]

## Corridor bulk walls (center, size). Never cover plaza disks (~r480) or open strips.
## Mid B–C L (y=-200 ±100) and B–D main (x=1400 ±100) stay open.
## Gate plugs (~96px) left open at (-200,-1500), (-900,200), (1400,100) for Task 3.
const WALL_SEGS: Array = [
	[Vector2(0, -800), Vector2(900, 500)],
	[Vector2(0, 400), Vector2(700, 450)],
	# Split around mid L strip y=-200 (corridor ~200 tall)
	[Vector2(-600, -450), Vector2(400, 200)],
	[Vector2(-600, 50), Vector2(400, 200)],
	[Vector2(600, -450), Vector2(400, 200)],
	[Vector2(600, 50), Vector2(400, 200)],
	[Vector2(-900, -900), Vector2(500, 120)],
	[Vector2(-400, -1200), Vector2(140, 400)],
	[Vector2(400, -2100), Vector2(120, 350)],
	[Vector2(500, -1400), Vector2(400, 100)],
	# C east seal — top edge ≤1040 so C–D main (y=1150 ±100) stays open
	[Vector2(-900, 850), Vector2(160, 380)],
	[Vector2(-1100, 500), Vector2(400, 100)],
	[Vector2(900, 900), Vector2(200, 400)],
	# West of B–D strip so x=1400 ±100 stays open (right edge <1300)
	[Vector2(1025, 500), Vector2(450, 120)],
	[Vector2(-2500, 0), Vector2(200, 800)],
	[Vector2(2500, -400), Vector2(200, 900)],
	[Vector2(0, -2600), Vector2(1200, 160)],
	[Vector2(0, 2600), Vector2(1200, 160)],
]


func _ready() -> void:
	add_to_group("world_map")
	if get_node_or_null("Zones") == null:
		_build_map()

func _build_map() -> void:
	_add_zones()
	_add_paths()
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
	# Main corridor centerlines + mid L detour stub
	var pairs: Array = [
		[Vector2(-1400, -1650), Vector2(900, -1650)],  # A–B north main
		[Vector2(-1750, -1200), Vector2(-1750, 700)],  # A–C west main
		[Vector2(1400, -1500), Vector2(1400, 1200)],  # B–D east main
		[Vector2(-1600, 1150), Vector2(1400, 1150)],  # C–D south main
		[Vector2(1100, -200), Vector2(-1800, -200)],  # mid B–C L horizontal
		[a, b],
		[a, c],
		[b, d],
		[c, d],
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
	for i in WALL_SEGS.size():
		var seg: Array = WALL_SEGS[i]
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
			var half := MAP_HALF - 80.0
			wreck.position.x = clampf(wreck.position.x, -half, half)
			wreck.position.y = clampf(wreck.position.y, -half, half)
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
