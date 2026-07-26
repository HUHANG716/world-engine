class_name Beacon
extends Area2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")

@export var id: String = ""
@export var display_name: String = ""
@export var emoji: String = "📡"  # not green sprout — avoid toxin-pad confusion


func _ready() -> void:
	add_to_group("beacons")
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()


func set_visual_state(state: int) -> void:
	match state:
		BeaconLogic.State.LOCKED:
			modulate = Color(0.4, 0.4, 0.4, 1.0)
		BeaconLogic.State.ACTIVE, BeaconLogic.State.COMBAT:
			modulate = Color(1.0, 1.0, 1.0, 1.0)
		BeaconLogic.State.DONE:
			modulate = Color(0.45, 0.85, 1.0, 1.0)  # cyan complete, not toxin-green
		_:
			modulate = Color(1.0, 1.0, 1.0, 1.0)


func _build_visual() -> void:
	# Cyan objective pads — reserved green for toxin only
	add_child(EmojiVisual.make_soft_pad(28.0, Color(0.12, 0.35, 0.55, 0.4)))
	add_child(EmojiVisual.make_soft_pad(20.0, Color(0.25, 0.65, 0.95, 0.3)))
	var label := EmojiVisual.make_label(emoji, 36.0)
	add_child(label)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	add_child(shape)
