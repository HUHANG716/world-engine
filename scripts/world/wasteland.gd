class_name Wasteland
extends Node2D

const MAP_HALF := 1000.0
const WALL_THICKNESS := 40.0
const FLOOR_COLOR := Color("2C3E50")
const WALL_COLOR := Color("1A252F")

const WRECK_POSITIONS: Array[Vector2] = [
	Vector2(320, 240),
	Vector2(-420, 310),
	Vector2(510, -360),
	Vector2(-360, -470),
	Vector2(720, 120),
	Vector2(-610, -140),
	Vector2(210, 640),
	Vector2(-280, 520),
]

const REPAIR_POSITION := Vector2(0, -400)


func _ready() -> void:
	add_to_group("expedition_room")
	if get_node_or_null("Floor") == null:
		_build_map()


func prepare_room(objective_id: StringName) -> void:
	clear_room_enemies()
	var target := get_repair_target()
	if target:
		target.visible = objective_id == &"repair"
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine:
		machine.global_position = global_position


func get_repair_target() -> RepairPoint:
	return get_node_or_null("RepairPoint") as RepairPoint


func clear_room_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()


func _build_map() -> void:
	_add_floor()
	_add_walls()
	_spawn_wrecks()
	_spawn_repair_point()


func _add_floor() -> void:
	var floor_poly := Polygon2D.new()
	floor_poly.name = "Floor"
	floor_poly.z_index = -10
	floor_poly.color = FLOOR_COLOR
	var s := MAP_HALF
	floor_poly.polygon = PackedVector2Array([
		Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)
	])
	add_child(floor_poly)


func _add_walls() -> void:
	var half := MAP_HALF
	var t := WALL_THICKNESS
	# top, bottom, left, right — outer rim so playable interior is ~2000x2000
	_make_wall("WallTop", Vector2(0, -half - t * 0.5), Vector2(half * 2 + t * 2, t))
	_make_wall("WallBottom", Vector2(0, half + t * 0.5), Vector2(half * 2 + t * 2, t))
	_make_wall("WallLeft", Vector2(-half - t * 0.5, 0), Vector2(t, half * 2))
	_make_wall("WallRight", Vector2(half + t * 0.5, 0), Vector2(t, half * 2))


func _make_wall(wall_name: String, pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = wall_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	var visual := Polygon2D.new()
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
	])
	visual.color = WALL_COLOR
	body.add_child(visual)
	add_child(body)


func _spawn_wrecks() -> void:
	for i in WRECK_POSITIONS.size():
		var wreck := MetalWreck.new()
		wreck.name = "MetalWreck%d" % i
		wreck.position = WRECK_POSITIONS[i]
		add_child(wreck)


func _spawn_repair_point() -> void:
	var rp := RepairPoint.new()
	rp.name = "RepairPoint"
	rp.position = REPAIR_POSITION
	add_child(rp)
