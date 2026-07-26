# Home Day Settlement Design

- **Date:** 2026-07-26
- **Status:** approved
- **Parent spec:** `docs/superpowers/specs/2026-07-26-home-expedition-colony-design.md` §3.2, §11 item 3
- **Slice:** vertical slice 3 — minimal playable home day, population pool, food, deterministic hardship

## Goal

Each completed expedition **segment** advances one home day through a pure, testable settlement. Players see population/food pressure in the workshop and a forecast at the checkpoint before choosing retreat or continue.

## Scope

### In

- `MetaProgress` home fields: food, medicine, housing_cap, healthy/hungry/sick counts
- Pure `HomeDayLogic.resolve(state, incoming) -> { state, log, forecast }`
- Wire segment checkpoint to run full day resolve (not only scrap + day++)
- Workshop one-line home status
- Checkpoint panel summary + next-day forecast
- Incoming pipeline for food/medicine/survivors (values may be 0 this slice)

### Out

- Building upgrades, job assignment UI
- Named specialists
- Manufacturing queue
- Emergency rescue expedition (zero-pop recovery run)
- Real route rewards for food/medicine/survivors tables
- Real-time or idle production

## Population model

Three counters (sum = population):

| Field | Meaning |
|-------|---------|
| `healthy_count` | Fed and well |
| `hungry_count` | Missed food once |
| `sick_count` | Missed food while hungry (or equivalent step) |

No per-person simulation.

## Default new home

| Field | Value |
|-------|------|
| healthy_count | 4 |
| hungry_count | 0 |
| sick_count | 0 |
| food | 8 |
| medicine | 2 |
| housing_cap | 6 |
| home_day | keep existing / 0 |

## Incoming (per segment)

```text
{
  "food": int,       # >= 0
  "medicine": int,   # >= 0
  "survivors": int   # >= 0, join as healthy
}
```

Scrap Core insurance stays separate (existing insure path) and is applied **before** resolve so scrap is already on Meta when the day runs. This slice may pass zeros for food/medicine/survivors while keeping the struct.

## Resolve order (fixed)

`HomeDayLogic.resolve(state, incoming)`:

1. **Intake** — `food += incoming.food`, `medicine += incoming.medicine`; add `survivors` to `healthy_count`
2. **Production** — `food += DAILY_FOOD_PROD` (constant, e.g. 3)
3. **Feed** — need `population` meals:
   - While food > 0 and unfed remain: spend 1 food, mark one person fed
   - Feed priority when food is short: **sick → hungry → healthy**
   - Unfed: healthy→hungry, hungry→sick, sick→**death** (decrement sick, pop-1)
4. **Housing** — `unhoused = max(0, population - housing_cap)`
   - Track `days_unhoused` on Meta (int). If `unhoused > 0`, `days_unhoused += 1`; else reset to 0
   - If `days_unhoused >= 2` at end of step: remove `unhoused` people as **left** (prefer remove from healthy, then hungry, then sick)
5. **Clinic** — while `medicine > 0` and `sick_count > 0`: medicine−1, sick−1, healthy+1
6. **home_day += 1** (single place; remove duplicate increment from old `settle_checkpoint`)
7. **Forecast** — simulate one extra day with `incoming = 0` production-only path **without** mutating real state; report expected food after feed, deaths if any, unhoused

Return `log` entries for UI (fed, starved steps, deaths, left, healed, day).

## Constants (Balance or HomeDayLogic)

```text
DAILY_FOOD_PROD := 3
FOOD_PER_PERSON := 1
# housing_cap default 6
```

Tune later; tests bind to named constants.

## Integration

### Checkpoint (segment end)

```text
insure scrap → Meta scrap updated
build incoming (0s ok)
result = HomeDayLogic.resolve(snapshot(Meta), incoming)
apply result.state → Meta
save()
show checkpoint UI with log + forecast
```

### What does not advance the day

Workshop idle, route choice, prepare, combat, app quit, returning home after retreat (return itself adds no extra day — day already applied at the segment checkpoint that offered retreat).

### Zero population

Allowed. No crash. No auto-delete save. Rescue run is slice 5.

## UI

### Workshop

`第 {home_day} 天 · 人口 {pop}（健{h}/饿{u}/病{s}）· 🍞{food} · 💊{medicine} · 床位 {housing_cap}`

### Checkpoint panel

- Existing insurance scrap line
- Day result one-liners from `log`
- Forecast: `明日预测：食物≈N；缺口/无房/死亡风险…`

## File map (expected)

| Path | Role |
|------|------|
| `scripts/systems/home_day_logic.gd` | pure resolve |
| `tests/unit/test_home_day_logic.gd` | unit matrix |
| `autoload/meta_progress.gd` | fields, load/save, apply_day_result |
| `scripts/systems/expedition_system.gd` | checkpoint calls day settle + copy |
| `ui/workshop.gd` | status line |
| `ui/reward_panel` / expedition checkpoint strings | forecast |
| `README.md` | one bullet |

## Acceptance

1. Completing a segment increases `home_day` by exactly 1 and runs feed/housing/clinic rules
2. Three-stage hunger is deterministic and unit-tested
3. Workshop shows pop/food without starting a run
4. Checkpoint shows forecast before continue/retreat
5. No day advance on workshop-only session
6. Full GUT green; expedition slice 1 behavior preserved aside from richer checkpoint

## Follow-ups

- Slice 4: facilities & jobs replace `DAILY_FOOD_PROD` / `housing_cap` constants
- Slice 5: specialists, survivor reward tables, zero-pop rescue
- Route rewards that fill `incoming.food/medicine/survivors`
