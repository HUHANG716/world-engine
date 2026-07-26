extends GutTest

func test_wasteland_has_eight_wrecks_and_one_repair_point() -> void:
	var wasteland: Node = preload("res://scenes/run/wasteland.tscn").instantiate()
	add_child_autofree(wasteland)
	await get_tree().process_frame
	assert_eq(wasteland.get_tree().get_nodes_in_group("metal_wrecks").size(), 8)
	assert_eq(wasteland.get_tree().get_nodes_in_group("repair_point").size(), 1)


func test_repair_point_near_center_north() -> void:
	var wasteland: Node = preload("res://scenes/run/wasteland.tscn").instantiate()
	add_child_autofree(wasteland)
	await get_tree().process_frame
	var rp: Node2D = wasteland.get_tree().get_first_node_in_group("repair_point") as Node2D
	assert_not_null(rp)
	assert_lt(absf(rp.global_position.x), 100.0)
	assert_lt(rp.global_position.y, -200.0)


func test_wrecks_not_on_origin() -> void:
	var wasteland: Node = preload("res://scenes/run/wasteland.tscn").instantiate()
	add_child_autofree(wasteland)
	await get_tree().process_frame
	for n in wasteland.get_tree().get_nodes_in_group("metal_wrecks"):
		var w := n as Node2D
		assert_gt(w.global_position.length(), 50.0)


func test_run_includes_world_map_before_machine() -> void:
	var run: Node = preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	assert_true(run.has_node("WorldMap"))
	assert_true(run.has_node("Machine"))
	var w_idx := run.get_node("WorldMap").get_index()
	var m_idx := run.get_node("Machine").get_index()
	assert_lt(w_idx, m_idx)


func test_prepare_room_toggles_repair_target() -> void:
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	add_child_autofree(room)
	await get_tree().process_frame
	room.prepare_room(&"purge")
	assert_false(room.get_repair_target().visible)
	room.prepare_room(&"repair")
	assert_true(room.get_repair_target().visible)


func test_room_is_registered_for_expedition_lookup() -> void:
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	add_child_autofree(room)
	await get_tree().process_frame
	assert_true(room.is_in_group("expedition_room"))
