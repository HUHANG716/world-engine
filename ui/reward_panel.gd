extends CanvasLayer

signal choice_made(id: StringName)

var _buttons: Array[Button] = []
var _title: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("reward_panel")
	visible = false
	_title = $Center/Panel/Margin/VBox/Title
	_buttons = [
		$Center/Panel/Margin/VBox/Choices/Btn0 as Button,
		$Center/Panel/Margin/VBox/Choices/Btn1 as Button,
		$Center/Panel/Margin/VBox/Choices/Btn2 as Button,
	]
	for i in _buttons.size():
		var btn := _buttons[i]
		btn.pressed.connect(_on_btn.bind(i))
		btn.visible = false


func show_actions(title_text: String, hint_text: String, actions: Array[Dictionary]) -> void:
	visible = true
	_title.text = title_text
	var hint := get_node_or_null("Center/Panel/Margin/VBox/Hint") as Label
	if hint:
		hint.text = hint_text
	for i in _buttons.size():
		var button := _buttons[i]
		if i < actions.size():
			var action: Dictionary = actions[i]
			button.text = str(action["label"])
			button.set_meta("choice_id", StringName(action["id"]))
			button.visible = true
			button.disabled = false
		else:
			button.set_meta("choice_id", &"")
			button.visible = false


func show_buff_choices(defs: Array[BuffDef]) -> void:
	var actions: Array[Dictionary] = []
	for def in defs:
		var rare_names: Array[String] = ["普通", "稀有", "史诗"]
		var rare := rare_names[clampi(int(def.rarity), 0, 2)]
		var icon := def.emoji if def.emoji != "" else "✨"
		actions.append({
			"id": def.id,
			"label": "%s %s（%s）\n%s" % [icon, def.display_name, rare, def.description],
		})
	show_actions("战后协议 · 选择一项强化", "选择一项战斗强化（立即生效）", actions)


func hide_panel() -> void:
	visible = false
	for button in _buttons:
		button.visible = false
		button.set_meta("choice_id", &"")


func _on_btn(index: int) -> void:
	if index < 0 or index >= _buttons.size():
		return
	var id: StringName = _buttons[index].get_meta("choice_id", &"") as StringName
	if id != &"":
		choice_made.emit(id)
