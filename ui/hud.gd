extends CanvasLayer

@onready var metal_label: Label = $Margin/VBox/Metal
@onready var energy_label: Label = $Margin/VBox/Energy
@onready var core_label: Label = $Margin/VBox/CoreHP
@onready var repair_label: Label = $Margin/VBox/Repair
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
	metal_label.text = "Metal: %d" % value


func _on_energy(current: float, cap: float) -> void:
	energy_label.text = "Energy: %.0f/%.0f" % [current, cap]


func _on_core(current: float, max_hp: float) -> void:
	core_label.text = "Core HP: %.0f/%.0f" % [current, max_hp]


func _on_repair(value: float) -> void:
	repair_label.text = "Repair: %.0f%%" % value


func _update_objective() -> void:
	if objective_label == null:
		return
	objective_label.text = _current_objective()


func _current_objective() -> String:
	if RunState.run_over:
		return ""
	# Harvested if total metal ever held exceeds start (spent + held)
	if RunState.metal + RunState.metal_spent <= Balance.START_METAL:
		return "1) Harvest metal from brown wrecks"
	if RunState.modules_built <= 0:
		return "2) Press B to build power & purifier"
	if RunState.repair <= 0.0:
		return "3) Repair at the green beacon"
	return "4) Survive the purge wave"
