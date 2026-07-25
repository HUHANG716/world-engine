class_name MapPoi
extends Area2D
## Map interest point: rich_mine | outpost | shortcut_gate

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")
const SWEEPER := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER := preload("res://scenes/run/enemies/cutter.tscn")
const SPIT := preload("res://scenes/run/enemies/spitfire.tscn")
const BRUTE := preload("res://scenes/run/enemies/brute.tscn")
const LEECH := preload("res://scenes/run/enemies/leech.tscn")

@export var poi_type: String = "rich_mine"
@export var zone_id: String = "a"
@export var gate_cost: int = 28
@export var outpost_reward: int = 40
@export var label_text: String = ""
## Gate wall orientation: "h" = blocks E-W travel (vertical wall), "v" = blocks N-S (horizontal wall)
@export var gate_axis: String = "h"

var discovered: bool = false
var claimed: bool = false
var _label: Label
var _outpost_active: bool = false
var _outpost_spawned: bool = false
var _gate_bodies: Array[Node] = []
var _mine_secured: bool = false
var _mine_wreck: MetalWreck
var _mine_pressure_cd: float = 0.0
var _interact_r: float = 110.0


func _ready() -> void:
	add_to_group("map_pois")
	monitoring = true
	monitorable = true
	collision_layer = 0
	collision_mask = 0
	_build_visual()
	if poi_type == "shortcut_gate":
		_build_gate_barrier()
	# rich_mine: wreck only after guards cleared


func _build_visual() -> void:
	var emoji := "📍"
	match poi_type:
		"rich_mine":
			emoji = "💰"
		"outpost":
			emoji = "🏚️"
		"shortcut_gate":
			emoji = "🚧"
	add_child(EmojiVisual.make_soft_pad(22.0, Color(0.2, 0.25, 0.15, 0.5)))
	_label = EmojiVisual.make_label(emoji, 30.0)
	add_child(_label)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 90.0
	shape.shape = circle
	add_child(shape)


func _build_gate_barrier() -> void:
	## Permanent wing walls + openable center plug so the path is sealed.
	## h: barrier along Y (blocks moving along X). v: barrier along X (blocks moving along Y).
	var wing := 220.0
	var thick := 36.0
	var gap := 70.0
	if gate_axis == "v":
		# Horizontal wall pieces (block north-south travel through path)
		_add_solid(Vector2(-(gap * 0.5 + wing * 0.5), 0), Vector2(wing, thick), true)
		_add_solid(Vector2(gap * 0.5 + wing * 0.5, 0), Vector2(wing, thick), true)
		_add_solid(Vector2.ZERO, Vector2(gap + 8.0, thick + 4.0), false)  # openable center
	else:
		# Vertical wall pieces (block east-west travel)
		_add_solid(Vector2(0, -(gap * 0.5 + wing * 0.5)), Vector2(thick, wing), true)
		_add_solid(Vector2(0, gap * 0.5 + wing * 0.5), Vector2(thick, wing), true)
		_add_solid(Vector2.ZERO, Vector2(thick + 4.0, gap + 8.0), false)


func _add_solid(local_pos: Vector2, size: Vector2, permanent: bool) -> void:
	var body := StaticBody2D.new()
	body.position = local_pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	var vis := Polygon2D.new()
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	vis.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
	])
	vis.color = Color(0.35, 0.28, 0.18, 0.95) if permanent else Color(0.55, 0.4, 0.2, 0.95)
	body.add_child(vis)
	add_child(body)
	if permanent:
		_gate_bodies.append(body)
	else:
		body.set_meta("gate_plug", true)
		_gate_bodies.append(body)


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var dist := global_position.distance_to(machine.global_position)
	if dist < 480.0 and not discovered:
		discovered = true
		_toast("发现：%s" % _display_name(), Color(0.85, 0.9, 0.5))
	match poi_type:
		"shortcut_gate":
			if dist <= _interact_r:
				_try_open_gate()
		"outpost":
			if dist <= _interact_r or _outpost_active:
				_tick_outpost(delta)
		"rich_mine":
			_tick_mine(machine, dist, delta)


func _display_name() -> String:
	if label_text != "":
		return label_text
	match poi_type:
		"rich_mine":
			return "高危矿堆"
		"outpost":
			return "废弃站"
		"shortcut_gate":
			return "捷径闸"
		_:
			return "兴趣点"


func _try_open_gate() -> void:
	if claimed:
		return
	if RunState.metal < gate_cost:
		return
	if not RunState.spend_metal(gate_cost):
		return
	claimed = true
	for b in _gate_bodies:
		if is_instance_valid(b) and b.get_meta("gate_plug", false):
			b.queue_free()
	if _label:
		_label.text = "✅"
	_toast("🚧 捷径闸已开启（-%d 金属）· 两侧翼墙仍在" % gate_cost, Color(0.6, 1.0, 0.7))


func _tick_outpost(_delta: float) -> void:
	if claimed:
		return
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave != null and wave.logic != null and wave.logic.state != WaveLogic.State.IDLE:
		return
	if _outpost_active:
		if _outpost_spawned and _guards_cleared():
			_claim_outpost()
		return
	_outpost_active = true
	_outpost_spawned = true
	_spawn_outpost_guards()
	_toast("🏚️ 废弃站重兵驻守！", Color(1.0, 0.55, 0.35))


func _spawn_outpost_guards() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var zmult := 1.0
	match zone_id:
		"b":
			zmult = 1.15
		"c":
			zmult = 1.35
		"d":
			zmult = 1.55
	# 6 units: mix of roles
	var jobs: Array = [
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.2 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.2 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": CUTTER, "hp": Balance.CUTTER_HP * 1.15 * zmult, "spd": Balance.CUTTER_SPEED, "dmg": Balance.CUTTER_DAMAGE * zmult, "iv": Balance.CUTTER_ATTACK_INTERVAL, "legs": true},
		{"scene": SPIT, "hp": Balance.SPITFIRE_HP * 1.1 * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false},
		{"scene": SPIT, "hp": Balance.SPITFIRE_HP * 1.1 * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false},
		{"scene": BRUTE if zone_id in ["c", "d"] else LEECH, "hp": (Balance.BRUTE_HP if zone_id in ["c", "d"] else Balance.LEECH_HP) * zmult, "spd": (Balance.BRUTE_SPEED if zone_id in ["c", "d"] else Balance.LEECH_SPEED), "dmg": (Balance.BRUTE_DAMAGE if zone_id in ["c", "d"] else Balance.LEECH_DAMAGE) * zmult, "iv": 1.2, "legs": false},
	]
	var offsets := [
		Vector2(100, 0), Vector2(-100, 30), Vector2(0, -110),
		Vector2(130, -80), Vector2(-120, -70), Vector2(40, 120),
	]
	for i in jobs.size():
		var job: Dictionary = jobs[i]
		var e: EnemyBase = (job["scene"] as PackedScene).instantiate() as EnemyBase
		e.setup(float(job["hp"]), float(job["spd"]), float(job["dmg"]), float(job["iv"]), bool(job["legs"]))
		e.is_ambient = true
		parent.add_child(e)
		e.global_position = global_position + offsets[i]
		e.mark_ambient()
		e._aggro = true
		e.add_to_group("outpost_guards")
		e.set_meta("outpost_id", get_instance_id())


func _tick_mine(machine: Machine, dist: float, delta: float) -> void:
	if not _mine_secured:
		if dist > _interact_r:
			return
		if not _outpost_spawned:
			_outpost_spawned = true
			_outpost_active = true
			_spawn_mine_guards()
			_toast("💰 高危矿区有守卫！先清场再采", Color(1.0, 0.7, 0.3))
			return
		if _guards_cleared():
			_secure_mine()
		return
	# Secured: harvest pressure while nearby
	if dist > 200.0:
		return
	_mine_pressure_cd -= delta
	if _mine_pressure_cd <= 0.0:
		_mine_pressure_cd = 9.0
		_spawn_mine_pressure()


func _spawn_mine_guards() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var zmult := 1.1
	match zone_id:
		"c":
			zmult = 1.3
		"d":
			zmult = 1.45
	var jobs: Array = [
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED * 1.05, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED * 1.05, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": SPIT, "hp": Balance.SPITFIRE_HP * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false},
		{"scene": LEECH, "hp": Balance.LEECH_HP * zmult, "spd": Balance.LEECH_SPEED, "dmg": Balance.LEECH_DAMAGE, "iv": 1.0, "legs": false},
	]
	if zone_id in ["c", "d"]:
		jobs.append({"scene": BRUTE, "hp": Balance.BRUTE_HP * 0.9 * zmult, "spd": Balance.BRUTE_SPEED, "dmg": Balance.BRUTE_DAMAGE * zmult, "iv": 1.3, "legs": false})
	var offsets := [Vector2(90, 20), Vector2(-90, 10), Vector2(20, -100), Vector2(-40, 90), Vector2(110, -60)]
	for i in jobs.size():
		var job: Dictionary = jobs[i]
		var e: EnemyBase = (job["scene"] as PackedScene).instantiate() as EnemyBase
		e.setup(float(job["hp"]), float(job["spd"]), float(job["dmg"]), float(job["iv"]), bool(job["legs"]))
		e.is_ambient = true
		parent.add_child(e)
		e.global_position = global_position + offsets[i % offsets.size()]
		e.mark_ambient()
		e._aggro = true
		e.add_to_group("outpost_guards")
		e.set_meta("outpost_id", get_instance_id())


func _secure_mine() -> void:
	_mine_secured = true
	_outpost_active = false
	_mine_wreck = MetalWreck.new()
	_mine_wreck.remaining = 55.0
	_mine_wreck.position = Vector2(36, 16)
	add_child(_mine_wreck)
	if _label:
		_label.text = "⛏️"
	_toast("💰 矿区肃清 · 可采集（约 55 金属，仍有增援）", Color(0.85, 0.9, 0.4))


func _spawn_mine_pressure() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave != null and wave.logic != null and wave.logic.state != WaveLogic.State.IDLE:
		return
	# Cap pressure adds
	var n := 0
	for e in get_tree().get_nodes_in_group("outpost_guards"):
		if is_instance_valid(e) and e.get_meta("outpost_id", 0) == get_instance_id():
			n += 1
	if n >= 3:
		return
	var scene: PackedScene = SPIT if randf() < 0.45 else SWEEPER
	var e2: EnemyBase = scene.instantiate() as EnemyBase
	e2.setup(Balance.SWEEPER_HP, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE, 1.0, false)
	if scene == SPIT:
		e2.setup(Balance.SPITFIRE_HP * 0.9, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE, Balance.SPITFIRE_ATTACK_INTERVAL, false)
	e2.is_ambient = true
	parent.add_child(e2)
	e2.global_position = global_position + Vector2(randf_range(-140, 140), randf_range(-140, 140))
	e2.mark_ambient()
	e2._aggro = true
	e2.add_to_group("outpost_guards")
	e2.set_meta("outpost_id", get_instance_id())


func _guards_cleared() -> bool:
	for n in get_tree().get_nodes_in_group("outpost_guards"):
		if not is_instance_valid(n):
			continue
		if n.get_meta("outpost_id", 0) == get_instance_id():
			return false
	return true


func _claim_outpost() -> void:
	if claimed:
		return
	claimed = true
	_outpost_active = false
	RunState.add_metal(outpost_reward)
	if _label:
		_label.text = "✅"
	_toast("🏚️ 废弃站肃清 +%d 金属" % outpost_reward, Color(0.7, 1.0, 0.6))


func _toast(msg: String, col: Color) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(msg, col, 1.7)
