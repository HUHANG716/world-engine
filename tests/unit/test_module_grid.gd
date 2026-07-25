extends GutTest

var grid: ModuleGrid

func before_each() -> void:
	grid = ModuleGrid.new()

func test_place_core_at_origin() -> void:
	assert_true(grid.can_place(Vector2i.ZERO, true))
	assert_true(grid.place(Vector2i.ZERO, &"core"))
	assert_eq(grid.get_id(Vector2i.ZERO), &"core")

func test_second_module_requires_adjacency() -> void:
	grid.place(Vector2i.ZERO, &"core")
	assert_false(grid.can_place(Vector2i(2, 0), false))
	assert_true(grid.can_place(Vector2i(1, 0), false))

func test_cannot_overlap() -> void:
	grid.place(Vector2i.ZERO, &"core")
	assert_false(grid.can_place(Vector2i.ZERO, false))

func test_remove_returns_id() -> void:
	grid.place(Vector2i.ZERO, &"core")
	grid.place(Vector2i(1, 0), &"leg")
	var removed = grid.remove(Vector2i(1, 0))
	assert_eq(removed, &"leg")
	assert_false(grid.has_cell(Vector2i(1, 0)))

func test_cannot_remove_core() -> void:
	grid.place(Vector2i.ZERO, &"core")
	assert_eq(grid.remove(Vector2i.ZERO), &"")

func test_leg_count() -> void:
	grid.place(Vector2i.ZERO, &"core")
	grid.place(Vector2i(1, 0), &"leg")
	grid.place(Vector2i(0, 1), &"leg")
	assert_eq(grid.count_id(&"leg"), 2)
