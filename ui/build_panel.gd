extends CanvasLayer

var selected_id: StringName = &""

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
	_populate_buttons()


func _populate_buttons() -> void:
	var box: VBoxContainer = $Panel/Margin/VBox
	for child in box.get_children():
		if child is Button:
			child.queue_free()
	for path in MODULE_PATHS:
		var def: ModuleDef = load(path)
		if def == null or def.is_core:
			continue
		var btn := Button.new()
		var icon := def.emoji if def.emoji != "" else "📦"
		btn.text = "%s %s · 🔩%d" % [icon, def.display_name, def.metal_cost]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id := def.id
		btn.pressed.connect(func() -> void: select_module(id))
		box.add_child(btn)
		if selected_id == &"":
			select_module(def.id)


func select_module(id: StringName) -> void:
	selected_id = id
