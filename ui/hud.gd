extends CanvasLayer

@onready var stats_label: Label = $Margin/VBox/Stats
@onready var objective_label: Label = $Margin/VBox/Objective
@onready var wave_label: Label = $Margin/VBox/WaveBanner
@onready var flash_rect: ColorRect = $Flash

var _flash_tween: Tween
var _toast: Label
var _toast_tween: Tween
var _status_label: Label
var _prev_core_hp: float = -1.0
var _prev_energy: float = -1.0
var _core_crit_warned: bool = false
var _energy_crit_warned: bool = false
var _shake_time: float = 0.0
var _shake_amp: float = 0.0
var _cam_base: Vector2 = Vector2.ZERO
var _hit_pulse: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	wave_label.text = ""
	if flash_rect:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.modulate.a = 0.0
	_ensure_toast()
	_ensure_status()
	_prev_core_hp = RunState.core_hp
	_prev_energy = RunState.energy
	_update_all()


func _ensure_toast() -> void:
	if _toast != null and is_instance_valid(_toast):
		return
	_toast = Label.new()
	_toast.name = "Toast"
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_top = -120.0
	_toast.offset_bottom = -60.0
	_toast.offset_left = -300.0
	_toast.offset_right = 300.0
	_toast.modulate.a = 0.0
	add_child(_toast)


func _ensure_status() -> void:
	if _status_label != null and is_instance_valid(_status_label):
		return
	var vbox := $Margin/VBox
	_status_label = Label.new()
	_status_label.name = "StatusStrip"
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(720, 0)
	# Insert after stats
	vbox.add_child(_status_label)
	vbox.move_child(_status_label, stats_label.get_index() + 1)


## Short center-bottom feedback.
func show_toast(text: String, color: Color = Color(1, 1, 1, 1), hold: float = 1.4) -> void:
	_ensure_toast()
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate = Color(1, 1, 1, 1)
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)


func shake(amplitude: float = 5.0, duration: float = 0.18) -> void:
	_shake_amp = maxf(_shake_amp, amplitude)
	_shake_time = maxf(_shake_time, duration)


func hit_pulse(strength: float = 0.2) -> void:
	_hit_pulse = maxf(_hit_pulse, strength)
	_flash_screen(Color(1.0, 0.2, 0.15, 1.0), 0.18 + strength * 0.25, 0.12)


func spawn_float(world_pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 16) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	FloatText.spawn(parent, world_pos + Vector2(randf_range(-8, 8), randf_range(-6, 0)), text, color, font_size)


func _process(delta: float) -> void:
	_update_all()
	_tick_shake(delta)
	if _hit_pulse > 0.0:
		_hit_pulse = maxf(0.0, _hit_pulse - delta * 2.5)


func set_wave_banner(text: String) -> void:
	if wave_label:
		wave_label.text = text


func flash_wave_alert() -> void:
	_flash_screen(Color(1.0, 0.15, 0.1, 1.0), 0.55, 0.45)
	shake(8.0, 0.28)


func flash_last_stand() -> void:
	_flash_screen(Color(0.3, 0.85, 1.0, 1.0), 0.5, 0.55)
	shake(10.0, 0.35)
	show_toast("💙 绝地护核！核心稳住 25", Color(0.5, 0.9, 1.0), 2.0)


func _flash_screen(color: Color, peak_a: float, fade: float) -> void:
	if flash_rect == null:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	flash_rect.color = color
	flash_rect.modulate = Color(1, 1, 1, peak_a)
	_flash_tween = create_tween()
	_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_tween.tween_property(flash_rect, "modulate:a", 0.0, fade)


func _tick_shake(delta: float) -> void:
	var machine := _machine()
	if machine == null:
		return
	var cam := machine.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	if _shake_time > 0.0:
		_shake_time -= delta
		var t := _shake_time
		var a := _shake_amp * clampf(t / 0.18, 0.0, 1.0)
		cam.offset = Vector2(randf_range(-a, a), randf_range(-a, a))
		if _shake_time <= 0.0:
			cam.offset = Vector2.ZERO
			_shake_amp = 0.0
	elif cam.offset != Vector2.ZERO and _shake_time <= 0.0:
		cam.offset = Vector2.ZERO


func _update_all() -> void:
	_update_stats()
	_update_status_strip()
	_update_objective()
	_check_state_warnings()


func _bar(ratio: float, width: int = 10) -> String:
	var r := clampf(ratio, 0.0, 1.0)
	var filled := int(round(r * float(width)))
	var s := ""
	for i in width:
		s += "█" if i < filled else "░"
	return s


func _update_stats() -> void:
	if stats_label == null:
		return
	var machine := _machine()
	var legs := 0
	var produce := 0.0
	var consume := 0.0
	var modules_n := 0
	var purifiers := 0.0
	var scrap_arms := 0
	var turrets := 0
	if machine:
		legs = machine.leg_count()
		produce = machine.sum_energy_produce() * RunBuffs.energy_prod_mult()
		consume = machine.sum_energy_consume()
		modules_n = machine.modules.size()
		purifiers = _purifier_weight(machine)
		scrap_arms = machine.grid.count_id(&"scrap_arm")
		for cell in machine.modules.keys():
			var v: ModuleView = machine.modules[cell]
			if v.def and v.def.is_turret:
				turrets += 1
				# Estimated full-fire drain (combat); idle energy_consume is separate.
				var fire_e := v.def.theoretical_fire_energy_per_sec() * RunBuffs.turret_energy_mult()
				var cd_m := RunBuffs.turret_cooldown_mult()
				if cd_m > 0.0:
					fire_e /= cd_m
				consume += fire_e
	var net := produce - consume
	var net_sign := "+" if net >= 0.0 else ""
	var sprinting := false
	if machine and "is_sprinting" in machine:
		sprinting = machine.is_sprinting
	var toxin_move := 1.0
	var zs_move := get_tree().get_first_node_in_group("zone_hazard_system") as ZoneHazardSystem
	if zs_move and machine:
		toxin_move = float(zs_move.query_at(machine.global_position).get("move_mult", 1.0))
	var spd := Balance.move_speed(legs, sprinting) * RunBuffs.move_mult() * MetaProgress.move_mult() * toxin_move
	var harvest := Balance.HARVEST_RATE * RunBuffs.harvest_mult()
	if scrap_arms > 0:
		harvest *= Balance.SCRAP_ARM_MULTIPLIER
	var throttle := 1.0
	var ert := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	if ert:
		throttle = ert.get_throttle()
	var repair_rate := 0.0
	if purifiers > 0.0:
		repair_rate = Balance.REPAIR_RATE * purifiers * throttle * RunBuffs.repair_mult()

	var energy_r := 0.0 if RunState.energy_cap <= 0.0 else RunState.energy / RunState.energy_cap
	var core_r := 0.0 if RunState.core_hp_max <= 0.0 else RunState.core_hp / RunState.core_hp_max
	var repair_r := clampf(RunState.repair / 100.0, 0.0, 1.0)

	var energy_line := "⚡ %s %.0f/%.0f" % [_bar(energy_r), RunState.energy, RunState.energy_cap]
	if energy_r <= 0.2:
		energy_line = "⚡不足 %s %.0f/%.0f" % [_bar(energy_r), RunState.energy, RunState.energy_cap]
	var core_line := "🌍 %s %.0f/%.0f" % [_bar(core_r), RunState.core_hp, RunState.core_hp_max]
	if core_r <= 0.3:
		core_line = "⚠️核心 %s %.0f/%.0f" % [_bar(core_r), RunState.core_hp, RunState.core_hp_max]
	if RunBuffs.core_shield > 0.0:
		core_line += "  🛡%.0f" % RunBuffs.core_shield

	var lines: PackedStringArray = [
		"🔩 金属 %d" % RunState.metal,
		energy_line,
		"   产%.1f 耗%.1f 净%s%.1f/s  节流%.0f%%" % [produce, consume, net_sign, net, throttle * 100.0],
		core_line,
	]
	var expedition := _expedition_system()
	if expedition:
		lines.append(expedition.status_line())
	else:
		lines.append("🌱 修复 %s %.0f%%  →%.0f%%波次" % [
			_bar(repair_r), RunState.repair, Balance.WAVE_REPAIR_THRESHOLD
		])
		lines.append(_beacon_progress_line())
		var dir_line := _beacon_direction_line(machine)
		if dir_line != "":
			lines.append(dir_line)
	lines.append("   修速 %.1f%%/s · 净化权 %.1f · 炮 %d · 模 %d" % [
		repair_rate, purifiers, turrets, modules_n
	])
	var sprint_txt := "冲刺开" if sprinting else "冲刺关"
	lines.append("🏃 移速 %.0f · 腿 %d · %s · 采 %.1f/s" % [spd, legs, sprint_txt, harvest])
	stats_label.text = "\n".join(lines)


func _purifier_weight(machine: Machine) -> float:
	return RepairSystem.purifier_weight(machine)


func _update_status_strip() -> void:
	_ensure_status()
	if _status_label == null:
		return
	var expedition := _expedition_system()
	if expedition:
		var machine := _machine()
		var exp_parts: PackedStringArray = [
			expedition.status_line(),
			_wave_dev_status(),
			_protocol_status(),
		]
		if machine:
			exp_parts.append("坐标 %.0f,%.0f" % [machine.global_position.x, machine.global_position.y])
		_status_label.text = "  |  ".join(exp_parts)
		_status_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95, 1.0))
		return
	var parts: PackedStringArray = []
	var mstat := _machine()
	var haz: Dictionary = {}
	if mstat:
		var zs := get_tree().get_first_node_in_group("zone_hazard_system") as ZoneHazardSystem
		if zs:
			haz = zs.query_at(mstat.global_position)
	var zone_id := str(haz.get("zone_id", "?"))
	if zone_id == "?" and mstat:
		zone_id = AmbientSpawnLogic.zone_at(mstat.global_position)
	parts.append("区 %s" % _zone_display_name(zone_id))
	# Dev-verbose: always show what you're standing on + effects
	var surf := str(haz.get("surface_label", "地表?"))
	var eff := str(haz.get("effect_summary", ""))
	if eff != "":
		parts.append("地表 %s · %s" % [surf, eff])
	else:
		parts.append("地表 %s" % surf)
	var esc := float(haz.get("escalation", AmbientSpawnLogic.run_escalation()))
	parts.append("🔥压力 %.0f%%" % (esc * 100.0))
	var active_b := str(haz.get("active_beacon", ""))
	if active_b != "":
		parts.append("信标→%s" % active_b.to_upper())
	if mstat:
		parts.append("坐标 %.0f,%.0f" % [mstat.global_position.x, mstat.global_position.y])
	parts.append(_wave_dev_status())
	parts.append(_pollution_status(mstat))
	if RunBuffs.last_stand_ready:
		parts.append("💙绝地就绪")
	if RunBuffs.core_shield > 0.0:
		parts.append("🛡%.0f" % RunBuffs.core_shield)
	if _any_boss_alive():
		parts.append("🚨执行官")
	parts.append(_protocol_status())
	var mults: PackedStringArray = []
	if absf(RunBuffs.turret_damage_mult() - 1.0) > 0.01:
		mults.append("伤×%.2f" % RunBuffs.turret_damage_mult())
	if absf(RunBuffs.turret_range_mult() - 1.0) > 0.01:
		mults.append("程×%.2f" % RunBuffs.turret_range_mult())
	if absf(RunBuffs.repair_mult() - 1.0) > 0.01:
		mults.append("修×%.2f" % RunBuffs.repair_mult())
	if absf(RunBuffs.move_mult() - 1.0) > 0.01:
		mults.append("速×%.2f" % RunBuffs.move_mult())
	if mults.size() > 0:
		parts.append(" · ".join(mults))
	var cmd := get_tree().get_first_node_in_group("command_system") as CommandSystem
	if cmd:
		if cmd.get_priority() != null:
			parts.append("🎯优先锁定")
		var pr := cmd.get_prompt()
		if pr != "":
			parts.append(pr)
	_status_label.text = "  |  ".join(parts)
	_status_label.add_theme_color_override("font_color", _status_strip_color(mstat))


func _zone_display_name(zone_id: String) -> String:
	for z in WorldMap.ZONES:
		if str(z.get("id", "")) == zone_id:
			return str(z.get("name", zone_id))
	return zone_id.to_upper()


func _pollution_status(machine: Machine) -> String:
	if machine == null:
		return "机制 —"
	var zs := get_tree().get_first_node_in_group("zone_hazard_system") as ZoneHazardSystem
	if zs == null:
		return "机制 —"
	var info := zs.query_at(machine.global_position)
	var level := str(info.get("level", "无"))
	if bool(info.get("in_toxin", false)) or str(info.get("kind", "")) == "toxin":
		var mm := float(info.get("move_mult", 1.0))
		var eps := float(info.get("energy_per_sec", 0.0))
		return "机制 ☣️毒·%s 速×%.0f%% 耗电%.1f/s" % [level, mm * 100.0, eps]
	return "机制 无(非毒垫)"


func _protocol_status() -> String:
	if RunBuffs.owned_ids.is_empty():
		return "协议 —"
	# Newest first so elite/wave picks are readable.
	var bits: PackedStringArray = []
	var ids := RunBuffs.owned_ids.duplicate()
	ids.reverse()
	for id in ids:
		var def := RunBuffs.get_def(id)
		if def:
			var icon := def.emoji if def.emoji != "" else "✨"
			var nm := def.display_name if def.display_name != "" else String(id)
			bits.append("%s%s" % [icon, nm])
		else:
			bits.append("✨%s" % String(id))
		if bits.size() >= 4:
			break
	var more := RunBuffs.owned_ids.size() - bits.size()
	var body := " ".join(bits)
	if more > 0:
		return "协议 %s +%d" % [body, more]
	return "协议 %s" % body


func _status_strip_color(machine: Machine) -> Color:
	if machine == null:
		return Color(0.85, 0.9, 0.95, 1.0)
	var zs := get_tree().get_first_node_in_group("zone_hazard_system") as ZoneHazardSystem
	if zs == null:
		return Color(0.85, 0.9, 0.95, 1.0)
	var info := zs.query_at(machine.global_position)
	if bool(info.get("in_toxin", false)):
		return Color(0.55, 1.0, 0.45, 1.0)  # toxic green
	return Color(0.85, 0.9, 0.95, 1.0)


func _beacon_system() -> BeaconSystem:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("beacon_system") as BeaconSystem


func _beacon_progress_line() -> String:
	var bs := _beacon_system()
	if bs == null:
		return "🌱 信标 —"
	var logic := bs.get_logic()
	var done := logic.completed_count()
	var total := logic.order.size()
	if logic.all_done() or logic.active_id == "":
		return "🌱 信标完成  %d/%d" % [done, total]
	var name_str := logic.active_id
	var beacon := bs.get_active_beacon_node()
	if beacon != null and beacon.display_name != "":
		name_str = beacon.display_name
	var stars := str(Balance.zone_diff(logic.active_id).get("label", ""))
	return "🌱 信标 %d/%d · %s · %s" % [done, total, name_str, stars]


func _beacon_direction_line(machine: Machine) -> String:
	var bs := _beacon_system()
	if bs == null:
		return ""
	var logic := bs.get_logic()
	if logic.all_done() or logic.active_id == "":
		return ""
	if machine == null:
		return "🧭 —"
	var target := bs.get_active_world_position()
	var delta := target - machine.global_position
	if delta.length_squared() < 4.0:
		return "🧭 已抵达信标"
	var deg := rad_to_deg(delta.angle())
	return "🧭 %s  %.0f°  距%.0f" % [_octant_arrow(deg), deg, delta.length()]


func _octant_arrow(degrees: float) -> String:
	var a := fposmod(degrees + 22.5, 360.0)
	var oct := int(a / 45.0) % 8
	const ARROWS: PackedStringArray = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	return ARROWS[oct]


func _any_boss_alive() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for n in tree.get_nodes_in_group("bosses"):
		if is_instance_valid(n):
			return true
	return false


func _machine() -> Machine:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("machine") as Machine


func _check_state_warnings() -> void:
	if RunState.run_over or RunState.core_hp_max <= 0.0:
		return
	var ratio := RunState.core_hp / RunState.core_hp_max
	if ratio <= 0.3 and not _core_crit_warned:
		_core_crit_warned = true
		show_toast("⚠️ 核心危急！", Color(1.0, 0.45, 0.3), 1.8)
		shake(6.0, 0.22)
	elif ratio > 0.4:
		_core_crit_warned = false
	if RunState.energy_cap > 0.0:
		var er := RunState.energy / RunState.energy_cap
		if er <= 0.15 and not _energy_crit_warned:
			_energy_crit_warned = true
			show_toast("⚡ 能源见底 · 炮塔将哑火", Color(1.0, 0.85, 0.3), 1.5)
		elif er > 0.25:
			_energy_crit_warned = false
	if _prev_core_hp >= 0.0 and RunState.core_hp < _prev_core_hp - 0.5:
		var lost := _prev_core_hp - RunState.core_hp
		if lost >= 3.0:
			var m := _machine()
			if m:
				spawn_float(m.global_position + Vector2(0, -40), "-%.0f" % lost, Color(1.0, 0.4, 0.35), 18)
			if lost >= 6.0:
				shake(4.0 + lost * 0.15, 0.16)
				hit_pulse(0.15)
	_prev_core_hp = RunState.core_hp
	_prev_energy = RunState.energy


func _update_objective() -> void:
	if objective_label == null:
		return
	objective_label.text = _current_objective()


func _expedition_system() -> ExpeditionSystem:
	return get_tree().get_first_node_in_group("expedition_system") as ExpeditionSystem


func _wave_dev_status() -> String:
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave == null:
		return "波 —"
	if _expedition_system() != null:
		if wave.expedition_active:
			return "波 战斗中"
		match RunState.expedition_phase:
			RunState.ExpeditionPhase.PREPARE:
				return "波 整备"
			RunState.ExpeditionPhase.COMBAT:
				return "波 战斗中"
			RunState.ExpeditionPhase.REWARD:
				return "波 战利品"
			RunState.ExpeditionPhase.CHECKPOINT:
				return "波 撤离点"
			_:
				return "波 待命"
	if wave.logic == null:
		return "波 —"
	match wave.logic.state:
		WaveLogic.State.IDLE:
			return "波 空闲"
		WaveLogic.State.PREPARE:
			return "波 预备 %.1fs" % wave.logic.prepare_left
		WaveLogic.State.COMBAT:
			return "波 战斗"
		WaveLogic.State.DONE:
			return "波 清场"
		_:
			return "波 ?"


func _current_objective() -> String:
	if RunState.run_over:
		return ""
	var expedition := _expedition_system()
	if expedition:
		return expedition.objective_text()
	if RunState.metal + RunState.metal_spent <= Balance.START_METAL:
		return "🎯 WASD 移动，靠近 🔩 自动采集，B 建造"
	if RunState.modules_built <= 0:
		return "🎯 按 B 建造能源与净化器 · 左键互动兴趣点"
	var bs := _beacon_system()
	if bs and bs.get_logic().all_done():
		return "🎯 全部信标已修复"
	if RunState.repair <= 0.0:
		return "🎯 到信标旁修复 · 也可去高危矿/废弃站"
	if RunState.repair < Balance.WAVE_REPAIR_THRESHOLD:
		var left := Balance.WAVE_REPAIR_THRESHOLD - RunState.repair
		return "🎯 再修 %.0f%% 触发清除波 · 区域压力上升中" % left
	return "🎯 抵御清除协议 · 注意远程射手"
