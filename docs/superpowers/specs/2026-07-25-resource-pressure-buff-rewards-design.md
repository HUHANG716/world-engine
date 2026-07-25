# World Engine — Resource Pressure + Buff Rewards

**Date:** 2026-07-25  
**Status:** Approved for implementation planning  
**Milestone:** `world-v0.3` (working title)  
**Basis:** Playtest feedback — navigation fine; metal too plentiful; run too easy. Direction: **resource scarcity (A)** + **post-wave buff 3-pick (A1 permanent, B1 limited economy spike)**.

---

## 1. Goals & non-goals

### Goals

1. **Metal is a real choice.** Players cannot afford every useful module in a normal run.
2. **Post-wave rewards are buffs, not modules.** No free module place; no “another gun turret you already have.”
3. **Pressure + occasional high.** Most runs feel tight; ~15–25% of runs get a strong epic moment without deleting scarcity.
4. **Keep navigation and structure.** Four zones, beacon chain A→D, single continuous map, existing combat loop.

### Non-goals (this milestone)

- New enemy types / multi-wave redesign (combat numbers stay roughly as today unless a buff requires a hook)
- Meta progression / unlocks
- Chunk streaming, co-op, story
- Full 16-module roster (module *costs* may change; roster size unchanged)

---

## 2. Player-facing loop (delta)

```
Explore / harvest (scarcer metal)
  → Build under constraint (cannot max everything)
  → Repair active beacon → prepare → wave
  → Clear wave → Buff 3-pick (must choose one; permanent for the run)
  → Drive to next beacon
  → Beacon D wave clear + buff resolved → win
```

**Removed:** post-wave module 3-pick and free place mode.  
**Added:** `RunBuffs` (or equivalent) applied to harvest, energy, combat, repair, movement, core HP as relevant.

---

## 3. Economy pressure

### Design targets

| Stage | Feel |
|-------|------|
| A Wasteland | Can start: e.g. solar + 1 turret + 1 purifier path possible, little leftover |
| B–C | Forced tradeoffs: guns **or** power **or** mobility, not all full |
| D Finale | Inventory near empty; buffs carry gaps; optional one-time metal airdrop if taken earlier |
| Whole run | Rarely “metal sitting unused with nothing useful to buy” |

### Quantitative targets (initial; tune after one playtest)

| Knob | Current (approx) | Target |
|------|------------------|--------|
| Map total wreck metal | ~1260 | **~480–560** (~40%) |
| Starting metal | 40 | **25–30** |
| Base harvest rate | 8 /s | **~5.5–6.5 /s** |
| Scrap arm multiplier | 2.5 | keep or slight cut (**2.2**) if still too fast |
| Module costs | 15–30 | **+20%–40%** on key pieces (turret, purifier, generator higher; solar/leg milder) |
| Dismantle refund | 50% | **unchanged** (keeps experimentation; scarcity comes from income/cost) |

### Zone wreck tables (replace current `WorldMap.ZONES` metal/counts)

Target total in range 480–560. Example starting table:

| Zone | Wreck count | Metal each | Zone total |
|------|-------------|------------|------------|
| A | 5 | 28 | 140 |
| B | 7 | 36 | 252 |
| C | 5 | 28 | 140 |
| D | 4 | 30 | 120 |
| **Sum** | | | **652** → if still rich after playtest, cut counts or per-wreck by ~15% |

Implementation may use this table or an equivalent that hits the total band.

### Module cost guidance

| Module | Current | Target band |
|--------|---------|-------------|
| solar | 15 | 18–20 |
| leg | 15 | 18–20 |
| scrap_arm | 20 | 24–28 |
| battery | 20 | 24–28 |
| generator | 25 | 32–38 |
| gun_turret | 25 | 35–40 |
| purifier | 30 | 38–45 |

Core remains free / unbuildable as today.

### What we do **not** change for economy

- Wave spawn powers / enemy HP-damage table: **leave as-is for first pass** so difficulty attribution is “I was poor,” not “enemies randomly buffed.”
- Map size, beacon positions, minimap, HUD navigation.

---

## 4. Buff reward system

### Rules

1. After a beacon wave is cleared, show **RewardPanel** with **exactly 3 buff options**.
2. Player **must pick one** (no skip). Tree paused (same as today’s reward/build pause pattern).
3. Chosen buff is **run-permanent** and **stacks additively or multiplicatively per buff definition** (see pool).
4. Options are **3 distinct buff ids** from the weighted pool (no duplicate ids in one offer).
5. **No module rewards, no free place.**
6. After pick: unpause, advance beacon chain as today (`finish_reward_and_advance` / win on all done).
7. Debug: keep “complete wave and grant reward” but it opens **buff** panel, not modules.

### Rarity & weighting

| Rarity | Weight (relative) | Notes |
|--------|-------------------|--------|
| Common | 60 | Always available |
| Rare | 30 | |
| Epic | 10 | Low presence in offers; see exclusive rules |

**Offer generation algorithm (normative):**

1. Build candidate list from pool, excluding exhausted exclusive buffs.
2. Roll rarity for each of 3 slots with weights above, **or** draw without replacement from a weighted bag until 3 unique ids (implementation choice; must not offer duplicates).
3. Prefer: at most **one Epic** per offer. If second epic would appear, reroll that slot as Rare/Common.
4. A/B beacons: slightly down-weight Epic (e.g. half epic weight). C/D: full epic weight. (Optional polish; if timeboxed, single global weights OK.)

### Exclusive / limited buffs

| Id | Rule |
|----|------|
| `metal_airdrop` (史诗 · 定向空投) | At most **once per run** in the pool after taken **or** after offered and declined? → **After taken only removed.** If offered and declined, may reappear later (keeps tension). |
| Any future exclusive | Same pattern: `max_takes_per_run: 1` |

**Metal airdrop amount:** **80** metal (band 60–90; default 80). Enough for ~2 key modules, not a full rebuild.

### Buff application

- Central runtime: e.g. `RunBuffs` autoload or component on `Run` / data on `RunState`.
- Systems read multipliers via helpers: `RunBuffs.harvest_mult()`, `turret_damage_mult()`, etc.
- Stacking: multiple picks that modify the same stat **add** their bonus rates unless noted (e.g. +0.25 then +0.15 → +0.40). Flat bonuses add.

### UI

- Reward panel title e.g. `战后协议 · 选择一项强化`
- Each option: emoji + name + 1-line effect + rarity color (灰/蓝/金)
- No “place on grid” step after pick
- HUD (minimal): optional small buff count or last buff name; if space is tight, skip list UI and only show on pick toast / debug — **minimum:** confirm pick with a short label flash. Full buff list on HUD is nice-to-have, not required for v0.3.

---

## 5. Initial buff pool

Ids are stable for saves/debug; Chinese names for UI.

### Common

| id | Name | Effect |
|----|------|--------|
| `scrap_yield` | 废料回收 | Harvest rate **×1.25** |
| `power_trim` | 稳压供电 | Energy production **×1.15** |
| `servo_tune` | 伺服微调 | Move speed **×1.10** |
| `recycle_protocol` | 回收协议 | Dismantle refund **+0.15** (e.g. 0.5 → 0.65, cap 0.9) |

### Rare

| id | Name | Effect |
|----|------|--------|
| `overbore` | 炮口扩容 | Turret damage **×1.25** |
| `cleanse_boost` | 净化增幅 | Repair rate **×1.30** |
| `core_plate` | 核心装甲 | Core max HP **+25** (heal that amount on gain if core at full optional: only raise max + current by 25) |
| `ablative` | 烧蚀镀层 | Incoming damage to modules **×0.85** |

### Epic

| id | Name | Effect | Limits |
|----|------|--------|--------|
| `metal_airdrop` | 定向空投 | **+80 metal** immediately | max 1 take / run |
| `barrage_protocol` | 弹幕协议 | Turret fire rate / cooldown **×0.67** (i.e. ~50% faster shots) permanent | — |
| `emergency_shield` | 应急护盾 | Next **40** damage to core absorbed (then gone) | stacks if picked twice only if offered twice — prefer once via no re-offer after take optional; default allow only one instance in pool after taken |

**Note on `emergency_shield`:** implement as remaining absorb pool on core damage path; permanent until depleted.

**Out of pool for v0.3:** timed “next combat only” buffs as a class (except shield which is charge-based). Keeps A1 purity.

---

## 6. Architecture (Godot)

### Replace / repurpose

| Piece | Change |
|-------|--------|
| `RewardSystem` | Offer buffs; apply on choose; signal advance |
| `RewardPanel` | Bind to buff defs not module defs |
| `BuildSystem.begin_free_place` | Remove call path from rewards; free place may be deleted or left dead for debug only |
| `test_reward_pick.gd` | Test unique weighted picks + exclusives + no module place |

### New

| Piece | Role |
|-------|------|
| `data/buffs/` or `data/buff_def.gd` + list | id, rarity, name, emoji, description, effect payload |
| `scripts/systems/run_buffs.gd` or `autoload/run_buffs.gd` | owned list, mult helpers, reset on run start |
| Hooks in harvest / energy / turret / repair / machine damage / move | multiply or add from RunBuffs |

### Data shape (illustrative)

```gdscript
# BuffDef
id: StringName
rarity: enum { COMMON, RARE, EPIC }
display_name: String
emoji: String
description: String
# effect: Dictionary e.g. { "harvest_mult": 1.25 } or { "metal_flat": 80, "max_takes": 1 }
```

### Run reset

On `RunState` reset / new run: clear buff list, clear exclusive take flags, clear shield pool.

---

## 7. Acceptance criteria

1. Full A→D without debug: player ends most runs with **unused build desires** due to metal, not boredom.
2. Post-wave UI never offers modules; always 3 buffs; must pick one.
3. Picking a buff applies immediately and persists for the rest of the run (except shield charges / one-shot metal).
4. `metal_airdrop` cannot be taken more than once per run.
5. No free module placement after waves.
6. GUT: pick uniqueness, exclusive take, multiplier stacking helpers.
7. Headless load + existing tests still green (update tests that assumed module rewards).

### Playtest checklist (manual)

- [ ] A start with 25–30 metal feels tight but not soft-locked  
- [ ] After scavenging A, cannot afford full power+guns+legs+purifier pile  
- [ ] At least one run feels “saved” by a strong buff or airdrop  
- [ ] At least one run never sees airdrop and still completable with skill  
- [ ] D not trivial solely from stacked commons  

---

## 8. Risks & mitigations

| Risk | Mitigation |
|------|------------|
| Soft-lock (cannot repair / defend A) | Preserve A wreck budget + start metal for solar+turret+purifier minimum path; playtest A first |
| Airdrop deletes scarcity | Cap 80 once; do not add other metal-grant commons |
| Buffs too weak → still boring | Rare/Epic combat levers; tune after playtest |
| Buffs too strong → easy again | No permanent damage mult above epic band without cost; leave wave table alone first |
| Players miss free modules | HUD/copy explains 战后强化; reward panel copy |

---

## 9. Implementation order (for planning skill)

1. `RunBuffs` + buff defs + unit tests for mult/exclusive  
2. Wire harvest/energy/turret/repair/move/core damage  
3. RewardSystem/Panel switch module → buff  
4. Remove free-place reward path  
5. Economy numbers (wrecks, costs, start metal, harvest)  
6. Playtest pass + balance commit  
7. README + tag notes `world-v0.3`

---

## 10. Decisions log

| Topic | Choice |
|-------|--------|
| Primary difficulty | Resource scarcity |
| Reward type | Permanent run buffs (A1) |
| Economy spike | Limited metal airdrop epic (B1), +80 once |
| Module free place after wave | Removed |
| Combat base numbers | Unchanged first pass |
| Dismantle refund | Unchanged base 50% (buff can raise) |
