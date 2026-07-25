extends CanvasLayer

const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")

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
		var mod_tex := SpriteCatalog.module_texture(def.id)
		if mod_tex:
			btn.icon = mod_tex
			btn.expand_icon = true
			btn.custom_minimum_size = Vector2(0, 36)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.tooltip_text = _format_detail(def)
		var id := def.id
		btn.pressed.connect(func() -> void: select_module(id))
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
		_detail.text = "选择模块查看全部数值"
		return
	_detail.text = _format_detail(_defs[selected_id] as ModuleDef)


func _format_detail(def: ModuleDef) -> String:
	var icon := def.emoji if def.emoji != "" else "📦"
	var lines: PackedStringArray = [
		"%s %s" % [icon, def.display_name],
		"——————",
		"🔩 造价 %d" % def.metal_cost,
		"❤️ 耐久 %.0f" % def.max_hp,
	]
	if def.description != "":
		lines.append(def.description)
	lines.append("——————")
	# Always show energy fields with numbers (even 0 for clarity on non-power modules)
	lines.append("⚡ 产电 +%.1f/秒" % def.energy_produce)
	lines.append("⚡ 待机耗电 %.1f/秒" % def.energy_consume)
	lines.append("🔋 储能上限 +%.0f" % def.energy_cap_bonus)
	if def.is_leg:
		lines.append("🏃 移速 +%.0f / 条" % Balance.SPEED_PER_LEG)
		lines.append("   基础移速 %.0f" % Balance.BASE_MOVE_SPEED)
		var legs_now := _current_legs()
		lines.append("   当前腿 %d → 移速 %.0f" % [legs_now, Balance.move_speed(legs_now)])
		lines.append("   再造 1 条 → 移速 %.0f" % Balance.move_speed(legs_now + 1))
	if def.is_scrap_arm:
		lines.append("🦾 基础采集 %.1f 金属/秒" % Balance.HARVEST_RATE)
		lines.append("🦾 有拆解臂时 ×%.1f = %.1f/秒" % [
			Balance.SCRAP_ARM_MULTIPLIER,
			Balance.HARVEST_RATE * Balance.SCRAP_ARM_MULTIPLIER,
		])
		lines.append("   采集范围 %.0f" % Balance.HARVEST_RANGE)
	if def.is_purifier:
		lines.append("🌱 修复 +%.1f%%/秒 / 台" % Balance.REPAIR_RATE)
		lines.append("   需靠近信标（范围 %.0f）" % Balance.REPAIR_RANGE)
		lines.append("   能源不足时修复速度归零")
		lines.append("   波次阈值 %.0f%% · 准备 %.0f 秒" % [
			Balance.WAVE_REPAIR_THRESHOLD,
			Balance.PREPARE_TIME,
		])
	if def.is_turret:
		var dps := 0.0
		if def.turret_cooldown > 0.0:
			dps = def.turret_damage / def.turret_cooldown
		lines.append("🔫 单发伤害 %.0f" % def.turret_damage)
		lines.append("🔫 射程 %.0f" % def.turret_range)
		lines.append("⏱ 冷却 %.2f 秒" % def.turret_cooldown)
		lines.append("⚡ 每发耗电 %.1f" % def.turret_energy_per_shot)
		lines.append("📈 理论 DPS %.1f" % dps)
	if def.is_core:
		lines.append("🌍 被毁 = 本局失败")
	return "\n".join(lines)


func _current_legs() -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var machine := tree.get_first_node_in_group("machine") as Machine
	if machine == null:
		return 0
	return machine.leg_count()
