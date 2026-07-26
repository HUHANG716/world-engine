# Code Debt Cleanup Design

- **Date:** 2026-07-26
- **Status:** approved
- **Scope:** hazard dead field, MapPoi combat extraction, run_buffs test orphans
- **Non-goals:** balance retune, FTUE, split MapPoi into per-type scene scripts

## Goals

1. Remove unused `hazard` keys from `Balance.ZONE_DIFFICULTY` with no behavior change to toxin pads.
2. Extract pure combat composition tables from `MapPoi` into `PoiCombatLogic` so spawn plans are unit-testable without the scene tree.
3. Eliminate GUT orphans from `test_run_buffs.gd` by properly freeing test nodes.

## Decisions

| Topic | Choice | Rationale |
|-------|--------|-----------|
| hazard | **Delete** dead field | Toxin already uses slow + energy drain; unused HP DPS keys confuse tuning |
| map_poi split | **PoiCombatLogic** pure tables + thin MapPoi FSM | Testable without rewriting four POI types |
| orphans | **autofree / free** in unit tests | Nodes were `new()`’d and never freed |

## Architecture

```
MapPoi (Area2D, scene FSM)
  ├── visuals, gate bodies, interact / claim
  ├── rewards (metal, buff grant)
  └── calls PoiCombatLogic → Array of spawn jobs
        └── MapPoi instantiates scenes from jobs

PoiCombatLogic (RefCounted / static)
  ├── guard_plan(poi_type, zone_id) -> Array[Dictionary]
  ├── mine_pressure_job(rng_kind) -> Dictionary
  └── no scene tree, no RunState side effects in pure paths
```

### Spawn job shape

```
{
  "kind": "sweeper" | "cutter" | "spitfire" | "brute" | "leech" | "silencer" | "caller",
  "hp": float,
  "spd": float,
  "dmg": float,
  "iv": float,
  "legs": bool,
}
```

MapPoi maps `kind` → packed scene (existing preloads stay on MapPoi or a tiny registry).

## hazard removal

- Delete `"hazard"` from each entry in `Balance.ZONE_DIFFICULTY` (`a`/`b`/`c`/`d`).
- Grep confirms no readers remain (ZoneHazardSystem already ignores it).
- No gameplay change.

## run_buffs orphans

- In `tests/unit/test_run_buffs.gd`, after `load("res://scripts/systems/run_buffs.gd").new()`, use `add_child_autofree(rb)` (or `rb.free()` at end of each test).
- Target: GUT summary reports **0 orphans** for this script.

## Testing

| Test | Asserts |
|------|---------|
| `test_poi_combat_logic.gd` | Zone A outpost plan has no silencer/caller; B+ may include elites; job keys present; pure (no tree) |
| Existing map/POI tests | Still green (behavior-preserving) |
| `test_run_buffs.gd` | Same asserts, zero orphans |
| Zone difficulty | Optional: no `hazard` key on zone dicts |

## Risks

- MapPoi spawn paths are branchy; extraction must copy **current** counts/stats exactly (snapshot via tests from live logic before/after).
- Autoload `RunBuffs` is separate from test-instantiated script instances — tests already use standalone nodes; only lifecycle changes.

## Success criteria

- All GUT tests pass.
- `test_run_buffs` contributes 0 orphans.
- `map_poi.gd` no longer embeds guard composition tables (delegates to PoiCombatLogic).
- `Balance.ZONE_DIFFICULTY` has no `hazard` keys.
