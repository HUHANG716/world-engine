# World Engine — Content Thickness (v0.4)

**Date:** 2026-07-25  
**Status:** Approved for implementation planning  
**Milestone:** `world-v0.4`  
**Basis:** Player chose content thickness package **D**, delivery **D1** (full pack), armor plate **default-unlocked**.  
**Depends on:** `world-v0.3` (resource pressure, buff rewards, meta workshop).

---

## 1. Goals & non-goals

### Goals

1. **Wider builds:** At least three readable in-run paths (guns / tank / repair-economy) via new modules.
2. **Less repetitive rewards:** Expand buff pool; hang some content on Scrap Core unlocks.
3. **Zone combat identity:** One new enemy type weighted toward mid/late zones.
4. **Preserve v0.3 pressure:** New modules cost more than legacy peers; meta still unlocks content only (no uncapped combat mults on meta tree).
5. **Workshop long-term goals:** More blueprints and protocols worth saving SC for.

### Non-goals

- New map, beacons, or biomes
- Full multi-wave / event tree redesign
- Heavy art pass (emoji / existing visual pipeline OK)
- Meta turret damage / repair / energy production permanent upgrades
- 16-module full roster in one drop (this is +3 modules only)

---

## 2. Scope package (D1)

| Layer | Add | Default vs unlock |
|-------|-----|-------------------|
| Modules | 3 | 1 default + 2 workshop unlocks |
| Buffs | 4 | 2 base pool + 2 workshop unlocks |
| Enemies | 1 (`leech`) | Spawn tables by zone |
| Workshop | +4 unlock entries | SC costs below |

---

## 3. Modules

### Design rules

- Reuse `ModuleDef` + build panel + machine grid; extend fields only if required (prefer compose from existing flags: turret, purifier, energy, HP).
- Costs sit **above** similar baseline modules so scarcity still bites.
- Unlock modules: absent from build panel and machine `defs` load list until `MetaProgress.is_unlocked`.

### Roster

| id | Name | Emoji | metal_cost | Role | Unlock |
|----|------|-------|------------|------|--------|
| `armor_plate` | 装甲板 | 🧱 | 32 | High `max_hp` (~90); no energy. Optional: machine damage_taken slightly reduced per plate count (cap −15%) — **prefer simple high HP only** if timeboxed | **Default** |
| `scatter_turret` | 散射炮 | 🔫 | 45 | Turret: lower damage than gun, shorter cooldown, higher energy/shot; range slightly shorter | `unlock_module_scatter` (12 SC) |
| `nano_purifier` | 纳米净化器 | 🧪 | 50 | Purifier flag: higher effective repair contribution (e.g. counts as 1.5× or uses higher internal rate via consume+bonus); higher energy_consume than purifier | `unlock_module_nano` (14 SC) |

#### Concrete baseline stats (initial; tune after playtest)

**armor_plate**

- max_hp: 90  
- metal: 32  
- no produce/consume  
- description: 厚重装甲，吸收伤害  

**scatter_turret**

- max_hp: 45  
- metal: 45  
- is_turret: true  
- turret_damage: 8 (gun is higher — keep gun_turret as single-target king)  
- turret_cooldown: 0.28  
- turret_range: 140  
- turret_energy_per_shot: 3.5  
- description: 高射速散射压迫，耗电猛  

Implementation note: true multi-projectile is nice-to-have; **v0.4 minimum** is high RoF + lower per-hit damage (feel of scatter). Optional: spawn 2–3 bullets with small angle spread in TurretSystem when id is scatter.

**nano_purifier**

- max_hp: 40  
- metal: 50  
- is_purifier: true  
- energy_consume: 4.0 (purifier lower)  
- description: 高效修复，持续耗电  

RepairSystem: if module id is `nano_purifier`, contribute **1.5×** purifier count weight (or dedicated rate mult). Pure `is_purifier` count alone is insufficient differentiation.

### Build / machine loading

- Always load: existing 7 + `armor_plate` + core.  
- Conditionally load if unlocked: `scatter_turret`, `nano_purifier`.  
- Same gate in BuildPanel module list.

---

## 4. Buffs

### New buffs

| id | Rarity | Name | Effect | Pool |
|----|--------|------|--------|------|
| `coolant_loop` | Common | 冷却回路 | Turret energy per shot ×0.85 (need RunBuffs hook `turret_energy_mult`) | Base |
| `junk_magnet` | Common | 废料磁轨 | Harvest range ×1.2 **or** harvest_mult ×1.15 if range hook hard — prefer **range** if HarvestSystem exposes range from Balance | Base |
| `overclock_core` | Rare | 过载核心 | energy_prod_mult ×1.10 **and** move_mult ×1.05 | Unlock `unlock_buff_overclock` (9 SC) |
| `last_stand` | Epic | 绝地护核 | Once per run: when core would drop to ≤0, set core HP to 25 and consume flag | Unlock `unlock_buff_last_stand` (12 SC) |

### RunBuffs extensions

| Hook | Used by |
|------|---------|
| `turret_energy_mult()` | coolant_loop; TurretSystem `try_spend(cost * mult)` |
| `harvest_range_mult()` | junk_magnet; HarvestSystem range check |
| `last_stand_ready` / try_trigger | machine core damage path |

`last_stand`: max_takes 1 when applied; exclusive like airdrop after taken from pool? **Once applied, cannot be offered again same run** (`max_takes: 1` on buff). Trigger is separate one-shot flag.

Stacking: same rules as v0.3 (additive bonus for prod/move mults).

---

## 5. Enemy: Leech（汲取者）

| Field | Value |
|-------|--------|
| id / scene | `leech` / `scenes/run/enemies/leech.tscn` |
| Visual | Emoji or colored pad distinct from sweeper/cutter (e.g. 🟣 / teal) |
| HP | ~40 base (scales with zone hp mult) |
| Speed | ~65 |
| Contact | Prefer **energy drain** over high HP damage: e.g. steal 6 energy/s while overlapping machine, plus light damage 3/s **or** 4 damage ticks slower |
| Behavior | Chase machine (reuse EnemyBase pattern) |

### Spawn weights (on top of existing sweeper/cutter)

| Zone | Leech count formula (initial) |
|------|-------------------------------|
| A | 0 |
| B | `max(0, int(1 * power * 0.5))` → often 0–1 |
| C | `max(1, int(2 * power * 0.6))` |
| D | `max(2, int(3 * power * 0.5))` including second pulse fraction |

Keep sweeper/cutter formulas; **add** leeches, do not replace entirely.

### Implementation touch points

- `wave_system.gd` spawn batch  
- Balance optional `LEECH_*` constants  
- Enemy scene + script extending enemy_base or clone sweeper with drain logic  

Energy drain: find EnergyRuntime / RunState.energy and subtract while in range; clamp ≥0. Throttle weapons when low energy already exists.

---

## 6. Workshop unlocks (additive)

Existing unlocks remain. **Add:**

| key | Name (UI) | Cost SC | Effect |
|-----|-----------|---------|--------|
| `unlock_module_scatter` | 蓝图：散射炮 | 12 | Build scatter_turret |
| `unlock_module_nano` | 蓝图：纳米净化器 | 14 | Build nano_purifier |
| `unlock_buff_overclock` | 协议：过载核心 | 9 | Buff in pool |
| `unlock_buff_last_stand` | 协议：绝地护核 | 12 | Buff in pool |

Armor plate: **not** an unlock (always available).

Workshop UI: auto-list from `UNLOCK_COSTS` + display name map (or hardcode new buttons beside existing).

---

## 7. Architecture

```
data/modules/{armor_plate,scatter_turret,nano_purifier}.tres
data/buffs/{coolant_loop,junk_magnet,overclock_core,last_stand}.tres
scenes/run/enemies/leech.tscn
scripts/enemy/… (leech behavior or enemy_base extension)
WaveSystem → spawn leech by zone
RunBuffs → new mults + last_stand
Machine / Turret / Harvest / Repair → hooks
MetaProgress.UNLOCK_COSTS + RunBuffs.UNLOCK_BUFFS + module load gates
Workshop labels
```

### Module unlock gating

Central helper preferred:

```gdscript
# e.g. ModuleCatalog or methods on BuildSystem / Machine
func is_module_buildable(id: StringName) -> bool
```

Default true for base set; false for scatter/nano until unlocked.

---

## 8. Acceptance criteria

1. New run always can build **装甲板**; cannot build scatter/nano until purchased in workshop.  
2. After unlocking, both modules appear in build panel and place correctly with adjacency rules.  
3. Base buff pool includes coolant + junk_magnet; overclock/last_stand only when unlocked.  
4. last_stand saves core from death once then does not repeat that run.  
5. Leeches appear in C/D (and rarely B); drain energy under contact.  
6. GUT: MetaLogic/unlock lists if extended; pure helpers for last_stand / repair weight; existing tests still green.  
7. Manual: one run feels more build-diverse; one fight in C/D shows leeches mattering for energy.

### Playtest checklist

- [ ] Armor is useful under scrap metal economy  
- [ ] Scatter not strictly dominant over gun  
- [ ] Nano worth the metal+power vs double purifier  
- [ ] Leech forces power management without soft-lock  
- [ ] SC unlock prices feel reachable in 2–4 runs  

---

## 9. Risks

| Risk | Mitigation |
|------|------------|
| Scatter DPS too high | Lower damage; energy hunger |
| Nano + cleanse_boost trivializes repair | Cap repair rate or keep nano expensive |
| last_stand removes tension | Only 25 HP after proc; enemies still pressure |
| Module gating bugs | Single is_module_buildable helper + tests |
| Scope creep multi-bullet | Ship RoF-only scatter first |

---

## 10. Implementation order

1. Module defs + load/build gating + armor always on  
2. Repair weight for nano; turret stats for scatter (optional spread)  
3. New buffs + RunBuffs hooks + reward pool/unlock map  
4. last_stand in core damage path  
5. Leech enemy + wave spawn tables  
6. Workshop UI entries + costs  
7. Balance pass + README + tag `world-v0.4`

---

## 11. Decisions log

| Topic | Choice |
|-------|--------|
| Package | D1 full (3 mod + 4 buff + 1 enemy) |
| Armor | Default unlocked |
| Scatter identity | High RoF / energy hungry; multi-bullet optional |
| Leech identity | Energy drain pressure mid/late |
| Meta style | Content unlocks only (consistent with v0.3 C) |
