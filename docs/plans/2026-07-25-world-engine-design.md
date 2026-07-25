# World Engine — Vertical Slice Design

**Date:** 2026-07-25  
**Status:** Approved  
**PRD basis:** MVP PRD v1.0  
**Goal:** Playable prototype validating build growth, defense pressure, and a full win/lose loop

---

## 1. Decisions

| Topic | Choice |
|-------|--------|
| Deliverable | Playable vertical slice (~10–15 min) |
| Engine | Godot 4 + GDScript |
| Scope | 1 biome (Wasteland) + build + 1 defense wave + win/lose |
| Art | Color-block placeholders |
| In-zone play | Real-time top-down piloting |
| Architecture | Single continuous run scene (Approach A) |

---

## 2. Core Loop (Slice)

```
Enter Wasteland
  → Pilot machine, gather metal
  → Build mode: install modules (power / industry / defense / repair)
  → Push repair progress (purifier + repair point)
  → Alert → prepare → one enemy wave
  → Core alive + repair complete = win / core HP ≤ 0 = lose
```

### Win

- Repair progress reaches 100%
- Final wave is triggered near completion; survive with core intact

### Lose

- World Core durability ≤ 0

### Out of scope (this slice)

- Multi-region node map
- Meta unlocks
- Co-op
- Full event three-choice system
- Full 16-module roster
- Pollution core, deep automation, story, open world

---

## 3. Machine & Modules

### Body model

- Machine = root node + 2D grid occupancy
- Initial usable footprint ~3×3; core at center
- Each module occupies 1 cell
- New modules must be orthogonally adjacent to an existing module
- WASD moves the whole machine; speed scales lightly with leg count

### Starting loadout

| Module | Count | Role |
|--------|-------|------|
| World Core | 1 | Base power; fail condition |
| Basic legs | 2 | Movement |
| Empty cells | several | Expansion room |

### Slice module set (8)

| ID | Type | Metal | Energy | Function |
|----|------|-------|--------|----------|
| `core` | Core | — | 0 (produces base) | Fail anchor; base power |
| `solar` | Power | 15 | 0 | Slow generation |
| `generator` | Power | 25 | 0 (produces steady) | Steady generation, higher cost |
| `battery` | Power | 20 | 0 | Raises energy cap |
| `scrap_arm` | Industry | 20 | Low | Faster salvage near wrecks |
| `purifier` | Repair | 30 | Medium | Increases repair while powered |
| `gun_turret` | Defense | 25 | Low / on shot | Auto-targets nearest enemy |
| `leg` | Mobility | 15 | 0 | + move speed |

### Runtime rules

- **Energy:** production − consumption. If short: repair and weapons throttle; movement still works (avoid soft-lock).
- **Durability:** per-module HP. At 0, module disabled and removed from grid (core at 0 = run fail).
- **Build mode (B):** pause tree; spend metal; no overlap; adjacency required.
- **Dismantle:** refund 50% metal (enable trial-and-error).

### Growth fantasy (acceptance)

Start: slow, fragile, almost no DPS → mid: guns + power + purifier → pre-wave body visibly larger.

---

## 4. World (Wasteland)

Single small bounded map with:

- Walkable interior
- 6–10 metal wreck nodes (proximity harvest; scrap arm faster)
- 1 world repair point (proximity + active purifier → repair %)
- Edge spawn points for enemies

### Resources (slice)

| Resource | Use |
|----------|-----|
| Metal | Build / partial repair economy |
| Energy | Runtime pool (not a world pickup primary) |

---

## 5. Combat

### Wave flow

```
Repair hits threshold (e.g. 70%) or player commits repair
  → Alert + 8s prepare (building still allowed)
  → Spawn one wave: Sweeper Drones ×N + optional 1 Cutter
  → Enemies seek nearest modules; bias damage toward core
  → Clear wave and repair 100% → win; core HP ≤ 0 → lose
```

### Enemies (2)

| Enemy | Behavior |
|-------|----------|
| Sweeper Drone | Approaches; damages nearest/random module |
| Cutter | Prefers legs / edge modules; reduces mobility |

Turrets auto-fire when energy allows.

---

## 6. UI

### HUD

- Energy (current / cap)
- Core HP
- Metal
- Repair %
- Wave alert state

### Build panel

- Module list with cost / energy preview
- Machine grid ghost placement
- Invalid cell feedback (blocked / not adjacent / can't afford)

### Result modal

- Win / lose
- Simple stats: modules built, metal spent, core HP left, time

### Input

| Action | Binding |
|--------|---------|
| Move | WASD |
| Build toggle | B |
| Close panel | Esc |
| Optional fast-forward | Space (×2 when not building) |

---

## 7. Godot Architecture

### Scene tree

```
Main (boot)
└── Run.tscn
    ├── World
    ├── Machine
    │   └── Modules[]
    ├── Enemies
    ├── UI
    │   ├── HUD
    │   ├── BuildPanel
    │   └── ResultModal
    └── Systems
        ├── RunState
        ├── EnergySystem
        ├── BuildSystem
        ├── WaveSystem
        └── RepairSystem
```

### Technical choices

- **Language:** GDScript
- **Module defs:** `Resource` (`ModuleDef`: cost, energy, HP, behavior)
- **Grid:** `Dictionary[Vector2i, ModuleInstance]`
- **Combat:** Area2D + simple chase (nav optional later)
- **Build pause:** `get_tree().paused`; UI `process_mode` allow when paused
- **Balance:** single `balance.gd` (or resource) for tunables
- **Art:** Polygon2D / ColorRect / modulated sprites
- **Save:** none in slice; run stats only at end

### Suggested `res://` layout

```
autoload/
data/modules/
scenes/run/
scripts/systems/
scripts/machine/
scripts/enemy/
ui/
```

### Risks

| Risk | Mitigation |
|------|------------|
| Build + realtime coupling | Pause tree in build; isolate systems |
| Energy tuning pain | Central balance table |
| Large body obscures view | Camera follows core; high-contrast modules |

---

## 8. Validation Targets (from PRD, scaled to slice)

| Experience | Target |
|------------|--------|
| First build | Within ~3–5 minutes |
| Visible growth | Before the defense wave |
| Full loop | Win or lose within ~10–15 minutes |

Product questions this slice answers:

1. Is “small machine → bigger machine” satisfying?
2. Is defending your own body interesting?
3. Is one short loop worth a second run? (even without meta)

---

## 9. Next Step

Create an implementation plan via `writing-plans`, then build the Godot 4 vertical slice against this design.
