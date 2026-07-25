class_name EnemyShot
extends Node2D
## Simple enemy projectile that damages the nearest machine module.

var velocity: Vector2 = Vector2.RIGHT
var damage: float = 8.0
var _life: float = 2.2


func setup(from: Vector2, toward: Vector2, p_damage: float, p_speed: float = 165.0) -> void:
	global_position = from
	damage = p_damage
	var dir := toward - from
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	velocity = dir.normalized() * p_speed


func _ready() -> void:
	var lab := Label.new()
	lab.text = "•"
	lab.add_theme_font_size_override("font_size", 18)
	lab.add_theme_color_override("font_color", Color(1.0, 0.35, 0.45))
	lab.position = Vector2(-6, -10)
	add_child(lab)


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		queue_free()
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	global_position += velocity * delta
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var cell := machine.get_nearest_module_cell(global_position, false)
	if cell == Vector2i(999, 999):
		return
	var hit_pos := machine.get_world_position_of_cell(cell)
	if global_position.distance_to(hit_pos) <= 16.0:
		machine.apply_damage_to_cell(cell, damage)
		queue_free()
