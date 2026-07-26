# Persistent Base Chassis Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Persist a home base chassis across expeditions; sync base-module destruction on run end; repair destroyed base parts in the workshop with Scrap Core; keep temporary run modules out of the save.

**Architecture:** Pure `ChassisLogic` owns default layout, normalize, sync, and repair math. `MetaProgress.base_chassis` is the durable snapshot. `RunState` tracks which cells are base vs temporary this run. `Machine` applies the base at spawn, marks paid places temporary, and marks base cells destroyed on `_destroy_cell`. `finish_expedition` always runs one sync+save. Workshop lists chassis rows and calls repair.

**Tech Stack:** Godot 4.3+ GDScript, existing GUT

**Spec:** `docs/superpowers/specs/2026-07-26-persistent-chassis-design.md`

## Global Constraints

- Slice 2 only — no manufacturing queue, no temp-module route rewards, no home-day sim.
- Core never stored as `destroyed: true`; defeat still ends the run.
- Sync chassis only on expedition end (all outcomes), not at segment checkpoints.
- Preserve existing JSON keys; `base_chassis` loads with default via normalize.
- Baseline before this plan: 196 tests / 1000 asserts pass.
- Full test command:

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

## File Map

### Create

| Path | Responsibility |
|---|---|
| `scripts/systems/chassis_logic.gd` | Pure default/normalize/sync/repair |
| `tests/unit/test_chassis_logic.gd` | Pure + light integration checks |

### Modify

| Path | Responsibility |
|---|---|
| `autoload/meta_progress.gd` | `base_chassis`, load/save, `try_repair_base_module` |
| `autoload/run_state.gd` | base/temp cell maps; clear on reset; sync hook in `finish_expedition` |
| `scripts/machine/machine.gd` | apply base instead of hard-coded start; classify place/destroy |
| `ui/workshop.gd` | list base modules + repair buttons |
| `tests/unit/test_machine.gd` | still works with base apply / PREPARE |
| `tests/unit/test_meta_logic.gd` or new meta save tests if needed | chassis load default |

---

### Task 1: Pure ChassisLogic

**Files:**
- Create: `scripts/systems/chassis_logic.gd`
- Create: `tests/unit/test_chassis_logic.gd`

**Interfaces:**
- `ChassisLogic.default_chassis() -> Array`
- `ChassisLogic.normalize(data) -> Array`
- `ChassisLogic.entry(cell, id, destroyed=false) -> Dictionary`
- `ChassisLogic.sync_from_run(base_chassis, base_module_ids, base_destroyed) -> Array`
- `ChassisLogic.repair_cost(id: StringName) -> int`
- `ChassisLogic.apply_repair(chassis, cell_x, cell_y) -> Dictionary` → `{ok, chassis, cost}`

- [ ] **Step 1: Write failing tests**

```gdscript
# tests/unit/test_chassis_logic.gd
extends GutTest


func test_default_chassis_is_core_and_two_legs() -> void:
	var ch := ChassisLogic.default_chassis()
	assert_eq(ch.size(), 3)
	assert_eq(str(ch[0]["id"]), "core")
	assert_eq(ch[0]["cell"], [0, 0])
	assert_false(bool(ch[0]["destroyed"]))


func test_normalize_empty_becomes_default() -> void:
	assert_eq(ChassisLogic.normalize(null).size(), 3)
	assert_eq(ChassisLogic.normalize([]).size(), 3)


func test_sync_marks_destroyed_base_leg() -> void:
	var base := ChassisLogic.default_chassis()
	var ids := {Vector2i(1, 0): &"leg", Vector2i(-1, 0): &"leg", Vector2i(0, 0): &"core"}
	var destroyed := {Vector2i(1, 0): true}
	var next := ChassisLogic.sync_from_run(base, ids, destroyed)
	var right_leg: Dictionary = {}
	for e in next:
		if e["cell"] == [1, 0]:
			right_leg = e
	assert_true(bool(right_leg["destroyed"]))
	var left_leg: Dictionary = {}
	for e in next:
		if e["cell"] == [-1, 0]:
			left_leg = e
	assert_false(bool(left_leg["destroyed"]))


func test_sync_ignores_temporary_only_cells() -> void:
	var base := ChassisLogic.default_chassis()
	var ids := {Vector2i(0, 0): &"core", Vector2i(1, 0): &"leg", Vector2i(-1, 0): &"leg"}
	var destroyed := {Vector2i(0, 1): true}  # temp solar cell — not in base ids as base
	var next := ChassisLogic.sync_from_run(base, ids, destroyed)
	assert_eq(next.size(), 3)
	for e in next:
		assert_false(bool(e["destroyed"]))


func test_repair_cost_and_apply() -> void:
	var ch := ChassisLogic.default_chassis()
	ch[1]["destroyed"] = true  # leg at 1,0
	var cost := ChassisLogic.repair_cost(&"leg")
	assert_eq(cost, 9)  # ceil(18 * 0.5)
	var result := ChassisLogic.apply_repair(ch, 1, 0)
	assert_true(bool(result["ok"]))
	assert_eq(int(result["cost"]), 9)
	assert_false(bool(result["chassis"][1]["destroyed"]))


func test_repair_rejects_healthy() -> void:
	var ch := ChassisLogic.default_chassis()
	var result := ChassisLogic.apply_repair(ch, 1, 0)
	assert_false(bool(result["ok"]))
```

- [ ] **Step 2: Run focused test — expect parse failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_chassis_logic -gexit
```

- [ ] **Step 3: Implement**

```gdscript
# scripts/systems/chassis_logic.gd
class_name ChassisLogic
extends RefCounted


static func entry(cell: Vector2i, id: StringName, destroyed: bool = false) -> Dictionary:
	return {
		"cell": [cell.x, cell.y],
		"id": str(id),
		"destroyed": destroyed,
	}


static func default_chassis() -> Array:
	return [
		entry(Vector2i(0, 0), &"core", false),
		entry(Vector2i(1, 0), &"leg", false),
		entry(Vector2i(-1, 0), &"leg", false),
	]


static func normalize(data) -> Array:
	if data == null or typeof(data) != TYPE_ARRAY or (data as Array).is_empty():
		return default_chassis()
	var out: Array = []
	for item in data:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cell_arr = item.get("cell", [0, 0])
		if typeof(cell_arr) != TYPE_ARRAY or cell_arr.size() < 2:
			continue
		var id := str(item.get("id", ""))
		if id == "":
			continue
		out.append({
			"cell": [int(cell_arr[0]), int(cell_arr[1])],
			"id": id,
			"destroyed": bool(item.get("destroyed", false)) and id != "core",
		})
	if out.is_empty():
		return default_chassis()
	return out


static func sync_from_run(base_chassis: Array, base_module_ids: Dictionary, base_destroyed: Dictionary) -> Array:
	var out: Array = []
	for item in normalize(base_chassis):
		var cx := int(item["cell"][0])
		var cy := int(item["cell"][1])
		var cell := Vector2i(cx, cy)
		var id := str(item["id"])
		var destroyed := bool(item["destroyed"])
		if id == "core":
			destroyed = false
		elif base_module_ids.has(cell) and base_destroyed.get(cell, false):
			destroyed = true
		elif base_module_ids.has(cell) and not base_destroyed.get(cell, false):
			# Survived this run — clear prior destroyed if it was somehow placed
			destroyed = false
		out.append(entry(cell, StringName(id), destroyed))
	return out


static func repair_cost(id: StringName) -> int:
	if id == &"core":
		return 5
	# Prefer ModuleDef metal_cost when available via catalog path; fallback table for pure tests
	var costs := {
		&"leg": 18,
		&"solar": 18,
		&"battery": 22,
		&"purifier": 42,
		&"gun_turret": 38,
		&"scrap_arm": 26,
		&"armor_plate": 32,
		&"generator": 28,
	}
	var metal := int(costs.get(id, 20))
	return maxi(1, ceili(float(metal) * 0.5))


static func apply_repair(chassis: Array, cell_x: int, cell_y: int) -> Dictionary:
	var next: Array = normalize(chassis)
	for i in next.size():
		var e: Dictionary = next[i]
		if int(e["cell"][0]) == cell_x and int(e["cell"][1]) == cell_y:
			if not bool(e["destroyed"]):
				return {"ok": false, "chassis": next, "cost": 0}
			var cost := repair_cost(StringName(str(e["id"])))
			e = e.duplicate()
			e["destroyed"] = false
			next[i] = e
			return {"ok": true, "chassis": next, "cost": cost}
	return {"ok": false, "chassis": next, "cost": 0}
```

Note: For `repair_cost`, if you prefer loading real `ModuleDef` metal costs, resolve via `ModuleCatalog` only when `Engine.is_editor_hint()` is false and catalog is safe — keep the fallback map so pure tests stay hermetic.

- [ ] **Step 4: Re-import if needed and run tests — expect pass**

```bash
godot --path . --headless --import
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_chassis_logic -gexit
```

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/chassis_logic.gd tests/unit/test_chassis_logic.gd
git commit -m "feat: add pure chassis layout and repair logic"
```

---

### Task 2: MetaProgress persistence + repair API

**Files:**
- Modify: `autoload/meta_progress.gd`
- Modify: `tests/unit/test_chassis_logic.gd` (or `tests/unit/test_meta_chassis.gd`)

**Interfaces:**
- `MetaProgress.base_chassis: Array`
- `MetaProgress.ensure_base_chassis() -> void`
- `MetaProgress.try_repair_base_module(cell_x: int, cell_y: int) -> bool`

- [ ] **Step 1: Tests**

```gdscript
func test_meta_default_chassis_on_empty_save_fields() -> void:
	MetaProgress.base_chassis = []
	MetaProgress.ensure_base_chassis()
	assert_eq(MetaProgress.base_chassis.size(), 3)


func test_try_repair_spends_scrap_core() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.base_chassis[1]["destroyed"] = true
	MetaProgress.scrap_core = 20
	assert_true(MetaProgress.try_repair_base_module(1, 0))
	assert_eq(MetaProgress.scrap_core, 20 - ChassisLogic.repair_cost(&"leg"))
	assert_false(bool(MetaProgress.base_chassis[1]["destroyed"]))
```

- [ ] **Step 2: Run — expect fail**

- [ ] **Step 3: Implement in `meta_progress.gd`**

```gdscript
var base_chassis: Array = []


# in load_save after upgrade_levels:
	base_chassis = ChassisLogic.normalize(data.get("base_chassis", []))
	if not data.has("base_chassis"):
		# first migration — keep defaults already from normalize
		pass


# in save() data dict:
		"base_chassis": base_chassis,


func ensure_base_chassis() -> void:
	base_chassis = ChassisLogic.normalize(base_chassis)


func try_repair_base_module(cell_x: int, cell_y: int) -> bool:
	ensure_base_chassis()
	var result := ChassisLogic.apply_repair(base_chassis, cell_x, cell_y)
	if not bool(result["ok"]):
		return false
	var cost := int(result["cost"])
	if scrap_core < cost:
		return false
	scrap_core -= cost
	base_chassis = result["chassis"]
	save()
	return true
```

Also call `ensure_base_chassis()` at end of `load_save()` and in `_ready` after load so empty new games get defaults without a file.

- [ ] **Step 4: Tests pass**

- [ ] **Step 5: Commit**

```bash
git add autoload/meta_progress.gd tests/unit/test_chassis_logic.gd
git commit -m "feat: persist base chassis and workshop repair spend"
```

---

### Task 3: RunState base/temp tracking + finish sync

**Files:**
- Modify: `autoload/run_state.gd`
- Modify: `tests/unit/test_chassis_logic.gd` or `tests/unit/test_expedition_state.gd`

**Interfaces:**
- `RunState.base_module_ids: Dictionary`  # Vector2i -> StringName
- `RunState.base_destroyed: Dictionary`  # Vector2i -> bool
- `RunState.temporary_cells: Dictionary`  # Vector2i -> bool
- `RunState.register_base_cell(cell, id)`
- `RunState.mark_base_destroyed(cell)`
- `RunState.register_temporary_cell(cell)`
- `RunState.clear_chassis_tracking()`
- `finish_expedition` calls sync before emit

- [ ] **Step 1: Test**

```gdscript
func test_finish_expedition_syncs_base_damage_to_meta() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.scrap_core = 0
	RunState.reset()
	RunState.begin_expedition(1)
	RunState.register_base_cell(Vector2i(0, 0), &"core")
	RunState.register_base_cell(Vector2i(1, 0), &"leg")
	RunState.register_base_cell(Vector2i(-1, 0), &"leg")
	RunState.mark_base_destroyed(Vector2i(1, 0))
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	var found := false
	for e in MetaProgress.base_chassis:
		if e["cell"] == [1, 0]:
			assert_true(bool(e["destroyed"]))
			found = true
	assert_true(found)
```

- [ ] **Step 2: Run — fail**

- [ ] **Step 3: Implement tracking + in `finish_expedition`:**

```gdscript
	# after setting outcome / run_over, before signals:
	MetaProgress.ensure_base_chassis()
	MetaProgress.base_chassis = ChassisLogic.sync_from_run(
		MetaProgress.base_chassis,
		base_module_ids,
		base_destroyed
	)
	MetaProgress.save()
	# then existing phase COMPLETE + expedition_ended
```

Clear the three dicts in `reset()` / `clear_chassis_tracking()`.

- [ ] **Step 4: Pass focused expedition_state + chassis tests**

- [ ] **Step 5: Commit**

```bash
git add autoload/run_state.gd tests/unit/test_chassis_logic.gd tests/unit/test_expedition_state.gd
git commit -m "feat: sync base chassis damage when expedition ends"
```

---

### Task 4: Machine apply base + classify place/destroy

**Files:**
- Modify: `scripts/machine/machine.gd`
- Modify: `tests/unit/test_machine.gd`
- Modify: `tests/unit/test_chassis_logic.gd` (optional scene test)

**Interfaces:**
- `Machine.apply_base_chassis(chassis: Array) -> void`
- `_spawn_starting()` calls apply with `MetaProgress.base_chassis`
- `place_module`: if not free → `register_temporary_cell`
- `_destroy_cell`: if base cell → `mark_base_destroyed`

- [ ] **Step 1: Tests**

```gdscript
func test_apply_base_skips_destroyed_leg() -> void:
	var ch := ChassisLogic.default_chassis()
	ch[1]["destroyed"] = true
	machine.clear_all_modules_for_test()  # add helper or rebuild
	# Prefer: new machine with MetaProgress.base_chassis preset before add_child
```

Practical approach for tests:

```gdscript
func test_destroyed_base_leg_not_spawned() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.base_chassis[1]["destroyed"] = true  # (1,0) leg
	var m := preload("res://scenes/run/machine.tscn").instantiate() as Machine
	add_child_autofree(m)
	await get_tree().process_frame
	assert_false(m.modules.has(Vector2i(1, 0)))
	assert_true(m.modules.has(Vector2i(0, 0)))
	assert_true(m.modules.has(Vector2i(-1, 0)))
	assert_true(RunState.base_module_ids.has(Vector2i(1, 0)))


func test_paid_place_registers_temporary() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_true(RunState.temporary_cells.get(Vector2i(0, 1), false))


func test_destroy_base_marks_runstate() -> void:
	# machine starts with base legs
	machine.apply_damage_to_cell(Vector2i(1, 0), 999.0)
	assert_true(RunState.base_destroyed.get(Vector2i(1, 0), false))
```

- [ ] **Step 2: Fail**

- [ ] **Step 3: Implement**

```gdscript
func _spawn_starting() -> void:
	MetaProgress.ensure_base_chassis()
	apply_base_chassis(MetaProgress.base_chassis)


func apply_base_chassis(chassis: Array) -> void:
	RunState.clear_chassis_tracking()
	# If modules already present (re-entry), clear them first only when empty expected at start
	for item in ChassisLogic.normalize(chassis):
		var cell := Vector2i(int(item["cell"][0]), int(item["cell"][1]))
		var id := StringName(str(item["id"]))
		RunState.register_base_cell(cell, id)
		if bool(item["destroyed"]):
			RunState.mark_base_destroyed(cell)
			continue
		place_module(cell, id, true)
		# place_module must NOT mark base free-places as temporary
```

In `place_module` after success:

```gdscript
	if not free:
		RunState.register_temporary_cell(cell)
		RunState.modules_built += 1
```

(move modules_built into that branch — already only when not free)

In `_destroy_cell` before remove:

```gdscript
	if RunState.base_module_ids.has(cell):
		RunState.mark_base_destroyed(cell)
	RunState.temporary_cells.erase(cell)
```

**Important:** `place_module(..., free=true)` for base must not call `register_temporary_cell`.

- [ ] **Step 4: All machine + chassis + damage tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_machine -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_chassis -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_damage -gexit
```

- [ ] **Step 5: Commit**

```bash
git add scripts/machine/machine.gd tests/unit/test_machine.gd tests/unit/test_chassis_logic.gd
git commit -m "feat: spawn machine from persisted base chassis"
```

---

### Task 5: Workshop list + repair UI

**Files:**
- Modify: `ui/workshop.gd`
- Optional: `tests/unit/test_workshop.gd` if present

**Interfaces:**
- Chassis section under scrap label: one button per destroyed module "修理 机械腿 (1,0) · 9 SC"
- Intact rows as disabled labels or gray buttons "完好 · 机械腿 (1,0)"

- [ ] **Step 1: Manual structure in `_build_ui` / `_refresh`**

Keep start button on top (current layout). Add:

```gdscript
var _chassis_box: VBoxContainer
```

In `_build_ui` after `_sc_label`:

```gdscript
	var ch_header := Label.new()
	ch_header.text = "基础机体"
	vbox.add_child(ch_header)
	_chassis_box = VBoxContainer.new()
	vbox.add_child(_chassis_box)
```

In `_refresh`:

```gdscript
	_refresh_chassis()


func _refresh_chassis() -> void:
	if _chassis_box == null:
		return
	for c in _chassis_box.get_children():
		c.queue_free()
	MetaProgress.ensure_base_chassis()
	for e in MetaProgress.base_chassis:
		var id := str(e["id"])
		var cx := int(e["cell"][0])
		var cy := int(e["cell"][1])
		var destroyed := bool(e["destroyed"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if destroyed:
			var cost := ChassisLogic.repair_cost(StringName(id))
			btn.text = "修理 %s (%d,%d) · %d SC" % [id, cx, cy, cost]
			btn.disabled = MetaProgress.scrap_core < cost
			btn.pressed.connect(_on_repair_chassis.bind(cx, cy))
		else:
			btn.text = "完好 · %s (%d,%d)" % [id, cx, cy]
			btn.disabled = true
		_chassis_box.add_child(btn)


func _on_repair_chassis(cx: int, cy: int) -> void:
	if MetaProgress.try_repair_base_module(cx, cy):
		_refresh()
```

- [ ] **Step 2: No automated UI required if timeboxed; optional smoke instantiate workshop**

```gdscript
func test_workshop_builds_chassis_rows() -> void:
	MetaProgress.base_chassis = ChassisLogic.default_chassis()
	MetaProgress.base_chassis[1]["destroyed"] = true
	var w := preload("res://ui/workshop.tscn").instantiate()  # or script.new if pure Control script scene
	# if workshop is script-only scene, use the script class
```

Check how workshop is loaded (`ui/workshop.tscn` vs script).

- [ ] **Step 3: Commit**

```bash
git add ui/workshop.gd tests/unit/test_workshop.gd  # if any
git commit -m "feat: workshop base chassis repair list"
```

---

### Task 6: Full suite + README one-liner

**Files:**
- Modify: `README.md` — one short bullet under 家园工坊: 基础机体损伤跨局保留，工坊用 SC 修理

- [ ] **Step 1: Full suite**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: exit 0, all pass (baseline 196+ new chassis tests).

- [ ] **Step 2: README**

Add under 家园工坊 / 局外:

```text
- 基础机体（核心+模块布局）跨远征保留；损毁部件在工坊用 💠 修理，临时远征模块不落盘。
```

- [ ] **Step 3: Commit**

```bash
git add README.md
git commit -m "docs: note persistent chassis repair loop"
```

---

## Self-Review Gate

- Temp modules never appear in `base_chassis` after sync
- Core never `destroyed: true` in save
- `finish_expedition` always syncs (victory/retreat/defeat)
- Checkpoints do not write chassis
- Old saves without `base_chassis` get default core+legs
- Full GUT green before claiming done

## Execution Handoff

Plan complete. Two options:

1. **Subagent-Driven (this session)** — dispatch per task, review between tasks  
2. **Parallel Session** — new session with executing-plans in a worktree  

Which approach?
