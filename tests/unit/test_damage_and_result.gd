extends GutTest

var machine: Machine
var modal: CanvasLayer


func before_each() -> void:
	RunState.reset()
	get_tree().paused = false
	machine = preload("res://scenes/run/machine.tscn").instantiate()
	add_child_autofree(machine)
	modal = preload("res://ui/result_modal.tscn").instantiate()
	add_child_autofree(modal)
	await get_tree().process_frame


func after_each() -> void:
	get_tree().paused = false
	RunState.reset()


func test_damage_to_module_destroys_at_zero_hp() -> void:
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", true))
	var view: ModuleView = machine.modules[Vector2i(0, 1)]
	machine.apply_damage_to_cell(Vector2i(0, 1), view.hp)
	assert_false(machine.modules.has(Vector2i(0, 1)))
	assert_false(machine.grid.has_cell(Vector2i(0, 1)))
	assert_false(RunState.run_over)


func test_core_damage_ends_run_on_death() -> void:
	watch_signals(RunState)
	machine.apply_damage_to_cell(Vector2i.ZERO, RunState.core_hp_max)
	assert_eq(RunState.core_hp, 0.0)
	assert_true(RunState.run_over)
	assert_signal_emitted(RunState, "run_ended")


func test_core_damage_clamps_and_does_not_double_end() -> void:
	machine.apply_damage_to_cell(Vector2i.ZERO, 50.0)
	assert_almost_eq(RunState.core_hp, 50.0, 0.01)
	assert_false(RunState.run_over)
	machine.apply_damage_to_cell(Vector2i.ZERO, 999.0)
	assert_eq(RunState.core_hp, 0.0)
	assert_true(RunState.run_over)
	RunState.end_run(true)
	assert_true(RunState.run_over)


func test_result_modal_shows_on_lose() -> void:
	assert_false(modal.visible)
	RunState.elapsed = 125.0
	RunState.modules_built = 3
	RunState.metal_spent = 40
	RunState.end_run(false)
	await get_tree().process_frame
	assert_true(modal.visible)
	assert_true(get_tree().paused)
	var title: Label = modal.get_node("Center/Panel/Margin/VBox/Title")
	var stats: Label = modal.get_node("Center/Panel/Margin/VBox/Stats")
	assert_eq(title.text, "CORE DESTROYED")
	assert_string_contains(stats.text, "02:05")
	assert_string_contains(stats.text, "Modules built: 3")
	assert_string_contains(stats.text, "Metal spent: 40")


func test_result_modal_shows_on_win() -> void:
	RunState.end_run(true)
	await get_tree().process_frame
	assert_true(modal.visible)
	assert_true(get_tree().paused)
	var title: Label = modal.get_node("Center/Panel/Margin/VBox/Title")
	assert_eq(title.text, "WORLD RESTORED")
