class_name WorldMap
extends Node2D

const MAP_HALF := 2500.0
const WALL_THICKNESS := 40.0
const WALL_COLOR := Color("1A252F")
const PATH_COLOR := Color(0.35, 0.38, 0.32, 0.55)

const ZONES: Array[Dictionary] = [
	{"id": "a", "name": "荒原", "display": "荒原信标", "center": Vector2(-1200, -1200), "color": Color("2C3E50"), "wrecks": 7, "wreck_metal": 35.0},
	{"id": "b", "name": "工业", "display": "工业信标", "center": Vector2(1200, -1200), "color": Color("4A3728"), "wrecks": 10, "wreck_metal": 55.0},
	{"id": "c", "name": "污染", "display": "污染信标", "center": Vector2(-1200, 1200), "color": Color("3D2E4A"), "wrecks": 6, "wreck_metal": 40.0},
	{"id": "d", "name": "修复核", "display": "核心信标", "center": Vector2(1200, 1200), "color": Color("3D4A2E"), "wrecks": 5, "wreck_metal": 45.0},
]

const WRECK_OFFSETS: Array[Vector2] = [
	Vector2(180, 120),
	Vector2(-220, 160),
	Vector2(260, -180),
	Vector2(-180, -240),
	Vector2(340, 60),
	Vector2(-300, -70),
	Vector2(100, 320),
	Vector2(-140, 280),
	Vector2(400, -100),
	Vector2(-360, 200),
]


func _ready() -> void:
	add_to_group("world_map")
	if get_node_or_null("Zones") == null:
		_build_map()


func _build_map() -> void:
	_add_zones()
	_add_paths()
	_add_walls()
	_spawn_wrecks()
	_spawn_beacons()


func _add_zones() -> void:
	var zones := Node2D.new()
	zones.name = "Zones"
	zones.z_index = -10
	add_child(zones)
	var half := MAP_HALF
	# Full quadrants so the map is continuous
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
			wreck.position = center + WRECK_OFFSETS[i % WRECK_OFFSETS.size()]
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
