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
var _facility_box: VBoxContainer
var _jobs_box: VBoxContainer
var _chassis_box: VBoxContainer
var _craft_box: VBoxContainer
var _specialist_box: VBoxContainer
var _start_btn: Button
var _rescue_btn: Button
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

	_start_btn = Button.new()
	_start_btn.text = "开始远征"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size = Vector2(0, 52)
	_start_btn.add_theme_font_size_override("font_size", 22)
	_start_btn.pressed.connect(_on_start)
	root.add_child(_start_btn)

	_rescue_btn = Button.new()
	_rescue_btn.text = "紧急救援远征"
	_rescue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rescue_btn.custom_minimum_size = Vector2(0, 44)
	_rescue_btn.add_theme_font_size_override("font_size", 18)
	_rescue_btn.pressed.connect(_on_rescue)
	root.add_child(_rescue_btn)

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

	var sp_header := Label.new()
	sp_header.text = "专家"
	sp_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(sp_header)
	_specialist_box = VBoxContainer.new()
	_specialist_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_specialist_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_specialist_box)

	var fac_header := Label.new()
	fac_header.text = "设施"
	fac_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(fac_header)
	_facility_box = VBoxContainer.new()
	_facility_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_facility_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_facility_box)

	var jobs_header := Label.new()
	jobs_header.text = "岗位（仅健康人口）"
	jobs_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(jobs_header)
	_jobs_box = VBoxContainer.new()
	_jobs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jobs_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_jobs_box)

	var ch_header := Label.new()
	ch_header.text = "基础机体"
	ch_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(ch_header)
	_chassis_box = VBoxContainer.new()
	_chassis_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chassis_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_chassis_box)

	var craft_header := Label.new()
	craft_header.text = "制造（需工程岗≥1）"
	craft_header.add_theme_font_size_override("font_size", 18)
	vbox.add_child(craft_header)
	_craft_box = VBoxContainer.new()
	_craft_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_craft_box)

	var sc_help := Label.new()
	sc_help.text = "💠 用于升级设施、制造/修理基础模块。完成远征区段会按设施与岗位结算家园一天。\n岗位总数不超过健康人口；制造立刻写入基础机体。"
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
	MetaProgress.sync_housing_from_facilities()
	var inputs := FacilityLogic.day_inputs(
		MetaProgress.dorm_level, MetaProgress.greenhouse_level,
		MetaProgress.workshop_level, MetaProgress.clinic_level,
		MetaProgress.jobs_food, MetaProgress.jobs_eng, MetaProgress.jobs_med,
		MetaProgress.healthy_count
	)
	_sc_label.text = "第 %d 天 · 人口 %d（健%d/饿%d/病%d）· 🍞%d · 💊%d · 床%d · 产🍞%d · 💠%d" % [
		MetaProgress.home_day,
		MetaProgress.population(),
		MetaProgress.healthy_count,
		MetaProgress.hungry_count,
		MetaProgress.sick_count,
		MetaProgress.food,
		MetaProgress.medicine,
		MetaProgress.housing_cap,
		int(inputs["food_prod"]),
		MetaProgress.scrap_core,
	]
	_rescue_btn.visible = MetaProgress.population() == 0
	_start_btn.visible = MetaProgress.population() > 0
	_refresh_specialists()
	_refresh_facilities()
	_refresh_jobs()
	_refresh_chassis()
	_refresh_craft()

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


func _refresh_specialists() -> void:
	if _specialist_box == null:
		return
	for c in _specialist_box.get_children():
		c.queue_free()
	MetaProgress.ensure_specialists()
	for id in SpecialistLogic.IDS:
		var lab := Label.new()
		var alive := SpecialistLogic.is_alive(MetaProgress.specialists, id)
		var name_s := str(SpecialistLogic.DISPLAY.get(id, str(id)))
		lab.text = "%s · %s" % [name_s, "在岗" if alive else "已故"]
		_specialist_box.add_child(lab)


func _refresh_facilities() -> void:
	if _facility_box == null:
		return
	for c in _facility_box.get_children():
		c.queue_free()
	var rows: Array = [
		{"id": &"dorm", "name": "宿舍", "lv": MetaProgress.dorm_level},
		{"id": &"greenhouse", "name": "温室", "lv": MetaProgress.greenhouse_level},
		{"id": &"workshop", "name": "工坊", "lv": MetaProgress.workshop_level},
		{"id": &"clinic", "name": "诊所", "lv": MetaProgress.clinic_level},
	]
	for row in rows:
		var lv: int = int(row["lv"])
		var cost := FacilityLogic.upgrade_cost(lv)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		if cost < 0:
			btn.text = "%s  Lv%d  已满级" % [row["name"], lv]
			btn.disabled = true
		else:
			btn.text = "%s  Lv%d → %d  · %d SC" % [row["name"], lv, lv + 1, cost]
			btn.disabled = MetaProgress.scrap_core < cost
			btn.pressed.connect(_on_upgrade_facility.bind(str(row["id"])))
		_facility_box.add_child(btn)


func _refresh_jobs() -> void:
	if _jobs_box == null:
		return
	for c in _jobs_box.get_children():
		c.queue_free()
	var free_w := maxi(0, MetaProgress.healthy_count - MetaProgress.jobs_food - MetaProgress.jobs_eng - MetaProgress.jobs_med)
	var info := Label.new()
	info.text = "可分配健康劳动力：%d" % free_w
	_jobs_box.add_child(info)
	_add_job_row("食物岗", &"food", MetaProgress.jobs_food, FacilityLogic.food_job_cap(MetaProgress.greenhouse_level))
	_add_job_row("工程岗", &"eng", MetaProgress.jobs_eng, FacilityLogic.workshop_eng_cap(MetaProgress.workshop_level))
	_add_job_row("医疗岗", &"med", MetaProgress.jobs_med, FacilityLogic.med_job_cap(MetaProgress.clinic_level))


func _add_job_row(label: String, kind: StringName, value: int, cap: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lab := Label.new()
	lab.text = "%s  %d/%d" % [label, value, cap]
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lab)
	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(40, 32)
	minus.disabled = value <= 0
	minus.pressed.connect(_on_job_delta.bind(kind, -1))
	row.add_child(minus)
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(40, 32)
	plus.pressed.connect(_on_job_delta.bind(kind, 1))
	row.add_child(plus)
	_jobs_box.add_child(row)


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


func _refresh_craft() -> void:
	if _craft_box == null:
		return
	for c in _craft_box.get_children():
		c.queue_free()
	for id in FacilityLogic.CRAFT_IDS:
		if not ModuleCatalog.is_buildable(id):
			continue
		var cost := FacilityLogic.craft_cost_for_id(id, MetaProgress.workshop_level, MetaProgress.specialists)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.text = "制造 %s · %d SC" % [str(id), cost]
		btn.disabled = MetaProgress.jobs_eng < 1 or MetaProgress.scrap_core < cost
		btn.pressed.connect(_on_craft.bind(str(id)))
		_craft_box.add_child(btn)


func _on_upgrade_facility(id: String) -> void:
	if MetaProgress.try_upgrade_facility(StringName(id)):
		_refresh()


func _on_job_delta(kind: StringName, delta: int) -> void:
	var cur := 0
	match str(kind):
		"food":
			cur = MetaProgress.jobs_food
		"eng":
			cur = MetaProgress.jobs_eng
		"med":
			cur = MetaProgress.jobs_med
	MetaProgress.set_job(kind, cur + delta)
	_refresh()


func _on_craft(id: String) -> void:
	if MetaProgress.try_craft_base_module(StringName(id)):
		_refresh()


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
	RunState.begin_expedition(randi(), false)
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")


func _on_rescue() -> void:
	if MetaProgress.population() != 0:
		return
	MetaProgress.clear_run_grant_flag()
	RunState.reset()
	RunBuffs.reset()
	MetaProgress.apply_to_run()
	RunState.begin_expedition(9001, true)
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")
