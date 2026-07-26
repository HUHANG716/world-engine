# Home Facilities, Jobs & Crafting Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Drive home-day production/housing/clinic from upgradable facilities and job pools; let the workshop upgrade buildings, assign jobs, and craft permanent base modules with Scrap Core.

**Architecture:** Pure `FacilityLogic` owns tables and math. `MetaProgress` stores levels/jobs. `HomeDayLogic` consumes `food_prod` / `clinic_power` / `housing_cap` from the snapshot. Workshop calls Meta APIs only.

**Tech Stack:** Godot 4.3+ GDScript, GUT

**Spec:** `docs/superpowers/specs/2026-07-26-home-facilities-jobs-design.md`

## Global Constraints

- Instant craft only; no queue, no comms tower, no specialists.
- Preserve chassis repair and expedition flows.
- Full test command:

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

### Task 1: FacilityLogic pure tables

**Files:**
- Create: `scripts/systems/facility_logic.gd`
- Create: `tests/unit/test_facility_logic.gd`

**Interfaces:**
```gdscript
FacilityLogic.housing_cap(dorm_level) -> int
FacilityLogic.greenhouse_base_food(level) -> int
FacilityLogic.workshop_eng_cap(level) -> int
FacilityLogic.workshop_discount(level) -> float  # 0.0, 0.1, 0.2
FacilityLogic.clinic_power(level) -> int
FacilityLogic.food_job_cap(greenhouse_level) -> int
FacilityLogic.med_job_cap(clinic_level) -> int
FacilityLogic.upgrade_cost(current_level) -> int  # -1 if maxed
FacilityLogic.day_inputs(dorm, green, work, clinic, jobs_food, jobs_eng, jobs_med, healthy) -> Dictionary
FacilityLogic.clamp_jobs(jobs_food, jobs_eng, jobs_med, healthy, green_lv, work_lv, clinic_lv) -> Dictionary
FacilityLogic.craft_cost(module_metal_cost, workshop_level) -> int
FacilityLogic.find_build_cell(chassis: Array) -> Vector2i  # (-999,-999) if none
FacilityLogic.append_module(chassis, id: StringName) -> Dictionary  # {ok, chassis, cell}
```

- [ ] **Step 1: Tests** for housing table, day_inputs food_prod = base+jobs_food, clamp reduces, craft_cost with discount, append_module adjacency on default chassis.

- [ ] **Step 2: Implement FacilityLogic**

Default chassis neighbors of core/legs: e.g. (0,1) free.

```gdscript
# day_inputs
food_prod = greenhouse_base_food(green) + maxi(0, jobs_food)
housing = housing_cap(dorm)
clinic = clinic_power(clinic)
# ignore eng for day settle this slice
```

- [ ] **Step 3: Pass tests + commit**

```bash
git commit -m "feat: add facility tables and job/craft math"
```

---

### Task 2: HomeDayLogic parametric produce/clinic

**Files:**
- Modify: `scripts/systems/home_day_logic.gd`
- Modify: `tests/unit/test_home_day_logic.gd`

- [ ] Replace `DAILY_FOOD_PROD` usage with `int(state.get("food_prod", 3))`
- [ ] Clinic loop: `healed < int(state.get("clinic_power", 1))`
- [ ] `_clone_state` copies `food_prod`, `clinic_power`
- [ ] Update tests: explicit food_prod in state; test clinic_power=1 only heals one of two sick when medicine=2

- [ ] Commit: `feat: drive home day from facility food_prod and clinic_power`

---

### Task 3: MetaProgress fields + APIs

**Files:**
- Modify: `autoload/meta_progress.gd`
- Extend: `tests/unit/test_facility_logic.gd` or `test_home_day_logic.gd`

```gdscript
var dorm_level := 1
var greenhouse_level := 1
var workshop_level := 1
var clinic_level := 1
var jobs_food := 1
var jobs_eng := 0
var jobs_med := 0
```

**APIs:**
```gdscript
func sync_housing_from_facilities() -> void
func try_upgrade_facility(id: StringName) -> bool  # &"dorm"|"greenhouse"|"workshop"|"clinic"
func set_job(kind: StringName, value: int) -> void  # clamps
func try_craft_base_module(id: StringName) -> bool
```

`home_state_dict` / settle:
```gdscript
func settle_checkpoint(insured_amount: int, incoming: Dictionary = {}) -> Dictionary:
	scrap_core += maxi(0, insured_amount)
	clamp via FacilityLogic
	sync_housing_from_facilities()
	var snap := home_state_dict()
	var inputs := FacilityLogic.day_inputs(...)
	snap["food_prod"] = inputs["food_prod"]
	snap["housing_cap"] = inputs["housing_cap"]
	snap["clinic_power"] = inputs["clinic_power"]
	var r := HomeDayLogic.resolve(snap, incoming)
	apply_day_result(r)
	return r
```

Load/save new fields. After load, `clamp_jobs` + sync housing.

Metal cost for craft: load ModuleDef from ModuleCatalog or small id→cost map in FacilityLogic (prefer catalog if already used in ChassisLogic).

- [ ] Commit: `feat: persist facilities jobs and craft into base chassis`

---

### Task 4: Workshop UI

**Files:**
- Modify: `ui/workshop.gd`

Add sections after status / before or after chassis:

**Facilities box** — 4 buttons upgrade  
**Jobs box** — 3 rows Label + "-" "+"  
**Craft** — buttons per craftable id (disabled if eng=0 or can't afford)

`_refresh` rebuilds these like chassis list.

- [ ] Optional smoke test instantiate workshop  
- [ ] Commit: `feat: workshop facilities jobs and crafting UI`

---

### Task 5: README + full suite

- Document facilities/jobs/craft one short subsection
- Full GUT
- Commit: `docs: document home facilities and jobs`

---

## Self-Review Gate

- Job totals never exceed healthy_count after clamp
- Day food uses greenhouse+jobs not hard-coded 3 only (unless lv1+0 jobs equals 3)
- Craft never adds core; never writes temporary run modules
- Old saves get level 1 defaults
- 全 suite green

## Execution options

1. Subagent-Driven (this session)  
2. Parallel Session (worktree + executing-plans)
