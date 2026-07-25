class_name MapPoi
extends Area2D
## Map interest point: rich_mine | outpost | shortcut_gate

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")

@export var poi_type: String = "rich_mine"
@export var zone_id: String = "a"
@export var gate_cost: int = 18
@export var outpost_reward: int = 28
@export var label_text: String = ""

var discovered: bool = false
var claimed: bool = false
var _label: Label
var _outpost_active: bool = false
var _outpost_spawned: bool = false
var _gate_body: StaticBody2D


func _ready() -> void:
	add_to_group("map_pois")
	monitoring = true
	monitorable = true
	collision_layer = 0
	collision_mask = 0
	_build_visual()
	if poi_type == "shortcut_gate":
		_build_gate_blocker()
	if poi_type == "rich_mine":
		_spawn_rich_wreck()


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
	circle.radius = 72.0
	shape.shape = circle
	add_child(shape)


func _spawn_rich_wreck() -> void:
	var wreck := MetalWreck.new()
	wreck.remaining = 90.0
	wreck.position = Vector2(40, 20)
	add_child(wreck)


func _build_gate_blocker() -> void:
	_gate_body = StaticBody2D.new()
	_gate_body.collision_layer = 1
	_gate_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(120, 28)
	shape.shape = rect
	_gate_body.add_child(shape)
	var vis := Polygon2D.new()
	vis.color = Color(0.45, 0.35, 0.2, 0.9)
	vis.polygon = PackedVector2Array([
		Vector2(-60, -14), Vector2(60, -14), Vector2(60, 14), Vector2(-60, 14)
	])
	_gate_body.add_child(vis)
	add_child(_gate_body)


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var dist := global_position.distance_to(machine.global_position)
	if dist < 420.0 and not discovered:
		discovered = true
		_toast("发现：%s" % _display_name(), Color(0.85, 0.9, 0.5))
	if dist > 100.0:
		return
	match poi_type:
		"shortcut_gate":
			_try_open_gate()
		"outpost":
			_tick_outpost(delta)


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
	if claimed or _gate_body == null:
		return
	if RunState.metal < gate_cost:
		return
	if not RunState.spend_metal(gate_cost):
		return
	claimed = true
	_gate_body.queue_free()
	_gate_body = null
	if _label:
		_label.text = "✅"
	_toast("🚧 捷径闸已开启（-%d 金属）" % gate_cost, Color(0.6, 1.0, 0.7))


func _tick_outpost(_delta: float) -> void:
	if claimed:
		return
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave != null and wave.logic != null:
		if wave.logic.state != WaveLogic.State.IDLE:
			return
	if _outpost_active:
		if _outpost_spawned and _outpost_cleared():
			_claim_outpost()
		return
	# Start outpost skirmish
	_outpost_active = true
	_outpost_spawned = true
	_spawn_outpost_guards()
	_toast("🏚️ 废弃站警戒！清除守卫", Color(1.0, 0.6, 0.4))


func _spawn_outpost_guards() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	const SWEEPER := preload("res://scenes/run/enemies/sweeper.tscn")
	const SPIT := preload("res://scenes/run/enemies/spitfire.tscn")
	var offsets := [Vector2(80, 0), Vector2(-80, 40), Vector2(0, -90)]
	for i in 3:
		var scene: PackedScene = SPIT if i == 2 else SWEEPER
		var e: EnemyBase = scene.instantiate() as EnemyBase
		e.setup(Balance.SWEEPER_HP * 0.9, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * 0.9, 1.0, false)
		if i == 2:
			e.setup(Balance.SPITFIRE_HP, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE, Balance.SPITFIRE_ATTACK_INTERVAL, false)
		e.is_ambient = true
		parent.add_child(e)
		e.global_position = global_position + offsets[i]
		e.mark_ambient()
		e._aggro = true
		e.add_to_group("outpost_guards")
		e.set_meta("outpost_id", get_instance_id())


func _outpost_cleared() -> bool:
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
		hud.show_toast(msg, col, 1.6)
