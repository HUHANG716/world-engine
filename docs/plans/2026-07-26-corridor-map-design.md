# Corridor Map Network — Design

**Date:** 2026-07-26  
**Status:** Approved (user)  
**Problem:** One run feels short-ish; map reads as a fixed 2×2 matrix (quadrant floors, beacons at ±1200, cross dividers).  
**Priority this pass:** Break matrix feel via **corridor / wall-defined level design** (Approach B). Session length tuning deferred.  
**Future (explicit):** Procedural / seeded layouts and **longer paths** — design leaves data hooks; not built this pass.

---

## 1. Goals

1. Play space defined by **hand-authored walls and corridors**, not a chessboard of four equal squares.
2. **Multi-route network** (not a single spine): at least two legitimate ways toward each later beacon, plus optional branches.
3. Keep: single scene, beacon chain **A→B→C→D**, POI types, waves/buffs, outer bounds ~6000×6000.
4. Zone identity remains readable (tint + structure: B maze, C toxin, D chokepoints) without quadrant math.

### Non-goals (this pass)

- Seed random / multi-template generation  
- Longer repair timers / thicker waves (duration pass later)  
- Out-of-order beacon unlock  
- Chunk streaming  

---

## 2. World skeleton

### Topology (multi-route mesh)

```
        [支线矿/箱]
             │
   [A 营地广场]═══╤═══[B 工业枢纽]
        ║         │         ║
     (捷径闸)   中环廊    (收费闸)
        ║         │         ║
   [C 毒沼庭]═══╧═══[D 终局庭]
             │
        [高危环路 / 精英支路]
```

| Route type | Role |
|------------|------|
| Main corridors | A↔B, A↔C, B↔D, C↔D always walkable (possibly long) |
| Paid shortcut gates | Metal cost opens a short plug on a corridor edge |
| Hazard shortcut | Free but toxin / narrow / pressure |
| Dead-end branches | Optional rich_mine / outpost / elite_cache |

**Rhythm:** Before each beacon, at least one go/no-go (detour vs pay gate vs hazard cut).  
Exploration order can diverge (scout B side vs C side first); **repair unlock order stays A→B→C→D**.

### Four plazas

| Zone | Feel | Beacon placement intent | Structure |
|------|------|-------------------------|-----------|
| A | Largest open camp | Off-center (e.g. SW), not map center | Two exits (toward B / toward C); N branch for POI |
| B | Medium plaza + internal maze walls | North-biased | Forking corridors; paid gate on a short cut |
| C | Court split by toxin pads | W/S-biased | Safe outer ring + toxic inner cut |
| D | Ring court, multi-entry | East-biased | ≥2 approaches (from B and from C); inner chokepoint props |

**Coordinate rules:**

- Beacons **must not** sit on a symmetric (±x, ±y) square.  
- Straight-line between adjacent beacons is blocked or discouraged by walls; travel follows corridors.  
- Content uses most of `MAP_HALF` (~3000); avoid huge empty corners with no walls or props.  
- Exact numbers live in `WorldMap` data tables (implementation plan).

---

## 3. Systems

| System | Change | Future random hook |
|--------|--------|--------------------|
| Walls / corridors | Hand list of wall segments; **remove** cross `zone_dividers` at x=0/y=0 | Segment list or graph → extrude corridors |
| Gates (`shortcut_gate`) | Placed mid-corridor; open local plug only | Gate = edge attribute on path graph |
| Floors | Irregular / coarse polygons per zone (visual only) | Same data as template |
| `zone_at` | **Nearest beacon center** (or polygon contains); drop quadrant signs | Follow template centers/polys |
| Minimap | Read beacon positions from `WorldMap.ZONES`; no hard-coded ±1200 | Auto |
| Toxin | Axis-aligned pads on C corridors / cuts | Data-driven |
| Wrecks / POIs | Absolute positions on plazas + branches | Anchor to graph nodes |
| Outer walls | Keep world box | Unchanged |

### Zone attribution

- Runtime: `AmbientSpawnLogic.zone_at(pos)` uses map zone centers (shared with `WorldMap.ZONES`).  
- HUD zone name, ambient caps, C hazard checks keep using `zone_at`.  
- Unit tests replace quadrant cases with nearest-center cases.

---

## 4. Content placement (intent)

- **Per zone:** ~1 rich_mine + 1 outpost or elite_cache on **branches**, not on the only choke to the beacon.  
- **Gates:** 2–3 total on high-value short edges (e.g. A–B short, B–D short, mid-ring); costs can stay in current ballpark (28–36).  
- **Wreck counts / metal:** Keep economy order-of-magnitude (scarce metal); redistribute offsets around new centers so paths stay meaningful.  
- **B maze / D ring / C pads:** Rebuild relative to new plaza centers (same gameplay role as map-play v1/v2).

---

## 5. Acceptance

1. Top-down and minimap no longer read as a 2×2 chessboard.  
2. For beacons B, C, and D: **≥2 distinct corridor routes** from the previous reachable set (including long detours).  
3. Main loop A→D + branch POIs still completable; gates matter (pay vs detour).  
4. No soft-lock (walled pocket without exit); machine spawn remains in A plaza.  
5. GUT: `zone_at` + any pure helpers; smoke that zone centers/POI tables stay consistent.  
6. F3 TP to A/B/C/D still works (nodes follow new centers).

---

## 6. Future (not this pass)

- Seeded layout: path graph + plaza templates, longer edges, more branches.  
- Session length: repair rate, prepare time, wreck spacing, optional fifth objective beat.  
- Prefer generating from the same **wall-segment / node-edge** data shape introduced now so hand layout is a frozen template zero.

---

## 7. Primary touch points

- `scripts/world/world_map.gd` — layout data + build  
- `scripts/systems/ambient_spawn_logic.gd` — `zone_at`  
- `ui/minimap.gd` — beacon markers  
- `scripts/world/map_poi.gd` — gates no longer assume world divider gaps  
- `tests/unit/test_ambient_spawn_logic.gd` — zone tests  
- README tag line if map identity changes  
