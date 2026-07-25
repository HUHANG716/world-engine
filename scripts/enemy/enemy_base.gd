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
var _aggro: bool = false
var _home: Vector2 = Vector2.ZERO
var _wander_dir: Vector2 = Vector2.RIGHT
var _wander_t: float = 0.0
## Event spawns (mine/outpost): cannot deal damage for a short time after appear.
var combat_grace: float = 0.0
var _priority_marked: bool = false


func setup(p_hp: float, p_speed: float, p_damage: float, p_interval: float, p_prefer_legs: bool = false) -> void:
	hp = p_hp
	move_speed = p_speed
	damage = p_damage
	attack_interval = p_interval
	prefer_legs = p_prefer_legs


func mark_ambient() -> void:
	is_ambient = true
	_aggro = false
	_home = global_position
	if not is_in_group("ambient_enemies"):
		add_to_group("ambient_enemies")


## Call after placing event guards so they don't instantly slap the player.
func arm_event_spawn(grace: float = 1.1) -> void:
	_aggro = true
	combat_grace = grace
	_attack_cd = grace


func set_priority_marked(on: bool) -> void:
	_priority_marked = on
	if _emoji_label:
		if on:
			_emoji_label.modulate = Color(1.0, 0.9, 0.2, 1.0)
			_emoji_label.scale = Vector2(1.35, 1.35)
		else:
			_emoji_label.modulate = Color.WHITE
			_emoji_label.scale = Vector2.ONE


func _ready() -> void:
	add_to_group("enemies")
	if is_ambient and not is_in_group("ambient_enemies"):
		add_to_group("ambient_enemies")
	collision_layer = 4
	collision_mask = 0
	_home = global_position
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
	if is_ambient:
		_aggro = true
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.45, 0.4, 1.0)
		_emoji_label.scale = Vector2(1.25, 1.25)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_emoji_label, "modulate", Color.WHITE, 0.14)
		tw.tween_property(_emoji_label, "scale", Vector2.ONE, 0.14)
	var hud: Node = null
	if is_inside_tree():
		var tree := get_tree()
		if tree:
			hud = tree.get_first_node_in_group("hud")
	if hud and hud.has_method("spawn_float") and amount >= 4.0:
		hud.spawn_float(global_position + Vector2(0, -18), "%.0f" % amount, Color(1.0, 0.9, 0.4), 14)
	if hp <= 0.0:
		if hud and hud.has_method("spawn_float"):
			hud.spawn_float(global_position, "×", Color(1.0, 0.5, 0.2), 18)
		if is_ambient:
			RunState.add_metal(1)
		queue_free()


func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	if combat_grace > 0.0:
		combat_grace = maxf(0.0, combat_grace - delta)
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	# Ambient wilds only chase inside detect range (or after being hit).
	if is_ambient and not _update_ambient_aggro(machine, delta):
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
		if combat_grace > 0.0:
			return  # visible approach window — no contact damage yet
		_attack_cd -= delta
		if _attack_cd <= 0.0:
			machine.apply_damage_to_cell(_target_cell, damage)
			_attack_cd = attack_interval


## Returns true if should chase/attack machine this frame.
func _update_ambient_aggro(machine: Machine, delta: float) -> bool:
	var d := global_position.distance_to(machine.global_position)
	if _aggro:
		if d > Balance.AMBIENT_LOSE_RANGE:
			_aggro = false
	elif d <= Balance.AMBIENT_DETECT_RANGE:
		_aggro = true
	if _aggro:
		return true
	_idle_wander(delta)
	return false


func _idle_wander(delta: float) -> void:
	_wander_t -= delta
	if _wander_t <= 0.0:
		_wander_t = randf_range(1.2, 2.8)
		# Prefer drifting near spawn home so packs don't all pull to player.
		var to_home := _home - global_position
		if to_home.length() > 140.0:
			_wander_dir = to_home.normalized().rotated(randf_range(-0.6, 0.6))
		else:
			_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
	velocity = _wander_dir * (move_speed * 0.35)
	move_and_slide()
