class_name EmojiVisual
extends Object


static func make_label(emoji: String, size: float = 28.0, centered: bool = true) -> Label:
	var label := Label.new()
	label.text = emoji
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", int(size))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		label.position = Vector2(-size * 0.6, -size * 0.65)
		label.size = Vector2(size * 1.2, size * 1.2)
	return label


static func make_soft_pad(half: float, color: Color) -> Polygon2D:
	var pad := Polygon2D.new()
	pad.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)
	])
	pad.color = color
	pad.z_index = -1
	return pad
