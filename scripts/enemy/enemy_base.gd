class_name EnemyBase
extends CharacterBody2D

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")
const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")

@export var emoji: String = "🤖"
## e.g. "cutter" / "sweeper" → res://assets/sprites/enemies/<kind>.png
@export var sprite_kind: StringName = &""

var hp: float = 30.0
var move_speed: float = 70.0
var damage: float = 8.0
var attack_interval: float = 1.0
var prefer_legs: bool = false
var attack_range: float = 20.0

var _attack_cd: float = 0.0
var _target_cell: Vector2i = Vector2i(999, 999)
var _emoji_label: Label
var _sprite: Sprite2D


func setup(p_hp: float, p_speed: float, p_damage: float, p_interval: float, p_prefer_legs: bool = false) -> void:
	hp = p_hp
	move_speed = p_speed
	damage = p_damage
	attack_interval = p_interval
	prefer_legs = p_prefer_legs


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 0
	_apply_visual()


func _apply_visual() -> void:
	var body := get_node_or_null("Body")
	if body:
		body.visible = false
	if _emoji_label and is_instance_valid(_emoji_label):
		_emoji_label.queue_free()
		_emoji_label = null
	if _sprite and is_instance_valid(_sprite):
		_sprite.queue_free()
		_sprite = null

	var kind := sprite_kind
	if kind == &"":
		kind = StringName(name.to_lower())
	var tex := SpriteCatalog.enemy_texture(kind)
	if tex == null and kind != &"sweeper" and kind != &"cutter":
		# scene root may be "Cutter" / "Sweeper"
		tex = SpriteCatalog.enemy_texture(StringName(String(name).to_lower()))

	if tex:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.texture = tex
		_sprite.centered = true
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Fit roughly into former collision footprint (~28px)
		var target := 28.0
		var s := target / maxf(float(tex.get_width()), float(tex.get_height()))
		_sprite.scale = Vector2(s, s)
		_sprite.z_index = 1
		add_child(_sprite)
	else:
		_emoji_label = EmojiVisual.make_label(emoji, 26.0)
		add_child(_emoji_label)


func take_damage(amount: float) -> void:
	hp -= amount
	var flash_target: CanvasItem = _sprite if _sprite else _emoji_label
	if flash_target:
		flash_target.modulate = Color(1.0, 0.5, 0.5, 1.0)
		var tw := create_tween()
		tw.tween_property(flash_target, "modulate", Color.WHITE, 0.12)
	if hp <= 0.0:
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
