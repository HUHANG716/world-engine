# Resource Pressure, Buff Rewards & Meta Roguelite — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tighten in-run metal economy, replace post-wave module free-place with permanent buff 3-pick, then add cross-run Scrap Core meta (unlocks + capped upgrades) via Workshop.

**Architecture:** Phase 1 introduces `BuffDef` resources, pure `BuffOfferLogic` / `RunBuffs` for stacking, and rewires `RewardSystem`/`RewardPanel` to apply buffs then advance beacons (no free place). Game systems read multipliers from `RunBuffs` autoload. Phase 2 adds `MetaProgress` autoload (JSON save), SC grant on run end, Workshop scene as hub before/after runs, and gates build/buff pools by unlocks while applying capped start bonuses on `RunState.reset` / expedition start.

**Tech Stack:** Godot 4.3+, GDScript, GUT unit tests, existing `Run` scene systems

**Spec:** `docs/superpowers/specs/2026-07-25-resource-pressure-buff-rewards-design.md`

**Delivery (M1):** Complete Phase 1 (Tasks 1–8) and playtest before Phase 2 (Tasks 9–15).

---

## File map

### Phase 1 — create

| Path | Responsibility |
|------|----------------|
| `data/buff_def.gd` | Resource: id, rarity, name, emoji, description, effect dict |
| `data/buffs/*.tres` | One resource per buff (11 base) |
| `scripts/systems/buff_offer_logic.gd` | Weighted unique 3-pick, epic cap, exclusive filter |
| `scripts/systems/run_buffs.gd` | Autoload: owned buffs, mult helpers, apply effect, reset |
| `tests/unit/test_buff_offer_logic.gd` | Offer uniqueness / exclusives |
| `tests/unit/test_run_buffs.gd` | Stacking, airdrop flag, shield absorb |

### Phase 1 — modify

| Path | Change |
|------|--------|
| `project.godot` | Autoload `RunBuffs` |
| `data/balance.gd` | START_METAL, HARVEST_RATE, SCRAP_ARM if needed |
| `data/modules/*.tres` | metal_cost bands |
| `scripts/world/world_map.gd` | Zone wreck counts / metal |
| `scripts/systems/harvest_system.gd` | `* RunBuffs.harvest_mult()` |
| `scripts/systems/energy_runtime.gd` | produce `* energy_prod_mult()` |
| `scripts/systems/turret_system.gd` | damage mult, cooldown mult |
| `scripts/systems/repair_system.gd` | repair mult |
| `scripts/machine/machine.gd` | move mult, damage mult, core shield, dismantle refund |
| `scripts/systems/reward_system.gd` | buff offers; choose applies buff + advance |
| `ui/reward_panel.gd` | show buff choices |
| `autoload/run_state.gd` | start metal from Balance; reset calls RunBuffs.reset |
| `tests/unit/test_reward_pick.gd` | keep/extend for offer logic |
| `README.md` | v0.3 phase notes |

### Phase 2 — create

| Path | Responsibility |
|------|----------------|
| `autoload/meta_progress.gd` | SC, unlocks, upgrades, save/load, apply_to_run |
| `scripts/systems/meta_logic.gd` | Pure SC payout + upgrade cost/cap (testable) |
| `ui/workshop.gd` + `ui/workshop.tscn` | Spend UI + start expedition |
| `data/buffs/kinetic_recycle.tres` | Unlockable rare buff |
| `data/buffs/sentinel_matrix.tres` | Unlockable buff |
| `tests/unit/test_meta_logic.gd` | Payout, costs, caps |

### Phase 2 — modify

| Path | Change |
|------|--------|
| `project.godot` | Autoload `MetaProgress` |
| `scripts/main.gd` / flow | Main → Workshop → Run |
| `ui/result_modal.gd` | Grant SC once; button → Workshop |
| `scripts/systems/run_buffs.gd` | Pool = base ∪ unlocked |
| `ui/build_panel.gd` / machine defs | Gate locked modules if any |
| `README.md` | Full v0.3 |

---

# PHASE 1 — In-run economy + buff rewards

---

### Task 1: BuffDef resource + catalog constants

**Files:**
- Create: `data/buff_def.gd`
- Create: `data/buffs/` (tres files in Task 2)
- Test: none yet (Resource only)

- [ ] **Step 1: Create `BuffDef`**

```gdscript
# data/buff_def.gd
class_name BuffDef
extends Resource

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName
@export var rarity: Rarity = Rarity.COMMON
@export var display_name: String = ""
@export var emoji: String = "✨"
@export var description: String = ""
## Keys used by RunBuffs.apply: harvest_mult, energy_prod_mult, move_mult,
## dismantle_refund_add, turret_damage_mult, repair_mult, core_hp_flat,
## damage_taken_mult, metal_flat, turret_cooldown_mult, core_shield_flat, max_takes
@export var effect: Dictionary = {}
```

- [ ] **Step 2: Commit**

```bash
git add data/buff_def.gd
git commit -m "feat: BuffDef resource for run rewards"
```

---

### Task 2: BuffOfferLogic (TDD) — weighted unique offers

**Files:**
- Create: `scripts/systems/buff_offer_logic.gd`
- Create: `tests/unit/test_buff_offer_logic.gd`

- [ ] **Step 1: Write failing tests**

```gdscript
# tests/unit/test_buff_offer_logic.gd
extends GutTest

func _pool() -> Array:
	return [
		{"id": &"a", "rarity": 0, "weight": 60},
		{"id": &"b", "rarity": 0, "weight": 60},
		{"id": &"c", "rarity": 1, "weight": 30},
		{"id": &"d", "rarity": 2, "weight": 10},
		{"id": &"e", "rarity": 2, "weight": 10},
	]

func test_pick_three_unique() -> void:
	var picks := BuffOfferLogic.pick_three(_pool(), [], 42)
	assert_eq(picks.size(), 3)
	var seen := {}
	for id in picks:
		assert_false(seen.has(id))
		seen[id] = true

func test_excludes_taken_ids() -> void:
	var picks := BuffOfferLogic.pick_three(_pool(), [&"d", &"e"], 7)
	assert_false(picks.has(&"d"))
	assert_false(picks.has(&"e"))

func test_at_most_one_epic() -> void:
	# rarity 2 = EPIC
	for seed in range(0, 40):
		var picks := BuffOfferLogic.pick_three(_pool(), [], seed)
		var epics := 0
		for id in picks:
			if id == &"d" or id == &"e":
				epics += 1
		assert_lte(epics, 1, "seed %d had %d epics" % [seed, epics])
```

- [ ] **Step 2: Run tests — expect FAIL**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

Expected: errors / fail on missing `BuffOfferLogic`

- [ ] **Step 3: Implement `BuffOfferLogic`**

```gdscript
# scripts/systems/buff_offer_logic.gd
class_name BuffOfferLogic
extends RefCounted

## entries: Array of {id: StringName, rarity: int, weight: float}
## exclude: Array of StringName already taken (max_takes exhausted)
static func pick_three(entries: Array, exclude: Array = [], rng_seed: int = -1) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed as int
	else:
		rng.randomize()
	var candidates: Array = []
	for e in entries:
		var id: StringName = e["id"]
		if exclude.has(id):
			continue
		candidates.append(e)
	var out: Array[StringName] = []
	var has_epic := false
	for _slot in 3:
		var bag: Array = []
		for e in candidates:
			var id: StringName = e["id"]
			if out.has(id):
				continue
			var rarity: int = int(e.get("rarity", 0))
			if has_epic and rarity == 2:
				continue
			var w: float = float(e.get("weight", 1.0))
			if w <= 0.0:
				continue
			bag.append(e)
		if bag.is_empty():
			break
		var total := 0.0
		for e in bag:
			total += float(e["weight"])
		var roll := rng.randf() * total
		var acc := 0.0
		var chosen: Dictionary = bag[0]
		for e in bag:
			acc += float(e["weight"])
			if roll <= acc:
				chosen = e
				break
		var cid: StringName = chosen["id"]
		out.append(cid)
		if int(chosen.get("rarity", 0)) == 2:
			has_epic = true
	return out
```

- [ ] **Step 4: Run tests — expect PASS**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/buff_offer_logic.gd tests/unit/test_buff_offer_logic.gd
git commit -m "feat: weighted buff offer logic with epic cap"
```

---

### Task 3: RunBuffs pure helpers (TDD)

**Files:**
- Create: `scripts/systems/run_buffs.gd` (will become autoload script; keep `class_name` optional — use as Node script)
- Create: `tests/unit/test_run_buffs.gd`

Note: Autoloads are Nodes. Put logic in the same script as the autoload Node.

- [ ] **Step 1: Write failing tests** (instantiate script without tree if needed via `load` + `new`)

```gdscript
# tests/unit/test_run_buffs.gd
extends GutTest

func _make() -> Node:
	var rb: Node = load("res://scripts/systems/run_buffs.gd").new()
	return rb

func test_stack_harvest_mult() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({ "harvest_mult": 1.25 })
	rb.apply_effect({ "harvest_mult": 1.25 })
	# additive bonus: 1 + 0.25 + 0.25
	assert_almost_eq(rb.harvest_mult(), 1.5, 0.001)

func test_metal_flat_and_max_takes() -> void:
	var rb = _make()
	rb.reset()
	var metal := [0]
	rb.metal_add_callback = func(n: int): metal[0] += n
	assert_true(rb.apply_effect({ "metal_flat": 80, "max_takes": 1, "id": &"metal_airdrop" }))
	assert_eq(metal[0], 80)
	assert_false(rb.can_offer(&"metal_airdrop"))

func test_core_shield_absorbs() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({ "core_shield_flat": 40.0 })
	assert_almost_eq(rb.absorb_core_damage(25.0), 0.0, 0.01)
	assert_almost_eq(rb.absorb_core_damage(30.0), 15.0, 0.01)
```

Stacking rule (normative): for keys ending in `_mult`, store **bonus sum** where displayed mult = `1.0 + sum(m - 1.0)` for each applied m. Or simpler: keep `harvest_bonus += (mult - 1.0)`.

- [ ] **Step 2: Run — FAIL**

- [ ] **Step 3: Implement `run_buffs.gd`**

```gdscript
# scripts/systems/run_buffs.gd
extends Node
## Autoload RunBuffs

var owned_ids: Array[StringName] = []
var _taken_exclusive: Dictionary = {}  # id -> true
var _harvest_bonus: float = 0.0
var _energy_prod_bonus: float = 0.0
var _move_bonus: float = 0.0
var _turret_damage_bonus: float = 0.0
var _repair_bonus: float = 0.0
var _damage_taken_mult: float = 1.0  # multiplicative stack: *= m
var _turret_cooldown_mult: float = 1.0
var _dismantle_refund_add: float = 0.0
var core_shield: float = 0.0
## Optional for tests; in game uses RunState.add_metal
var metal_add_callback: Callable = Callable()

func reset() -> void:
	owned_ids.clear()
	_taken_exclusive.clear()
	_harvest_bonus = 0.0
	_energy_prod_bonus = 0.0
	_move_bonus = 0.0
	_turret_damage_bonus = 0.0
	_repair_bonus = 0.0
	_damage_taken_mult = 1.0
	_turret_cooldown_mult = 1.0
	_dismantle_refund_add = 0.0
	core_shield = 0.0

func harvest_mult() -> float:
	return 1.0 + _harvest_bonus

func energy_prod_mult() -> float:
	return 1.0 + _energy_prod_bonus

func move_mult() -> float:
	return 1.0 + _move_bonus

func turret_damage_mult() -> float:
	return 1.0 + _turret_damage_bonus

func repair_mult() -> float:
	return 1.0 + _repair_bonus

func damage_taken_mult() -> float:
	return _damage_taken_mult

func turret_cooldown_mult() -> float:
	return _turret_cooldown_mult

func dismantle_refund() -> float:
	return minf(0.9, Balance.DISMANTLE_REFUND + _dismantle_refund_add)

func can_offer(id: StringName) -> bool:
	return not _taken_exclusive.has(id)

func absorb_core_damage(amount: float) -> float:
	if core_shield <= 0.0:
		return amount
	var used := minf(core_shield, amount)
	core_shield -= used
	return amount - used

## effect may include "id" for exclusive tracking
func apply_effect(effect: Dictionary) -> bool:
	var id: StringName = effect.get("id", &"") as StringName
	if id != &"" and effect.get("max_takes", 0) == 1:
		if _taken_exclusive.has(id):
			return false
		_taken_exclusive[id] = true
	if id != &"":
		owned_ids.append(id)
	if effect.has("harvest_mult"):
		_harvest_bonus += float(effect["harvest_mult"]) - 1.0
	if effect.has("energy_prod_mult"):
		_energy_prod_bonus += float(effect["energy_prod_mult"]) - 1.0
	if effect.has("move_mult"):
		_move_bonus += float(effect["move_mult"]) - 1.0
	if effect.has("turret_damage_mult"):
		_turret_damage_bonus += float(effect["turret_damage_mult"]) - 1.0
	if effect.has("repair_mult"):
		_repair_bonus += float(effect["repair_mult"]) - 1.0
	if effect.has("damage_taken_mult"):
		_damage_taken_mult *= float(effect["damage_taken_mult"])
	if effect.has("turret_cooldown_mult"):
		_turret_cooldown_mult *= float(effect["turret_cooldown_mult"])
	if effect.has("dismantle_refund_add"):
		_dismantle_refund_add += float(effect["dismantle_refund_add"])
	if effect.has("core_hp_flat"):
		var add := float(effect["core_hp_flat"])
		RunState.core_hp_max += add
		RunState.core_hp += add
		RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
	if effect.has("core_shield_flat"):
		core_shield += float(effect["core_shield_flat"])
	if effect.has("metal_flat"):
		var n := int(effect["metal_flat"])
		if metal_add_callback.is_valid():
			metal_add_callback.call(n)
		else:
			RunState.add_metal(n)
	return true

func apply_buff_def(def: Resource) -> bool:
	if def == null:
		return false
	var effect: Dictionary = def.effect.duplicate()
	effect["id"] = def.id
	if def.effect.has("max_takes"):
		effect["max_takes"] = def.effect["max_takes"]
	# also allow max_takes only on def via effect dict
	return apply_effect(effect)
```

Adjust tests if `RunState` is required for `core_hp_flat` — shield/metal tests avoid RunState.

- [ ] **Step 4: Run tests — PASS**

- [ ] **Step 5: Register autoload in `project.godot`**

```ini
[autoload]
FontBootstrap="*res://autoload/font_bootstrap.gd"
RunState="*res://autoload/run_state.gd"
RunBuffs="*res://scripts/systems/run_buffs.gd"
```

- [ ] **Step 6: Commit**

```bash
git add scripts/systems/run_buffs.gd tests/unit/test_run_buffs.gd project.godot
git commit -m "feat: RunBuffs stacking and exclusive airdrop flags"
```

---

### Task 4: Buff `.tres` data files

**Files:**
- Create: `data/buffs/scrap_yield.tres`, `power_trim.tres`, `servo_tune.tres`, `recycle_protocol.tres`, `overbore.tres`, `cleanse_boost.tres`, `core_plate.tres`, `ablative.tres`, `metal_airdrop.tres`, `barrage_protocol.tres`, `emergency_shield.tres`

- [ ] **Step 1: Create each BuffDef resource** (Editor or text). Example text format:

```ini
[gd_resource type="Resource" script_class="BuffDef" load_steps=2 format=3]

[ext_resource type="Script" path="res://data/buff_def.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"scrap_yield"
rarity = 0
display_name = "废料回收"
emoji = "🧲"
description = "采集速度 +25%"
effect = {
"harvest_mult": 1.25
}
```

Full effect table (must match spec):

| id | rarity | effect |
|----|--------|--------|
| scrap_yield | 0 | harvest_mult 1.25 |
| power_trim | 0 | energy_prod_mult 1.15 |
| servo_tune | 0 | move_mult 1.10 |
| recycle_protocol | 0 | dismantle_refund_add 0.15 |
| overbore | 1 | turret_damage_mult 1.25 |
| cleanse_boost | 1 | repair_mult 1.30 |
| core_plate | 1 | core_hp_flat 25 |
| ablative | 1 | damage_taken_mult 0.85 |
| metal_airdrop | 2 | metal_flat 80, max_takes 1 |
| barrage_protocol | 2 | turret_cooldown_mult 0.67 |
| emergency_shield | 2 | core_shield_flat 40, max_takes 1 |

- [ ] **Step 2: Add loader helper on RunBuffs**

```gdscript
const BASE_BUFF_PATHS := [
	"res://data/buffs/scrap_yield.tres",
	# ... all 11
]

func load_base_pool_entries() -> Array:
	var out: Array = []
	for path in BASE_BUFF_PATHS:
		var def: BuffDef = load(path)
		if def == null:
			continue
		if not can_offer(def.id):
			continue
		var w := 60.0
		if def.rarity == BuffDef.Rarity.RARE:
			w = 30.0
		elif def.rarity == BuffDef.Rarity.EPIC:
			w = 10.0
		out.append({"id": def.id, "rarity": int(def.rarity), "weight": w, "def": def})
	return out

func get_def(id: StringName) -> BuffDef:
	for path in BASE_BUFF_PATHS:
		var def: BuffDef = load(path)
		if def and def.id == id:
			return def
	return null
```

- [ ] **Step 3: Commit**

```bash
git add data/buffs data/buff_def.gd scripts/systems/run_buffs.gd
git commit -m "feat: base buff catalog resources"
```

---

### Task 5: Wire buffs into game systems

**Files:**
- Modify: `scripts/systems/harvest_system.gd`
- Modify: `scripts/systems/energy_runtime.gd`
- Modify: `scripts/systems/turret_system.gd`
- Modify: `scripts/systems/repair_system.gd`
- Modify: `scripts/machine/machine.gd`
- Modify: `autoload/run_state.gd`

- [ ] **Step 1: Harvest**

```gdscript
var rate := Balance.HARVEST_RATE * RunBuffs.harvest_mult()
if machine.grid.count_id(&"scrap_arm") > 0:
	rate *= Balance.SCRAP_ARM_MULTIPLIER
```

- [ ] **Step 2: Energy produce**

```gdscript
sim.produce = machine.sum_energy_produce() * RunBuffs.energy_prod_mult()
```

- [ ] **Step 3: Turret**

```gdscript
_spawn_bullet(origin, target, view.def.turret_damage * RunBuffs.turret_damage_mult())
_cooldowns[cell] = view.def.turret_cooldown * RunBuffs.turret_cooldown_mult()
```

- [ ] **Step 4: Repair**

```gdscript
var amount := Balance.REPAIR_RATE * float(purifiers) * delta * throttle * RunBuffs.repair_mult()
```

- [ ] **Step 5: Machine move + damage + dismantle**

```gdscript
# _physics_process move:
velocity = dir * Balance.move_speed(leg_count(), is_sprinting) * RunBuffs.move_mult()

# apply_damage_to_cell:
amount *= RunBuffs.damage_taken_mult()
if def.is_core:
	amount = RunBuffs.absorb_core_damage(amount)
	# then subtract from core_hp as today

# dismantle:
RunState.add_metal(int(def.metal_cost * RunBuffs.dismantle_refund()))
```

- [ ] **Step 6: `RunState.reset` clears buffs**

```gdscript
func reset() -> void:
	# ... existing fields using Balance.START_METAL etc
	if Engine.has_singleton("RunBuffs") or true:
		if typeof(RunBuffs) != TYPE_NIL:
			RunBuffs.reset()
```

In GDScript autoload is always available as `RunBuffs.reset()`.

Also set defaults from Balance:

```gdscript
metal = Balance.START_METAL
core_hp = Balance.CORE_HP
core_hp_max = Balance.CORE_HP
```

- [ ] **Step 7: Run full GUT**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

- [ ] **Step 8: Commit**

```bash
git add scripts/systems/harvest_system.gd scripts/systems/energy_runtime.gd scripts/systems/turret_system.gd scripts/systems/repair_system.gd scripts/machine/machine.gd autoload/run_state.gd
git commit -m "feat: apply RunBuffs multipliers in combat and economy systems"
```

---

### Task 6: RewardSystem + RewardPanel → buffs (remove free place path)

**Files:**
- Modify: `scripts/systems/reward_system.gd`
- Modify: `ui/reward_panel.gd`
- Modify: `scripts/systems/build_system.gd` (stop calling place_done from rewards; free_place can remain for debug or remove reward hooks only)
- Modify: `tests/unit/test_reward_pick.gd` if needed

- [ ] **Step 1: Rewrite reward flow**

`RewardSystem` key behavior:

```gdscript
func _open_pick() -> void:
	_showing = true
	get_tree().paused = true
	var entries := RunBuffs.load_base_pool_entries()
	var ids := BuffOfferLogic.pick_three(entries)
	var defs: Array[BuffDef] = []
	for id in ids:
		var d := RunBuffs.get_def(id)
		if d:
			defs.append(d)
	var panel := _reward_panel()
	if panel and panel.has_method("show_buff_choices"):
		panel.show_buff_choices(defs)

func choose(id: StringName) -> void:
	if not _showing:
		return
	_showing = false
	var def := RunBuffs.get_def(id)
	if def:
		RunBuffs.apply_buff_def(def)
	var panel := _reward_panel()
	if panel and panel.has_method("hide_panel"):
		panel.hide_panel()
	get_tree().paused = false
	_finish_reward()

func _finish_reward() -> void:
	var beacon_sys := _beacon_system()
	if beacon_sys == null:
		return
	var all_done: bool = beacon_sys.finish_reward_and_advance()
	var wave := get_tree().get_first_node_in_group("wave_system")
	if wave != null and wave.has_method("reset_for_next_beacon"):
		wave.reset_for_next_beacon()
	if all_done:
		RunState.end_run(true)
```

Remove `_awaiting_place`, `place_done`, and `begin_free_place` calls.

- [ ] **Step 2: RewardPanel**

```gdscript
func show_buff_choices(defs: Array[BuffDef]) -> void:
	visible = true
	if _title:
		_title.text = "战后协议 · 选择一项强化"
	for i in _buttons.size():
		var btn := _buttons[i]
		if i < defs.size() and defs[i] != null:
			var def: BuffDef = defs[i]
			var rare := ["普通", "稀有", "史诗"][clampi(def.rarity, 0, 2)]
			btn.text = "%s %s（%s）\n%s" % [def.emoji, def.display_name, rare, def.description]
			btn.set_meta("buff_id", def.id)
			btn.visible = true
		else:
			btn.visible = false
			btn.set_meta("buff_id", &"")

func _on_btn(index: int) -> void:
	var id: StringName = _buttons[index].get_meta("buff_id", &"") as StringName
	if id == &"":
		return
	var reward := get_tree().get_first_node_in_group("reward_system")
	if reward and reward.has_method("choose"):
		reward.choose(id)
```

Keep `show_choices(ModuleDef)` stub empty or delete callers.

- [ ] **Step 3: BuildSystem** — leave `begin_free_place` unused OR remove if nothing calls it. Prefer remove dead free-place reward coupling only.

- [ ] **Step 4: Manual smoke** — F5, F3 complete wave → buff panel → pick → next beacon unlocks.

- [ ] **Step 5: GUT + commit**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
git add scripts/systems/reward_system.gd ui/reward_panel.gd scripts/systems/build_system.gd tests/unit/test_reward_pick.gd
git commit -m "feat: post-wave buff three-pick replaces free module place"
```

---

### Task 7: Economy pressure numbers

**Files:**
- Modify: `data/balance.gd`
- Modify: `data/modules/*.tres` (costs)
- Modify: `scripts/world/world_map.gd` (`ZONES` wreck tables)
- Modify: `autoload/run_state.gd` if still hardcodes 40
- Modify: tests that assert wreck counts (`tests/unit/test_world_map.gd`)

- [ ] **Step 1: Balance constants**

```gdscript
const START_METAL := 28
const HARVEST_RATE := 6.0
const SCRAP_ARM_MULTIPLIER := 2.2
```

- [ ] **Step 2: WorldMap ZONES**

```gdscript
{"id": "a", ..., "wrecks": 5, "wreck_metal": 28.0},
{"id": "b", ..., "wrecks": 7, "wreck_metal": 36.0},
{"id": "c", ..., "wrecks": 5, "wreck_metal": 28.0},
{"id": "d", ..., "wrecks": 4, "wreck_metal": 30.0},
```

- [ ] **Step 3: Module costs** (edit each `.tres` `metal_cost`)

| module | cost |
|--------|------|
| solar | 18 |
| leg | 18 |
| scrap_arm | 26 |
| battery | 26 |
| generator | 35 |
| gun_turret | 38 |
| purifier | 42 |

- [ ] **Step 4: Fix `test_world_map.gd` bounds** for wreck count (e.g. 18–28 instead of 24–40)

- [ ] **Step 5: GUT + commit**

```bash
git add data/balance.gd data/modules scripts/world/world_map.gd tests/unit/test_world_map.gd autoload/run_state.gd
git commit -m "balance: scarcer metal and higher module costs"
```

---

### Task 8: Phase 1 docs + playtest gate

**Files:**
- Modify: `README.md`

- [ ] **Step 1: README** — document buff rewards, no free modules, tighter metal, F3 still works

- [ ] **Step 2: Manual playtest checklist from spec §8 Phase 1**

- [ ] **Step 3: Commit**

```bash
git add README.md
git commit -m "docs: world-v0.3 phase1 resource pressure and buff rewards"
```

**STOP for human playtest before Phase 2** unless user waives.

---

# PHASE 2 — Meta roguelite

---

### Task 9: MetaLogic pure SC + upgrade costs (TDD)

**Files:**
- Create: `scripts/systems/meta_logic.gd`
- Create: `tests/unit/test_meta_logic.gd`

- [ ] **Step 1: Failing tests**

```gdscript
extends GutTest

func test_payout_partial() -> void:
	# completed beacons a,b only, not won
	assert_eq(MetaLogic.scrap_payout(["a", "b"], false), 2)

func test_payout_win() -> void:
	assert_eq(MetaLogic.scrap_payout(["a", "b", "c", "d"], true), 1+1+2+3+5)

func test_upgrade_cost_and_cap() -> void:
	assert_eq(MetaLogic.upgrade_cost(&"meta_start_metal", 0), 4)
	assert_eq(MetaLogic.upgrade_cost(&"meta_start_metal", 2), 12)
	assert_eq(MetaLogic.upgrade_max(&"meta_start_metal"), 3)
	assert_eq(MetaLogic.upgrade_cost(&"meta_move", 1), 9)
```

- [ ] **Step 2: Implement**

```gdscript
class_name MetaLogic
extends RefCounted

const BEACON_SC := {"a": 1, "b": 1, "c": 2, "d": 3}
const WIN_BONUS := 5

const UPGRADE_MAX := {
	"meta_start_metal": 3,
	"meta_core_hp": 3,
	"meta_move": 2,
	"meta_sc_gain": 2,
}
const UPGRADE_COSTS := {
	"meta_start_metal": [4, 7, 12],
	"meta_core_hp": [4, 7, 12],
	"meta_move": [5, 9],
	"meta_sc_gain": [6, 10],
}

static func scrap_payout(completed_beacon_ids: Array, won: bool) -> int:
	var total := 0
	for id in completed_beacon_ids:
		total += int(BEACON_SC.get(str(id), 0))
	if won:
		total += WIN_BONUS
	return total

static func upgrade_max(id: StringName) -> int:
	return int(UPGRADE_MAX.get(str(id), 0))

static func upgrade_cost(id: StringName, current_level: int) -> int:
	var arr: Array = UPGRADE_COSTS.get(str(id), [])
	if current_level < 0 or current_level >= arr.size():
		return -1
	return int(arr[current_level])
```

- [ ] **Step 3: PASS + commit**

```bash
git commit -m "feat: meta scrap payout and upgrade cost tables"
```

---

### Task 10: MetaProgress autoload save/load + purchases

**Files:**
- Create: `autoload/meta_progress.gd`
- Modify: `project.godot`
- Create/extend: `tests/unit/test_meta_logic.gd` or `test_meta_progress.gd` for purchase rules (can test without filesystem using injected path)

- [ ] **Step 1: Implement MetaProgress**

```gdscript
extends Node
## Autoload MetaProgress

const SAVE_PATH := "user://meta_save.json"

var scrap_core: int = 0
var unlocked: Dictionary = {}  # id -> true
var upgrade_levels: Dictionary = {}  # id -> int
var _sc_granted_for_run: bool = false

const DEFAULT_UNLOCKS := [
	# base content implicit — unlocked dict only stores extras
]

const UNLOCK_COSTS := {
	"unlock_buff_kinetic": 8,
	"unlock_buff_sentinel": 10,
	"unlock_qol_wreck_ping": 5,
}

func _ready() -> void:
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	scrap_core = int(data.get("scrap_core", 0))
	unlocked = {}
	for id in data.get("unlocked", []):
		unlocked[str(id)] = true
	upgrade_levels = {}
	var ul: Dictionary = data.get("upgrade_levels", {})
	for k in ul:
		upgrade_levels[str(k)] = int(ul[k])

func save() -> void:
	var data := {
		"scrap_core": scrap_core,
		"unlocked": unlocked.keys(),
		"upgrade_levels": upgrade_levels,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))

func is_unlocked(id: StringName) -> bool:
	return unlocked.has(str(id))

func try_buy_unlock(id: StringName) -> bool:
	var key := str(id)
	if unlocked.has(key):
		return false
	if not UNLOCK_COSTS.has(key):
		return false
	var cost: int = int(UNLOCK_COSTS[key])
	if scrap_core < cost:
		return false
	scrap_core -= cost
	unlocked[key] = true
	save()
	return true

func try_buy_upgrade(id: StringName) -> bool:
	var key := str(id)
	var lvl := int(upgrade_levels.get(key, 0))
	if lvl >= MetaLogic.upgrade_max(id):
		return false
	var cost := MetaLogic.upgrade_cost(id, lvl)
	if cost < 0 or scrap_core < cost:
		return false
	scrap_core -= cost
	upgrade_levels[key] = lvl + 1
	save()
	return true

func grant_run_scrap(completed_ids: Array, won: bool) -> int:
	if _sc_granted_for_run:
		return 0
	_sc_granted_for_run = true
	var base := MetaLogic.scrap_payout(completed_ids, won)
	var gain_lv := int(upgrade_levels.get("meta_sc_gain", 0))
	var total := int(round(float(base) * (1.0 + 0.10 * float(gain_lv))))
	scrap_core += total
	save()
	return total

func clear_run_grant_flag() -> void:
	_sc_granted_for_run = false

func apply_to_run() -> void:
	## Call after RunState.reset() at expedition start
	var sm := int(upgrade_levels.get("meta_start_metal", 0))
	RunState.metal = Balance.START_METAL + 5 * sm
	RunState.metal_changed.emit(RunState.metal)
	var ch := int(upgrade_levels.get("meta_core_hp", 0))
	var bonus := 8.0 * float(ch)
	RunState.core_hp_max = Balance.CORE_HP + bonus
	RunState.core_hp = RunState.core_hp_max
	RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)

func move_mult() -> float:
	return 1.0 + 0.03 * float(upgrade_levels.get("meta_move", 0))
```

- [ ] **Step 2: Autoload order** — after RunState: `MetaProgress="*res://autoload/meta_progress.gd"`

- [ ] **Step 3: Commit**

```bash
git commit -m "feat: MetaProgress save, unlocks, and capped upgrades"
```

---

### Task 11: Wire SC grant + run start apply + move mult

**Files:**
- Modify: `ui/result_modal.gd`
- Modify: `scripts/systems/beacon_system.gd` or track completed beacons on `RunState`
- Modify: `scripts/machine/machine.gd` move line
- Modify: `scripts/main.gd` / new flow

- [ ] **Step 1: Track completed beacons on RunState**

```gdscript
# run_state.gd
var completed_beacons: Array[String] = []

func reset() -> void:
	completed_beacons.clear()
	# ...
```

In `BeaconSystem.finish_reward_and_advance` after marking done, append completed id to `RunState.completed_beacons` if not present.

- [ ] **Step 2: Result modal**

```gdscript
func _on_run_ended(won: bool) -> void:
	# ... existing UI
	var gained := MetaProgress.grant_run_scrap(RunState.completed_beacons, won)
	stats_label.text += "\n💠 废料核心 +%d（总 %d）" % [gained, MetaProgress.scrap_core]
	restart_button.text = "进入车间"

func _on_restart() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/workshop.tscn")  # or scenes/workshop
```

- [ ] **Step 3: Move speed**

```gdscript
velocity = dir * Balance.move_speed(...) * RunBuffs.move_mult() * MetaProgress.move_mult()
```

- [ ] **Step 4: Commit**

```bash
git commit -m "feat: grant scrap core on run end and apply meta move"
```

---

### Task 12: Workshop UI + main flow

**Files:**
- Create: `ui/workshop.tscn`, `ui/workshop.gd`
- Modify: `scripts/main.gd` → go to workshop
- Modify: `project.godot` main scene optional stay main

- [ ] **Step 1: `workshop.gd`**

```gdscript
extends Control

func _ready() -> void:
	_refresh()
	# Wire buttons: buy upgrades, buy unlocks, start run

func _refresh() -> void:
	$SCLabel.text = "💠 废料核心：%d" % MetaProgress.scrap_core
	# Update upgrade labels with level/max/cost
	# Disable unaffordable

func _on_start() -> void:
	MetaProgress.clear_run_grant_flag()
	RunState.reset()
	RunBuffs.reset()
	MetaProgress.apply_to_run()
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")

func _on_buy_upgrade(id: String) -> void:
	if MetaProgress.try_buy_upgrade(StringName(id)):
		_refresh()

func _on_buy_unlock(id: String) -> void:
	if MetaProgress.try_buy_unlock(StringName(id)):
		_refresh()
```

Scene layout: VBox with SC label, section 机体校准 (4 upgrade buttons), section 科技解锁 (3 unlock buttons), 开始远征 button. Use Chinese labels from spec.

- [ ] **Step 2: `main.gd`**

```gdscript
func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred("res://ui/workshop.tscn")
```

Do **not** reset RunState here in a way that skips meta; workshop start handles it.

- [ ] **Step 3: Manual** — run → die/win → SC increases → buy +5 metal → new run has more metal

- [ ] **Step 4: Commit**

```bash
git commit -m "feat: workshop hub for meta upgrades and expedition start"
```

---

### Task 13: Gate buff pool by unlocks + unlockable buffs

**Files:**
- Create: `data/buffs/kinetic_recycle.tres`, `data/buffs/sentinel_matrix.tres`
- Modify: `RunBuffs.load_base_pool_entries` → `load_pool_entries` includes unlocks

- [ ] **Step 1: Unlockable buffs**

| id | unlock key | rarity | effect |
|----|------------|--------|--------|
| kinetic_recycle | unlock_buff_kinetic | RARE | e.g. sprint energy cost concept — use `move_mult` 1.08 extra OR document as harvest 1.1; prefer **`move_mult` 1.08** stacked |
| sentinel_matrix | unlock_buff_sentinel | EPIC | `turret_damage_mult` 1.15 + `core_shield_flat` 15 |

- [ ] **Step 2: Pool loading**

```gdscript
const UNLOCK_BUFFS := {
	"unlock_buff_kinetic": "res://data/buffs/kinetic_recycle.tres",
	"unlock_buff_sentinel": "res://data/buffs/sentinel_matrix.tres",
}

func load_pool_entries() -> Array:
	var out := load_base_pool_entries_internal()  # always-on 11
	for key in UNLOCK_BUFFS:
		if MetaProgress.is_unlocked(StringName(key)):
			var def: BuffDef = load(UNLOCK_BUFFS[key])
			# append if can_offer
	return out
```

`RewardSystem` uses `load_pool_entries()`.

- [ ] **Step 3: QoL unlock `unlock_qol_wreck_ping`** — if timeboxed, show Label on minimap "废墟标记已解锁" and slightly larger wreck icons on minimap only when unlocked; else stub: unlock purchasable but effect = comment in workshop "小地图废墟高亮" and implement minimal: `minimap.gd` draws wrecks brighter when unlocked.

- [ ] **Step 4: Commit**

```bash
git commit -m "feat: meta-unlocked buffs enter reward pool"
```

---

### Task 14: Phase 2 tests + README + tag

**Files:**
- Modify: `README.md`
- Tests: ensure GUT all green

- [ ] **Step 1: Full GUT**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

- [ ] **Step 2: README** — Workshop, SC table, upgrade caps, buff rewards, economy, two-run persistence

- [ ] **Step 3: Commit + optional tag**

```bash
git add README.md
git commit -m "docs: world-v0.3 resource pressure, buffs, and meta roguelite"
git tag world-v0.3
```

---

## Spec coverage checklist

| Spec item | Task |
|-----------|------|
| Metal scarcity targets | 7 |
| Buff 3-pick permanent | 2–6 |
| No free module | 6 |
| Airdrop once | 3–4 |
| System mult hooks | 5 |
| SC payout | 9–11 |
| Workshop unlocks + caps | 10–12 |
| Forbidden meta combat mults | 10 (only listed upgrades) |
| M1 phase gate | 8 STOP |
| Pool gating | 13 |

## Notes for implementers

- Prefer TDD for pure logic (`BuffOfferLogic`, `RunBuffs` helpers, `MetaLogic`).
- Do not buff enemy waves in Phase 1.
- `user://meta_save.json` — document debug delete for reset meta.
- If `.tres` hand-authoring is painful, create buffs in a `BuffCatalog.gd` static Dictionary as fallback **only if** resources fail load; prefer `.tres` for consistency with modules.
