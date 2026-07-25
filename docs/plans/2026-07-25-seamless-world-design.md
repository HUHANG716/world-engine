# World Engine — Seamless World Design

**Date:** 2026-07-25  
**Status:** Approved  
**Extends:** `2026-07-25-world-engine-design.md` (vertical slice)  
**Goal:** Replace single-biome sandbox with one continuous mid-size world, 4 chained beacons, per-beacon waves, and module 3-pick rewards — no scene transitions.

---

## 1. Decisions

| Topic | Choice |
|-------|--------|
| Map form | Single continuous world (~5000×5000) |
| Progression | 4 beacons in series (A→B→C→D) |
| Session size | Mid: ~20–40 min target |
| Rewards | 3-pick module after each beacon wave clear |
| Loading | None — always one Run scene |
| Out of scope | Chunk streaming, meta unlocks, co-op, full event tree |

**Approach:** Single-scene zoned megamap (Approach A).

---

## 2. World structure & win/lose

### Map

One continuous map, four adjacent biomes (color + props, no load gates):

| Order | Zone | Feel | Beacon |
|-------|------|------|--------|
| 1 | Wasteland | Tutorial, basic metal | A |
| 2 | Ruined Industry | More wrecks | B |
| 3 | Contaminated Belt | Higher risk | C |
| 4 | World Repair Core | Finale | D |

### Loop

```
Explore / harvest / build freely
  → Repair active beacon 0→100% (purifier + proximity)
  → Alert → prepare → zone wave
  → Clear wave → module 3-pick
  → Drive to next zone
  → Beacon D done + wave clear = win
```

### Win / lose

- **Win:** Beacon D at 100%, its wave cleared, core alive  
- **Lose:** World core HP ≤ 0 at any time  

### Keep from slice

Machine build, energy, sprint, turret bullets, Debug (F3).

---

## 3. Zone content, waves, rewards

### Per-zone content

| Zone | Wrecks | Beacon | Tint | Notes |
|------|--------|--------|------|-------|
| Wasteland | 6–8 | A | Grey-blue | Spawn near A |
| Industry | 8–10 | B | Rust-orange | Fatter metal |
| Contaminated | 6–8 | C | Purple-green | Optional mild hazard later |
| Repair Core | 4–6 | D | Gold-green | Strongest wave |

### Beacon rules

- Only one **active** target beacon (starts A; unlock B after A DONE, …)
- Purifiers + near **active** beacon → that beacon’s repair %
- HUD: beacon name, progress, completed count `n/4`
- DONE beacons: lit 🌱, no further repair

### Waves

- At repair ≥ 70% on active beacon: prepare (8s) then spawn  
- Power scale: A 1.0 → B 1.3 → C 1.6 → D 2.0 (count/HP)  
- Build allowed in prepare; core death still loses  
- Free movement during combat  

### 3-pick reward (after clear)

- Modal, tree paused (like build)  
- 3 distinct modules from buildable pool (7 non-core)  
- Must pick one → free place mode (adjacency required), no skip  
- Then unlock next beacon (if any)

### Guidance

- Direction hint toward active beacon (arrow / bearing)  
- Minimap optional later; v1 = direction only  

### Resources

Metal + runtime energy only; travel by driving.

---

## 4. Godot architecture & migration

### Scene tree

```
Run.tscn
├── WorldMap                 # replaces Wasteland
│   ├── Zones
│   ├── Wrecks[]
│   └── Beacons[]            # A–D
├── Machine
├── Enemies
├── Systems
│   ├── Energy / Harvest / Repair / Build / Turret
│   ├── BeaconSystem         # progress + unlock order
│   ├── WaveSystem           # scaled by active beacon
│   └── RewardSystem         # 3-pick
└── UI
    ├── HUD
    ├── BuildPanel
    ├── RewardPanel
    ├── ResultModal
    └── DebugPanel           # jump zone / complete beacon
```

### Data

```text
Beacon runtime:
  id, display_name, emoji, position
  repair: 0..100
  state: LOCKED | ACTIVE | COMBAT | DONE
  wave_power: float
```

### System changes

- **RepairSystem:** writes active beacon repair; `RunState.repair` mirrors current for HUD  
- **WaveSystem:** uses `wave_power`; win only when D DONE  
- **RewardSystem:** new; after clear → pick → free place once  
- **BeaconSystem:** single source of truth for chain  

### Migration steps

1. `world_map.gd` — 4 zones + layout  
2. `Beacon` from RepairPoint  
3. Wire Repair / Wave / HUD  
4. RewardPanel + free place  
5. Retire single-point wasteland flow  
6. Tests: order, scale, reward place, finale  

### Risks

| Risk | Mitigation |
|------|------------|
| Getting lost | Direction hint + debug jump |
| Empty map | Per-zone wreck tables; path tints between zones |
| Global repair coupling | BeaconSystem owns state |
| Stuck in free place | Highlight valid cells; force pick |

### Acceptance

- Full A→D run without debug  
- Every beacon clear yields 3-pick  
- No scene change mid-run  
- Unit tests green + new Beacon/Reward tests  

---

## 5. Next

Implementation plan via `writing-plans`, then build on `main` (or feature branch / worktree).
