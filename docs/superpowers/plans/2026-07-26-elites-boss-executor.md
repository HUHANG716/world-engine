# Elites + Clearance Executor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship 2 elites (Silencer aura, Caller summons) and 1 multi-phase boss (Clearance Executor on C/D final pulse) so combat is priority + telegraph, not only trash swarms.

**Architecture:** Pure spawn/plan helpers live on `WaveLogic` (unit-tested). New enemy scripts extend `EnemyBase` with `is_elite` / `is_boss`. Silencer suppression is a static/tree query used by `TurretSystem`. Caller enqueues trash via scene instantiate + group. Executor owns phase state machine and cone/core-lock skills. `WaveSystem` / `map_poi` only enqueue/spawn; no ambient elites in v1.

**Tech Stack:** Godot 4.3+/4.7, GDScript, GUT

**Spec:** `docs/superpowers/specs/2026-07-26-elites-boss-executor-design.md`

## Global Constraints

- Zone **A**: no elites, no boss (tutorial intact)
- Zone **B+**: silencer only (0–1 per eligible pulse); no boss
- Zone **C/D**: caller mid-pulse; boss on **final pulse only**
- ≤1 elite per pulse; ≤1 boss per combat
- When elite/boss present on a pulse, trash counts × **0.85**
- Chinese toasts/banners; no dedicated boss HP chrome (banner + phase toast)
- Ambient map: **no** silencer/caller/boss
- Follow existing enemy scene pattern (`CharacterBody2D` + `EnemyBase` + emoji label)
- GUT: `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit`

## File map

| Path | Role |
|------|------|
| `data/balance.gd` | Elite/boss numeric constants |
| `scripts/enemy/enemy_base.gd` | `is_elite`, `is_boss`, visual scale, death hooks |
| `scripts/enemy/silencer.gd` + `scenes/run/enemies/silencer.tscn` | Silence aura elite |
| `scripts/enemy/caller.gd` + `scenes/run/enemies/caller.tscn` | Summon elite |
| `scripts/enemy/executor.gd` + `scenes/run/enemies/executor.tscn` | Multi-phase boss |
| `scripts/combat/cone_attack.gd` (optional helper) | Cone telegraph + hit query |
| `scripts/systems/wave_logic.gd` | `elite_kind_for_pulse`, `boss_on_final_pulse`, trash scale |
| `scripts/systems/wave_system.gd` | kinds 5/6/7 spawn + dampening |
| `scripts/systems/turret_system.gd` | Silence cooldown mult |
| `scripts/world/map_poi.gd` | Outpost/cache: 1 elite + 2–4 guards |
| `ui/hud.gd` | Boss phase strip (optional thin); reuse toast/banner |
| `tests/unit/test_wave_elite_plan.gd` | Pure plan tests |
| `tests/unit/test_silencer_aura.gd` | Aura mult helper |
| `tests/unit/test_executor_phases.gd` | Phase thresholds pure |

---

### Task 1: Balance constants + WaveLogic elite/boss plan (pure TDD)

**Files:**
- Modify: `data/balance.gd` (append after SPITFIRE_*/AMBIENT_*)
- Modify: `scripts/systems/wave_logic.gd`
- Create: `tests/unit/test_wave_elite_plan.gd`

**Interfaces:**
- Produces: Balance constants listed in Step 3
- Produces: `WaveLogic.elite_kind_for_pulse(zone_id: String, pulse_index: int, pulse_count: int) -> int`
  - Returns kind code: `0` none, `5` silencer, `6` caller (match WaveSystem kinds)
- Produces: `WaveLogic.boss_on_final_pulse(zone_id: String) -> bool`
- Produces: `WaveLogic.trash_scale_for_special(has_elite: bool, has_boss: bool) -> float` → `0.85` if either, else `1.0`

- [ ] **Step 1: Write failing tests**

```gdscript
extends GutTest

func test_no_elite_on_zone_a() -> void:
	var plan := WaveLogic.pulse_plan("a")
	for i in plan.size():
		assert_eq(WaveLogic.elite_kind_for_pulse("a", i, plan.size()), 0)

func test_silencer_on_b_last_pulse() -> void:
	var plan := WaveLogic.pulse_plan("b")
	var last := plan.size() - 1
	assert_eq(WaveLogic.elite_kind_for_pulse("b", last, plan.size()), 5)
	# first pulse no elite
	assert_eq(WaveLogic.elite_kind_for_pulse("b", 0, plan.size()), 0)

func test_caller_on_c_mid_pulse() -> void:
	var plan := WaveLogic.pulse_plan("c")
	# mid index 1 of 3 → caller
	assert_eq(WaveLogic.elite_kind_for_pulse("c", 1, plan.size()), 6)
	assert_eq(WaveLogic.elite_kind_for_pulse("c", 0, plan.size()), 0)

func test_boss_only_c_d() -> void:
	assert_false(WaveLogic.boss_on_final_pulse("a"))
	assert_false(WaveLogic.boss_on_final_pulse("b"))
	assert_true(WaveLogic.boss_on_final_pulse("c"))
	assert_true(WaveLogic.boss_on_final_pulse("d"))

func test_trash_scale() -> void:
	assert_almost_eq(WaveLogic.trash_scale_for_special(false, false), 1.0, 0.001)
	assert_almost_eq(WaveLogic.trash_scale_for_special(true, false), 0.85, 0.001)
	assert_almost_eq(WaveLogic.trash_scale_for_special(false, true), 0.85, 0.001)
```

- [ ] **Step 2: Run tests — expect FAIL**

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wave_elite -gexit
```

Expected: missing methods / parse errors.

- [ ] **Step 3: Add Balance constants**

```gdscript
# Elites / boss (2026-07-26)
const SILENCER_HP := 77.0          # ~2.2× spitfire 35
const SILENCER_SPEED := 52.0
const SILENCER_DAMAGE := 6.0
const SILENCER_ATTACK_INTERVAL := 1.3
const SILENCER_AURA_RADIUS := 200.0
const SILENCER_COOLDOWN_MULT := 2.0

const CALLER_HP := 42.0            # fragile
const CALLER_SPEED := 48.0
const CALLER_DAMAGE := 4.0
const CALLER_ATTACK_INTERVAL := 1.4
const CALLER_SUMMON_INTERVAL := 7.0
const CALLER_SUMMON_WINDUP := 0.6
const CALLER_SUMMON_COUNT := 2
const CALLER_MAX_LIVE_SUMMONS := 5

const EXECUTOR_HP := 1000.0        # ~9× brute 110
const EXECUTOR_SPEED := 38.0
const EXECUTOR_DAMAGE := 18.0
const EXECUTOR_ATTACK_INTERVAL := 2.2
const EXECUTOR_CONE_RANGE := 160.0
const EXECUTOR_CONE_HALF_ANGLE := 0.55  # radians
const EXECUTOR_CONE_WINDUP := 0.55
const EXECUTOR_CORE_LOCK_INTERVAL := 4.5
const EXECUTOR_CORE_LOCK_DAMAGE := 6.0
const EXECUTOR_PHASE2_DR := 0.5       # damage taken mult during reinforce windup window
const EXECUTOR_KILL_METAL := 20
const SPECIAL_TRASH_SCALE := 0.85
```

- [ ] **Step 4: Implement WaveLogic helpers**

```gdscript
## kind: 0 none, 5 silencer, 6 caller
static func elite_kind_for_pulse(zone_id: String, pulse_index: int, pulse_count: int) -> int:
	if zone_id == "a" or pulse_count <= 0:
		return 0
	var last := pulse_count - 1
	match zone_id:
		"b":
			return 5 if pulse_index == last else 0
		"c", "d":
			# Mid pulse (index 1 when ≥3 pulses); else last-1 if only 2
			if pulse_count >= 3 and pulse_index == 1:
				return 6
			if pulse_count == 2 and pulse_index == 0:
				return 6
			return 0
		_:
			return 0


static func boss_on_final_pulse(zone_id: String) -> bool:
	return zone_id == "c" or zone_id == "d"


static func trash_scale_for_special(has_elite: bool, has_boss: bool) -> float:
	if has_elite or has_boss:
		return Balance.SPECIAL_TRASH_SCALE
	return 1.0
```

- [ ] **Step 5: Run tests — expect PASS**

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wave_elite -gexit
```

- [ ] **Step 6: Commit**

```bash
git add data/balance.gd scripts/systems/wave_logic.gd tests/unit/test_wave_elite_plan.gd
git commit -m "feat: wave elite/boss plan helpers and balance anchors"
```

---

### Task 2: EnemyBase elite/boss flags + visual scale

**Files:**
- Modify: `scripts/enemy/enemy_base.gd`

**Interfaces:**
- Produces: `var is_elite: bool = false`, `var is_boss: bool = false`
- Produces: `func mark_elite() -> void`, `func mark_boss() -> void` (set flag, scale emoji ~1.35 / ~1.75, add groups `elites` / `bosses`)
- Produces: `func on_elite_or_boss_death() -> void` virtual no-op (override in subclasses for toast/metal)
- Modify `take_damage` death path: call `on_elite_or_boss_death()` before `queue_free` when elite/boss

- [ ] **Step 1: Implement flags**

```gdscript
var is_elite: bool = false
var is_boss: bool = false

func mark_elite() -> void:
	is_elite = true
	if not is_in_group("elites"):
		add_to_group("elites")
	_apply_rank_visual(1.35)

func mark_boss() -> void:
	is_boss = true
	is_elite = false
	if not is_in_group("bosses"):
		add_to_group("bosses")
	_apply_rank_visual(1.75)

func _apply_rank_visual(scale_mul: float) -> void:
	if _emoji_label:
		_emoji_label.scale = Vector2(scale_mul, scale_mul)
		# re-apply after emoji create in _ready — call from mark_* after add_child

func on_elite_or_boss_death() -> void:
	pass
```

In `take_damage` when `hp <= 0.0`:

```gdscript
if is_elite or is_boss:
	on_elite_or_boss_death()
```

- [ ] **Step 2: Manual sanity** — no automated test required if plan tests cover ranks via scenes later; optional smoke: instantiate EnemyBase in gut with mark_elite and assert group.

Optional gut:

```gdscript
func test_mark_elite_adds_group() -> void:
	var e := EnemyBase.new()
	add_child_autofree(e)
	e.mark_elite()
	assert_true(e.is_elite)
	assert_true(e.is_in_group("elites"))
```

- [ ] **Step 3: Commit**

```bash
git add scripts/enemy/enemy_base.gd
git commit -m "feat: enemy elite/boss rank flags and death hook"
```

---

### Task 3: Silencer + turret silence mult

**Files:**
- Create: `scripts/enemy/silencer.gd`
- Create: `scenes/run/enemies/silencer.tscn` (copy spitfire.tscn structure; script + emoji 🔇; collision radius ~12)
- Modify: `scripts/systems/turret_system.gd`
- Create: `tests/unit/test_silencer_aura.gd` (pure static helper on Silencer or small RefCounted)

**Interfaces:**
- Produces: `class_name Silencer extends EnemyBase`
- Produces: `Silencer.cooldown_mult_at(world_pos: Vector2, tree: SceneTree) -> float`  
  (1.0 if no silencer covers pos; else `Balance.SILENCER_COOLDOWN_MULT`)
- TurretSystem: after computing base cooldown write, multiply by silence mult at turret origin

- [ ] **Step 1: Failing pure test**

```gdscript
extends GutTest

func test_level_default_mult_without_tree() -> void:
	# Helper with empty silencers list
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2.ZERO, [], 200.0, 2.0), 1.0, 0.001)

func test_inside_aura() -> void:
	var sils: Array[Vector2] = [Vector2(0, 0)]
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2(100, 0), sils, 200.0, 2.0), 2.0, 0.001)

func test_outside_aura() -> void:
	var sils: Array[Vector2] = [Vector2(0, 0)]
	assert_almost_eq(Silencer.cooldown_mult_from_positions(Vector2(300, 0), sils, 200.0, 2.0), 1.0, 0.001)
```

- [ ] **Step 2: Implement silencer.gd**

```gdscript
class_name Silencer
extends EnemyBase
## Elite: turret silence aura.

var _ring: Line2D  # or Polygon2D circle approximation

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
```

Use default `EnemyBase` chase/melee for body damage (light).

- [ ] **Step 3: TurretSystem hook**

Where cooldown is set (`_cooldowns[cell] = view.def.turret_cooldown * RunBuffs.turret_cooldown_mult()`), change to:

```gdscript
var silence := Silencer.cooldown_mult_at(origin, get_tree())
_cooldowns[cell] = view.def.turret_cooldown * RunBuffs.turret_cooldown_mult() * silence
```

- [ ] **Step 4: Create silencer.tscn** (mirror spitfire.tscn; script path; emoji 🔇)

- [ ] **Step 5: Run tests**

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_silencer -gexit
```

- [ ] **Step 6: Commit**

```bash
git add scripts/enemy/silencer.gd scenes/run/enemies/silencer.tscn scripts/systems/turret_system.gd tests/unit/test_silencer_aura.gd
git commit -m "feat: silencer elite with turret silence aura"
```

---

### Task 4: WaveSystem spawn silencer + trash dampening plumbing

**Files:**
- Modify: `scripts/systems/wave_system.gd`

**Interfaces:**
- Consumes: `WaveLogic.elite_kind_for_pulse`, `boss_on_final_pulse`, `trash_scale_for_special`
- Kind **5** = silencer scene
- Track `_pulse_index` while dequeuing pulses

- [ ] **Step 1: Add state + scene**

```gdscript
const SILENCER_SCENE := preload("res://scenes/run/enemies/silencer.tscn")
var _pulse_index: int = 0
```

In `_begin_combat_spawns`:

```gdscript
_pulse_index = 0
```

- [ ] **Step 2: Modify `_tick_pulses_and_queue`**

When firing a pulse, pass index:

```gdscript
_enqueue_pulse(_pulse_power, _pulse_diff, frac, _pulse_index, _pulses.size() + 1)
# careful: after remove_at(0), remaining = old_count-1; total plan size needed
```

Better: store `_pulse_plan_total` at begin:

```gdscript
_pulses = WaveLogic.pulse_plan(...).duplicate(true)
_pulse_plan_total = _pulses.size()
_pulse_index = 0
# on fire:
_enqueue_pulse(..., _pulse_index, _pulse_plan_total)
_pulse_index += 1
```

- [ ] **Step 3: `_enqueue_pulse` signature**

```gdscript
func _enqueue_pulse(power: float, diff: Dictionary, fraction: float, pulse_index: int, pulse_count: int) -> void:
	var zone := _active_zone_id()
	var elite_kind := WaveLogic.elite_kind_for_pulse(zone, pulse_index, pulse_count)
	var has_boss := pulse_index == pulse_count - 1 and WaveLogic.boss_on_final_pulse(zone)
	var scale := WaveLogic.trash_scale_for_special(elite_kind != 0, has_boss)
	# multiply sweeper_n, cutter_n, leech_n, brute_n, spit_n by scale (round, keep min rules carefully)
	# existing count logic first, then:
	sweeper_n = maxi(0, int(round(float(sweeper_n) * scale)))
	# ... same for others; if scale < 1 and was maxi(1,...) keep at least 1 sweeper on first full pulse only if no boss

	if elite_kind == 5:
		_spawn_queue.append(_job(5, Balance.SILENCER_HP * hp_m, Balance.SILENCER_SPEED * spd_m, Balance.SILENCER_DAMAGE * dmg_m, Balance.SILENCER_ATTACK_INTERVAL, false))
	elif elite_kind == 6:
		_spawn_queue.append(_job(6, Balance.CALLER_HP * hp_m, ...))  # Task 5 fills scene
	if has_boss:
		_spawn_queue.append(_job(7, Balance.EXECUTOR_HP * hp_m, ...))  # Task 6–7
```

For Task 4 only: implement elite 5 + scale; stub kind 6/7 enqueue can wait until their tasks **or** enqueue only when scenes exist — **implement kind 5 fully; leave 6/7 to later tasks** but keep `has_boss` scale applied when true so trash already thinner on C/D final (boss body Task 7).

- [ ] **Step 4: `_spawn_one` kind branches**

```gdscript
elif kind == 5:
	scene = SILENCER_SCENE
```

After instantiate + setup + position, if kind == 5: ensure `mark_elite()` (also in `_ready`). Toast:

```gdscript
if kind == 5:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("🔇 静默者 · 炮塔光环压制", Color(0.6, 0.85, 1.0), 1.8)
```

- [ ] **Step 5: Headless smoke** — run full unit suite

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

- [ ] **Step 6: Commit**

```bash
git add scripts/systems/wave_system.gd
git commit -m "feat: wave spawns silencer elite with trash dampening"
```

---

### Task 5: Caller elite (summons)

**Files:**
- Create: `scripts/enemy/caller.gd`
- Create: `scenes/run/enemies/caller.tscn`
- Modify: `scripts/systems/wave_system.gd` (kind 6 if not done)

**Interfaces:**
- Produces: `class_name Caller extends EnemyBase`
- Summons: sweeper scene, `Balance.CALLER_SUMMON_*`, track `_live: Array` weak refs / instance ids; prune invalid; stop on death
- `on_elite_or_boss_death`: toast `增援中断`

- [ ] **Step 1: Implement caller.gd**

```gdscript
class_name Caller
extends EnemyBase

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")

var _summon_cd: float = 2.0  # first call not instant
var _windup: float = 0.0
var _summon_ids: Array[int] = []

func _ready() -> void:
	emoji = "📢"
	attack_range = 20.0
	super._ready()
	mark_elite()

func _physics_process(delta: float) -> void:
	# Prefer staying mid-range: if too close to machine, back up slightly; else use super chase lightly
	super._physics_process(delta)
	if RunState.run_over or RunState.build_mode or combat_grace > 0.0:
		return
	if is_ambient and not _aggro:
		return
	_prune_summons()
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_do_summon()
		return
	_summon_cd -= delta
	if _summon_cd <= 0.0 and _summon_ids.size() < Balance.CALLER_MAX_LIVE_SUMMONS:
		_windup = Balance.CALLER_SUMMON_WINDUP
		_summon_cd = Balance.CALLER_SUMMON_INTERVAL
		_flash_cast()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("📢 召集者在招兵", Color(1.0, 0.75, 0.4), 1.1)

func _flash_cast() -> void:
	if _emoji_label:
		_emoji_label.modulate = Color(1.0, 0.8, 0.2)
		var tw := create_tween()
		tw.tween_property(_emoji_label, "modulate", Color.WHITE, Balance.CALLER_SUMMON_WINDUP)

func _prune_summons() -> void:
	var keep: Array[int] = []
	for id in _summon_ids:
		if is_instance_id_valid(id):
			keep.append(id)
	_summon_ids = keep

func _do_summon() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var n := mini(Balance.CALLER_SUMMON_COUNT, Balance.CALLER_MAX_LIVE_SUMMONS - _summon_ids.size())
	for i in n:
		var e: EnemyBase = SWEEPER_SCENE.instantiate() as EnemyBase
		e.setup(Balance.SWEEPER_HP * 0.9, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * 0.9, Balance.SWEEPER_ATTACK_INTERVAL, false)
		parent.add_child(e)
		e.global_position = global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 70.0)
		_summon_ids.append(e.get_instance_id())

func on_elite_or_boss_death() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("📢 增援中断", Color(0.9, 0.85, 0.5), 1.3)
```

- [ ] **Step 2: WaveSystem kind 6** — preload CALLER_SCENE, `_job(6, Balance.CALLER_*)`, toast `📢 召集者 · 优先斩首`

- [ ] **Step 3: Run full unit suite**

- [ ] **Step 4: Commit**

```bash
git add scripts/enemy/caller.gd scenes/run/enemies/caller.tscn scripts/systems/wave_system.gd
git commit -m "feat: caller elite summons capped trash packs"
```

---

### Task 6: Executor phase logic (pure + unit body)

**Files:**
- Create: `scripts/enemy/executor.gd` (phase state + skills)
- Create: `scenes/run/enemies/executor.tscn`
- Create: `tests/unit/test_executor_phases.gd`
- Optional: `scripts/combat/cone_util.gd` static helpers

**Interfaces:**
- Produces: `class_name Executor extends EnemyBase`
- Produces: pure `Executor.phase_for_hp_ratio(ratio: float) -> int` → 1 if >0.7, 2 if >0.35, else 3  
  (phase 2 *event* is one-shot at cross 0.7; continuous phase for UI uses bands)
- Produces: `cone_contains(origin, forward: Vector2, target: Vector2, range, half_angle) -> bool`

- [ ] **Step 1: Failing tests**

```gdscript
extends GutTest

func test_phase_bands() -> void:
	assert_eq(Executor.phase_for_hp_ratio(1.0), 1)
	assert_eq(Executor.phase_for_hp_ratio(0.71), 1)
	assert_eq(Executor.phase_for_hp_ratio(0.70), 2)
	assert_eq(Executor.phase_for_hp_ratio(0.36), 2)
	assert_eq(Executor.phase_for_hp_ratio(0.35), 3)
	assert_eq(Executor.phase_for_hp_ratio(0.0), 3)

func test_cone_hit_and_miss() -> void:
	var o := Vector2.ZERO
	var fwd := Vector2.RIGHT
	assert_true(Executor.cone_contains(o, fwd, Vector2(100, 0), 160.0, 0.55))
	assert_false(Executor.cone_contains(o, fwd, Vector2(-100, 0), 160.0, 0.55))
	assert_false(Executor.cone_contains(o, fwd, Vector2(50, 120), 160.0, 0.55))
```

- [ ] **Step 2: Implement executor.gd core**

```gdscript
class_name Executor
extends EnemyBase

var max_hp: float = 1.0
var _phase: int = 1
var _did_reinforce: bool = false
var _cone_windup: float = 0.0
var _cone_forward: Vector2 = Vector2.RIGHT
var _attack_kind_cd: float = 1.0
var _core_lock_cd: float = 2.0
var _dr_timer: float = 0.0  # phase2 damage reduction window
var _cone_poly: Polygon2D

func _ready() -> void:
	emoji = "⚔️"
	attack_range = 36.0
	super._ready()
	mark_boss()
	max_hp = maxf(hp, 1.0)
	_announce(1)

static func phase_for_hp_ratio(ratio: float) -> int:
	if ratio > 0.70:
		return 1
	if ratio > 0.35:
		return 2
	return 3

static func cone_contains(origin: Vector2, forward: Vector2, target: Vector2, max_range: float, half_angle: float) -> bool:
	var to := target - origin
	var d := to.length()
	if d > max_range or d < 0.001:
		return d <= max_range and d >= 0.001 and false if d > max_range else (d <= max_range)
	if d > max_range:
		return false
	var f := forward.normalized()
	var ang := absf(f.angle_to(to.normalized()))
	return ang <= half_angle

func take_damage(amount: float) -> void:
	if _dr_timer > 0.0:
		amount *= Balance.EXECUTOR_PHASE2_DR
	var prev := hp
	# call parent damage without double-death: duplicate minimal or call super
	super.take_damage(amount)
	if hp > 0.0:
		_check_phase_transition()

func _check_phase_transition() -> void:
	var r := hp / max_hp
	var p := phase_for_hp_ratio(r)
	if not _did_reinforce and r <= 0.70:
		_did_reinforce = true
		_start_reinforce()
	if p != _phase:
		_phase = p
		_announce(p)

func _announce(p: int) -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud == null:
		return
	if hud.has_method("set_wave_banner"):
		hud.set_wave_banner("🚨 清除执行官 · 阶段 %d" % p)
	if hud.has_method("show_toast"):
		match p:
			1: hud.show_toast("⚔️ 清除执行官 · 扇形扫射", Color(1.0, 0.4, 0.35), 2.0)
			2: hud.show_toast("⚔️ 增援协议", Color(1.0, 0.55, 0.3), 1.8)
			3: hud.show_toast("⚔️ 核心锁定", Color(1.0, 0.3, 0.35), 2.0)

func _start_reinforce() -> void:
	_dr_timer = 1.2
	_spawn_reinforce_pack()

func _spawn_reinforce_pack() -> void:
	# 3 sweepers around self (same pattern as caller)
	pass  # implement with SWEEPER_SCENE × 3

func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	if _dr_timer > 0.0:
		_dr_timer -= delta
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	# Move slowly toward machine core-ish nearest module
	_target_cell = machine.get_nearest_module_cell(global_position, false)
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var to := target_pos - global_position
	var dist := to.length()
	if dist > 90.0:
		velocity = to.normalized() * move_speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO

	if _cone_windup > 0.0:
		_cone_windup -= delta
		_update_cone_vfx(true)
		if _cone_windup <= 0.0:
			_resolve_cone(machine)
			_update_cone_vfx(false)
		return

	_attack_kind_cd -= delta
	if _phase == 3:
		_core_lock_cd -= delta
		if _core_lock_cd <= 0.0:
			_core_lock_cd = Balance.EXECUTOR_CORE_LOCK_INTERVAL
			_do_core_lock()
	if _attack_kind_cd <= 0.0 and dist < Balance.EXECUTOR_CONE_RANGE + 40.0:
		_attack_kind_cd = Balance.EXECUTOR_ATTACK_INTERVAL
		_cone_forward = to.normalized() if dist > 0.01 else Vector2.RIGHT
		_cone_windup = Balance.EXECUTOR_CONE_WINDUP
		_update_cone_vfx(true)

func _do_core_lock() -> void:
	var dmg := Balance.EXECUTOR_CORE_LOCK_DAMAGE
	dmg = RunBuffs.absorb_core_damage(dmg) if RunBuffs else dmg
	# Use RunState damage path if exists; else:
	RunState.core_hp = maxf(0.0, RunState.core_hp - dmg)
	RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
	# last_stand: if project already hooks core damage elsewhere, prefer that API
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("💀 核心锁定 -%.0f" % dmg, Color(1.0, 0.35, 0.3), 1.0)

func _resolve_cone(machine: Machine) -> void:
	for cell in machine.modules.keys():
		var wp := machine.get_world_position_of_cell(cell)
		if cone_contains(global_position, _cone_forward, wp, Balance.EXECUTOR_CONE_RANGE, Balance.EXECUTOR_CONE_HALF_ANGLE):
			machine.apply_damage_to_cell(cell, damage * (0.65 if _phase == 3 else 1.0))

func _update_cone_vfx(on: bool) -> void:
	# Create/update Polygon2D wedge in local space from _cone_forward
	pass

func on_elite_or_boss_death() -> void:
	RunState.add_metal(Balance.EXECUTOR_KILL_METAL)
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("⚔️ 执行官击破 +%d 金属" % Balance.EXECUTOR_KILL_METAL, Color(1.0, 0.85, 0.4), 2.2)
	if hud and hud.has_method("set_wave_banner"):
		hud.set_wave_banner("")
```

**Core damage note:** Grep for existing `RunState` core damage / last_stand before wiring `_do_core_lock`; reuse the same function machine/enemies use so shield and last_stand apply. If only `apply_damage_to_cell` on core module exists, prefer damaging core module cell instead of raw `core_hp`.

- [ ] **Step 3: Cone VFX** — simple `Polygon2D` 3-point wedge, color `Color(1,0.3,0.2,0.35)` during windup

- [ ] **Step 4: Run phase tests PASS**

- [ ] **Step 5: Commit**

```bash
git add scripts/enemy/executor.gd scenes/run/enemies/executor.tscn tests/unit/test_executor_phases.gd
git commit -m "feat: clearance executor boss phases cone and core lock"
```

---

### Task 7: WaveSystem final-pulse boss spawn

**Files:**
- Modify: `scripts/systems/wave_system.gd`

- [ ] **Step 1: Preload + kind 7**

```gdscript
const EXECUTOR_SCENE := preload("res://scenes/run/enemies/executor.tscn")
```

In `_enqueue_pulse`, when `has_boss`:

```gdscript
_spawn_queue.append(_job(7,
	Balance.EXECUTOR_HP * hp_m,
	Balance.EXECUTOR_SPEED * spd_m,
	Balance.EXECUTOR_DAMAGE * dmg_m,
	Balance.EXECUTOR_ATTACK_INTERVAL,
	false))
```

In `_spawn_one`:

```gdscript
elif kind == 7:
	scene = EXECUTOR_SCENE
# after add:
if kind == 7 and e.has_method("mark_boss"):
	e.mark_boss()
# max_hp sync: executor _ready uses hp after setup — ensure setup() before add_child so hp is set; in executor._ready set max_hp = hp
```

Order: `setup` then `add_child` (existing pattern) — in Executor `_ready`, `max_hp = hp` works if setup ran first. **Godot calls `_ready` on add_child after setup in wave_system — current code calls setup before add_child; good.**

- [ ] **Step 2: Ensure wave clear waits for boss** — already `enemies` group; no change if Executor is EnemyBase in group.

- [ ] **Step 3: Full GUT suite green**

- [ ] **Step 4: Commit**

```bash
git add scripts/systems/wave_system.gd
git commit -m "feat: spawn clearance executor on C/D final pulse"
```

---

### Task 8: POI packs — 1 elite + fewer guards

**Files:**
- Modify: `scripts/world/map_poi.gd` `_spawn_outpost_guards`

- [ ] **Step 1: Replace bloated elite_cache/outpost jobs**

```gdscript
func _spawn_outpost_guards(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var zmult := _zone_mult()
	var elite := poi_type == "elite_cache"
	var jobs: Array = []
	# Lead elite by zone
	if zone_id in ["c", "d"] or elite:
		jobs.append({
			"scene": CALLER_SCENE,
			"hp": Balance.CALLER_HP * 1.1 * zmult,
			"spd": Balance.CALLER_SPEED,
			"dmg": Balance.CALLER_DAMAGE * zmult,
			"iv": Balance.CALLER_ATTACK_INTERVAL,
			"legs": false,
		})
	elif zone_id in ["b"] or true:
		jobs.append({
			"scene": SILENCER_SCENE,
			"hp": Balance.SILENCER_HP * zmult,
			"spd": Balance.SILENCER_SPEED,
			"dmg": Balance.SILENCER_DAMAGE * zmult,
			"iv": Balance.SILENCER_ATTACK_INTERVAL,
			"legs": false,
		})
	# 2–4 guards
	jobs.append({"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.15 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false})
	jobs.append({"scene": SPIT, "hp": Balance.SPITFIRE_HP * zmult, "spd": Balance.SPITFIRE_SPEED, "dmg": Balance.SPITFIRE_DAMAGE * zmult, "iv": Balance.SPITFIRE_ATTACK_INTERVAL, "legs": false})
	if elite or zone_id in ["c", "d"]:
		jobs.append({"scene": CUTTER, "hp": Balance.CUTTER_HP * zmult, "spd": Balance.CUTTER_SPEED, "dmg": Balance.CUTTER_DAMAGE * zmult, "iv": Balance.CUTTER_ATTACK_INTERVAL, "legs": true})
	if elite and AmbientSpawnLogic.escalation(RunState.repair) >= 0.5:
		jobs.append({"scene": SWEEPER, "hp": Balance.SWEEPER_HP * 1.2 * zmult, "spd": Balance.SWEEPER_SPEED, "dmg": Balance.SWEEPER_DAMAGE * zmult, "iv": 1.0, "legs": false})
	for i in jobs.size():
		_spawn_guard(parent, machine, jobs[i], i, jobs.size())
```

Preload at top of map_poi:

```gdscript
const SILENCER_SCENE := preload("res://scenes/run/enemies/silencer.tscn")
const CALLER_SCENE := preload("res://scenes/run/enemies/caller.tscn")
```

Zone **a** outposts: still silencer (skill teach) — acceptable; if too hard, force zone a to sweeper-only pack without elite:

```gdscript
if zone_id == "a" and not elite:
	# original light pack without special
```

Spec: ambient no elite; POI a can have silencer for teaching — **use silencer on a/b outposts, caller on c/d and all elite_cache.**

- [ ] **Step 2: Toast on elite POI start** (optional in try_interact when combat starts): `兴趣点 · 精英护卫`

- [ ] **Step 3: Playtest checklist (manual)** — outpost not 8+ trash

- [ ] **Step 4: Commit**

```bash
git add scripts/world/map_poi.gd
git commit -m "feat: POI fights lead with silencer or caller elite"
```

---

### Task 9: HUD / command affordances + core-damage path polish

**Files:**
- Modify: `ui/hud.gd` (optional status bit when boss alive)
- Modify: `scripts/systems/command_system.gd` if pick radius needs bump for elites
- Modify: `scripts/enemy/executor.gd` core damage to match project API

- [ ] **Step 1: Grep core damage path**

```bash
rg -n "core_hp|last_stand|apply_damage" scripts/ --glob '*.gd' | head -40
```

Wire Executor `_do_core_lock` through the same function as module-to-core damage so shield/last_stand fire.

- [ ] **Step 2: HUD status strip** — if any node in group `bosses`:

```gdscript
parts.append("🚨执行官")
```

- [ ] **Step 3: Command pick** — if `CommandSystem` uses distance to enemy center, increase elite/boss effective radius by checking `is_elite`/`is_boss` and treating distance as `d - 12` for pick bias (prefer larger collision on tscn: radius 14 elite / 18 boss).

- [ ] **Step 4: Full GUT**

```bash
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

- [ ] **Step 5: Commit**

```bash
git add ui/hud.gd scripts/systems/command_system.gd scripts/enemy/executor.gd
git commit -m "feat: boss HUD bit and core-lock uses shared damage path"
```

---

### Task 10: Playtest verification + balance pass

**Files:** possibly only `data/balance.gd` number tweaks

- [ ] **Step 1: Launch**

```bash
godot --path .
```

- [ ] **Step 2: Checklist**

| Check | Pass? |
|-------|-------|
| A wave: no silencer/caller/boss | |
| B last pulse: silencer toast + turrets feel slow in aura | |
| C mid: caller summons; kill stops new packs | |
| C/D final: executor banner; cone dodgeable; phase 2 reinforce; phase 3 core ticks | |
| Elite cache: 1 elite + few guards | |
| Wave clears only after boss dead | |
| Boss death +20 metal toast | |

- [ ] **Step 3: Tune** if boss fight >90s or core lock melts — adjust `EXECUTOR_HP`, `EXECUTOR_CORE_LOCK_*` only.

- [ ] **Step 4: Final commit if tuned**

```bash
git add data/balance.gd
git commit -m "tune: elite/boss combat numbers after playtest"
```

---

## Spec coverage checklist

| Spec item | Task |
|-----------|------|
| Silencer aura + turret mult | 3–4 |
| Caller summons + cap + death stop | 5 |
| Executor I cone / II reinforce / III core lock | 6–7 |
| C/D final pulse boss; A/B no boss | 1, 7 |
| B+ silencer; C/D caller | 1, 4–5 |
| Trash ×0.85 with special | 1, 4 |
| POI 1 elite + guards | 8 |
| Toasts / banner | 4–7, 9 |
| Kill metal on boss | 6 |
| No ambient elites | 8 note + no ambient_spawn changes |
| Tests plan/aura/phase | 1, 3, 6 |

## Placeholder / consistency scan

- Kind codes fixed: **5 silencer, 6 caller, 7 executor** everywhere.
- `SPECIAL_TRASH_SCALE = 0.85` single source in Balance.
- `mark_elite`/`mark_boss` only rank API.
- Core lock must use existing RunState damage path (Task 9 verifies).

---

## Execution handoff

Plan complete and saved to `docs/superpowers/plans/2026-07-26-elites-boss-executor.md`.

**Two execution options:**

1. **Subagent-Driven (recommended)** — fresh subagent per task, review between tasks  
2. **Inline Execution** — this session, executing-plans with checkpoints  

Which approach?
