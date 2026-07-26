extends GutTest


func test_beacon_in_beacons_group() -> void:
	var b := Beacon.new()
	add_child_autofree(b)
	await get_tree().process_frame
	assert_true(b.is_in_group("beacons"))


func test_beacon_exports_and_visual() -> void:
	var b := Beacon.new()
	b.id = "a"
	b.display_name = "荒原信标"
	b.emoji = "📡"
	add_child_autofree(b)
	await get_tree().process_frame
	assert_eq(b.id, "a")
	assert_eq(b.display_name, "荒原信标")
	assert_gt(b.get_child_count(), 0)
	assert_not_null(b.get_node_or_null("CollisionShape2D") or _find_collision(b))


func test_beacon_visual_state_locked_dim() -> void:
	var b := Beacon.new()
	add_child_autofree(b)
	await get_tree().process_frame
	b.set_visual_state(BeaconLogic.State.LOCKED)
	assert_almost_eq(b.modulate.r, 0.4, 0.05)
	b.set_visual_state(BeaconLogic.State.ACTIVE)
	assert_almost_eq(b.modulate.r, 1.0, 0.05)
	b.set_visual_state(BeaconLogic.State.DONE)
	assert_gt(b.modulate.b, 0.85)  # cyan complete


func _find_collision(n: Node) -> CollisionShape2D:
	for c in n.get_children():
		if c is CollisionShape2D:
			return c as CollisionShape2D
	return null
