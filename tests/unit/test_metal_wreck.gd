extends GutTest

func test_harvest_reduces_remaining_and_returns_took() -> void:
	var wreck := MetalWreck.new()
	add_child_autofree(wreck)
	wreck.remaining = 40.0
	var took := wreck.harvest(10.0)
	assert_almost_eq(took, 10.0, 0.01)
	assert_almost_eq(wreck.remaining, 30.0, 0.01)


func test_harvest_clamps_to_remaining() -> void:
	var wreck := MetalWreck.new()
	add_child_autofree(wreck)
	wreck.remaining = 5.0
	var took := wreck.harvest(20.0)
	assert_almost_eq(took, 5.0, 0.01)
	assert_almost_eq(wreck.remaining, 0.0, 0.01)


func test_harvest_to_zero_queues_free() -> void:
	var wreck := MetalWreck.new()
	add_child_autofree(wreck)
	wreck.remaining = 3.0
	wreck.harvest(3.0)
	assert_true(wreck.is_queued_for_deletion())


func test_metal_wreck_in_group() -> void:
	var wreck := MetalWreck.new()
	add_child_autofree(wreck)
	await get_tree().process_frame
	assert_true(wreck.is_in_group("metal_wrecks"))
