extends GutTest

func test_flush_buffer_converts_whole_units() -> void:
	var metal_out := {"n": 0}
	var left := HarvestSystem.flush_buffer(2.7, func(n: int): metal_out.n += n)
	assert_almost_eq(left, 0.7, 0.01)
	assert_eq(metal_out.n, 2)


func test_flush_buffer_under_one_no_metal() -> void:
	var metal_out := {"n": 0}
	var left := HarvestSystem.flush_buffer(0.4, func(n: int): metal_out.n += n)
	assert_almost_eq(left, 0.4, 0.01)
	assert_eq(metal_out.n, 0)
