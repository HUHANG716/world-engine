class_name MetalWreck
extends Area2D

@export var remaining: float = 40.0


func _ready() -> void:
	add_to_group("metal_wrecks")
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()


func harvest(amount: float) -> float:
	var took := minf(amount, remaining)
	remaining -= took
	if remaining <= 0.0:
		queue_free()
	return took


func _build_visual() -> void:
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-14, -14), Vector2(14, -14), Vector2(14, 14), Vector2(-14, 14)
	])
	body.color = Color(0.45, 0.28, 0.12, 1.0)
	add_child(body)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 28)
	shape.shape = rect
	add_child(shape)
