extends CanvasLayer

@onready var metal_label: Label = $Margin/VBox/Metal
@onready var energy_label: Label = $Margin/VBox/Energy
@onready var core_label: Label = $Margin/VBox/CoreHP
@onready var repair_label: Label = $Margin/VBox/Repair
@onready var hint_label: Label = $Margin/VBox/Hint
@onready var wave_label: Label = $Margin/VBox/WaveBanner


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	RunState.metal_changed.connect(_on_metal)
	RunState.energy_changed.connect(_on_energy)
	RunState.core_hp_changed.connect(_on_core)
	RunState.repair_changed.connect(_on_repair)
	hint_label.text = "[B] Build"
	wave_label.text = ""
	_refresh()


func set_wave_banner(text: String) -> void:
	if wave_label:
		wave_label.text = text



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
