extends CanvasLayer

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/Margin/VBox/Title
@onready var stats_label: Label = $Center/Panel/Margin/VBox/Stats
@onready var restart_button: Button = $Center/Panel/Margin/VBox/Restart


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	panel.visible = false
	RunState.expedition_ended.connect(_on_expedition_ended)
	restart_button.pressed.connect(_on_restart)


func _on_expedition_ended(outcome: int) -> void:
	get_tree().paused = true
	visible = true
	panel.visible = true
	match outcome:
		RunState.Outcome.VICTORY:
			title_label.text = "🏁 远征完成"
		RunState.Outcome.RETREATED:
			title_label.text = "🏠 安全撤离"
		_:
			title_label.text = "💥 核心损毁"
	var mins := int(RunState.elapsed) / 60
	var secs := int(RunState.elapsed) % 60
	stats_label.text = "⏱ 用时 %02d:%02d\n🔧 建造模块 %d\n💠 已保险 %d\n💠 本段损失 %d\n🌍 核心耐久 %.0f" % [
		mins,
		secs,
		RunState.modules_built,
		RunState.insured_scrap_core,
		RunState.lost_scrap_core,
		RunState.core_hp,
	]
	restart_button.text = "返回家园"


func _on_restart() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/workshop.tscn")
