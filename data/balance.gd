class_name Balance
extends Object

# Balance pass (Task 11): numbers left as-is — skilled run ~10-15 min feel.
# START_METAL=40 covers solar(15)+turret(25); wrecks 8*40=320 for full build-out.
# REPAIR_RATE 4%/s → ~17.5s to 70% with 1 purifier, faster with 2.
# Wave: 8*8 dps peak theoretical; core 100 HP + turrets keep it survivable.

const CELL_SIZE := 32.0
const BASE_MOVE_SPEED := 120.0
const SPEED_PER_LEG := 15.0
const SPRINT_MULT := 1.75
const SPRINT_ENERGY_PER_SEC := 14.0
# Hysteresis: need this much to START sprint; keep going until a full tick can't be paid
const SPRINT_START_ENERGY := 8.0


static func move_speed(leg_count: int, sprinting: bool = false) -> float:
	var spd := BASE_MOVE_SPEED + SPEED_PER_LEG * float(leg_count)
	if sprinting:
		spd *= SPRINT_MULT
	return spd
const START_METAL := 40
const START_ENERGY := 50.0
const START_ENERGY_CAP := 50.0
const CORE_HP := 100.0
const HARVEST_RANGE := 48.0
const HARVEST_RATE := 8.0  # metal per second base
const SCRAP_ARM_MULTIPLIER := 2.5
const REPAIR_RANGE := 64.0
const REPAIR_RATE := 4.0  # % per second per active purifier
const WAVE_REPAIR_THRESHOLD := 70.0
const PREPARE_TIME := 8.0
const DISMANTLE_REFUND := 0.5
const ENERGY_TICK := 0.25

# Wave
const SWEEPER_COUNT := 8
const CUTTER_COUNT := 1
const SWEEPER_HP := 30.0
const SWEEPER_SPEED := 70.0
const SWEEPER_DAMAGE := 8.0
const SWEEPER_ATTACK_INTERVAL := 1.0
const CUTTER_HP := 60.0
const CUTTER_SPEED := 55.0
const CUTTER_DAMAGE := 14.0
const CUTTER_ATTACK_INTERVAL := 1.2
