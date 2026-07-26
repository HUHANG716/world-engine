# Specialists, Rescue & Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans.

**Goal:** Expedition home-supply rewards with insurance, three specialist bonuses, zero-pop rescue expedition, blueprint-gated craft, safe save defaults.

**Architecture:** Extend ExpeditionLogic rewards + RunState uninsured pools; insure into existing `settle_checkpoint` incoming; SpecialistLogic passive bonuses; rescue flag forces a one-room expedition.

**Tech Stack:** Godot 4.3+ GDScript, GUT

**Spec:** `docs/superpowers/specs/2026-07-26-specialists-rescue-migration-design.md`

## Full tests

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

### Task 1: Reward kinds + uninsured supplies

**Files:** `expedition_logic.gd`, `run_state.gd`, `test_expedition_logic.gd`, `test_expedition_state.gd`

- Extend REWARDS with food/medicine/survivors
- Public category: food/medicine/survivors → `家园补给`
- `reward_for` amounts as design
- RunState: uninsured_food/medicine/survivors; add_*; insure_home_supplies() -> Dictionary; clear in reset; discard_uninsured clears all
- `insure_current_segment` may call supply insure or expedition calls both

- [ ] Tests: reward kinds present; insure moves supplies; defeat discards
- [ ] Commit: `feat: insure expedition food medicine and survivors`

---

### Task 2: Claim + checkpoint incoming wiring

**Files:** `expedition_system.gd`, tests

- `_claim_reward` handles new kinds
- `_reach_checkpoint` builds incoming from insure_home_supplies()
- Hint line mentions 🍞/💊/人口 if non-zero

- [ ] Commit: `feat: deliver home supplies through checkpoint settle`

---

### Task 3: SpecialistLogic + Meta + bonuses

**Files:** create `specialist_logic.gd`, modify `meta_progress.gd`, `facility_logic.gd`, tests

```gdscript
SpecialistLogic.default_specialists() -> Dictionary
SpecialistLogic.food_bonus(specs) -> int
SpecialistLogic.clinic_bonus(specs) -> int
SpecialistLogic.craft_mult(specs) -> float  # 0.9 or 1.0
```

- MetaProgress.specialists; load/save; ensure_specialists()
- day_inputs adds food_bonus; clinic_power += clinic_bonus
- craft_cost *= craft_mult (ceil)

- [ ] Commit: `feat: named specialists grant home bonuses`

---

### Task 4: Rescue expedition

**Files:** `run_state.gd`, `expedition_logic.gd` or system, `expedition_system.gd`, `workshop.gd`, tests

- `RunState.rescue_run: bool`
- workshop button if population()==0
- On start rescue: rescue_run=true, begin_expedition(9001)
- route_options / _show_routes: if rescue, single forced encounter
- reward fixed survivors 3 + food 3
- finish clears rescue_run

- [ ] Commit: `feat: emergency rescue expedition at zero population`

---

### Task 5: Blueprint craft gate + README + suite

- try_craft_base_module checks ModuleCatalog.is_buildable
- README bullets
- Full GUT
- Commit: `docs: document specialists rescue and supply rewards`

---

## Self-review

- Uninsured supplies never double-applied
- Specialists default on old saves
- Rescue does not softlock if failed
- Craft respects unlocks
- Suite green

## Execution

1. This session  
2. New worktree session
