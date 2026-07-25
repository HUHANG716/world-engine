# World Engine — Resource Pressure, Buff Rewards & Meta Roguelite

**Date:** 2026-07-25  
**Status:** Approved for implementation planning  
**Milestone:** `world-v0.3` (working title)  
**Basis:** Playtest — navigation fine; metal too plentiful; run too easy. Plus request for **cross-run roguelite**.

### Direction summary

| Layer | Choice |
|-------|--------|
| In-run difficulty | Resource scarcity (A) |
| In-run rewards | Permanent buff 3-pick (A1) + limited metal airdrop epic (B1) |
| Meta | Content unlocks + capped permanent stats (C) |
| Delivery | **M1:** Phase 1 in-run → Phase 2 meta (same milestone, sequential) |

---

## 1. Goals & non-goals

### Goals

1. **Metal is a real choice.** Players cannot afford every useful module in a normal run.
2. **Post-wave rewards are buffs, not modules.** No free module place; no duplicate “another turret item.”
3. **Pressure + occasional high.** Most runs feel tight; ~15–25% get a strong epic moment without deleting scarcity.
4. **Cross-run progression.** Scrap Core currency → workshop: **unlock content** + **buy capped numeric upgrades**; machine grid does **not** persist between runs.
5. **Keep navigation and structure.** Four zones, beacon chain A→D, single continuous map.

### Non-goals

- New enemy types / multi-wave redesign (combat table unchanged first pass)
- Heavy meta: multiple characters, challenge modifiers, large skill trees (later)
- Chunk streaming, co-op, full story
- Full 16-module roster in one drop (costs change; +1–2 unlock modules OK in Phase 2)
- Uncapped permanent combat power from meta (no meta turret damage / repair mult)

---

## 2. Delivery plan (M1)

```
Phase 1 — In-run (ship & playtest first)
  Economy tighten + RunBuffs + buff 3-pick + remove free module place

Phase 2 — Meta (immediately after Phase 1 stable)
  Scrap Core payout → save → Workshop UI → unlocks + capped upgrades → apply on run start
```

**Rule:** Do not start Phase 2 implementation until Phase 1 acceptance checklist is green (or explicitly waived).  
**One milestone tag:** `world-v0.3` after both phases; optional interim note `v0.3-phase1` in README if useful.

---

## 3. Player-facing loops

### In-run

```
Explore / harvest (scarcer metal)
  → Build under constraint
  → Repair active beacon → prepare → wave
  → Clear → Buff 3-pick (must pick; run-permanent)
  → Next beacon → D clear + buff resolved → win
```

**Removed:** post-wave module 3-pick and free place.  
**Added:** `RunBuffs` hooks on harvest, energy, combat, repair, move, core damage.

### Meta (between runs)

```
Main menu → Workshop (spend Scrap Core)
  → Start expedition (new run; grid empty; meta bonuses applied)
  → Win/Lose → grant Scrap Core → back to Workshop
```

---

## 4. Economy pressure (Phase 1)

### Feel targets

| Stage | Feel |
|-------|------|
| A | Can start: solar + 1 turret + 1 purifier path, little leftover |
| B–C | Guns **or** power **or** mobility — not all full |
| D | Near-empty inventory; buffs (and optional one airdrop earlier) carry gaps |
| Whole run | Rarely “metal idle with nothing useful to buy” |

### Quantitative targets (tune after playtest)

| Knob | Current (approx) | Target |
|------|------------------|--------|
| Map total wreck metal | ~1260 | **~480–560** (~40%) |
| Starting metal (base, before meta) | 40 | **25–30** |
| Base harvest rate | 8 /s | **~5.5–6.5 /s** |
| Scrap arm multiplier | 2.5 | **2.2** if still too fast |
| Module costs | 15–30 | **+20%–40%** (turret/purifier/generator higher) |
| Dismantle refund | 50% | **unchanged** base |

### Example wreck table

| Zone | Count | Metal each | Total |
|------|-------|------------|-------|
| A | 5 | 28 | 140 |
| B | 7 | 36 | 252 |
| C | 5 | 28 | 140 |
| D | 4 | 30 | 120 |
| **Sum** | | | **652** → cut ~15% if still rich after playtest |

### Module cost bands

| Module | Current | Target |
|--------|---------|--------|
| solar / leg | 15 | 18–20 |
| scrap_arm / battery | 20 | 24–28 |
| generator | 25 | 32–38 |
| gun_turret | 25 | 35–40 |
| purifier | 30 | 38–45 |

### Do not change (Phase 1)

Wave power / enemy HP-damage table; map layout; minimap/navigation.

---

## 5. Buff reward system (Phase 1)

### Rules

1. Wave clear → **RewardPanel** with **exactly 3 buffs**.
2. **Must pick one** (no skip); tree paused.
3. Buff is **run-permanent** (except charge-based shield / instant metal).
4. Three **distinct** ids; weighted by rarity.
5. **No modules, no free place.**
6. Then advance beacon / win as today.
7. Debug “complete wave + reward” opens **buff** panel.

### Rarity weights

| Rarity | Weight |
|--------|--------|
| Common | 60 |
| Rare | 30 |
| Epic | 10 |

- At most **one Epic** per offer.
- Optional: half epic weight on beacons A/B.

### Exclusives

| Id | Rule |
|----|------|
| `metal_airdrop` | After **taken**, remove from pool for rest of run. Declined offers may reappear. |
| max_takes | `1` per run for airdrop (and shield prefer single instance after take) |

**Airdrop:** **+80** metal (band 60–90).

### Stacking

Same-stat bonuses **add** (e.g. +0.25 then +0.15 → +0.40). Flats add. Dismantle refund buff capped at **0.9** total.

### UI

- Title: `战后协议 · 选择一项强化`
- Emoji + name + one-line + rarity color
- Min: short confirm on pick; full buff list on HUD optional

### Initial pool

**Common:** `scrap_yield` harvest ×1.25 · `power_trim` prod ×1.15 · `servo_tune` move ×1.10 · `recycle_protocol` dismantle +0.15  

**Rare:** `overbore` turret dmg ×1.25 · `cleanse_boost` repair ×1.30 · `core_plate` core max HP +25 · `ablative` incoming dmg ×0.85  

**Epic:** `metal_airdrop` +80 · `barrage_protocol` fire rate ~+50% (cooldown ×0.67) · `emergency_shield` absorb next 40 core damage  

---

## 6. Meta roguelite (Phase 2)

### Philosophy (C)

- **Primary:** unlock content (modules, buffs, small QoL).
- **Secondary:** permanent numeric upgrades with **hard caps**.
- **Never:** inherit module grid; uncapped combat power; meta that deletes in-run scarcity.

### Currency: Scrap Core (SC)

| Source | Amount (initial) |
|--------|------------------|
| Complete beacon A | +1 |
| Complete beacon B | +1 |
| Complete beacon C | +2 |
| Complete beacon D | +3 |
| Win run | +5 |
| Lose | Sum of completed-beacon payouts only (no win bonus) |

Expected: fail mid-run ~**3–6 SC**; clear ~**12–18 SC**.

Grant on result modal confirm / return to menu (single grant, no double-claim).

### Persistence

- Path: `user://meta_save.json`
- Fields: `scrap_core: int`, `unlocked: PackedStringArray` (or array of ids), `upgrade_levels: Dictionary` (id → int)
- Load on boot; save on purchase and after SC grant

### Workshop (between runs)

Simple Control UI (list / tabs), not a world map:

1. **科技解锁** — content  
2. **机体校准** — capped stats  
3. **开始远征** — start run with meta applied  
4. Show current SC balance  

Entry: main menu → Workshop (or Workshop is the hub after first run). Fresh install: 0 SC, base unlocks owned.

### Content unlocks (v0.3 starter set)

Default unlocked: all **current** build modules + all **Phase 1 base buff pool**.

| Id | Name | Cost SC | Effect |
|----|------|---------|--------|
| `unlock_buff_kinetic` | 协议：动能回收 | 8 | Adds a new Rare buff to run pool (define in Phase 2: e.g. sprint cost −20%) |
| `unlock_buff_sentinel` | 协议：哨兵矩阵 | 10 | Adds a new Epic-leaning buff (e.g. first wave prepare +2s once / or turret range — pick one concrete in plan) |
| `unlock_module_placeholder` | 蓝图：备用模块 | 12 | Unlocks **one** new buildable module (simple: e.g. armor plate +HP or second-tier battery). If art/time tight, ship **two buff unlocks only** and stub module. |
| `unlock_qol_wreck_ping` | 情报：废墟标记 | 5 | Minimap or world hint for nearest wreck (QoL) |

**Build rule:** unlocks only add to **buildable / buff pools**. Do **not** free-place modules at run start.

### Capped numeric upgrades（机体校准）

| Id | Per level | Max level | Total cap | Cost curve (SC) |
|----|-----------|-----------|-----------|-----------------|
| `meta_start_metal` | +5 start metal | 3 | +15 | 4 / 7 / 12 |
| `meta_core_hp` | +8 core max HP | 3 | +24 | 4 / 7 / 12 |
| `meta_move` | +3% move speed | 2 | +6% | 5 / 9 |
| `meta_sc_gain` | +10% SC from run | 2 | +20% | 6 / 10 |

**Forbidden as meta upgrades:** turret damage, energy production mult, repair mult, free metal income mid-run.

### Apply on run start

```
base start metal (25–30) + 5 * meta_start_metal level
core max HP = Balance.CORE_HP + 8 * level (+ run buffs later)
move speed *= (1 + 0.03 * meta_move level) * run buffs
buff offer pool = base ∪ unlocked buff ids
build panel pool = base modules ∪ unlocked modules
```

### Meta vs in-run boundary

| Meta may | Meta must not |
|----------|----------------|
| Capped start metal / core HP / move | Permanent gun/repair/energy mult |
| Unlock modules & buffs | Persist grid between runs |
| SC gain efficiency | Skip beacons / win buttons outside debug |
| QoL map info | Delete wreck scarcity |

---

## 7. Architecture (Godot)

### Phase 1

| Piece | Change |
|-------|--------|
| `RewardSystem` / `RewardPanel` | Buff offers; apply on choose |
| `BuildSystem` free place | Remove from reward path |
| `data/buff_def` + pool | Definitions |
| `RunBuffs` (autoload or run node) | Mult helpers; reset each run |
| Hooks | harvest, energy, turret, repair, move, core damage |
| Tests | pick uniqueness, exclusives, mult stacking |

### Phase 2

| Piece | Role |
|-------|------|
| `autoload/meta_progress.gd` | Load/save, SC, unlocks, upgrade levels, apply_to_run() |
| `ui/workshop.tscn` | Spend UI + start run |
| `scenes/main.tscn` flow | Menu → workshop → run → result → workshop |
| Result / `RunState` | Emit completed beacons + win for SC grant |
| Build/Reward pools | Filter by `MetaProgress.is_unlocked` |
| Tests | SC math, caps, save round-trip (temp path), apply start metal |

### Run reset

Each new expedition: clear `RunBuffs`, shield, airdrop flags; re-apply meta flats/mults from save (not from previous run buffs).

---

## 8. Acceptance criteria

### Phase 1

1. A→D: metal scarcity forces build tradeoffs.  
2. Post-wave: only buffs; must pick; no free modules.  
3. Buffs persist for the run; airdrop ≤1 take.  
4. GUT green for buff logic; reward tests updated.  
5. Manual checklist: tight A start; no full build-out; occasional strong epic; completable without airdrop.

### Phase 2

1. Finishing a run grants SC once; balance persists after restart.  
2. Workshop purchases deduct SC, respect max levels, persist.  
3. New run reflects start metal / core / move caps; locked content absent from pools.  
4. No meta path grants uncapped combat mults.  
5. GUT: payout formula, caps, unlock gating.

---

## 9. Risks & mitigations

| Risk | Mitigation |
|------|------------|
| Soft-lock A | Keep A budget + start metal for min path; meta start metal only helps later |
| Airdrop / meta start metal delete scarcity | Caps: +80 once; meta +15 max; no other free economy |
| Meta power creep | Forbid gun/repair/energy on meta tree |
| Phase 2 blocks Phase 1 | M1 sequential; Phase 1 shippable alone |
| Scope on new modules | Prefer buff unlocks first; one module optional |

---

## 10. Implementation order

### Phase 1

1. `RunBuffs` + defs + unit tests  
2. Wire systems  
3. RewardSystem/Panel → buffs; remove free-place reward  
4. Economy numbers  
5. Playtest + balance  
6. README note Phase 1 complete  

### Phase 2

7. `MetaProgress` save/load + SC grant on result  
8. Workshop UI + upgrade/unlock purchase  
9. Apply meta on run start; gate pools  
10. 2–3 content unlocks (buffs first)  
11. Tests + full playtest (two runs proving persistence)  
12. README + tag `world-v0.3`  

---

## 11. Decisions log

| Topic | Choice |
|-------|--------|
| Primary in-run difficulty | Resource scarcity |
| Rewards | Permanent buffs (A1); airdrop +80 once (B1) |
| Free module after wave | Removed |
| Combat base numbers | Unchanged first pass |
| Meta style | C — unlocks + capped stats |
| Delivery | M1 — Phase 1 then Phase 2 |
| Meta combat mults | Forbidden |
| Grid persistence | None between runs |
