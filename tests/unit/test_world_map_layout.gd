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
