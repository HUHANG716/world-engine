extends CanvasLayer

var selected_id: StringName = &""
var _defs: Dictionary = {}  # StringName -> ModuleDef
var _detail: Label

const MODULE_PATHS := [
	"res://data/modules/solar.tres",
	"res://data/modules/generator.tres",
	"res://data/modules/battery.tres",
	"res://data/modules/scrap_arm.tres",
	"res://data/modules/purifier.tres",
	"res://data/modules/gun_turret.tres",
	"res://data/modules/leg.tres",
	"res://data/modules/core.tres",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("build_panel")
	visible = false
	_detail = $Panel/Margin/VBox/Detail
	_populate_buttons()


func _populate_buttons() -> void:
	var box: VBoxContainer = $Panel/Margin/VBox
	for child in box.get_children():
		if child is Button:
			child.queue_free()
	_defs.clear()
	for path in MODULE_PATHS:
		var def: ModuleDef = load(path)
		if def == null or def.is_core:
			continue
		_defs[def.id] = def
		var btn := Button.new()
		var icon := def.emoji if def.emoji != "" else "📦"
		btn.text = "%s %s · 🔩%d" % [icon, def.display_name, def.metal_cost]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.tooltip_text = def.description
		var id := def.id
		btn.pressed.connect(func() -> void: select_module(id))
		# Insert before Detail label so detail stays at bottom
		var detail_i := _detail.get_index() if _detail else box.get_child_count()
		box.add_child(btn)
		box.move_child(btn, detail_i)
		if selected_id == &"":
			select_module(def.id)
	_refresh_detail()


func select_module(id: StringName) -> void:
	selected_id = id
	_refresh_detail()


func _refresh_detail() -> void:
	if _detail == null:
		return
	if not _defs.has(selected_id):
		_detail.text = "选择模块查看作用"
		return
	var def: ModuleDef = _defs[selected_id]
	var icon := def.emoji if def.emoji != "" else "📦"
	var lines: PackedStringArray = [
		"%s %s" % [icon, def.display_name],
		"🔩 造价 %d" % def.metal_cost,
		def.description if def.description != "" else "（无说明）",
	]
	if def.energy_produce > 0.0:
		lines.append("⚡ 产电 +%.0f/秒" % def.energy_produce)
	if def.energy_consume > 0.0:
		lines.append("⚡ 耗电 %.1f/秒" % def.energy_consume)
	if def.energy_cap_bonus > 0.0:
		lines.append("🔋 储能 +%.0f" % def.energy_cap_bonus)
	if def.is_turret:
		lines.append("🔫 伤害 %.0f · 射程 %.0f" % [def.turret_damage, def.turret_range])
	if def.is_leg:
		lines.append("🏃 移速 +%.0f / 条" % Balance.SPEED_PER_LEG)
		lines.append("（基础 %.0f，当前见左上角）" % Balance.BASE_MOVE_SPEED)
	_detail.text = "\n".join(lines)
