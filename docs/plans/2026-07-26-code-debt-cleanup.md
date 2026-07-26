# Code Debt Cleanup Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Remove dead `hazard` keys, extract POI combat composition into pure `PoiCombatLogic`, and fix `test_run_buffs` orphans — behavior-preserving.

**Architecture:** `PoiCombatLogic` (static/RefCounted) owns guard/mine job tables keyed by `kind` strings. `MapPoi` keeps scene FSM, visuals, rewards, and maps `kind` → PackedScene then spawns. Hazard field deleted from `Balance.ZONE_DIFFICULTY`. Tests free standalone RunBuffs nodes via autofree.

**Tech Stack:** Godot 4.3+ / GDScript, GUT unit tests  
**Design:** `docs/plans/2026-07-26-code-debt-cleanup-design.md`

**GUT command:**
```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

### Task 1: Delete dead `hazard` field

**Files:**
- Modify: `data/balance.gd` (`ZONE_DIFFICULTY` entries)
- Test: `tests/unit/test_zone_hazard.gd` (add assert) or new assert in existing file

**Step 1: Write the failing test**

Add to `tests/unit/test_zone_hazard.gd`:

```gdscript
func test_zone_difficulty_has_no_hazard_key() -> void:
	for id in ["a", "b", "c", "d"]:
		var d: Dictionary = Balance.zone_diff(id)
		assert_false(d.has("hazard"), "zone %s should not expose dead hazard key" % id)
```

**Step 2: Run test to verify it fails**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_zone_hazard -gexit
```

Expected: FAIL — `hazard` still present on c/d (and possibly a/b with 0.0).

**Step 3: Remove hazard keys**

In `data/balance.gd`, delete every `"hazard": ...` line inside `ZONE_DIFFICULTY` for a/b/c/d. Leave `power`, `hp`, `dmg`, `spd`, `prepare`, `label` unchanged.

**Step 4: Run tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_zone_hazard -gexit
```

Expected: PASS. Grep repo for `hazard` under `scripts/` and `data/` — no gameplay readers of zone hazard DPS.

**Step 5: Commit**

```bash
git add data/balance.gd tests/unit/test_zone_hazard.gd
git commit -m "refactor: remove unused ZONE_DIFFICULTY hazard keys"
```

---

### Task 2: PoiCombatLogic — zone mult + outpost plan (TDD)

**Files:**
- Create: `scripts/systems/poi_combat_logic.gd`
- Create: `tests/unit/test_poi_combat_logic.gd`

**Step 1: Write failing tests**

Create `tests/unit/test_poi_combat_logic.gd`:

```gdscript
extends GutTest


func test_zone_mult_base_without_escalation() -> void:
	assert_almost_eq(PoiCombatLogic.zone_mult("a", 0.0), 1.0, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("b", 0.0), 1.15, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("c", 0.0), 1.35, 0.001)
	assert_almost_eq(PoiCombatLogic.zone_mult("d", 0.0), 1.55, 0.001)


func test_zone_mult_scales_with_escalation() -> void:
	var base := PoiCombatLogic.zone_mult("b", 0.0)
	var high := PoiCombatLogic.zone_mult("b", 1.0)
	assert_gt(high, base)
	assert_almost_eq(high, base * (1.0 + 0.45), 0.001)


func test_outpost_plan_zone_a_non_elite_is_light() -> void:
	var jobs: Array = PoiCombatLogic.outpost_guard_jobs("a", false, 0.0)
	assert_eq(jobs.size(), 2)
	var kinds: Array[String] = []
	for j in jobs:
		kinds.append(str(j["kind"]))
	assert_eq(kinds, ["sweeper", "spitfire"])
	assert_true(jobs[0].has("hp") and jobs[0].has("spd") and jobs[0].has("dmg") and jobs[0].has("iv") and jobs[0].has("legs"))


func test_outpost_plan_zone_b_leads_silencer() -> void:
	var jobs: Array = PoiCombatLogic.outpost_guard_jobs("b", false, 0.0)
	assert_eq(str(jobs[0]["kind"]), "silencer")
	assert_gte(jobs.size(), 3)


func test_outpost_plan_zone_c_or_elite_leads_caller() -> void:
	var c_jobs: Array = PoiCombatLogic.outpost_guard_jobs("c", false, 0.0)
	assert_eq(str(c_jobs[0]["kind"]), "caller")
	var elite_a: Array = PoiCombatLogic.outpost_guard_jobs("a", true, 0.0)
	assert_eq(str(elite_a[0]["kind"]), "caller")


func test_elite_high_escalation_adds_extra_sweeper() -> void:
	var low: Array = PoiCombatLogic.outpost_guard_jobs("b", true, 0.0)
	var high: Array = PoiCombatLogic.outpost_guard_jobs("b", true, 0.5)
	assert_eq(high.size(), low.size() + 1)
```

**Step 2: Run tests — expect FAIL**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_poi_combat_logic -gexit
```

Expected: parse/load fail or missing class `PoiCombatLogic`.

**Step 3: Implement `scripts/systems/poi_combat_logic.gd`**

Mirror **exactly** the formulas in current `map_poi.gd` `_zone_mult` / `_spawn_outpost_guards` (jobs use `"kind"` string instead of `"scene"`):

```gdscript
class_name PoiCombatLogic
extends RefCounted


static func zone_mult(zone_id: String, escalation: float) -> float:
	var zmult := 1.0
	match zone_id:
		"b":
			zmult = 1.15
		"c":
			zmult = 1.35
		"d":
			zmult = 1.55
	zmult *= 1.0 + clampf(escalation, 0.0, 1.0) * 0.45
	return zmult


## elite = true for elite_cache POIs.
static func outpost_guard_jobs(zone_id: String, elite: bool, escalation: float) -> Array:
	var zmult := zone_mult(zone_id, escalation)
	var jobs: Array = []
	if zone_id == "a" and not elite:
		jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
		jobs.append(_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false))
		return jobs
	if zone_id in ["c", "d"] or elite:
		jobs.append(_job("caller", Balance.CALLER_HP * 1.1 * zmult, Balance.CALLER_SPEED, Balance.CALLER_DAMAGE * zmult, Balance.CALLER_ATTACK_INTERVAL, false))
	else:
		jobs.append(_job("silencer", Balance.SILENCER_HP * zmult, Balance.SILENCER_SPEED, Balance.SILENCER_DAMAGE * zmult, Balance.SILENCER_ATTACK_INTERVAL, false))
	jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
	jobs.append(_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false))
	if elite or zone_id in ["c", "d"]:
		jobs.append(_job("cutter", Balance.CUTTER_HP * zmult, Balance.CUTTER_SPEED, Balance.CUTTER_DAMAGE * zmult, Balance.CUTTER_ATTACK_INTERVAL, true))
	if elite and escalation >= 0.5:
		jobs.append(_job("sweeper", Balance.SWEEPER_HP * 1.2 * zmult, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE * zmult, 1.0, false))
	return jobs


static func _job(kind: String, hp: float, spd: float, dmg: float, iv: float, legs: bool) -> Dictionary:
	return {"kind": kind, "hp": hp, "spd": spd, "dmg": dmg, "iv": iv, "legs": legs}
```

**Step 4: Run tests — expect PASS**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_poi_combat_logic -gexit
```

**Step 5: Commit**

```bash
git add scripts/systems/poi_combat_logic.gd tests/unit/test_poi_combat_logic.gd
git commit -m "feat: add PoiCombatLogic outpost guard plans"
```

---

### Task 3: PoiCombatLogic — mine guards + pressure job

**Files:**
- Modify: `scripts/systems/poi_combat_logic.gd`
- Modify: `tests/unit/test_poi_combat_logic.gd`

**Step 1: Write failing tests**

```gdscript
func test_mine_guard_jobs_base_four() -> void:
	var jobs: Array = PoiCombatLogic.mine_guard_jobs("a", 0.0)
	assert_eq(jobs.size(), 4)
	assert_eq(str(jobs[0]["kind"]), "sweeper")
	assert_eq(str(jobs[1]["kind"]), "sweeper")
	assert_eq(str(jobs[2]["kind"]), "spitfire")
	assert_eq(str(jobs[3]["kind"]), "leech")


func test_mine_guard_adds_brute_on_c_or_high_esc() -> void:
	assert_eq(PoiCombatLogic.mine_guard_jobs("c", 0.0).size(), 5)
	assert_eq(str(PoiCombatLogic.mine_guard_jobs("c", 0.0)[4]["kind"]), "brute")
	assert_eq(PoiCombatLogic.mine_guard_jobs("a", 0.55).size(), 5)


func test_mine_pressure_job_kinds() -> void:
	var spit: Dictionary = PoiCombatLogic.mine_pressure_job(true)
	assert_eq(str(spit["kind"]), "spitfire")
	var sw: Dictionary = PoiCombatLogic.mine_pressure_job(false)
	assert_eq(str(sw["kind"]), "sweeper")
```

**Step 2: Run — FAIL** (methods missing)

**Step 3: Implement** (match `map_poi.gd` `_spawn_mine_guards` / `_spawn_mine_pressure` stats):

```gdscript
static func mine_guard_jobs(zone_id: String, escalation: float) -> Array:
	var zmult := zone_mult(zone_id, escalation)
	var jobs: Array = [
		_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE * zmult, 1.0, false),
		_job("sweeper", Balance.SWEEPER_HP * 1.15 * zmult, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE * zmult, 1.0, false),
		_job("spitfire", Balance.SPITFIRE_HP * zmult, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE * zmult, Balance.SPITFIRE_ATTACK_INTERVAL, false),
		_job("leech", Balance.LEECH_HP * zmult, Balance.LEECH_SPEED, Balance.LEECH_DAMAGE, 1.0, false),
	]
	if zone_id in ["c", "d"] or escalation >= 0.55:
		jobs.append(_job("brute", Balance.BRUTE_HP * 0.9 * zmult, Balance.BRUTE_SPEED, Balance.BRUTE_DAMAGE * zmult, 1.3, false))
	return jobs


## use_spitfire: true → spit; false → sweeper (caller rolls randf).
static func mine_pressure_job(use_spitfire: bool) -> Dictionary:
	if use_spitfire:
		return _job("spitfire", Balance.SPITFIRE_HP * 0.9, Balance.SPITFIRE_SPEED, Balance.SPITFIRE_DAMAGE, Balance.SPITFIRE_ATTACK_INTERVAL, false)
	return _job("sweeper", Balance.SWEEPER_HP, Balance.SWEEPER_SPEED * 1.05, Balance.SWEEPER_DAMAGE, 1.0, false)
```

**Step 4: Run — PASS**

**Step 5: Commit**

```bash
git add scripts/systems/poi_combat_logic.gd tests/unit/test_poi_combat_logic.gd
git commit -m "feat: PoiCombatLogic mine guard and pressure jobs"
```

---

### Task 4: Wire MapPoi to PoiCombatLogic

**Files:**
- Modify: `scripts/world/map_poi.gd`

**Step 1: Add kind → scene helper**

Near top of `MapPoi` (keep existing PackedScene consts):

```gdscript
func _scene_for_kind(kind: String) -> PackedScene:
	match kind:
		"sweeper":
			return SWEEPER
		"cutter":
			return CUTTER
		"spitfire":
			return SPIT
		"brute":
			return BRUTE
		"leech":
			return LEECH
		"silencer":
			return SILENCER_SCENE
		"caller":
			return CALLER_SCENE
		_:
			return SWEEPER
```

**Step 2: Replace `_zone_mult`**

```gdscript
func _zone_mult() -> float:
	return PoiCombatLogic.zone_mult(zone_id, AmbientSpawnLogic.escalation(RunState.repair))
```

(Or inline callers and delete `_zone_mult` if unused after.)

**Step 3: Replace `_spawn_outpost_guards` body**

```gdscript
func _spawn_outpost_guards(machine: Machine) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var esc := AmbientSpawnLogic.escalation(RunState.repair)
	var elite := poi_type == "elite_cache"
	var jobs: Array = PoiCombatLogic.outpost_guard_jobs(zone_id, elite, esc)
	for i in jobs.size():
		var job: Dictionary = jobs[i].duplicate()
		job["scene"] = _scene_for_kind(str(job["kind"]))
		_spawn_guard(parent, machine, job, i, jobs.size())
```

**Step 4: Replace `_spawn_mine_guards` similarly** with `PoiCombatLogic.mine_guard_jobs(zone_id, esc)`.

**Step 5: Replace `_spawn_mine_pressure` job construction** with:

```gdscript
var job: Dictionary = PoiCombatLogic.mine_pressure_job(randf() < 0.45)
job["scene"] = _scene_for_kind(str(job["kind"]))
_spawn_guard(parent, machine, job, randi() % 5, 5)
```

**Step 6: Run full suite**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: all pass. Manually sanity: outpost A still 2 trash; B starts with silencer.

**Step 7: Commit**

```bash
git add scripts/world/map_poi.gd
git commit -m "refactor: MapPoi delegates combat jobs to PoiCombatLogic"
```

---

### Task 5: Fix run_buffs test orphans

**Files:**
- Modify: `tests/unit/test_run_buffs.gd`

**Step 1: Change `_make` to autofree**

```gdscript
func _make() -> Node:
	var rb: Node = load("res://scripts/systems/run_buffs.gd").new()
	add_child_autofree(rb)
	return rb
```

Remove any need for manual free. Keep `rb.reset()` calls.

**Step 2: Run**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gprefix=test_run_buffs -gexit
```

Expected: all 8 tests PASS, **Orphans: 0** (or script not listed under orphans).

**Step 3: Full suite once**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: all green, no run_buffs orphans block.

**Step 4: Commit**

```bash
git add tests/unit/test_run_buffs.gd
git commit -m "test: autofree RunBuffs instances to clear GUT orphans"
```

---

### Task 6: Final verification

**Step 1: Full GUT**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: all tests pass; 0 orphans from `test_run_buffs`.

**Step 2: Grep sanity**

```bash
rg 'hazard' data/balance.gd scripts/
rg 'outpost_guard_jobs|PoiCombatLogic' scripts/
```

Expected: no zone `hazard` keys; MapPoi uses PoiCombatLogic.

**Step 3: Optional doc touch**

If README mentions zone hazard HP DPS, remove that line only. Do **not** rewrite design history docs.

**Step 4: Commit** only if doc changed; else done.

---

## Execution notes

- **Do not** change combat numbers while extracting — copy formulas from current `map_poi.gd`.
- **Do not** commit unrelated dirty worktree files (e.g. prior balance pass) unless the user asks; stage only task files.
- Prefer TDD order per task; if a test fails after MapPoi wire-up, diff job arrays vs old inline tables before “fixing” numbers.
