class_name RepairPoint
extends Area2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")


func _ready() -> void:
	add_to_group("repair_point")
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()


func _build_visual() -> void:
	add_child(EmojiVisual.make_soft_pad(28.0, Color(0.15, 0.55, 0.25, 0.35)))
	add_child(EmojiVisual.make_soft_pad(20.0, Color(0.2, 0.85, 0.35, 0.25)))
	var label := EmojiVisual.make_label("🌱", 36.0)
	add_child(label)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	add_child(shape)
