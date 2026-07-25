class_name Bullet
extends Node2D

var target: Node2D
var damage: float = 10.0
var speed: float = 520.0
var aim_offset: float = 0.0  # radians; used by scatter dual-shot
var _vel: Vector2 = Vector2.RIGHT
var _life: float = 1.2

@onready var _body: Polygon2D = $Body
@onready var _trail: Line2D = $Trail
@onready var _emoji: Label = $Emoji


func setup(from: Vector2, p_target: Node2D, p_damage: float, p_angle_offset: float = 0.0) -> void:
	global_position = from
	target = p_target
	damage = p_damage
	aim_offset = p_angle_offset
	if is_instance_valid(target):
		_vel = (target.global_position - from).normalized().rotated(aim_offset) * speed
	else:
		_vel = Vector2.RIGHT.rotated(aim_offset) * speed
	rotation = 0.0  # keep emoji upright


func _ready() -> void:
	if _body:
		_body.visible = false
	if _trail:
		_trail.default_color = Color(1.0, 0.75, 0.2, 0.7)
		_trail.width = 2.0
		_trail.points = PackedVector2Array([Vector2(-12, 0), Vector2(0, 0)])
	if _emoji:
		_emoji.text = "💥"
		_emoji.add_theme_font_size_override("font_size", 14)


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		queue_free()
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if is_instance_valid(target):
		var to := target.global_position - global_position
		var dist := to.length()
		if dist < 14.0:
			_hit()
			return
		_vel = to.normalized().rotated(aim_offset) * speed
		if _trail:
			_trail.rotation = _vel.angle()
	global_position += _vel * delta


func _hit() -> void:
	if is_instance_valid(target) and target.has_method("take_damage"):
		target.take_damage(damage)
		# Tiny juice: flash emoji
		if _emoji:
			_emoji.scale = Vector2(1.6, 1.6)
	queue_free()
