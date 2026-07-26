# Home Day Settlement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After each expedition segment, run a deterministic home day (food, three-stage health, housing leave, clinic) via pure `HomeDayLogic`, persist on `MetaProgress`, and show status/forecast in workshop and checkpoint UI.

**Architecture:** Keep scrap insurance, then snapshot Meta → `HomeDayLogic.resolve` → write back. `home_day` increments only inside resolve. Expedition checkpoint UI reads `log` + `forecast`. No building/job systems this slice.

**Tech Stack:** Godot 4.3+ GDScript, GUT

**Spec:** `docs/superpowers/specs/2026-07-26-home-day-settlement-design.md`

## Global Constraints

- Slice 3 only. Facilities/jobs/specialists/rescue run are out.
- `incoming.food/medicine/survivors` may be 0; struct must exist.
- Do not double-increment `home_day` (remove from old `settle_checkpoint` path).
- Baseline: run full suite before starting; note count.
- Full test command:

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

## File Map

### Create
- `scripts/systems/home_day_logic.gd`
- `tests/unit/test_home_day_logic.gd`

### Modify
- `autoload/meta_progress.gd`
- `scripts/systems/expedition_system.gd` (`_reach_checkpoint`)
- `ui/workshop.gd`
- `README.md`
- Possibly `scripts/systems/meta_logic.gd` if checkpoint_result is refactored

---

### Task 1: Pure HomeDayLogic

**Files:**
- Create: `scripts/systems/home_day_logic.gd`
- Create: `tests/unit/test_home_day_logic.gd`

**Constants:**
```gdscript
const DAILY_FOOD_PROD := 3
const FOOD_PER_PERSON := 1
```

**State dict keys:**  
`food`, `medicine`, `housing_cap`, `healthy_count`, `hungry_count`, `sick_count`, `days_unhoused`, `home_day`

**Interfaces:**
- `HomeDayLogic.population(state) -> int`
- `HomeDayLogic.resolve(state: Dictionary, incoming: Dictionary) -> Dictionary`  
  → `{ "state": Dictionary, "log": PackedStringArray, "forecast": Dictionary }`
- `HomeDayLogic.forecast_only(state) -> Dictionary` (optional helper: resolve clone with empty incoming and discard, or dedicated)

- [ ] **Step 1: Failing tests**

```gdscript
# tests/unit/test_home_day_logic.gd
extends GutTest


func _base_state() -> Dictionary:
	return {
		"food": 8,
		"medicine": 2,
		"housing_cap": 6,
		"healthy_count": 4,
		"hungry_count": 0,
		"sick_count": 0,
		"days_unhoused": 0,
		"home_day": 0,
	}


func test_population_sum() -> void:
	var s := _base_state()
	assert_eq(HomeDayLogic.population(s), 4)


func test_feed_all_when_food_enough() -> void:
	var s := _base_state()
	s["food"] = 10
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["healthy_count"]), 4)
	assert_eq(int(n["hungry_count"]), 0)
	# 10 + 3 prod - 4 eat = 9
	assert_eq(int(n["food"]), 9)
	assert_eq(int(n["home_day"]), 1)


func test_no_food_healthy_become_hungry() -> void:
	var s := _base_state()
	s["food"] = 0
	# prod 3 feeds 3, 1 unfed → 1 hungry
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(HomeDayLogic.population(n), 4)
	assert_eq(int(n["hungry_count"]), 1)
	assert_eq(int(n["healthy_count"]), 3)


func test_hungry_then_sick_then_death() -> void:
	var s := _base_state()
	s["healthy_count"] = 0
	s["hungry_count"] = 1
	s["food"] = 0
	# After prod 3: if only 1 person, they get fed — force zero prod path via override if needed.
	# Better: set DAILY use through feeding with food=0 and mock by setting prod in test via
	# resolve with special: use food=0, housing high, and population 1 hungry, and
	# temporarily rely on implementation reading HomeDayLogic.DAILY_FOOD_PROD.
	# For strict death: 1 sick, food=0, DAILY_FOOD_PROD=0 — prefer inject incoming and
	# set constant; if constant is const, use enough people that prod cannot cover.
	s = {
		"food": 0, "medicine": 0, "housing_cap": 10,
		"healthy_count": 0, "hungry_count": 0, "sick_count": 5,
		"days_unhoused": 0, "home_day": 0,
	}
	# prod 3 feeds 3 sick (priority), 2 unfed sick die
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["sick_count"]), 3)  # 3 fed stay sick until clinic; wait — fed sick stay sick
	# Unfed sick die: 2 deaths → sick 3 remain
	assert_eq(HomeDayLogic.population(n), 3)


func test_clinic_heals_sick() -> void:
	var s := _base_state()
	s["healthy_count"] = 0
	s["sick_count"] = 2
	s["medicine"] = 2
	s["food"] = 10
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	assert_eq(int(n["sick_count"]), 0)
	assert_eq(int(n["healthy_count"]), 2)
	assert_eq(int(n["medicine"]), 0)


func test_survivors_join_and_eat() -> void:
	var s := _base_state()
	s["food"] = 10
	var r := HomeDayLogic.resolve(s, {"survivors": 2, "food": 0, "medicine": 0})
	var n: Dictionary = r["state"]
	assert_eq(HomeDayLogic.population(n), 6)
	# 10+3 - 6 = 7
	assert_eq(int(n["food"]), 7)


func test_unhoused_two_days_leave() -> void:
	var s := _base_state()
	s["housing_cap"] = 2
	s["healthy_count"] = 4
	s["food"] = 20
	s["days_unhoused"] = 1  # already one day unhoused
	var r := HomeDayLogic.resolve(s, {})
	var n: Dictionary = r["state"]
	# unhoused=2, days becomes 2 → 2 leave
	assert_eq(HomeDayLogic.population(n), 2)


func test_forecast_present() -> void:
	var r := HomeDayLogic.resolve(_base_state(), {})
	assert_true(r.has("forecast"))
	assert_true(r["forecast"].has("food"))
```

Refine the sick/death test when implementing so numbers match the exact feed priority.

- [ ] **Step 2: Run — expect missing class**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_home_day_logic -gexit
```

- [ ] **Step 3: Implement `home_day_logic.gd`**

Implement exactly the order in the design doc. Keep functions small: `_add_incoming`, `_produce`, `_feed`, `_housing`, `_clinic`, `_bump_day`, `_build_forecast`.

Feed algorithm sketch:
```gdscript
# Build queue of people as array of stage tags, sick first when allocating scarce food
# Or: count unfed = pop; fed = mini(food, pop); food -= fed
# Then apply "not fed" deterioration starting from healthy upward or per design priority for who stays fed:
# Design: when short, feed sick first — so mark fed counts: fs=mini(sick, food), ...
```

- [ ] **Step 4: Tests pass**

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/home_day_logic.gd tests/unit/test_home_day_logic.gd
git commit -m "feat: add deterministic home day settlement logic"
```

---

### Task 2: MetaProgress fields + apply_day_result

**Files:**
- Modify: `autoload/meta_progress.gd`
- Modify: `scripts/systems/meta_logic.gd` (optional thin wrapper)
- Extend tests

**Fields:**
```gdscript
var food: int = 8
var medicine: int = 2
var housing_cap: int = 6
var healthy_count: int = 4
var hungry_count: int = 0
var sick_count: int = 0
var days_unhoused: int = 0
# home_day already exists
```

- [ ] **Step 1: Tests**

```gdscript
func test_meta_snapshot_and_apply_day() -> void:
	MetaProgress.healthy_count = 4
	MetaProgress.food = 8
	MetaProgress.home_day = 2
	var snap := MetaProgress.home_state_dict()
	var r := HomeDayLogic.resolve(snap, {})
	MetaProgress.apply_day_result(r)
	assert_eq(MetaProgress.home_day, 3)
```

- [ ] **Step 2: Implement**

```gdscript
func home_state_dict() -> Dictionary:
	return {
		"food": food,
		"medicine": medicine,
		"housing_cap": housing_cap,
		"healthy_count": healthy_count,
		"hungry_count": hungry_count,
		"sick_count": sick_count,
		"days_unhoused": days_unhoused,
		"home_day": home_day,
	}


func apply_day_result(result: Dictionary) -> void:
	var n: Dictionary = result["state"]
	food = int(n["food"])
	medicine = int(n["medicine"])
	housing_cap = int(n["housing_cap"])
	healthy_count = int(n["healthy_count"])
	hungry_count = int(n["hungry_count"])
	sick_count = int(n["sick_count"])
	days_unhoused = int(n["days_unhoused"])
	home_day = int(n["home_day"])
	save()


func population() -> int:
	return healthy_count + hungry_count + sick_count
```

Load/save all new fields with `Dictionary.get` defaults.  
On first load without keys, keep defaults (new game feel).

**Refactor `settle_checkpoint`:**
```gdscript
func settle_checkpoint(insured_amount: int, incoming: Dictionary = {}) -> Dictionary:
	# 1) scrap only via MetaLogic or inline
	scrap_core += maxi(0, insured_amount)
	# 2) day resolve (includes home_day++)
	var r := HomeDayLogic.resolve(home_state_dict(), incoming)
	apply_day_result(r)
	return r  # for UI
```

Remove old `MetaLogic.checkpoint_result` day increment **or** stop using it for day. Update `test_meta_logic.gd` accordingly:
- Keep scrap math test pure in MetaLogic if desired
- Day tests move to home_day / meta apply

- [ ] **Step 3: Fix `test_meta_logic` checkpoint tests**

If `checkpoint_result` still exists for scrap-only:
```gdscript
# home_day no longer in checkpoint_result — update tests to HomeDayLogic
```

- [ ] **Step 4: Commit**

```bash
git add autoload/meta_progress.gd scripts/systems/meta_logic.gd tests/unit/test_meta_logic.gd tests/unit/test_home_day_logic.gd
git commit -m "feat: persist home population and apply day results"
```

---

### Task 3: Expedition checkpoint wiring

**Files:**
- Modify: `scripts/systems/expedition_system.gd`
- Modify: `tests/unit/test_expedition_flow.gd` or `test_expedition_state.gd`

- [ ] **Step 1: Test**

```gdscript
func test_checkpoint_advances_home_day_via_settle() -> void:
	MetaProgress.home_day = 1
	MetaProgress.food = 20
	MetaProgress.healthy_count = 2
	# Simulate reach checkpoint internals:
	var before := MetaProgress.home_day
	var r := MetaProgress.settle_checkpoint(0, {})
	assert_eq(MetaProgress.home_day, before + 1)
	assert_true(r.has("forecast"))
```

In `_reach_checkpoint`:
```gdscript
	var secured := RunState.insure_current_segment()
	var incoming := {
		"food": 0,
		"medicine": 0,
		"survivors": 0,
	}
	var day_result := MetaProgress.settle_checkpoint(secured, incoming)
	RunState.home_days_advanced += 1
	# Build hint from day_result log + forecast + scrap
```

Hint example:
```gdscript
	var fc: Dictionary = day_result.get("forecast", {})
	var hint := "保险💠%d · 第%d天 · 人口%d · 🍞%d · 预测🍞%d" % [
		secured, MetaProgress.home_day, MetaProgress.population(),
		MetaProgress.food, int(fc.get("food", MetaProgress.food)),
	]
```

- [ ] **Step 2–4: Implement, test expedition_flow still opens checkpoint, commit**

```bash
git commit -m "feat: run home day settle at expedition checkpoints"
```

---

### Task 4: Workshop status line

**Files:**
- Modify: `ui/workshop.gd`

- [ ] **Step 1: In `_refresh`**

```gdscript
	_sc_label.text = "第 %d 天 · 人口 %d（健%d/饿%d/病%d）· 🍞%d · 💊%d · 床%d · 💠%d" % [
		MetaProgress.home_day,
		MetaProgress.population(),
		MetaProgress.healthy_count,
		MetaProgress.hungry_count,
		MetaProgress.sick_count,
		MetaProgress.food,
		MetaProgress.medicine,
		MetaProgress.housing_cap,
		MetaProgress.scrap_core,
	]
```

Update help blurb: 完成远征区段会结算家园一天（食物与健康）。

- [ ] **Step 2: Commit**

```bash
git commit -m "feat: show home day population status in workshop"
```

---

### Task 5: README + full suite

- [ ] **Step 1: README bullet** under 家园 / 撤离点:

```text
- 每完成一个远征区段：保险战利品 → 家园日结（进食、住房、诊所）→ 显示次日预测后再选择回家或继续。
- 人口为健康/饥饿/患病三池；食物不足时确定性恶化，无随机暴毙。
```

- [ ] **Step 2: Full suite**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

- [ ] **Step 3: Commit**

```bash
git commit -m "docs: document home day settlement loop"
```

---

## Self-Review Gate

- `home_day` increments once per segment end only
- Feed priority and death rules match unit tests
- Old saves get defaults via `.get`
- Scrap insurance still instant and non-rolling-back
- Zero pop does not crash
- Full GUT green

## Execution

Plan complete at `docs/superpowers/plans/2026-07-26-home-day-settlement.md`.

**1. Subagent-Driven (this session)**  
**2. Parallel Session (worktree + executing-plans)**  

Note: slice 2 (`persistent-chassis`) is still unimplemented; slice 3 does not hard-depend on it. Can run in a new branch/worktree from current main.
