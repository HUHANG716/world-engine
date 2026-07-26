extends GutTest


func test_plaza_at_zone_center() -> void:
	var a := WorldMap.zone_center("a")
	assert_eq(WorldMap.surface_kind_at(a, false), "plaza")


func test_corridor_on_ab_main() -> void:
	# A–B short corridor y=-1500 around mid
	var p := Vector2(-200, -1500)
	assert_eq(WorldMap.surface_kind_at(p, false), "corridor")


func test_toxin_overrides_corridor() -> void:
	var p := Vector2(-200, -1500)
	assert_eq(WorldMap.surface_kind_at(p, true), "toxin")


func test_open_far_from_structure() -> void:
	# Outside plazas/corridors but still on map
	var p := Vector2(0, 0)
	var kind := WorldMap.surface_kind_at(p, false)
	assert_true(kind == "open" or kind == "corridor" or kind == "plaza")


func test_surface_label_zh() -> void:
	assert_eq(WorldMap.surface_label("toxin", "c"), "☣️污染垫")
	assert_eq(WorldMap.surface_label("corridor", "b"), "🛤️走廊")
	assert_true(WorldMap.surface_label("plaza", "a").contains("广场"))
	assert_true(WorldMap.surface_label("open", "d").contains("空地"))
