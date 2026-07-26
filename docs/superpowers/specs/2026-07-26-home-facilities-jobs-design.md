# Home Facilities, Jobs & Crafting Design

- **Date:** 2026-07-26
- **Status:** approved
- **Parent spec:** `docs/superpowers/specs/2026-07-26-home-expedition-colony-design.md` §3.3–3.4, §11 item 4
- **Slice:** vertical slice 4 — minimal facilities, job pools, instant SC crafting into base chassis

## Goal

Replace hard-coded home-day production and housing with **upgradable fixed facilities** and **three job pools**. Players spend Scrap Core to upgrade buildings, assign healthy workers, and craft permanent base modules in the workshop.

## Scope

### In

- Four facilities at levels 1–3: dorm, greenhouse, workshop, clinic
- Jobs: `jobs_food`, `jobs_eng`, `jobs_med` clamped to healthy population and per-building caps
- Day settle uses facility-derived `food_prod`, `housing_cap`, `clinic_power`
- Workshop UI: upgrade buttons, job +/- controls, craft list → append to `base_chassis`
- Instant craft (no multi-day queue)
- Default unlocked craft list (no new blueprint gate this slice)

### Out

- Comms tower
- Multi-day production queue
- Named specialists
- Free-form base layout editor / dismantle base parts in workshop
- Blueprint-gated craft list (reuse later with `unlocked`)
- Route rewards for food/medicine (incoming stays 0 unless already wired)

## Data model (MetaProgress)

```text
dorm_level: int = 1        # 1..3
greenhouse_level: int = 1
workshop_level: int = 1
clinic_level: int = 1
jobs_food: int = 1
jobs_eng: int = 0
jobs_med: int = 0
```

Load with `Dictionary.get` defaults. Save all fields.

## Facility tables (FacilityLogic)

### Dorm — housing_cap
| Level | Cap |
|-------|-----|
| 1 | 6 |
| 2 | 10 |
| 3 | 14 |

### Greenhouse — base food per day
| Level | Base food |
|-------|-----------|
| 1 | 3 |
| 2 | 5 |
| 3 | 8 |

`food_prod = base + jobs_food` (each food job +1)

### Workshop — eng job cap + craft discount
| Level | Eng cap | Discount |
|-------|---------|----------|
| 1 | 2 | 0% |
| 2 | 3 | 10% |
| 3 | 4 | 20% |

### Clinic — max heals per day (still 1 medicine each)
| Level | clinic_power |
|-------|--------------|
| 1 | 1 |
| 2 | 2 |
| 3 | 3 |

### Job caps
- `food_cap = greenhouse_level + 1`
- `eng_cap = workshop table`
- `med_cap = clinic_level`
- Total assigned ≤ `healthy_count`
- `FacilityLogic.clamp_jobs(meta) -> void` after any population or job change

### Upgrade cost (SC)
Shared ladder level 1→2 = 8, 2→3 = 14 (all buildings).

## HomeDayLogic changes

State gains:
- `food_prod` (default 3)
- `clinic_power` (default 1)

`_produce`: add `food_prod` instead of constant `DAILY_FOOD_PROD`  
`_clinic`: heal at most `clinic_power` times  

`MetaProgress.settle_checkpoint`:
```text
snap = home_state_dict()
inputs = FacilityLogic.day_inputs(self)
snap.food_prod = inputs.food_prod
snap.housing_cap = inputs.housing_cap  # also write Meta.housing_cap
snap.clinic_power = inputs.clinic_power
resolve(snap, incoming)
```

Keep `housing_cap` on Meta updated from dorm so workshop display stays correct.

## Crafting

- Requires `jobs_eng >= 1`
- Cost: `max(1, ceil(metal_cost * 0.5 * (1.0 - discount)))` SC
- Allowed ids: leg, solar, battery, purifier, gun_turret, scrap_arm, armor_plate (and other non-core ModuleCatalog entries if cheap to include; **exclude core**)
- Placement: first empty 4-neighbor of any non-destroyed chassis cell; fail if none
- On success: spend SC, append `{cell, id, destroyed:false}` to `base_chassis`, save

Repair: existing `try_repair_base_module` unchanged.

## Workshop UI

1. Status line (existing + optional food_prod preview)
2. **设施** — four upgrade rows
3. **岗位** — three steppers with caps and free healthy workers
4. **基础机体** — repair list + craft buttons
5. Existing meta upgrades / unlocks

## Testing

- Level tables and upgrade spend
- Job clamp vs healthy and caps
- day_inputs math
- Home day uses food_prod / clinic_power
- Craft success adjacency + SC
- Craft fails without eng job or space
- Save/load defaults for missing keys

## File map

| Path | Role |
|------|------|
| `scripts/systems/facility_logic.gd` | create |
| `tests/unit/test_facility_logic.gd` | create |
| `scripts/systems/home_day_logic.gd` | food_prod, clinic_power |
| `tests/unit/test_home_day_logic.gd` | update constants tests |
| `autoload/meta_progress.gd` | fields, upgrade/craft/clamp APIs |
| `ui/workshop.gd` | facilities, jobs, craft UI |
| `README.md` | bullet |

## Acceptance

1. Upgrading dorm changes housing and unhoused pressure
2. Greenhouse + food jobs change daily food income
3. Clinic level limits heals per day
4. Job assignment cannot exceed healthy workers
5. Crafting adds a permanent base module for SC
6. Full GUT green; slices 1–3 behavior preserved

## Follow-ups (slice 5+)

- Comms tower, specialists, survivor/food route rewards
- Blueprint gates, multi-day craft queue
- Workshop dismantle/reposition base modules
