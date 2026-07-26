extends GutTest


func test_inactive_expedition_purchases_are_hidden() -> void:
	var workshop := preload("res://ui/workshop.tscn").instantiate()
	add_child_autofree(workshop)
	assert_false(workshop._upgrade_buttons.has("meta_sc_gain"))
	assert_false(workshop._unlock_buttons.has("unlock_qol_wreck_ping"))
