extends CanvasLayer

@onready var stats_label: Label = $Margin/VBox/Stats
@onready var objective_label: Label = $Margin/VBox/Objective
@onready var wave_label: Label = $Margin/VBox/WaveBanner
@onready var flash_rect: ColorRect = $Flash

var _flash_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	wave_label.text = ""
	if flash_rect:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.modulate.a = 0.0
	_update_all()


func _process(_delta: float) -> void:
	_update_all()


func set_wave_banner(text: String) -> void:
	if wave_label:
		wave_label.text = text


func flash_wave_alert() -> void:
	if flash_rect == null:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	flash_rect.color = Color(1.0, 0.15, 0.1, 1.0)
	flash_rect.modulate = Color(1, 1, 1, 0.55)
	_flash_tween = create_tween()
	_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_tween.tween_property(flash_rect, "modulate:a", 0.0, 0.45)


func _update_all() -> void:
	_update_stats()
	_update_objective()


func _update_stats() -> void:
	if stats_label == null:
		return
	var machine := _machine()
	var legs := 0
	var produce := 0.0
	var consume := 0.0
	var modules_n := 0
	var purifiers := 0
	var scrap_arms := 0
	var turrets := 0
	if machine:
		legs = machine.leg_count()
		produce = machine.sum_energy_produce()
		consume = machine.sum_energy_consume()
		modules_n = machine.modules.size()
		purifiers = machine.grid.count_id(&"purifier")
		scrap_arms = machine.grid.count_id(&"scrap_arm")
		turrets = machine.grid.count_id(&"gun_turret")
	var net := produce - consume
	var net_sign := "+" if net >= 0.0 else ""
	var sprinting := false
	if machine and "is_sprinting" in machine:
		sprinting = machine.is_sprinting
	var walk_spd := Balance.move_speed(legs, false)
	var sprint_spd := Balance.move_speed(legs, true)
	var spd := Balance.move_speed(legs, sprinting)
	var harvest := Balance.HARVEST_RATE
	if scrap_arms > 0:
		harvest *= Balance.SCRAP_ARM_MULTIPLIER
	var repair_rate := 0.0
	if purifiers > 0:
		var throttle := 1.0
		var ert := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
		if ert:
			throttle = ert.get_throttle()
		repair_rate = Balance.REPAIR_RATE * float(purifiers) * throttle
	var sprint_line := "💨 冲刺 关  (Shift，启动需≥%.0f电，耗%.0f/秒)" % [
		Balance.SPRINT_START_ENERGY,
		Balance.SPRINT_ENERGY_PER_SEC,
	]
	if sprinting:
		sprint_line = "💨 冲刺 开  耗电 %.0f/秒  移速×%.2f" % [Balance.SPRINT_ENERGY_PER_SEC, Balance.SPRINT_MULT]
	var lines: PackedStringArray = [
		"🔩 金属 %d" % RunState.metal,
		"⚡ 能源 %.0f / %.0f" % [RunState.energy, RunState.energy_cap],
		"   产 %.1f  耗 %.1f  净 %s%.1f/秒" % [produce, consume, net_sign, net],
		"🌍 核心 %.0f / %.0f" % [RunState.core_hp, RunState.core_hp_max],
		_beacon_progress_line(),
	]
	var dir_line := _beacon_direction_line(machine)
	if dir_line != "":
		lines.append(dir_line)
	lines.append_array(PackedStringArray([
		"   修复速度 %.1f%%/秒  净化器 %d  · 阈值 %.0f%%" % [
			repair_rate, purifiers, Balance.WAVE_REPAIR_THRESHOLD
		],
		"🏃 当前移速 %.0f  · 腿 %d" % [spd, legs],
		"   步行 %.0f / 冲刺 %.0f" % [walk_spd, sprint_spd],
		sprint_line,
		"🦾 采集 %.1f 金属/秒  拆解臂 %d" % [harvest, scrap_arms],
		"🔫 机枪塔 %d  ·  模块总数 %d" % [turrets, modules_n],
	]))
	stats_label.text = "\n".join(lines)


func _beacon_system() -> BeaconSystem:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("beacon_system") as BeaconSystem


func _beacon_progress_line() -> String:
	var bs := _beacon_system()
	if bs == null:
		return "🌱 修复 %.0f%%  (阈值 %.0f%% 触发波次)" % [RunState.repair, Balance.WAVE_REPAIR_THRESHOLD]
	var logic := bs.get_logic()
	var done := logic.completed_count()
	var total := logic.order.size()
	if logic.all_done() or logic.active_id == "":
		return "🌱 信标完成  %d/%d" % [done, total]
	var name_str := logic.active_id
	var beacon := bs.get_active_beacon_node()
	if beacon != null and beacon.display_name != "":
		name_str = beacon.display_name
	var diff := Balance.zone_diff(logic.active_id)
	var stars := str(diff.get("label", ""))
	return "🌱 信标 %d/%d · %s %.0f%%\n   难度 %s" % [
		done, total, name_str, logic.get_active_repair(), stars
	]


func _beacon_direction_line(machine: Machine) -> String:
	var bs := _beacon_system()
	if bs == null:
		return ""
	var logic := bs.get_logic()
	if logic.all_done() or logic.active_id == "":
		return ""
	if machine == null:
		return "🧭 信标方向 —"
	var target := bs.get_active_world_position()
	var delta := target - machine.global_position
	if delta.length_squared() < 4.0:
		return "🧭 信标方向 · 已抵达"
	var deg := rad_to_deg(delta.angle())
	var arrow := _octant_arrow(deg)
	return "🧭 信标方向 %s  %.0f°" % [arrow, deg]


func _octant_arrow(degrees: float) -> String:
	var a := fposmod(degrees + 22.5, 360.0)
	var oct := int(a / 45.0) % 8
	const ARROWS: PackedStringArray = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	return ARROWS[oct]


func _machine() -> Machine:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("machine") as Machine


func _update_objective() -> void:
	if objective_label == null:
		return
	objective_label.text = _current_objective()


func _current_objective() -> String:
	if RunState.run_over:
		return ""
	if RunState.metal + RunState.metal_spent <= Balance.START_METAL:
		return "🎯 靠近棕色废墟采集金属"
	if RunState.modules_built <= 0:
		return "🎯 按 B 建造能源与净化器"
	var bs := _beacon_system()
	if bs and bs.get_logic().all_done():
		return "🎯 全部信标已修复"
	if RunState.repair <= 0.0:
		return "🎯 到绿色信标旁启动修复"
	if RunState.repair < Balance.WAVE_REPAIR_THRESHOLD:
		return "🎯 修复至 %.0f%% 将触发清除波" % Balance.WAVE_REPAIR_THRESHOLD
	return "🎯 抵御清除协议进攻"
