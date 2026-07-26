# Specialists, Survivor Rewards & Rescue Design

- **Date:** 2026-07-26
- **Status:** approved
- **Parent spec:** `docs/superpowers/specs/2026-07-26-home-expedition-colony-design.md` §3.3, §6, §8, §11 item 5
- **Slice:** vertical slice 5 — minimal playable close of the home/expedition loop

## Goal

Close the economy loop: expedition rewards can feed the home (food/medicine/survivors); three named specialists grant small passive bonuses; zero population unlocks an emergency rescue expedition; crafting respects blueprint unlocks; saves migrate safely with defaults.

## Scope

### In

- Reward kinds: `food`, `medicine`, `survivors` (+ existing metal/protocol/scrap_core)
- Uninsured pools on `RunState`; insure into checkpoint `incoming`; defeat discards uninsured only
- Public route cards: category only (家园补给 hides exact subtype until reveal)
- Three specialists with alive flags and passive bonuses
- Emergency rescue run when `population()==0`
- Craft gated by `ModuleCatalog.is_buildable`
- Save defaults for `specialists` and any missing home fields

### Out

- Specialist death-from-starvation / expedition kill gameplay
- Comms tower
- Narrative dialogues
- Multi-room rescue campaigns
- Mapping old `upgrade_levels` into facility levels (keep both; no wipe)

## Rewards

### ExpeditionLogic

Extend `REWARDS` / labels:

| kind | category label (public) | reveal |
|------|-------------------------|--------|
| metal | 局内金属 | amount |
| protocol | 局内协议 | pick |
| scrap_core | 家园物资 | scrap amount |
| food | 家园补给 | 食物 +N |
| medicine | 家园补给 | 药品 +N |
| survivors | 家园补给 | 幸存者 +N |

Deterministic `reward_for` picks kind from seed; amounts:

- food: `2 + segment + salt`
- medicine: `1 + salt` (salt 0..2)
- survivors: `1` normally; final room may force scrap or survivors+ 

Claim path in expedition system mirrors metal/scrap:

```text
food → RunState.add_uninsured_food
medicine → add_uninsured_medicine
survivors → add_uninsured_survivors
```

### RunState

```text
uninsured_food, uninsured_medicine, uninsured_survivors: int
insure_current_segment() -> Dictionary
  # moves scrap as now; also returns food/med/survivors secured this segment
discard_uninsured on DEFEAT clears all uninsured pools
```

Or keep `insure_current_segment() -> int` scrap and add `insure_home_supplies() -> {food,medicine,survivors}` called together at checkpoint.

### Checkpoint

```text
secured_scrap = insure scrap
supplies = insure supplies
incoming = supplies (+ zeros ok)
settle_checkpoint(secured_scrap, incoming)
```

## Specialists

### Roster

| id | display | bonus while alive |
|----|---------|-------------------|
| agronomist | 农艺师 | food_prod +1 |
| foreman | 工头 | craft cost multiplier 0.9 after workshop discount |
| medic | 医师 | clinic_power +1 |

### Storage

```text
MetaProgress.specialists: Dictionary  # id -> true (alive) / false (dead)
```

Default all three `true`. This slice does **not** set them false via day settle. API reserved: `set_specialist_alive(id, alive)`.

### Integration

- `FacilityLogic.day_inputs(..., specialists)` or `SpecialistLogic.apply_day_bonuses(inputs, specialists)`
- `FacilityLogic.craft_cost` × 0.9 if foreman alive
- Workshop list: name + 在岗/已故

## Emergency rescue

### Trigger

`MetaProgress.population() == 0` in workshop.

### Flow

1. Button「紧急救援远征」visible only if pop==0
2. `RunState.rescue_run = true`
3. `begin_expedition(fixed_seed)` e.g. 9001
4. ExpeditionSystem: if rescue_run, force single-room layout override:
   - one segment, one room, purge, profile `a`, reward survivors=3 + food=3
5. On any finish: clear rescue_run; normal chassis sync
6. Victory/retreat after insure delivers survivors into day settle

Do not require facilities/jobs/comms.

## Blueprint gate

`try_craft_base_module`:

```text
if not ModuleCatalog.is_buildable(id): return false
```

Base modules remain craftable; unlock modules need workshop unlock purchase.

## Save migration

On load:

1. Existing scrap/unlocked/upgrades/chassis/facilities/jobs/home fields via `.get`
2. If `specialists` missing or empty → default three alive
3. Never wipe scrap_core / unlocked
4. `_sync_facilities()` after load

No separate backup file required if we only additive-migrate (YAGNI); document that corrupt JSON still aborts load without overwrite (current behavior).

## Testing

- reward_for can emit food/medicine/survivors
- insure supplies into settle incoming; defeat clears uninsured supplies
- specialist bonuses change day_inputs / craft cost
- rescue button condition; rescue reward survivors
- craft blocked when not buildable
- specialists default on empty save key

## File map

| Path | Change |
|------|--------|
| `scripts/systems/expedition_logic.gd` | reward kinds |
| `scripts/systems/specialist_logic.gd` | create bonuses |
| `autoload/run_state.gd` | uninsured supplies |
| `scripts/systems/expedition_system.gd` | claim + insure + rescue routes |
| `autoload/meta_progress.gd` | specialists, craft gate, migration |
| `scripts/systems/facility_logic.gd` | bonus hooks |
| `ui/workshop.gd` | specialists + rescue button |
| tests | logic + meta + expedition |

## Acceptance

1. Completing a room can grant food/med/survivors that affect the next day settle after insure
2. Defeat loses only current-segment uninsured supplies
3. Alive specialists visibly change production/clinic/craft
4. At zero pop, rescue run can restore residents
5. Locked blueprint modules cannot be crafted
6. Old saves load without losing scrap/unlocks
7. Full GUT green

## Follow-ups (post-v1)

- Comms tower
- Specialist death content
- Richer survivor/named recruit events
- upgrade_levels → facility level mapping
