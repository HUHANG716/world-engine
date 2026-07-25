class_name EnemyBase
extends CharacterBody2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")

@export var emoji: String = "🤖"

var hp: float = 30.0
var move_speed: float = 70.0
var damage: float = 8.0
var attack_interval: float = 1.0
var prefer_legs: bool = false
var attack_range: float = 20.0
## Wild map enemies (not beacon-wave); cleared on wave prepare.
var is_ambient: bool = false

var _attack_cd: float = 0.0
var _target_cell: Vector2i = Vector2i(999, 999)
var _emoji_label: Label


func setup(p_hp: float, p_speed: float, p_damage: float, p_interval: float, p_prefer_legs: bool = false) -> void:
	hp = p_hp
	move_speed = p_speed
	damage = p_damage
	attack_interval = p_interval
	prefer_legs = p_prefer_legs


func mark_ambient() -> void:
	is_ambient = true
	if not is_in_group("ambient_enemies"):
		add_to_group("ambient_enemies")


func _ready() -> void:
	add_to_group("enemies")
	if is_ambient and not is_in_group("ambient_enemies"):
		add_to_group("ambient_enemies")
	collision_layer = 4
	collision_mask = 0
	_apply_emoji_visual()


func _apply_emoji_visual() -> void:
	var body := get_node_or_null("Body")
	if body:
		body.visible = false
	if _emoji_label and is_instance_valid(_emoji_label):
		_emoji_label.queue_free()
	_emoji_label = EmojiVisual.make_label(emoji, 26.0)
	add_child(_emoji_label)


func take_damage(amount: float) -> void:
	hp -= amount
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.5, 0.5, 1.0)
		var tw := create_tween()
		tw.tween_property(_emoji_label, "modulate", Color.WHITE, 0.12)
	if hp <= 0.0:
		if is_ambient:
			RunState.add_metal(1)
		queue_free()


func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	_target_cell = machine.get_nearest_module_cell(global_position, prefer_legs)
	if _target_cell == Vector2i(999, 999):
		velocity = Vector2.ZERO
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var to_target := target_pos - global_position
	var dist := to_target.length()
	if dist > attack_range:
		velocity = to_target.normalized() * move_speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		_attack_cd -= delta
		if _attack_cd <= 0.0:
			machine.apply_damage_to_cell(_target_cell, damage)
			_attack_cd = attack_interval
