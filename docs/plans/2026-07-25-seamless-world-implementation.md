# Seamless World Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Upgrade the vertical slice into one continuous ~5000×5000 world with 4 chained beacons, scaled waves, and post-wave module 3-pick rewards — no scene transitions.

**Architecture:** Keep single `Run.tscn`. Replace `Wasteland` with `WorldMap` (4 tinted zones + wrecks + 4 beacons). New `BeaconSystem` owns repair chain state; `WaveSystem` scales by active beacon; `RewardSystem` + `RewardPanel` handle 3-pick then one free place. `RunState.repair` mirrors active beacon for HUD compatibility.

**Tech Stack:** Godot 4, GDScript, GUT

**Design:** `docs/plans/2026-07-25-seamless-world-design.md`

---

### Task 1: BeaconLogic pure state (TDD)

**Files:**
- Create: `scripts/systems/beacon_logic.gd`
- Create: `tests/unit/test_beacon_logic.gd`

**Step 1: Failing tests**

```gdscript
extends GutTest

func test_starts_with_a_active() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c", "d"])
	assert_eq(b.active_id, "a")
	assert_eq(b.get_state("a"), BeaconLogic.State.ACTIVE)
	assert_eq(b.get_state("b"), BeaconLogic.State.LOCKED)

func test_repair_clamps_and_mirrors() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b"])
	b.add_repair(150.0)
	assert_almost_eq(b.get_repair("a"), 100.0, 0.01)

func test_complete_unlocks_next() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b", "c"])
	b.force_complete_active_wave()
	assert_eq(b.get_state("a"), BeaconLogic.State.DONE)
	assert_eq(b.active_id, "b")
	assert_eq(b.get_state("b"), BeaconLogic.State.ACTIVE)

func test_all_done_when_last_completed() -> void:
	var b := BeaconLogic.new()
	b.setup(["a", "b"])
	b.force_complete_active_wave()
	b.force_complete_active_wave()
	assert_true(b.all_done())
```

**Step 2: Implement `BeaconLogic`**

```gdscript
class_name BeaconLogic
extends RefCounted

enum State { LOCKED, ACTIVE, COMBAT, DONE }

var order: PackedStringArray = []
var active_id: String = ""
var _repair: Dictionary = {}  # id -> float
var _state: Dictionary = {}   # id -> State
var _power: Dictionary = {}   # id -> float

func setup(ids: Array, powers: Array = []) -> void:
	order = PackedStringArray()
	_repair.clear()
	_state.clear()
	_power.clear()
	for i in ids.size():
		var id := str(ids[i])
		order.append(id)
		_repair[id] = 0.0
		_state[id] = State.LOCKED
		_power[id] = float(powers[i]) if i < powers.size() else 1.0 + 0.3 * float(i)
	if order.size() > 0:
		active_id = order[0]
		_state[active_id] = State.ACTIVE

func get_state(id: String) -> State:
	return _state.get(id, State.LOCKED) as State

func get_repair(id: String) -> float:
	return float(_repair.get(id, 0.0))

func get_active_repair() -> float:
	return get_repair(active_id) if active_id != "" else 0.0

func get_wave_power() -> float:
	return float(_power.get(active_id, 1.0))

func add_repair(amount: float) -> void:
	if active_id == "" or get_state(active_id) != State.ACTIVE:
		return
	_repair[active_id] = clampf(get_repair(active_id) + amount, 0.0, 100.0)

func mark_combat() -> void:
	if active_id != "" and get_state(active_id) == State.ACTIVE:
		_state[active_id] = State.COMBAT

func force_complete_active_wave() -> void:
	if active_id == "":
		return
	_repair[active_id] = 100.0
	_state[active_id] = State.DONE
	var idx := order.find(active_id)
	if idx >= 0 and idx + 1 < order.size():
		active_id = order[idx + 1]
		_state[active_id] = State.ACTIVE
	else:
		active_id = ""

func completed_count() -> int:
	var n := 0
	for id in order:
		if get_state(id) == State.DONE:
			n += 1
	return n

func all_done() -> bool:
	return order.size() > 0 and completed_count() == order.size()
```

**Step 3: GUT pass → commit**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
git add scripts/systems/beacon_logic.gd tests/unit/test_beacon_logic.gd
git commit -m "feat: beacon chain logic with tests"
```

---

### Task 2: Beacon node + WorldMap layout

**Files:**
- Create: `scripts/world/beacon.gd`
- Create: `scripts/world/world_map.gd`
- Create: `scenes/run/world_map.tscn`
- Modify: `scenes/run/run.tscn` — instance WorldMap instead of Wasteland

**Beacon node** (Area2D, group `beacons`):
- export id, display_name, emoji
- visual: emoji + soft pad (reuse EmojiVisual preload)
- `set_visual_state(state)` — dim locked, bright active/done

**WorldMap** (~5000×5000, half=2500):
- 4 zone floor polys with tints and center positions:
  - A Wasteland: center (-1200, -1200), color #2C3E50
  - B Industry: (1200, -1200), #4A3728
  - C Contaminated: (-1200, 1200), #2D3B2E / purple-green
  - D Core: (1200, 1200), #3D4A2E
- Outer walls at half=2500
- Path strips between zone centers (optional thin lighter polys)
- Spawn wrecks per zone offsets (use tables from design)
- Spawn 4 Beacon nodes at zone centers (or center + offset)
- Machine spawn: near beacon A

**run.tscn:** replace Wasteland child with WorldMap; set Machine position to A vicinity e.g. `(-1200, -1100)`.

**Verify:** headless load; commit `feat: continuous world map with four beacons`

---

### Task 3: BeaconSystem + RepairSystem retarget

**Files:**
- Create: `scripts/systems/beacon_system.gd`
- Modify: `scripts/systems/repair_system.gd`
- Modify: `scenes/run/run.tscn` add BeaconSystem
- Modify: `autoload/run_state.gd` if needed (keep `repair` as mirror)

**BeaconSystem (Node, group `beacon_system`):**
- Owns `BeaconLogic`
- setup ids `a,b,c,d` powers `1.0, 1.3, 1.6, 2.0`
- Each frame / on change: sync `RunState.repair = logic.get_active_repair()`
- Find beacon nodes, update visuals
- API: `get_logic()`, `get_active_beacon_node()`, `on_wave_cleared()` → logic.force_complete + signal `reward_pending`
- signal `beacon_changed`

**RepairSystem:**
- Resolve active beacon node position via BeaconSystem
- Only repair if distance to **active** beacon ≤ REPAIR_RANGE
- `logic.add_repair(rate * purifiers * delta * throttle)` then mirror RunState

**Tests:** extend or add `test_repair_targets_active_beacon` if pure func extracted.

**Commit:** `feat: beacon system drives multi-beacon repair`

---

### Task 4: WaveSystem scale + win on D

**Files:**
- Modify: `scripts/systems/wave_system.gd`
- Modify: `scripts/systems/wave_logic.gd` if needed
- Tests: `tests/unit/test_wave_logic.gd` keep passing

**Changes:**
- Read repair from RunState (mirrored) OR BeaconSystem active repair
- On prepare/combat: `wave_power = beacon_system.get_logic().get_wave_power()`
- Spawn counts: `int(SWEEPER_COUNT * power)`, cutter `max(1, int(CUTTER_COUNT * power))` for D; HP *= power
- On enemies cleared: if active beacon in COMBAT/repair>=100 path:
  1. Notify BeaconSystem wave cleared (marks DONE, unlocks next) **after** reward?  
  **Order:** clear → emit need_reward → RewardSystem shows pick → on pick placed → beacon complete unlock next  
  Simpler v1: clear → complete beacon immediately → show reward → unlock already done  
  **Design said:** clear → 3-pick → then next. So:
  - On clear: `beacon_system.mark_wave_cleared_pending_reward()`
  - Don't unlock next until reward finished
- Win: `if logic.all_done() and no pending reward: end_run(true)`  
  Actually D complete after its wave+reward: when reward finishes and all_done → win

**BeaconLogic extension:**
```gdscript
var pending_reward: bool = false

func on_enemies_cleared() -> void:
	if get_state(active_id) == State.COMBAT or get_active_repair() >= 100.0:
		pending_reward = true
		_state[active_id] = State.DONE  # mark done but don't unlock yet

func finish_reward_and_advance() -> void:
	pending_reward = false
	# unlock next as in force_complete without double-done
	var idx := order.find(last_completed_id)
	...
```

Keep it simple in implementation:

```text
on_clear:
  pending_reward = true
  store completed_beacon_id = active_id
  state[active]=DONE
  active_id stays until reward finishes OR set active empty during reward

on_reward_done:
  unlock next active
  if no next: win
```

**Commit:** `feat: scaled waves per beacon and finale win`

---

### Task 5: RewardSystem + RewardPanel UI

**Files:**
- Create: `scripts/systems/reward_system.gd`
- Create: `ui/reward_panel.gd`
- Create: `ui/reward_panel.tscn`
- Modify: `scripts/systems/build_system.gd` — support free place once
- Modify: `run.tscn`

**RewardPanel (PROCESS_MODE_ALWAYS):**
- Hidden by default
- 3 buttons with emoji + name + short stats
- On show: pause tree, pick 3 random from module paths excluding core
- On choose(id): hide, unpause, call `BuildSystem.begin_free_place(id)`

**BuildSystem:**
```gdscript
var free_place_id: StringName = &""
func begin_free_place(id: StringName) -> void:
	free_place_id = id
	# enter build-like mode but only place that id free once
func ... on LMB:
	if free_place_id != &"":
		if machine.place_module(cell, free_place_id, true):
			free_place_id = &""
			RewardSystem.notify_place_done()
```

**RewardSystem:**
- Listen wave cleared / beacon pending_reward
- Show panel
- After place done: `beacon_system.finish_reward_and_advance()`; if all_done win

**Commit:** `feat: post-wave module three-pick and free place`

---

### Task 6: HUD direction + beacon progress

**Files:**
- Modify: `ui/hud.gd`
- Modify: `ui/hud.tscn` if needed

**Show:**
- `🌱 信标 2/4 · 荒原信标 45%`
- `➡️ 信标方向` angle or arrow char toward active beacon from machine
- Keep energy/sprint/combat stats

**Commit:** `feat: HUD beacon progress and direction hint`

---

### Task 7: Debug panel world tools

**Files:**
- Modify: `ui/debug_panel.gd` / `.tscn`

**Buttons:**
- 完成当前信标波次（跳过战斗直接 reward 或 complete）
- 跳到信标 A/B/C/D（teleport machine）
- 召唤敌人（keep）

**Commit:** `feat: debug teleport and beacon skip`

---

### Task 8: Integration tests + balance pass + README

**Files:**
- Create: `tests/unit/test_reward_pick.gd` (pure random unique 3)
- Modify: `README.md` — seamless world, F3 tools, shift sprint
- Playtest checklist A→D

**Verify full GUT + headless load**

**Commit:** `feat: seamless world complete — docs and tests`

**Tag:** `world-v0.2`

---

## Milestone map

| M | Tasks | Outcome |
|---|-------|---------|
| M1 State | 1 | Beacon chain pure logic |
| M2 Space | 2–3 | Drive 4-zone map, repair active only |
| M3 Fight | 4 | Scaled waves, finale win |
| M4 Reward | 5–6 | 3-pick + HUD |
| M5 Polish | 7–8 | Debug + ship |

## Notes

- @superpowers:test-driven-development for Task 1 and pure helpers  
- @superpowers:systematic-debugging on regressions  
- Do not reintroduce global-only repair as source of truth  
- YAGNI: no chunk streaming, no meta
