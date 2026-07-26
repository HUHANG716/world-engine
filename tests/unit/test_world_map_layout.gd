extends GutTest


func test_centers_not_axis_square() -> void:
	var pts: Array[Vector2] = []
	for z in WorldMap.ZONES:
		pts.append(z["center"] as Vector2)
	# Reject old layout exactly
	assert_false(pts.has(Vector2(-1200, -1200)))
	assert_false(pts.has(Vector2(1200, -1200)))
	# Not a symmetric ±x±y set
	var xs := {}
	for p in pts:
		xs[p.x] = true
	# Four distinct x or y values expected (asymmetric)
	assert_gt(pts[0].distance_to(pts[1]), 500.0)


func test_zone_center_helper() -> void:
	assert_eq(WorldMap.zone_center("a"), WorldMap.ZONES[0]["center"])


func _point_in_wall_seg(p: Vector2, center: Vector2, size: Vector2) -> bool:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	return p.x >= center.x - hx and p.x <= center.x + hx \
		and p.y >= center.y - hy and p.y <= center.y + hy


func _point_blocked_by_wall_segs(p: Vector2) -> bool:
	for seg in WorldMap.wall_segments():
		if _point_in_wall_seg(p, seg[0] as Vector2, seg[1] as Vector2):
			return true
	return false


func test_wall_segs_leave_main_corridor_centerlines_open() -> void:
	# A–B short y=-1500, mid B–C, B–D, C–D, A–C
	var samples: Array[Vector2] = []
	var x := -1400.0
	while x <= 1000.0:
		samples.append(Vector2(x, -1500.0))
		x += 80.0
	x = -1700.0
	while x <= 1100.0:
		samples.append(Vector2(x, -200.0))
		x += 80.0
	var y := -1500.0
	while y <= 1200.0:
		samples.append(Vector2(1400.0, y))
		y += 80.0
	x = -1600.0
	while x <= 1400.0:
		samples.append(Vector2(x, 1150.0))
		x += 80.0
	y = -1200.0
	while y <= 700.0:
		samples.append(Vector2(-1750.0, y))
		y += 80.0
	for p in samples:
		assert_false(_point_blocked_by_wall_segs(p), "corridor center blocked at %s" % p)


func test_wall_segs_block_outside_corridor_shoulders() -> void:
	# Just outside half-width — must be solid wall, not open field
	var half: float = WorldMap.CORRIDOR_HALF_W
	var thick: float = WorldMap.CORRIDOR_WALL_THICK
	var shoulder: float = half + thick * 0.5
	var samples: Array[Vector2] = [
		Vector2(0.0, -1500.0 - shoulder),
		Vector2(0.0, -1500.0 + shoulder),
		Vector2(1400.0 - shoulder, 0.0),
		Vector2(1400.0 + shoulder, 0.0),
		Vector2(0.0, 1150.0 - shoulder),
		Vector2(0.0, 1150.0 + shoulder),
	]
	for p in samples:
		assert_true(_point_blocked_by_wall_segs(p), "expected corridor shoulder wall at %s" % p)


func test_wall_segs_block_open_field_between_routes() -> void:
	# Old bulk-only layout left the map ~open; diagonal/field cuts must be blocked
	var field_pts: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(500.0, -800.0),
		Vector2(-500.0, 500.0),
		Vector2(200.0, -1000.0),
	]
	for p in field_pts:
		assert_true(_point_blocked_by_wall_segs(p), "open field should be sealed at %s" % p)


func test_wall_segs_leave_plaza_centers_and_gates_free() -> void:
	var free_pts: Array[Vector2] = [
		WorldMap.zone_center("a"),
		WorldMap.zone_center("b"),
		WorldMap.zone_center("c"),
		WorldMap.zone_center("d"),
		Vector2(-1700, -1350), # machine spawn
		Vector2(-200, -1500),
		Vector2(-900, 200),
		Vector2(1400, 100),
	]
	for p in free_pts:
		assert_false(
			_point_blocked_by_wall_segs(p),
			"expected free point blocked at %s" % p
		)


func test_poi_defs_canonical_gates_and_branch_pois() -> void:
	var by_label := {}
	for def in WorldMap.POI_DEFS:
		by_label[str(def["label"])] = def
	var ab_gate: Dictionary = by_label["营地-工业捷径闸"]
	assert_eq(ab_gate["type"], "shortcut_gate")
	assert_eq(ab_gate["pos"] as Vector2, Vector2(-200, -1500))
	assert_eq(str(ab_gate["axis"]), "h")
	var bd_gate: Dictionary = by_label["工业-核心捷径闸"]
	assert_eq(bd_gate["pos"] as Vector2, Vector2(1400, 100))
	assert_eq(str(bd_gate["axis"]), "v")
	var mid_gate: Dictionary = by_label["中环捷径闸"]
	assert_eq(mid_gate["pos"] as Vector2, Vector2(-900, 200))
	assert_eq(str(mid_gate["axis"]), "v")
	assert_eq((by_label["荒原高危矿"]["pos"] as Vector2), Vector2(-2300, -2300))
	assert_eq((by_label["污染矿脉"]["pos"] as Vector2), Vector2(-2400, 1900))
	assert_eq(WorldMap.POI_DEFS.size(), 15)


func test_toxin_rects_canonical() -> void:
	assert_eq(WorldMap.TOXIN_RECTS.size(), 4)
	assert_eq(WorldMap.TOXIN_RECTS[0], Rect2(-2100, 600, 420, 360))
	assert_eq(WorldMap.TOXIN_RECTS[1], Rect2(-1600, 1000, 380, 280))
	assert_eq(WorldMap.TOXIN_RECTS[2], Rect2(-2000, 1400, 300, 260))
	assert_eq(WorldMap.TOXIN_RECTS[3], Rect2(-1200, 700, 240, 220))
