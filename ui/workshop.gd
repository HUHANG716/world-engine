extends Control
## Workshop hub: meta upgrades, tech unlocks, start expedition.

const UPGRADE_DEFS: Array = [
	{"id": "meta_start_metal", "label": "开局金属 +5"},
	{"id": "meta_core_hp", "label": "核心生命 +8"},
	{"id": "meta_move", "label": "移速 +3%"},
]

## Chinese labels for MetaProgress.UNLOCK_COSTS keys (workshop iterates costs dynamically).
const UNLOCK_LABELS := {
	"unlock_buff_kinetic": "协议：动能回收",
	"unlock_buff_sentinel": "协议：哨兵矩阵",
	"unlock_buff_overclock": "协议：过载核心",
	"unlock_buff_last_stand": "协议：绝地护核",
	"unlock_buff_scavenger": "协议：拾荒契约",
	"unlock_qol_wreck_ping": "情报：废墟标记",
	"unlock_module_scatter": "蓝图：散射炮",
	"unlock_module_nano": "蓝图：纳米净化器",
	"unlock_module_rail": "蓝图：轨道炮",
	"unlock_module_mega_battery": "蓝图：超导电池",
}

var _sc_label: Label
var _chassis_box: VBoxContainer
var _upgrade_buttons: Dictionary = {}  # id -> Button
var _unlock_buttons: Dictionary = {}  # id -> Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme_res := load("res://ui/game_theme.tres")
	if theme_res:
		theme = theme_res
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.09, 0.12, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var start_btn := Button.new()
	start_btn.text = "开始远征"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0, 52)
	start_btn.add_theme_font_size_override("font_size", 22)
	start_btn.pressed.connect(_on_start)
	root.add_child(start_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = "家园工坊"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vbox.add_child(title)

	_sc_label = Label.new()
	_sc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sc_label.add_theme_font_size_override("font_size", 20)
	vbox.add_child(_sc_label)

	var ch_header := Label.new()
	ch_header.text = "基础机体"
	ch_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(ch_header)
	_chassis_box = VBoxContainer.new()
	_chassis_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chassis_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_chassis_box)

	var sc_help := Label.new()
	sc_help.text = "💠 Scrap Core（废料核心）= 跨局货币。每段撤离点会保险并结算家园一天（食物与健康）。\n当前区段未保险的货物会在失败时丢失；局内金属 🔩 不会带回车间。"
	sc_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sc_help.add_theme_font_size_override("font_size", 13)
	sc_help.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	sc_help.custom_minimum_size = Vector2(480, 0)
	vbox.add_child(sc_help)

	var spacer1 := Control.new()
	spacer1.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer1)

	# --- 机体校准 ---
	var cal_header := Label.new()
	cal_header.text = "机体校准"
	cal_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(cal_header)

	for def in UPGRADE_DEFS:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		var uid: String = def["id"]
		btn.pressed.connect(_on_buy_upgrade.bind(uid))
		_upgrade_buttons[uid] = btn
		vbox.add_child(btn)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer2)

	# --- 科技解锁 ---
	var tech_header := Label.new()
	tech_header.text = "科技解锁"
	tech_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(tech_header)

	for uid in MetaProgress.UNLOCK_COSTS.keys():
		if str(uid) == "unlock_qol_wreck_ping":
			continue
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		var id_str: String = str(uid)
		btn.pressed.connect(_on_buy_unlock.bind(id_str))
		_unlock_buttons[id_str] = btn
		vbox.add_child(btn)



func _refresh() -> void:
	_sc_label.text = "第 %d 天 · 人口 %d（健%d/饿%d/病%d）· 🍞%d · 💊%d · 床%d · 💠%d" % [
		MetaProgress.home_day,
		MetaProgress.population(),
		MetaProgress.healthy_count,
		MetaProgress.hungry_count,
		MetaProgress.sick_count,
		MetaProgress.food,
		MetaProgress.medicine,
		MetaProgress.housing_cap,
		MetaProgress.scrap_core,
	]
	_refresh_chassis()

	for def in UPGRADE_DEFS:
		var id: String = def["id"]
		var btn: Button = _upgrade_buttons[id]
		var lvl := int(MetaProgress.upgrade_levels.get(id, 0))
		var mx := MetaLogic.upgrade_max(StringName(id))
		if lvl >= mx:
			btn.text = "%s  [%d/%d]  已满级" % [def["label"], lvl, mx]
			btn.disabled = true
		else:
			var cost := MetaLogic.upgrade_cost(StringName(id), lvl)
			btn.text = "%s  [%d/%d]  下一级 %d SC" % [def["label"], lvl, mx, cost]
			btn.disabled = MetaProgress.scrap_core < cost

	for uid in MetaProgress.UNLOCK_COSTS.keys():
		if str(uid) == "unlock_qol_wreck_ping":
			continue
		var id: String = str(uid)
		var btn: Button = _unlock_buttons[id]
		var cost: int = int(MetaProgress.UNLOCK_COSTS[id])
		var label: String = str(UNLOCK_LABELS.get(id, id))
		if MetaProgress.is_unlocked(StringName(id)):
			btn.text = "%s  已解锁" % label
			btn.disabled = true
		else:
			btn.text = "%s  (%d SC)" % [label, cost]
			btn.disabled = MetaProgress.scrap_core < cost


func _refresh_chassis() -> void:
	if _chassis_box == null:
		return
	for c in _chassis_box.get_children():
		c.queue_free()
	MetaProgress.ensure_base_chassis()
	for e in MetaProgress.base_chassis:
		var id := str(e["id"])
		var cx := int(e["cell"][0])
		var cy := int(e["cell"][1])
		var destroyed := bool(e["destroyed"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		if destroyed:
			var cost := ChassisLogic.repair_cost(StringName(id))
			btn.text = "修理 %s (%d,%d) · %d SC" % [id, cx, cy, cost]
			btn.disabled = MetaProgress.scrap_core < cost
			btn.pressed.connect(_on_repair_chassis.bind(cx, cy))
		else:
			btn.text = "完好 · %s (%d,%d)" % [id, cx, cy]
			btn.disabled = true
		_chassis_box.add_child(btn)


func _on_repair_chassis(cx: int, cy: int) -> void:
	if MetaProgress.try_repair_base_module(cx, cy):
		_refresh()


func _on_buy_upgrade(id: String) -> void:
	if MetaProgress.try_buy_upgrade(StringName(id)):
		_refresh()


func _on_buy_unlock(id: String) -> void:
	if MetaProgress.try_buy_unlock(StringName(id)):
		_refresh()


func _on_start() -> void:
	MetaProgress.clear_run_grant_flag()
	RunState.reset()
	RunBuffs.reset()
	MetaProgress.apply_to_run()
	RunState.begin_expedition(randi())
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")
