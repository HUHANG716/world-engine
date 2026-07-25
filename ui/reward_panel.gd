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


func show_choices(defs: Array[ModuleDef]) -> void:
	visible = true
	if _title:
		_title.text = "🎁 选择强化模块"
	for i in _buttons.size():
		var btn := _buttons[i]
		if i < defs.size() and defs[i] != null:
			var def: ModuleDef = defs[i]
			var icon := def.emoji if def.emoji != "" else "📦"
			btn.text = "%s %s\n🔩%d · ❤️%.0f" % [icon, def.display_name, def.metal_cost, def.max_hp]
			btn.set_meta("module_id", def.id)
			btn.visible = true
			btn.disabled = false
		else:
			btn.visible = false
			btn.set_meta("module_id", &"")


func hide_panel() -> void:
	visible = false
	for btn in _buttons:
		btn.visible = false


func _on_btn(index: int) -> void:
	if index < 0 or index >= _buttons.size():
		return
	var btn := _buttons[index]
	if not btn.has_meta("module_id"):
		return
	var id: StringName = btn.get_meta("module_id") as StringName
	if id == &"":
		return
	choice_made.emit(id)
	var reward := get_tree().get_first_node_in_group("reward_system")
	if reward and reward.has_method("choose"):
		reward.choose(id)
