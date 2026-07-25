class_name Bullet
extends Node2D

const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")

var target: Node2D
var damage: float = 10.0
var speed: float = 520.0
var _vel: Vector2 = Vector2.RIGHT
var _life: float = 1.2

@onready var _body: Polygon2D = $Body
@onready var _trail: Line2D = $Trail
@onready var _emoji: Label = $Emoji
@onready var _sprite: Sprite2D = $Sprite


func setup(from: Vector2, p_target: Node2D, p_damage: float) -> void:
	global_position = from
	target = p_target
	damage = p_damage
	if is_instance_valid(target):
		_vel = (target.global_position - from).normalized() * speed
	else:
		_vel = Vector2.RIGHT * speed
	rotation = 0.0


func _ready() -> void:
	if _body:
		_body.visible = false
	if _trail:
		_trail.default_color = Color(1.0, 0.75, 0.2, 0.7)
		_trail.width = 2.0
		_trail.points = PackedVector2Array([Vector2(-12, 0), Vector2(0, 0)])
	_apply_bullet_visual()


func _apply_bullet_visual() -> void:
	var tex := SpriteCatalog.bullet_texture()
	if tex and _sprite:
		_sprite.texture = tex
		_sprite.centered = true
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var target_px := 12.0
		var s := target_px / maxf(float(tex.get_width()), float(tex.get_height()))
		_sprite.scale = Vector2(s, s)
		_sprite.visible = true
		if _emoji:
			_emoji.visible = false
	else:
		if _sprite:
			_sprite.visible = false
		if _emoji:
			_emoji.visible = true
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
		_vel = to.normalized() * speed
		if _trail:
			_trail.rotation = _vel.angle()
		if _sprite and _sprite.visible:
			_sprite.rotation = _vel.angle() + PI * 0.5
	global_position += _vel * delta


func _hit() -> void:
	if is_instance_valid(target) and target.has_method("take_damage"):
		target.take_damage(damage)
	queue_free()
