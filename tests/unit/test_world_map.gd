extends GutTest


func test_world_map_in_group() -> void:
	var wm: Node = preload("res://scenes/run/world_map.tscn").instantiate()
	add_child_autofree(wm)
	await get_tree().process_frame
	assert_true(wm.is_in_group("world_map"))


func test_world_map_has_four_beacons() -> void:
	var wm: Node = preload("res://scenes/run/world_map.tscn").instantiate()
	add_child_autofree(wm)
	await get_tree().process_frame
	var beacons := wm.get_tree().get_nodes_in_group("beacons")
	assert_eq(beacons.size(), 4)
	var ids: Array[String] = []
	for n in beacons:
		ids.append((n as Beacon).id)
	ids.sort()
	assert_eq(ids, ["a", "b", "c", "d"])


func test_beacons_at_zone_centers() -> void:
	var wm: Node = preload("res://scenes/run/world_map.tscn").instantiate()
	add_child_autofree(wm)
	await get_tree().process_frame
	var expected := {
		"a": Vector2(-1200, -1200),
		"b": Vector2(1200, -1200),
		"c": Vector2(-1200, 1200),
		"d": Vector2(1200, 1200),
	}
	for n in wm.get_tree().get_nodes_in_group("beacons"):
		var b := n as Beacon
		var pos: Vector2 = expected[b.id]
		assert_almost_eq(b.global_position.x, pos.x, 1.0)
		assert_almost_eq(b.global_position.y, pos.y, 1.0)


func test_wrecks_per_zone_near_centers() -> void:
	var wm: Node = preload("res://scenes/run/world_map.tscn").instantiate()
	add_child_autofree(wm)
	await get_tree().process_frame
	var wrecks := wm.get_tree().get_nodes_in_group("metal_wrecks")
	assert_gte(wrecks.size(), 18)
	assert_lte(wrecks.size(), 45)
	var centers := [
		Vector2(-1200, -1200),
		Vector2(1200, -1200),
		Vector2(-1200, 1200),
		Vector2(1200, 1200),
	]
	# Zone-table wrecks only (name MetalWreck*); POI rich-mine wrecks may sit far out.
	for n in wrecks:
		var w := n as Node2D
		if not str(w.name).begins_with("MetalWreck"):
			continue
		var near := false
		for c in centers:
			if w.global_position.distance_to(c) < 1200.0 and w.global_position.distance_to(c) > 40.0:
				near = true
				break
		assert_true(near, "zone wreck should be near a zone center but not on beacon")


func test_world_map_has_pois_and_toxin() -> void:
	var wm: WorldMap = preload("res://scenes/run/world_map.tscn").instantiate() as WorldMap
	add_child_autofree(wm)
	await get_tree().process_frame
	var pois := wm.get_tree().get_nodes_in_group("map_pois")
	assert_gte(pois.size(), 12)
	assert_gte(wm.get_toxin_rects().size(), 4)
	var elites := 0
	for p in pois:
		if str(p.get("poi_type")) == "elite_cache":
			elites += 1
	assert_eq(elites, 4)


func test_world_map_has_zone_dividers() -> void:
	var wm: WorldMap = preload("res://scenes/run/world_map.tscn").instantiate() as WorldMap
	add_child_autofree(wm)
	await get_tree().process_frame
	var divs := 0
	for c in wm.get_children():
		var n := str(c.name)
		if n.begins_with("DivV_") or n.begins_with("DivH_"):
			divs += 1
	# 3 borders × 2 segments each
	assert_eq(divs, 6)


func test_run_includes_world_map_before_machine() -> void:
	var run: Node = preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	assert_true(run.has_node("WorldMap"))
	assert_true(run.has_node("Machine"))
	var w_idx := run.get_node("WorldMap").get_index()
	var m_idx := run.get_node("Machine").get_index()
	assert_lt(w_idx, m_idx)
	var machine: Node2D = run.get_node("Machine") as Node2D
	assert_lt(machine.position.distance_to(Vector2(-1200, -1050)), 100.0)
