class_name MapPoi
extends Area2D
## Map interest point: rich_mine | outpost | shortcut_gate | elite_cache

const EmojiVisual = preload("res://scripts/util/emoji_visual.gd")
const SWEEPER := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER := preload("res://scenes/run/enemies/cutter.tscn")
const SPIT := preload("res://scenes/run/enemies/spitfire.tscn")
const BRUTE := preload("res://scenes/run/enemies/brute.tscn")
const LEECH := preload("res://scenes/run/enemies/leech.tscn")
const SILENCER_SCENE := preload("res://scenes/run/enemies/silencer.tscn")
const CALLER_SCENE := preload("res://scenes/run/enemies/caller.tscn")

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
var _spawn_delay: float = -1.0
var _pending_kind: String = ""  # "outpost" | "mine"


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
		"elite_cache":
			emoji = "📦"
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
	## Corridor plug only (~96px openable center + short wings). Not a world divider.
	## Sits in short-corridor wall gaps left by WorldMap.WALL_SEGS; long routes stay open.
	## h: barrier along Y (blocks moving along X). v: barrier along X (blocks moving along Y).
	var wing := 80.0
	var thick := 44.0
	var gap := 96.0  # corridor plug width; no divider dependency
	if gate_axis == "v":
		# Horizontal wall pieces (block north-south travel through path)
		_add_solid(Vector2(-(gap * 0.5 + wing * 0.5), 0), Vector2(wing, thick), true)
		_add_solid(Vector2(gap * 0.5 + wing * 0.5, 0), Vector2(wing, thick), true)
		_add_solid(Vector2.ZERO, Vector2(gap + 4.0, thick + 6.0), false)  # openable center
	else:
		# Vertical wall pieces (block east-west travel)
		_add_solid(Vector2(0, -(gap * 0.5 + wing * 0.5)), Vector2(thick, wing), true)
		_add_solid(Vector2(0, gap * 0.5 + wing * 0.5), Vector2(thick, wing), true)
		_add_solid(Vector2.ZERO, Vector2(thick + 6.0, gap + 4.0), false)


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
	# Delayed spawn after warning toast — never pop on the player's face.
	if _spawn_delay >= 0.0:
		_spawn_delay -= delta
		if _spawn_delay <= 0.0:
			_spawn_delay = -1.0
			if _pending_kind == "outpost":
				_spawn_outpost_guards(machine)
			elif _pending_kind == "mine":
				_spawn_mine_guards(machine)
			_pending_kind = ""
	# Proximity only discovers + continues active fights. Starts require LMB try_interact.
	if _outpost_active and poi_type in ["outpost", "elite_cache", "rich_mine"]:
		if poi_type == "rich_mine":
			_tick_mine_active(machine, dist, delta)
		else:
			_tick_outpost_active(delta)


func _display_name() -> String:
	if label_text != "":
		return label_text
	match poi_type:
		"rich_mine":
			return "高危矿堆"
		"outpost":
			return "废弃站"
		"elite_cache":
			return "精英缓存"
		"shortcut_gate":
			return "捷径闸"
		_:
			return "兴趣点"


func interact_radius() -> float:
	return _interact_r


func can_interact() -> bool:
	if claimed:
		return false
	if poi_type == "rich_mine":
		return not _mine_secured and not _outpost_spawned and _pending_kind == ""
	if poi_type in ["outpost", "elite_cache"]:
		return not _outpost_active and not _outpost_spawned and _pending_kind == ""
	if poi_type == "shortcut_gate":
		return not claimed
	return false


func interact_hint() -> String:
	match poi_type:
		"rich_mine":
			return "肃清高危矿区"
		"outpost":
			return "攻占废弃站"
		"elite_cache":
			return "开启精英缓存（高危）"
		"shortcut_gate":
			return "付费开闸（%d 金属）" % gate_cost
		_:
			return "互动"


## Called by CommandSystem on LMB.
func try_interact() -> bool:
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return false
	if global_position.distance_to(machine.global_position) > _interact_r:
		return false
	if not can_interact():
		return false
	match poi_type:
		"shortcut_gate":
			return _try_open_gate()
		"outpost", "elite_cache":
			return _begin_outpost()
		"rich_mine":
			return _begin_mine()
	return false


func _try_open_gate() -> bool:
	if claimed:
		return false
	if RunState.metal < gate_cost:
		_toast("金属不足（需要 %d）" % gate_cost, Color(1.0, 0.6, 0.4))
		return true
	if not RunState.spend_metal(gate_cost):
		return true
	claimed = true
	for b in _gate_bodies:
		if is_instance_valid(b) and b.get_meta("gate_plug", false):
			b.queue_free()
	if _label:
		_label.text = "✅"
	_toast("🚧 干道闸开启 · 捷径打通（-%d 金属）" % gate_cost, Color(0.6, 1.0, 0.7))
	return true


func _begin_outpost() -> bool:
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave != null and wave.logic != null and wave.logic.state != WaveLogic.State.IDLE:
		_toast("信标波次中无法攻占", Color(1.0, 0.7, 0.4))
		return true
	_outpost_active = true
	_outpost_spawned = true
	_pending_kind = "outpost"
	_spawn_delay = 0.85
	# Elite lead on elite_cache always; zone a non-elite outpost is light-only.
	var has_elite_pack := poi_type == "elite_cache" or zone_id != "a"
	if poi_type == "elite_cache":
		_toast("📦 精英缓存启动防护！兴趣点 · 精英护卫", Color(1.0, 0.75, 0.3))
	elif has_elite_pack:
		_toast("🏚️ 废弃站警戒！兴趣点 · 精英护卫", Color(1.0, 0.55, 0.35))
	else:
		_toast("🏚️ 废弃站警戒！敌人正在集结…", Color(1.0, 0.55, 0.35))
	return true


func _begin_mine() -> bool:
	_outpost_spawned = true
	_outpost_active = true
	_pending_kind = "mine"
	_spawn_delay = 0.85
	_toast("💰 高危矿区警戒！守卫正在接近…", Color(1.0, 0.7, 0.3))
	return true


func _tick_outpost_active(_delta: float) -> void:
	if claimed:
		return
	if _outpost_spawned and _pending_kind == "" and _guards_cleared():
		_claim_outpost()


func _zone_mult() -> float:
	var zmult := 1.0
	match zone_id:
		"b":
			zmult = 1.15
		"c":
			zmult = 1.35
		"d":
			zmult = 1.55
	# Active beacon repair escalates event fights.
	zmult *= 1.0 + AmbientSpawnLogic.escalation(RunState.repair) * 0.45
	return zmult


func _spawn_outpost_guards(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var zmult := _zone_mult()
	var elite := poi_type == "elite_cache"
	var jobs: Array = []
	# Zone A non-elite outpost: light pack without special (tutorial safety).
	if zone_id == "a" and not elite:
		jobs.append({"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false})
		jobs.append({"scene": SPIT, "hp": Balance.SPITFIRE_HP * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false})
		for i in jobs.size():
			_spawn_guard(parent, machine, jobs[i], i, jobs.size())
		return
	# Lead elite by zone: silencer on b outposts; caller on c/d and all elite_cache.
	if zone_id in ["c", "d"] or elite:
		jobs.append({
			"scene": CALLER_SCENE,
			"hp": Balance.CALLER_HP * 1.1 * zmult,
			"spd": Balance.CALLER_SPEED,
			"dmg": Balance.CALLER_DAMAGE * zmult,
			"iv": Balance.CALLER_ATTACK_INTERVAL,
			"legs": false,
		})
	else:
		# Zone b (and any other non-c/d non-elite outpost): silencer teach pack.
		jobs.append({
			"scene": SILENCER_SCENE,
			"hp": Balance.SILENCER_HP * zmult,
			"spd": Balance.SILENCER_SPEED,
			"dmg": Balance.SILENCER_DAMAGE * zmult,
			"iv": Balance.SILENCER_ATTACK_INTERVAL,
			"legs": false,
		})
	# 2–4 guards (not 8+ trash)
	jobs.append({"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false})
	jobs.append({"scene": SPIT, "hp": Balance.SPITFIRE_HP * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false})
	if elite or zone_id in ["c", "d"]:
		jobs.append({"scene": CUTTER, "hp": Balance.CUTTER_HP * zmult, "spd": Balance.CUTTER_SPEED, "dmg": Balance.CUTTER_DAMAGE * zmult, "iv": Balance.CUTTER_ATTACK_INTERVAL, "legs": true})
	if elite and AmbientSpawnLogic.escalation(RunState.repair) >= 0.5:
		jobs.append({"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.2 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false})
	for i in jobs.size():
		_spawn_guard(parent, machine, jobs[i], i, jobs.size())


func _tick_mine_active(machine: Machine, dist: float, delta: float) -> void:
	if not _mine_secured:
		if _pending_kind == "" and _guards_cleared():
			_secure_mine()
		return
	if dist > 200.0:
		return
	_mine_pressure_cd -= delta
	if _mine_pressure_cd <= 0.0:
		var esc := AmbientSpawnLogic.escalation(RunState.repair)
		_mine_pressure_cd = lerpf(9.0, 4.2, esc)
		_spawn_mine_pressure(machine)


func _spawn_mine_guards(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var zmult := _zone_mult()
	var jobs: Array = [
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED * 1.05, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED * 1.05, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false},
		{"scene": SPIT, "hp": Balance.SPITFIRE_HP * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false},
		{"scene": LEECH, "hp": Balance.LEECH_HP * zmult, "spd": Balance.LEECH_SPEED, "dmg": Balance.LEECH_DAMAGE, "iv": 1.0, "legs": false},
	]
	if zone_id in ["c", "d"] or AmbientSpawnLogic.escalation(RunState.repair) >= 0.55:
		jobs.append({"scene": BRUTE, "hp": Balance.BRUTE_HP * 0.9 * zmult, "spd": Balance.BRUTE_SPEED, "dmg": Balance.BRUTE_DAMAGE * zmult, "iv": 1.3, "legs": false})
	for i in jobs.size():
		_spawn_guard(parent, machine, jobs[i], i, jobs.size())


## Spawn around the POI but never closer than ~300px to the player.
func _spawn_away_pos(machine: Node2D, index: int, total: int) -> Vector2:
	var away := global_position - machine.global_position
	if away.length_squared() < 100.0:
		away = Vector2.RIGHT.rotated(float(index) * 0.9)
	var base_ang := away.normalized().angle()
	var spread := (float(index) + 0.5) / float(maxi(total, 1)) - 0.5
	var ang := base_ang + spread * PI * 1.1
	var dist := 320.0 + float(index % 3) * 45.0
	return machine.global_position + Vector2(cos(ang), sin(ang)) * dist


func _spawn_guard(parent: Node, machine: Node2D, job: Dictionary, index: int, total: int) -> void:
	var e: EnemyBase = (job["scene"] as PackedScene).instantiate() as EnemyBase
	e.setup(float(job["hp"]), float(job["spd"]), float(job["dmg"]), float(job["iv"]), bool(job["legs"]))
	e.is_ambient = true
	parent.add_child(e)
	e.global_position = _spawn_away_pos(machine, index, total)
	e.mark_ambient()
	e.arm_event_spawn(1.15)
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


func _spawn_mine_pressure(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave != null and wave.logic != null and wave.logic.state != WaveLogic.State.IDLE:
		return
	var n := 0
	for e in get_tree().get_nodes_in_group("outpost_guards"):
		if is_instance_valid(e) and e.get_meta("outpost_id", 0) == get_instance_id():
			n += 1
	if n >= 3:
		return
	var scene: PackedScene = SPIT if randf() < 0.45 else SWEEPER
	var job := {
		"scene": scene,
		"hp": Balance.SWEEPER_HP if scene != SPIT else Balance.SPITFIRE_HP * 0.9,
		"spd": Balance.SWEEPER_SPEED * 1.05 if scene != SPIT else Balance.SPITFIRE_SPEED,
		"dmg": Balance.SWEEPER_DAMAGE if scene != SPIT else Balance.SPITFIRE_DAMAGE,
		"iv": 1.0 if scene != SPIT else Balance.SPITFIRE_ATTACK_INTERVAL,
		"legs": false,
	}
	_spawn_guard(parent, machine, job, randi() % 5, 5)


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
	if poi_type == "elite_cache":
		var granted: Dictionary = _grant_elite_buff()
		if not granted.is_empty():
			var icon := str(granted.get("emoji", "✨"))
			var nm := str(granted.get("name", "协议"))
			var desc := str(granted.get("description", ""))
			if desc != "":
				_toast("📦 +%d 金属 · %s「%s」· %s" % [outpost_reward, icon, nm, desc], Color(1.0, 0.85, 0.4))
			else:
				_toast("📦 +%d 金属 · 获得协议 %s「%s」" % [outpost_reward, icon, nm], Color(1.0, 0.85, 0.4))
		else:
			_toast("📦 精英缓存开启 +%d 金属" % outpost_reward, Color(1.0, 0.85, 0.4))
	else:
		_toast("🏚️ 废弃站肃清 +%d 金属" % outpost_reward, Color(0.7, 1.0, 0.6))


## Returns {name, emoji, description} of granted protocol, or {} if none.
func _grant_elite_buff() -> Dictionary:
	var entries: Array = RunBuffs.load_pool_entries()
	if entries.is_empty():
		return {}
	# Prefer rare/epic if available
	var pool: Array = []
	for e in entries:
		var r := int(e.get("rarity", 0))
		if r >= 1:
			pool.append(e)
	if pool.is_empty():
		pool = entries
	var pick: Dictionary = pool[randi() % pool.size()]
	var def: BuffDef = pick.get("def") as BuffDef
	if def == null:
		def = RunBuffs.get_def(pick.get("id", &"") as StringName)
	if def == null:
		return {}
	RunBuffs.apply_buff_def(def)
	return {
		"name": def.display_name if def.display_name != "" else String(def.id),
		"emoji": def.emoji if def.emoji != "" else "✨",
		"description": def.description,
	}


func _toast(msg: String, col: Color) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(msg, col, 1.7)
