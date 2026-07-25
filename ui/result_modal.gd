extends CanvasLayer

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/Margin/VBox/Title
@onready var stats_label: Label = $Center/Panel/Margin/VBox/Stats
@onready var restart_button: Button = $Center/Panel/Margin/VBox/Restart


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if panel:
		panel.visible = false
	RunState.run_ended.connect(_on_run_ended)
	if restart_button:
		restart_button.pressed.connect(_on_restart)


func _on_run_ended(won: bool) -> void:
	get_tree().paused = true
	visible = true
	if panel:
		panel.visible = true
	title_label.text = "WORLD RESTORED" if won else "CORE DESTROYED"
	var mins := int(RunState.elapsed) / 60
	var secs := int(RunState.elapsed) % 60
	stats_label.text = "Time: %02d:%02d\nModules built: %d\nMetal spent: %d\nCore HP: %.0f" % [
		mins,
		secs,
		RunState.modules_built,
		RunState.metal_spent,
		RunState.core_hp,
	]


func _on_restart() -> void:
	get_tree().paused = false
	RunState.reset()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
