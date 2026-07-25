class_name MetalWreck
extends Area2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")

@export var remaining: float = 40.0
var _label: Label


func _ready() -> void:
	add_to_group("metal_wrecks")
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()


func harvest(amount: float) -> float:
	var took := minf(amount, remaining)
	remaining -= took
	if _label:
		# Dim as depleted
		var t := clampf(remaining / 40.0, 0.25, 1.0)
		_label.modulate.a = t
	if remaining <= 0.0:
		queue_free()
	return took


func _build_visual() -> void:
	add_child(EmojiVisual.make_soft_pad(16.0, Color(0.25, 0.18, 0.1, 0.45)))
	_label = EmojiVisual.make_label("🔩", 28.0)
	add_child(_label)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 28)
	shape.shape = rect
	add_child(shape)
