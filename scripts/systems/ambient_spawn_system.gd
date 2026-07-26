class_name AmbientSpawnSystem
extends Node
## Maintains light roaming enemies per zone while exploring.
## Clears ambient when a beacon wave prepare starts so wave clear stays clean.

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER_SCENE := preload("res://scenes/run/enemies/cutter.tscn")
const LEECH_SCENE := preload("res://scenes/run/enemies/leech.tscn")
const BRUTE_SCENE := preload("res://scenes/run/enemies/brute.tscn")
const SPITFIRE_SCENE := preload("res://scenes/run/enemies/spitfire.tscn")
const CHARGER_SCENE := preload("res://scenes/run/enemies/charger.tscn")

const REFILL_INTERVAL := 3.5
const MIN_SPAWN_DIST := 420.0
const MAX_SPAWN_DIST := 780.0

var _refill_cd: float = 1.0
var _rng := RandomNumberGenerator.new()
var _was_wave_hot: bool = false


func _ready() -> void:
	add_to_group("ambient_spawn_system")
	_rng.randomize()


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var wave_hot := _wave_is_hot()
	if wave_hot and not _was_wave_hot:
		clear_ambient()
	_was_wave_hot = wave_hot
	if wave_hot:
		return
	_refill_cd -= delta
	if _refill_cd > 0.0:
		return
	_refill_cd = REFILL_INTERVAL
	_refill_all_zones()


func clear_ambient() -> void:
	for n in get_tree().get_nodes_in_group("ambient_enemies"):
		if not is_instance_valid(n):
			continue
		# Keep outpost / mine event guards through beacon prepare.
		if n.is_in_group("outpost_guards"):
			continue
		n.queue_free()


func _wave_is_hot() -> bool:
	var wave := get_tree().get_first_node_in_group("wave_system") as WaveSystem
	if wave == null or wave.logic == null:
		return false
	var st: WaveLogic.State = wave.logic.state
	return st == WaveLogic.State.PREPARE or st == WaveLogic.State.COMBAT


func _refill_all_zones() -> void:
	var active := _active_zone_id()
	var repair := RunState.repair
	var elapsed := RunState.elapsed
	var loot := AmbientSpawnLogic.metal_gained_from_run()
	var global_n := _count_ambient()
	var gcap := AmbientSpawnLogic.global_cap(repair, active, elapsed, loot)
	if global_n >= gcap:
		return
	# Prefer refilling the active beacon zone first under pressure.
	var order: Array = [active, "a", "b", "c", "d"]
	var seen: Dictionary = {}
	for zid in order:
		var zs := str(zid)
		if seen.has(zs) or zs == "":
			continue
		seen[zs] = true
		var in_z := _count_ambient_in_zone(zs)
		var need := AmbientSpawnLogic.needed_in_zone(zs, in_z, global_n, active, repair, elapsed, loot)
		if need <= 0:
			continue
		# Active zone under pressure: allow 2 spawns per tick.
		var batch := 2 if zs == active and AmbientSpawnLogic.escalation(repair, elapsed, loot) >= 0.5 else 1
		for _i in batch:
			if need <= 0 or global_n >= gcap:
				break
			if _spawn_one(zs):
				global_n += 1
				need -= 1
		if global_n >= gcap:
			return


func _active_zone_id() -> String:
	var bs := get_tree().get_first_node_in_group("beacon_system") as BeaconSystem
	if bs == null:
		return "a"
	var id := bs.get_logic().active_id
	return id if id != "" else "a"


func _count_ambient() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("ambient_enemies"):
		if is_instance_valid(e):
			n += 1
	return n


func _count_ambient_in_zone(zone_id: String) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("ambient_enemies"):
		if not is_instance_valid(e):
			continue
		var node := e as Node2D
		if node == null:
			continue
		if AmbientSpawnLogic.zone_at(node.global_position) == zone_id:
			n += 1
	return n


func _spawn_one(zone_id: String) -> bool:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent().get_parent()
	if parent == null:
		return false
	var machine := get_tree().get_first_node_in_group("machine") as Node2D
	var pos := _pick_spawn_pos(zone_id, machine)
	var kind := AmbientSpawnLogic.pick_kind(zone_id, _rng)
	var scene: PackedScene = SWEEPER_SCENE
	var prefer_legs := false
	var hp := Balance.SWEEPER_HP * 0.85
	var spd := Balance.SWEEPER_SPEED * 0.9
	var dmg := Balance.SWEEPER_DAMAGE * 0.85
	var interval := Balance.SWEEPER_ATTACK_INTERVAL
	if kind == 1:
		scene = CUTTER_SCENE
		prefer_legs = true
		hp = Balance.CUTTER_HP * 0.85
		spd = Balance.CUTTER_SPEED * 0.9
		dmg = Balance.CUTTER_DAMAGE * 0.85
		interval = Balance.CUTTER_ATTACK_INTERVAL
	elif kind == 2:
		scene = LEECH_SCENE
		hp = Balance.LEECH_HP * 0.85
		spd = Balance.LEECH_SPEED * 0.9
		dmg = Balance.LEECH_DAMAGE
		interval = Balance.LEECH_ATTACK_INTERVAL
	elif kind == 3:
		scene = BRUTE_SCENE
		hp = Balance.BRUTE_HP * 0.85
		spd = Balance.BRUTE_SPEED * 0.9
		dmg = Balance.BRUTE_DAMAGE * 0.9
		interval = Balance.BRUTE_ATTACK_INTERVAL
	elif kind == 4:
		scene = SPITFIRE_SCENE
		hp = Balance.SPITFIRE_HP * 0.85
		spd = Balance.SPITFIRE_SPEED * 0.9
		dmg = Balance.SPITFIRE_DAMAGE * 0.9
		interval = Balance.SPITFIRE_ATTACK_INTERVAL
	elif kind == 8:
		scene = CHARGER_SCENE
		hp = Balance.CHARGER_HP * 0.85
		spd = Balance.CHARGER_SPEED * 0.9
		dmg = Balance.CHARGER_DAMAGE * 0.9
		interval = Balance.CHARGER_ATTACK_INTERVAL
	var e: EnemyBase = scene.instantiate() as EnemyBase
	if e == null:
		return false
	e.setup(hp, spd, dmg, interval, prefer_legs)
	e.is_ambient = true
	parent.add_child(e)
	e.global_position = pos
	e.mark_ambient()
	return true


func _zone_center(zone_id: String) -> Vector2:
	return WorldMap.zone_center(zone_id)


func _pick_spawn_pos(zone_id: String, machine: Node2D) -> Vector2:
	var center: Vector2 = _zone_center(zone_id)
	var half := WorldMap.MAP_HALF - 100.0
	var fallback := center + Vector2(80.0, 0.0)
	for _try in 24:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(180.0, 520.0)
		var pos := center + Vector2(cos(ang), sin(ang)) * dist
		pos.x = clampf(pos.x, -half, half)
		pos.y = clampf(pos.y, -half, half)
		if not WorldMap._point_in_walkable(pos):
			continue
		if machine == null:
			return pos
		var d := pos.distance_to(machine.global_position)
		if d >= MIN_SPAWN_DIST and d <= MAX_SPAWN_DIST + 400.0:
			return pos
		# If machine is far from this zone, spawn near zone center regardless
		if machine.global_position.distance_to(center) > 900.0:
			return pos
		fallback = pos
	if WorldMap._point_in_walkable(fallback):
		return fallback
	return WorldMap._walkable_near(center + Vector2(_rng.randf_range(-200, 200), _rng.randf_range(-200, 200)), center)
