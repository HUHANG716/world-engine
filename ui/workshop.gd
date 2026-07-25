extends Control
## Minimal workshop stub (Task 11). Task 12 expands unlock/upgrade UI.


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)
	var title := Label.new()
	title.text = "车间 WIP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sc := Label.new()
	sc.text = "💠 废料核心：%d" % MetaProgress.scrap_core
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sc)
	var b := Button.new()
	b.text = "开始远征"
	b.pressed.connect(_on_start)
	vbox.add_child(b)


func _on_start() -> void:
	MetaProgress.clear_run_grant_flag()
	RunState.reset()
	RunBuffs.reset()
	MetaProgress.apply_to_run()
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")
