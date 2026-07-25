# Content Thickness v0.4 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship world-v0.4 content pack: 3 modules (armor default, scatter/nano unlocks), 4 buffs (2 base + 2 unlock), 1 leech enemy mid/late, workshop entries — without breaking v0.3 metal pressure or meta rules.

**Architecture:** Extend existing ModuleDef/BuffDef/RunBuffs/MetaProgress/WaveSystem. Add `ModuleCatalog.is_buildable(id)` for unlock gating shared by Machine and BuildPanel. New enemy reuses EnemyBase with energy-drain attack. Scatter is high-RoF turret (optional 2-bullet spread). Nano purifier contributes 1.5× repair weight.

**Tech Stack:** Godot 4.3+, GDScript, GUT

**Spec:** `docs/superpowers/specs/2026-07-25-content-thickness-v04-design.md`

## Global Constraints

- No uncapped meta combat mults
- Armor plate always buildable; scatter/nano gated
- Preserve START_METAL / wreck scarcity from v0.3
- Chinese UI labels consistent with workshop/README

---

### Task 1: ModuleCatalog + three module defs + load gates

**Files:**
- Create: `scripts/systems/module_catalog.gd`
- Create: `tests/unit/test_module_catalog.gd`
- Create: `data/modules/armor_plate.tres`, `scatter_turret.tres`, `nano_purifier.tres`
- Modify: `scripts/machine/machine.gd` `_load_defs`
- Modify: `ui/build_panel.gd` MODULE_PATHS / populate

**Interfaces:**
- Produces: `ModuleCatalog.is_buildable(id: StringName) -> bool`
- Produces: `ModuleCatalog.ALL_PATHS` / `LOCKED_MODULE_UNLOCK` map

- [ ] **Step 1: Failing tests**

```gdscript
extends GutTest

func test_armor_always_buildable() -> void:
	assert_true(ModuleCatalog.is_buildable(&"armor_plate"))
	assert_true(ModuleCatalog.is_buildable(&"solar"))

func test_scatter_requires_unlock() -> void:
	# Without MetaProgress unlock, false — in test stub by checking map
	assert_false(ModuleCatalog.requires_unlock(&"armor_plate"))
	assert_eq(ModuleCatalog.unlock_key_for(&"scatter_turret"), &"unlock_module_scatter")
	assert_eq(ModuleCatalog.unlock_key_for(&"nano_purifier"), &"unlock_module_nano")
```

- [ ] **Step 2: Implement ModuleCatalog**

```gdscript
class_name ModuleCatalog
extends RefCounted

const BASE_PATHS := [
	"res://data/modules/core.tres",
	"res://data/modules/solar.tres",
	"res://data/modules/generator.tres",
	"res://data/modules/battery.tres",
	"res://data/modules/scrap_arm.tres",
	"res://data/modules/purifier.tres",
	"res://data/modules/gun_turret.tres",
	"res://data/modules/leg.tres",
	"res://data/modules/armor_plate.tres",
]

const UNLOCK_PATHS := {
	"unlock_module_scatter": "res://data/modules/scatter_turret.tres",
	"unlock_module_nano": "res://data/modules/nano_purifier.tres",
}

static func unlock_key_for(module_id: StringName) -> StringName:
	if module_id == &"scatter_turret":
		return &"unlock_module_scatter"
	if module_id == &"nano_purifier":
		return &"unlock_module_nano"
	return &""

static func requires_unlock(module_id: StringName) -> bool:
	return unlock_key_for(module_id) != &""

static func is_buildable(module_id: StringName) -> bool:
	var key := unlock_key_for(module_id)
	if key == &"":
		return true
	return MetaProgress.is_unlocked(key)

static func paths_for_load() -> Array:
	var out: Array = BASE_PATHS.duplicate()
	for k in UNLOCK_PATHS:
		if MetaProgress.is_unlocked(StringName(k)):
			out.append(UNLOCK_PATHS[k])
	return out
```

- [ ] **Step 3: Module tres** (stats from spec)

armor_plate: id armor_plate, 装甲板, 🧱, cost 32, max_hp 90, description 厚重装甲  
scatter_turret: is_turret, damage 8, cd 0.28, range 140, energy/shot 3.5, cost 45, max_hp 45  
nano_purifier: is_purifier, cost 50, max_hp 40, energy_consume 4.0  

- [ ] **Step 4: Machine + BuildPanel use ModuleCatalog.paths_for_load()** filtering is_core for panel

- [ ] **Step 5: GUT + commit** `feat: armor plate and unlockable scatter/nano modules`

---

### Task 2: Nano repair weight + scatter optional dual-shot

**Files:**
- Modify: `scripts/systems/repair_system.gd`
- Modify: `scripts/systems/turret_system.gd`
- Create: `tests/unit/test_repair_weight.gd` (pure helper if extracted)

- [ ] **Step 1: Extract or inline nano weight**

```gdscript
# repair_system — when counting purifiers:
static func purifier_weight(machine: Machine) -> float:
	var w := 0.0
	for cell in machine.modules.keys():
		var def = (machine.modules[cell] as ModuleView).def
		if def == null:
			continue
		if def.id == &"nano_purifier":
			w += 1.5
		elif def.is_purifier:
			w += 1.0
	return w
```

Use weight instead of integer count in repair amount.

- [ ] **Step 2: Scatter** — if def.id == scatter_turret, spawn 2 bullets with ±8° angle (or 1 bullet if angle hard); energy cost once per volley

- [ ] **Step 3: GUT + commit** `feat: nano purifier repair weight and scatter fire`

---

### Task 3: New buffs + RunBuffs hooks

**Files:**
- Create: `data/buffs/coolant_loop.tres`, `junk_magnet.tres`, `overclock_core.tres`, `last_stand.tres`
- Modify: `scripts/systems/run_buffs.gd`
- Modify: `scripts/systems/turret_system.gd` energy spend
- Modify: `scripts/systems/harvest_system.gd` range
- Modify: `scripts/machine/machine.gd` last_stand
- Modify: `tests/unit/test_run_buffs.gd`
- Modify: `autoload/meta_progress.gd` UNLOCK_COSTS
- Modify: `ui/workshop.gd` labels for new unlocks

**Buff effects:**
- coolant_loop: turret_energy_mult 0.85 (store as mult product)
- junk_magnet: harvest_range_mult 1.2
- overclock_core: energy_prod 1.10 + move 1.05 (unlock)
- last_stand: flag last_stand_ready; max_takes 1 (unlock)

- [ ] **Step 1: Tests for turret_energy_mult, harvest_range_mult, try_last_stand**

```gdscript
func test_turret_energy_mult() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({"turret_energy_mult": 0.85})
	assert_almost_eq(rb.turret_energy_mult(), 0.85, 0.001)

func test_last_stand_triggers_once() -> void:
	var rb = _make()
	rb.reset()
	rb.apply_effect({"last_stand": true, "id": &"last_stand", "max_takes": 1})
	assert_true(rb.try_last_stand())  # returns true and arms consumed
	assert_false(rb.try_last_stand())
```

- [ ] **Step 2: Implement hooks; BASE_BUFF_PATHS += coolant, junk; UNLOCK_BUFFS += overclock, last_stand**

- [ ] **Step 3: machine apply_damage core path:** after computing damage to core, if core_hp - amount <= 0 and RunBuffs.try_last_stand(): set core_hp = 25, skip death

- [ ] **Step 4: MetaProgress costs**

```gdscript
"unlock_module_scatter": 12,
"unlock_module_nano": 14,
"unlock_buff_overclock": 9,
"unlock_buff_last_stand": 12,
```

- [ ] **Step 5: Workshop display names for new keys**

- [ ] **Step 6: GUT + commit** `feat: v0.4 buffs coolant junk overclock last-stand`

---

### Task 4: Leech enemy + wave spawns

**Files:**
- Create: `scenes/run/enemies/leech.tscn`
- Modify: `scripts/enemy/enemy_base.gd` OR create `scripts/enemy/leech.gd`
- Modify: `scripts/systems/wave_system.gd`
- Modify: `data/balance.gd` LEECH_* constants

**Leech behavior:**
- Chase machine like EnemyBase
- On contact: drain RunState.energy by 6 * delta (or 6 per attack tick), light damage 3 every 1.0s
- emoji 🟣, base hp 40, speed 65

**Spawn (add, don't replace):**
- A: 0
- B: max(0, int(round(0.5 * power)))
- C: max(1, int(round(1.2 * power)))
- D: max(2, int(round(1.5 * power))) * fraction on pulses

- [ ] **Step 1: Implement leech scene + drain**
- [ ] **Step 2: WaveSystem spawn**
- [ ] **Step 3: Manual sanity / GUT still green**
- [ ] **Step 4: Commit** `feat: leech enemy drains energy in mid-late zones`

---

### Task 5: README + tag + balance smoke

**Files:**
- Modify: `README.md`

- [ ] Document new modules, buffs, leech, unlock table
- [ ] Full GUT
- [ ] Commit `docs: world-v0.4 content thickness`
- [ ] Tag `world-v0.4` if green

---

## Spec coverage

| Spec | Task |
|------|------|
| armor default | 1 |
| scatter/nano unlock | 1, 3 |
| nano 1.5 repair | 2 |
| 4 buffs + hooks | 3 |
| last_stand | 3 |
| leech | 4 |
| workshop +4 | 3 |
| README | 5 |
