class_name RepairPoint
extends Area2D


func _ready() -> void:
	add_to_group("repair_point")
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()


func _build_visual() -> void:
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)
	])
	body.color = Color(0.2, 0.9, 0.35, 0.85)
	add_child(body)
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(-28, -28), Vector2(28, -28), Vector2(28, 28), Vector2(-28, 28)
	])
	glow.color = Color(0.2, 0.9, 0.35, 0.25)
	add_child(glow)
	move_child(glow, 0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	add_child(shape)
