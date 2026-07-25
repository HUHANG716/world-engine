# Elites + Clearance Executor (Boss) — Design

**Date:** 2026-07-26  
**Status:** Approved for planning  
**Route:** B — 2 elites + 1 multi-phase boss  
**Goal:** Combat reads as “priority + telegraph,” not only swarm HP.

---

## 1. Problem

Current pressure is almost entirely **count × zone mults** (sweeper / cutter / leech / brute / spitfire). The only soft mechanism unit is Leech (energy drain). Command LMB priority exists, but there is little reason *which* unit to mark. Players experience “a pile of enemies,” not named threats with counters.

---

## 2. Goals / Non-goals

### Goals

- Two **elite** archetypes, each with **one** readable skill that attacks a core system (turrets / attention).
- One **boss**: Clearance Executor, **2–3 phases**, on late beacon final pulse.
- Spawn rules that **reduce trash** when elites/boss are present so skills are visible.
- HUD/toast feedback: name + one-line skill; boss phase callouts.
- Fit existing `EnemyBase` / `WaveSystem` / POI guard patterns with minimal new framework.

### Non-goals (v1)

- Full bestiary (toxin host, scrap colossus, silencer variants, etc.).
- Fancy dedicated boss HP UI chrome (banner + phase toast is enough).
- Ambient-only bosses or open-world raid timers.
- Elite loot separate from metal + existing post-wave protocol flow (optional small metal on boss kill only).

---

## 3. Taxonomy

| Layer | Count | Skills | Identity |
|-------|-------|--------|----------|
| Trash | Many | None | Existing units |
| **Elite** | ≤1 per pulse / POI fight | 1 periodic or aura skill | Larger emoji, entry toast, easier LMB pick |
| **Boss** | ≤1 per beacon combat | Phases + 2–3 skills | Huge emoji, wave banner, phase toasts |

- All stay in group `enemies` (wave clear unchanged).
- Boss also in `bosses` for HUD/query.
- Flags on unit (or groups): `is_elite`, `is_boss` for turret priority hints and scale.

---

## 4. Elite #1 — Silencer（静默者）

**Emoji:** 🔇  
**System bitten:** Turret automation.

| Field | Spec |
|-------|------|
| Role | Mid HP, mid speed; light contact damage; not a face-tank |
| Skill | **Silence aura**: while a turret’s world position is inside radius R, apply cooldown mult ~1.8–2.2 (or energy cost mult — pick **cooldown mult** in impl for one code path) |
| VFX | Semi-transparent circle under unit; optional tint on suppressed turrets |
| Feedback | Entry toast: `🔇 静默者 · 炮塔光环压制`; optional soft toast when player first enters aura |
| Counter | Kite out of aura / LMB focus |
| Spawn | Beacon waves from **zone B+** on mid/late pulse (0–1); industrial / outpost POI may replace part of guard pack with 1 silencer |

**Balance anchors (starting points, tune in play):**

- HP ~ 2.2× spitfire tier at same zone mult  
- Aura radius ~ 180–220  
- Does not stack with a second silencer (spawn cap 1)

---

## 5. Elite #2 — Caller（召集者）

**Emoji:** 📢  
**System bitten:** Attention / clear tempo.

| Field | Spec |
|-------|------|
| Role | Squishy backliner; low personal DPS |
| Skill | **Call reinforcements**: every N seconds after 0.5–0.7s telegraph, spawn 2 trash (sweeper-tier); hard cap on living summons from this caller; **stop on death** |
| VFX | Wind-up flash / scale pulse before spawn |
| Feedback | Toast on cast: `📢 召集者在招兵`; death: `增援中断` |
| Counter | Priority kill; ignore → board floods |
| Spawn | **C/D** waves mid pulse 0–1; elite_cache / outpost fights: **1 caller + 2–4 guards** instead of dense trash-only packs |

**Balance anchors:**

- HP ~ 1.4× sweeper tier (deliberately fragile)  
- Call interval ~ 6–8s  
- Max live summons ~ 4–6  
- Summons use normal enemy group; count toward wave clear

---

## 6. Boss — Clearance Executor（清除执行官）

**Emoji:** ⚔️ (scale up; crown optional in toast only)  
**Fantasy:** Embodiment of the clearance protocol.

### 6.1 Phases

| Phase | HP band | Behavior |
|-------|---------|----------|
| **I Advance** | 100% → 70% | Slow approach; **cone sweep** attack with clear telegraph (highlight cone 0.45–0.7s, then damage). Dodgable by moving machine. |
| **II Reinforce** | Cross 70% **once** | Short vulnerable wind-up → spawn one small trash pulse; brief damage reduction (e.g. 40–50% taken), **not** full invuln. Toast: `增援协议`. |
| **III Core lock** | 35% → 0 | **Core pressure**: periodic direct `core_hp` damage (absorbed by shield/last-stand as normal). Melee/cone slightly reduced so fight is “dps while protecting core.” Toast: `核心锁定`. |

Phase transitions fire **once** on threshold cross (hysteresis not required if only downward).

### 6.2 Presence

| Field | Spec |
|-------|------|
| Zones | **C and D** beacon combat only; **final pulse** of the plan |
| Count | Exactly 1 when eligible; **suppress** extra brute-heavy packing on that pulse (~10–20% less trash) |
| A/B | No boss (tutorial / ramp intact) |
| Banner | `🚨 清除执行官` for duration of fight; phase toasts on transition |
| Reward | On death: **+15–25 metal** + existing wave-clear → protocol offer unchanged |
| Clear | Boss is an enemy; wave clears only when boss + trash + queue empty |

### 6.3 Cone attack

- Prefer **instant cone query** against machine module cells / core-adjacent damage application over bullet spam.
- Telegraph must be visible ≥0.45s.
- Damage targets modules (and optionally light core chip only in III via the separate core-lock skill).

### 6.4 Balance anchors

- HP ~ 8–12× brute tier at zone mult (one long fight, not a sponge forever)  
- Move speed low (~0.55–0.7× sweeper)  
- Core lock tick: small chunks on a long interval (readable, not melt in 3s)

---

## 7. Spawn integration

### 7.1 Beacon waves (`WaveLogic` / `WaveSystem`)

- Extend job `kind` (or string id) for silencer / caller / executor.
- Helpers:
  - `elite_for_pulse(zone_id, pulse_index, pulse_count) -> optional elite kind`
  - `boss_on_final_pulse(zone_id) -> bool` → true for `c`, `d`
- When elite or boss enqueued for a pulse: scale that pulse’s trash counts by **0.8–0.9**.
- Caps: ≤1 elite kind per pulse; ≤1 boss per combat.

### 7.2 POI (`map_poi`)

- Outpost / elite_cache combat: prefer **1 elite + 2–4 guards** over pure trash blob.
- Elite choice: silencer (B-ish / industrial) or caller (C-ish / cache); simple zone or weighted random is fine.
- Keep existing combat grace on event spawns.

### 7.3 Ambient

- v1: **no** ambient silencer/caller/boss (avoid leash + aura weirdness). Optional later.

---

## 8. Systems touch list

| System | Change |
|--------|--------|
| `EnemyBase` | Elite/boss flags, visual scale, optional override hooks |
| New scenes/scripts | `silencer`, `caller`, `executor` (+ small cone helper if needed) |
| `TurretSystem` | Query silencers in range → cooldown mult |
| `WaveLogic` | Elite/boss plan helpers (pure, unit-tested) |
| `WaveSystem` | Enqueue/spawn new kinds; final-pulse boss; trash dampening |
| `map_poi` | Guard composition for outpost/cache |
| HUD | Boss banner/phase; entry toasts (reuse `show_toast` / `set_wave_banner`) |
| `Balance` | HP/speed/aura/call/core-lock constants |
| Tests | Plan helpers; silence mult; caller cap; phase thresholds; wave still clears |

---

## 9. Feedback checklist

- [ ] Elite spawn toast: name + skill line  
- [ ] Silencer aura visible  
- [ ] Caller cast telegraph + “增援中断” on death  
- [ ] Boss banner + phase I/II/III toasts  
- [ ] Slightly larger click/priority affordance for elite/boss  
- [ ] Boss death metal toast  

---

## 10. Success criteria

1. With silencer alive, player can feel turrets lag and wants to focus it.  
2. Ignoring caller visibly floods the field; killing it stops new summons.  
3. Executor cone is dodgeable; core lock is visible on core bar; kill feels like a peak.  
4. Zone A remains teachable; no boss there.  
5. Existing GUT suite + new unit tests for plan/phase/aura stay green.

---

## 11. Implementation order (for plan skill)

1. Flags + Balance constants + empty elite/boss scenes (visual scale).  
2. Silencer + turret mult hook + wave/POI spawn.  
3. Caller + summon cap + POI pack rewrite.  
4. Executor phases + cone + core lock + C/D final pulse.  
5. HUD toasts/banner pass + playtune numbers.  
6. Tests + short playtest checklist.

---

## 12. Out of scope follow-ups

- Pollution Host, Scrap Colossus, Mirror Shell, Armor Breaker.  
- Elite-specific protocol drops.  
- Boss armor break / modular weak points.  
- Multi-boss or dual-elite pulses.
