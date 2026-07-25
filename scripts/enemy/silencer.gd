class_name Silencer
extends EnemyBase
## Elite: turret silence aura.

var _ring: Line2D


func _ready() -> void:
	emoji = "🔇"
	attack_range = 22.0
	super._ready()
	mark_elite()
	_build_ring()


func _build_ring() -> void:
	_ring = Line2D.new()
	_ring.width = 2.0
	_ring.default_color = Color(0.5, 0.75, 1.0, 0.45)
	var r := Balance.SILENCER_AURA_RADIUS
	var pts := 32
	for i in pts + 1:
		var a := TAU * float(i) / float(pts)
		_ring.add_point(Vector2(cos(a), sin(a)) * r)
	add_child(_ring)


static func cooldown_mult_from_positions(pos: Vector2, silencer_positions: Array, radius: float, mult: float) -> float:
	for p in silencer_positions:
		if pos.distance_to(p as Vector2) <= radius:
			return mult
	return 1.0


static func cooldown_mult_at(world_pos: Vector2, tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var positions: Array = []
	for n in tree.get_nodes_in_group("elites"):
		if n is Silencer and is_instance_valid(n):
			positions.append((n as Node2D).global_position)
	return cooldown_mult_from_positions(world_pos, positions, Balance.SILENCER_AURA_RADIUS, Balance.SILENCER_COOLDOWN_MULT)


func on_elite_or_boss_death() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("🔇 静默解除", Color(0.7, 0.9, 1.0), 1.2)
