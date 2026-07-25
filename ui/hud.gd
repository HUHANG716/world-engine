extends CanvasLayer

@onready var metal_label: Label = $Margin/VBox/Metal
@onready var energy_label: Label = $Margin/VBox/Energy
@onready var core_label: Label = $Margin/VBox/CoreHP
@onready var repair_label: Label = $Margin/VBox/Repair
@onready var speed_label: Label = $Margin/VBox/Speed
@onready var objective_label: Label = $Margin/VBox/Objective
@onready var wave_label: Label = $Margin/VBox/WaveBanner
@onready var flash_rect: ColorRect = $Flash

var _flash_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	RunState.metal_changed.connect(_on_metal)
	RunState.energy_changed.connect(_on_energy)
	RunState.core_hp_changed.connect(_on_core)
	RunState.repair_changed.connect(_on_repair)
	wave_label.text = ""
	if flash_rect:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.modulate.a = 0.0
	_refresh()
	_update_objective()


func _process(_delta: float) -> void:
	_update_objective()
	_update_speed()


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


func _refresh() -> void:
	_on_metal(RunState.metal)
	_on_energy(RunState.energy, RunState.energy_cap)
	_on_core(RunState.core_hp, RunState.core_hp_max)
	_on_repair(RunState.repair)


func _on_metal(value: int) -> void:
	metal_label.text = "🔩 金属 %d" % value


func _on_energy(current: float, cap: float) -> void:
	energy_label.text = "⚡ 能源 %.0f/%.0f" % [current, cap]


func _on_core(current: float, max_hp: float) -> void:
	core_label.text = "🌍 核心 %.0f/%.0f" % [current, max_hp]


func _on_repair(value: float) -> void:
	repair_label.text = "🌱 修复 %.0f%%" % value


func _update_speed() -> void:
	if speed_label == null:
		return
	var legs := 0
	var tree := get_tree()
	if tree:
		var machine = tree.get_first_node_in_group("machine")
		if machine and machine.has_method("leg_count"):
			legs = machine.leg_count()
	var spd := Balance.move_speed(legs)
	speed_label.text = "🏃 移速 %.0f · 腿 %d" % [spd, legs]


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
	if RunState.repair <= 0.0:
		return "🎯 到绿色信标旁启动修复"
	return "🎯 抵御清除协议进攻"
