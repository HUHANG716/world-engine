class_name FloatText
extends Node2D
## Rising damage / feedback number in world space.


func setup(text: String, color: Color = Color.WHITE, font_size: int = 16) -> void:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", font_size)
	lab.add_theme_color_override("font_color", color)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.position = Vector2(-24, -12)
	add_child(lab)
	z_index = 40
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 36.0, 0.55)
	tw.tween_property(self, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(queue_free)


static func spawn(parent: Node, world_pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 16) -> void:
	if parent == null:
		return
	var ft := FloatText.new()
	parent.add_child(ft)
	ft.global_position = world_pos
	ft.setup(text, color, font_size)
