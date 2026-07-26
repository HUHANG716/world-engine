# Persistent Base Chassis Design

- **Date:** 2026-07-26
- **Status:** approved
- **Parent spec:** `docs/superpowers/specs/2026-07-26-home-expedition-colony-design.md` §4, §11 item 2
- **Slice:** vertical slice 2 — minimal playable persistent chassis + temp loadout settlement

## Goal

Players keep a **home base chassis** across expeditions. Damage to base modules persists and is repaired in the workshop with Scrap Core. Temporary expedition modules and protocols never write into the home chassis.

## Scope

### In

- Serialize base layout to `MetaProgress` (`base_chassis`)
- Apply base chassis when a run starts
- Mark run-built modules as temporary
- On expedition end (victory / retreat / defeat), sync base destroyed flags only
- Minimal workshop UI: list base modules + repair destroyed ones with SC

### Out

- Workshop permanent re-layout / manufacturing queue
- Temporary module rewards on route cards
- Blueprints, home day sim, facilities, specialists
- Auto-permanent conversion of temp modules

## Approach

**A — Snapshot serialization (chosen)**

Store `Array` of `{ "cell": [x, y], "id": String, "destroyed": bool }` on `MetaProgress`. Rebuild with existing `Machine.place_module(..., free=true)` at run start. No separate loadout resource type in this slice.

## Data model

### MetaProgress

```text
base_chassis: Array[Dictionary]
  # each: { "cell": [x, y], "id": "leg", "destroyed": false }
```

- Persist in `user://meta_save.json` under key `base_chassis`
- Missing key on load → inject default chassis and save

### Default chassis

| cell | id |
|------|-----|
| (0, 0) | core |
| (1, 0) | leg |
| (-1, 0) | leg |

All `destroyed: false`.

### RunState

- `base_module_ids: Dictionary` — `Vector2i -> StringName` of base cells applied this run
- `base_destroyed: Dictionary` — `Vector2i -> true` for base cells lost this run
- `temporary_cells: Dictionary` — `Vector2i -> true` for modules placed during the run
- Helpers: `register_base_cell`, `mark_base_destroyed`, `register_temporary_cell`, `is_base_cell`, `is_temporary_cell`

## Runtime rules

1. **Run start:** clear machine → `ChassisLogic.apply_base(machine, MetaProgress.base_chassis)`
   - Intact: free-place module, register as base
   - Destroyed: do not spawn view; still register cell id in `base_module_ids` and mark destroyed
2. **Paid place during PREPARE:** register as temporary
3. **Free debug place:** temporary unless explicitly applying base
4. **Module destroyed in combat:**
   - Base cell → `mark_base_destroyed(cell)`
   - Temp cell → remove only
5. **Core death:** still ends run as DEFEAT; core entry in base chassis remains non-destroyed (cannot depart without a core)
6. **Expedition end:** exactly once in `finish_expedition` path (all outcomes):
   - `ChassisLogic.sync_base_from_run(MetaProgress, RunState)`
   - `MetaProgress.save()`
7. **No mid-checkpoint chassis save** — continuing deeper keeps live damage; disk updates only when the expedition finishes

## Workshop repair

- List each `base_chassis` entry with status 完好 / 损毁
- `try_repair_base_module(cell) -> bool`
  - Cost: `maxi(1, ceili(module_metal_cost * 0.5))` Scrap Core (core uses a fixed cost, e.g. 5 SC, if ever damaged — normally N/A)
  - On success: `destroyed = false`, save
- Player may start an expedition with destroyed non-core modules

## Pure logic

`ChassisLogic` (`RefCounted`):

- `default_chassis() -> Array`
- `normalize_loaded(data) -> Array` — migration / defaults
- `apply_base(machine, chassis) -> void`
- `sync_base_from_run(meta, run) -> Array` — returns new chassis snapshot
- `repair_cost(id: StringName) -> int`
- `apply_repair(chassis, cell) -> Dictionary` — result `{ok, chassis, cost}` pure

## File map (expected)

| Path | Change |
|------|--------|
| `scripts/systems/chassis_logic.gd` | create |
| `tests/unit/test_chassis_logic.gd` | create |
| `autoload/meta_progress.gd` | `base_chassis`, load/save, repair API |
| `autoload/run_state.gd` | base/temp tracking; clear on reset |
| `scripts/machine/machine.gd` | hook destroy + place classification |
| `scripts/systems/expedition_system.gd` / run entry | apply base after machine ready |
| `ui/workshop.gd` | list + repair buttons |
| `tests/unit/test_machine.gd` etc. | apply base or free-place as needed |

## Acceptance

1. Fresh save gets default core+legs
2. Destroy a base leg in run → end expedition → workshop shows leg destroyed
3. Repair with SC → next run spawns the leg again
4. Temporary modules from prepare never appear in `base_chassis`
5. Defeat still persists base damage; insured scrap rules unchanged
6. Full GUT suite green

## Follow-ups (later slices)

- Workshop edit of permanent layout / manufacturing queue
- Temporary module route rewards
- Blueprint-gated base parts
