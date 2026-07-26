class_name Balance
extends Object

# Economy pressure: scarcer metal, higher module costs.
# START_METAL=28; zone wrecks ~654 metal; harvest 6 base / ×2.2 scrap arm.
# REPAIR_RATE 4%/s → ~17.5s to 70% with 1 purifier, faster with 2.
# Wave: 8*8 dps peak theoretical; core 100 HP + turrets keep it survivable.
# 2026-07-26 pass: silencer 2.2, caller band ∩ gun range, no ambient metal farm.

const CELL_SIZE := 32.0
const BASE_MOVE_SPEED := 120.0
const SPEED_PER_LEG := 15.0
const SPRINT_MULT := 1.75
const SPRINT_ENERGY_PER_SEC := 14.0
# Hysteresis: need this much to START sprint; keep going until a full tick can't be paid
const SPRINT_START_ENERGY := 8.0
# Zone C toxin pads: slow + energy tax (no HP damage)
const TOXIN_MOVE_MULT := 0.6
const TOXIN_ENERGY_PER_SEC := 10.0


static func move_speed(leg_count: int, sprinting: bool = false) -> float:
	var spd := BASE_MOVE_SPEED + SPEED_PER_LEG * float(leg_count)
	if sprinting:
		spd *= SPRINT_MULT
	return spd
const START_METAL := 28
const START_ENERGY := 50.0
const START_ENERGY_CAP := 50.0
const CORE_HP := 100.0
const HARVEST_RANGE := 48.0
const HARVEST_RATE := 6.0  # metal per second base
const SCRAP_ARM_MULTIPLIER := 2.2
const REPAIR_RANGE := 64.0
const REPAIR_RATE := 4.0  # % per second per active purifier
const WAVE_REPAIR_THRESHOLD := 70.0
const PREPARE_TIME := 8.0
const DISMANTLE_REFUND := 0.5
const ENERGY_TICK := 0.25

# Wave base (zone multipliers applied on top)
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
const LEECH_HP := 40.0
const LEECH_SPEED := 65.0
const LEECH_DAMAGE := 3.0
const LEECH_ATTACK_INTERVAL := 1.0
const LEECH_ENERGY_DRAIN_PER_SEC := 6.0
const BRUTE_HP := 110.0
const BRUTE_SPEED := 42.0
const BRUTE_DAMAGE := 16.0
const BRUTE_ATTACK_INTERVAL := 1.4
const SPITFIRE_HP := 35.0
const SPITFIRE_SPEED := 55.0
const SPITFIRE_DAMAGE := 9.0
const SPITFIRE_ATTACK_INTERVAL := 1.9
const SPITFIRE_SHOT_SPEED := 165.0  # slow enough to juke at mid range
# Charger (face-rush): windup then dash
const CHARGER_HP := 38.0
const CHARGER_SPEED := 78.0
const CHARGER_DAMAGE := 7.0
const CHARGER_ATTACK_INTERVAL := 1.1
const CHARGER_TRIGGER_RANGE := 220.0
const CHARGER_WINDUP := 0.4
const CHARGER_DASH_TIME := 0.42
const CHARGER_COOLDOWN := 1.1
const CHARGER_DASH_SPEED_MULT := 2.6
const CHARGER_DASH_DAMAGE_MULT := 1.75
# Ambient (wild) aggro: enter chase / leave chase (hysteresis)
const AMBIENT_DETECT_RANGE := 300.0
const AMBIENT_LOSE_RANGE := 480.0

# Elites / boss (2026-07-26; tuned 2026-07-26 playtest: felt too soft)
const SILENCER_HP := 160.0         # sticks longer so aura matters
const SILENCER_SPEED := 62.0
const SILENCER_DAMAGE := 14.0
const SILENCER_ATTACK_INTERVAL := 1.05
const SILENCER_AURA_RADIUS := 280.0
const SILENCER_COOLDOWN_MULT := 2.2  # focus-fire still hurts; multi-turret can answer

const CALLER_HP := 240.0           # backliner; not 2-shot by dual guns
const CALLER_SPEED := 68.0         # kites hard
const CALLER_DAMAGE := 5.0         # not a melee threat
const CALLER_ATTACK_INTERVAL := 1.5
const CALLER_SUMMON_INTERVAL := 4.5
const CALLER_SUMMON_WINDUP := 0.5
const CALLER_SUMMON_COUNT := 3
const CALLER_MAX_LIVE_SUMMONS := 8
const CALLER_PREFER_MIN := 145.0  # below gun 160 so chase can finish
const CALLER_PREFER_MAX := 230.0
const AMBIENT_KILL_METAL := 0  # no stall-farm metal from wilds
const OUTPOST_METAL := 28
const RICH_MINE_METAL := 40.0

const EXECUTOR_HP := 1750.0        # longer C/D finale
const EXECUTOR_SPEED := 44.0
const EXECUTOR_DAMAGE := 28.0
const EXECUTOR_ATTACK_INTERVAL := 1.7
const EXECUTOR_CONE_RANGE := 200.0
const EXECUTOR_CONE_HALF_ANGLE := 0.7  # radians (~40°)
const EXECUTOR_CONE_WINDUP := 0.5
const EXECUTOR_CORE_LOCK_INTERVAL := 3.2
const EXECUTOR_CORE_LOCK_DAMAGE := 12.0
const EXECUTOR_PHASE2_DR := 0.4       # tougher reinforce window
const EXECUTOR_KILL_METAL := 22
const SPECIAL_TRASH_SCALE := 0.85

# Per-beacon difficulty (count power, stat mults, prepare)
# A easy tutorial → D finale spike
const ZONE_DIFFICULTY := {
	"a": {
		"power": 0.55,
		"hp": 0.7,
		"dmg": 0.65,
		"spd": 0.8,
		"prepare": 10.0,
		"label": "★☆☆☆ 简单",
	},
	"b": {
		"power": 1.1,
		"hp": 1.0,
		"dmg": 1.0,
		"spd": 1.0,
		"prepare": 8.0,
		"label": "★★☆☆ 普通",
	},
	"c": {
		"power": 1.75,
		"hp": 1.3,
		"dmg": 1.4,
		"spd": 1.25,
		"prepare": 6.0,
		"label": "★★★☆ 困难 · 污染",
	},
	"d": {
		"power": 2.7,
		"hp": 1.7,
		"dmg": 1.65,
		"spd": 1.2,
		"prepare": 5.0,
		"label": "★★★★ 终局",
		# Multi-pulse timing lives in WaveLogic.pulse_plan (not a single second_pulse flag).
	},
}


static func zone_diff(id: String) -> Dictionary:
	if ZONE_DIFFICULTY.has(id):
		return ZONE_DIFFICULTY[id]
	return ZONE_DIFFICULTY["b"]
