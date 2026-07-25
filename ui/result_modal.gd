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
	title_label.text = "🌍 世界已修复" if won else "💥 核心损毁"
	var mins := int(RunState.elapsed) / 60
	var secs := int(RunState.elapsed) % 60
	stats_label.text = "⏱ 用时 %02d:%02d\n🔧 建造模块 %d\n🔩 消耗金属 %d\n🌍 核心耐久 %.0f" % [
		mins,
		secs,
		RunState.modules_built,
		RunState.metal_spent,
		RunState.core_hp,
	]
	var gained := MetaProgress.grant_run_scrap(RunState.completed_beacons, won)
	stats_label.text += "\n💠 废料核心 +%d（总 %d）" % [gained, MetaProgress.scrap_core]
	if restart_button:
		restart_button.text = "进入车间"


func _on_restart() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/workshop.tscn")
