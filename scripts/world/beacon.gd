class_name Beacon
extends Area2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")

@export var id: String = ""
@export var display_name: String = ""
@export var emoji: String = "🌱"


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
			modulate = Color(0.55, 1.0, 0.6, 1.0)
		_:
			modulate = Color(1.0, 1.0, 1.0, 1.0)


func _build_visual() -> void:
	add_child(EmojiVisual.make_soft_pad(28.0, Color(0.15, 0.55, 0.25, 0.35)))
	add_child(EmojiVisual.make_soft_pad(20.0, Color(0.2, 0.85, 0.35, 0.25)))
	var label := EmojiVisual.make_label(emoji, 36.0)
	add_child(label)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	add_child(shape)
